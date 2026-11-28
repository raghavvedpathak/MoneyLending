import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:synchronized/synchronized.dart';

import '../../clock/clock.dart';
import '../../domain/date_only.dart';
import '../../domain/enums.dart';
import '../../domain/exceptions.dart';
import '../../domain/id_scheme.dart';
import '../../domain/party.dart' as domain;
import '../../domain/repositories.dart';
import '../../domain/retired_id.dart';
import '../database/database.dart';
import 'drift_mappers.dart';

/// Drift implementation of [LenderRepository] (§4).
class DriftLenderRepository implements LenderRepository {
  final AppDatabase db;
  final Lock _insertLock;

  DriftLenderRepository(
    this.db, {
    Lock? insertLock,
  }) : _insertLock = insertLock ?? Lock();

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
      throw const DomainValidationException('Lender name cannot be empty',
          field: 'name');
    }
    // G.6 Gate 13 (R621-5, D63):
    // Institution requires name + institutionDetails; individual requires name only;
    // phone is optional for both.
    if (lenderType.isInstitution &&
        (institutionDetails == null || institutionDetails.trim().isEmpty)) {
      throw const DomainValidationException(
        'Institution details are required for an institution lender',
        field: 'institutionDetails',
      );
    }
  }

  @override
  Future<domain.Lender> insertLenderWithSequence({
    required LenderType lenderType,
    required String name,
    String phone = '',
    String? institutionDetails,
    String? notes,
    DateOnly? createdDate,
  }) async {
    final trimmedName = name.trim();
    final trimmedPhone = phone.trim();
    final trimmedInst = institutionDetails?.trim();
    _validateLenderFields(
      lenderType: lenderType,
      name: trimmedName,
      institutionDetails: trimmedInst,
    );

    return _insertLock.synchronized(() {
      return guardSqliteConstraints(() => db.transactionWithDataRevisionRetry(() async {
        final refDate = (createdDate ?? Clock.today()).toLocalMidnight();
        final prefix = IdScheme.lenderPrefix(refDate);

        final liveRows = await (db.select(db.lenders)
              ..where((l) => l.displayId.like('$prefix%')))
            .get();
        final retiredRows = await (db.select(db.retiredIds)
              ..where((r) =>
                  r.kind.equalsValue(IdKind.lender) &
                  r.displayId.like('$prefix%')))
            .get();

        final nextSeq = IdScheme.computeNextSequence(
          prefix,
          [
            ...liveRows.map((e) => e.displayId),
            ...retiredRows.map((e) => e.displayId),
          ],
        );
        final displayId = IdScheme.generateLenderId(refDate, nextSeq);

        final id = AppDatabase.newId();
        final now = Clock.nowUtcEpoch();
        final trimmedNotes = notes?.trim();

        await db.into(db.lenders).insert(
              LendersCompanion(
                id: Value(id),
                displayId: Value(displayId),
                lenderType: Value(lenderType),
                name: Value(trimmedName),
                phone: Value(trimmedPhone),
                institutionDetails: Value(trimmedInst),
                notes: Value(trimmedNotes),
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
                newValue: Value(jsonEncode({
                  'lenderType': lenderType.name,
                  'name': trimmedName,
                  'phone': trimmedPhone,
                  'institutionDetails': ?trimmedInst,
                  'notes': ?trimmedNotes,
                })),
              ),
            );

        return domain.Lender(
          id: id,
          displayId: displayId,
          lenderType: lenderType,
          name: trimmedName,
          phone: trimmedPhone,
          institutionDetails: trimmedInst,
          notes: trimmedNotes,
          createdAt: now,
          updatedAt: now,
        );
      }));
    });
  }

  @override
  Future<domain.Lender> updateLender(domain.Lender lender) async {
    final trimmedName = lender.name.trim();
    final trimmedPhone = lender.phone.trim();
    final trimmedInst = lender.institutionDetails?.trim();
    _validateLenderFields(
      lenderType: lender.lenderType,
      name: trimmedName,
      institutionDetails: trimmedInst,
    );

    return guardSqliteConstraints(() => db.transactionWithDataRevision(() async {
      final existing = await (db.select(db.lenders)
            ..where((l) => l.id.equals(lender.id)))
          .getSingleOrNull();
      if (existing == null) {
        throw RecordNotFoundException('lender', lender.id);
      }

      final trimmedNotes = lender.notes?.trim();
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
      if (existing.phone != trimmedPhone) {
        oldChanged['phone'] = existing.phone;
        newChanged['phone'] = trimmedPhone;
      }
      if (existing.institutionDetails != trimmedInst) {
        oldChanged['institutionDetails'] = existing.institutionDetails;
        newChanged['institutionDetails'] = trimmedInst;
      }
      if (existing.notes != trimmedNotes) {
        oldChanged['notes'] = existing.notes;
        newChanged['notes'] = trimmedNotes;
      }

      await (db.update(db.lenders)..where((l) => l.id.equals(lender.id))).write(
        LendersCompanion(
          lenderType: Value(lender.lenderType),
          name: Value(trimmedName),
          phone: Value(trimmedPhone),
          institutionDetails: Value(trimmedInst),
          notes: Value(trimmedNotes),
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
        phone: trimmedPhone,
        institutionDetails: trimmedInst,
        notes: trimmedNotes,
        createdAt: existing.createdAt,
        updatedAt: now,
      );
    }));
  }

  @override
  Future<void> deleteLender(String id) async {
    return guardSqliteConstraints(() => db.transactionWithDataRevision(() async {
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

      // Nothing was linked -> do NOT write retired_ids, so highest number is freed
      await (db.delete(db.lenders)..where((l) => l.id.equals(id))).go();
    }));
  }
}
