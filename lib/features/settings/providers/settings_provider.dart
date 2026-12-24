import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../../../core/data/backup/backup_coordinator.dart';
import '../../../core/data/backup/backup_keyinfo.dart';
import '../../../core/data/backup/backup_reader.dart';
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
      backupModeChosen: true,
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
    bool backupModeChosen,
    String? lastBackupError,
  }) backupReminder;
}

/// Opaque prepared restore token passed between `SettingsActions.prepare*`
/// and `SettingsActions.executeRestore` so UI never touches `core/data/`.
class PreparedRestoreJob {
  const PreparedRestoreJob._({
    required this.preview,
    ValidatedBackupImport? validated,
    StreamedV17Pass1Summary? streamedPass1,
    UnwrappedBackupFile? unwrappedV17,
    File? tempSourceFile,
    this.folder,
    UnlockedBackupMasterKey? decryptionKey,
  })  : _validated = validated,
        _streamedPass1 = streamedPass1,
        _unwrappedV17 = unwrappedV17,
        _tempSourceFile = tempSourceFile,
        _decryptionKey = decryptionKey;

  final RestorePreview preview;
  final ValidatedBackupImport? _validated;
  final StreamedV17Pass1Summary? _streamedPass1;
  final UnwrappedBackupFile? _unwrappedV17;
  final File? _tempSourceFile;
  final BackupFolderRef? folder;
  final UnlockedBackupMasterKey? _decryptionKey;

  Future<void> dispose() async {
    await _unwrappedV17?.dispose();
    try {
      if (_tempSourceFile != null && await _tempSourceFile.exists()) {
        await _tempSourceFile.delete();
      }
    } on Object {
      // Best-effort temp cache cleanup.
    }
  }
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

/// Encapsulates all Settings mutations, D83/D106 encryption/mode/key management,
/// D87 photo verification, streamed backup/restore workflows, and danger-zone actions.
class SettingsActions {
  SettingsActions(this._ref);

  final Ref _ref;
  int _tempSeq = 0;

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

  Future<void> chooseSimpleBackupMode() {
    return _ref.read(backupCoordinatorProvider).chooseSimpleBackupMode();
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
  /// Streams into cache without reading whole files into RAM (Rev 6.42, D107).
  Future<PreparedRestoreJob> prepareFolderRestore({
    required BackupFolderRef folder,
    required String fileName,
    UnlockedBackupMasterKey? decryptionKey,
  }) async {
    final restoreSvc = _ref.read(backupRestoreServiceProvider);
    final cacheDir = Directory(p.join(restoreSvc.appDataRootPath, 'restore_cache'));
    if (!await cacheDir.exists()) {
      await cacheDir.create(recursive: true);
    }
    final sourceFile = File(p.join(cacheDir.path, 'folder_${++_tempSeq}.tmp'));
    await restoreSvc.copyBackupFileToCache(folder, fileName, sourceFile.path);
    try {
      final prepared = await restoreSvc.preparePreviewFromFile(
        sourceFile,
        sourceLabel: fileName,
        cacheDir: cacheDir,
        decryptionKey: decryptionKey,
        folder: folder,
      );
      return PreparedRestoreJob._(
        preview: prepared.preview,
        validated: prepared.validated,
        streamedPass1: prepared.streamedPass1,
        unwrappedV17: prepared.unwrappedV17,
        tempSourceFile: sourceFile,
        folder: folder,
        decryptionKey: decryptionKey,
      );
    } on Object {
      try {
        if (await sourceFile.exists()) {
          await sourceFile.delete();
        }
      } on Object {
        // Best-effort restore cache cleanup.
      }
      rethrow;
    }
  }

  Future<PreparedRestoreJob?> pickAndPrepareJsonFileRestore() async {
    final jsonText =
        await _ref.read(fileExchangeServiceProvider).pickJsonFileContent();
    if (jsonText == null) return null;
    final restoreSvc = _ref.read(backupRestoreServiceProvider);
    final cacheDir = Directory(p.join(restoreSvc.appDataRootPath, 'restore_cache'));
    if (!await cacheDir.exists()) {
      await cacheDir.create(recursive: true);
    }
    final sourceFile = File(p.join(cacheDir.path, 'picked_${++_tempSeq}.json'));
    await sourceFile.writeAsString(jsonText, flush: true);
    try {
      final prepared = await restoreSvc.preparePreviewFromFile(
        sourceFile,
        sourceLabel: AppText.importedJsonFileLabel,
        cacheDir: cacheDir,
      );
      return PreparedRestoreJob._(
        preview: prepared.preview,
        validated: prepared.validated,
        streamedPass1: prepared.streamedPass1,
        unwrappedV17: prepared.unwrappedV17,
        tempSourceFile: sourceFile,
      );
    } on Object {
      try {
        if (await sourceFile.exists()) {
          await sourceFile.delete();
        }
      } on Object {
        // Best-effort restore cache cleanup.
      }
      rethrow;
    }
  }

  Future<RestoreOutcome> executeRestore(PreparedRestoreJob job) async {
    final restoreSvc = _ref.read(backupRestoreServiceProvider);
    final streamedPass1 = job._streamedPass1;
    final unwrappedV17 = job._unwrappedV17;
    try {
      if (streamedPass1 != null && unwrappedV17 != null) {
        return await _ref.read(backupCoordinatorProvider).runExclusive(
              () => restoreSvc.executeStreamedV17Restore(
                unwrappedV17: unwrappedV17,
                pass1: streamedPass1,
                folder: job.folder,
                photoDecryptionKey: job._decryptionKey,
              ),
            );
      }
      return await _ref.read(backupCoordinatorProvider).runExclusive(
            () => restoreSvc.executeRestore(
              validated: job._validated!,
              folder: job.folder,
              photoDecryptionKey: job._decryptionKey,
            ),
          );
    } finally {
      await job.dispose();
    }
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
