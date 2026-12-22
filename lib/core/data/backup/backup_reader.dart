import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:drift/drift.dart';
import 'package:path/path.dart' as p;

import '../../clock/clock.dart';
import '../../domain/app_settings.dart';
import '../../domain/audit_entry.dart';
import '../../domain/backup_models.dart';
import '../../domain/caps.dart';
import '../../domain/date_only.dart';
import '../../domain/enums.dart';
import '../../domain/exceptions.dart';
import '../../domain/ledger_item.dart' as domain_item;
import '../../domain/ledger_record.dart';
import '../../domain/party.dart' as domain_party;
import '../../domain/payment.dart' as domain_pay;
import '../../domain/photo_store.dart';
import '../../domain/record_type.dart';
import '../../domain/retired_id.dart';
import '../../engine/ledger_engine.dart';
import '../audit_chain.dart';
import '../database/database.dart';
import '../repositories/drift_mappers.dart';
import 'backup_decode.dart';
import 'backup_dtos.dart';
import 'backup_envelope.dart';
import 'backup_keyinfo.dart';
import 'backup_manifest.dart';
import 'backup_serializer.dart';

/// Metadata produced by [BackupStreamWriter.writeSnapshotToFile] inside one DB transaction.
class StreamedExportResult {
  const StreamedExportResult({
    required this.dataRevision,
    required this.manifest,
    required this.tally,
    required this.hasAnyData,
    required this.referencedPhotos,
  });

  final int dataRevision;
  final BackupManifest manifest;
  final ManifestCountsTally tally;
  final bool hasAnyData;
  final List<({String relativePath, PhotoFolder folder})> referencedPhotos;
}

/// Summary returned by [BackupReader.validateStreamedV17File] (Pass 1, D107).
class StreamedV17Pass1Summary {
  const StreamedV17Pass1Summary({
    required this.sourceVersion,
    required this.exportedAt,
    required this.tally,
    required this.hasManifest,
    required this.manifest,
    required this.settingsDto,
    required this.settingsDefaultRateBp,
    required this.resolvedDefaultItemCategory,
    required this.hasItemRates,
    required this.hasAuditLog,
    required this.auditChainResult,
    required this.auditChainTipId,
    required this.incomingBorrowerIds,
    required this.incomingLenderIds,
    required this.incomingRecordIds,
    required this.incomingItemIds,
    required this.incomingPaymentIds,
    required this.incomingAdvanceIds,
    required this.expectedPhotoPaths,
    required this.resplitActiveRecordCount,
    required this.beforeTotalDue,
    required this.afterTotalDue,
    required this.settledSplitMismatchCount,
  });

  final BackupSemVer sourceVersion;
  final String? exportedAt;
  final ManifestCountsTally tally;
  final bool hasManifest;
  final BackupManifest? manifest;
  final BackupSettings? settingsDto;
  final int? settingsDefaultRateBp;
  final String? resolvedDefaultItemCategory;
  final bool hasItemRates;
  final bool hasAuditLog;
  final AuditChainVerificationResult auditChainResult;
  final String? auditChainTipId;
  final Set<String> incomingBorrowerIds;
  final Set<String> incomingLenderIds;
  final Set<String> incomingRecordIds;
  final Set<String> incomingItemIds;
  final Set<String> incomingPaymentIds;
  final Set<String> incomingAdvanceIds;
  final Set<String> expectedPhotoPaths;
  final int resplitActiveRecordCount;
  final Money beforeTotalDue;
  final Money afterTotalDue;
  final int settledSplitMismatchCount;

  Money get deltaTotalDue => Money(afterTotalDue.paise - beforeTotalDue.paise);
}

String _hexDigest(List<int> bytes) {
  final sb = StringBuffer();
  for (final b in bytes) {
    sb.write(b.toRadixString(16).padLeft(2, '0'));
  }
  return sb.toString();
}

/// Streams a full 1.7 backup directly to [destJsonFile] in 500-row batches inside
/// ONE read transaction, computing `payloadSha256` and `BackupManifest` on the fly
/// so neither the JSON nor the full audit log is ever held whole in RAM (D84, D86, D95).
abstract final class BackupStreamWriter {
  static const int batchSize = 500;

  static Future<StreamedExportResult> writeSnapshotToFile({
    required AppDatabase db,
    required File destJsonFile,
    required DateTime exportedAtUtc,
  }) async {
    await destJsonFile.parent.create(recursive: true);
    final sink = destJsonFile.openWrite();
    final hashSink = Sha256().newHashSink();

    void writeRaw(String text) {
      final bytes = utf8.encode(text);
      sink.add(bytes);
      hashSink.add(bytes);
    }

    var dataRevision = 0;
    var borrowerCount = 0;
    var lenderCount = 0;
    var recordCount = 0;
    var itemCount = 0;
    var itemImageCount = 0;
    var paymentCount = 0;
    var advanceCount = 0;
    var auditCount = 0;
    var retiredIdCount = 0;
    var principalSumPaise = 0;
    var advanceAmountSumPaise = 0;
    var paymentAmountSumPaise = 0;
    var interestPaidSumPaise = 0;
    final seenPhotos = <String>{};
    final referencedPhotos = <({String relativePath, PhotoFolder folder})>[];

    try {
      await db.transaction(() async {
        final settingsRow = await (db.select(db.settings)
              ..where((s) => s.id.equals(1)))
            .getSingleOrNull();
        dataRevision = settingsRow?.dataRevision ?? 0;
        final AppSettings? s =
            settingsRow != null ? settingsFromRow(settingsRow) : null;

        writeRaw(
          '{"backupVersion":${jsonEncode(BackupSerializer.currentVersion)}'
          ',"exportedAt":${jsonEncode(exportedAtUtc.toUtc().toIso8601String())}',
        );

        if (s != null) {
          final dto = BackupSettings(
            name: s.name,
            phone: s.phone,
            address: s.address,
            defaultInterestRate: bpToExportPercent(s.defaultInterestRate),
            defaultItemCategory: s.defaultItemCategory,
          );
          writeRaw(',"settings":${jsonEncode(dto.toJson())}');
        }

        // itemRates (PK order, batched)
        writeRaw(',"itemRates":[');
        var firstRate = true;
        String? lastRateId;
        while (true) {
          final q = db.select(db.itemRates)
            ..orderBy([(r) => OrderingTerm.asc(r.id)])
            ..limit(batchSize);
          if (lastRateId != null) {
            q.where((r) => r.id.isBiggerThanValue(lastRateId!));
          }
          final rows = await q.get();
          if (rows.isEmpty) break;
          lastRateId = rows.last.id;
          for (final row in rows) {
            final r = itemRateFromRow(row);
            final dto = BackupItemRate(
              id: r.id,
              itemCategory: r.itemCategory,
              ratePerUnit: r.ratePerUnit.toExportNum(),
              effectiveDate: r.effectiveDate.toBackupString(),
              updatedAt: r.updatedAt,
            );
            if (!firstRate) writeRaw(',');
            firstRate = false;
            writeRaw(jsonEncode(dto.toJson()));
          }
          if (rows.length < batchSize) break;
        }
        writeRaw(']');

        // borrowers (PK order, batched)
        writeRaw(',"borrowers":[');
        var firstBorrower = true;
        String? lastBorrowerId;
        while (true) {
          final q = db.select(db.borrowers)
            ..orderBy([(b) => OrderingTerm.asc(b.id)])
            ..limit(batchSize);
          if (lastBorrowerId != null) {
            q.where((b) => b.id.isBiggerThanValue(lastBorrowerId!));
          }
          final rows = await q.get();
          if (rows.isEmpty) break;
          lastBorrowerId = rows.last.id;
          for (final row in rows) {
            final b = borrowerFromRow(row);
            borrowerCount++;
            final photo =
                b.photoFile != null && b.photoFile!.trim().isNotEmpty
                    ? b.photoFile
                    : null;
            if (photo != null && seenPhotos.add(photo)) {
              referencedPhotos
                  .add((relativePath: photo, folder: PhotoFolder.borrowers));
            }
            final dto = BackupBorrower(
              id: b.id,
              displayId: b.displayId,
              name: b.name,
              phone: b.phone,
              address: b.address ?? '',
              photoFile: photo,
              createdAt: b.createdAt,
              updatedAt: b.updatedAt,
            );
            if (!firstBorrower) writeRaw(',');
            firstBorrower = false;
            writeRaw(jsonEncode(dto.toJson()));
          }
          if (rows.length < batchSize) break;
        }
        writeRaw(']');

        // lenders (PK order, batched)
        writeRaw(',"lenders":[');
        var firstLender = true;
        String? lastLenderId;
        while (true) {
          final q = db.select(db.lenders)
            ..orderBy([(l) => OrderingTerm.asc(l.id)])
            ..limit(batchSize);
          if (lastLenderId != null) {
            q.where((l) => l.id.isBiggerThanValue(lastLenderId!));
          }
          final rows = await q.get();
          if (rows.isEmpty) break;
          lastLenderId = rows.last.id;
          for (final row in rows) {
            final l = lenderFromRow(row);
            lenderCount++;
            final dto = BackupLender(
              id: l.id,
              displayId: l.displayId,
              lenderType: l.lenderType == LenderType.institution
                  ? 'institution'
                  : 'individual',
              name: l.name,
              phone: l.phone,
              institutionDetails: l.institutionDetails,
              createdAt: l.createdAt,
              updatedAt: l.updatedAt,
            );
            if (!firstLender) writeRaw(',');
            firstLender = false;
            writeRaw(jsonEncode(dto.toJson()));
          }
          if (rows.length < batchSize) break;
        }
        writeRaw(']');

        // records (PK order, 500-row batches with items, images, payments)
        writeRaw(',"records":[');
        var firstRecord = true;
        String? lastRecordId;
        while (true) {
          final q = db.select(db.records)
            ..orderBy([(r) => OrderingTerm.asc(r.id)])
            ..limit(batchSize);
          if (lastRecordId != null) {
            q.where((r) => r.id.isBiggerThanValue(lastRecordId!));
          }
          final recRows = await q.get();
          if (recRows.isEmpty) break;
          lastRecordId = recRows.last.id;

          final batchIds = [for (final r in recRows) r.id];
          final batchItems = await (db.select(db.ledgerItems)
                ..where((i) => i.recordId.isIn(batchIds))
                ..orderBy([
                  (i) => OrderingTerm.asc(i.sortOrder),
                  (i) => OrderingTerm.asc(i.id),
                ]))
              .get();

          final batchItemIds = [for (final i in batchItems) i.id];
          final batchImages = <ItemImage>[];
          const imgChunk = 400;
          for (var i = 0; i < batchItemIds.length; i += imgChunk) {
            final slice = batchItemIds.sublist(
              i,
              i + imgChunk > batchItemIds.length
                  ? batchItemIds.length
                  : i + imgChunk,
            );
            final part = await (db.select(db.itemImages)
                  ..where((img) => img.itemId.isIn(slice))
                  ..orderBy([
                    (img) => OrderingTerm.asc(img.sortOrder),
                    (img) => OrderingTerm.asc(img.id),
                  ]))
                .get();
            batchImages.addAll(part);
          }

          final batchPayments = await (db.select(db.payments)
                ..where((pay) => pay.recordId.isIn(batchIds))
                ..orderBy([(pay) => OrderingTerm.asc(pay.id)]))
              .get();

          final imgsByItem = <String, List<domain_party.ItemImage>>{};
          for (final img in batchImages) {
            imgsByItem
                .putIfAbsent(img.itemId, () => [])
                .add(itemImageFromRow(img));
          }
          final itemsByRec = <String, List<domain_item.LedgerItem>>{};
          for (final it in batchItems) {
            itemsByRec.putIfAbsent(it.recordId, () => []).add(
                  ledgerItemFromRow(it, imgsByItem[it.id] ?? const []),
                );
          }
          final paysByRec = <String, List<domain_pay.Payment>>{};
          for (final pay in batchPayments) {
            paysByRec
                .putIfAbsent(pay.recordId, () => [])
                .add(paymentFromRow(pay));
          }

          for (final row in recRows) {
            final r = recordFromRows(
              row: row,
              items: itemsByRec[row.id] ?? const [],
              payments: paysByRec[row.id] ?? const [],
            );
            recordCount++;
            principalSumPaise =
                safeAdd(principalSumPaise, r.principalAmount.paise);
            itemCount += r.items.length;
            paymentCount += r.payments.length;

            final dtoItems = <BackupItem>[];
            for (final item in r.items) {
              itemImageCount += item.images.length;
              for (final img in item.images) {
                if (img.file.trim().isNotEmpty && seenPhotos.add(img.file)) {
                  referencedPhotos.add(
                    (relativePath: img.file, folder: PhotoFolder.ornaments),
                  );
                }
              }
              dtoItems.add(
                BackupItem(
                  id: item.id,
                  recordId: item.recordId,
                  name: item.name,
                  itemCategory: item.itemCategory,
                  description: item.description,
                  weight: mgToExportGrams(item.weightMg),
                  purity: bpToExportPercent(item.purityBp),
                  rate: item.rate.toExportNum(),
                  itemValue: item.itemValue.toExportNum(),
                  lendPercentage: bpToExportPercent(item.lendPercentageBp),
                  lendableAmount: item.lendableAmount.toExportNum(),
                  sourceItemId: item.sourceItemId,
                  sortOrder: item.sortOrder,
                  images: [
                    for (final img in item.images)
                      BackupItemImage(
                        id: img.id,
                        itemId: img.itemId,
                        file: img.file,
                        createdAt: img.createdAt,
                        sortOrder: img.sortOrder,
                      ),
                  ],
                ),
              );
            }

            final dtoPayments = <BackupPayment>[];
            for (final pay in r.payments) {
              paymentAmountSumPaise =
                  safeAdd(paymentAmountSumPaise, pay.amount.paise);
              interestPaidSumPaise =
                  safeAdd(interestPaidSumPaise, pay.interestPaid.paise);
              dtoPayments.add(
                BackupPayment(
                  id: pay.id,
                  recordId: pay.recordId,
                  amount: pay.amount.toExportNum(),
                  date: pay.date.toBackupString(),
                  notes: pay.notes,
                  interestPaid: pay.interestPaid.toExportNum(),
                  principalPaid: pay.principalPaid.toExportNum(),
                  paymentId: pay.paymentId,
                ),
              );
            }

            final recDto = BackupRecord(
              id: r.id,
              transactionId: r.transactionId,
              type: r.type.toWireString(),
              borrowerId: r.borrowerId,
              lenderId: r.lenderId,
              startDate: r.startDate.toBackupString(),
              principalAmount: r.principalAmount.toExportNum(),
              interestRate: bpToExportPercent(r.interestRate),
              endDate: r.endDate != null ? r.endDate!.toBackupString() : '',
              status: r.status.name,
              settledDate: r.settledDate?.toBackupString(),
              calculatedInterest: r.calculatedInterest?.toExportNum(),
              linkedRecordId: r.linkedRecordId,
              createdAt: r.createdAt,
              updatedAt: r.updatedAt,
              items: dtoItems,
              payments: dtoPayments,
            );
            if (!firstRecord) writeRaw(',');
            firstRecord = false;
            writeRaw(jsonEncode(recDto.toJson()));
          }
          if (recRows.length < batchSize) break;
        }
        writeRaw(']');

        // advances (top-level 1.7 key, PK order, 500-row batches, D95)
        writeRaw(',"advances":[');
        var firstAdvance = true;
        String? lastAdvanceId;
        while (true) {
          final q = db.select(db.advances)
            ..orderBy([(a) => OrderingTerm.asc(a.id)])
            ..limit(batchSize);
          if (lastAdvanceId != null) {
            q.where((a) => a.id.isBiggerThanValue(lastAdvanceId!));
          }
          final rows = await q.get();
          if (rows.isEmpty) break;
          lastAdvanceId = rows.last.id;
          for (final row in rows) {
            final adv = advanceFromRow(row);
            advanceCount++;
            advanceAmountSumPaise =
                safeAdd(advanceAmountSumPaise, adv.amount.paise);
            final dto = BackupAdvance(
              id: adv.id,
              recordId: adv.recordId,
              advanceId: adv.advanceId,
              amount: adv.amount.toExportNum(),
              date: adv.date.toIsoDateString(),
              notes: adv.notes,
              createdAt: adv.createdAt,
            );
            if (!firstAdvance) writeRaw(',');
            firstAdvance = false;
            writeRaw(jsonEncode(dto.toJson()));
          }
          if (rows.length < batchSize) break;
        }
        writeRaw(']');

        // retiredIds (sorted by kind, displayId)
        writeRaw(',"retiredIds":[');
        final retiredRows = await (db.select(db.retiredIds)
              ..orderBy([
                (r) => OrderingTerm.asc(r.kind),
                (r) => OrderingTerm.asc(r.displayId),
              ]))
            .get();
        for (var i = 0; i < retiredRows.length; i++) {
          final ret = retiredRows[i];
          retiredIdCount++;
          final dto = BackupRetiredId(
            kind: ret.kind.value,
            displayId: ret.displayId,
            retiredAt: ret.retiredAt,
          );
          if (i > 0) writeRaw(',');
          writeRaw(jsonEncode(dto.toJson()));
        }
        writeRaw(']');

        // auditLog (PK order, 500-row batches — never loaded whole, D86)
        writeRaw(',"auditLog":[');
        var firstAudit = true;
        String? lastAuditId;
        while (true) {
          final q = db.select(db.recordAudit)
            ..orderBy([(a) => OrderingTerm.asc(a.id)])
            ..limit(batchSize);
          if (lastAuditId != null) {
            q.where((a) => a.id.isBiggerThanValue(lastAuditId!));
          }
          final rows = await q.get();
          if (rows.isEmpty) break;
          lastAuditId = rows.last.id;
          for (final row in rows) {
            final a = auditEntryFromRow(row);
            auditCount++;
            final dto = BackupAuditEntry(
              id: a.id,
              entityKind: a.entityKind.name,
              entityId: a.entityId,
              recordDisplayId: a.recordDisplayId,
              action: a.action.name,
              changedAt: a.changedAt,
              oldValue: a.oldValue,
              newValue: a.newValue,
              prevHash: a.prevHash,
              hash: a.hash.isEmpty ? null : a.hash,
            );
            if (!firstAudit) writeRaw(',');
            firstAudit = false;
            writeRaw(jsonEncode(dto.toJson()));
          }
          if (rows.length < batchSize) break;
        }
        writeRaw(']');
      });

      // Finalize streaming SHA-256 over exact prefix bytes before `,"manifest":{` (D84)
      hashSink.close();
      final digest = await hashSink.hash();
      final shaHex = _hexDigest(digest.bytes);

      final manifest = BackupManifest(
        borrowerCount: borrowerCount,
        lenderCount: lenderCount,
        recordCount: recordCount,
        itemCount: itemCount,
        itemImageCount: itemImageCount,
        paymentCount: paymentCount,
        advanceCount: advanceCount,
        auditCount: auditCount,
        retiredIdCount: retiredIdCount,
        principalSumPaise: principalSumPaise,
        advanceAmountSumPaise: advanceAmountSumPaise,
        paymentAmountSumPaise: paymentAmountSumPaise,
        interestPaidSumPaise: interestPaidSumPaise,
        dataRevision: dataRevision,
        payloadSha256: shaHex,
      );

      sink.add(utf8.encode(',"manifest":${jsonEncode(manifest.toJson())}}'));
      await sink.flush();

      return StreamedExportResult(
        dataRevision: dataRevision,
        manifest: manifest,
        tally: ManifestCountsTally(
          borrowerCount: borrowerCount,
          lenderCount: lenderCount,
          recordCount: recordCount,
          itemCount: itemCount,
          itemImageCount: itemImageCount,
          paymentCount: paymentCount,
          advanceCount: advanceCount,
          auditCount: auditCount,
          retiredIdCount: retiredIdCount,
          principalSumPaise: principalSumPaise,
          advanceAmountSumPaise: advanceAmountSumPaise,
          paymentAmountSumPaise: paymentAmountSumPaise,
          interestPaidSumPaise: interestPaidSumPaise,
        ),
        hasAnyData: borrowerCount > 0 || lenderCount > 0 || recordCount > 0,
        referencedPhotos: referencedPhotos,
      );
    } finally {
      await sink.close();
    }
  }
}

/// Result of unwrapping a backup file on disk (envelope / gzip / plain) into a
/// readable plain UTF-8 JSON file on disk without holding the whole file in RAM (D107).
class UnwrappedBackupFile {
  const UnwrappedBackupFile({
    required this.plainJsonFile,
    required this.deleteAfterUse,
    required this.wireFormat,
  });

  final File plainJsonFile;
  final bool deleteAfterUse;
  final BackupWireFormat wireFormat;

  Future<void> dispose() async {
    if (!deleteAfterUse) return;
    try {
      if (await plainJsonFile.exists()) {
        await plainJsonFile.delete();
      }
    } on Object {}
  }
}

/// Normative D107 streamed backup reader for read-back, restore, and data-only import.
///
/// - Streamable `1.7` files (fixed top-level key order written by this app): read in
///   500-row batches with streaming SHA-256 verification, zero full-tree `jsonDecode`.
/// - Older (`1.1..1.6`) or non-canonical files: guarded by the 32 MB limit
///   (`LedgerCaps.maxLegacyImportFileBytes`) before whole-file legacy decode.
abstract final class BackupReader {
  static const int batchSize = 500;
  static const String _v17Prefix = '{"backupVersion":"1.7",';
  static final List<int> _manifestMarker = utf8.encode(',"manifest":{');

  /// Unwraps [sourceFile] (`.mlbak`, `.gz`, or plain `.json`) to a plain UTF-8 JSON
  /// file in [cacheDir] using bounded streaming I/O (D83, D86, D107).
  static Future<UnwrappedBackupFile> unwrapToPlainJsonFile({
    required File sourceFile,
    required Directory cacheDir,
    UnlockedBackupMasterKey? decryptionKey,
    Future<UnlockedBackupMasterKey?> Function()? readStoredMasterKey,
    Future<BackupKeyInfoFile?> Function()? readFolderKeyInfo,
  }) async {
    final raf = await sourceFile.open();
    final Uint8List head;
    try {
      head = await raf.read(BackupEnvelopeCodec.headerLength);
    } finally {
      await raf.close();
    }

    final format = BackupEnvelopeCodec.detectFormat(head);
    switch (format) {
      case BackupWireFormat.plainJson:
        return UnwrappedBackupFile(
          plainJsonFile: sourceFile,
          deleteAfterUse: false,
          wireFormat: format,
        );

      case BackupWireFormat.gzipJson:
        await cacheDir.create(recursive: true);
        final outFile = File(
          p.join(
            cacheDir.path,
            'gunzip_${Clock.nowUtcEpoch()}_${sourceFile.hashCode}.json',
          ),
        );
        final sink = outFile.openWrite();
        try {
          await sink.addStream(sourceFile.openRead().transform(gzip.decoder));
          await sink.flush();
          await sink.close();
        } on Object catch (e) {
          await sink.close();
          if (await outFile.exists()) await outFile.delete();
          throw BackupDamagedException('gzip_stream_decode_failed: $e');
        }
        return UnwrappedBackupFile(
          plainJsonFile: outFile,
          deleteAfterUse: true,
          wireFormat: format,
        );

      case BackupWireFormat.envelopeV1:
        final header = BackupEnvelopeCodec.parseHeader(head);
        var key = decryptionKey;
        if (key == null || key.keyIdHex != header.keyIdHex) {
          final stored = await readStoredMasterKey?.call();
          if (stored != null && stored.keyIdHex == header.keyIdHex) {
            key = stored;
          }
        }
        if (key == null || key.keyIdHex != header.keyIdHex) {
          var hasPwd = false;
          if (readFolderKeyInfo != null) {
            final info = await readFolderKeyInfo();
            hasPwd = info?.findByKeyId(header.keyIdHex)?.hasPassword ?? false;
          }
          throw BackupKeyRequiredException(
            keyIdHex: header.keyIdHex,
            hasPassword: hasPwd,
          );
        }
        await cacheDir.create(recursive: true);
        final outFile = File(
          p.join(
            cacheDir.path,
            'decrypt_${Clock.nowUtcEpoch()}_${sourceFile.hashCode}.json',
          ),
        );
        try {
          await BackupEnvelopeCodec.decryptFileStreaming(
            sourceFile: sourceFile,
            destFile: outFile,
            masterKeyBytes: key.masterKeyBytes,
            gunzipOutput: true,
          );
        } on Object {
          if (await outFile.exists()) await outFile.delete();
          rethrow;
        }
        return UnwrappedBackupFile(
          plainJsonFile: outFile,
          deleteAfterUse: true,
          wireFormat: format,
        );

      case BackupWireFormat.unknown:
        throw const BackupValidationException('not_a_moneylending_backup');
    }
  }

  /// Returns `true` when [plainJsonFile] starts with compact `{"backupVersion":"1.7",`
  /// and can be processed by the D107 streaming 500-row batch reader.
  static Future<bool> isStreamableV17File(File plainJsonFile) async {
    final raf = await plainJsonFile.open();
    try {
      final prefixBytes = await raf.read(_v17Prefix.length);
      if (prefixBytes.length < _v17Prefix.length) return false;
      return utf8.decode(prefixBytes, allowMalformed: true) == _v17Prefix;
    } finally {
      await raf.close();
    }
  }

  /// Enforces the 32 MB limit for non-streamable legacy/external files (D107).
  static Future<Uint8List> readLegacyWholeFileGuarded(
    File plainJsonFile,
  ) async {
    final len = await plainJsonFile.length();
    if (len > LedgerCaps.maxLegacyImportFileBytes) {
      throw BackupFileTooLargeException(
        fileSizeBytes: len,
        maxBytes: LedgerCaps.maxLegacyImportFileBytes,
      );
    }
    return plainJsonFile.readAsBytes();
  }

  /// Locates and verifies the trailing `manifest` SHA-256 over [plainJsonFile]
  /// by streaming the prefix bytes through `Sha256().newHashSink()` (O(1) RAM, D84).
  static Future<({bool hasManifest, BackupManifest? manifest})>
      verifyFileManifestHashStreaming(File plainJsonFile) async {
    final totalLen = await plainJsonFile.length();
    final tailLen = totalLen < 4096 ? totalLen : 4096;
    final tailStart = totalLen - tailLen;

    final raf = await plainJsonFile.open();
    late final Uint8List tailBytes;
    try {
      await raf.setPosition(tailStart);
      tailBytes = await raf.read(tailLen);
    } finally {
      await raf.close();
    }

    final relMarker = BackupManifestCodec.findLastManifestMarkerIndex(tailBytes);
    if (relMarker == -1) {
      return (hasManifest: false, manifest: null);
    }

    final manifestStartInTail = relMarker + _manifestMarker.length - 1;
    var closingBraceInTail = tailBytes.length - 1;
    while (closingBraceInTail > manifestStartInTail &&
        (tailBytes[closingBraceInTail] == 0x20 ||
            tailBytes[closingBraceInTail] == 0x0A ||
            tailBytes[closingBraceInTail] == 0x0D ||
            tailBytes[closingBraceInTail] == 0x09)) {
      closingBraceInTail--;
    }
    if (closingBraceInTail <= manifestStartInTail ||
        tailBytes[closingBraceInTail] != 0x7D) {
      throw const BackupDamagedException('manifest_framing_invalid');
    }

    final BackupManifest manifest;
    try {
      final manifestStr = utf8.decode(
        Uint8List.sublistView(tailBytes, manifestStartInTail, closingBraceInTail),
      );
      final decoded = jsonDecode(manifestStr);
      if (decoded is! Map<String, Object?>) {
        throw const BackupDamagedException('manifest_not_object');
      }
      manifest = BackupManifest.fromJson(decoded);
    } on BackupDamagedException {
      rethrow;
    } on Object catch (e) {
      throw BackupDamagedException('manifest_parse_failed: $e');
    }

    final prefixByteLength = tailStart + relMarker;
    final hashSink = Sha256().newHashSink();
    await for (final chunk in plainJsonFile.openRead(0, prefixByteLength)) {
      hashSink.add(chunk);
    }
    hashSink.close();
    final computedSha = _hexDigest((await hashSink.hash()).bytes);

    if (manifest.payloadSha256.toLowerCase() != computedSha) {
      throw const BackupDamagedException('manifest_sha256_mismatch');
    }

    return (hasManifest: true, manifest: manifest);
  }

  /// Pass 1 streamed validation over a `1.7` file (D84, D95, D79, D91, D107).
  /// Validates every row in 500-row batches without retaining full record/audit lists.
  static Future<StreamedV17Pass1Summary> validateStreamedV17File(
    File plainJsonFile, {
    DateOnly? today,
    ManifestCountsTally? expectedLiveTally,
    int? expectedLiveRevision,
  }) async {
    final effectiveToday = today ?? Clock.today();
    final hashCheck = await verifyFileManifestHashStreaming(plainJsonFile);

    String? exportedAt;
    BackupSettings? settingsDto;
    int? settingsDefaultRateBp;
    final itemRateCategories = <String>{};
    final seenRateKeys = <(String, DateOnly)>{};
    var hasItemRates = false;
    var hasAuditLog = false;

    final seenBorrowerIds = <String>{};
    final seenBorrowerDisplayIds = <String>{};
    final seenLenderIds = <String>{};
    final seenLenderDisplayIds = <String>{};
    final seenRecordIds = <String>{};
    final seenTransactionIds = <String>{};
    final seenPaymentIds = <String>{};
    final seenPaymentDisplayIds = <String>{};
    final seenAdvanceIds = <String>{};
    final seenAdvanceDisplayIds = <String>{};
    final expectedPhotos = <String>{};

    // Lightweight metadata retained for cross-table D79 custody & D95 advance checks
    final recordMeta = <String,
        ({
          String txId,
          RecordType type,
          RecordStatus status,
          DateOnly startDate,
          DateOnly? endDate,
          DateOnly? settledDate,
          int principalPaise,
          String? linkedRecordId,
        })>{};
    final cumulativePrincipalByRec = <String, int>{};
    final itemOwnerRecByItemId = <String, String>{};
    final itemSourceChecks = <({
      String recId,
      String txId,
      RecordType type,
      RecordStatus status,
      String? linkedRecId,
      String sourceItemId,
    })>[];
    final activePledgedSourceIds = <String, String>{};

    // Lightweight audit-chain info for order-independent D91/D105 verification
    final auditEntriesForChain = <AuditEntry>[];

    var itemCount = 0;
    var itemImageCount = 0;
    var paymentCount = 0;
    var advanceCount = 0;
    var retiredIdCount = 0;
    var auditCount = 0;
    var rawPhotoEntryCount = 0;
    var principalSumPaise = 0;
    var advanceAmountSumPaise = 0;
    var paymentAmountSumPaise = 0;
    var interestPaidSumPaise = 0;
    var resplitActiveCount = 0;
    var beforeDuePaise = 0;
    var afterDuePaise = 0;
    var settledSplitMismatchCount = 0;

    await _scanV17JsonFile(
      plainJsonFile,
      onScalar: (key, value) {
        if (key == 'backupVersion' && value is String) {
          final semVer = BackupSemVer.tryParse(value);
          if (semVer != null && semVer > BackupSerializer.maxSupportedVersion) {
            throw BackupVersionUnsupportedException(semVer.toString());
          }
        } else if (key == 'exportedAt' && value is String) {
          exportedAt = value;
        }
      },
      onObject: (key, map) {
        if (key == 'settings') {
          final s = BackupSettings.fromJson(map);
          final bp = BackupDecode.decodePercentage(
            s.defaultInterestRate,
            strict: true,
            field: 'settings.defaultInterestRate',
          );
          if (bp < 0 || bp > LedgerCaps.maxInterestRateBp) {
            throw const BackupValidationException(
              'Default interest rate must be 0% to 100%',
              field: 'settings.defaultInterestRate',
            );
          }
          settingsDto = s;
          settingsDefaultRateBp = bp;
        }
      },
      onArrayBatch: (key, maps) async {
        switch (key) {
          case 'itemRates':
            hasItemRates = true;
            for (final m in maps) {
              final r = BackupItemRate.fromJson(m);
              final cat = r.itemCategory.trim();
              if (cat.isEmpty) {
                throw const BackupValidationException(
                  'Item rate category cannot be blank',
                  field: 'itemRates.itemCategory',
                );
              }
              final money = BackupDecode.decodeRupees(
                r.ratePerUnit,
                strict: true,
                field: 'itemRates.ratePerUnit',
              );
              if (money.isNegative ||
                  money.paise > LedgerCaps.maxItemRatePerGramPaise) {
                throw const BackupValidationException(
                  'Item rate out of range',
                  field: 'itemRates.ratePerUnit',
                );
              }
              final eff = _parseDate(r.effectiveDate);
              if (!seenRateKeys.add((cat.toLowerCase(), eff))) {
                throw BackupValidationException(
                  'Duplicate item rate for $cat on ${eff.toIsoDateString()}',
                  field: 'itemRates',
                );
              }
              itemRateCategories.add(cat);
            }

          case 'borrowers':
            for (final m in maps) {
              final b = BackupBorrower.fromJson(m);
              final id = (b.id ?? '').trim();
              if (id.isEmpty || !seenBorrowerIds.add(id)) {
                throw BackupValidationException(
                  'Invalid or duplicate borrower id: $id',
                  field: 'borrowers.id',
                );
              }
              if (!isValidDisplayId(b.displayId, IdKind.borrower) ||
                  !seenBorrowerDisplayIds.add(b.displayId)) {
                throw BackupValidationException(
                  'Invalid or duplicate borrower displayId: ${b.displayId}',
                  field: 'borrowers.displayId',
                );
              }
              final photo = b.photoFile?.trim();
              if (photo != null && photo.isNotEmpty) {
                rawPhotoEntryCount++;
                expectedPhotos.add(photo);
              }
            }

          case 'lenders':
            for (final m in maps) {
              final l = BackupLender.fromJson(m);
              final id = (l.id ?? '').trim();
              if (id.isEmpty || !seenLenderIds.add(id)) {
                throw BackupValidationException(
                  'Invalid or duplicate lender id: $id',
                  field: 'lenders.id',
                );
              }
              if (!isValidDisplayId(l.displayId, IdKind.lender) ||
                  !seenLenderDisplayIds.add(l.displayId)) {
                throw BackupValidationException(
                  'Invalid or duplicate lender displayId: ${l.displayId}',
                  field: 'lenders.displayId',
                );
              }
              BackupDecode.decodeLenderType(l.lenderType);
            }

          case 'records':
            for (final m in maps) {
              final r = BackupRecord.fromJson(m);
              final id = (r.id ?? '').trim();
              final txId = r.transactionId.trim();
              if (id.isEmpty || !seenRecordIds.add(id)) {
                throw BackupValidationException(
                  'Invalid or duplicate record id',
                  transactionId: txId,
                  field: 'id',
                );
              }
              if (!isValidDisplayId(txId, IdKind.transaction) ||
                  !seenTransactionIds.add(txId)) {
                throw BackupValidationException(
                  'Invalid or duplicate transactionId',
                  transactionId: txId,
                  field: 'transactionId',
                );
              }

              final type = BackupDecode.decodeRecordType(r.type);
              final status = BackupDecode.decodeRecordStatus(r.status);
              final hasB = r.borrowerId != null && r.borrowerId!.isNotEmpty;
              final hasL = r.lenderId != null && r.lenderId!.isNotEmpty;

              if (type.isBorrower) {
                if (!hasB || hasL || !seenBorrowerIds.contains(r.borrowerId!)) {
                  throw BackupValidationException(
                    'Invalid Borrower record party assignment',
                    transactionId: txId,
                    field: hasL ? 'lenderId' : 'borrowerId',
                  );
                }
                if (r.linkedRecordId != null &&
                    r.linkedRecordId!.trim().isNotEmpty) {
                  throw BackupValidationException(
                    'Borrower record cannot carry linkedRecordId',
                    transactionId: txId,
                    field: 'linkedRecordId',
                  );
                }
              } else {
                if (!hasL || hasB || !seenLenderIds.contains(r.lenderId!)) {
                  throw BackupValidationException(
                    'Invalid Lender record party assignment',
                    transactionId: txId,
                    field: hasB ? 'borrowerId' : 'lenderId',
                  );
                }
              }

              final principal = BackupDecode.decodeRupees(
                r.principalAmount,
                strict: true,
                transactionId: txId,
                field: 'principalAmount',
              );
              if (principal.isNegative ||
                  principal.paise > LedgerCaps.maxPrincipalPaise) {
                throw BackupValidationException(
                  'Principal amount out of range',
                  transactionId: txId,
                  field: 'principalAmount',
                );
              }
              principalSumPaise = safeAdd(principalSumPaise, principal.paise);

              final rateBp = BackupDecode.decodePercentage(
                r.interestRate,
                strict: true,
                transactionId: txId,
                field: 'interestRate',
              );
              if (rateBp < 0 || rateBp > LedgerCaps.maxInterestRateBp) {
                throw BackupValidationException(
                  'Interest rate out of range',
                  transactionId: txId,
                  field: 'interestRate',
                );
              }

              final startDate = _parseDate(r.startDate);
              final endDate = (r.endDate != null && r.endDate!.trim().isNotEmpty)
                  ? _parseDate(r.endDate!)
                  : null;
              if (endDate != null) {
                if (endDate < startDate ||
                    getMonthsBetween(startDate, endDate) >
                        LedgerCaps.maxLoanMonths) {
                  throw BackupValidationException(
                    'Invalid record endDate',
                    transactionId: txId,
                    field: 'endDate',
                  );
                }
              }
              final settledDate =
                  (r.settledDate != null && r.settledDate!.trim().isNotEmpty)
                      ? _parseDate(r.settledDate!)
                      : null;
              if (r.calculatedInterest != null) {
                final ci = BackupDecode.decodeRupees(
                  r.calculatedInterest!,
                  strict: true,
                  transactionId: txId,
                  field: 'calculatedInterest',
                );
                if (ci.isNegative) {
                  throw BackupValidationException(
                    'Calculated interest cannot be negative',
                    transactionId: txId,
                    field: 'calculatedInterest',
                  );
                }
              }

              recordMeta[id] = (
                txId: txId,
                type: type,
                status: status,
                startDate: startDate,
                endDate: endDate,
                settledDate: settledDate,
                principalPaise: principal.paise,
                linkedRecordId: r.linkedRecordId?.trim().isEmpty == true
                    ? null
                    : r.linkedRecordId?.trim(),
              );
              cumulativePrincipalByRec[id] = principal.paise;

              // Items & images
              for (final it in r.items) {
                itemCount++;
                final itemId = (it.id ?? '').trim();
                if (itemId.isEmpty) {
                  throw BackupValidationException(
                    'Missing item id',
                    transactionId: txId,
                    field: 'items.id',
                  );
                }
                itemOwnerRecByItemId[itemId] = id;
                final wMg = BackupDecode.decodeGrams(
                  it.weight,
                  strict: true,
                  transactionId: txId,
                  field: 'weight',
                );
                if (wMg < 0 || wMg > LedgerCaps.maxItemWeightMg) {
                  throw BackupValidationException(
                    'Weight out of range',
                    transactionId: txId,
                    field: 'weight',
                  );
                }
                final pBp = BackupDecode.decodePercentage(
                  it.purity,
                  strict: true,
                  transactionId: txId,
                  field: 'purity',
                );
                if (pBp < 0 || pBp > LedgerCaps.maxInterestRateBp) {
                  throw BackupValidationException(
                    'Purity out of range',
                    transactionId: txId,
                    field: 'purity',
                  );
                }
                final rateM = BackupDecode.decodeRupees(
                  it.rate,
                  strict: true,
                  transactionId: txId,
                  field: 'rate',
                );
                if (rateM.isNegative ||
                    rateM.paise > LedgerCaps.maxItemRatePerGramPaise) {
                  throw BackupValidationException(
                    'Item rate out of range',
                    transactionId: txId,
                    field: 'rate',
                  );
                }
                final valM = BackupDecode.decodeRupees(
                  it.itemValue,
                  strict: true,
                  transactionId: txId,
                  field: 'itemValue',
                );
                if (valM.isNegative) {
                  throw BackupValidationException(
                    'Item value cannot be negative',
                    transactionId: txId,
                    field: 'itemValue',
                  );
                }
                final lendBp = BackupDecode.decodePercentage(
                  it.lendPercentage,
                  strict: true,
                  transactionId: txId,
                  field: 'lendPercentage',
                );
                if (lendBp < 0 || lendBp > LedgerCaps.maxInterestRateBp) {
                  throw BackupValidationException(
                    'Lend % out of range',
                    transactionId: txId,
                    field: 'lendPercentage',
                  );
                }
                final lendM = BackupDecode.decodeRupees(
                  it.lendableAmount,
                  strict: true,
                  transactionId: txId,
                  field: 'lendableAmount',
                );
                if (lendM.isNegative) {
                  throw BackupValidationException(
                    'Lendable amount cannot be negative',
                    transactionId: txId,
                    field: 'lendableAmount',
                  );
                }

                final srcId = it.sourceItemId?.trim();
                if (srcId != null && srcId.isNotEmpty) {
                  if (type.isBorrower) {
                    throw BackupValidationException(
                      'Borrower-record item cannot carry sourceItemId',
                      transactionId: txId,
                      field: 'sourceItemId',
                    );
                  }
                  itemSourceChecks.add((
                    recId: id,
                    txId: txId,
                    type: type,
                    status: status,
                    linkedRecId: recordMeta[id]!.linkedRecordId,
                    sourceItemId: srcId,
                  ));
                }

                for (final img in it.images) {
                  itemImageCount++;
                  rawPhotoEntryCount++;
                  final rel = img.file.trim();
                  if (rel.isNotEmpty) expectedPhotos.add(rel);
                }
              }

              // Payments
              final storedPayments = <domain_pay.Payment>[];
              var anySplitMismatch = false;
              var anyBadSign = false;
              for (final pDto in r.payments) {
                paymentCount++;
                final pid = (pDto.id ?? '').trim();
                if (pid.isEmpty || !seenPaymentIds.add(pid)) {
                  throw BackupValidationException(
                    'Invalid or duplicate payment id',
                    transactionId: txId,
                    field: 'payments.id',
                  );
                }
                if (!isValidDisplayId(pDto.paymentId, IdKind.payment) ||
                    !seenPaymentDisplayIds.add(pDto.paymentId)) {
                  throw BackupValidationException(
                    'Invalid or duplicate paymentId',
                    transactionId: txId,
                    field: 'payments.paymentId',
                  );
                }
                final amount = BackupDecode.decodeRupees(
                  pDto.amount,
                  strict: true,
                  transactionId: txId,
                  field: 'payments.amount',
                );
                if (amount.paise < -LedgerCaps.maxPaymentPaise ||
                    amount.paise > LedgerCaps.maxPaymentPaise) {
                  throw BackupValidationException(
                    'Payment amount exceeds cap',
                    transactionId: txId,
                    field: 'payments.amount',
                  );
                }
                final intPaid = BackupDecode.decodeRupees(
                  pDto.interestPaid,
                  strict: true,
                  transactionId: txId,
                  field: 'payments.interestPaid',
                );
                final prinPaid = BackupDecode.decodeRupees(
                  pDto.principalPaid,
                  strict: true,
                  transactionId: txId,
                  field: 'payments.principalPaid',
                );
                paymentAmountSumPaise =
                    safeAdd(paymentAmountSumPaise, amount.paise);
                interestPaidSumPaise =
                    safeAdd(interestPaidSumPaise, intPaid.paise);

                final badSign = amount.isNegative
                    ? (intPaid != Money.zero || prinPaid != amount)
                    : (intPaid.isNegative || prinPaid.isNegative);
                if (badSign) {
                  if (status.isSettled) {
                    throw BackupValidationException(
                      'Invalid payment split sign on settled record',
                      transactionId: txId,
                      field: 'payments.interestPaid',
                    );
                  }
                  anyBadSign = true;
                }
                if (intPaid.paise + prinPaid.paise != amount.paise) {
                  anySplitMismatch = true;
                }
                storedPayments.add(
                  domain_pay.Payment(
                    id: pid,
                    recordId: id,
                    amount: amount,
                    date: _parseDate(pDto.date),
                    notes: pDto.notes?.trim().isEmpty == true
                        ? null
                        : pDto.notes?.trim(),
                    interestPaid: intPaid,
                    principalPaid: prinPaid,
                    paymentId: pDto.paymentId,
                  ),
                );
              }

              if (storedPayments.isNotEmpty) {
                storedPayments.sort((a, b) {
                  final c = a.date.compareTo(b.date);
                  if (c != 0) return c;
                  return parseNumericSequenceFromId(a.paymentId)
                      .compareTo(parseNumericSequenceFromId(b.paymentId));
                });
                var runningNet = Money.zero;
                for (final p in storedPayments) {
                  runningNet += p.amount;
                  if (runningNet.isNegative) {
                    throw BackupValidationException(
                      'Running net amount paid is negative on ${p.date.toIsoDateString()}',
                      transactionId: txId,
                      field: p.date.toIsoDateString(),
                    );
                  }
                }
                if (status.isSettled && anySplitMismatch) {
                  settledSplitMismatchCount++;
                } else if (status.isActive &&
                    (anySplitMismatch || anyBadSign)) {
                  final tempRec = LedgerRecord(
                    id: id,
                    transactionId: txId,
                    txnSeq: parseNumericSequenceFromId(txId),
                    type: type,
                    borrowerId: r.borrowerId,
                    lenderId: r.lenderId,
                    startDate: startDate,
                    principalAmount: principal,
                    interestRate: rateBp,
                    endDate: endDate,
                    status: status,
                    createdAt: 0,
                    updatedAt: 0,
                    payments: storedPayments,
                  );
                  final beforeFin =
                      calculateRecordFinancials(tempRec, effectiveToday);
                  final beforeDue = legacyRuleTotalDue(beforeFin, principal);
                  final afterRec =
                      tempRec.copyWith(payments: reallocatePayments(tempRec));
                  final afterFin =
                      calculateRecordFinancials(afterRec, effectiveToday);
                  resplitActiveCount++;
                  beforeDuePaise = safeAdd(beforeDuePaise, beforeDue.paise);
                  afterDuePaise =
                      safeAdd(afterDuePaise, afterFin.totalDue.paise);
                }
              }
            }

          case 'advances':
            for (final m in maps) {
              advanceCount++;
              final a = BackupAdvance.fromJson(m);
              final advId = (a.id ?? '').trim();
              final meta = recordMeta[a.recordId];
              if (meta == null) {
                throw BackupValidationException(
                  'Advance ${a.advanceId} references missing recordId ${a.recordId}',
                  transactionId: a.recordId,
                  field: 'advances.${a.advanceId}',
                );
              }
              if (advId.isEmpty || !seenAdvanceIds.add(advId)) {
                throw BackupValidationException(
                  'Invalid or duplicate advance id',
                  transactionId: meta.txId,
                  field: 'advances.${a.advanceId}',
                );
              }
              if (!isValidDisplayId(a.advanceId, IdKind.advance) ||
                  !seenAdvanceDisplayIds.add(a.advanceId)) {
                throw BackupValidationException(
                  'Invalid or duplicate advanceId: ${a.advanceId}',
                  transactionId: meta.txId,
                  field: 'advances.${a.advanceId}',
                );
              }
              final advMoney = BackupDecode.decodeRupees(
                a.amount,
                strict: true,
                transactionId: meta.txId,
                field: 'advances.${a.advanceId}.amount',
              );
              if (advMoney <= Money.zero ||
                  advMoney.paise > LedgerCaps.maxAdvancePaise) {
                throw BackupValidationException(
                  'Advance amount out of range',
                  transactionId: meta.txId,
                  field: 'advances.${a.advanceId}.amount',
                );
              }
              final advNotes = normalizeOptionalText(a.notes);
              if (advNotes != null && advNotes.length > 200) {
                throw BackupValidationException(
                  'Advance note exceeds 200 characters',
                  transactionId: meta.txId,
                  field: 'advances.${a.advanceId}.notes',
                );
              }
              advanceAmountSumPaise =
                  safeAdd(advanceAmountSumPaise, advMoney.paise);

              final advDate = _parseDate(a.date);
              if (advDate < meta.startDate ||
                  (meta.endDate != null && advDate > meta.endDate!) ||
                  (meta.status.isSettled &&
                      meta.settledDate != null &&
                      advDate > meta.settledDate!)) {
                throw BackupValidationException(
                  'Advance ${a.advanceId} date outside record bounds',
                  transactionId: meta.txId,
                  field: 'advances.${a.advanceId}.date',
                );
              }

              final nextTotal = safeAdd(
                cumulativePrincipalByRec[a.recordId] ?? meta.principalPaise,
                advMoney.paise,
              );
              if (nextTotal > LedgerCaps.maxPrincipalPaise) {
                throw BackupValidationException(
                  'Opening principal plus advances exceeds ₹100 crore cap',
                  transactionId: meta.txId,
                  field: 'advances.${a.advanceId}.amount',
                );
              }
              cumulativePrincipalByRec[a.recordId] = nextTotal;
            }

          case 'retiredIds':
            for (final m in maps) {
              retiredIdCount++;
              final ret = BackupRetiredId.fromJson(m);
              final kind = IdKind.fromValue(ret.kind);
              if (!isValidDisplayId(ret.displayId.trim(), kind)) {
                throw BackupValidationException(
                  'Invalid retired ${kind.value} displayId: ${ret.displayId}',
                  field: 'retiredIds',
                );
              }
            }

          case 'auditLog':
            hasAuditLog = true;
            for (final m in maps) {
              auditCount++;
              final a = BackupAuditEntry.fromJson(m);
              auditEntriesForChain.add(
                AuditEntry(
                  id: a.id ?? '',
                  entityKind: AuditEntityKind.values.byName(a.entityKind),
                  entityId: a.entityId,
                  recordDisplayId: a.recordDisplayId,
                  action: AuditAction.values.byName(a.action),
                  changedAt: _parseEpoch(a.changedAt) ?? 0,
                  oldValue: a.oldValue,
                  newValue: a.newValue,
                  prevHash: a.prevHash,
                  hash: a.hash ?? '',
                ),
              );
            }
        }
      },
    );

    // Cross-record D79 custody link validation
    for (final entry in recordMeta.entries) {
      final m = entry.value;
      if (m.type.isLender && m.linkedRecordId != null) {
        final target = recordMeta[m.linkedRecordId!];
        if (target != null && target.type.isLender) {
          throw BackupValidationException(
            'Lender record linkedRecordId cannot point to a Lender record',
            transactionId: m.txId,
            field: 'linkedRecordId',
          );
        }
      }
    }
    for (final check in itemSourceChecks) {
      final ownerRec = itemOwnerRecByItemId[check.sourceItemId];
      if (ownerRec != null) {
        if (check.linkedRecId == null || ownerRec != check.linkedRecId) {
          throw BackupValidationException(
            'Item sourceItemId points outside the linked Borrower record',
            transactionId: check.txId,
            field: 'sourceItemId',
          );
        }
        if (check.status.isActive) {
          final existingHolder = activePledgedSourceIds[check.sourceItemId];
          if (existingHolder != null && existingHolder != check.recId) {
            throw BackupValidationException(
              'Source item pledged by multiple active Lender records',
              transactionId: check.txId,
              field: 'sourceItemId',
            );
          }
          activePledgedSourceIds[check.sourceItemId] = check.recId;
        }
      }
    }

    // Photo entry cap check
    final maxPhotoEntries = seenBorrowerIds.length + (5 * itemCount);
    if (rawPhotoEntryCount > maxPhotoEntries) {
      throw BackupValidationException(
        'Backup exceeds maximum allowed photo entries',
        field: 'photos',
      );
    }

    // D84 manifest recount verification
    final tally = ManifestCountsTally(
      borrowerCount: seenBorrowerIds.length,
      lenderCount: seenLenderIds.length,
      recordCount: seenRecordIds.length,
      itemCount: itemCount,
      itemImageCount: itemImageCount,
      paymentCount: paymentCount,
      advanceCount: advanceCount,
      auditCount: auditCount,
      retiredIdCount: retiredIdCount,
      principalSumPaise: principalSumPaise,
      advanceAmountSumPaise: advanceAmountSumPaise,
      paymentAmountSumPaise: paymentAmountSumPaise,
      interestPaidSumPaise: interestPaidSumPaise,
    );

    if (hashCheck.hasManifest && hashCheck.manifest != null) {
      BackupManifestCodec.verifyTallyMatchesManifest(tally, hashCheck.manifest!);
      if (expectedLiveTally != null && expectedLiveRevision != null) {
        final m = hashCheck.manifest!;
        if (m.dataRevision != expectedLiveRevision) {
          throw const BackupDamagedException('manifest_revision_mismatch');
        }
        BackupManifestCodec.verifyTallyMatchesManifest(expectedLiveTally, m);
      }
    }

    // D81 resolve defaultItemCategory
    String? resolvedDefaultCat;
    final rawDefCat = settingsDto?.defaultItemCategory?.trim();
    if (rawDefCat != null && rawDefCat.isNotEmpty) {
      final lower = rawDefCat.toLowerCase();
      String? matched;
      for (final c in itemRateCategories) {
        if (c.toLowerCase() == lower) {
          matched = c;
          break;
        }
      }
      matched ??= builtInItemCategories
          .where((c) => c.toLowerCase() == lower)
          .firstOrNull;
      resolvedDefaultCat = matched ?? defaultBuiltInItemCategory;
    }

    // D91 / D105 audit chain verification + tip identification for Pass 2
    final chainResult = await verifyAuditChain(auditEntriesForChain);
    String? tipId;
    if (auditEntriesForChain.isNotEmpty) {
      final referencedPrevHashes = <String>{
        for (final e in auditEntriesForChain)
          if (e.prevHash != null && e.prevHash!.isNotEmpty) e.prevHash!,
      };
      AuditEntry? bestTip;
      for (final e in auditEntriesForChain) {
        if (e.hash.isNotEmpty && !referencedPrevHashes.contains(e.hash)) {
          if (bestTip == null || e.changedAt >= bestTip.changedAt) {
            bestTip = e;
          }
        }
      }
      tipId = bestTip?.id ?? auditEntriesForChain.last.id;
    }

    return StreamedV17Pass1Summary(
      sourceVersion: const BackupSemVer(1, 7),
      exportedAt: exportedAt,
      tally: tally,
      hasManifest: hashCheck.hasManifest,
      manifest: hashCheck.manifest,
      settingsDto: settingsDto,
      settingsDefaultRateBp: settingsDefaultRateBp,
      resolvedDefaultItemCategory: resolvedDefaultCat,
      hasItemRates: hasItemRates,
      hasAuditLog: hasAuditLog,
      auditChainResult: chainResult,
      auditChainTipId: tipId,
      incomingBorrowerIds: seenBorrowerIds,
      incomingLenderIds: seenLenderIds,
      incomingRecordIds: seenRecordIds,
      incomingItemIds: itemOwnerRecByItemId.keys.toSet(),
      incomingPaymentIds: seenPaymentIds,
      incomingAdvanceIds: seenAdvanceIds,
      expectedPhotoPaths: expectedPhotos,
      resplitActiveRecordCount: resplitActiveCount,
      beforeTotalDue: Money(beforeDuePaise),
      afterTotalDue: Money(afterDuePaise),
      settledSplitMismatchCount: settledSplitMismatchCount,
    );
  }

  /// Pass 2 streamed replace-all insertion for a validated `1.7` file (D107).
  /// Runs inside the caller's single `db.transaction(...)` in 500-row batches.
  static Future<({int linksSetToNull})> insertStreamedV17Pass2({
    required AppDatabase db,
    required File plainJsonFile,
    required StreamedV17Pass1Summary pass1,
    required Map<String, String> acceptedPhotoByRawPath,
    required int nowEpoch,
  }) async {
    final pendingRecordLinks = <({String recId, String linkedRecordId})>[];
    final pendingItemSources = <({String itemId, String sourceItemId})>[];
    final recordsWithSplitRepair = <String>{};
    BackupAuditEntry? deferredTipAudit;

    await _scanV17JsonFile(
      plainJsonFile,
      onArrayBatch: (key, maps) async {
        switch (key) {
          case 'itemRates':
            await db.batch((b) {
              for (final m in maps) {
                final r = BackupItemRate.fromJson(m);
                b.insert(
                  db.itemRates,
                  ItemRatesCompanion.insert(
                    id: r.id!,
                    itemCategory: r.itemCategory.trim(),
                    ratePerUnit: BackupDecode.decodeRupees(
                      r.ratePerUnit,
                      strict: true,
                    ),
                    effectiveDate: _parseDate(r.effectiveDate),
                    updatedAt: _parseEpoch(r.updatedAt) ?? nowEpoch,
                  ),
                );
              }
            });

          case 'borrowers':
            await db.batch((b) {
              for (final m in maps) {
                final dto = BackupBorrower.fromJson(m);
                final rawPhoto = dto.photoFile?.trim();
                final finalPhoto = (rawPhoto != null && rawPhoto.isNotEmpty)
                    ? acceptedPhotoByRawPath[rawPhoto]
                    : null;
                final created = _parseEpoch(dto.createdAt) ?? nowEpoch;
                b.insert(
                  db.borrowers,
                  BorrowersCompanion.insert(
                    id: dto.id!,
                    displayId: dto.displayId,
                    name: dto.name,
                    phone: Value(normalizeOptionalText(dto.phone)),
                    address: Value(dto.address),
                    photoFile: Value(finalPhoto),
                    createdAt: created,
                    updatedAt: _parseEpoch(dto.updatedAt) ?? created,
                  ),
                );
              }
            });

          case 'lenders':
            await db.batch((b) {
              for (final m in maps) {
                final dto = BackupLender.fromJson(m);
                final created = _parseEpoch(dto.createdAt) ?? nowEpoch;
                b.insert(
                  db.lenders,
                  LendersCompanion.insert(
                    id: dto.id!,
                    displayId: dto.displayId,
                    lenderType: BackupDecode.decodeLenderType(dto.lenderType),
                    name: dto.name,
                    phone: Value(normalizeOptionalText(dto.phone)),
                    institutionDetails: Value(dto.institutionDetails),
                    createdAt: created,
                    updatedAt: _parseEpoch(dto.updatedAt) ?? created,
                  ),
                );
              }
            });

          case 'records':
            await db.batch((b) {
              for (final m in maps) {
                final dto = BackupRecord.fromJson(m);
                final recId = dto.id!;
                final txId = dto.transactionId;
                final type = BackupDecode.decodeRecordType(dto.type);
                final status = BackupDecode.decodeRecordStatus(dto.status);
                final startDate = _parseDate(dto.startDate);
                final endDate =
                    (dto.endDate != null && dto.endDate!.trim().isNotEmpty)
                        ? _parseDate(dto.endDate!)
                        : null;
                final settledDate = (dto.settledDate != null &&
                        dto.settledDate!.trim().isNotEmpty)
                    ? _parseDate(dto.settledDate!)
                    : null;
                final created = _parseEpoch(dto.createdAt) ?? nowEpoch;

                b.insert(
                  db.records,
                  RecordsCompanion.insert(
                    id: recId,
                    transactionId: txId,
                    txnSeq: Value(parseNumericSequenceFromId(txId)),
                    type: type,
                    borrowerId: Value(dto.borrowerId),
                    lenderId: Value(dto.lenderId),
                    startDate: startDate,
                    principalAmount: BackupDecode.decodeRupees(
                      dto.principalAmount,
                      strict: true,
                    ),
                    interestRate: BackupDecode.decodePercentage(
                      dto.interestRate,
                      strict: true,
                    ),
                    endDate: Value(endDate),
                    status: status,
                    settledDate: Value(settledDate),
                    calculatedInterest: Value(
                      dto.calculatedInterest == null
                          ? null
                          : BackupDecode.decodeRupees(
                              dto.calculatedInterest!,
                              strict: true,
                            ),
                    ),
                    linkedRecordId: const Value(null),
                    createdAt: created,
                    updatedAt: _parseEpoch(dto.updatedAt) ?? created,
                  ),
                );

                final linkId = dto.linkedRecordId?.trim();
                if (linkId != null && linkId.isNotEmpty) {
                  pendingRecordLinks.add((recId: recId, linkedRecordId: linkId));
                }

                for (var idx = 0; idx < dto.items.length; idx++) {
                  final it = dto.items[idx];
                  final itemId = it.id!;
                  b.insert(
                    db.ledgerItems,
                    LedgerItemsCompanion.insert(
                      id: itemId,
                      recordId: recId,
                      name: it.name,
                      itemCategory: it.itemCategory.trim().isEmpty
                          ? 'Unknown'
                          : it.itemCategory.trim(),
                      description: Value(it.description),
                      weight: BackupDecode.decodeGrams(it.weight, strict: true),
                      purity:
                          BackupDecode.decodePercentage(it.purity, strict: true),
                      rate: BackupDecode.decodeRupees(it.rate, strict: true),
                      itemValue:
                          BackupDecode.decodeRupees(it.itemValue, strict: true),
                      lendPercentage: BackupDecode.decodePercentage(
                        it.lendPercentage,
                        strict: true,
                      ),
                      lendableAmount: BackupDecode.decodeRupees(
                        it.lendableAmount,
                        strict: true,
                      ),
                      sourceItemId: const Value(null),
                      sortOrder: Value(it.sortOrder ?? idx),
                    ),
                  );
                  final srcId = it.sourceItemId?.trim();
                  if (srcId != null && srcId.isNotEmpty) {
                    pendingItemSources
                        .add((itemId: itemId, sourceItemId: srcId));
                  }
                  for (final img in it.images) {
                    final rawRel = img.file.trim();
                    final finalRel = acceptedPhotoByRawPath[rawRel];
                    if (finalRel == null) continue;
                    b.insert(
                      db.itemImages,
                      ItemImagesCompanion.insert(
                        id: img.id!,
                        itemId: itemId,
                        file: finalRel,
                        createdAt: _parseEpoch(img.createdAt) ?? nowEpoch,
                        sortOrder: img.sortOrder,
                      ),
                    );
                  }
                }

                var needsSplitFix = false;
                for (final pDto in dto.payments) {
                  final amt =
                      BackupDecode.decodeRupees(pDto.amount, strict: true);
                  final ip = BackupDecode.decodeRupees(
                    pDto.interestPaid,
                    strict: true,
                  );
                  final pp = BackupDecode.decodeRupees(
                    pDto.principalPaid,
                    strict: true,
                  );
                  if (status.isActive &&
                      (ip.paise + pp.paise != amt.paise ||
                          (amt.isNegative
                              ? (ip != Money.zero || pp != amt)
                              : (ip.isNegative || pp.isNegative)))) {
                    needsSplitFix = true;
                  }
                  b.insert(
                    db.payments,
                    PaymentsCompanion.insert(
                      id: pDto.id!,
                      recordId: recId,
                      amount: amt,
                      date: _parseDate(pDto.date),
                      notes: Value(normalizeOptionalText(pDto.notes)),
                      interestPaid: ip,
                      principalPaid: pp,
                      paymentId: pDto.paymentId,
                    ),
                  );
                }
                if (needsSplitFix) recordsWithSplitRepair.add(recId);
              }
            });

          case 'advances':
            await db.batch((b) {
              for (final m in maps) {
                final a = BackupAdvance.fromJson(m);
                b.insert(
                  db.advances,
                  AdvancesCompanion.insert(
                    id: a.id!,
                    recordId: a.recordId,
                    advanceId: a.advanceId,
                    amount: BackupDecode.decodeRupees(a.amount, strict: true),
                    date: _parseDate(a.date),
                    notes: Value(normalizeOptionalText(a.notes)),
                    createdAt: _parseEpoch(a.createdAt) ?? nowEpoch,
                  ),
                );
              }
            });

          case 'retiredIds':
            await db.batch((b) {
              for (final m in maps) {
                final ret = BackupRetiredId.fromJson(m);
                b.insert(
                  db.retiredIds,
                  RetiredIdsCompanion.insert(
                    kind: IdKind.fromValue(ret.kind),
                    displayId: ret.displayId,
                    retiredAt: _parseEpoch(ret.retiredAt) ?? nowEpoch,
                  ),
                  mode: InsertMode.insertOrIgnore,
                );
              }
            });

          case 'auditLog':
            await db.batch((b) {
              for (final m in maps) {
                final a = BackupAuditEntry.fromJson(m);
                // Hold the chain tip row until last so `rowid DESC LIMIT 1` is the true tip (D91).
                if (pass1.auditChainTipId != null &&
                    a.id == pass1.auditChainTipId) {
                  deferredTipAudit = a;
                  continue;
                }
                b.insert(
                  db.recordAudit,
                  RecordAuditCompanion.insert(
                    id: a.id!,
                    entityKind: AuditEntityKind.values.byName(a.entityKind),
                    entityId: a.entityId,
                    recordDisplayId: a.recordDisplayId,
                    action: AuditAction.values.byName(a.action),
                    changedAt: _parseEpoch(a.changedAt) ?? nowEpoch,
                    oldValue: Value(a.oldValue),
                    newValue: Value(a.newValue),
                    prevHash: Value(a.prevHash),
                    hash: Value(a.hash ?? ''),
                  ),
                );
              }
            });
        }
      },
    );

    // Insert the deferred audit chain tip last so the restore audit entry chains off it.
    if (deferredTipAudit != null) {
      final a = deferredTipAudit!;
      await db.into(db.recordAudit).insert(
            RecordAuditCompanion.insert(
              id: a.id!,
              entityKind: AuditEntityKind.values.byName(a.entityKind),
              entityId: a.entityId,
              recordDisplayId: a.recordDisplayId,
              action: AuditAction.values.byName(a.action),
              changedAt: _parseEpoch(a.changedAt) ?? nowEpoch,
              oldValue: Value(a.oldValue),
              newValue: Value(a.newValue),
              prevHash: Value(a.prevHash),
              hash: Value(a.hash ?? ''),
            ),
          );
    }

    // Re-split any ACTIVE 1.7 records that failed the per-payment sum/sign check (D41)
    for (final recId in recordsWithSplitRepair) {
      final recRow = await (db.select(db.records)
            ..where((r) => r.id.equals(recId)))
          .getSingle();
      final pays = await (db.select(db.payments)
            ..where((p) => p.recordId.equals(recId)))
          .get();
      final advs = await (db.select(db.advances)
            ..where((a) => a.recordId.equals(recId)))
          .get();
      final fullRec = recordFromRows(
        row: recRow,
        items: const <domain_item.LedgerItem>[],
        payments: [for (final p in pays) paymentFromRow(p)],
        advances: [for (final a in advs) advanceFromRow(a)],
      );
      final reallocated = reallocatePayments(fullRec);
      for (final p in reallocated) {
        await (db.update(db.payments)..where((row) => row.id.equals(p.id)))
            .write(
          PaymentsCompanion(
            interestPaid: Value(p.interestPaid),
            principalPaid: Value(p.principalPaid),
          ),
        );
      }
    }

    // Second pass: set linkedRecordId and sourceItemId (null + count when target missing)
    var linksSetToNull = 0;
    for (final link in pendingRecordLinks) {
      if (pass1.incomingRecordIds.contains(link.linkedRecordId)) {
        await (db.update(db.records)..where((r) => r.id.equals(link.recId)))
            .write(RecordsCompanion(linkedRecordId: Value(link.linkedRecordId)));
      } else {
        linksSetToNull++;
      }
    }
    for (final src in pendingItemSources) {
      if (pass1.incomingItemIds.contains(src.sourceItemId)) {
        await (db.update(db.ledgerItems)
              ..where((i) => i.id.equals(src.itemId)))
            .write(LedgerItemsCompanion(sourceItemId: Value(src.sourceItemId)));
      } else {
        linksSetToNull++;
      }
    }

    return (linksSetToNull: linksSetToNull);
  }

  /// Streaming scanner for compact `1.7` top-level JSON objects whose table keys hold
  /// arrays of JSON objects. Decodes each row individually and delivers batches of 500.
  static Future<void> _scanV17JsonFile(
    File plainJsonFile, {
    void Function(String key, Object? value)? onScalar,
    void Function(String key, Map<String, Object?> map)? onObject,
    Future<void> Function(String key, List<Map<String, Object?>> batch)?
        onArrayBatch,
  }) async {
    // States at root level:
    // 0 = before root '{'
    // 1 = expecting key or '}'
    // 2 = reading key string
    // 3 = expecting ':'
    // 4 = expecting value start
    // 5 = capturing scalar or object value
    // 6 = inside array, expecting element '{' or ']' or ','
    // 7 = capturing array element '{...}'
    // 8 = done
    var state = 0;
    var currentKey = '';
    final keyBuf = StringBuffer();
    final valBuf = StringBuffer();
    var batch = <Map<String, Object?>>[];
    var braceDepth = 0;
    var bracketDepth = 0;
    var inString = false;
    var escaped = false;

    Future<void> flushBatch() async {
      if (batch.isEmpty) return;
      final toSend = batch;
      batch = <Map<String, Object?>>[];
      if (onArrayBatch != null) {
        await onArrayBatch(currentKey, toSend);
      }
    }

    void finishScalarOrObject() {
      final raw = valBuf.toString().trim();
      valBuf.clear();
      if (raw.isEmpty || currentKey == 'manifest') return;
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, Object?>) {
        onObject?.call(currentKey, decoded);
      } else {
        onScalar?.call(currentKey, decoded);
      }
    }

    await for (final chunk in plainJsonFile.openRead().transform(utf8.decoder)) {
      for (var i = 0; i < chunk.length; i++) {
        final ch = chunk[i];

        if (state == 0) {
          if (ch == '{') state = 1;
          continue;
        }

        if (state == 1) {
          if (ch == ' ' || ch == '\n' || ch == '\r' || ch == '\t' || ch == ',') {
            continue;
          }
          if (ch == '}') {
            state = 8;
            break;
          }
          if (ch == '"') {
            keyBuf.clear();
            escaped = false;
            state = 2;
          }
          continue;
        }

        if (state == 2) {
          if (escaped) {
            keyBuf.write(ch);
            escaped = false;
          } else if (ch == r'\') {
            escaped = true;
          } else if (ch == '"') {
            currentKey = keyBuf.toString();
            state = 3;
          } else {
            keyBuf.write(ch);
          }
          continue;
        }

        if (state == 3) {
          if (ch == ':') state = 4;
          continue;
        }

        if (state == 4) {
          if (ch == ' ' || ch == '\n' || ch == '\r' || ch == '\t') continue;
          if (ch == '[') {
            batch = <Map<String, Object?>>[];
            state = 6;
          } else {
            valBuf.clear();
            valBuf.write(ch);
            inString = ch == '"';
            escaped = false;
            braceDepth = ch == '{' ? 1 : 0;
            bracketDepth = 0;
            state = 5;
          }
          continue;
        }

        if (state == 5) {
          if (inString) {
            valBuf.write(ch);
            if (escaped) {
              escaped = false;
            } else if (ch == r'\') {
              escaped = true;
            } else if (ch == '"') {
              inString = false;
              if (braceDepth == 0 && bracketDepth == 0) {
                finishScalarOrObject();
                state = 1;
              }
            }
          } else if (braceDepth > 0 || bracketDepth > 0) {
            valBuf.write(ch);
            if (ch == '"') {
              inString = true;
              escaped = false;
            } else if (ch == '{') {
              braceDepth++;
            } else if (ch == '}') {
              braceDepth--;
              if (braceDepth == 0 && bracketDepth == 0) {
                finishScalarOrObject();
                state = 1;
              }
            } else if (ch == '[') {
              bracketDepth++;
            } else if (ch == ']') {
              bracketDepth--;
            }
          } else {
            if (ch == ',' || ch == '}') {
              finishScalarOrObject();
              state = ch == '}' ? 8 : 1;
            } else {
              valBuf.write(ch);
            }
          }
          continue;
        }

        if (state == 6) {
          if (ch == ' ' || ch == '\n' || ch == '\r' || ch == '\t' || ch == ',') {
            continue;
          }
          if (ch == ']') {
            await flushBatch();
            state = 1;
          } else if (ch == '{') {
            valBuf.clear();
            valBuf.write('{');
            braceDepth = 1;
            inString = false;
            escaped = false;
            state = 7;
          }
          continue;
        }

        if (state == 7) {
          valBuf.write(ch);
          if (inString) {
            if (escaped) {
              escaped = false;
            } else if (ch == r'\') {
              escaped = true;
            } else if (ch == '"') {
              inString = false;
            }
          } else if (ch == '"') {
            inString = true;
            escaped = false;
          } else if (ch == '{') {
            braceDepth++;
          } else if (ch == '}') {
            braceDepth--;
            if (braceDepth == 0) {
              final decoded = jsonDecode(valBuf.toString());
              valBuf.clear();
              if (decoded is Map<String, Object?>) {
                batch.add(decoded);
                if (batch.length >= batchSize) {
                  await flushBatch();
                }
              }
              state = 6;
            }
          }
          continue;
        }
      }
      if (state == 8) break;
    }
    await flushBatch();
  }

  static DateOnly _parseDate(String raw) {
    final t = raw.trim();
    return t.length >= 10 ? DateOnly.parse(t.substring(0, 10)) : DateOnly.parse(t);
  }

  static int? _parseEpoch(Object? raw) {
    if (raw == null) return null;
    if (raw is int) return raw;
    if (raw is num) return raw.toInt();
    if (raw is String) {
      final t = raw.trim();
      if (t.isEmpty) return null;
      final asInt = int.tryParse(t);
      if (asInt != null) return asInt;
      if (RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(t)) {
        return DateTime.parse('${t}T00:00:00Z').millisecondsSinceEpoch;
      }
      return DateTime.parse(t).toUtc().millisecondsSinceEpoch;
    }
    return null;
  }
}
