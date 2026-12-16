import 'app_settings.dart';
import 'audit_entry.dart';
import 'custody.dart';
import 'date_only.dart';
import 'enums.dart';
import 'ledger_record.dart';
import 'ledger_row.dart';
import 'money.dart';
import 'party.dart';
import 'party_option.dart';
import 'payment.dart';
import 'photo_store.dart';
import 'record_draft.dart';
import 'record_type.dart';
import 'risk.dart';

/// Abstract repository for Borrower entities (Step 4, D27, D63).
abstract interface class BorrowerRepository {
  Stream<List<Borrower>> watchAllBorrowers();
  Future<List<Borrower>> getAllBorrowersOnce();
  Stream<Borrower?> watchBorrowerById(String id);
  Future<Borrower?> getBorrowerById(String id);

  Future<Borrower> insertBorrowerWithSequence({
    required String name,
    String? phone,
    String address = '',
    SavedPhoto? photo,
    DateOnly? createdDate,
  });

  Future<Borrower> updateBorrower(
    Borrower borrower, {
    SavedPhoto? photo,
    bool removePhoto = false,
  });

  Future<void> deleteBorrower(String id);
}

/// Abstract repository for Lender entities (Step 4, D27, D63, D67).
abstract interface class LenderRepository {
  Stream<List<Lender>> watchAllLenders();
  Future<List<Lender>> getAllLendersOnce();
  Stream<Lender?> watchLenderById(String id);
  Future<Lender?> getLenderById(String id);

  Future<Lender> insertLenderWithSequence({
    required LenderType lenderType,
    required String name,
    String? phone,
    String? institutionDetails,
    DateOnly? createdDate,
  });

  Future<Lender> updateLender(Lender lender);

  Future<void> deleteLender(String id);
}

/// Abstract repository for full LedgerRecord entities, items, images, and payments (Step 4).
abstract interface class RecordRepository {
  Stream<List<LedgerRecord>> watchAllActiveRecords();
  Future<List<LedgerRecord>> getAllActiveRecordsOnce();

  @Deprecated('Removed in Rev 6.32 D88 — delete after Batch 3 & Phase 8/9 migration')
  Stream<List<LedgerRecord>> watchAllRecords();
  @Deprecated('Removed in Rev 6.32 D88 — delete after Batch 3 & Phase 8/9 migration')
  Future<List<LedgerRecord>> getAllRecordsOnce();

  /// Keyset-paged Ledger query ordered by `(startDate, txnSeq)`, 50 rows per page (D88).
  /// Search runs in SQL; loads payments only for the page rows (never items).
  Future<List<LedgerRow>> getLedgerPage({
    RecordType? typeFilter,
    RecordStatus? statusFilter,
    String searchQuery = '',
    bool newestFirst = true,
    LedgerPageCursor? cursor,
    int pageSize = 50,
  });

  /// Reactive stream of a keyset-paged Ledger slice (D88).
  Stream<List<LedgerRow>> watchLedgerPage({
    RecordType? typeFilter,
    RecordStatus? statusFilter,
    String searchQuery = '',
    bool newestFirst = true,
    LedgerPageCursor? cursor,
    int pageSize = 50,
  });

  /// SQL GROUP BY sum of `payments.interestPaid` by `yyyy-MM` and record type (D88).
  Future<List<MonthlyInterestRow>> getMonthlyInterestRows();

  /// Streams full records of every status in batches (default 500) for `getProfitReport()`
  /// and `DataCheckService` without loading the entire table into RAM (D88, D90).
  Stream<List<LedgerRecord>> streamAllRecordsInBatches({int batchSize = 500});

  /// Fast O(1) existence check across all records regardless of status (D66, D88).
  Future<bool> hasAnyRecords();

  Stream<List<LedgerRecord>> watchByBorrower(String borrowerId);
  Stream<List<LedgerRecord>> watchByLender(String lenderId);
  Stream<List<LedgerRecord>> watchActiveBorrowerRecords();

  Stream<LedgerRecord?> watchRecordById(String id);
  Future<LedgerRecord?> getRecordById(String id);

  Future<bool> isItemPledgedOut(
    String originalItemId, {
    String? excludeRecordId,
  });

  Future<Set<String>> getActivePledgedSourceItemIds({
    String? excludingLenderRecordId,
  });

  Future<List<LedgerRecord>> getLinkedLenderRecords(String borrowerRecordId);

  Stream<RecordCustodyInfo> watchRecordCustody(String recordId);

  Future<LedgerRecord> insertRecordWithSequence(
    RecordDraft draft,
    List<ItemDraft> items,
  );

  Future<LedgerRecord> updateRecord(
    String id,
    RecordDraft draft,
    List<ItemDraft> items, {
    required int loadedUpdatedAt,
  });

  Future<void> deleteRecord(String id, {int? loadedUpdatedAt});

  Future<void> forceDeleteRecord(String id, {int? loadedUpdatedAt});

  /// Adds a payment or refund inside one transaction, guarded by [loadedUpdatedAt].
  /// Always enforces `checkPaymentInsert` (including `overpays`, J.3) inside the transaction.
  Future<Payment> addPayment({
    required String recordId,
    required Money amount,
    required DateOnly date,
    required int loadedUpdatedAt,
    String? notes,
    DateOnly? today,
  });

  Future<void> deletePayment(
    String paymentId, {
    required int loadedUpdatedAt,
  });

  /// Settles an active record, guarded by [loadedUpdatedAt].
  /// Derives write-off from `calculateRecordFinancials(record, effectiveSettledDate).totalDue`.
  Future<LedgerRecord> settleRecord(
    String id, {
    required int loadedUpdatedAt,
    DateOnly? settledDate,
  });

  Future<LedgerRecord> reopenRecord(
    String id, {
    required int loadedUpdatedAt,
  });

  Future<PaymentWithPartyLink?> getPaymentByPaymentId(String paymentId);
}

/// Abstract repository for Settings (Step 4, D48, D63, D66, D72, D81).
abstract interface class SettingsRepository {
  Stream<AppSettings> watchSettings();
  Future<AppSettings> getSettingsOnce();

  Future<String> getDefaultItemCategory();

  /// Sets `settings.defaultItemCategory` in canonical spelling (D81).
  /// Throws [InvalidCategoryException] if [name] matches no category in `watchCategories()`.
  /// Raises `dataRevision`; writes no audit entry.
  Future<void> setDefaultItemCategory(String name);

  Future<void> updateBusinessSettings({
    String? name,
    String? phone,
    bool clearPhone = false,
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
    bool? dbSuspect,
    bool? backupEncryptionEnabled,
    bool? lockPromptDismissed,
  });

  /// Persists the read-only data check timestamp and issue count (device-local, D90).
  Future<void> updateDataCheckResult({
    required int checkedAtUtcMs,
    required int issueCount,
  });

  Future<void> updateBackupMetadata({
    int? lastBackupAt,
    int? backedUpRevision,
    String? lastBackupError,
    bool clearLastBackupError = false,
    String? restoreToken,
    bool clearRestoreToken = false,
    String? lastDataBackupFile,
    bool clearLastDataBackupFile = false,
  });

  /// Removes ledger data, audit log, retired IDs, safety copies, and local photos.
  /// Keeps settings (including `lastDataBackupFile`), `item_rates`, app lock,
  /// and NEVER touches `Documents/MoneyLending` (Step 10, D66).
  Future<void> clearAllData();

  /// Removes all on-device data, settings, item rates, PIN, safety copies, and local photos.
  /// NEVER touches `Documents/MoneyLending` (Step 10, D66).
  Future<void> resetApp();
}

/// Abstract repository for Item market rates and categories (Step 4, D35, D68, D73, D81).
abstract interface class ItemRateRepository {
  /// Check-then-branch upsert under `_rateUpsertLock`.
  /// Rejects rates `<= 0` or `> ₹1,00,000.00/g` with [InvalidRateException].
  /// Appends a `rate_change` audit entry on add/change; a no-op writes nothing (D73).
  Future<ItemRate> upsertRate(ItemRate rate);

  Stream<List<ItemRate>> watchCurrentRates();
  Future<List<ItemRate>> getCurrentRatesOnce();

  /// Lists Gold and Silver first, then other categories A–Z case-insensitively (D81).
  Stream<List<ItemCategoryRate>> watchCategories();
  Future<List<ItemCategoryRate>> getCategoriesOnce();

  Future<ItemRate?> getRateAsOf(String category, DateOnly date);
}

/// Append-only AuditRepository (Step 4). No update or single-row delete exists.
abstract interface class AuditRepository {
  Future<void> append(AuditEntry entry);
  Stream<List<AuditEntry>> watchForRecord(String recordId);
  /// Keyset-paged audit log ordered by `(changedAt DESC, id DESC)`, 50 rows a page (D86).
  Future<List<AuditEntry>> getAuditPage({
    String? recordDisplayId,
    AuditAction? action,
    AuditPageCursor? cursor,
    int pageSize = 50,
  });
  @Deprecated('Replaced by keyset-paged getAuditPage in Rev 6.32 D86')
  Stream<List<AuditEntry>> watchAll();
  Future<List<AuditEntry>> getAllOnce();
  Future<void> clearAll();
}
