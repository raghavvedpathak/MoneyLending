import 'app_settings.dart';
import 'audit_entry.dart';
import 'custody.dart';
import 'date_only.dart';
import 'enums.dart';
import 'ledger_record.dart';
import 'money.dart';
import 'party.dart';
import 'party_option.dart';
import 'payment.dart';
import 'photo_store.dart';
import 'record_draft.dart';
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

  Stream<List<LedgerRecord>> watchAllRecords();
  Future<List<LedgerRecord>> getAllRecordsOnce();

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

/// Abstract repository for Settings (Step 4, D48, D63, D66).
abstract interface class SettingsRepository {
  Stream<AppSettings> watchSettings();
  Future<AppSettings> getSettingsOnce();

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

/// Abstract repository for Item market rates (Step 4, D35, D68).
abstract interface class ItemRateRepository {
  /// Check-then-branch upsert under `_rateUpsertLock`.
  /// Rejects rates `<= 0` or `> ₹1,00,000.00/g` with [InvalidRateException].
  Future<ItemRate> upsertRate(ItemRate rate);

  Stream<List<ItemRate>> watchCurrentRates();
  Future<List<ItemRate>> getCurrentRatesOnce();

  Future<ItemRate?> getRateAsOf(String category, DateOnly date);
}

/// Append-only AuditRepository (Step 4). No update or single-row delete exists.
abstract interface class AuditRepository {
  Future<void> append(AuditEntry entry);
  Stream<List<AuditEntry>> watchForRecord(String recordId);
  Stream<List<AuditEntry>> watchAll();
  Future<List<AuditEntry>> getAllOnce();
  Future<void> clearAll();
}
