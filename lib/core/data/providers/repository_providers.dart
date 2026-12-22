import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:synchronized/synchronized.dart';

import '../../clock/clock.dart';
import '../../clock/today_provider.dart';
import '../../domain/app_settings.dart';
import '../../domain/audit_entry.dart';
import '../../domain/custody.dart';
import '../../domain/ledger_record.dart';
import '../../domain/party.dart';
import '../../domain/photo_store.dart';
import '../../domain/repositories.dart';
import '../../domain/risk.dart';
import '../../engine/ledger_engine.dart';
import '../../media/io_photo_store.dart';
import '../../platform/platform_interfaces.dart';
import '../../platform/platform_providers.dart';
import '../backup/backup_coordinator.dart';
import '../backup/backup_restore_service.dart';
import '../data_check_service.dart';
import '../database/database.dart'
    show
        AppDatabase,
        SecureStorageDatabaseKeyStore,
        backupEncryptionMasterKeyName;
import '../repositories/drift_audit_repository.dart';
import '../repositories/drift_borrower_repository.dart';
import '../repositories/drift_item_rate_repository.dart';
import '../repositories/drift_lender_repository.dart';
import '../repositories/drift_record_repository.dart';
import '../repositories/drift_settings_repository.dart';
import '../repositories/photo_backup_ledger.dart';

/// App-private root directory for `images/` (D30, D69).
/// Always inside `getApplicationSupportDirectory()` on BOTH Android and Windows.
final imagesRootPathProvider = Provider<String>((ref) {
  throw UnimplementedError(
    'imagesRootPathProvider must be overridden at app startup via resolveAppImagesDirectory()',
  );
});

/// Computes the app-private `images/` directory path inside `getApplicationSupportDirectory()` (D69).
Future<String> resolveAppImagesDirectory() async {
  final baseDir = await getApplicationSupportDirectory();
  return p.join(baseDir.path, 'images');
}

/// KeepAlive database provider (Step 4).
final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

/// Shared in-process insert lock (keepAlive).
final insertLockProvider = Provider<Lock>((ref) => Lock());

/// Shared in-process rate upsert lock (keepAlive).
final rateUpsertLockProvider = Provider<Lock>((ref) => Lock());

/// KeepAlive PhotoStore provider (D30, Step 4, D89).
final photoStoreProvider = Provider<PhotoStore>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final imagesRoot = ref.watch(imagesRootPathProvider);
  final diskSpace = ref.watch(diskSpaceServiceProvider);
  return IoPhotoStore(
    imagesRootPath: imagesRoot,
    loadReferencedPaths: db.getReferencedPhotoPaths,
    diskSpaceService: diskSpace,
  );
});

/// KeepAlive AuditRepository provider (Step 4).
final auditRepositoryProvider = Provider<AuditRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return DriftAuditRepository(db);
});

/// KeepAlive BorrowerRepository provider (Step 4).
final borrowerRepositoryProvider = Provider<BorrowerRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final photoStore = ref.watch(photoStoreProvider);
  final lock = ref.watch(insertLockProvider);
  return DriftBorrowerRepository(db, photoStore: photoStore, insertLock: lock);
});

/// KeepAlive LenderRepository provider (Step 4).
final lenderRepositoryProvider = Provider<LenderRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final lock = ref.watch(insertLockProvider);
  return DriftLenderRepository(db, insertLock: lock);
});

/// KeepAlive RecordRepository provider (Step 4).
final recordRepositoryProvider = Provider<RecordRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final photoStore = ref.watch(photoStoreProvider);
  final lock = ref.watch(insertLockProvider);
  return DriftRecordRepository(db, photoStore: photoStore, insertLock: lock);
});

/// KeepAlive SettingsRepository provider (Step 4).
final settingsRepositoryProvider = Provider<SettingsRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final photoStore = ref.watch(photoStoreProvider);
  final secureStorage = ref.watch(pinSecureStorageProvider);
  return DriftSettingsRepository(
    db,
    photoStore: photoStore,
    onResetSecureStorage: () async {
      await secureStorage.delete('ml_pin_hash_v1');
      await secureStorage.delete('ml_pin_failed_attempts_v1');
      await secureStorage.delete('ml_pin_lockout_until_utc_ms_v1');
      await secureStorage.delete(backupEncryptionMasterKeyName);
      try {
        await const SecureStorageDatabaseKeyStore().deleteBackupMasterKey();
      } on Object {
        // Ignore in headless environments lacking secure storage plugin.
      }
    },
  );
});

/// KeepAlive device-local photo backup ledger provider (D87).
final photoBackupLedgerProvider = Provider<PhotoBackupLedger>((ref) {
  return PhotoBackupLedger(ref.watch(appDatabaseProvider));
});

/// KeepAlive read-only data check service provider (D90).
final dataCheckServiceProvider = Provider<DataCheckService>((ref) {
  return DataCheckService(
    db: ref.watch(appDatabaseProvider),
    recordRepository: ref.watch(recordRepositoryProvider),
    borrowerRepository: ref.watch(borrowerRepositoryProvider),
    lenderRepository: ref.watch(lenderRepositoryProvider),
    auditRepository: ref.watch(auditRepositoryProvider),
    settingsRepository: ref.watch(settingsRepositoryProvider),
    photoStore: ref.watch(photoStoreProvider),
  );
});

/// KeepAlive ItemRateRepository provider (Step 4).
final itemRateRepositoryProvider = Provider<ItemRateRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final lock = ref.watch(rateUpsertLockProvider);
  return DriftItemRateRepository(db, rateUpsertLock: lock);
});

/// KeepAlive BackupRestoreService provider (Step 10, D83, D89, D90).
final backupRestoreServiceProvider = Provider<BackupRestoreService>((ref) {
  return BackupRestoreService(
    db: ref.watch(appDatabaseProvider),
    fileExchange: ref.watch(fileExchangeServiceProvider),
    imagesRootPath: ref.watch(imagesRootPathProvider),
    keySecureStorage: ref.watch(pinSecureStorageProvider),
    diskSpaceService: ref.watch(diskSpaceServiceProvider),
    dataCheckService: ref.watch(dataCheckServiceProvider),
  );
});

/// KeepAlive BackupCoordinator singleton (Step 10, D42, D65, D66, D72, D83–D89).
final backupCoordinatorProvider = Provider<BackupCoordinator>((ref) {
  return BackupCoordinator(
    db: ref.watch(appDatabaseProvider),
    settingsRepository: ref.watch(settingsRepositoryProvider),
    fileExchange: ref.watch(fileExchangeServiceProvider),
    photoStore: ref.watch(photoStoreProvider),
    restoreService: ref.watch(backupRestoreServiceProvider),
    photoBackupLedger: ref.watch(photoBackupLedgerProvider),
    keySecureStorage: ref.watch(pinSecureStorageProvider),
    diskSpaceService: ref.watch(diskSpaceServiceProvider),
    notificationService: ref.watch(notificationServiceProvider),
  );
});

/// Overridable platform daily alert scheduler & checker (Step 11A / 11B).
final alertServiceProvider = Provider<AlertService>((ref) {
  final factory = PlatformServiceRegistry.alertServiceFactory;
  if (factory == null) {
    return const NoopAlertService();
  }
  final service = factory(
    AlertDependencies(
      recordRepository: ref.watch(recordRepositoryProvider),
      itemRateRepository: ref.watch(itemRateRepositoryProvider),
      settingsRepository: ref.watch(settingsRepositoryProvider),
      borrowerRepository: ref.watch(borrowerRepositoryProvider),
      lenderRepository: ref.watch(lenderRepositoryProvider),
      notificationService: ref.watch(notificationServiceProvider),
    ),
  );
  ref.onDispose(() {
    unawaited(service.cancelDailyAlert());
  });
  return service;
});

// ============================================================================
// STREAM PROVIDERS (KeepAlive by default in Riverpod)
// ============================================================================

final allActiveRecordsProvider = StreamProvider<List<LedgerRecord>>((ref) {
  return ref.watch(recordRepositoryProvider).watchAllActiveRecords();
});

/// Lightweight O(1) existence check triggered on `dataRevision` (D66, D88).
final hasAnyRecordsProvider = FutureProvider<bool>((ref) async {
  ref.watch(appSettingsProvider.select((s) => s.asData?.value.dataRevision));
  return ref.watch(recordRepositoryProvider).hasAnyRecords();
});

final allRecordsProvider = StreamProvider<List<LedgerRecord>>((ref) {
  return ref.watch(recordRepositoryProvider).watchAllRecords();
});

final activeBorrowerRecordsProvider = StreamProvider<List<LedgerRecord>>((ref) {
  return ref.watch(recordRepositoryProvider).watchActiveBorrowerRecords();
});

final recordByIdProvider =
    StreamProvider.family<LedgerRecord?, String>((ref, id) {
  return ref.watch(recordRepositoryProvider).watchRecordById(id);
});

final recordCustodyProvider =
    StreamProvider.family<RecordCustodyInfo, String>((ref, id) {
  return ref.watch(recordRepositoryProvider).watchRecordCustody(id);
});

/// Reactive list of Lender records linked to one Borrower record (D96).
final linkedLendersProvider =
    StreamProvider.family<List<LedgerRecord>, String>((ref, borrowerRecordId) {
  return ref.watch(recordRepositoryProvider).watchLinkedLenders(borrowerRecordId);
});

/// Reactive open-linked-lender counts keyed by Borrower record ID (D96).
final openLinkedLenderCountsByBorrowerProvider =
    StreamProvider.family<Map<String, int>, String>((ref, borrowerId) {
  return ref
      .watch(recordRepositoryProvider)
      .watchOpenLinkedLenderCountsForBorrower(borrowerId);
});

/// Reactive records belonging to a single Lender deal (`LenderDetailScreen` `ProfitState`, Rev 6.42 / D74).
final dealRecordsProvider =
    StreamProvider.family<List<LedgerRecord>, String>((ref, lenderRecordId) {
  return ref.watch(recordRepositoryProvider).watchDealRecords(lenderRecordId);
});

final auditForRecordProvider =
    StreamProvider.family<List<AuditEntry>, String>((ref, recordId) {
  return ref.watch(auditRepositoryProvider).watchForRecord(recordId);
});

final allAuditEntriesProvider = StreamProvider<List<AuditEntry>>((ref) {
  return ref.watch(auditRepositoryProvider).watchAll();
});

final recordsByBorrowerProvider =
    StreamProvider.family<List<LedgerRecord>, String>((ref, borrowerId) {
  return ref.watch(recordRepositoryProvider).watchByBorrower(borrowerId);
});

final recordsByLenderProvider =
    StreamProvider.family<List<LedgerRecord>, String>((ref, lenderId) {
  return ref.watch(recordRepositoryProvider).watchByLender(lenderId);
});

final borrowersProvider = StreamProvider<List<Borrower>>((ref) {
  return ref.watch(borrowerRepositoryProvider).watchAllBorrowers();
});

final borrowerByIdProvider =
    StreamProvider.family<Borrower?, String>((ref, id) {
  return ref.watch(borrowerRepositoryProvider).watchBorrowerById(id);
});

final lendersProvider = StreamProvider<List<Lender>>((ref) {
  return ref.watch(lenderRepositoryProvider).watchAllLenders();
});

final lenderByIdProvider =
    StreamProvider.family<Lender?, String>((ref, id) {
  return ref.watch(lenderRepositoryProvider).watchLenderById(id);
});

final currentRatesProvider = StreamProvider<List<ItemRate>>((ref) {
  return ref.watch(itemRateRepositoryProvider).watchCurrentRates();
});

/// Live ordered item categories (Gold & Silver first, then others A–Z; D81).
final itemCategoriesProvider = StreamProvider<List<ItemCategoryRate>>((ref) {
  return ref.watch(itemRateRepositoryProvider).watchCategories();
});

final appSettingsProvider = StreamProvider<AppSettings>((ref) {
  return ref.watch(settingsRepositoryProvider).watchSettings();
});

/// Evaluates D66 / D106 empty-DB-aware backup reminder banner visibility via `ledger_engine.dart` (D56).
final backupReminderStatusProvider = Provider<
    ({
      bool shouldShow,
      bool hasFolder,
      bool hasError,
      bool backupModeChosen,
      String? lastBackupError,
    })>((ref) {
  final settings = ref.watch(appSettingsProvider).asData?.value;
  if (settings == null) {
    return (
      shouldShow: false,
      hasFolder: false,
      hasError: false,
      backupModeChosen: true,
      lastBackupError: null,
    );
  }

  // Re-evaluate on date rollover / resume as well as party/record mutations.
  ref.watch(todayProvider);
  final borrowers = ref.watch(borrowersProvider).asData?.value ?? const [];
  final lenders = ref.watch(lendersProvider).asData?.value ?? const [];
  final activeRecords =
      ref.watch(allActiveRecordsProvider).asData?.value ?? const [];
  final hasAnyRecords = activeRecords.isNotEmpty ||
      (ref.watch(hasAnyRecordsProvider).asData?.value ?? false);
  final hasAnyData =
      borrowers.isNotEmpty || lenders.isNotEmpty || hasAnyRecords;

  final hasFolder = settings.backupFolder != null &&
      settings.backupFolder!.trim().isNotEmpty;
  final hasError = settings.lastBackupError != null &&
      settings.lastBackupError!.trim().isNotEmpty;

  final shouldShow = shouldShowBackupReminder(
    hasBackupFolder: hasFolder,
    lastBackupError: settings.lastBackupError,
    dataRevision: settings.dataRevision,
    backedUpRevision: settings.backedUpRevision,
    hasAnyData: hasAnyData,
    lastBackupUtcEpoch: settings.lastBackupAt,
    currentUtcEpoch: Clock.nowUtcEpoch(),
    backupModeChosen: settings.backupModeChosen,
  );

  return (
    shouldShow: shouldShow,
    hasFolder: hasFolder,
    hasError: hasError,
    backupModeChosen: settings.backupModeChosen,
    lastBackupError: settings.lastBackupError,
  );
});
