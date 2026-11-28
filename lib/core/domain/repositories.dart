import '../engine/ledger_engine.dart';
import 'app_settings.dart';
import 'audit_entry.dart';
import 'custody.dart';
import 'date_only.dart';
import 'enums.dart';
import 'ledger_record.dart';
import 'party.dart';
import 'party_option.dart';
import 'payment.dart';
import 'photo_store.dart';
import 'record_draft.dart';
import 'risk.dart';

/// Abstract repository for Borrower entities (§4).
abstract interface class BorrowerRepository {
  Stream<List<Borrower>> watchAllBorrowers();
  Future<List<Borrower>> getAllBorrowersOnce();
  Stream<Borrower?> watchBorrowerById(String id);
  Future<Borrower?> getBorrowerById(String id);

  /// Inserts a new Borrower inside one IMMEDIATE transaction (with up to 3x retry),
  /// computing displayId sequence across live rows + retired_ids, starting with
  /// updatedAt = createdAt, appending a `party_create` audit entry, and raising dataRevision.
  Future<Borrower> insertBorrowerWithSequence({
    required String name,
    String phone = '',
    String address = '',
    SavedPhoto? photo,
    DateOnly? createdDate,
  });

  /// Updates Borrower fields (name, phone, address, and photo) in one transaction.
  /// Never changes displayId or createdAt. Appends `party_edit` audit entry.
  /// Deletes replaced/removed photo files only AFTER commit.
  Future<Borrower> updateBorrower(
    Borrower borrower, {
    SavedPhoto? photo,
    bool removePhoto = false,
  });

  /// Deletes Borrower if no records link to it; otherwise throws [BorrowerHasRecordsException].
  /// Does not write to `retired_ids`, so the highest sequence is reusable.
  Future<void> deleteBorrower(String id);
}

/// Abstract repository for Lender entities (§4).
abstract interface class LenderRepository {
  Stream<List<Lender>> watchAllLenders();
  Future<List<Lender>> getAllLendersOnce();
  Stream<Lender?> watchLenderById(String id);
  Future<Lender?> getLenderById(String id);

  /// Inserts a new Lender inside one IMMEDIATE transaction (with up to 3x retry),
  /// computing displayId sequence across live rows + retired_ids, starting with
  /// updatedAt = createdAt, appending a `party_create` audit entry, and raising dataRevision.
  Future<Lender> insertLenderWithSequence({
    required LenderType lenderType,
    required String name,
    String phone = '',
    String? institutionDetails,
    String? notes,
    DateOnly? createdDate,
  });

  /// Updates Lender fields in one transaction. Never changes displayId or createdAt.
  /// Appends `party_edit` audit entry with changed fields.
  Future<Lender> updateLender(Lender lender);

  /// Deletes Lender if no records link to it; otherwise throws [LenderHasRecordsException].
  /// Does not write to `retired_ids`, so the highest sequence is reusable.
  Future<void> deleteLender(String id);
}

/// Abstract repository for full LedgerRecord entities, items, images, and payments (§4).
abstract interface class RecordRepository {
  /// Full active records, multi-table combined stream.
  Stream<List<LedgerRecord>> watchAllActiveRecords();
  Future<List<LedgerRecord>> getAllActiveRecordsOnce();

  /// Full records of every status (active + settled).
  Stream<List<LedgerRecord>> watchAllRecords();
  Future<List<LedgerRecord>> getAllRecordsOnce();

  /// Multi-table full records filtered by party or active borrower records.
  Stream<List<LedgerRecord>> watchByBorrower(String borrowerId);
  Stream<List<LedgerRecord>> watchByLender(String lenderId);
  Stream<List<LedgerRecord>> watchActiveBorrowerRecords();

  /// One-shot & multi-table stream single record lookup.
  Stream<LedgerRecord?> watchRecordById(String id);
  Future<LedgerRecord?> getRecordById(String id);

  /// Derived `SELECT EXISTS(...)` pledge check for a Borrower item (§Step 6.1).
  Future<bool> isItemPledgedOut(
    String originalItemId, {
    String? excludeRecordId,
  });

  /// Source item IDs currently pledged out to an active Lender loan.
  Future<Set<String>> getActivePledgedSourceItemIds({String? excludingLenderRecordId});

  /// Returns all Lender records linked to [borrowerRecordId].
  Future<List<LedgerRecord>> getLinkedLenderRecords(String borrowerRecordId);

  /// Reactive derived custody info for chips on [RecordDetailScreen] (§Step 6.1).
  Stream<RecordCustodyInfo> watchRecordCustody(String recordId);

  /// Inserts record + items + item_images in ONE IMMEDIATE transaction (retry up to 3x).
  /// Computes transactionId sequence inside transaction across live + retired_ids.
  /// Appends `record_create` audit entry. Cleans up newly saved photos on rollback.
  Future<LedgerRecord> insertRecordWithSequence(
    RecordDraft draft,
    List<ItemDraft> items,
  );

  /// Updates record + items + item_images in ONE transaction, guarded by [loadedUpdatedAt].
  /// Never changes transactionId. Throws [PartyLockedException] if party changed on a record
  /// with payments. Reallocates payments and logs `record_edit` audit (including split diffs).
  /// Deletes removed photos only AFTER commit.
  Future<LedgerRecord> updateRecord(
    String id,
    RecordDraft draft,
    List<ItemDraft> items, {
    required int loadedUpdatedAt,
  });

  /// Checks pledges first ([ItemPledgedException]), then payments/links
  /// ([RecordLinkedLenderRecordException]). If unlinked, deletes record without retiring ID.
  Future<void> deleteRecord(String id, {int? loadedUpdatedAt});

  /// Retires transactionId + paymentIds, clears links on linked Lender records, then deletes.
  /// Still blocked by [ItemPledgedException] if an item is pledged to an active Lender record.
  Future<void> forceDeleteRecord(String id, {int? loadedUpdatedAt});

  /// Adds a payment or refund inside one transaction, guarded by [loadedUpdatedAt].
  /// Rejects SETTLED records with [RecordStatusException], generates PAY{MM}{YY}{seq},
  /// runs `reallocatePayments()`, and appends `payment_add` audit entry.
  Future<Payment> addPayment({
    required String recordId,
    required Money amount,
    required DateOnly date,
    String? notes,
    required int loadedUpdatedAt,
    bool allowOverpay = true,
    DateOnly? today,
  });

  /// Deletes a payment inside one transaction, guarded by [loadedUpdatedAt].
  /// Checks SETTLED status first ([RecordStatusException]), then refund dependency
  /// ([PaymentRefundDependencyException]). Runs `reallocatePayments()` and does not retire ID.
  Future<void> deletePayment(
    String paymentId, {
    required int loadedUpdatedAt,
  });

  /// Settles an active record, guarded by [loadedUpdatedAt], storing writeOffAmount in audit.
  Future<LedgerRecord> settleRecord(
    String id, {
    Money writeOffAmount = Money.zero,
    DateOnly? settledDate,
    required int loadedUpdatedAt,
  });

  /// Reopens a settled record, guarded by [loadedUpdatedAt], clearing settled fields and
  /// re-running `reallocatePayments()` inside the transaction.
  Future<LedgerRecord> reopenRecord(
    String id, {
    required int loadedUpdatedAt,
  });

  /// Resolves a payment (by display paymentId or row UUID) with its owning party via record.type.
  Future<PaymentWithPartyLink?> getPaymentByPaymentId(String paymentId);
}

/// Abstract repository for Settings (§4).
abstract interface class SettingsRepository {
  /// Streams current settings row (id = 1), inserting default row if empty.
  Stream<AppSettings> watchSettings();
  Future<AppSettings> getSettingsOnce();

  Future<void> updateBusinessSettings({
    String? name,
    String? phone,
    String? address,
    int? defaultInterestRate,
  });

  Future<void> updateDeviceLocalSettings({
    bool? autoBackupEnabled,
    String? backupFolder,
    bool clearBackupFolder = false,
    bool? appLockEnabled,
    int? lockTimeoutMinutes,
    bool? notificationDetail,
  });

  Future<void> updateBackupMetadata({
    int? lastBackupAt,
    int? backedUpRevision,
    String? lastBackupError,
    bool clearLastBackupError = false,
    String? restoreToken,
    bool clearRestoreToken = false,
  });

  /// Clears all user data tables, retired IDs, audit log, resets settings to defaults,
  /// and deletes stored photos after commit (G.6 Gate 18 / Clear-all-data).
  Future<void> clearAllData();

  /// Resets the entire application back to fresh install state (DB + all `images/` files).
  Future<void> resetApp();
}

/// Abstract repository for Item market rates (§4).
abstract interface class ItemRateRepository {
  /// Check-then-branch upsert under `_rateUpsertLock`.
  Future<ItemRate> upsertRate(ItemRate rate);

  /// Latest rate row per category.
  Stream<List<ItemRate>> watchCurrentRates();
  Future<List<ItemRate>> getCurrentRatesOnce();

  /// Latest usable rate (> 0) for [category] on or before [date].
  Future<ItemRate?> getRateAsOf(String category, DateOnly date);
}

/// Append-only AuditRepository (§4). No update or single-row delete method exists.
abstract interface class AuditRepository {
  /// Appends an entry inside an active repository/restore transaction.
  Future<void> append(AuditEntry entry);

  /// Streams audit entries related to [recordId] (including its payments).
  Stream<List<AuditEntry>> watchForRecord(String recordId);

  /// Streams all audit entries, newest first.
  Stream<List<AuditEntry>> watchAll();

  /// Returns all audit entries.
  Future<List<AuditEntry>> getAllOnce();

  /// Clears all audit entries (used ONLY by restore and Clear-all-data).
  Future<void> clearAll();
}
