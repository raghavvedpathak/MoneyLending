import 'dart:convert';

import 'package:drift/drift.dart';

import '../../domain/audit_entry.dart';
import '../../domain/caps.dart';
import '../../domain/date_only.dart';
import '../../domain/enums.dart';
import '../../domain/ledger_row.dart';
import '../../domain/repositories.dart';
import '../../engine/ledger_engine.dart';
import '../audit_chain.dart';
import '../database/database.dart';
import 'drift_mappers.dart';

/// Append-only (except D105 monthly age purge) Drift implementation of [AuditRepository]
/// (Step 2, Step 4, D27, D86, D91, D105).
class DriftAuditRepository implements AuditRepository {
  final AppDatabase db;

  const DriftAuditRepository(this.db);

  static const int _sevenDaysMs = 7 * 24 * 3600 * 1000;

  @override
  Future<void> append(AuditEntry entry) async {
    if (entry.hash.isEmpty) {
      await appendChainedAuditEntry(
        db,
        id: entry.id,
        entityKind: entry.entityKind,
        entityId: entry.entityId,
        recordDisplayId: entry.recordDisplayId,
        action: entry.action,
        changedAt: entry.changedAt,
        oldValue: entry.oldValue,
        newValue: entry.newValue,
      );
      return;
    }

    await db.into(db.recordAudit).insert(
          RecordAuditCompanion(
            id: Value(entry.id),
            entityKind: Value(entry.entityKind),
            entityId: Value(entry.entityId),
            recordDisplayId: Value(entry.recordDisplayId),
            action: Value(entry.action),
            changedAt: Value(entry.changedAt),
            oldValue: Value(entry.oldValue),
            newValue: Value(entry.newValue),
            prevHash: Value(entry.prevHash),
            hash: Value(entry.hash),
          ),
        );
  }

  /// Streams audit entries strictly by internal `recordId` (`entityKind == record`),
  /// so reused display IDs (D27) never mix histories.
  @override
  Stream<List<AuditEntry>> watchForRecord(String recordId) {
    return (db.select(db.recordAudit)
          ..where(
            (a) =>
                a.entityKind.equalsValue(AuditEntityKind.record) &
                a.entityId.equals(recordId),
          )
          ..orderBy([
            (a) => OrderingTerm.desc(a.changedAt),
            (a) => OrderingTerm.desc(a.id),
          ]))
        .watch()
        .map((rows) => rows.map(auditEntryFromRow).toList());
  }

  /// Keyset-paged audit log ordered by `(changedAt DESC, id DESC)` (D86, D88).
  @override
  Future<List<AuditEntry>> getAuditPage({
    String? recordDisplayId,
    AuditAction? action,
    AuditPageCursor? cursor,
    int pageSize = 50,
  }) async {
    final whereParts = <String>[];
    final variables = <Variable<Object>>[];

    final trimmedDisplayId = recordDisplayId?.trim();
    if (trimmedDisplayId != null && trimmedDisplayId.isNotEmpty) {
      whereParts.add('record_display_id = ?');
      variables.add(Variable.withString(trimmedDisplayId));
    }
    if (action != null) {
      whereParts.add('action = ?');
      variables.add(Variable.withString(action.name));
    }
    if (cursor != null) {
      whereParts.add('(changed_at, id) < (?, ?)');
      variables.add(Variable.withInt(cursor.changedAt));
      variables.add(Variable.withString(cursor.id));
    }

    final whereClause =
        whereParts.isEmpty ? '' : 'WHERE ${whereParts.join(' AND ')}';
    variables.add(Variable.withInt(pageSize));

    final rows = await db
        .customSelect(
          'SELECT id, entity_kind, entity_id, record_display_id, action, '
          'changed_at, old_value, new_value, prev_hash, hash '
          'FROM record_audit '
          '$whereClause '
          'ORDER BY changed_at DESC, id DESC '
          'LIMIT ?;',
          variables: variables,
          readsFrom: {db.recordAudit},
        )
        .get();

    return [for (final row in rows) _auditFromQueryRow(row)];
  }

  /// Streams audit entries in batches of [batchSize] (default 500) without loading
  /// the whole table into RAM (Rev 6.42, D86, D105).
  @override
  Stream<List<AuditEntry>> streamAuditInBatches({
    int batchSize = 500,
    bool orderByRowIdAsc = false,
  }) async* {
    if (orderByRowIdAsc) {
      int? lastRowId;
      while (true) {
        final rows = lastRowId == null
            ? await db
                .customSelect(
                  'SELECT rowid AS _rid, id, entity_kind, entity_id, '
                  'record_display_id, action, changed_at, old_value, '
                  'new_value, prev_hash, hash '
                  'FROM record_audit ORDER BY rowid ASC LIMIT ?;',
                  variables: [Variable.withInt(batchSize)],
                  readsFrom: {db.recordAudit},
                )
                .get()
            : await db
                .customSelect(
                  'SELECT rowid AS _rid, id, entity_kind, entity_id, '
                  'record_display_id, action, changed_at, old_value, '
                  'new_value, prev_hash, hash '
                  'FROM record_audit WHERE rowid > ? ORDER BY rowid ASC LIMIT ?;',
                  variables: [
                    Variable.withInt(lastRowId),
                    Variable.withInt(batchSize),
                  ],
                  readsFrom: {db.recordAudit},
                )
                .get();
        if (rows.isEmpty) break;
        lastRowId = rows.last.read<int>('_rid');
        yield [for (final row in rows) _auditFromQueryRow(row)];
        if (rows.length < batchSize) break;
      }
      return;
    }

    String? lastId;
    while (true) {
      final query = db.select(db.recordAudit)
        ..orderBy([(a) => OrderingTerm.asc(a.id)])
        ..limit(batchSize);
      if (lastId != null) {
        query.where((a) => a.id.isBiggerThanValue(lastId!));
      }
      final rows = await query.get();
      if (rows.isEmpty) break;
      lastId = rows.last.id;
      yield [for (final r in rows) auditEntryFromRow(r)];
      if (rows.length < batchSize) break;
    }
  }

  /// Returns the latest `audit_purge` entry for the Audit Log footer (D105).
  @override
  Future<AuditEntry?> getLatestPurgeEntry() async {
    final rows = await db
        .customSelect(
          'SELECT id, entity_kind, entity_id, record_display_id, action, '
          'changed_at, old_value, new_value, prev_hash, hash '
          'FROM record_audit '
          'WHERE action = ? '
          'ORDER BY changed_at DESC, id DESC '
          'LIMIT 1;',
          variables: [Variable.withString(AuditAction.audit_purge.name)],
          readsFrom: {db.recordAudit},
        )
        .get();
    if (rows.isEmpty) return null;
    return _auditFromQueryRow(rows.first);
  }

  /// Normative monthly automatic purge (D105):
  /// - Deletes a clean `rowid` prefix (`rowid <= R`) where `R` is found via
  ///   `record_audit_changed_at_id_desc_idx` (no full table scan).
  /// - At most `LedgerCaps.auditPurgeBatchSize` (20,000) rows per transaction,
  ///   appending one chained `audit_purge` entry per batch.
  /// - Raises `dataRevision` for each batch that removes entries (write to `record_audit`).
  /// - Sets `settings.lastAuditPurgeMonth` only after every batch finishes.
  @override
  Future<AuditPurgeResult> purgeOldEntries({
    required int retentionMonths,
    required DateOnly today,
    required int nowUtcEpoch,
    bool hasBrokenAuditChain = false,
  }) async {
    final currentYm =
        '${today.year.toString().padLeft(4, '0')}-${today.month.toString().padLeft(2, '0')}';

    if (retentionMonths <= 0) {
      return const AuditPurgeResult(
        purgedCount: 0,
        batchesRun: 0,
        skipped: true,
        skipReason: AuditPurgeSkipReason.forever,
      );
    }

    final settingsRow = await (db.select(db.settings)
          ..where((s) => s.id.equals(1)))
        .getSingleOrNull();
    if (settingsRow != null) {
      if (settingsRow.lastAuditPurgeMonth == currentYm) {
        return const AuditPurgeResult(
          purgedCount: 0,
          batchesRun: 0,
          skipped: true,
          skipReason: AuditPurgeSkipReason.alreadyPurgedThisMonth,
        );
      }
      if (settingsRow.dbSuspect) {
        return const AuditPurgeResult(
          purgedCount: 0,
          batchesRun: 0,
          skipped: true,
          skipReason: AuditPurgeSkipReason.databaseCheckFailed,
        );
      }
      if (hasBrokenAuditChain || (settingsRow.lastDataCheckIssues ?? 0) > 0) {
        return const AuditPurgeResult(
          purgedCount: 0,
          batchesRun: 0,
          skipped: true,
          skipReason: AuditPurgeSkipReason.dataCheckFoundProblem,
        );
      }
      final lastBackup = settingsRow.lastBackupAt;
      if (lastBackup == null || (nowUtcEpoch - lastBackup) > _sevenDaysMs) {
        return const AuditPurgeResult(
          purgedCount: 0,
          batchesRun: 0,
          skipped: true,
          skipReason: AuditPurgeSkipReason.waitingForRecentBackup,
        );
      }
    } else {
      return const AuditPurgeResult(
        purgedCount: 0,
        batchesRun: 0,
        skipped: true,
        skipReason: AuditPurgeSkipReason.waitingForRecentBackup,
      );
    }

    final firstOfCurrentMonth = DateOnly(today.year, today.month, 1);
    final cutoffDate = addMonths(firstOfCurrentMonth, -retentionMonths);
    final cutoffEpoch = DateTime.utc(
      cutoffDate.year,
      cutoffDate.month,
      cutoffDate.day,
    ).millisecondsSinceEpoch;

    var totalPurged = 0;
    var batchesRun = 0;

    while (true) {
      // Find prefix ceiling R using record_audit_changed_at_id_desc_idx (no full SCAN).
      final minKeptRow = await db
          .customSelect(
            'SELECT MIN(rowid) AS min_rid FROM record_audit WHERE changed_at >= ?;',
            variables: [Variable.withInt(cutoffEpoch)],
            readsFrom: {db.recordAudit},
          )
          .getSingle();
      final minKeptRid = minKeptRow.readNullable<int>('min_rid');

      int? ceilingRid;
      if (minKeptRid != null) {
        ceilingRid = minKeptRid - 1;
      } else {
        final maxRow = await db
            .customSelect(
              'SELECT rowid AS max_rid FROM record_audit ORDER BY rowid DESC LIMIT 1;',
              readsFrom: {db.recordAudit},
            )
            .getSingleOrNull();
        ceilingRid = maxRow?.read<int>('max_rid');
      }

      if (ceilingRid == null || ceilingRid <= 0) {
        break;
      }
      final hasCandidate = await db
          .customSelect(
            'SELECT 1 FROM record_audit WHERE rowid <= ? LIMIT 1;',
            variables: [Variable.withInt(ceilingRid)],
            readsFrom: {db.recordAudit},
          )
          .getSingleOrNull();
      if (hasCandidate == null) {
        break;
      }

      final purgedInBatch = await db.transactionWithDataRevision(() async {
        final statsRow = await db
            .customSelect(
              'WITH batch AS ('
              '  SELECT rowid AS rid, changed_at '
              '  FROM record_audit '
              '  WHERE rowid <= ? '
              '  ORDER BY rowid ASC '
              '  LIMIT ?'
              ') '
              'SELECT COUNT(*) AS cnt, '
              '  MAX(rid) AS max_rid, '
              '  MIN(changed_at) AS from_changed_at, '
              '  MAX(changed_at) AS through_changed_at '
              'FROM batch;',
              variables: [
                Variable.withInt(ceilingRid!),
                Variable.withInt(LedgerCaps.auditPurgeBatchSize),
              ],
              readsFrom: {db.recordAudit},
            )
            .getSingle();

        final cnt = statsRow.read<int>('cnt');
        if (cnt == 0) return 0;

        final maxRid = statsRow.read<int>('max_rid');
        final fromChangedAt = statsRow.read<int>('from_changed_at');
        final throughChangedAt = statsRow.read<int>('through_changed_at');

        final lastRow = await db
            .customSelect(
              'SELECT hash FROM record_audit WHERE rowid = ?;',
              variables: [Variable.withInt(maxRid)],
              readsFrom: {db.recordAudit},
            )
            .getSingle();
        final lastPurgedHash = lastRow.read<String>('hash');

        await db.customUpdate(
          'DELETE FROM record_audit WHERE rowid <= ?;',
          variables: [Variable.withInt(maxRid)],
          updates: {db.recordAudit},
        );

        await appendChainedAuditEntry(
          db,
          entityKind: AuditEntityKind.backup,
          entityId: currentYm,
          recordDisplayId: currentYm,
          action: AuditAction.audit_purge,
          changedAt: nowUtcEpoch,
          newValue: jsonEncode(<String, Object?>{
            'purgedCount': cnt,
            'fromChangedAt': fromChangedAt,
            'throughChangedAt': throughChangedAt,
            'lastPurgedHash': lastPurgedHash,
          }),
        );

        return cnt;
      });

      if (purgedInBatch == 0) break;
      totalPurged += purgedInBatch;
      batchesRun++;
    }

    // Device-local marker update (does NOT raise dataRevision; D48, D105).
    await (db.update(db.settings)..where((s) => s.id.equals(1))).write(
      SettingsCompanion(lastAuditPurgeMonth: Value(currentYm)),
    );

    return AuditPurgeResult(
      purgedCount: totalPurged,
      batchesRun: batchesRun,
    );
  }

  AuditEntry _auditFromQueryRow(QueryRow row) {
    return AuditEntry(
      id: row.read<String>('id'),
      entityKind:
          AuditEntityKind.values.byName(row.read<String>('entity_kind')),
      entityId: row.read<String>('entity_id'),
      recordDisplayId: row.read<String>('record_display_id'),
      action: AuditAction.values.byName(row.read<String>('action')),
      changedAt: row.read<int>('changed_at'),
      oldValue: row.readNullable<String>('old_value'),
      newValue: row.readNullable<String>('new_value'),
      prevHash: row.readNullable<String>('prev_hash'),
      hash: row.read<String>('hash'),
    );
  }

  @Deprecated('Replaced by keyset-paged getAuditPage in Rev 6.32 D86')
  @override
  Stream<List<AuditEntry>> watchAll() {
    return (db.select(db.recordAudit)
          ..orderBy([
            (a) => OrderingTerm.desc(a.changedAt),
            (a) => OrderingTerm.desc(a.id),
          ]))
        .watch()
        .map((rows) => rows.map(auditEntryFromRow).toList());
  }

  @Deprecated('Replaced by streamAuditInBatches(500) in Rev 6.42 D86/D105')
  @override
  Future<List<AuditEntry>> getAllOnce() async {
    final rows = await (db.select(db.recordAudit)
          ..orderBy([
            (a) => OrderingTerm.desc(a.changedAt),
            (a) => OrderingTerm.desc(a.id),
          ]))
        .get();
    return rows.map(auditEntryFromRow).toList();
  }

  @override
  Future<void> clearAll() async {
    await db.delete(db.recordAudit).go();
  }
}
