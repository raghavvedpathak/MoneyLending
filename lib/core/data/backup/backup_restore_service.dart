import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:drift/drift.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

import '../../clock/clock.dart';
import '../../domain/caps.dart';
import '../../domain/date_only.dart';
import '../../domain/enums.dart';
import '../../domain/ledger_item.dart';
import '../../domain/ledger_record.dart';
import '../../domain/party.dart';
import '../../domain/payment.dart';
import '../../domain/photo_store.dart';
import '../../domain/retired_id.dart';
import '../../engine/ledger_engine.dart';
import '../../media/image_header_parser.dart';
import '../../platform/platform_interfaces.dart';
import '../database/database.dart'
    hide Borrower, ItemImage, LedgerItem, Payment, RetiredId;
import '../repositories/drift_mappers.dart';
import 'backup_serializer.dart';

/// Listed backup or safety file metadata sorted newest first by filename stamp (R614-9).
class BackupFileListItem {
  final String fileName;
  final String stamp;
  final int collisionSuffix;
  final int sizeBytes;
  final bool hasPhotosSubdir;

  const BackupFileListItem({
    required this.fileName,
    required this.stamp,
    required this.collisionSuffix,
    required this.sizeBytes,
    this.hasPhotosSubdir = false,
  });
}

/// Detailed confirmation preview computed prior to running replace-all restore (D39, D60).
class RestorePreview {
  final String sourceLabel;
  final BackupSemVer? sourceVersion;
  final String? exportedAt;
  final int incomingBorrowerCount;
  final int incomingLenderCount;
  final int incomingRecordCount;
  final int incomingPaymentCount;
  final int incomingPhotoCount;
  final int existingBorrowerCount;
  final int existingLenderCount;
  final int existingRecordCount;
  final int existingPaymentCount;
  final int lostRecordCount;
  final int lostPaymentCount;
  final bool isLostCountApproximate;
  final int roundedValueCount;
  final int resplitActiveRecordCount;
  final Money beforeTotalDue;
  final Money afterTotalDue;
  final Money deltaTotalDue;
  final int settledSplitMismatchCount;
  final String safetyDirectoryPath;

  const RestorePreview({
    required this.sourceLabel,
    required this.sourceVersion,
    required this.exportedAt,
    required this.incomingBorrowerCount,
    required this.incomingLenderCount,
    required this.incomingRecordCount,
    required this.incomingPaymentCount,
    required this.incomingPhotoCount,
    required this.existingBorrowerCount,
    required this.existingLenderCount,
    required this.existingRecordCount,
    required this.existingPaymentCount,
    required this.lostRecordCount,
    required this.lostPaymentCount,
    required this.isLostCountApproximate,
    required this.roundedValueCount,
    required this.resplitActiveRecordCount,
    required this.beforeTotalDue,
    required this.afterTotalDue,
    required this.deltaTotalDue,
    required this.settledSplitMismatchCount,
    required this.safetyDirectoryPath,
  });
}

/// Summary returned upon successful completion of a restore / undo restore.
class RestoreOutcome {
  final int restoredBorrowers;
  final int restoredLenders;
  final int restoredRecords;
  final int restoredPayments;
  final int lostRecords;
  final int lostPayments;
  final int linksSetToNull;
  final int resplitActiveRecords;
  final Money beforeTotalDue;
  final Money afterTotalDue;
  final Money deltaTotalDue;
  final int settledSplitMismatches;
  final int restoredPhotos;
  final int skippedInvalidPhotos;
  final int missingPhotos;
  final String? safetyFilePath;

  const RestoreOutcome({
    required this.restoredBorrowers,
    required this.restoredLenders,
    required this.restoredRecords,
    required this.restoredPayments,
    required this.lostRecords,
    required this.lostPayments,
    required this.linksSetToNull,
    required this.resplitActiveRecords,
    required this.beforeTotalDue,
    required this.afterTotalDue,
    required this.deltaTotalDue,
    required this.settledSplitMismatches,
    required this.restoredPhotos,
    required this.skippedInvalidPhotos,
    required this.missingPhotos,
    this.safetyFilePath,
  });
}

/// Parses a dated backup/safety filename and sorts newest first strictly by
/// filename stamp + collision counter (`backup-20260920-101530-2.json` > `-1` > earlier stamp),
/// never by filesystem mtime (R614-9).
List<BackupFileListItem> sortBackupEntriesNewestFirst(
  Iterable<BackupFolderFileEntry> entries, {
  String prefix = 'backup-',
}) {
  final regex = RegExp('^${RegExp.escape(prefix)}(\\d{8}-\\d{6})(?:-(\\d+))?\\.json\$');
  final parsed = <BackupFileListItem>[];
  for (final e in entries) {
    final m = regex.firstMatch(e.name);
    if (m == null) continue;
    final stamp = m.group(1)!;
    final suffix = m.group(2) != null ? (int.tryParse(m.group(2)!) ?? 1) : 1;
    parsed.add(
      BackupFileListItem(
        fileName: e.name,
        stamp: stamp,
        collisionSuffix: suffix,
        sizeBytes: e.sizeBytes,
      ),
    );
  }
  parsed.sort((a, b) {
    final stampCmp = b.stamp.compareTo(a.stamp);
    if (stampCmp != 0) return stampCmp;
    final suffixCmp = b.collisionSuffix.compareTo(a.collisionSuffix);
    if (suffixCmp != 0) return suffixCmp;
    return b.fileName.compareTo(a.fileName);
  });
  return parsed;
}

/// Handles restore preview, photo validation (R61-1), pre-restore safety copies (R62-2),
/// 5-step crash-safe atomic restore (R63-4, R66-12), startup crash recovery, and
/// Undo last restore (§Step 10).
///
/// Uses [FileExchangeService] strictly for backup folder paths (never `dart:io`),
/// and `dart:io` strictly for app-private `images/`, `images.new/`, `images.prev/`,
/// `safety/`, and `restore.pending`. Zero `double` keywords.
class BackupRestoreService {
  static const int maxRestorePhotoLongEdgePx = 2048;
  static const int maxSafetyCopiesKept = 3;
  static const Uuid _uuid = Uuid();

  final AppDatabase db;
  final FileExchangeService fileExchange;
  final String imagesRootPath;

  const BackupRestoreService({
    required this.db,
    required this.fileExchange,
    required this.imagesRootPath,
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
      final itemRows = await db.select(db.ledgerItems).get();
      final imageRows = await db.select(db.itemImages).get();
      final paymentRows = await db.select(db.payments).get();
      final retiredRows = await db.select(db.retiredIds).get();
      final auditRows = await db.select(db.recordAudit).get();

      final imagesByItem = <String, List<ItemImage>>{};
      for (final img in imageRows) {
        imagesByItem
            .putIfAbsent(img.itemId, () => [])
            .add(itemImageFromRow(img));
      }
      for (final list in imagesByItem.values) {
        list.sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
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

  /// Lists backup files in [folder] newest first by filename stamp (D64, R614-9).
  /// Reads `Backups/` first, falling back to root `''` for legacy flat folders.
  Future<List<BackupFileListItem>> listBackupFiles(BackupFolderRef folder) async {
    var raw = await fileExchange.listFiles(folder, 'Backups');
    if (raw.isEmpty) {
      raw = await fileExchange.listFiles(folder, '');
    }
    return sortBackupEntriesNewestFirst(raw);
  }

  /// Lists local safety copies under `<appData>/safety/` newest first.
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
    return sortBackupEntriesNewestFirst(entries, prefix: 'safety-');
  }

  /// Builds confirmation preview (incoming vs existing, internal-id lost counts,
  /// rounded count, re-split count & D60 totalDue delta) (R6-1, R62-2, D60).
  Future<({RestorePreview preview, ValidatedBackupImport validated})>
      preparePreviewFromJson(
    String jsonText, {
    required String sourceLabel,
    DateOnly? today,
  }) async {
    final validated = BackupSerializer.prepareImport(
      jsonText,
      today: today,
    );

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
    );

    return (preview: preview, validated: validated);
  }

  /// Restores from a backup folder file or data-only JSON string using the
  /// 5-step crash-safe sequence (R61-1, R62-2, R63-4, R66-12).
  Future<RestoreOutcome> executeRestore({
    required ValidatedBackupImport validated,
    BackupFolderRef? folder,
    Directory? undoImagesSourceDir,
    bool cancelBeforeCommit = false,
    Future<void> Function()? testFailureInsideTransaction,
    bool simulateCrashAfterCommitBeforeSwap = false,
  }) async {
    final nowDt = Clock.nowUtc();
    final nowEpoch = Clock.nowUtcEpoch();

    // 0. Write pre-restore safety copy into <appData>/safety/ (last 3 kept)
    final safetyPath = await _writeSafetyCopy(nowDt);

    // 1. Stage validated photos into images.new/
    final staged = await _stagePhotosIntoImagesNew(
      validated: validated,
      folder: folder,
      undoImagesSourceDir: undoImagesSourceDir,
    );

    // 2. Write restore.pending with random token
    final token = _generateToken();
    final pendingFile = File(pendingMarkerPath);
    await pendingFile.parent.create(recursive: true);
    await pendingFile.writeAsString(token, flush: true);

    try {
      if (cancelBeforeCommit) {
        throw StateError('Restore cancelled before database commit');
      }

      // 3. Replace-all transaction with snapshot, two-pass links, retired_ids, audit, and token
      final txCounts = await _runReplaceAllTransaction(
        validated: staged.sanitizedImport,
        restoreToken: token,
        nowEpoch: nowEpoch,
        skippedInvalidPhotos: staged.skippedInvalidCount,
        missingPhotos: staged.missingCount,
        testFailureInsideTransaction: testFailureInsideTransaction,
      );

      if (simulateCrashAfterCommitBeforeSwap) {
        // Test hook leaving restore.pending & images.new/ behind for startup recovery test (R63-4)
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
        );
      }

      // 4. Swap folders: images/ -> images.prev/, images.new/ -> images/
      await _swapStagedImages();

      // 5. Delete restore.pending
      if (await pendingFile.exists()) {
        await pendingFile.delete();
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
      );
    } catch (_) {
      // Failed or cancelled before commit: delete images.new/ and restore.pending at once (R66-12)
      await _deleteDirIfExists(imagesNewPath);
      if (await pendingFile.exists()) {
        try {
          await pendingFile.delete();
        } catch (_) {}
      }
      rethrow;
    }
  }

  /// Restores from a local safety copy (newest also restores `images.prev/`, older
  /// safety copies restore data-only and report missing photos). Always writes its
  /// own pre-restore safety copy first so Undo can itself be undone (R62-2).
  Future<RestoreOutcome> undoRestoreFromSafety(
    String safetyFileName, {
    DateOnly? today,
  }) async {
    final copies = await listSafetyCopies();
    final isNewestSafety =
        copies.isNotEmpty && copies.first.fileName == safetyFileName;

    final jsonText =
        await File(p.join(safetyDirPath, safetyFileName)).readAsString();
    final prepared = await preparePreviewFromJson(
      jsonText,
      sourceLabel: safetyFileName,
      today: today,
    );

    final prevDir = Directory(imagesPrevPath);
    final usePrevImages = isNewestSafety && await prevDir.exists();

    return executeRestore(
      validated: prepared.validated,
      undoImagesSourceDir: usePrevImages ? prevDir : null,
    );
  }

  /// Runs at startup BEFORE `sweepOrphans()` and before any screen reads photos (R63-4).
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
      // Database committed -> idempotently finish folder swap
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
      // If images.new/ already missing, swap already completed prior to crash
    } else {
      // Database did NOT commit -> discard images.new/ and keep old images/
      if (await imagesNewDir.exists()) {
        await imagesNewDir.delete(recursive: true);
      }
    }

    if (await pendingFile.exists()) {
      await pendingFile.delete();
    }
  }

  Future<String> _writeSafetyCopy(DateTime nowDt) async {
    final dir = Directory(safetyDirPath);
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    final snapshot = await readFullSnapshot(db);
    final jsonText = BackupSerializer.encodeSnapshot(
      snapshot,
      exportedAtUtc: nowDt.toUtc(),
    );

    final baseName = 'safety-${backupStamp(nowDt)}.json';
    var targetName = baseName;
    if (await File(p.join(safetyDirPath, targetName)).exists()) {
      int suffix = 2;
      while (await File(
        p.join(safetyDirPath, 'safety-${backupStamp(nowDt)}-$suffix.json'),
      ).exists()) {
        suffix++;
      }
      targetName = 'safety-${backupStamp(nowDt)}-$suffix.json';
    }
    final outFile = File(p.join(safetyDirPath, targetName));
    await outFile.writeAsString(jsonText, flush: true);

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

  Future<({
    ValidatedBackupImport sanitizedImport,
    int acceptedCount,
    int skippedInvalidCount,
    int missingCount,
  })> _stagePhotosIntoImagesNew({
    required ValidatedBackupImport validated,
    BackupFolderRef? folder,
    Directory? undoImagesSourceDir,
  }) async {
    await _deleteDirIfExists(imagesNewPath);
    final newRoot = Directory(imagesNewPath);
    await newRoot.create(recursive: true);
    await Directory(p.join(imagesNewPath, PhotoFolder.borrowers.dirName))
        .create(recursive: true);
    await Directory(p.join(imagesNewPath, PhotoFolder.ornaments.dirName))
        .create(recursive: true);
    await Directory(p.join(imagesNewPath, 'thumbs')).create(recursive: true);

    int accepted = 0;
    int skippedInvalid = 0;
    int missing = 0;

    // Cache valid photo filenames listed in backup folder (if folder restore, D64)
    Map<String, BackupFolderFileEntry>? folderBorrowerFiles;
    Map<String, BackupFolderFileEntry>? folderOrnamentFiles;
    var borrowerSubfolder = 'Photos/${PhotoFolder.borrowers.dirName}';
    var ornamentSubfolder = 'Photos/${PhotoFolder.ornaments.dirName}';
    if (folder != null) {
      var bList = await fileExchange.listFiles(folder, borrowerSubfolder);
      if (bList.isEmpty) {
        final legacyList = await fileExchange.listFiles(
          folder,
          'images/${PhotoFolder.borrowers.dirName}',
        );
        if (legacyList.isNotEmpty) {
          bList = legacyList;
          borrowerSubfolder = 'images/${PhotoFolder.borrowers.dirName}';
        }
      }
      var oList = await fileExchange.listFiles(folder, ornamentSubfolder);
      if (oList.isEmpty) {
        final legacyList = await fileExchange.listFiles(
          folder,
          'images/${PhotoFolder.ornaments.dirName}',
        );
        if (legacyList.isNotEmpty) {
          oList = legacyList;
          ornamentSubfolder = 'images/${PhotoFolder.ornaments.dirName}';
        }
      }
      folderBorrowerFiles = {for (final f in bList) f.name: f};
      folderOrnamentFiles = {for (final f in oList) f.name: f};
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
      final folderName = parts[0];
      final fileName = parts[1];

      Uint8List? rawBytes;
      if (undoImagesSourceDir != null) {
        final srcFile = File(p.join(undoImagesSourceDir.path, folderName, fileName));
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
        final map = folderName == PhotoFolder.borrowers.dirName
            ? folderBorrowerFiles!
            : folderOrnamentFiles!;
        final meta = map[fileName];
        if (meta == null) {
          missing++;
          return null;
        }
        if (meta.sizeBytes > PhotoCaps.maxFileSizeBytes) {
          skippedInvalid++;
          return null;
        }
        final readSubdir = folderName == PhotoFolder.borrowers.dirName
            ? borrowerSubfolder
            : ornamentSubfolder;
        rawBytes = await fileExchange.readBytes(
          folder,
          readSubdir,
          fileName,
        );
      } else {
        // Data-only JSON import (no photos available)
        if (validated.expectedPhotoRelativePaths.isNotEmpty) {
          missing++;
        }
        return null;
      }

      if (rawBytes.length > PhotoCaps.maxFileSizeBytes) {
        skippedInvalid++;
        return null;
      }

      // Header-only JPEG + <= 2,048 px check (zero pixel decode, R61-1, D40)
      if (ImageHeaderParser.validateRestoredBackupPhoto(rawBytes) == null) {
        skippedInvalid++;
        return null;
      }

      final destFile = File(p.join(imagesNewPath, folderName, fileName));
      await destFile.writeAsBytes(rawBytes, flush: true);
      accepted++;
      return normalized;
    }

    final updatedBorrowers = <Borrower>[];
    for (final b in validated.borrowers) {
      if (b.photoFile == null || b.photoFile!.trim().isEmpty) {
        updatedBorrowers.add(b);
        continue;
      }
      final okPath = await stageOne(
        b.photoFile!,
        defaultFolder: PhotoFolder.borrowers,
      );
      updatedBorrowers.add(
        okPath != null
            ? b.copyWith(photoFile: okPath)
            : b.copyWith(clearPhotoFile: true),
      );
    }

    final updatedRecords = <LedgerRecord>[];
    for (final rec in validated.records) {
      final updatedItems = <LedgerItem>[];
      for (final item in rec.items) {
        final okImages = <ItemImage>[];
        for (final img in item.images) {
          final okPath = await stageOne(
            img.file,
            defaultFolder: PhotoFolder.ornaments,
          );
          if (okPath != null) {
            okImages.add(
              ItemImage(
                id: img.id,
                itemId: img.itemId,
                file: okPath,
                createdAt: img.createdAt,
                sortOrder: img.sortOrder,
              ),
            );
          }
        }
        updatedItems.add(item.copyWith(images: okImages));
      }
      updatedRecords.add(rec.copyWith(items: updatedItems));
    }

    final sanitized = ValidatedBackupImport(
      sourceVersion: validated.sourceVersion,
      hasInternalIds: validated.hasInternalIds,
      exportedAt: validated.exportedAt,
      settingsDto: validated.settingsDto,
      settingsDefaultRateBp: validated.settingsDefaultRateBp,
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
    );

    return (
      sanitizedImport: sanitized,
      acceptedCount: accepted,
      skippedInvalidCount: skippedInvalid,
      missingCount: missing,
    );
  }

  Future<({int lostRecords, int lostPayments, int linksSetToNull})>
      _runReplaceAllTransaction({
    required ValidatedBackupImport validated,
    required String restoreToken,
    required int nowEpoch,
    required int skippedInvalidPhotos,
    required int missingPhotos,
    Future<void> Function()? testFailureInsideTransaction,
  }) {
    return db.transaction(() async {
      // 1. Read snapshot BEFORE deleting (R617-4)
      final snapBorrowers = await db.select(db.borrowers).get();
      final snapLenders = await db.select(db.lenders).get();
      final snapRecords = await db.select(db.records).get();
      final snapPayments = await db.select(db.payments).get();
      final existingSettings = await (db.select(db.settings)
            ..where((s) => s.id.equals(1)))
          .getSingleOrNull();

      // 2. Delete children first
      await db.delete(db.itemImages).go();
      await db.delete(db.payments).go();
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

      // 3. Replace settings & itemRates ONLY when backup carries them
      if (validated.settingsDto != null &&
          validated.settingsDefaultRateBp != null) {
        final sDto = validated.settingsDto!;
        final normalizedPhone = normalizeOptionalText(sDto.phone);
        if (existingSettings == null) {
          await db.into(db.settings).insert(
                SettingsCompanion.insert(
                  id: const Value(1),
                  name: Value(sDto.name),
                  phone: Value(normalizedPhone),
                  address: Value(sDto.address),
                  defaultInterestRate: Value(validated.settingsDefaultRateBp!),
                  restoreToken: Value(restoreToken),
                  dataRevision: const Value(1),
                ),
              );
        } else {
          await (db.update(db.settings)..where((s) => s.id.equals(1))).write(
            SettingsCompanion(
              name: Value(sDto.name),
              phone: Value(normalizedPhone),
              address: Value(sDto.address),
              defaultInterestRate: Value(validated.settingsDefaultRateBp!),
              restoreToken: Value(restoreToken),
              dataRevision: Value(existingSettings.dataRevision + 1),
            ),
          );
        }
      } else {
        if (existingSettings == null) {
          await db.into(db.settings).insert(
                SettingsCompanion.insert(
                  id: const Value(1),
                  restoreToken: Value(restoreToken),
                  dataRevision: const Value(1),
                ),
              );
        } else {
          await (db.update(db.settings)..where((s) => s.id.equals(1))).write(
            SettingsCompanion(
              restoreToken: Value(restoreToken),
              dataRevision: Value(existingSettings.dataRevision + 1),
            ),
          );
        }
      }

      if (validated.itemRates != null) {
        await db.delete(db.itemRates).go();
        for (final rate in validated.itemRates!) {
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

      // 4. Insert borrowers, lenders, records (linkedRecordId null), items (sourceItemId null), images, payments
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
        await db.into(db.records).insert(
              RecordsCompanion.insert(
                id: r.id,
                transactionId: r.transactionId,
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

        for (final item in r.items) {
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
      }

      // Optional failure hook for R66-12 crash/rollback verification
      if (testFailureInsideTransaction != null) {
        await testFailureInsideTransaction();
      }

      // 5. Second pass setting linkedRecordId and sourceItemId (null + count if target absent R63-3)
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

      // 6. Insert backup's retiredIds first (insertOrIgnore, R614-2)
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

      // 7. Insert snapshot missing IDs into retiredIds (R61-8, R614-2) & count lost rows
      final incomingBorrowerIds = {for (final b in validated.borrowers) b.id};
      final incomingLenderIds = {for (final l in validated.lenders) l.id};
      final incomingPayIds = {
        for (final r in validated.records)
          for (final pay in r.payments) pay.id,
      };
      final incomingTxIds = {
        for (final r in validated.records) r.transactionId,
      };
      final incomingPayDisplayIds = {
        for (final r in validated.records)
          for (final pay in r.payments) pay.paymentId,
      };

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

      int lostRecords = 0;
      for (final r in snapRecords) {
        final isLost = validated.hasInternalIds
            ? !importedRecordIds.contains(r.id)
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

      int lostPayments = 0;
      for (final pay in snapPayments) {
        final isLost = validated.hasInternalIds
            ? !incomingPayIds.contains(pay.id)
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

      // 8. Restore audit entries when carried by backup
      if (validated.auditEntries != null) {
        for (final a in validated.auditEntries!) {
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
                ),
              );
        }
      }

      // 9. Append ONE restore History entry with Step 4 / Step 10 summary counts
      final historyPayload = jsonEncode(<String, Object?>{
        'restored': validated.records.length,
        'restoredBorrowers': validated.borrowers.length,
        'restoredLenders': validated.lenders.length,
        'restoredPayments': validated.totalPaymentCount,
        'lostRecords': lostRecords,
        'lostPayments': lostPayments,
        'linksSetToNull': linksSetToNull,
        'resplitActiveRecords': validated.resplitActiveRecordCount,
        'beforeTotalDue': validated.beforeTotalDue.toExportNum(),
        'afterTotalDue': validated.afterTotalDue.toExportNum(),
        'deltaTotalDue': validated.deltaTotalDue.toExportNum(),
        'settledSplitMismatches': validated.settledSplitMismatchCount,
        'skippedPhotos': skippedInvalidPhotos,
        'missingPhotos': missingPhotos,
        'exportedAt': validated.exportedAt,
      });

      await db.into(db.recordAudit).insert(
            RecordAuditCompanion.insert(
              id: _uuid.v4(),
              entityKind: AuditEntityKind.record,
              entityId: restoreToken,
              recordDisplayId: validated.sourceVersion?.toString() ?? 'legacy',
              action: AuditAction.restore,
              changedAt: nowEpoch,
              newValue: Value(historyPayload),
            ),
          );

      return (
        lostRecords: lostRecords,
        lostPayments: lostPayments,
        linksSetToNull: linksSetToNull,
      );
    });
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
