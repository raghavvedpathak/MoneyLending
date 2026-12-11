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
import '../database/database.dart';
import 'drift_mappers.dart';

/// Drift implementation of [LenderRepository] (Step 4, D27, D63, D67).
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

          final liveRows = await (db.select(db.lenders)
                ..where((l) => l.displayId.like('$prefix%')))
              .get();
          final retiredRows = await (db.select(db.retiredIds)
                ..where(
                  (r) =>
                      r.kind.equalsValue(IdKind.lender) &
                      r.displayId.like('$prefix%'),
                ))
              .get();

          final nextSeq = nextSequence(
            prefix,
            liveRows.map((e) => e.displayId),
            retiredRows.map((e) => e.displayId),
          );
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

          await db.into(db.recordAudit).insert(
                RecordAuditCompanion(
                  id: Value(AppDatabase.newId()),
                  entityKind: const Value(AuditEntityKind.lender),
                  entityId: Value(id),
                  recordDisplayId: Value(displayId),
                  action: const Value(AuditAction.party_create),
                  changedAt: Value(now),
                  newValue: Value(
                    jsonEncode({
                      'lenderType': lenderType.name,
                      'name': trimmedName,
                      'phone': normalizedPhone,
                      if (normalizedInst != null)
                        'institutionDetails': normalizedInst,
                    }),
                  ),
                ),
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

        await db.into(db.recordAudit).insert(
              RecordAuditCompanion(
                id: Value(AppDatabase.newId()),
                entityKind: const Value(AuditEntityKind.lender),
                entityId: Value(existing.id),
                recordDisplayId: Value(existing.displayId),
                action: const Value(AuditAction.party_edit),
                changedAt: Value(now),
                oldValue: Value(jsonEncode(oldChanged)),
                newValue: Value(jsonEncode(newChanged)),
              ),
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
        await db.into(db.recordAudit).insert(
              RecordAuditCompanion(
                id: Value(AppDatabase.newId()),
                entityKind: const Value(AuditEntityKind.lender),
                entityId: Value(existing.id),
                recordDisplayId: Value(existing.displayId),
                action: const Value(AuditAction.party_delete),
                changedAt: Value(now),
              ),
            );

        // Unlinked delete does NOT write retired_ids (D27).
        await (db.delete(db.lenders)..where((l) => l.id.equals(id))).go();
      }),
    );
  }
}
