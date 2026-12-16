import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:synchronized/synchronized.dart';

import '../../clock/clock.dart';
import '../../domain/date_only.dart';
import '../../domain/enums.dart';
import '../../domain/exceptions.dart';
import '../../domain/party.dart' as domain;
import '../../domain/repositories.dart';
import '../../domain/retired_id.dart';
import '../../engine/ledger_engine.dart';
import '../audit_chain.dart';
import '../database/database.dart';
import 'drift_mappers.dart';

/// Drift implementation of [LenderRepository] (Step 4, D27, D63, D67, D88, D91).
class DriftLenderRepository implements LenderRepository {
  DriftLenderRepository(
    this.db, {
    Lock? insertLock,
  }) : _insertLock = insertLock ?? Lock();

  final AppDatabase db;
  final Lock _insertLock;

  @override
  Stream<List<domain.Lender>> watchAllLenders() {
    return (db.select(db.lenders)
          ..orderBy([
            (l) => OrderingTerm.asc(l.createdAt),
            (l) => OrderingTerm.asc(l.id),
          ]))
        .watch()
        .map((rows) => rows.map(lenderFromRow).toList());
  }

  @override
  Future<List<domain.Lender>> getAllLendersOnce() async {
    final rows = await (db.select(db.lenders)
          ..orderBy([
            (l) => OrderingTerm.asc(l.createdAt),
            (l) => OrderingTerm.asc(l.id),
          ]))
        .get();
    return rows.map(lenderFromRow).toList();
  }

  @override
  Stream<domain.Lender?> watchLenderById(String id) {
    return (db.select(db.lenders)..where((l) => l.id.equals(id)))
        .watchSingleOrNull()
        .map((row) => row == null ? null : lenderFromRow(row));
  }

  @override
  Future<domain.Lender?> getLenderById(String id) async {
    final row = await (db.select(db.lenders)..where((l) => l.id.equals(id)))
        .getSingleOrNull();
    return row == null ? null : lenderFromRow(row);
  }

  void _validateLenderFields({
    required LenderType lenderType,
    required String name,
    String? institutionDetails,
  }) {
    if (name.trim().isEmpty) {
      throw const DomainValidationException('lender_name_empty', field: 'name');
    }
    // G.6 Gate 13 (D63): Institution requires name + institutionDetails;
    // individual requires name only; phone is optional for both.
    if (lenderType.isInstitution &&
        (institutionDetails == null || institutionDetails.trim().isEmpty)) {
      throw const DomainValidationException(
        'institution_details_required',
        field: 'institutionDetails',
      );
    }
  }

  @override
  Future<domain.Lender> insertLenderWithSequence({
    required LenderType lenderType,
    required String name,
    String? phone,
    String? institutionDetails,
    DateOnly? createdDate,
  }) async {
    final trimmedName = name.trim();
    final normalizedPhone = normalizeOptionalText(phone);
    final normalizedInst = normalizeOptionalText(institutionDetails);
    _validateLenderFields(
      lenderType: lenderType,
      name: trimmedName,
      institutionDetails: normalizedInst,
    );

    return _insertLock.synchronized(() {
      return guardSqliteConstraints(
        () => db.transactionWithDataRevisionRetry(() async {
          final refDate = (createdDate ?? Clock.today()).toLocalMidnight();
          final prefix = lenderIdPrefix(refDate);
          final upperBound = '$prefix~';

          // D88(5): Range seek on unique index (no LIKE scan, no MAX/ORDER BY on ID text)
          final liveRows = await (db.selectOnly(db.lenders)
                ..addColumns([db.lenders.displayId])
                ..where(
                  db.lenders.displayId.isBiggerOrEqualValue(prefix) &
                      db.lenders.displayId.isSmallerThanValue(upperBound),
                ))
              .map((row) => row.read(db.lenders.displayId)!)
              .get();
          final retiredRows = await (db.selectOnly(db.retiredIds)
                ..addColumns([db.retiredIds.displayId])
                ..where(
                  db.retiredIds.kind.equalsValue(IdKind.lender) &
                      db.retiredIds.displayId.isBiggerOrEqualValue(prefix) &
                      db.retiredIds.displayId.isSmallerThanValue(upperBound),
                ))
              .map((row) => row.read(db.retiredIds.displayId)!)
              .get();

          final nextSeq = nextSequence(prefix, liveRows, retiredRows);
          final displayId = formatDisplayId(prefix, nextSeq);

          final id = AppDatabase.newId();
          final now = Clock.nowUtcEpoch();

          await db.into(db.lenders).insert(
                LendersCompanion(
                  id: Value(id),
                  displayId: Value(displayId),
                  lenderType: Value(lenderType),
                  name: Value(trimmedName),
                  phone: Value(normalizedPhone),
                  institutionDetails: Value(normalizedInst),
                  createdAt: Value(now),
                  updatedAt: Value(now),
                ),
              );

          await appendChainedAuditEntry(
            db,
            entityKind: AuditEntityKind.lender,
            entityId: id,
            recordDisplayId: displayId,
            action: AuditAction.party_create,
            changedAt: now,
            newValue: jsonEncode({
              'lenderType': lenderType.name,
              'name': trimmedName,
              'phone': normalizedPhone,
              if (normalizedInst != null) 'institutionDetails': normalizedInst,
            }),
          );

          return domain.Lender(
            id: id,
            displayId: displayId,
            lenderType: lenderType,
            name: trimmedName,
            phone: normalizedPhone,
            institutionDetails: normalizedInst,
            createdAt: now,
            updatedAt: now,
          );
        }),
      );
    });
  }

  @override
  Future<domain.Lender> updateLender(domain.Lender lender) async {
    final trimmedName = lender.name.trim();
    final normalizedPhone = normalizeOptionalText(lender.phone);
    final normalizedInst = normalizeOptionalText(lender.institutionDetails);
    _validateLenderFields(
      lenderType: lender.lenderType,
      name: trimmedName,
      institutionDetails: normalizedInst,
    );

    return guardSqliteConstraints(
      () => db.transactionWithDataRevision(() async {
        final existing = await (db.select(db.lenders)
              ..where((l) => l.id.equals(lender.id)))
            .getSingleOrNull();
        if (existing == null) {
          throw RecordNotFoundException('lender', lender.id);
        }

        final now = Clock.nowUtcEpoch();
        final oldChanged = <String, dynamic>{};
        final newChanged = <String, dynamic>{};

        if (existing.lenderType != lender.lenderType) {
          oldChanged['lenderType'] = existing.lenderType.name;
          newChanged['lenderType'] = lender.lenderType.name;
        }
        if (existing.name != trimmedName) {
          oldChanged['name'] = existing.name;
          newChanged['name'] = trimmedName;
        }
        if (existing.phone != normalizedPhone) {
          oldChanged['phone'] = existing.phone;
          newChanged['phone'] = normalizedPhone;
        }
        if (existing.institutionDetails != normalizedInst) {
          oldChanged['institutionDetails'] = existing.institutionDetails;
          newChanged['institutionDetails'] = normalizedInst;
        }

        await (db.update(db.lenders)..where((l) => l.id.equals(lender.id)))
            .write(
          LendersCompanion(
            lenderType: Value(lender.lenderType),
            name: Value(trimmedName),
            phone: Value(normalizedPhone),
            institutionDetails: Value(normalizedInst),
            updatedAt: Value(now),
          ),
        );

        await appendChainedAuditEntry(
          db,
          entityKind: AuditEntityKind.lender,
          entityId: existing.id,
          recordDisplayId: existing.displayId,
          action: AuditAction.party_edit,
          changedAt: now,
          oldValue: jsonEncode(oldChanged),
          newValue: jsonEncode(newChanged),
        );

        return domain.Lender(
          id: existing.id,
          displayId: existing.displayId,
          lenderType: lender.lenderType,
          name: trimmedName,
          phone: normalizedPhone,
          institutionDetails: normalizedInst,
          createdAt: existing.createdAt,
          updatedAt: now,
        );
      }),
    );
  }

  @override
  Future<void> deleteLender(String id) async {
    return guardSqliteConstraints(
      () => db.transactionWithDataRevision(() async {
        final existing = await (db.select(db.lenders)
              ..where((l) => l.id.equals(id)))
            .getSingleOrNull();
        if (existing == null) {
          throw RecordNotFoundException('lender', id);
        }

        final linkedRecords = await (db.select(db.records)
              ..where((r) => r.lenderId.equals(id)))
            .get();
        if (linkedRecords.isNotEmpty) {
          throw LenderHasRecordsException(
            lenderId: id,
            recordCount: linkedRecords.length,
          );
        }

        final now = Clock.nowUtcEpoch();
        await appendChainedAuditEntry(
          db,
          entityKind: AuditEntityKind.lender,
          entityId: existing.id,
          recordDisplayId: existing.displayId,
          action: AuditAction.party_delete,
          changedAt: now,
        );

        // Unlinked delete does NOT write retired_ids (D27).
        await (db.delete(db.lenders)..where((l) => l.id.equals(id))).go();
      }),
    );
  }
}
