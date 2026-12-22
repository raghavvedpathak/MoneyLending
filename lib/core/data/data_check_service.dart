import 'dart:io';

import 'package:flutter/foundation.dart';

import '../clock/clock.dart';
import '../domain/data_check.dart';
import '../domain/date_only.dart';
import '../domain/ledger_record.dart';
import '../domain/photo_store.dart';
import '../domain/record_type.dart';
import '../domain/repositories.dart';
import '../engine/ledger_engine.dart';
import 'audit_chain.dart';
import 'database/database.dart';

/// Immutable payload passed to `compute()` for each 500-record batch (D90).
class _BatchCheckJob {
  const _BatchCheckJob({
    required this.records,
    required this.borrowerIds,
    required this.lenderIds,
    required this.recordTypeById,
    required this.itemRecordIdByItemId,
    required this.seenTransactionIds,
    required this.seenPaymentIds,
    required this.seenAdvanceIds,
    required this.activePledgedSourceOwner,
    required this.today,
  });

  final List<LedgerRecord> records;
  final Set<String> borrowerIds;
  final Set<String> lenderIds;
  final Map<String, RecordType> recordTypeById;
  final Map<String, String> itemRecordIdByItemId;
  final Set<String> seenTransactionIds;
  final Set<String> seenPaymentIds;
  final Set<String> seenAdvanceIds;
  final Map<String, String> activePledgedSourceOwner;
  final DateOnly today;
}

class _BatchCheckOutput {
  const _BatchCheckOutput({
    required this.issues,
    required this.seenTransactionIds,
    required this.seenPaymentIds,
    required this.seenAdvanceIds,
    required this.activePledgedSourceOwner,
  });

  final List<DataCheckIssue> issues;
  final Set<String> seenTransactionIds;
  final Set<String> seenPaymentIds;
  final Set<String> seenAdvanceIds;
  final Map<String, String> activePledgedSourceOwner;
}

_BatchCheckOutput _runBatchCheckInIsolate(_BatchCheckJob job) {
  final ctx = LedgerCheckContext(
    borrowerIds: job.borrowerIds,
    lenderIds: job.lenderIds,
    recordTypeById: job.recordTypeById,
    itemRecordIdByItemId: job.itemRecordIdByItemId,
  )
    ..seenTransactionIds.addAll(job.seenTransactionIds)
    ..seenPaymentIds.addAll(job.seenPaymentIds)
    ..seenAdvanceIds.addAll(job.seenAdvanceIds)
    ..activePledgedSourceOwner.addAll(job.activePledgedSourceOwner);

  final issues = checkLedgerBatch(
    records: job.records,
    ctx: ctx,
    today: job.today,
  );

  return _BatchCheckOutput(
    issues: issues,
    seenTransactionIds: ctx.seenTransactionIds,
    seenPaymentIds: ctx.seenPaymentIds,
    seenAdvanceIds: ctx.seenAdvanceIds,
    activePledgedSourceOwner: ctx.activePledgedSourceOwner,
  );
}

/// Read-only full data check service (D90, D91, Step 10).
///
/// Combines:
/// 1. Pure engine checks (`checkPartyDisplayIds`, `checkLedgerBatch` in `compute()` over
///    500-record batches)
/// 2. Missing item image file check (thumbnails ignored)
/// 3. `PRAGMA foreign_key_check`
/// 4. `record_audit` SHA-256 hash-chain check (`verifyAuditChain`)
///
/// Never mutates ledger data and offers no automatic repair.
class DataCheckService {
  const DataCheckService({
    required this.db,
    required this.recordRepository,
    required this.borrowerRepository,
    required this.lenderRepository,
    required this.auditRepository,
    required this.settingsRepository,
    required this.photoStore,
  });

  final AppDatabase db;
  final RecordRepository recordRepository;
  final BorrowerRepository borrowerRepository;
  final LenderRepository lenderRepository;
  final AuditRepository auditRepository;
  final SettingsRepository settingsRepository;
  final PhotoStore photoStore;

  /// Runs the complete read-only check. When [persistResult] is true (default),
  /// writes `lastDataCheckAt` and `lastDataCheckIssues` (device-local; never raises `dataRevision`).
  Future<DataCheckResult> runCheck({
    DateOnly? today,
    bool persistResult = true,
  }) async {
    final effectiveToday = today ?? Clock.today();
    final issues = <DataCheckIssue>[];

    // 1. Lightweight lookup maps for cross-record invariants
    final borrowers = await borrowerRepository.getAllBorrowersOnce();
    final lenders = await lenderRepository.getAllLendersOnce();
    issues.addAll(
      checkPartyDisplayIds(borrowers: borrowers, lenders: lenders),
    );

    final borrowerIds = {for (final b in borrowers) b.id};
    final lenderIds = {for (final l in lenders) l.id};

    final recTypeRows = await db
        .customSelect('SELECT id, type FROM records;', readsFrom: {db.records})
        .get();
    final recordTypeById = <String, RecordType>{
      for (final r in recTypeRows)
        r.read<String>('id'): RecordType.values.byName(r.read<String>('type')),
    };

    final itemOwnerRows = await db
        .customSelect(
          'SELECT id, record_id FROM ledger_items;',
          readsFrom: {db.ledgerItems},
        )
        .get();
    final itemRecordIdByItemId = <String, String>{
      for (final r in itemOwnerRows)
        r.read<String>('id'): r.read<String>('record_id'),
    };

    // 2. Stream records in batches of 500 and run pure engine checks in compute()
    var seenTxIds = <String>{};
    var seenPayIds = <String>{};
    var seenAdvIds = <String>{};
    var activePledged = <String, String>{};

    await for (final batch in recordRepository.streamAllRecordsInBatches()) {
      final out = await compute(
        _runBatchCheckInIsolate,
        _BatchCheckJob(
          records: batch,
          borrowerIds: borrowerIds,
          lenderIds: lenderIds,
          recordTypeById: recordTypeById,
          itemRecordIdByItemId: itemRecordIdByItemId,
          seenTransactionIds: seenTxIds,
          seenPaymentIds: seenPayIds,
          seenAdvanceIds: seenAdvIds,
          activePledgedSourceOwner: activePledged,
          today: effectiveToday,
        ),
      );
      issues.addAll(out.issues);
      seenTxIds = out.seenTransactionIds;
      seenPayIds = out.seenPaymentIds;
      seenAdvIds = out.seenAdvanceIds;
      activePledged = out.activePledgedSourceOwner;
    }

    // 3. Item image files exist on disk (thumbnails ignored, D90)
    final imgRows = await db
        .customSelect(
          'SELECT ii.file, r.id AS record_id, r.transaction_id '
          'FROM item_images ii '
          'INNER JOIN ledger_items li ON li.id = ii.item_id '
          'INNER JOIN records r ON r.id = li.record_id;',
          readsFrom: {db.itemImages, db.ledgerItems, db.records},
        )
        .get();
    for (final row in imgRows) {
      final relPath = row.read<String>('file');
      final fullPath = photoStore.resolveFullPath(relPath);
      if (!await File(fullPath).exists()) {
        issues.add(
          DataCheckIssue(
            kind: DataCheckIssueKind.missingImageFile,
            recordId: row.read<String>('record_id'),
            transactionId: row.read<String>('transaction_id'),
            detail: 'Missing item image file "$relPath"',
          ),
        );
      }
    }

    // 4. PRAGMA foreign_key_check (D90)
    final fkRows = await db.customSelect('PRAGMA foreign_key_check;').get();
    for (final row in fkRows) {
      final table = row.readNullable<String>('table') ?? 'unknown';
      final parent = row.readNullable<String>('parent') ?? 'unknown';
      issues.add(
        DataCheckIssue(
          kind: DataCheckIssueKind.foreignKeyViolation,
          detail:
              'Foreign key check failed on table "$table" referencing "$parent"',
        ),
      );
    }

    // 5. Streaming audit hash-chain verification (O(1) RAM, D90, D91, D105, Rev 6.42)
    final verifier = AuditChainStreamingVerifier();
    final auditMetaById = <String, ({String entityId, String displayId})>{};
    await for (final batch
        in auditRepository.streamAuditInBatches(orderByRowIdAsc: true)) {
      await verifier.addBatch(batch);
      for (final e in batch) {
        if (auditMetaById.length < 5000) {
          auditMetaById[e.id] = (
            entityId: e.entityId,
            displayId: e.recordDisplayId,
          );
        }
      }
    }
    final chainResult = verifier.finalize();
    if (!chainResult.isIntact) {
      for (final id in chainResult.modifiedIds) {
        final meta = auditMetaById[id];
        issues.add(
          DataCheckIssue(
            kind: DataCheckIssueKind.brokenAuditChain,
            recordId: meta?.entityId,
            transactionId: meta?.displayId,
            detail: 'Audit entry $id failed hash verification',
          ),
        );
      }
      for (final id in chainResult.brokenLinkIds) {
        final meta = auditMetaById[id];
        issues.add(
          DataCheckIssue(
            kind: DataCheckIssueKind.brokenAuditChain,
            recordId: meta?.entityId,
            transactionId: meta?.displayId,
            detail: 'Audit entry $id has a broken prevHash link',
          ),
        );
      }
    }

    final checkedAt = Clock.nowUtcEpoch();
    if (persistResult) {
      await settingsRepository.updateDataCheckResult(
        checkedAtUtcMs: checkedAt,
        issueCount: issues.length,
      );
    }

    return DataCheckResult(
      checkedAtUtcMs: checkedAt,
      issues: List.unmodifiable(issues),
    );
  }
}
