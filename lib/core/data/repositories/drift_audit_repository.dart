import 'package:drift/drift.dart';

import '../../domain/audit_entry.dart';
import '../../domain/enums.dart';
import '../../domain/ledger_row.dart';
import '../../domain/repositories.dart';
import '../audit_chain.dart';
import '../database/database.dart';
import 'drift_mappers.dart';

/// Append-only Drift implementation of [AuditRepository] (Step 2, Step 4, D27, D86, D91).
///
/// Contains NO update or single-row delete methods.
class DriftAuditRepository implements AuditRepository {
  final AppDatabase db;

  const DriftAuditRepository(this.db);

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
  /// Uses `record_audit_changed_at_id_desc_idx` with zero OFFSET scan.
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

    return [
      for (final row in rows)
        AuditEntry(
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
        ),
    ];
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
