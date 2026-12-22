import 'advance.dart';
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

/// Reason an automatic monthly audit purge was skipped (D105).
enum AuditPurgeSkipReason {
  forever,
  alreadyPurgedThisMonth,
  databaseCheckFailed,
  dataCheckFoundProblem,
  waitingForRecentBackup,
}

/// Outcome of `AuditRepository.purgeOldEntries` (D105).
class AuditPurgeResult {
  const AuditPurgeResult({
    required this.purgedCount,
    required this.batchesRun,
    this.skipped = false,
    this.skipReason,
  });

  final int purgedCount;
  final int batchesRun;
  final bool skipped;
  final AuditPurgeSkipReason? skipReason;
}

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

/// Abstract repository for full LedgerRecord entities, items, images, payments, and advances.
abstract interface class RecordRepository {
  Stream<List<LedgerRecord>> watchAllActiveRecords();
  Future<List<LedgerRecord>> getAllActiveRecordsOnce();

  @Deprecated('Removed in Rev 6.32 D88 — delete after Batch D/E migration')
  Stream<List<LedgerRecord>> watchAllRecords();
  @Deprecated('Removed in Rev 6.32 D88 — delete after Batch D/E migration')
  Future<List<LedgerRecord>> getAllRecordsOnce();

  /// Keyset-paged Ledger query ordered by `(startDate, txnSeq, id)`, 50 rows per page
  /// (D88, Rev 6.41). Search runs in SQL; loads payments & advances for the page rows only.
  Future<List<LedgerRow>> getLedgerPage({
    RecordType? typeFilter,
    RecordStatus? statusFilter,
    String searchQuery = '',
    bool newestFirst = true,
    LedgerPageCursor? cursor,
    int pageSize = 50,
  });

  /// Reactive stream of a keyset-paged Ledger slice (D88, Rev 6.41).
  Stream<List<LedgerRow>> watchLedgerPage({
    RecordType? typeFilter,
    RecordStatus? statusFilter,
    String searchQuery = '',
    bool newestFirst = true,
    LedgerPageCursor? cursor,
    int pageSize = 50,
  });

  /// SQL GROUP BY sum of `payments.interestPaid` by `yyyy-MM` and record type (D88, D103).
  Future<List<MonthlyInterestRow>> getMonthlyInterestRows();

  /// Streams SETTLED records whose `settledDate >= firstDayOfFirstMonth` in batches
  /// of [batchSize] (default 500), each with its payments & advances, using
  /// `records_status_settled_date_idx` (D103). Never returns ACTIVE records.
  Stream<List<LedgerRecord>> getSettledRecordsForProfitMonths(
    DateOnly firstDayOfFirstMonth, {
    int batchSize = 500,
  });

  /// Counts SETTLED records with a NULL `settledDate` via `records_status_settled_date_idx` (D103).
  Future<int> countSettledWithoutDate();

  /// Streams full records of every status in batches (default 500) with items, images,
  /// payments, and advances (D88, D90, D92).
  Stream<List<LedgerRecord>> streamAllRecordsInBatches({int batchSize = 500});

  /// Fast O(1) existence check across all records regardless of status (D66, D88).
  Future<bool> hasAnyRecords();

  Stream<List<LedgerRecord>> watchByBorrower(String borrowerId);
  Stream<List<LedgerRecord>> watchByLender(String lenderId);
  Stream<List<LedgerRecord>> watchActiveBorrowerRecords();

  /// Reactive map of `{borrowerRecordId: openLinkedLenderCount}` for SETTLED
  /// Borrower records of [borrowerId] using `records_linked_record_id_idx` (D96).
  Stream<Map<String, int>> watchOpenLinkedLenderCountsForBorrower(
    String borrowerId,
  );

  /// Reactive stream of all Lender records (every status, with items, payments, advances)
  /// linked to [borrowerRecordId] via `records_linked_record_id_idx` (D96).
  Stream<List<LedgerRecord>> watchLinkedLenders(String borrowerRecordId);

  /// Reactive stream of one Lender deal's records only (the Lender record, its linked
  /// Borrower record when resolvable, and all sibling Lender records linked to that
  /// Borrower record) for `LenderDetailScreen` `ProfitState` (Rev 6.42, D74).
  Stream<List<LedgerRecord>> watchDealRecords(String lenderRecordId);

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
    List<ItemDraft> items, {
    Money overLendableBy = Money.zero,
  });

  Future<LedgerRecord> updateRecord(
    String id,
    RecordDraft draft,
    List<ItemDraft> items, {
    required int loadedUpdatedAt,
  });

  Future<void> deleteRecord(String id, {int? loadedUpdatedAt});

  Future<void> forceDeleteRecord(String id, {int? loadedUpdatedAt});

  /// Adds a payment or refund inside one transaction, guarded by [loadedUpdatedAt].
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

  /// Adds an advance inside one guarded transaction, re-checks `checkAdvanceInsert`,
  /// reallocates payments, updates `updatedAt` & `dataRevision`, and appends `advance_add` (D92, D94, D98).
  Future<Advance> addAdvance({
    required String recordId,
    required AdvanceDraft draft,
    required int loadedUpdatedAt,
    DateOnly? today,
  });

  /// Deletes an advance inside one guarded transaction, reallocates payments,
  /// updates `updatedAt` & `dataRevision`, and appends `advance_delete` (D92).
  Future<void> deleteAdvance(
    String advanceId, {
    required int loadedUpdatedAt,
  });

  /// Settles an active record, guarded by [loadedUpdatedAt].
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

/// Abstract repository for Settings (Step 4, D48, D63, D66, D72, D81, D105, D106).
abstract interface class SettingsRepository {
  Stream<AppSettings> watchSettings();
  Future<AppSettings> getSettingsOnce();

  Future<String> getDefaultItemCategory();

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
    bool? backupModeChosen,
    bool? lockPromptDismissed,
    int? auditRetentionMonths,
    String? lastAuditPurgeMonth,
    bool clearLastAuditPurgeMonth = false,
  });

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

  Future<void> clearAllData();
  Future<void> resetApp();
}

/// Abstract repository for Item market rates and categories (Step 4, D35, D68, D73, D81).
abstract interface class ItemRateRepository {
  Future<ItemRate> upsertRate(ItemRate rate);

  Stream<List<ItemRate>> watchCurrentRates();
  Future<List<ItemRate>> getCurrentRatesOnce();

  Stream<List<ItemCategoryRate>> watchCategories();
  Future<List<ItemCategoryRate>> getCategoriesOnce();

  Future<ItemRate?> getRateAsOf(String category, DateOnly date);
}

/// Append-only (save for D105 monthly age purge) AuditRepository (Step 4, D86, D105).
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

  /// Streams audit entries in batches of [batchSize] (default 500) so the log is never
  /// loaded whole (Rev 6.42, D86, D105).
  /// Use `orderByRowIdAsc: false` (default, `id ASC`) for D84 backup export, or
  /// `orderByRowIdAsc: true` for O(1)-memory insertion-order chain verification.
  Stream<List<AuditEntry>> streamAuditInBatches({
    int batchSize = 500,
    bool orderByRowIdAsc = false,
  });

  /// Returns the latest `audit_purge` entry for the Audit Log footer (D105).
  Future<AuditEntry?> getLatestPurgeEntry();

  /// Normative monthly D105 prefix purge deleting up to `LedgerCaps.auditPurgeBatchSize`
  /// entries per transaction and appending one chained `audit_purge` entry per batch.
  Future<AuditPurgeResult> purgeOldEntries({
    required int retentionMonths,
    required DateOnly today,
    required int nowUtcEpoch,
    bool hasBrokenAuditChain = false,
  });

  @Deprecated('Replaced by keyset-paged getAuditPage in Rev 6.32 D86')
  Stream<List<AuditEntry>> watchAll();
  @Deprecated('Replaced by streamAuditInBatches(500) in Rev 6.42 D86/D105')
  Future<List<AuditEntry>> getAllOnce();
  Future<void> clearAll();
}
