import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:drift/drift.dart';
import 'package:path/path.dart' as p;

import '../../clock/clock.dart';
import '../../domain/advance.dart';
import '../../domain/audit_entry.dart';
import '../../domain/backup_models.dart';
import '../../domain/caps.dart';
import '../../domain/date_only.dart';
import '../../domain/enums.dart';
import '../../domain/exceptions.dart';
import '../../domain/ledger_item.dart';
import '../../domain/ledger_record.dart';
import '../../domain/party.dart';
import '../../domain/payment.dart';
import '../../domain/photo_store.dart';
import '../../domain/retired_id.dart';
import '../../domain/risk.dart';
import '../../engine/ledger_engine.dart';
import '../../media/image_header_parser.dart';
import '../../platform/platform_interfaces.dart';
import '../audit_chain.dart';
import '../data_check_service.dart';
import '../database/database.dart' as drift_db;
import '../database/database.dart'
    hide Advance, Borrower, ItemImage, ItemRate, LedgerItem, Payment, RetiredId;
import '../repositories/drift_mappers.dart';
import 'backup_dtos.dart';
import 'backup_envelope.dart';
import 'backup_keyinfo.dart';
import 'backup_reader.dart';
import 'backup_retention.dart';
import 'backup_serializer.dart';

export '../../domain/backup_models.dart'
    show BackupFileListItem, BackupSemVer, RestoreOutcome, RestorePreview;

/// Parses dated backup or safety filenames (`.mlbak` and `.json`, tagged or untagged)
/// and sorts newest first strictly by UTC stamp then collision suffix (D72, D83, D85).
List<BackupFileListItem> sortBackupEntriesNewestFirst(
  Iterable<BackupFolderFileEntry> entries, {
  String prefix = 'backup-',
}) {
  return BackupRetention.sortNewestFirst(
    entries,
    isSafety: prefix == 'safety-',
  );
}

/// Handles restore preview, Backup Envelope v1 decryption (D83), D84 manifest &
/// D91 audit-chain verification, D89 free-space & integrity guards, pre-restore
/// safety copies (`.mlbak` or `.json`), sharded & encrypted photo staging (D87),
/// D76 retired-ID preservation, crash-safe atomic restore (D43), and Undo (§Step 10).
///
/// Uses [FileExchangeService] strictly for backup folder paths (never `dart:io`),
/// and `dart:io` strictly for app-private `images/`, `images.new/`, `images.prev/`,
/// `safety/`, and `restore.pending`. Zero `double` keywords.
class BackupRestoreService {
  static const int maxRestorePhotoLongEdgePx = 2048;
  static const int maxSafetyCopiesKept = 3;
  static const int restoreFreeSpaceMarginBytes = 100 * 1024 * 1024; // 100 MB (D89)

  final AppDatabase db;
  final FileExchangeService fileExchange;
  final String imagesRootPath;
  final PinSecureStorage? keySecureStorage;
  final DiskSpaceService? diskSpaceService;
  final DataCheckService? dataCheckService;

  const BackupRestoreService({
    required this.db,
    required this.fileExchange,
    required this.imagesRootPath,
    this.keySecureStorage,
    this.diskSpaceService,
    this.dataCheckService,
  });

  String get appDataRootPath => Directory(imagesRootPath).parent.path;
  String get safetyDirPath => p.join(appDataRootPath, 'safety');
  String get imagesNewPath => p.join(appDataRootPath, 'images.new');
  String get imagesPrevPath => p.join(appDataRootPath, 'images.prev');
  String get pendingMarkerPath => p.join(appDataRootPath, 'restore.pending');

  /// Reads an entire database snapshot inside one read transaction (matching dataRevision).
  static Future<DatabaseBackupSnapshot> readFullSnapshot(AppDatabase db) async {
    return db.transaction(() async {
      final settingsRow = await (db.select(db.settings)
            ..where((s) => s.id.equals(1)))
          .getSingleOrNull();
      final rateRows = await db.select(db.itemRates).get();
      final borrowerRows = await db.select(db.borrowers).get();
      final lenderRows = await db.select(db.lenders).get();
      final recordRows = await db.select(db.records).get();
      final itemRows = await (db.select(db.ledgerItems)
            ..orderBy([
              (i) => OrderingTerm.asc(i.sortOrder),
              (i) => OrderingTerm.asc(i.id),
            ]))
          .get();
      final imageRows = await (db.select(db.itemImages)
            ..orderBy([
              (img) => OrderingTerm.asc(img.sortOrder),
              (img) => OrderingTerm.asc(img.id),
            ]))
          .get();
      final paymentRows = await db.select(db.payments).get();
      final advanceRows = await (db.select(db.advances)
            ..orderBy([(a) => OrderingTerm.asc(a.date)]))
          .get();
      final retiredRows = await db.select(db.retiredIds).get();
      final auditRows = await db.select(db.recordAudit).get();

      final imagesByItem = <String, List<ItemImage>>{};
      for (final img in imageRows) {
        imagesByItem
            .putIfAbsent(img.itemId, () => [])
            .add(itemImageFromRow(img));
      }

      final itemsByRecord = <String, List<LedgerItem>>{};
      for (final item in itemRows) {
        itemsByRecord.putIfAbsent(item.recordId, () => []).add(
              ledgerItemFromRow(
                item,
                imagesByItem[item.id] ?? const [],
              ),
            );
      }

      final paymentsByRecord = <String, List<Payment>>{};
      for (final pay in paymentRows) {
        paymentsByRecord
            .putIfAbsent(pay.recordId, () => [])
            .add(paymentFromRow(pay));
      }

      final advancesByRecord = <String, List<Advance>>{};
      for (final adv in advanceRows) {
        advancesByRecord
            .putIfAbsent(adv.recordId, () => [])
            .add(advanceFromRow(adv));
      }
      for (final list in advancesByRecord.values) {
        if (list.length > 1) {
          list.sort((a, b) {
            final c = a.date.compareTo(b.date);
            if (c != 0) return c;
            return parseNumericSequenceFromId(a.advanceId)
                .compareTo(parseNumericSequenceFromId(b.advanceId));
          });
        }
      }

      return DatabaseBackupSnapshot(
        dataRevision: settingsRow?.dataRevision ?? 0,
        settings: settingsRow != null ? settingsFromRow(settingsRow) : null,
        itemRates: [for (final r in rateRows) itemRateFromRow(r)],
        borrowers: [for (final b in borrowerRows) borrowerFromRow(b)],
        lenders: [for (final l in lenderRows) lenderFromRow(l)],
        records: [
          for (final rec in recordRows)
            recordFromRows(
              row: rec,
              items: itemsByRecord[rec.id] ?? const [],
              payments: paymentsByRecord[rec.id] ?? const [],
              advances: advancesByRecord[rec.id] ?? const [],
            ),
        ],
        retiredIds: [
          for (final ret in retiredRows)
            RetiredId(
              id: ret.displayId,
              kind: ret.kind,
              retiredAt: DateTime.fromMillisecondsSinceEpoch(
                ret.retiredAt,
                isUtc: true,
              ),
            ),
        ],
        auditEntries: [for (final a in auditRows) auditEntryFromRow(a)],
      );
    });
  }

  /// Reads the unlocked backup master key from device secure storage, if present.
  Future<UnlockedBackupMasterKey?> readStoredMasterKey() async {
    final store = keySecureStorage;
    if (store == null) return null;
    final raw = await store.read(backupEncryptionMasterKeyName);
    return UnlockedBackupMasterKey.decodeFromSecureStorage(raw);
  }

  /// Lists valid backup files (`.mlbak` and `.json`, ignoring `keyinfo.mlkey*` and `.part`)
  /// newest first by UTC filename stamp (D64, D72, D83).
  Future<List<BackupFileListItem>> listBackupFiles(BackupFolderRef folder) async {
    var raw = await fileExchange.listFiles(folder, 'Backups');
    if (raw.isEmpty) {
      raw = await fileExchange.listFiles(folder, '');
    }
    return BackupRetention.sortNewestFirst(raw);
  }

  /// Reads one named backup file from `Backups/` (D64), falling back to root `''`
  /// for legacy flat backup folders.
  Future<Uint8List> readBackupFileBytes(
    BackupFolderRef folder,
    String fileName,
  ) async {
    try {
      return await fileExchange.readBytes(folder, 'Backups', fileName);
    } on Object {
      return fileExchange.readBytes(folder, '', fileName);
    }
  }

  /// Copies one named backup file from `Backups/` to [destPath] via `copyToAppFile`
  /// (never reads whole backup file through `readBytes`, Rev 6.42 / D107).
  Future<void> copyBackupFileToCache(
    BackupFolderRef folder,
    String fileName,
    String destPath,
  ) async {
    try {
      await fileExchange.copyToAppFile(folder, 'Backups', fileName, destPath);
    } on Object {
      await fileExchange.copyToAppFile(folder, '', fileName, destPath);
    }
  }

  /// Prepares restore preview from a local cached/picked [File] using `BackupReader` (D107):
  /// - Streamable `1.7` files run Pass 1 in 500-row batches (zero full-tree JSON decode);
  /// - Legacy (`<= 1.6`) files enforce the 32 MB cap before whole-file legacy decode.
  Future<({
    RestorePreview preview,
    ValidatedBackupImport? validated,
    StreamedV17Pass1Summary? streamedPass1,
    UnwrappedBackupFile? unwrappedV17,
  })> preparePreviewFromFile(
    File sourceFile, {
    required String sourceLabel,
    required Directory cacheDir,
    DateOnly? today,
    UnlockedBackupMasterKey? decryptionKey,
    BackupFolderRef? folder,
  }) async {
    final unwrapped = await BackupReader.unwrapToPlainJsonFile(
      sourceFile: sourceFile,
      cacheDir: cacheDir,
      decryptionKey: decryptionKey,
      readStoredMasterKey: readStoredMasterKey,
      readFolderKeyInfo: folder != null
          ? () => BackupKeyInfoCodec.readKeyInfoWithRecovery(fileExchange, folder)
          : null,
    );

    if (await BackupReader.isStreamableV17File(unwrapped.plainJsonFile)) {
      try {
        final pass1 = await BackupReader.validateStreamedV17File(
          unwrapped.plainJsonFile,
          today: today,
        );
        final preview = await _buildPreviewFromStreamedPass1(
          pass1,
          sourceLabel: sourceLabel,
        );
        return (
          preview: preview,
          validated: null,
          streamedPass1: pass1,
          unwrappedV17: unwrapped,
        );
      } on Object {
        await unwrapped.dispose();
        rethrow;
      }
    }

    // Legacy <= 1.6 or non-canonical file: enforce 32 MB guard (D107)
    try {
      final legacyBytes = await BackupReader.readLegacyWholeFileGuarded(
        unwrapped.plainJsonFile,
      );
      final prepared = await preparePreviewFromBytes(
        legacyBytes,
        sourceLabel: sourceLabel,
        today: today,
        decryptionKey: decryptionKey,
        folder: folder,
      );
      return (
        preview: prepared.preview,
        validated: prepared.validated,
        streamedPass1: null,
        unwrappedV17: null,
      );
    } finally {
      await unwrapped.dispose();
    }
  }

  Future<RestorePreview> _buildPreviewFromStreamedPass1(
    StreamedV17Pass1Summary pass1, {
    required String sourceLabel,
  }) async {
    final existingBorrowers = await (db.selectOnly(db.borrowers)
          ..addColumns([db.borrowers.id.count()]))
        .map((r) => r.read(db.borrowers.id.count()) ?? 0)
        .getSingle();
    final existingLenders = await (db.selectOnly(db.lenders)
          ..addColumns([db.lenders.id.count()]))
        .map((r) => r.read(db.lenders.id.count()) ?? 0)
        .getSingle();
    final existingRecIds = await (db.selectOnly(db.records)
          ..addColumns([db.records.id]))
        .map((r) => r.read(db.records.id)!)
        .get();
    final existingPayIds = await (db.selectOnly(db.payments)
          ..addColumns([db.payments.id]))
        .map((r) => r.read(db.payments.id)!)
        .get();

    var lostRecords = 0;
    for (final id in existingRecIds) {
      if (!pass1.incomingRecordIds.contains(id)) lostRecords++;
    }
    var lostPayments = 0;
    for (final id in existingPayIds) {
      if (!pass1.incomingPaymentIds.contains(id)) lostPayments++;
    }

    return RestorePreview(
      sourceLabel: sourceLabel,
      sourceVersion: pass1.sourceVersion,
      exportedAt: pass1.exportedAt,
      incomingBorrowerCount: pass1.tally.borrowerCount,
      incomingLenderCount: pass1.tally.lenderCount,
      incomingRecordCount: pass1.tally.recordCount,
      incomingPaymentCount: pass1.tally.paymentCount,
      incomingPhotoCount: pass1.expectedPhotoPaths.length,
      existingBorrowerCount: existingBorrowers,
      existingLenderCount: existingLenders,
      existingRecordCount: existingRecIds.length,
      existingPaymentCount: existingPayIds.length,
      lostRecordCount: lostRecords,
      lostPaymentCount: lostPayments,
      isLostCountApproximate: false,
      roundedValueCount: 0,
      resplitActiveRecordCount: pass1.resplitActiveRecordCount,
      beforeTotalDue: pass1.beforeTotalDue,
      afterTotalDue: pass1.afterTotalDue,
      deltaTotalDue: pass1.deltaTotalDue,
      settledSplitMismatchCount: pass1.settledSplitMismatchCount,
      safetyDirectoryPath: safetyDirPath,
      hasManifest: pass1.hasManifest,
      auditChainModifiedCount: pass1.auditChainResult.modifiedIds.length,
      auditChainBrokenLinkCount: pass1.auditChainResult.brokenLinkIds.length,
      auditChainUnhashedLegacy: pass1.auditChainResult.isUnhashedLegacy,
    );
  }

  /// Lists local safety copies (`.mlbak` and `.json`) under `<appData>/safety/` newest first.
  Future<List<BackupFileListItem>> listSafetyCopies() async {
    final dir = Directory(safetyDirPath);
    if (!await dir.exists()) return const [];
    final entries = <BackupFolderFileEntry>[];
    await for (final entity in dir.list(followLinks: false)) {
      if (entity is File) {
        final stat = await entity.stat();
        entries.add(
          BackupFolderFileEntry(
            name: p.basename(entity.path),
            sizeBytes: stat.size,
          ),
        );
      }
    }
    return BackupRetention.sortNewestFirst(entries, isSafety: true);
  }

  /// Decodes raw backup bytes in ANY format of the Step 10 Legacy & format matrix:
  /// - Backup Envelope v1 (`MLB1`): decrypts using [decryptionKey] (or stored master key
  ///   when its `keyIdHex` matches), else throws [BackupKeyRequiredException];
  /// - Gzipped JSON (`1F 8B`): gunzips;
  /// - Plain JSON (`{` or `[`): passes straight through.
  Future<Uint8List> unwrapBackupBytesToUtf8Json(
    Uint8List rawBytes, {
    UnlockedBackupMasterKey? decryptionKey,
    BackupFolderRef? folder,
  }) async {
    final format = BackupEnvelopeCodec.detectFormat(rawBytes);
    switch (format) {
      case BackupWireFormat.plainJson:
        return rawBytes;
      case BackupWireFormat.gzipJson:
        try {
          return Uint8List.fromList(gzip.decode(rawBytes));
        } on Object catch (e) {
          throw BackupDamagedException('gzip_decode_failed: $e');
        }
      case BackupWireFormat.envelopeV1:
        final header = BackupEnvelopeCodec.parseHeader(rawBytes);
        var key = decryptionKey;
        if (key == null || key.keyIdHex != header.keyIdHex) {
          final stored = await readStoredMasterKey();
          if (stored != null && stored.keyIdHex == header.keyIdHex) {
            key = stored;
          }
        }
        if (key == null || key.keyIdHex != header.keyIdHex) {
          var hasPwd = false;
          if (folder != null) {
            final keyInfo = await BackupKeyInfoCodec.readKeyInfoWithRecovery(
              fileExchange,
              folder,
            );
            hasPwd = keyInfo?.findByKeyId(header.keyIdHex)?.hasPassword ?? false;
          }
          throw BackupKeyRequiredException(
            keyIdHex: header.keyIdHex,
            hasPassword: hasPwd,
          );
        }
        return BackupEnvelopeCodec.decryptBackupJsonBytes(
          envelopeBytes: rawBytes,
          masterKeyBytes: key.masterKeyBytes,
        );
      case BackupWireFormat.unknown:
        throw const BackupValidationException('not_a_moneylending_backup');
    }
  }

  /// Normative Step 10 Restore Order steps (1)–(3) over raw bytes (`.mlbak`, `.gz`, or `.json`):
  /// (1) envelope + gzip + D84 manifest SHA-256 + recount;
  /// (2) D91 audit-chain verification;
  /// (3) build confirmation [RestorePreview] with counts, lost warning, and all notes.
  Future<({RestorePreview preview, ValidatedBackupImport validated})>
      preparePreviewFromBytes(
    Uint8List rawBytes, {
    required String sourceLabel,
    DateOnly? today,
    UnlockedBackupMasterKey? decryptionKey,
    BackupFolderRef? folder,
  }) async {
    // 1. Unwrap envelope/gzip and verify D84 manifest SHA-256 + recount
    final utf8JsonBytes = await unwrapBackupBytesToUtf8Json(
      rawBytes,
      decryptionKey: decryptionKey,
      folder: folder,
    );
    final validated = await BackupSerializer.prepareImportFromUtf8Bytes(
      utf8JsonBytes,
      today: today,
    );

    // 2. Verify incoming audit hash chain (D91: never blocks restore)
    final chainCheck = await verifyAuditChain(
      validated.auditEntries ?? const [],
    );

    // 3. Compare with existing device data for preview counts
    final existingBorrowers = await db.select(db.borrowers).get();
    final existingLenders = await db.select(db.lenders).get();
    final existingRecords = await db.select(db.records).get();
    final existingPayments = await db.select(db.payments).get();

    int lostRecords = 0;
    int lostPayments = 0;
    if (validated.hasInternalIds) {
      final incomingRecIds = {for (final r in validated.records) r.id};
      final incomingPayIds = <String>{
        for (final r in validated.records)
          for (final pay in r.payments) pay.id,
      };
      for (final r in existingRecords) {
        if (!incomingRecIds.contains(r.id)) lostRecords++;
      }
      for (final pay in existingPayments) {
        if (!incomingPayIds.contains(pay.id)) lostPayments++;
      }
    } else {
      final incomingTxIds = {
        for (final r in validated.records) r.transactionId,
      };
      final incomingPayDisplayIds = <String>{
        for (final r in validated.records)
          for (final pay in r.payments) pay.paymentId,
      };
      for (final r in existingRecords) {
        if (!incomingTxIds.contains(r.transactionId)) lostRecords++;
      }
      for (final pay in existingPayments) {
        if (!incomingPayDisplayIds.contains(pay.paymentId)) lostPayments++;
      }
    }

    final preview = RestorePreview(
      sourceLabel: sourceLabel,
      sourceVersion: validated.sourceVersion,
      exportedAt: validated.exportedAt,
      incomingBorrowerCount: validated.borrowers.length,
      incomingLenderCount: validated.lenders.length,
      incomingRecordCount: validated.records.length,
      incomingPaymentCount: validated.totalPaymentCount,
      incomingPhotoCount: validated.totalPhotoEntryCount,
      existingBorrowerCount: existingBorrowers.length,
      existingLenderCount: existingLenders.length,
      existingRecordCount: existingRecords.length,
      existingPaymentCount: existingPayments.length,
      lostRecordCount: lostRecords,
      lostPaymentCount: lostPayments,
      isLostCountApproximate: !validated.hasInternalIds,
      roundedValueCount: validated.roundedValueCount,
      resplitActiveRecordCount: validated.resplitActiveRecordCount,
      beforeTotalDue: validated.beforeTotalDue,
      afterTotalDue: validated.afterTotalDue,
      deltaTotalDue: validated.deltaTotalDue,
      settledSplitMismatchCount: validated.settledSplitMismatchCount,
      safetyDirectoryPath: safetyDirPath,
      hasManifest: validated.hasManifest,
      auditChainModifiedCount: chainCheck.modifiedIds.length,
      auditChainBrokenLinkCount: chainCheck.brokenLinkIds.length,
      auditChainUnhashedLegacy: chainCheck.isUnhashedLegacy,
    );

    return (preview: preview, validated: validated);
  }

  /// Convenience wrapper for plain UTF-8 JSON strings (data-only share / legacy tests).
  Future<({RestorePreview preview, ValidatedBackupImport validated})>
      preparePreviewFromJson(
    String jsonText, {
    required String sourceLabel,
    DateOnly? today,
  }) {
    return preparePreviewFromBytes(
      Uint8List.fromList(utf8.encode(jsonText)),
      sourceLabel: sourceLabel,
      today: today,
    );
  }

  /// Estimates database size (main `.sqlite` + `-wal`) for the D89 free-space guard.
  Future<int> _currentDatabaseSizeBytes() async {
    var total = 0;
    for (final suffix in const ['', '-wal']) {
      final f = File(p.join(appDataRootPath, 'moneylending.sqlite$suffix'));
      if (await f.exists()) {
        total += await f.length();
      }
    }
    return total;
  }

  /// Checks D89 free-space guard for restore: `3 * dbSize + totalListedPhotoBytes + 100 MB`.
  Future<void> _checkRestoreFreeSpace({
    required int totalListedPhotoBytes,
  }) async {
    final service = diskSpaceService;
    if (service == null) return;
    await Directory(appDataRootPath).create(recursive: true);
    final available = await service.getFreeSpaceBytes(appDataRootPath);
    if (available == null) return;
    final dbSize = await _currentDatabaseSizeBytes();
    final required =
        (3 * dbSize) + totalListedPhotoBytes + restoreFreeSpaceMarginBytes;
    if (available < required) {
      throw InsufficientDiskSpaceException(
        requiredBytes: required,
        availableBytes: available,
      );
    }
  }

  /// Executes Normative Step 10 Restore Order steps (4)–(9):
  /// (4) Free-space guard;
  /// (5) Pre-restore `PRAGMA integrity_check` & `DataCheckService` (logged in History);
  /// (6) Pre-restore safety copy (`.mlbak` with master key, else `.json`, last 3 kept);
  /// (7) Stage sharded/encrypted photos into `images.new/`, write `restore.pending`,
  ///     replace-all transaction (preserving device `retired_ids` per D76, writing `txnSeq`,
  ///     `sortOrder`, `defaultItemCategory`, audit hashes, clearing `dbSuspect`), swap folders;
  /// (8) `ANALYZE`;
  /// (9) Post-restore `DataCheckService` persisting `lastDataCheckAt` / `lastDataCheckIssues`.
  Future<RestoreOutcome> executeRestore({
    required ValidatedBackupImport validated,
    BackupFolderRef? folder,
    Directory? undoImagesSourceDir,
    UnlockedBackupMasterKey? photoDecryptionKey,
    bool cancelBeforeCommit = false,
    Future<void> Function()? testFailureInsideTransaction,
    bool simulateCrashAfterCommitBeforeSwap = false,
  }) async {
    final nowDt = Clock.nowUtc();
    final nowEpoch = Clock.nowUtcEpoch();

    // Verify incoming audit chain for restore History entry (D91)
    final incomingChain = await verifyAuditChain(
      validated.auditEntries ?? const [],
    );

    // Resolve master key for safety copy encryption (Secure mode only, D106) and photo decryption (D83)
    final storedKey = await readStoredMasterKey();
    final effectivePhotoKey = photoDecryptionKey ?? storedKey;
    final curSettings = await (db.select(db.settings)
          ..where((s) => s.id.equals(1)))
        .getSingleOrNull();
    final safetyMasterKey =
        (curSettings?.backupEncryptionEnabled ?? false) ? storedKey : null;

    // 4. Free-space guard (D89): estimate photo bytes before writing anything
    final estimatedPhotoBytes = await _estimatePhotoBytes(
      validated.expectedPhotoRelativePaths,
      folder: folder,
      undoImagesSourceDir: undoImagesSourceDir,
    );
    await _checkRestoreFreeSpace(totalListedPhotoBytes: estimatedPhotoBytes);

    // 5. Pre-restore integrity_check & read-only data check (recorded in History, never blocks)
    final preIntegrityOk = await db.runIntegrityCheck();
    int? preDataCheckIssues;
    if (dataCheckService != null) {
      try {
        final preCheck = await dataCheckService!.runCheck(persistResult: false);
        preDataCheckIssues = preCheck.issueCount;
      } on Object {
        preDataCheckIssues = null;
      }
    }

    // 6. Write pre-restore safety copy into <appData>/safety/ (last 3 kept, D39, D83, D106)
    final safetyPath = await _writeSafetyCopy(nowDt, masterKey: safetyMasterKey);

    // 7a. Stage validated (and decrypted if .enc) photos into images.new/
    final staged = await _stagePhotosIntoImagesNew(
      validated: validated,
      folder: folder,
      undoImagesSourceDir: undoImagesSourceDir,
      decryptionKey: effectivePhotoKey,
    );

    // 7b. Write restore.pending with random token
    final token = _generateToken();
    final pendingFile = File(pendingMarkerPath);
    await pendingFile.parent.create(recursive: true);
    await pendingFile.writeAsString(token, flush: true);

    try {
      if (cancelBeforeCommit) {
        throw StateError('Restore cancelled before database commit');
      }

      // 7c. Replace-all transaction with snapshot, D76 retired_ids preservation, two-pass links,
      // D88 txnSeq, D75 sortOrder, D81 defaultItemCategory, D91 audit chain, dbSuspect = false
      final txCounts = await _runReplaceAllTransaction(
        validated: staged.sanitizedImport,
        restoreToken: token,
        nowEpoch: nowEpoch,
        skippedInvalidPhotos: staged.skippedInvalidCount,
        missingPhotos: staged.missingCount,
        preIntegrityOk: preIntegrityOk,
        preDataCheckIssues: preDataCheckIssues,
        incomingAuditChainResult: incomingChain,
        testFailureInsideTransaction: testFailureInsideTransaction,
      );

      if (simulateCrashAfterCommitBeforeSwap) {
        return RestoreOutcome(
          restoredBorrowers: validated.borrowers.length,
          restoredLenders: validated.lenders.length,
          restoredRecords: validated.records.length,
          restoredPayments: validated.totalPaymentCount,
          lostRecords: txCounts.lostRecords,
          lostPayments: txCounts.lostPayments,
          linksSetToNull: txCounts.linksSetToNull,
          resplitActiveRecords: validated.resplitActiveRecordCount,
          beforeTotalDue: validated.beforeTotalDue,
          afterTotalDue: validated.afterTotalDue,
          deltaTotalDue: validated.deltaTotalDue,
          settledSplitMismatches: validated.settledSplitMismatchCount,
          restoredPhotos: staged.acceptedCount,
          skippedInvalidPhotos: staged.skippedInvalidCount,
          missingPhotos: staged.missingCount,
          safetyFilePath: safetyPath,
          auditChainIssueCount: incomingChain.issueCount,
        );
      }

      // 7d. Swap folders: images/ -> images.prev/, images.new/ -> images/
      await _swapStagedImages();

      // 7e. Delete restore.pending
      if (await pendingFile.exists()) {
        await pendingFile.delete();
      }

      // 8. Refresh SQLite query planner statistics (D89)
      await db.runAnalyze();

      // 9. Post-restore read-only data check (D90)
      int? postCheckIssues;
      if (dataCheckService != null) {
        final postRes = await dataCheckService!.runCheck(persistResult: true);
        postCheckIssues = postRes.issueCount;
      }

      return RestoreOutcome(
        restoredBorrowers: validated.borrowers.length,
        restoredLenders: validated.lenders.length,
        restoredRecords: validated.records.length,
        restoredPayments: validated.totalPaymentCount,
        lostRecords: txCounts.lostRecords,
        lostPayments: txCounts.lostPayments,
        linksSetToNull: txCounts.linksSetToNull,
        resplitActiveRecords: validated.resplitActiveRecordCount,
        beforeTotalDue: validated.beforeTotalDue,
        afterTotalDue: validated.afterTotalDue,
        deltaTotalDue: validated.deltaTotalDue,
        settledSplitMismatches: validated.settledSplitMismatchCount,
        restoredPhotos: staged.acceptedCount,
        skippedInvalidPhotos: staged.skippedInvalidCount,
        missingPhotos: staged.missingCount,
        safetyFilePath: safetyPath,
        auditChainIssueCount: incomingChain.issueCount,
        dataCheckIssuesAfterRestore: postCheckIssues,
      );
    } catch (_) {
      // Failed or cancelled before commit: delete images.new/ and restore.pending at once
      await _deleteDirIfExists(imagesNewPath);
      if (await pendingFile.exists()) {
        try {
          await pendingFile.delete();
        } catch (_) {}
      }
      rethrow;
    }
  }

  /// Executes Normative Step 10 Restore Order steps (4)–(9) over a streamed
  /// `1.7` file validated by `BackupReader.validateStreamedV17File` (D107).
  Future<RestoreOutcome> executeStreamedV17Restore({
    required UnwrappedBackupFile unwrappedV17,
    required StreamedV17Pass1Summary pass1,
    BackupFolderRef? folder,
    Directory? undoImagesSourceDir,
    UnlockedBackupMasterKey? photoDecryptionKey,
    bool cancelBeforeCommit = false,
  }) async {
    try {
      final nowDt = Clock.nowUtc();
      final nowEpoch = Clock.nowUtcEpoch();

      final storedKey = await readStoredMasterKey();
      final effectivePhotoKey = photoDecryptionKey ?? storedKey;
      final curSettings = await (db.select(db.settings)
            ..where((s) => s.id.equals(1)))
          .getSingleOrNull();
      final safetyMasterKey =
          (curSettings?.backupEncryptionEnabled ?? false) ? storedKey : null;

      // 4. Free-space guard (D89)
      final estimatedPhotoBytes = await _estimatePhotoBytes(
        pass1.expectedPhotoPaths,
        folder: folder,
        undoImagesSourceDir: undoImagesSourceDir,
      );
      await _checkRestoreFreeSpace(totalListedPhotoBytes: estimatedPhotoBytes);

      // 5. Pre-restore integrity_check & read-only data check
      final preIntegrityOk = await db.runIntegrityCheck();
      int? preDataCheckIssues;
      if (dataCheckService != null) {
        try {
          final preCheck = await dataCheckService!.runCheck(persistResult: false);
          preDataCheckIssues = preCheck.issueCount;
        } on Object {
          preDataCheckIssues = null;
        }
      }

      // 6. Pre-restore safety copy (Simple = plain .json, Secure = .mlbak; D106)
      final safetyPath =
          await _writeSafetyCopy(nowDt, masterKey: safetyMasterKey);

      // 7a. Stage validated/decrypted photos into images.new/
      final staged = await _stagePhotoPathsIntoImagesNew(
        pathsWithFolders: [
          for (final raw in pass1.expectedPhotoPaths)
            (
              rawPath: raw,
              defaultFolder: raw.startsWith('${PhotoFolder.borrowers.dirName}/')
                  ? PhotoFolder.borrowers
                  : PhotoFolder.ornaments,
            ),
        ],
        folder: folder,
        undoImagesSourceDir: undoImagesSourceDir,
        decryptionKey: effectivePhotoKey,
      );

      // 7b. Write restore.pending with random token
      final token = _generateToken();
      final pendingFile = File(pendingMarkerPath);
      await pendingFile.parent.create(recursive: true);
      await pendingFile.writeAsString(token, flush: true);

      try {
        if (cancelBeforeCommit) {
          throw StateError('Restore cancelled before database commit');
        }

        // 7c. Single replace-all transaction streaming 500-row batches from disk (D107)
        final txCounts = await db.transaction(() async {
          final snap = await _snapshotAndDeleteAllInTx();

          await _applyRestoredSettingsAndRatesInTx(
            settingsDto: pass1.settingsDto,
            settingsDefaultRateBp: pass1.settingsDefaultRateBp,
            resolvedDefaultItemCategory: pass1.resolvedDefaultItemCategory,
            restoreToken: token,
            existingSettings: snap.existingSettings,
            itemRates: null,
          );

          final pass2 = await BackupReader.insertStreamedV17Pass2(
            db: db,
            plainJsonFile: unwrappedV17.plainJsonFile,
            pass1: pass1,
            acceptedPhotoByRawPath: staged.acceptedByRawPath,
            nowEpoch: nowEpoch,
          );

          final lost = await _preserveAndRetireMissingIdsInTx(
            snapBorrowers: snap.borrowers,
            snapLenders: snap.lenders,
            snapRecords: snap.records,
            snapPayments: snap.payments,
            snapAdvances: snap.advances,
            snapRetiredIds: snap.retiredIds,
            hasInternalIds: true,
            incomingBorrowerIds: pass1.incomingBorrowerIds,
            incomingLenderIds: pass1.incomingLenderIds,
            incomingRecordIds: pass1.incomingRecordIds,
            incomingPaymentIds: pass1.incomingPaymentIds,
            incomingAdvanceIds: pass1.incomingAdvanceIds,
            incomingTxIds: const {},
            incomingPayDisplayIds: const {},
            incomingAdvDisplayIds: const {},
            nowEpoch: nowEpoch,
          );

          await _appendRestoreHistoryAuditInTx(
            restoreToken: token,
            sourceVersionLabel: pass1.sourceVersion.toString(),
            restoredRecords: pass1.tally.recordCount,
            restoredBorrowers: pass1.tally.borrowerCount,
            restoredLenders: pass1.tally.lenderCount,
            restoredPayments: pass1.tally.paymentCount,
            restoredAdvances: pass1.tally.advanceCount,
            lostRecords: lost.lostRecords,
            lostPayments: lost.lostPayments,
            linksSetToNull: pass2.linksSetToNull,
            resplitActiveRecords: pass1.resplitActiveRecordCount,
            beforeTotalDue: pass1.beforeTotalDue,
            afterTotalDue: pass1.afterTotalDue,
            deltaTotalDue: pass1.deltaTotalDue,
            settledSplitMismatches: pass1.settledSplitMismatchCount,
            skippedInvalidPhotos: staged.skippedInvalidCount,
            missingPhotos: staged.missingCount,
            exportedAt: pass1.exportedAt,
            hasManifest: pass1.hasManifest,
            preIntegrityOk: preIntegrityOk,
            preDataCheckIssues: preDataCheckIssues,
            incomingAuditChainResult: pass1.auditChainResult,
            nowEpoch: nowEpoch,
          );

          return (
            lostRecords: lost.lostRecords,
            lostPayments: lost.lostPayments,
            linksSetToNull: pass2.linksSetToNull,
          );
        });

        // 7d. Swap folders
        await _swapStagedImages();

        // 7e. Delete restore.pending
        if (await pendingFile.exists()) {
          await pendingFile.delete();
        }

        // 8. Refresh SQLite planner stats
        await db.runAnalyze();

        // 9. Post-restore read-only data check
        int? postCheckIssues;
        if (dataCheckService != null) {
          final postRes = await dataCheckService!.runCheck(persistResult: true);
          postCheckIssues = postRes.issueCount;
        }

        return RestoreOutcome(
          restoredBorrowers: pass1.tally.borrowerCount,
          restoredLenders: pass1.tally.lenderCount,
          restoredRecords: pass1.tally.recordCount,
          restoredPayments: pass1.tally.paymentCount,
          lostRecords: txCounts.lostRecords,
          lostPayments: txCounts.lostPayments,
          linksSetToNull: txCounts.linksSetToNull,
          resplitActiveRecords: pass1.resplitActiveRecordCount,
          beforeTotalDue: pass1.beforeTotalDue,
          afterTotalDue: pass1.afterTotalDue,
          deltaTotalDue: pass1.deltaTotalDue,
          settledSplitMismatches: pass1.settledSplitMismatchCount,
          restoredPhotos: staged.acceptedCount,
          skippedInvalidPhotos: staged.skippedInvalidCount,
          missingPhotos: staged.missingCount,
          safetyFilePath: safetyPath,
          auditChainIssueCount: pass1.auditChainResult.issueCount,
          dataCheckIssuesAfterRestore: postCheckIssues,
        );
      } catch (_) {
        await _deleteDirIfExists(imagesNewPath);
        if (await pendingFile.exists()) {
          try {
            await pendingFile.delete();
          } catch (_) {}
        }
        rethrow;
      }
    } finally {
      await unwrappedV17.dispose();
    }
  }

  /// Restores from a local safety copy (`.mlbak` or `.json`; newest also restores `images.prev/`).
  Future<RestoreOutcome> undoRestoreFromSafety(
    String safetyFileName, {
    DateOnly? today,
  }) async {
    final copies = await listSafetyCopies();
    final isNewestSafety =
        copies.isNotEmpty && copies.first.fileName == safetyFileName;

    final prevDir = Directory(imagesPrevPath);
    final usePrevImages = isNewestSafety && await prevDir.exists();
    final storedKey = await readStoredMasterKey();
    final cacheDir = Directory(p.join(appDataRootPath, 'restore_safety_cache'));

    try {
      final prepared = await preparePreviewFromFile(
        File(p.join(safetyDirPath, safetyFileName)),
        sourceLabel: safetyFileName,
        cacheDir: cacheDir,
        today: today,
        decryptionKey: storedKey,
      );

      if (prepared.streamedPass1 != null && prepared.unwrappedV17 != null) {
        return await executeStreamedV17Restore(
          unwrappedV17: prepared.unwrappedV17!,
          pass1: prepared.streamedPass1!,
          undoImagesSourceDir: usePrevImages ? prevDir : null,
          photoDecryptionKey: storedKey,
        );
      }

      return await executeRestore(
        validated: prepared.validated!,
        undoImagesSourceDir: usePrevImages ? prevDir : null,
        photoDecryptionKey: storedKey,
      );
    } finally {
      await _deleteDirIfExists(cacheDir.path);
    }
  }

  /// Runs at startup BEFORE `sweepOrphans()` and before any screen reads photos (D43).
  static Future<void> recoverPendingRestoreIfAny(
    AppDatabase db, {
    required String imagesRootPath,
  }) async {
    final appRoot = Directory(imagesRootPath).parent.path;
    final pendingFile = File(p.join(appRoot, 'restore.pending'));
    if (!await pendingFile.exists()) return;

    final pendingToken = (await pendingFile.readAsString()).trim();
    final settingsRow = await (db.select(db.settings)
          ..where((s) => s.id.equals(1)))
        .getSingleOrNull();
    final committedToken = settingsRow?.restoreToken?.trim();

    final imagesDir = Directory(imagesRootPath);
    final imagesNewDir = Directory(p.join(appRoot, 'images.new'));
    final imagesPrevDir = Directory(p.join(appRoot, 'images.prev'));

    if (committedToken != null &&
        committedToken.isNotEmpty &&
        committedToken == pendingToken) {
      final hasNew = await imagesNewDir.exists();
      final hasCur = await imagesDir.exists();
      if (hasNew && hasCur) {
        if (await imagesPrevDir.exists()) {
          await imagesPrevDir.delete(recursive: true);
        }
        await imagesDir.rename(imagesPrevDir.path);
        await imagesNewDir.rename(imagesRootPath);
      } else if (hasNew && !hasCur) {
        await imagesNewDir.rename(imagesRootPath);
      }
    } else {
      if (await imagesNewDir.exists()) {
        await imagesNewDir.delete(recursive: true);
      }
    }

    if (await pendingFile.exists()) {
      await pendingFile.delete();
    }
  }

  /// Writes a pre-restore safety copy into `<appData>/safety/` (D39, D83, D84, D106, D107):
  /// - `.mlbak` (stream-compressed + encrypted via `BackupEnvelopeCodec`) when Secure mode is active;
  /// - plain `.json` (streamed compact 1.7 JSON with D84 manifest) in Simple mode.
  Future<String> _writeSafetyCopy(
    DateTime nowDt, {
    UnlockedBackupMasterKey? masterKey,
  }) async {
    final dir = Directory(safetyDirPath);
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }

    final useEnvelope = masterKey != null;
    final ext = useEnvelope ? 'mlbak' : 'json';

    final stamp = backupStamp(nowDt);
    var targetName = 'safety-$stamp.$ext';
    if (await File(p.join(safetyDirPath, targetName)).exists()) {
      var suffix = 2;
      while (await File(
        p.join(safetyDirPath, 'safety-$stamp-$suffix.$ext'),
      ).exists()) {
        suffix++;
      }
      targetName = 'safety-$stamp-$suffix.$ext';
    }
    final outFile = File(p.join(safetyDirPath, targetName));
    final tmpPlainFile = File(p.join(safetyDirPath, '.tmp_$targetName.json'));

    try {
      await BackupStreamWriter.writeSnapshotToFile(
        db: db,
        destJsonFile: tmpPlainFile,
        exportedAtUtc: nowDt.toUtc(),
      );
      if (useEnvelope) {
        await BackupEnvelopeCodec.encryptFileStreaming(
          sourceFile: tmpPlainFile,
          destFile: outFile,
          masterKeyBytes: masterKey.masterKeyBytes,
          keyIdBytes: masterKey.keyIdBytes,
          gzipInput: true,
        );
      } else {
        await tmpPlainFile.rename(outFile.path);
      }
    } finally {
      if (await tmpPlainFile.exists()) {
        try {
          await tmpPlainFile.delete();
        } on Object {
          // Best-effort safety temp cleanup.
        }
      }
    }

    // Prune older safety copies, keeping newest 3
    final existing = await listSafetyCopies();
    for (int i = maxSafetyCopiesKept; i < existing.length; i++) {
      final f = File(p.join(safetyDirPath, existing[i].fileName));
      if (await f.exists()) {
        try {
          await f.delete();
        } catch (_) {}
      }
    }
    return outFile.path;
  }

  Future<int> _estimatePhotoBytes(
    Set<String> expectedPhotoRelativePaths, {
    BackupFolderRef? folder,
    Directory? undoImagesSourceDir,
  }) async {
    if (expectedPhotoRelativePaths.isEmpty) return 0;
    var total = 0;
    if (undoImagesSourceDir != null && await undoImagesSourceDir.exists()) {
      for (final rel in expectedPhotoRelativePaths) {
        final f = File(p.joinAll([undoImagesSourceDir.path, ...rel.split('/')]));
        if (await f.exists()) {
          total += await f.length();
        }
      }
      return total;
    }
    if (folder != null) {
      final listedBySubdir = <String, Map<String, int>>{};
      for (final rel in expectedPhotoRelativePaths) {
        final norm = SavedPhoto.parseD37BackupPath(rel);
        if (norm == null) continue;
        final parts = norm.split('/');
        final sub = parts.length == 3
            ? 'Photos/${parts[0]}/${parts[1]}'
            : 'Photos/${parts[0]}';
        final fileName = parts.last;
        final map = listedBySubdir[sub] ??= {
          for (final e in await fileExchange.listFiles(folder, sub))
            e.name: e.sizeBytes,
        };
        total += map['$fileName.enc'] ?? map[fileName] ?? 0;
      }
    }
    return total;
  }

  Future<({
    Map<String, String> acceptedByRawPath,
    int acceptedCount,
    int skippedInvalidCount,
    int missingCount,
  })> _stagePhotoPathsIntoImagesNew({
    required List<({String rawPath, PhotoFolder defaultFolder})> pathsWithFolders,
    BackupFolderRef? folder,
    Directory? undoImagesSourceDir,
    UnlockedBackupMasterKey? decryptionKey,
  }) async {
    await _deleteDirIfExists(imagesNewPath);
    final newRoot = Directory(imagesNewPath);
    await newRoot.create(recursive: true);
    await Directory(p.join(imagesNewPath, PhotoFolder.borrowers.dirName))
        .create(recursive: true);
    await Directory(p.join(imagesNewPath, PhotoFolder.ornaments.dirName))
        .create(recursive: true);
    await Directory(p.join(imagesNewPath, 'thumbs')).create(recursive: true);

    var accepted = 0;
    var skippedInvalid = 0;
    var missing = 0;
    final acceptedByRawPath = <String, String>{};
    final photoCacheDir = Directory(p.join(appDataRootPath, 'restore_photo_cache'));

    // Cache listed folder entries per subfolder (`Photos/borrowers/2026-12`, flat, legacy `images/`)
    final folderEntriesCache = <String, Map<String, BackupFolderFileEntry>>{};
    Future<Map<String, BackupFolderFileEntry>> listSubfolderCached(
      String sub,
    ) async {
      return folderEntriesCache[sub] ??= {
        for (final e in await fileExchange.listFiles(folder!, sub)) e.name: e,
      };
    }

    Future<String?> stageOne(
      String rawRel, {
      required PhotoFolder defaultFolder,
    }) async {
      final normalized = SavedPhoto.parseD37BackupPath(
        rawRel,
        defaultFolder: defaultFolder,
      );
      if (normalized == null) {
        skippedInvalid++;
        return null;
      }
      final parts = normalized.split('/');
      // Supports both D87 sharded (`borrowers/2026-12/<name>.jpg`) and legacy flat (`borrowers/<name>.jpg`).
      final folderName = parts[0];
      final String? shard = parts.length == 3 ? parts[1] : null;
      final fileName = parts.last;

      Uint8List? rawBytes;
      if (undoImagesSourceDir != null) {
        final srcFile = File(
          p.joinAll([undoImagesSourceDir.path, ...parts]),
        );
        if (!await srcFile.exists()) {
          missing++;
          return null;
        }
        final len = await srcFile.length();
        if (len <= 0 || len > PhotoCaps.maxFileSizeBytes) {
          skippedInvalid++;
          return null;
        }
        rawBytes = await srcFile.readAsBytes();
      } else if (folder != null) {
        // Candidate subfolders in order: Photos/<folder>[/<shard>], legacy images/<folder>[/<shard>]
        final candidateSubs = <String>[
          if (shard != null) 'Photos/$folderName/$shard',
          'Photos/$folderName',
          if (shard != null) 'images/$folderName/$shard',
          'images/$folderName',
        ];

        String? matchedSub;
        BackupFolderFileEntry? matchedEntry;
        var isEncryptedFile = false;

        for (final sub in candidateSubs) {
          final entries = await listSubfolderCached(sub);
          final encEntry = entries['$fileName.enc'];
          if (encEntry != null) {
            matchedSub = sub;
            matchedEntry = encEntry;
            isEncryptedFile = true;
            break;
          }
          final plainEntry = entries[fileName];
          if (plainEntry != null) {
            matchedSub = sub;
            matchedEntry = plainEntry;
            isEncryptedFile = false;
            break;
          }
        }

        if (matchedSub == null || matchedEntry == null) {
          missing++;
          return null;
        }
        // Allow small envelope header + MAC overhead when checking encrypted file size
        final maxAllowedRead = isEncryptedFile
            ? PhotoCaps.maxFileSizeBytes + 4096
            : PhotoCaps.maxFileSizeBytes;
        if (matchedEntry.sizeBytes > maxAllowedRead) {
          skippedInvalid++;
          return null;
        }

        await photoCacheDir.create(recursive: true);
        final stagedFile = File(p.join(photoCacheDir.path, matchedEntry.name));
        final decFile = File(p.join(photoCacheDir.path, '$fileName.dec'));
        try {
          await fileExchange.copyToAppFile(
            folder,
            matchedSub,
            matchedEntry.name,
            stagedFile.path,
          );
          if (!await stagedFile.exists()) {
            missing++;
            return null;
          }
          final raf = await stagedFile.open();
          final Uint8List head;
          try {
            head = await raf.read(BackupEnvelopeCodec.headerLength);
          } finally {
            await raf.close();
          }

          if (isEncryptedFile ||
              BackupEnvelopeCodec.detectFormat(head) ==
                  BackupWireFormat.envelopeV1) {
            final key = decryptionKey;
            if (key == null) {
              skippedInvalid++;
              return null;
            }
            try {
              await BackupEnvelopeCodec.decryptFileStreaming(
                sourceFile: stagedFile,
                destFile: decFile,
                masterKeyBytes: key.masterKeyBytes,
              );
              rawBytes = await decFile.readAsBytes();
            } on Object {
              skippedInvalid++;
              return null;
            }
          } else {
            rawBytes = await stagedFile.readAsBytes();
          }
        } finally {
          for (final tf in [stagedFile, decFile]) {
            if (await tf.exists()) {
              try {
                await tf.delete();
              } on Object {
                // Best-effort staged photo cleanup.
              }
            }
          }
        }
      } else {
        // Data-only JSON import (no photos available)
        missing++;
        return null;
      }

      if (rawBytes.length > PhotoCaps.maxFileSizeBytes) {
        skippedInvalid++;
        return null;
      }

      // Header-only JPEG + <= 2,048 px check (zero pixel decode, D40)
      if (ImageHeaderParser.validateRestoredBackupPhoto(rawBytes) == null) {
        skippedInvalid++;
        return null;
      }

      final destFile = File(p.joinAll([imagesNewPath, ...parts]));
      await destFile.parent.create(recursive: true);
      await destFile.writeAsBytes(rawBytes, flush: true);
      accepted++;
      return normalized;
    }

    try {
      for (final entry in pathsWithFolders) {
        final okPath = await stageOne(
          entry.rawPath,
          defaultFolder: entry.defaultFolder,
        );
        if (okPath != null) {
          acceptedByRawPath[entry.rawPath] = okPath;
        }
      }
    } finally {
      await _deleteDirIfExists(photoCacheDir.path);
    }

    return (
      acceptedByRawPath: acceptedByRawPath,
      acceptedCount: accepted,
      skippedInvalidCount: skippedInvalid,
      missingCount: missing,
    );
  }

  Future<({
    ValidatedBackupImport sanitizedImport,
    int acceptedCount,
    int skippedInvalidCount,
    int missingCount,
  })> _stagePhotosIntoImagesNew({
    required ValidatedBackupImport validated,
    BackupFolderRef? folder,
    Directory? undoImagesSourceDir,
    UnlockedBackupMasterKey? decryptionKey,
  }) async {
    final paths = <({String rawPath, PhotoFolder defaultFolder})>[
      for (final b in validated.borrowers)
        if (b.photoFile != null && b.photoFile!.trim().isNotEmpty)
          (rawPath: b.photoFile!, defaultFolder: PhotoFolder.borrowers),
      for (final rec in validated.records)
        for (final item in rec.items)
          for (final img in item.images)
            (rawPath: img.file, defaultFolder: PhotoFolder.ornaments),
    ];

    final staged = await _stagePhotoPathsIntoImagesNew(
      pathsWithFolders: paths,
      folder: folder,
      undoImagesSourceDir: undoImagesSourceDir,
      decryptionKey: decryptionKey,
    );

    final updatedBorrowers = <Borrower>[
      for (final b in validated.borrowers)
        if (b.photoFile == null || b.photoFile!.trim().isEmpty)
          b
        else if (staged.acceptedByRawPath[b.photoFile!] case final okPath?)
          b.copyWith(photoFile: okPath)
        else
          b.copyWith(clearPhotoFile: true),
    ];

    final updatedRecords = <LedgerRecord>[
      for (final rec in validated.records)
        rec.copyWith(
          items: [
            for (final item in rec.items)
              item.copyWith(
                images: [
                  for (final img in item.images)
                    if (staged.acceptedByRawPath[img.file] case final okPath?)
                      ItemImage(
                        id: img.id,
                        itemId: img.itemId,
                        file: okPath,
                        createdAt: img.createdAt,
                        sortOrder: img.sortOrder,
                      ),
                ],
              ),
          ],
        ),
    ];

    final sanitized = ValidatedBackupImport(
      sourceVersion: validated.sourceVersion,
      hasInternalIds: validated.hasInternalIds,
      exportedAt: validated.exportedAt,
      settingsDto: validated.settingsDto,
      settingsDefaultRateBp: validated.settingsDefaultRateBp,
      resolvedDefaultItemCategory: validated.resolvedDefaultItemCategory,
      itemRates: validated.itemRates,
      borrowers: updatedBorrowers,
      lenders: validated.lenders,
      records: updatedRecords,
      retiredIds: validated.retiredIds,
      auditEntries: validated.auditEntries,
      roundedValueCount: validated.roundedValueCount,
      resplitActiveRecordCount: validated.resplitActiveRecordCount,
      beforeTotalDue: validated.beforeTotalDue,
      afterTotalDue: validated.afterTotalDue,
      deltaTotalDue: validated.deltaTotalDue,
      settledSplitMismatchCount: validated.settledSplitMismatchCount,
      expectedPhotoRelativePaths: validated.expectedPhotoRelativePaths,
      manifest: validated.manifest,
    );

    return (
      sanitizedImport: sanitized,
      acceptedCount: staged.acceptedCount,
      skippedInvalidCount: staged.skippedInvalidCount,
      missingCount: staged.missingCount,
    );
  }

  Future<({
    List<drift_db.Borrower> borrowers,
    List<drift_db.Lender> lenders,
    List<drift_db.Record> records,
    List<drift_db.Payment> payments,
    List<drift_db.Advance> advances,
    List<drift_db.RetiredId> retiredIds,
    drift_db.Setting? existingSettings,
  })> _snapshotAndDeleteAllInTx() async {
    // 1. Read snapshot BEFORE deleting — including device retired_ids (D76)
    final snapBorrowers = await db.select(db.borrowers).get();
    final snapLenders = await db.select(db.lenders).get();
    final snapRecords = await db.select(db.records).get();
    final snapPayments = await db.select(db.payments).get();
    final snapAdvances = await db.select(db.advances).get();
    final snapRetiredIds = await db.select(db.retiredIds).get();
    final existingSettings = await (db.select(db.settings)
          ..where((s) => s.id.equals(1)))
        .getSingleOrNull();

    // 2. Delete children first
    await db.delete(db.itemImages).go();
    await db.delete(db.payments).go();
    await db.delete(db.advances).go();
    await db.customUpdate(
      'UPDATE ledger_items SET source_item_id = NULL;',
      updates: {db.ledgerItems},
    );
    await db.delete(db.ledgerItems).go();
    await db.customUpdate(
      'UPDATE records SET linked_record_id = NULL;',
      updates: {db.records},
    );
    await db.delete(db.records).go();
    await db.delete(db.borrowers).go();
    await db.delete(db.lenders).go();
    await db.delete(db.retiredIds).go();
    await db.delete(db.recordAudit).go();

    return (
      borrowers: snapBorrowers,
      lenders: snapLenders,
      records: snapRecords,
      payments: snapPayments,
      advances: snapAdvances,
      retiredIds: snapRetiredIds,
      existingSettings: existingSettings,
    );
  }

  Future<void> _applyRestoredSettingsAndRatesInTx({
    required BackupSettings? settingsDto,
    required int? settingsDefaultRateBp,
    required String? resolvedDefaultItemCategory,
    required String restoreToken,
    required Setting? existingSettings,
    required List<ItemRate>? itemRates,
  }) async {
    // Replace exported settings ONLY when backup carries them; clear dbSuspect (D89)
    if (settingsDto != null && settingsDefaultRateBp != null) {
      final normalizedPhone = normalizeOptionalText(settingsDto.phone);
      final defCategoryValue = resolvedDefaultItemCategory != null
          ? Value(resolvedDefaultItemCategory)
          : const Value<String>.absent();
      if (existingSettings == null) {
        await db.into(db.settings).insert(
              SettingsCompanion.insert(
                id: const Value(1),
                name: Value(settingsDto.name),
                phone: Value(normalizedPhone),
                address: Value(settingsDto.address),
                defaultInterestRate: Value(settingsDefaultRateBp),
                defaultItemCategory: resolvedDefaultItemCategory != null
                    ? Value(resolvedDefaultItemCategory)
                    : const Value(defaultBuiltInItemCategory),
                deviceTag: Value(generateDeviceTag()),
                restoreToken: Value(restoreToken),
                dataRevision: const Value(1),
                dbSuspect: const Value(false),
              ),
            );
      } else {
        await (db.update(db.settings)..where((s) => s.id.equals(1))).write(
          SettingsCompanion(
            name: Value(settingsDto.name),
            phone: Value(normalizedPhone),
            address: Value(settingsDto.address),
            defaultInterestRate: Value(settingsDefaultRateBp),
            defaultItemCategory: defCategoryValue,
            restoreToken: Value(restoreToken),
            dataRevision: Value(existingSettings.dataRevision + 1),
            dbSuspect: const Value(false),
          ),
        );
      }
    } else {
      if (existingSettings == null) {
        await db.into(db.settings).insert(
              SettingsCompanion.insert(
                id: const Value(1),
                deviceTag: Value(generateDeviceTag()),
                restoreToken: Value(restoreToken),
                dataRevision: const Value(1),
                dbSuspect: const Value(false),
              ),
            );
      } else {
        await (db.update(db.settings)..where((s) => s.id.equals(1))).write(
          SettingsCompanion(
            restoreToken: Value(restoreToken),
            dataRevision: Value(existingSettings.dataRevision + 1),
            dbSuspect: const Value(false),
          ),
        );
      }
    }

    if (itemRates != null) {
      await db.delete(db.itemRates).go();
      for (final rate in itemRates) {
        await db.into(db.itemRates).insert(
              ItemRatesCompanion.insert(
                id: rate.id,
                itemCategory: rate.itemCategory,
                ratePerUnit: rate.ratePerUnit,
                effectiveDate: rate.effectiveDate,
                updatedAt: rate.updatedAt,
              ),
            );
      }
    }
  }

  Future<({int lostRecords, int lostPayments})> _preserveAndRetireMissingIdsInTx({
    required List<drift_db.Borrower> snapBorrowers,
    required List<drift_db.Lender> snapLenders,
    required List<drift_db.Record> snapRecords,
    required List<drift_db.Payment> snapPayments,
    required List<drift_db.Advance> snapAdvances,
    required List<drift_db.RetiredId> snapRetiredIds,
    required bool hasInternalIds,
    required Set<String> incomingBorrowerIds,
    required Set<String> incomingLenderIds,
    required Set<String> incomingRecordIds,
    required Set<String> incomingPaymentIds,
    required Set<String> incomingAdvanceIds,
    required Set<String> incomingTxIds,
    required Set<String> incomingPayDisplayIds,
    required Set<String> incomingAdvDisplayIds,
    required int nowEpoch,
  }) async {
    // D76: Preserve device's existing retired_ids rows first (insertOrIgnore)
    for (final existingRet in snapRetiredIds) {
      await db.into(db.retiredIds).insert(
            RetiredIdsCompanion.insert(
              kind: existingRet.kind,
              displayId: existingRet.displayId,
              retiredAt: existingRet.retiredAt,
            ),
            mode: InsertMode.insertOrIgnore,
          );
    }

    for (final b in snapBorrowers) {
      if (!incomingBorrowerIds.contains(b.id)) {
        await db.into(db.retiredIds).insert(
              RetiredIdsCompanion.insert(
                kind: IdKind.borrower,
                displayId: b.displayId,
                retiredAt: nowEpoch,
              ),
              mode: InsertMode.insertOrIgnore,
            );
      }
    }
    for (final l in snapLenders) {
      if (!incomingLenderIds.contains(l.id)) {
        await db.into(db.retiredIds).insert(
              RetiredIdsCompanion.insert(
                kind: IdKind.lender,
                displayId: l.displayId,
                retiredAt: nowEpoch,
              ),
              mode: InsertMode.insertOrIgnore,
            );
      }
    }

    var lostRecords = 0;
    for (final r in snapRecords) {
      final isLost = hasInternalIds
          ? !incomingRecordIds.contains(r.id)
          : !incomingTxIds.contains(r.transactionId);
      if (isLost) {
        lostRecords++;
        await db.into(db.retiredIds).insert(
              RetiredIdsCompanion.insert(
                kind: IdKind.transaction,
                displayId: r.transactionId,
                retiredAt: nowEpoch,
              ),
              mode: InsertMode.insertOrIgnore,
            );
      }
    }

    var lostPayments = 0;
    for (final pay in snapPayments) {
      final isLost = hasInternalIds
          ? !incomingPaymentIds.contains(pay.id)
          : !incomingPayDisplayIds.contains(pay.paymentId);
      if (isLost) {
        lostPayments++;
        await db.into(db.retiredIds).insert(
              RetiredIdsCompanion.insert(
                kind: IdKind.payment,
                displayId: pay.paymentId,
                retiredAt: nowEpoch,
              ),
              mode: InsertMode.insertOrIgnore,
            );
      }
    }

    for (final adv in snapAdvances) {
      final isLost = hasInternalIds
          ? !incomingAdvanceIds.contains(adv.id)
          : !incomingAdvDisplayIds.contains(adv.advanceId);
      if (isLost) {
        await db.into(db.retiredIds).insert(
              RetiredIdsCompanion.insert(
                kind: IdKind.advance,
                displayId: adv.advanceId,
                retiredAt: nowEpoch,
              ),
              mode: InsertMode.insertOrIgnore,
            );
      }
    }

    return (lostRecords: lostRecords, lostPayments: lostPayments);
  }

  Future<void> _appendRestoreHistoryAuditInTx({
    required String restoreToken,
    required String sourceVersionLabel,
    required int restoredRecords,
    required int restoredBorrowers,
    required int restoredLenders,
    required int restoredPayments,
    required int restoredAdvances,
    required int lostRecords,
    required int lostPayments,
    required int linksSetToNull,
    required int resplitActiveRecords,
    required Money beforeTotalDue,
    required Money afterTotalDue,
    required Money deltaTotalDue,
    required int settledSplitMismatches,
    required int skippedInvalidPhotos,
    required int missingPhotos,
    required String? exportedAt,
    required bool hasManifest,
    required bool preIntegrityOk,
    required int? preDataCheckIssues,
    required AuditChainVerificationResult incomingAuditChainResult,
    required int nowEpoch,
  }) async {
    final historyPayload = jsonEncode(<String, Object?>{
      'restored': restoredRecords,
      'restoredBorrowers': restoredBorrowers,
      'restoredLenders': restoredLenders,
      'restoredPayments': restoredPayments,
      'restoredAdvances': restoredAdvances,
      'lostRecords': lostRecords,
      'lostPayments': lostPayments,
      'linksSetToNull': linksSetToNull,
      'resplitActiveRecords': resplitActiveRecords,
      'beforeTotalDue': beforeTotalDue.toExportNum(),
      'afterTotalDue': afterTotalDue.toExportNum(),
      'deltaTotalDue': deltaTotalDue.toExportNum(),
      'settledSplitMismatches': settledSplitMismatches,
      'skippedPhotos': skippedInvalidPhotos,
      'missingPhotos': missingPhotos,
      'exportedAt': exportedAt,
      'hasManifest': hasManifest,
      'preIntegrityOk': preIntegrityOk,
      if (preDataCheckIssues != null) 'preDataCheckIssues': preDataCheckIssues,
      'auditChainIssues': incomingAuditChainResult.issueCount,
      'auditChainUnhashedLegacy': incomingAuditChainResult.isUnhashedLegacy,
    });

    await appendChainedAuditEntry(
      db,
      entityKind: AuditEntityKind.backup,
      entityId: restoreToken,
      recordDisplayId: sourceVersionLabel,
      action: AuditAction.restore,
      changedAt: nowEpoch,
      newValue: historyPayload,
    );
  }

  Future<({int lostRecords, int lostPayments, int linksSetToNull})>
      _runReplaceAllTransaction({
    required ValidatedBackupImport validated,
    required String restoreToken,
    required int nowEpoch,
    required int skippedInvalidPhotos,
    required int missingPhotos,
    required bool preIntegrityOk,
    required int? preDataCheckIssues,
    required AuditChainVerificationResult incomingAuditChainResult,
    Future<void> Function()? testFailureInsideTransaction,
  }) {
    return db.transaction(() async {
      final snap = await _snapshotAndDeleteAllInTx();

      await _applyRestoredSettingsAndRatesInTx(
        settingsDto: validated.settingsDto,
        settingsDefaultRateBp: validated.settingsDefaultRateBp,
        resolvedDefaultItemCategory: validated.resolvedDefaultItemCategory,
        restoreToken: restoreToken,
        existingSettings: snap.existingSettings,
        itemRates: validated.itemRates,
      );

      // 4. Insert borrowers, lenders, records (with txnSeq, linkedRecordId null),
      // items (with sortOrder, sourceItemId null), images, payments, advances
      for (final b in validated.borrowers) {
        await db.into(db.borrowers).insert(
              BorrowersCompanion.insert(
                id: b.id,
                displayId: b.displayId,
                name: b.name,
                phone: Value(normalizeOptionalText(b.phone)),
                address: Value(b.address ?? ''),
                photoFile: Value(b.photoFile),
                createdAt: b.createdAt,
                updatedAt: b.updatedAt,
              ),
            );
      }

      for (final l in validated.lenders) {
        await db.into(db.lenders).insert(
              LendersCompanion.insert(
                id: l.id,
                displayId: l.displayId,
                lenderType: l.lenderType,
                name: l.name,
                phone: Value(normalizeOptionalText(l.phone)),
                institutionDetails: Value(l.institutionDetails),
                createdAt: l.createdAt,
                updatedAt: l.updatedAt,
              ),
            );
      }

      final importedRecordIds = <String>{};
      final importedItemIds = <String>{};

      for (final r in validated.records) {
        importedRecordIds.add(r.id);
        final seq = r.txnSeq > 0
            ? r.txnSeq
            : parseNumericSequenceFromId(r.transactionId);
        await db.into(db.records).insert(
              RecordsCompanion.insert(
                id: r.id,
                transactionId: r.transactionId,
                txnSeq: Value(seq),
                type: r.type,
                borrowerId: Value(r.borrowerId),
                lenderId: Value(r.lenderId),
                startDate: r.startDate,
                principalAmount: r.principalAmount,
                interestRate: r.interestRate,
                endDate: Value(r.endDate),
                status: r.status,
                settledDate: Value(r.settledDate),
                calculatedInterest: Value(r.calculatedInterest),
                linkedRecordId: const Value(null),
                createdAt: r.createdAt,
                updatedAt: r.updatedAt,
              ),
            );

        for (var idx = 0; idx < r.items.length; idx++) {
          final item = r.items[idx];
          importedItemIds.add(item.id);
          await db.into(db.ledgerItems).insert(
                LedgerItemsCompanion.insert(
                  id: item.id,
                  recordId: item.recordId,
                  name: item.name,
                  itemCategory: item.itemCategory,
                  description: Value(item.description),
                  weight: item.weightMg,
                  purity: item.purityBp,
                  rate: item.rate,
                  itemValue: item.itemValue,
                  lendPercentage: item.lendPercentageBp,
                  lendableAmount: item.lendableAmount,
                  sourceItemId: const Value(null),
                  sortOrder: Value(item.sortOrder),
                ),
              );
          for (final img in item.images) {
            await db.into(db.itemImages).insert(
                  ItemImagesCompanion.insert(
                    id: img.id,
                    itemId: img.itemId,
                    file: img.file,
                    createdAt: img.createdAt,
                    sortOrder: img.sortOrder,
                  ),
                );
          }
        }

        for (final pRow in r.payments) {
          await db.into(db.payments).insert(
                PaymentsCompanion.insert(
                  id: pRow.id,
                  recordId: pRow.recordId,
                  amount: pRow.amount,
                  date: pRow.date,
                  notes: Value(normalizeOptionalText(pRow.notes)),
                  interestPaid: pRow.interestPaid,
                  principalPaid: pRow.principalPaid,
                  paymentId: pRow.paymentId,
                ),
              );
        }

        for (final adv in r.advances) {
          await db.into(db.advances).insert(
                AdvancesCompanion.insert(
                  id: adv.id,
                  recordId: adv.recordId,
                  advanceId: adv.advanceId,
                  amount: adv.amount,
                  date: adv.date,
                  notes: Value(normalizeOptionalText(adv.notes)),
                  createdAt: adv.createdAt,
                ),
              );
        }
      }

      if (testFailureInsideTransaction != null) {
        await testFailureInsideTransaction();
      }

      // 5. Second pass setting linkedRecordId and sourceItemId (null + count if target absent)
      int linksSetToNull = 0;
      for (final r in validated.records) {
        if (r.linkedRecordId != null && r.linkedRecordId!.isNotEmpty) {
          if (importedRecordIds.contains(r.linkedRecordId)) {
            await (db.update(db.records)..where((row) => row.id.equals(r.id)))
                .write(RecordsCompanion(linkedRecordId: Value(r.linkedRecordId)));
          } else {
            linksSetToNull++;
          }
        }
        for (final item in r.items) {
          if (item.sourceItemId != null && item.sourceItemId!.isNotEmpty) {
            if (importedItemIds.contains(item.sourceItemId)) {
              await (db.update(db.ledgerItems)
                    ..where((row) => row.id.equals(item.id)))
                  .write(
                LedgerItemsCompanion(sourceItemId: Value(item.sourceItemId)),
              );
            } else {
              linksSetToNull++;
            }
          }
        }
      }

      // 6b. Insert backup's retiredIds first, then merge/retire device retiredIds
      for (final ret in validated.retiredIds) {
        await db.into(db.retiredIds).insert(
              RetiredIdsCompanion.insert(
                kind: ret.kind,
                displayId: ret.id,
                retiredAt: ret.retiredAt.toUtc().millisecondsSinceEpoch,
              ),
              mode: InsertMode.insertOrIgnore,
            );
      }

      final lost = await _preserveAndRetireMissingIdsInTx(
        snapBorrowers: snap.borrowers,
        snapLenders: snap.lenders,
        snapRecords: snap.records,
        snapPayments: snap.payments,
        snapAdvances: snap.advances,
        snapRetiredIds: snap.retiredIds,
        hasInternalIds: validated.hasInternalIds,
        incomingBorrowerIds: {for (final b in validated.borrowers) b.id},
        incomingLenderIds: {for (final l in validated.lenders) l.id},
        incomingRecordIds: importedRecordIds,
        incomingPaymentIds: {
          for (final r in validated.records)
            for (final pay in r.payments) pay.id,
        },
        incomingAdvanceIds: {
          for (final r in validated.records)
            for (final adv in r.advances) adv.id,
        },
        incomingTxIds: {for (final r in validated.records) r.transactionId},
        incomingPayDisplayIds: {
          for (final r in validated.records)
            for (final pay in r.payments) pay.paymentId,
        },
        incomingAdvDisplayIds: {
          for (final r in validated.records)
            for (final adv in r.advances) adv.advanceId,
        },
        nowEpoch: nowEpoch,
      );

      // 8. Restore audit entries preserving chain order (genesis -> tip) so the appended
      // restore entry chains cleanly off the last valid entry (D91).
      if (validated.auditEntries != null &&
          validated.auditEntries!.isNotEmpty) {
        final orderedAudit = _orderAuditEntriesForChain(validated.auditEntries!);
        for (final a in orderedAudit) {
          await db.into(db.recordAudit).insert(
                RecordAuditCompanion.insert(
                  id: a.id,
                  entityKind: a.entityKind,
                  entityId: a.entityId,
                  recordDisplayId: a.recordDisplayId,
                  action: a.action,
                  changedAt: a.changedAt,
                  oldValue: Value(a.oldValue),
                  newValue: Value(a.newValue),
                  prevHash: Value(a.prevHash),
                  hash: Value(a.hash),
                ),
              );
        }
      }

      // 9. Append ONE hash-chained restore History entry (entityKind: backup, Step 2, D91)
      await _appendRestoreHistoryAuditInTx(
        restoreToken: restoreToken,
        sourceVersionLabel: validated.sourceVersion?.toString() ?? 'legacy',
        restoredRecords: validated.records.length,
        restoredBorrowers: validated.borrowers.length,
        restoredLenders: validated.lenders.length,
        restoredPayments: validated.totalPaymentCount,
        restoredAdvances: validated.totalAdvanceCount,
        lostRecords: lost.lostRecords,
        lostPayments: lost.lostPayments,
        linksSetToNull: linksSetToNull,
        resplitActiveRecords: validated.resplitActiveRecordCount,
        beforeTotalDue: validated.beforeTotalDue,
        afterTotalDue: validated.afterTotalDue,
        deltaTotalDue: validated.deltaTotalDue,
        settledSplitMismatches: validated.settledSplitMismatchCount,
        skippedInvalidPhotos: skippedInvalidPhotos,
        missingPhotos: missingPhotos,
        exportedAt: validated.exportedAt,
        hasManifest: validated.hasManifest,
        preIntegrityOk: preIntegrityOk,
        preDataCheckIssues: preDataCheckIssues,
        incomingAuditChainResult: incomingAuditChainResult,
        nowEpoch: nowEpoch,
      );

      return (
        lostRecords: lost.lostRecords,
        lostPayments: lost.lostPayments,
        linksSetToNull: linksSetToNull,
      );
    });
  }

  /// Orders restored audit entries chronologically / along `prevHash -> hash` links so
  /// SQLite `rowid DESC LIMIT 1` lands on the true chain tip (D91).
  List<AuditEntry> _orderAuditEntriesForChain(List<AuditEntry> entries) {
    final byPrevHash = <String, List<AuditEntry>>{};
    final roots = <AuditEntry>[];
    final visited = <String>{};

    for (final e in entries) {
      if (e.prevHash == null || e.prevHash!.isEmpty) {
        roots.add(e);
      } else {
        byPrevHash.putIfAbsent(e.prevHash!, () => []).add(e);
      }
    }
    roots.sort((a, b) => a.changedAt.compareTo(b.changedAt));

    final ordered = <AuditEntry>[];
    void walk(AuditEntry node) {
      if (!visited.add(node.id)) return;
      ordered.add(node);
      if (node.hash.isNotEmpty) {
        final next = byPrevHash[node.hash];
        if (next != null) {
          for (final child in next) {
            walk(child);
          }
        }
      }
    }

    for (final r in roots) {
      walk(r);
    }
    // Append any unlinked/orphan/tampered entries in chronological order
    final remaining = [
      for (final e in entries)
        if (!visited.contains(e.id)) e,
    ]..sort((a, b) => a.changedAt.compareTo(b.changedAt));
    ordered.addAll(remaining);
    return ordered;
  }

  Future<void> _swapStagedImages() async {
    final newDir = Directory(imagesNewPath);
    if (!await newDir.exists()) return;
    final curDir = Directory(imagesRootPath);
    final prevDir = Directory(imagesPrevPath);

    await _deleteDirIfExists(prevDir.path);
    if (await curDir.exists()) {
      await curDir.rename(prevDir.path);
    }
    await newDir.rename(imagesRootPath);
  }

  Future<void> _deleteDirIfExists(String path) async {
    final dir = Directory(path);
    if (await dir.exists()) {
      try {
        await dir.delete(recursive: true);
      } catch (_) {}
    }
  }

  String _generateToken() {
    final r = Random.secure();
    final a = r.nextInt(1 << 30).toRadixString(36);
    final b = r.nextInt(1 << 30).toRadixString(36);
    return '$a$b';
  }
}
