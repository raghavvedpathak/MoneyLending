import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/backup/backup_coordinator.dart';
import '../../../core/data/backup/backup_keyinfo.dart';
import '../../../core/data/backup/backup_serializer.dart';
import '../../../core/data/providers/repository_providers.dart';
import '../../../core/domain/app_settings.dart';
import '../../../core/domain/backup_models.dart';
import '../../../core/domain/caps.dart';
import '../../../core/format/format.dart';
import '../../../core/platform/platform_interfaces.dart';
import '../../../core/platform/platform_providers.dart';
import '../../../core/security/app_lock_controller.dart';
import '../../../core/ui/app_text.dart';
import '../../../core/ui/ui_state.dart';

export '../../../core/data/backup/backup_coordinator.dart'
    show BackupPhotoVerificationResult, FolderBackupResult;
export '../../../core/data/backup/backup_keyinfo.dart'
    show
        BackupKeyInfoEntry,
        BackupKeyInfoFile,
        RecoveryCodeCodec,
        UnlockedBackupMasterKey;
export '../../../core/domain/backup_models.dart'
    show BackupFileListItem, RestoreOutcome, RestorePreview;
export '../../../core/platform/platform_interfaces.dart' show BackupFolderRef;

@immutable
class SettingsViewData {
  const SettingsViewData({
    required this.settings,
    required this.decodedFolder,
    this.rateCount,
    this.backupReminder = const (
      shouldShow: false,
      hasFolder: false,
      hasError: false,
      lastBackupError: null,
    ),
  });

  final AppSettings settings;
  final BackupFolderRef? decodedFolder;
  final int? rateCount;
  final ({
    bool shouldShow,
    bool hasFolder,
    bool hasError,
    String? lastBackupError,
  }) backupReminder;
}

/// Opaque prepared restore token passed between `SettingsActions.prepare*`
/// and `SettingsActions.executeRestore` so UI never touches `core/data/`.
class PreparedRestoreJob {
  const PreparedRestoreJob._({
    required this.preview,
    required ValidatedBackupImport validated,
    this.folder,
    UnlockedBackupMasterKey? decryptionKey,
  })  : _validated = validated,
        _decryptionKey = decryptionKey;

  final RestorePreview preview;
  final ValidatedBackupImport _validated;
  final BackupFolderRef? folder;
  final UnlockedBackupMasterKey? _decryptionKey;
}

final settingsViewProvider = Provider<UiState<SettingsViewData>>((ref) {
  final settingsAsync = ref.watch(appSettingsProvider);
  final ratesAsync = ref.watch(currentRatesProvider);
  final reminder = ref.watch(backupReminderStatusProvider);

  if (settingsAsync.hasError) {
    return UiState.error(settingsAsync.error.toString());
  }
  final settings = settingsAsync.asData?.value;
  if (settings == null) {
    return const UiState.loading();
  }

  return UiState.success(
    SettingsViewData(
      settings: settings,
      decodedFolder: decodeBackupFolderRef(settings.backupFolder),
      rateCount: ratesAsync.asData?.value.length,
      backupReminder: reminder,
    ),
  );
});

/// Encapsulates all Settings mutations, D83 encryption/key management, D87 photo
/// verification, backup/restore workflows, and danger-zone actions.
class SettingsActions {
  const SettingsActions(this._ref);

  final Ref _ref;

  /// Validates the default monthly interest rate input (`0`..`100%`, max 2 decimals).
  String? validateDefaultRate(String raw) {
    final res = parseBasisPointsInput(
      raw,
      allowZero: true,
      maxBp: LedgerCaps.maxInterestRateBp,
    );
    switch (res.status) {
      case DecimalParseStatus.ok:
        return null;
      case DecimalParseStatus.tooManyDecimals:
        return AppText.errorUseAtMost2Decimals;
      case DecimalParseStatus.empty:
      case DecimalParseStatus.invalid:
      case DecimalParseStatus.notPositive:
      case DecimalParseStatus.exceedsMax:
        return AppText.errorInterestRateRange;
    }
  }

  /// Validates and saves business info and default monthly interest rate.
  Future<String?> saveBusinessInfo({
    required String name,
    required String phone,
    required String address,
    required String defaultInterestRateText,
  }) async {
    final rateErr = validateDefaultRate(defaultInterestRateText);
    if (rateErr != null) {
      return rateErr;
    }
    final parsedRate = parseBasisPointsInput(
      defaultInterestRateText,
      allowZero: true,
      maxBp: LedgerCaps.maxInterestRateBp,
    );
    final bp = parsedRate.bp;
    if (bp == null) {
      return AppText.errorInterestRateRange;
    }

    final trimmedPhone = phone.trim();
    await _ref.read(settingsRepositoryProvider).updateBusinessSettings(
          name: name.trim(),
          phone: trimmedPhone.isEmpty ? null : trimmedPhone,
          clearPhone: trimmedPhone.isEmpty,
          address: address.trim(),
          defaultInterestRate: bp,
        );
    return null;
  }

  Future<BackupFolderRef?> pickAndSaveBackupFolder() async {
    final picked =
        await _ref.read(backupCoordinatorProvider).pickAndSaveBackupFolder();
    if (picked != null) {
      await _ref.read(notificationServiceProvider).requestPermissionIfNeeded();
    }
    return picked;
  }

  Future<void> setAutoBackupEnabled(bool enabled) async {
    await _ref
        .read(settingsRepositoryProvider)
        .updateDeviceLocalSettings(autoBackupEnabled: enabled);
    if (enabled) {
      await _ref.read(notificationServiceProvider).requestPermissionIfNeeded();
    }
  }

  Future<void> setNotificationDetail(bool showDetails) {
    return _ref
        .read(settingsRepositoryProvider)
        .updateDeviceLocalSettings(notificationDetail: showDetails);
  }

  // --------------------------------------------------------------------------
  // D83 Backup Encryption & Key Management
  // --------------------------------------------------------------------------

  Future<BackupKeyInfoFile?> readFolderKeyInfo(BackupFolderRef folder) {
    return _ref.read(backupCoordinatorProvider).readFolderKeyInfo(folder);
  }

  Future<bool> hasStoredMasterKey() async {
    final key =
        await _ref.read(backupCoordinatorProvider).readStoredMasterKey();
    return key != null;
  }

  Future<({
    UnlockedBackupMasterKey unlockedKey,
    BackupKeyInfoEntry entry,
    String recoveryCodeGrouped,
  })> generatePendingKeyEntry({String? password}) {
    return BackupKeyInfoCodec.createNewKeyEntry(password: password);
  }

  Future<void> commitBackupEncryptionSetup({
    required BackupFolderRef folder,
    required BackupKeyInfoEntry entry,
    required UnlockedBackupMasterKey unlockedKey,
    required String confirmedRecoveryCode,
  }) {
    return _ref.read(backupCoordinatorProvider).commitBackupEncryptionSetup(
          folder: folder,
          entry: entry,
          unlockedKey: unlockedKey,
          confirmedRecoveryCode: confirmedRecoveryCode,
        );
  }

  Future<UnlockedBackupMasterKey> unlockFolderWithRecoveryCode({
    required BackupFolderRef folder,
    required String recoveryCode,
    String? targetKeyIdHex,
    bool persistIfNewest = true,
  }) {
    return _ref.read(backupCoordinatorProvider).unlockWithRecoveryCode(
          folder: folder,
          recoveryCode: recoveryCode,
          targetKeyIdHex: targetKeyIdHex,
          persistIfNewest: persistIfNewest,
        );
  }

  Future<UnlockedBackupMasterKey> unlockFolderWithPassword({
    required BackupFolderRef folder,
    required String password,
    String? targetKeyIdHex,
    bool persistIfNewest = true,
  }) {
    return _ref.read(backupCoordinatorProvider).unlockWithPassword(
          folder: folder,
          password: password,
          targetKeyIdHex: targetKeyIdHex,
          persistIfNewest: persistIfNewest,
        );
  }

  Future<void> updateBackupPassword({
    required BackupFolderRef folder,
    required String? newPassword,
    String? currentPassword,
    String? currentRecoveryCode,
  }) {
    return _ref.read(backupCoordinatorProvider).updateBackupPassword(
          folder: folder,
          newPassword: newPassword,
          currentPassword: currentPassword,
          currentRecoveryCode: currentRecoveryCode,
        );
  }

  Future<String> rotateRecoveryCode({
    required BackupFolderRef folder,
    String? currentPassword,
    String? currentRecoveryCode,
  }) {
    return _ref.read(backupCoordinatorProvider).rotateRecoveryCode(
          folder: folder,
          currentPassword: currentPassword,
          currentRecoveryCode: currentRecoveryCode,
        );
  }

  Future<void> setBackupEncryptionEnabled(bool enabled) {
    return _ref
        .read(backupCoordinatorProvider)
        .setBackupEncryptionEnabled(enabled);
  }

  // --------------------------------------------------------------------------
  // Backup, Photo Verification (D87), Restore & Danger Zone
  // --------------------------------------------------------------------------

  Future<FolderBackupResult> runBackupNow() {
    return _ref.read(backupCoordinatorProvider).runFolderBackup();
  }

  Future<BackupPhotoVerificationResult> verifyBackupPhotos() {
    return _ref
        .read(backupCoordinatorProvider)
        .verifyAndRepairAllBackupPhotos();
  }

  Future<String?> exportDataOnlyJson({required bool isWindowsPlatform}) {
    return _ref
        .read(backupCoordinatorProvider)
        .exportDataOnlyJson(isWindowsPlatform: isWindowsPlatform);
  }

  Future<List<BackupFileListItem>> listBackupFiles(BackupFolderRef folder) {
    return _ref.read(backupRestoreServiceProvider).listBackupFiles(folder);
  }

  /// Prepares restore preview from any supported folder backup format (`.mlbak`, gzip, `.json`).
  Future<PreparedRestoreJob> prepareFolderRestore({
    required BackupFolderRef folder,
    required String fileName,
    UnlockedBackupMasterKey? decryptionKey,
  }) async {
    final restoreSvc = _ref.read(backupRestoreServiceProvider);
    final bytes = await restoreSvc.readBackupFileBytes(folder, fileName);
    final prepared = await restoreSvc.preparePreviewFromBytes(
      bytes,
      sourceLabel: fileName,
      decryptionKey: decryptionKey,
      folder: folder,
    );
    return PreparedRestoreJob._(
      preview: prepared.preview,
      validated: prepared.validated,
      folder: folder,
      decryptionKey: decryptionKey,
    );
  }

  Future<PreparedRestoreJob?> pickAndPrepareJsonFileRestore() async {
    final jsonText =
        await _ref.read(fileExchangeServiceProvider).pickJsonFileContent();
    if (jsonText == null) return null;
    final restoreSvc = _ref.read(backupRestoreServiceProvider);
    final prepared = await restoreSvc.preparePreviewFromJson(
      jsonText,
      sourceLabel: AppText.importedJsonFileLabel,
    );
    return PreparedRestoreJob._(
      preview: prepared.preview,
      validated: prepared.validated,
    );
  }

  Future<RestoreOutcome> executeRestore(PreparedRestoreJob job) {
    final restoreSvc = _ref.read(backupRestoreServiceProvider);
    return _ref.read(backupCoordinatorProvider).runExclusive(
          () => restoreSvc.executeRestore(
            validated: job._validated,
            folder: job.folder,
            photoDecryptionKey: job._decryptionKey,
          ),
        );
  }

  Future<List<BackupFileListItem>> listSafetyCopies() {
    return _ref.read(backupRestoreServiceProvider).listSafetyCopies();
  }

  Future<RestoreOutcome> undoRestoreFromSafety(String safetyFileName) {
    final restoreSvc = _ref.read(backupRestoreServiceProvider);
    return _ref.read(backupCoordinatorProvider).runExclusive(
          () => restoreSvc.undoRestoreFromSafety(safetyFileName),
        );
  }

  Future<void> clearAllData() {
    return _ref.read(backupCoordinatorProvider).runExclusive(
          () => _ref.read(settingsRepositoryProvider).clearAllData(),
        );
  }

  Future<void> resetApp() async {
    await _ref.read(backupCoordinatorProvider).runExclusive(
          () => _ref.read(settingsRepositoryProvider).resetApp(),
        );
    await _ref.read(appLockControllerProvider.notifier).initializeOnStartup();
  }
}

final settingsActionsProvider = Provider<SettingsActions>(SettingsActions.new);
