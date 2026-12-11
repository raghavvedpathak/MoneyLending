import 'package:drift/drift.dart';

import '../../domain/app_settings.dart';
import '../../domain/caps.dart';
import '../../domain/exceptions.dart';
import '../../domain/photo_store.dart';
import '../../domain/repositories.dart';
import '../database/database.dart';
import 'drift_mappers.dart';

/// Drift implementation of [SettingsRepository] (Step 4, D48, D63, D66).
class DriftSettingsRepository implements SettingsRepository {
  const DriftSettingsRepository(
    this.db, {
    this.photoStore,
    this.onResetSecureStorage,
  });

  final AppDatabase db;
  final PhotoStore? photoStore;
  final Future<void> Function()? onResetSecureStorage;

  Future<void> _ensureDefaultRow() async {
    final existing = await (db.select(db.settings)
          ..where((s) => s.id.equals(1)))
        .getSingleOrNull();
    if (existing == null) {
      await db.into(db.settings).insert(
            const SettingsCompanion(
              id: Value(1),
              name: Value(''),
              phone: Value(null),
              address: Value(''),
              defaultInterestRate: Value(0),
              dataRevision: Value(0),
              backedUpRevision: Value(0),
              autoBackupEnabled: Value(true),
              appLockEnabled: Value(false),
              lockTimeoutMinutes: Value(5),
              notificationDetail: Value(false),
            ),
            mode: InsertMode.insertOrIgnore,
          );
    }
  }

  @override
  Stream<AppSettings> watchSettings() async* {
    await _ensureDefaultRow();
    yield* (db.select(db.settings)..where((s) => s.id.equals(1)))
        .watchSingle()
        .map(settingsFromRow);
  }

  @override
  Future<AppSettings> getSettingsOnce() async {
    await _ensureDefaultRow();
    final row =
        await (db.select(db.settings)..where((s) => s.id.equals(1))).getSingle();
    return settingsFromRow(row);
  }

  @override
  Future<void> updateBusinessSettings({
    String? name,
    String? phone,
    bool clearPhone = false,
    String? address,
    int? defaultInterestRate,
  }) async {
    if (defaultInterestRate != null &&
        (defaultInterestRate < 0 ||
            defaultInterestRate > LedgerCaps.maxInterestRateBp)) {
      throw const DomainValidationException(
        'default_interest_rate_out_of_range',
        field: 'defaultInterestRate',
      );
    }

    await _ensureDefaultRow();
    await db.transactionWithDataRevision(() async {
      await (db.update(db.settings)..where((s) => s.id.equals(1))).write(
        SettingsCompanion(
          name: name != null ? Value(name.trim()) : const Value.absent(),
          phone: clearPhone
              ? const Value(null)
              : (phone != null
                  ? Value(normalizeOptionalText(phone))
                  : const Value.absent()),
          address:
              address != null ? Value(address.trim()) : const Value.absent(),
          defaultInterestRate: defaultInterestRate != null
              ? Value(defaultInterestRate)
              : const Value.absent(),
        ),
      );
    });
  }

  @override
  Future<void> updateDeviceLocalSettings({
    bool? autoBackupEnabled,
    String? backupFolder,
    bool clearBackupFolder = false,
    bool? appLockEnabled,
    int? lockTimeoutMinutes,
    bool? notificationDetail,
  }) async {
    await _ensureDefaultRow();
    // Device-local columns NEVER raise dataRevision (D48)
    await (db.update(db.settings)..where((s) => s.id.equals(1))).write(
      SettingsCompanion(
        autoBackupEnabled: autoBackupEnabled != null
            ? Value(autoBackupEnabled)
            : const Value.absent(),
        backupFolder: clearBackupFolder
            ? const Value(null)
            : (backupFolder != null
                ? Value(backupFolder)
                : const Value.absent()),
        appLockEnabled: appLockEnabled != null
            ? Value(appLockEnabled)
            : const Value.absent(),
        lockTimeoutMinutes: lockTimeoutMinutes != null
            ? Value(lockTimeoutMinutes)
            : const Value.absent(),
        notificationDetail: notificationDetail != null
            ? Value(notificationDetail)
            : const Value.absent(),
      ),
    );
  }

  @override
  Future<void> updateBackupMetadata({
    int? lastBackupAt,
    int? backedUpRevision,
    String? lastBackupError,
    bool clearLastBackupError = false,
    String? restoreToken,
    bool clearRestoreToken = false,
    String? lastDataBackupFile,
    bool clearLastDataBackupFile = false,
  }) async {
    await _ensureDefaultRow();
    // Device-local backup metadata NEVER raises dataRevision (D48, D66)
    await (db.update(db.settings)..where((s) => s.id.equals(1))).write(
      SettingsCompanion(
        lastBackupAt:
            lastBackupAt != null ? Value(lastBackupAt) : const Value.absent(),
        backedUpRevision: backedUpRevision != null
            ? Value(backedUpRevision)
            : const Value.absent(),
        lastBackupError: clearLastBackupError
            ? const Value(null)
            : (lastBackupError != null
                ? Value(lastBackupError)
                : const Value.absent()),
        restoreToken: clearRestoreToken
            ? const Value(null)
            : (restoreToken != null
                ? Value(restoreToken)
                : const Value.absent()),
        lastDataBackupFile: clearLastDataBackupFile
            ? const Value(null)
            : (lastDataBackupFile != null
                ? Value(lastDataBackupFile)
                : const Value.absent()),
      ),
    );
  }

  @override
  Future<void> clearAllData() async {
    final photoPaths = await db.getReferencedPhotoPaths();

    // Scope (Step 10, D66): removes ledger data, audit log, retired_ids,
    // safety copies, and local photos; KEEPS settings (including lastDataBackupFile),
    // item_rates, app lock, and NEVER touches Documents/MoneyLending.
    await db.transaction(() async {
      await db.delete(db.itemImages).go();
      await db.delete(db.ledgerItems).go();
      await db.delete(db.payments).go();
      await db.customUpdate(
        'UPDATE records SET linked_record_id = NULL;',
        updates: {db.records},
      );
      await db.delete(db.records).go();
      await db.delete(db.borrowers).go();
      await db.delete(db.lenders).go();
      await db.delete(db.retiredIds).go();
      await db.delete(db.recordAudit).go();
      await (db.update(db.settings)..where((s) => s.id.equals(1))).write(
        const SettingsCompanion(restoreToken: Value(null)),
      );
    });

    await photoStore?.deleteMany(photoPaths);
    await photoStore?.clearAllFiles();
  }

  @override
  Future<void> resetApp() async {
    final photoPaths = await db.getReferencedPhotoPaths();

    // Scope (Step 10, D66): removes everything on device (including settings,
    // item_rates, PIN, safety copies, lastBackupAt, lastDataBackupFile);
    // NEVER touches Documents/MoneyLending.
    await db.transaction(() async {
      await db.delete(db.itemImages).go();
      await db.delete(db.ledgerItems).go();
      await db.delete(db.payments).go();
      await db.customUpdate(
        'UPDATE records SET linked_record_id = NULL;',
        updates: {db.records},
      );
      await db.delete(db.records).go();
      await db.delete(db.borrowers).go();
      await db.delete(db.lenders).go();
      await db.delete(db.itemRates).go();
      await db.delete(db.retiredIds).go();
      await db.delete(db.recordAudit).go();

      await db.delete(db.settings).go();
      await db.into(db.settings).insert(
            const SettingsCompanion(
              id: Value(1),
              name: Value(''),
              phone: Value(null),
              address: Value(''),
              defaultInterestRate: Value(0),
              dataRevision: Value(0),
              backedUpRevision: Value(0),
              autoBackupEnabled: Value(true),
              appLockEnabled: Value(false),
              lockTimeoutMinutes: Value(5),
              notificationDetail: Value(false),
            ),
          );
    });

    await onResetSecureStorage?.call();
    await photoStore?.deleteMany(photoPaths);
    await photoStore?.clearAllFiles();
  }
}
