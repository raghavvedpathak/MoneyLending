import 'dart:convert';
import 'package:drift/drift.dart';

import '../../clock/clock.dart';
import '../../domain/date_only.dart';
import '../../domain/enums.dart';
import '../../domain/retired_id.dart';
import '../../engine/ledger_engine.dart';
import '../database/database.dart';

/// Central repository managing transactions, audit logs, and data revision (§2).
class LedgerRepository {
  final AppDatabase db;

  LedgerRepository(this.db);

  // ==========================================================================
  // BORROWERS & LENDERS
  // ==========================================================================

  Future<void> createBorrower(BorrowersCompanion companion) {
    return db.transactionWithDataRevision(() async {
      await db.into(db.borrowers).insert(companion);
      await db.into(db.recordAudit).insert(
            RecordAuditCompanion(
              id: Value(AppDatabase.newId()),
              entityKind: const Value(AuditEntityKind.borrower),
              entityId: Value(companion.id.value),
              recordDisplayId: Value(companion.displayId.value),
              action: const Value(AuditAction.party_create),
              changedAt: Value(Clock.nowUtcEpoch()),
              newValue: Value(jsonEncode({
                'name': companion.name.value,
                'phone': companion.phone.value,
                'address': companion.address.value,
              })),
            ),
          );
    });
  }

  Future<void> deleteBorrower(String id, String displayId) {
    return db.transactionWithDataRevision(() async {
      await (db.delete(db.borrowers)..where((b) => b.id.equals(id))).go();
      await db.into(db.recordAudit).insert(
            RecordAuditCompanion(
              id: Value(AppDatabase.newId()),
              entityKind: const Value(AuditEntityKind.borrower),
              entityId: Value(id),
              recordDisplayId: Value(displayId),
              action: const Value(AuditAction.party_delete),
              changedAt: Value(Clock.nowUtcEpoch()),
            ),
          );
    });
  }

  Future<void> createLender(LendersCompanion companion) {
    return db.transactionWithDataRevision(() async {
      await db.into(db.lenders).insert(companion);
      await db.into(db.recordAudit).insert(
            RecordAuditCompanion(
              id: Value(AppDatabase.newId()),
              entityKind: const Value(AuditEntityKind.lender),
              entityId: Value(companion.id.value),
              recordDisplayId: Value(companion.displayId.value),
              action: const Value(AuditAction.party_create),
              changedAt: Value(Clock.nowUtcEpoch()),
              newValue: Value(jsonEncode({
                'name': companion.name.value,
                'phone': companion.phone.value,
                'lenderType': companion.lenderType.value.name,
              })),
            ),
          );
    });
  }

  Future<void> deleteLender(String id, String displayId) {
    return db.transactionWithDataRevision(() async {
      await (db.delete(db.lenders)..where((l) => l.id.equals(id))).go();
      await db.into(db.recordAudit).insert(
            RecordAuditCompanion(
              id: Value(AppDatabase.newId()),
              entityKind: const Value(AuditEntityKind.lender),
              entityId: Value(id),
              recordDisplayId: Value(displayId),
              action: const Value(AuditAction.party_delete),
              changedAt: Value(Clock.nowUtcEpoch()),
            ),
          );
    });
  }

  // ==========================================================================
  // RECORDS
  // ==========================================================================

  Future<void> insertRecord(
    RecordsCompanion record, {
    List<LedgerItemsCompanion> items = const [],
  }) {
    return db.transactionWithDataRevision(() async {
      await db.into(db.records).insert(record);
      for (final item in items) {
        await db.into(db.ledgerItems).insert(item);
      }
      await db.into(db.recordAudit).insert(
            RecordAuditCompanion(
              id: Value(AppDatabase.newId()),
              entityKind: const Value(AuditEntityKind.record),
              entityId: Value(record.id.value),
              recordDisplayId: Value(record.transactionId.value),
              action: const Value(AuditAction.record_create),
              changedAt: Value(Clock.nowUtcEpoch()),
              newValue: Value(jsonEncode({
                'type': record.type.value.name,
                'principalAmount': record.principalAmount.value.paise,
                'interestRate': record.interestRate.value,
                'startDate': record.startDate.value.toIsoDateString(),
              })),
            ),
          );
    });
  }

  Future<void> updateRecord(
    String recordId, {
    required RecordsCompanion updates,
  }) {
    return db.transactionWithDataRevision(() async {
      // updatedAt changes on edit; createdAt is preserved and never changes
      final safeUpdates = updates.copyWith(
        updatedAt: Value(Clock.nowUtcEpoch()),
      );
      await (db.update(db.records)..where((r) => r.id.equals(recordId))).write(safeUpdates);

      final row = await (db.select(db.records)..where((r) => r.id.equals(recordId))).getSingle();
      await db.into(db.recordAudit).insert(
            RecordAuditCompanion(
              id: Value(AppDatabase.newId()),
              entityKind: const Value(AuditEntityKind.record),
              entityId: Value(recordId),
              recordDisplayId: Value(row.transactionId),
              action: const Value(AuditAction.record_edit),
              changedAt: Value(Clock.nowUtcEpoch()),
            ),
          );
    });
  }

  Future<void> settleRecord(
    String recordId, {
    Money writeOffAmount = const Money(0),
    DateOnly? settledDate,
  }) {
    return db.transactionWithDataRevision(() async {
      final now = Clock.nowUtcEpoch();
      final effectiveSettledDate = settledDate ?? Clock.today();

      final row = await (db.select(db.records)..where((r) => r.id.equals(recordId))).getSingle();

      await (db.update(db.records)..where((r) => r.id.equals(recordId))).write(
        RecordsCompanion(
          status: const Value(RecordStatus.settled),
          settledDate: Value(effectiveSettledDate),
          updatedAt: Value(now),
        ),
      );

      // The record_settle newValue carries writeOffAmount (paise; 0 when nothing is written off)
      await db.into(db.recordAudit).insert(
            RecordAuditCompanion(
              id: Value(AppDatabase.newId()),
              entityKind: const Value(AuditEntityKind.record),
              entityId: Value(recordId),
              recordDisplayId: Value(row.transactionId),
              action: const Value(AuditAction.record_settle),
              changedAt: Value(now),
              newValue: Value(jsonEncode({
                'writeOffAmount': writeOffAmount.paise,
                'settledDate': effectiveSettledDate.toIsoDateString(),
              })),
            ),
          );
    });
  }

  Future<void> reopenRecord(String recordId) {
    return db.transactionWithDataRevision(() async {
      final now = Clock.nowUtcEpoch();
      final row = await (db.select(db.records)..where((r) => r.id.equals(recordId))).getSingle();

      await (db.update(db.records)..where((r) => r.id.equals(recordId))).write(
        RecordsCompanion(
          status: const Value(RecordStatus.active),
          settledDate: const Value(null),
          updatedAt: Value(now),
        ),
      );

      await db.into(db.recordAudit).insert(
            RecordAuditCompanion(
              id: Value(AppDatabase.newId()),
              entityKind: const Value(AuditEntityKind.record),
              entityId: Value(recordId),
              recordDisplayId: Value(row.transactionId),
              action: const Value(AuditAction.record_reopen),
              changedAt: Value(now),
            ),
          );
    });
  }

  Future<void> forceDeleteRecord(String recordId) {
    return db.transactionWithDataRevision(() async {
      final row = await (db.select(db.records)..where((r) => r.id.equals(recordId))).getSingle();
      final paymentRows = await (db.select(db.payments)..where((p) => p.recordId.equals(recordId))).get();

      final now = Clock.nowUtcEpoch();

      // Write retired_ids for transactionId and all payments
      await db.into(db.retiredIds).insert(
            RetiredIdsCompanion(
              kind: const Value(IdKind.transaction),
              displayId: Value(row.transactionId),
              retiredAt: Value(now),
            ),
            mode: InsertMode.insertOrIgnore,
          );

      for (final p in paymentRows) {
        await db.into(db.retiredIds).insert(
              RetiredIdsCompanion(
                kind: const Value(IdKind.payment),
                displayId: Value(p.paymentId),
                retiredAt: Value(now),
              ),
              mode: InsertMode.insertOrIgnore,
            );
      }

      await db.into(db.recordAudit).insert(
            RecordAuditCompanion(
              id: Value(AppDatabase.newId()),
              entityKind: const Value(AuditEntityKind.record),
              entityId: Value(recordId),
              recordDisplayId: Value(row.transactionId),
              action: const Value(AuditAction.record_force_delete),
              changedAt: Value(now),
            ),
          );

      // Delete record: cascades to ledger_items, item_images, payments;
      // sets linkedRecordId to null on any linked Lender records (onDelete setNull)
      await (db.delete(db.records)..where((r) => r.id.equals(recordId))).go();
    });
  }

  // ==========================================================================
  // PAYMENTS
  // ==========================================================================

  Future<void> addPayment(PaymentsCompanion payment) {
    return db.transactionWithDataRevision(() async {
      await db.into(db.payments).insert(payment);

      final now = Clock.nowUtcEpoch();
      // Record updatedAt is updated inside every transaction that touches it
      await (db.update(db.records)..where((r) => r.id.equals(payment.recordId.value))).write(
        RecordsCompanion(
          updatedAt: Value(now),
        ),
      );

      final recordRow = await (db.select(db.records)..where((r) => r.id.equals(payment.recordId.value))).getSingle();

      await db.into(db.recordAudit).insert(
            RecordAuditCompanion(
              id: Value(AppDatabase.newId()),
              entityKind: const Value(AuditEntityKind.payment),
              entityId: Value(payment.id.value),
              recordDisplayId: Value(recordRow.transactionId),
              action: const Value(AuditAction.payment_add),
              changedAt: Value(now),
              newValue: Value(jsonEncode({
                'paymentId': payment.paymentId.value,
                'amount': payment.amount.value.paise,
                'interestPaid': payment.interestPaid.value.paise,
                'principalPaid': payment.principalPaid.value.paise,
              })),
            ),
          );
    });
  }

  Future<void> deletePayment(String paymentId) {
    return db.transactionWithDataRevision(() async {
      final payment = await (db.select(db.payments)..where((p) => p.id.equals(paymentId))).getSingle();
      final now = Clock.nowUtcEpoch();

      await (db.delete(db.payments)..where((p) => p.id.equals(paymentId))).go();

      // Record updatedAt changes
      await (db.update(db.records)..where((r) => r.id.equals(payment.recordId))).write(
        RecordsCompanion(
          updatedAt: Value(now),
        ),
      );

      final recordRow = await (db.select(db.records)..where((r) => r.id.equals(payment.recordId))).getSingle();

      await db.into(db.recordAudit).insert(
            RecordAuditCompanion(
              id: Value(AppDatabase.newId()),
              entityKind: const Value(AuditEntityKind.payment),
              entityId: Value(paymentId),
              recordDisplayId: Value(recordRow.transactionId),
              action: const Value(AuditAction.payment_delete),
              changedAt: Value(now),
            ),
          );
    });
  }

  // ==========================================================================
  // SETTINGS (Device-local updates do NOT raise dataRevision)
  // ==========================================================================

  Future<void> updateDeviceLocalBackupState({
    int? lastBackupAt,
    int? backedUpRevision,
    String? lastBackupError,
    String? restoreToken,
    String? backupFolder,
  }) {
    // Direct update: NOT using transactionWithDataRevision, so dataRevision is unchanged!
    return (db.update(db.settings)..where((s) => s.id.equals(1))).write(
      SettingsCompanion(
        lastBackupAt: lastBackupAt != null ? Value(lastBackupAt) : const Value.absent(),
        backedUpRevision: backedUpRevision != null ? Value(backedUpRevision) : const Value.absent(),
        lastBackupError: Value(lastBackupError),
        restoreToken: restoreToken != null ? Value(restoreToken) : const Value.absent(),
        backupFolder: backupFolder != null ? Value(backupFolder) : const Value.absent(),
      ),
    );
  }

  Future<void> updateBusinessSettings({
    String? name,
    String? phone,
    String? address,
    int? defaultInterestRate,
  }) {
    // Business info writes raise dataRevision!
    return db.transactionWithDataRevision(() async {
      await (db.update(db.settings)..where((s) => s.id.equals(1))).write(
        SettingsCompanion(
          name: name != null ? Value(name) : const Value.absent(),
          phone: phone != null ? Value(phone) : const Value.absent(),
          address: address != null ? Value(address) : const Value.absent(),
          defaultInterestRate:
              defaultInterestRate != null ? Value(defaultInterestRate) : const Value.absent(),
        ),
      );
    });
  }
}
