import 'package:drift/drift.dart';

import '../../domain/audit_entry.dart';
import '../../domain/enums.dart';
import '../../domain/repositories.dart';
import '../database/database.dart';
import 'drift_mappers.dart';

/// Append-only Drift implementation of [AuditRepository] (§4).
///
/// Contains NO update or single-row delete methods.
class DriftAuditRepository implements AuditRepository {
  final AppDatabase db;

  const DriftAuditRepository(this.db);

  @override
  Future<void> append(AuditEntry entry) async {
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
          ),
        );
  }

  @override
  Stream<List<AuditEntry>> watchForRecord(String recordId) {
    return db.customSelect(
      'SELECT 1',
      readsFrom: {db.recordAudit, db.records},
    ).watch().asyncMap((_) async {
      // Resolve transactionId from live record OR from previous audit entries
      final liveRec = await (db.select(db.records)
            ..where((r) => r.id.equals(recordId)))
          .getSingleOrNull();

      String? txId = liveRec?.transactionId;
      if (txId == null) {
        final selfAudit = await (db.select(db.recordAudit)
              ..where((a) => a.entityId.equals(recordId))
              ..limit(1))
            .getSingleOrNull();
        txId = selfAudit?.recordDisplayId;
      }

      final resolvedTxId = txId;
      final query = db.select(db.recordAudit);
      if (resolvedTxId != null) {
        query.where(
          (a) =>
              a.entityId.equals(recordId) |
              (a.recordDisplayId.equals(resolvedTxId) &
                  (a.entityKind.equalsValue(AuditEntityKind.record) |
                      a.entityKind.equalsValue(AuditEntityKind.payment))),
        );
      } else {
        query.where((a) => a.entityId.equals(recordId));
      }

      query.orderBy([
        (a) => OrderingTerm.desc(a.changedAt),
        (a) => OrderingTerm.asc(a.id),
      ]);

      final rows = await query.get();
      return rows.map(auditEntryFromRow).toList();
    });
  }

  @override
  Stream<List<AuditEntry>> watchAll() {
    return (db.select(db.recordAudit)
          ..orderBy([
            (a) => OrderingTerm.desc(a.changedAt),
            (a) => OrderingTerm.asc(a.id),
          ]))
        .watch()
        .map((rows) => rows.map(auditEntryFromRow).toList());
  }

  @override
  Future<List<AuditEntry>> getAllOnce() async {
    final rows = await (db.select(db.recordAudit)
          ..orderBy([
            (a) => OrderingTerm.desc(a.changedAt),
            (a) => OrderingTerm.asc(a.id),
          ]))
        .get();
    return rows.map(auditEntryFromRow).toList();
  }

  @override
  Future<void> clearAll() async {
    await db.delete(db.recordAudit).go();
  }
}
