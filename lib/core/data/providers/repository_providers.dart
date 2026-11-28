import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:synchronized/synchronized.dart';

import '../../domain/app_settings.dart';
import '../../domain/audit_entry.dart';
import '../../domain/custody.dart';
import '../../domain/ledger_record.dart';
import '../../domain/party.dart';
import '../../domain/photo_store.dart';
import '../../domain/repositories.dart';
import '../../domain/risk.dart';
import '../../media/io_photo_store.dart';
import '../../platform/platform_providers.dart';
import '../backup/backup_coordinator.dart';
import '../backup/backup_restore_service.dart';
import '../database/database.dart' show AppDatabase;
import '../repositories/drift_audit_repository.dart';
import '../repositories/drift_borrower_repository.dart';
import '../repositories/drift_item_rate_repository.dart';
import '../repositories/drift_lender_repository.dart';
import '../repositories/drift_record_repository.dart';
import '../repositories/drift_settings_repository.dart';

/// Resolves the app-private root directory for `images/` (§1.4, D30).
///
/// Android: app documents directory; Windows: app support directory.
final imagesRootPathProvider = Provider<String>((ref) {
  throw UnimplementedError(
    'imagesRootPathProvider must be overridden at app startup or via resolveAppImagesDirectory()',
  );
});

/// Helper used at app bootstrap to compute the app-private `images/` directory path.
Future<String> resolveAppImagesDirectory() async {
  final Directory baseDir;
  if (Platform.isWindows) {
    baseDir = await getApplicationSupportDirectory();
  } else {
    baseDir = await getApplicationDocumentsDirectory();
  }
  return p.join(baseDir.path, 'images');
}

/// KeepAlive database provider (§4).
final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(() {
    db.close();
  });
  return db;
});

/// Shared in-process insert lock (keepAlive so lock identity persists across watches).
final insertLockProvider = Provider<Lock>((ref) => Lock());

/// Shared in-process rate upsert lock (keepAlive so lock identity persists across watches).
final rateUpsertLockProvider = Provider<Lock>((ref) => Lock());

/// KeepAlive PhotoStore provider (D30, §4).
final photoStoreProvider = Provider<PhotoStore>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final imagesRoot = ref.watch(imagesRootPathProvider);
  return IoPhotoStore(
    imagesRootPath: imagesRoot,
    loadReferencedPaths: db.getReferencedPhotoPaths,
  );
});

/// KeepAlive AuditRepository provider (§4).
final auditRepositoryProvider = Provider<AuditRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return DriftAuditRepository(db);
});

/// KeepAlive BorrowerRepository provider (§4).
final borrowerRepositoryProvider = Provider<BorrowerRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final photoStore = ref.watch(photoStoreProvider);
  final lock = ref.watch(insertLockProvider);
  return DriftBorrowerRepository(db, photoStore: photoStore, insertLock: lock);
});

/// KeepAlive LenderRepository provider (§4).
final lenderRepositoryProvider = Provider<LenderRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final lock = ref.watch(insertLockProvider);
  return DriftLenderRepository(db, insertLock: lock);
});

/// KeepAlive RecordRepository provider (§4).
final recordRepositoryProvider = Provider<RecordRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final photoStore = ref.watch(photoStoreProvider);
  final lock = ref.watch(insertLockProvider);
  return DriftRecordRepository(db, photoStore: photoStore, insertLock: lock);
});

/// KeepAlive SettingsRepository provider (§4).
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
    },
  );
});

/// KeepAlive ItemRateRepository provider (§4).
final itemRateRepositoryProvider = Provider<ItemRateRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final lock = ref.watch(rateUpsertLockProvider);
  return DriftItemRateRepository(db, rateUpsertLock: lock);
});

/// KeepAlive BackupRestoreService provider (§Step 10).
final backupRestoreServiceProvider = Provider<BackupRestoreService>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final fileExchange = ref.watch(fileExchangeServiceProvider);
  final imagesRoot = ref.watch(imagesRootPathProvider);
  return BackupRestoreService(
    db: db,
    fileExchange: fileExchange,
    imagesRootPath: imagesRoot,
  );
});

/// KeepAlive BackupCoordinator singleton managing backup/restore concurrency and
/// automatic backups (§Step 10, R63-7).
final backupCoordinatorProvider = Provider<BackupCoordinator>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final settingsRepo = ref.watch(settingsRepositoryProvider);
  final fileExchange = ref.watch(fileExchangeServiceProvider);
  final photoStore = ref.watch(photoStoreProvider);
  final restoreSvc = ref.watch(backupRestoreServiceProvider);
  return BackupCoordinator(
    db: db,
    settingsRepository: settingsRepo,
    fileExchange: fileExchange,
    photoStore: photoStore,
    restoreService: restoreSvc,
  );
});

// ============================================================================
// CONVENIENCE STREAM PROVIDERS (KeepAlive by default in Riverpod)
// ============================================================================

final allActiveRecordsProvider = StreamProvider<List<LedgerRecord>>((ref) {
  return ref.watch(recordRepositoryProvider).watchAllActiveRecords();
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

final appSettingsProvider = StreamProvider<AppSettings>((ref) {
  return ref.watch(settingsRepositoryProvider).watchSettings();
});
