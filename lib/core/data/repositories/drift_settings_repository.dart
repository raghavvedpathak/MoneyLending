import 'package:drift/drift.dart';

import '../../domain/app_settings.dart';
import '../../domain/caps.dart';
import '../../domain/exceptions.dart';
import '../../domain/photo_store.dart';
import '../../domain/repositories.dart';
import '../database/database.dart';
import 'drift_mappers.dart';

/// Drift implementation of [SettingsRepository] (Step 4, D48, D63, D66, D72, D81).
class DriftSettingsRepository implements SettingsRepository {
  const DriftSettingsRepository(
    this.db, {
    this.photoStore,
    this.onResetSecureStorage,
    this.onClearSafetyCopies,
  });

  final AppDatabase db;
  final PhotoStore? photoStore;
  final Future<void> Function()? onResetSecureStorage;
  final Future<void> Function()? onClearSafetyCopies;

  Future<void> _ensureDefaultRow() async {
    final existing = await (db.select(db.settings)
          ..where((s) => s.id.equals(1)))
        .getSingleOrNull();
    if (existing == null) {
      await db.into(db.settings).insert(
            SettingsCompanion(
              id: const Value(1),
              name: const Value(''),
              phone: const Value(null),
              address: const Value(''),
              defaultInterestRate: const Value(0),
              defaultItemCategory: const Value(defaultBuiltInItemCategory),
              dataRevision: const Value(0),
              backedUpRevision: const Value(0),
              autoBackupEnabled: const Value(true),
              deviceTag: Value(generateDeviceTag()),
              appLockEnabled: const Value(false),
              lockTimeoutMinutes: const Value(5),
              notificationDetail: const Value(false),
              dbSuspect: const Value(false),
              backupEncryptionEnabled: const Value(false),
              backupModeChosen: const Value(false),
              lockPromptDismissed: const Value(false),
              auditRetentionMonths: const Value(24),
              lastAuditPurgeMonth: const Value(null),
            ),
            mode: InsertMode.insertOrIgnore,
          );
    } else if (existing.deviceTag.trim().isEmpty) {
      // Backfill missing deviceTag without raising dataRevision (device-local, D72).
      await (db.update(db.settings)..where((s) => s.id.equals(1))).write(
        SettingsCompanion(deviceTag: Value(generateDeviceTag())),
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
  Future<String> getDefaultItemCategory() async {
    final current = await getSettingsOnce();
    return current.defaultItemCategory;
  }

  @override
  Future<void> setDefaultItemCategory(String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw InvalidCategoryException(name);
    }
    final targetLower = trimmed.toLowerCase();

    await _ensureDefaultRow();

    // Resolve canonical spelling against listed categories (rates + built-in Gold/Silver, D81).
    final rateRows = await (db.select(db.itemRates)
          ..orderBy([
            (r) => OrderingTerm.desc(r.effectiveDate),
            (r) => OrderingTerm.desc(r.updatedAt),
          ]))
        .get();

    String? canonical;
    for (final row in rateRows) {
      if (row.itemCategory.trim().toLowerCase() == targetLower) {
        canonical = row.itemCategory;
        break;
      }
    }
    if (canonical == null) {
      for (final builtIn in builtInItemCategories) {
        if (builtIn.toLowerCase() == targetLower) {
          canonical = builtIn;
          break;
        }
      }
    }
    if (canonical == null) {
      throw InvalidCategoryException(name);
    }

    // Exported setting: raises dataRevision; writes no audit entry (Step 4, D81).
    await db.transactionWithDataRevision(() async {
      await (db.update(db.settings)..where((s) => s.id.equals(1))).write(
        SettingsCompanion(defaultItemCategory: Value(canonical!)),
      );
    });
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
    bool? dbSuspect,
    bool? backupEncryptionEnabled,
    bool? backupModeChosen,
    bool? lockPromptDismissed,
    int? auditRetentionMonths,
    String? lastAuditPurgeMonth,
    bool clearLastAuditPurgeMonth = false,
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
        dbSuspect: dbSuspect != null ? Value(dbSuspect) : const Value.absent(),
        backupEncryptionEnabled: backupEncryptionEnabled != null
            ? Value(backupEncryptionEnabled)
            : const Value.absent(),
        backupModeChosen: backupModeChosen != null
            ? Value(backupModeChosen)
            : const Value.absent(),
        lockPromptDismissed: lockPromptDismissed != null
            ? Value(lockPromptDismissed)
            : const Value.absent(),
        auditRetentionMonths: auditRetentionMonths != null
            ? Value(auditRetentionMonths)
            : const Value.absent(),
        lastAuditPurgeMonth: clearLastAuditPurgeMonth
            ? const Value(null)
            : (lastAuditPurgeMonth != null
                ? Value(lastAuditPurgeMonth)
                : const Value.absent()),
      ),
    );
  }

  @override
  Future<void> updateDataCheckResult({
    required int checkedAtUtcMs,
    required int issueCount,
  }) async {
    await _ensureDefaultRow();
    // Device-local data-check metadata NEVER raises dataRevision (D48, D90).
    await (db.update(db.settings)..where((s) => s.id.equals(1))).write(
      SettingsCompanion(
        lastDataCheckAt: Value(checkedAtUtcMs),
        lastDataCheckIssues: Value(issueCount),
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

    await onClearSafetyCopies?.call();
    await photoStore?.deleteMany(photoPaths);
    await photoStore?.clearAllFiles();
  }

  @override
  Future<void> resetApp() async {
    final photoPaths = await db.getReferencedPhotoPaths();

    // Scope (Step 10, D66, D72): removes everything on device (including settings,
    // item_rates, PIN, safety copies, lastBackupAt, lastDataBackupFile, and
    // assigns a fresh deviceTag so earlier backups are preserved);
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
      await db.delete(db.photoBackupState).go();

      await db.delete(db.settings).go();
      await db.into(db.settings).insert(
            SettingsCompanion(
              id: const Value(1),
              name: const Value(''),
              phone: const Value(null),
              address: const Value(''),
              defaultInterestRate: const Value(0),
              defaultItemCategory: const Value(defaultBuiltInItemCategory),
              dataRevision: const Value(0),
              backedUpRevision: const Value(0),
              autoBackupEnabled: const Value(true),
              deviceTag: Value(generateDeviceTag()),
              appLockEnabled: const Value(false),
              lockTimeoutMinutes: const Value(5),
              notificationDetail: const Value(false),
              dbSuspect: const Value(false),
              backupEncryptionEnabled: const Value(false),
              backupModeChosen: const Value(false),
              lockPromptDismissed: const Value(false),
              auditRetentionMonths: const Value(24),
              lastAuditPurgeMonth: const Value(null),
            ),
          );
    });

    await onClearSafetyCopies?.call();
    await onResetSecureStorage?.call();
    await photoStore?.deleteMany(photoPaths);
    await photoStore?.clearAllFiles();
  }
}
