import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../clock/clock.dart';
import '../../domain/app_settings.dart';
import '../../domain/date_only.dart';
import '../../domain/exceptions.dart';
import '../../domain/photo_store.dart';
import '../../domain/repositories.dart';
import '../../engine/ledger_engine.dart' as engine;
import '../../format/format.dart';
import '../../navigation/app_route.dart';
import '../../pdf/temp_share_cleanup.dart';
import '../../platform/platform_interfaces.dart';
import '../../ui/app_text.dart';
import '../database/database.dart';
import '../repositories/photo_backup_ledger.dart';
import 'backup_envelope.dart';
import 'backup_keyinfo.dart';
import 'backup_reader.dart';
import 'backup_retention.dart';
import 'backup_restore_service.dart';
import 'backup_serializer.dart';

class _EncryptPhotoJob {
  const _EncryptPhotoJob({
    required this.plainBytes,
    required this.masterKeyBytes,
    required this.keyIdBytes,
  });

  final Uint8List plainBytes;
  final Uint8List masterKeyBytes;
  final Uint8List keyIdBytes;
}

Future<Uint8List> _encryptPhotoInIsolate(_EncryptPhotoJob job) {
  return BackupEnvelopeCodec.encryptRawBytes(
    plaintextBytes: job.plainBytes,
    masterKeyBytes: job.masterKeyBytes,
    keyIdBytes: job.keyIdBytes,
  );
}

/// Evaluates whether the in-app backup reminder banner must be shown (Step 10, D66, D106).
bool shouldShowBackupReminderBanner(
  AppSettings settings, {
  required int nowUtcEpochMs,
  bool hasAnyRecordsOrParties = true,
}) {
  return engine.shouldShowBackupReminder(
    hasBackupFolder:
        settings.backupFolder != null && settings.backupFolder!.trim().isNotEmpty,
    lastBackupError: settings.lastBackupError,
    dataRevision: settings.dataRevision,
    backedUpRevision: settings.backedUpRevision,
    hasAnyData: hasAnyRecordsOrParties,
    lastBackupUtcEpoch: settings.lastBackupAt,
    currentUtcEpoch: nowUtcEpochMs,
    backupModeChosen: settings.backupModeChosen,
  );
}

/// Serializes/parses [BackupFolderRef] persisted inside `settings.backupFolder`.
BackupFolderRef? decodeBackupFolderRef(String? raw) {
  if (raw == null || raw.trim().isEmpty) return null;
  final trimmed = raw.trim();
  if (trimmed.startsWith('{')) {
    try {
      final m = jsonDecode(trimmed) as Map<String, Object?>;
      final uriOrPath = m['uriOrPath'] as String?;
      final display = m['displayName'] as String?;
      if (uriOrPath != null && uriOrPath.isNotEmpty) {
        return BackupFolderRef(
          uriOrPath: uriOrPath,
          displayName: (display != null && display.isNotEmpty)
              ? display
              : uriOrPath,
        );
      }
    } catch (_) {}
  }
  return BackupFolderRef(uriOrPath: trimmed, displayName: p.basename(trimmed));
}

String encodeBackupFolderRef(BackupFolderRef ref) {
  return jsonEncode(<String, Object?>{
    'uriOrPath': ref.uriOrPath,
    'displayName': ref.displayName,
  });
}

/// Result of a manual or automatic backup-folder export.
class FolderBackupResult {
  final String fileName;
  final int copiedPhotos;
  final int backedUpRevision;
  final bool usedRenameFallback;
  final bool isEncrypted;

  const FolderBackupResult({
    required this.fileName,
    required this.copiedPhotos,
    required this.backedUpRevision,
    required this.usedRenameFallback,
    this.isEncrypted = false,
  });
}

/// Result of full photo backup verification (`Check backup photos`, D87).
class BackupPhotoVerificationResult {
  const BackupPhotoVerificationResult({
    required this.checkedPhotos,
    required this.missingRepaired,
  });

  final int checkedPhotos;
  final int missingRepaired;
}

/// One keepAlive [BackupCoordinator] serializing ALL backup, restore, key-management,
/// import, and clear-all-data operations so concurrent runs never overlap
/// (D42, D64–D66, D72, D83–D87, D89).
///
/// Uses [FileExchangeService] strictly for ALL backup folder paths (zero `dart:io`
/// on backup folders) and zero `double` keywords.
class BackupCoordinator {
  static const int launchMinCooldownMs = 10 * 60 * 1000; // 10 minutes
  static const int backgroundMinCooldownMs = 60 * 1000; // 60 seconds
  static const int _backupFreeSpaceMarginBytes = 50 * 1024 * 1024; // 50 MB (D89)

  final AppDatabase db;
  final SettingsRepository settingsRepository;
  final FileExchangeService fileExchange;
  final PhotoStore photoStore;
  final BackupRestoreService restoreService;
  final PhotoBackupLedger? photoBackupLedger;
  final PinSecureStorage? keySecureStorage;
  final DiskSpaceService? diskSpaceService;
  final NotificationService? notificationService;
  final Future<Directory> Function()? tempDirectoryProvider;

  bool _isRunning = false;

  BackupCoordinator({
    required this.db,
    required this.settingsRepository,
    required this.fileExchange,
    required this.photoStore,
    required this.restoreService,
    this.photoBackupLedger,
    this.keySecureStorage,
    this.diskSpaceService,
    this.notificationService,
    this.tempDirectoryProvider,
  });

  bool get isBusy => _isRunning;

  Future<Directory> _resolveTempDir() async {
    if (tempDirectoryProvider != null) {
      return tempDirectoryProvider!();
    }
    try {
      return await getTemporaryDirectory();
    } on Object {
      final fallback = Directory(p.join(restoreService.appDataRootPath, 'tmp'));
      if (!await fallback.exists()) {
        await fallback.create(recursive: true);
      }
      return fallback;
    }
  }

  // ==========================================================================
  // KEYINFO & ENCRYPTION LIFECYCLE (D83)
  // ==========================================================================

  Future<UnlockedBackupMasterKey?> readStoredMasterKey() async {
    final store = keySecureStorage;
    if (store == null) return null;
    final raw = await store.read(backupEncryptionMasterKeyName);
    return UnlockedBackupMasterKey.decodeFromSecureStorage(raw);
  }

  Future<void> _saveStoredMasterKey(UnlockedBackupMasterKey key) async {
    final store = keySecureStorage;
    if (store == null) {
      throw StateError('PinSecureStorage is required to persist backup master key');
    }
    await store.write(
      backupEncryptionMasterKeyName,
      key.encodeForSecureStorage(),
    );
  }

  /// Reads `Backups/keyinfo.mlkey` from [folder] (recovering `.old` if needed).
  Future<BackupKeyInfoFile?> readFolderKeyInfo(BackupFolderRef folder) {
    return BackupKeyInfoCodec.readKeyInfoWithRecovery(fileExchange, folder);
  }

  /// Persists a newly created key entry (after the user has confirmed typing back
  /// [confirmedRecoveryCode]) into `Backups/keyinfo.mlkey` and device secure storage (D83).
  Future<void> commitBackupEncryptionSetup({
    required BackupFolderRef folder,
    required BackupKeyInfoEntry entry,
    required UnlockedBackupMasterKey unlockedKey,
    required String confirmedRecoveryCode,
  }) async {
    if (RecoveryCodeCodec.normalizeAndValidate(confirmedRecoveryCode) == null) {
      throw const BackupEncryptionException('invalid_recovery_code_checksum');
    }
    await fileExchange.ensureLayout(folder);
    final existing = await readFolderKeyInfo(folder);
    final updatedFile = BackupKeyInfoFile(
      keys: [entry, ...?existing?.keys],
    );
    await BackupKeyInfoCodec.writeKeyInfoAtomically(
      fileExchange: fileExchange,
      folder: folder,
      keyInfo: updatedFile,
      verifyUnwrap: (parsed) async {
        final newest = parsed.newestKey;
        if (newest == null || newest.keyIdHex != entry.keyIdHex) {
          throw const BackupDamagedException('keyinfo_verify_missing_newest');
        }
        await BackupKeyInfoCodec.unwrapWithRecoveryCode(
          entry: newest,
          rawRecoveryCode: confirmedRecoveryCode,
        );
      },
    );
    await _saveStoredMasterKey(unlockedKey);
    await settingsRepository.updateDeviceLocalSettings(
      backupEncryptionEnabled: true,
      backupModeChosen: true,
    );
  }

  /// Convenience helper for tests/setup flows creating and persisting a new key in one call.
  Future<({UnlockedBackupMasterKey unlockedKey, String recoveryCodeGrouped})>
      setupNewBackupKey({
    required BackupFolderRef folder,
    String? password,
    int pbkdf2Iterations = KeyInfoPasswordWrap.minPbkdf2Iterations,
  }) async {
    final created = await BackupKeyInfoCodec.createNewKeyEntry(
      password: password,
      pbkdf2Iterations: pbkdf2Iterations,
    );
    await commitBackupEncryptionSetup(
      folder: folder,
      entry: created.entry,
      unlockedKey: created.unlockedKey,
      confirmedRecoveryCode: created.recoveryCodeGrouped,
    );
    return (
      unlockedKey: created.unlockedKey,
      recoveryCodeGrouped: created.recoveryCodeGrouped,
    );
  }

  /// Unlocks a folder's newest key (or [targetKeyIdHex]) with its recovery code.
  /// Stores the key in secure storage when unlocking the newest key (D83).
  Future<UnlockedBackupMasterKey> unlockWithRecoveryCode({
    required BackupFolderRef folder,
    required String recoveryCode,
    String? targetKeyIdHex,
    bool persistIfNewest = true,
  }) async {
    final keyInfo = await readFolderKeyInfo(folder);
    if (keyInfo == null || keyInfo.newestKey == null) {
      throw const BackupDamagedException('keyinfo_missing');
    }
    final entry = targetKeyIdHex != null
        ? keyInfo.findByKeyId(targetKeyIdHex)
        : keyInfo.newestKey;
    if (entry == null) {
      throw const BackupEncryptionException('key_id_not_found');
    }
    final unlocked = await BackupKeyInfoCodec.unwrapWithRecoveryCode(
      entry: entry,
      rawRecoveryCode: recoveryCode,
      formatVersion: keyInfo.formatVersion,
    );
    if (persistIfNewest && entry.keyIdHex == keyInfo.newestKey!.keyIdHex) {
      await _saveStoredMasterKey(unlocked);
    }
    return unlocked;
  }

  /// Unlocks a folder's newest key (or [targetKeyIdHex]) with its optional password (D83).
  Future<UnlockedBackupMasterKey> unlockWithPassword({
    required BackupFolderRef folder,
    required String password,
    String? targetKeyIdHex,
    bool persistIfNewest = true,
  }) async {
    final keyInfo = await readFolderKeyInfo(folder);
    if (keyInfo == null || keyInfo.newestKey == null) {
      throw const BackupDamagedException('keyinfo_missing');
    }
    final entry = targetKeyIdHex != null
        ? keyInfo.findByKeyId(targetKeyIdHex)
        : keyInfo.newestKey;
    if (entry == null) {
      throw const BackupEncryptionException('key_id_not_found');
    }
    final unlocked = await BackupKeyInfoCodec.unwrapWithPassword(
      entry: entry,
      password: password,
      formatVersion: keyInfo.formatVersion,
    );
    if (persistIfNewest && entry.keyIdHex == keyInfo.newestKey!.keyIdHex) {
      await _saveStoredMasterKey(unlocked);
    }
    return unlocked;
  }

  /// Adds, changes, or removes the optional password on the newest key entry (D83).
  /// Removing a password requires verifying [currentPassword] or [currentRecoveryCode].
  Future<void> updateBackupPassword({
    required BackupFolderRef folder,
    required String? newPassword,
    String? currentPassword,
    String? currentRecoveryCode,
    int pbkdf2Iterations = KeyInfoPasswordWrap.minPbkdf2Iterations,
  }) async {
    final keyInfo = await readFolderKeyInfo(folder);
    final newest = keyInfo?.newestKey;
    if (keyInfo == null || newest == null) {
      throw const BackupDamagedException('keyinfo_missing');
    }

    UnlockedBackupMasterKey unlocked;
    if (currentPassword != null && currentPassword.isNotEmpty) {
      unlocked = await BackupKeyInfoCodec.unwrapWithPassword(
        entry: newest,
        password: currentPassword,
        formatVersion: keyInfo.formatVersion,
      );
    } else if (currentRecoveryCode != null && currentRecoveryCode.isNotEmpty) {
      unlocked = await BackupKeyInfoCodec.unwrapWithRecoveryCode(
        entry: newest,
        rawRecoveryCode: currentRecoveryCode,
        formatVersion: keyInfo.formatVersion,
      );
    } else if (newPassword != null && newPassword.isNotEmpty && !newest.hasPassword) {
      // Adding a password for the first time can use the already-unlocked key on device.
      final stored = await readStoredMasterKey();
      if (stored == null || stored.keyIdHex != newest.keyIdHex) {
        throw BackupKeyRequiredException(
          keyIdHex: newest.keyIdHex,
          hasPassword: newest.hasPassword,
        );
      }
      unlocked = stored;
    } else {
      throw const BackupEncryptionException('verification_secret_required');
    }

    final rewrapped = await BackupKeyInfoCodec.rewrapPassword(
      entry: newest,
      masterKeyBytes: unlocked.masterKeyBytes,
      newPassword: newPassword,
      formatVersion: keyInfo.formatVersion,
      pbkdf2Iterations: pbkdf2Iterations,
    );
    final updatedFile = BackupKeyInfoFile(
      formatVersion: keyInfo.formatVersion,
      keys: [rewrapped, ...keyInfo.keys.skip(1)],
    );

    await BackupKeyInfoCodec.writeKeyInfoAtomically(
      fileExchange: fileExchange,
      folder: folder,
      keyInfo: updatedFile,
      verifyUnwrap: (parsed) async {
        final top = parsed.newestKey!;
        if (newPassword != null && newPassword.isNotEmpty) {
          await BackupKeyInfoCodec.unwrapWithPassword(
            entry: top,
            password: newPassword,
            formatVersion: parsed.formatVersion,
          );
        } else if (currentRecoveryCode != null &&
            currentRecoveryCode.isNotEmpty) {
          await BackupKeyInfoCodec.unwrapWithRecoveryCode(
            entry: top,
            rawRecoveryCode: currentRecoveryCode,
            formatVersion: parsed.formatVersion,
          );
        }
      },
    );
  }

  /// Generates a new recovery code for the newest key entry after verifying
  /// the current password (when set) or current recovery code (D83).
  Future<String> rotateRecoveryCode({
    required BackupFolderRef folder,
    String? currentPassword,
    String? currentRecoveryCode,
  }) async {
    final keyInfo = await readFolderKeyInfo(folder);
    final newest = keyInfo?.newestKey;
    if (keyInfo == null || newest == null) {
      throw const BackupDamagedException('keyinfo_missing');
    }

    final UnlockedBackupMasterKey unlocked;
    if (newest.hasPassword) {
      if (currentPassword == null || currentPassword.isEmpty) {
        throw const BackupEncryptionException('password_required_for_rotation');
      }
      unlocked = await BackupKeyInfoCodec.unwrapWithPassword(
        entry: newest,
        password: currentPassword,
        formatVersion: keyInfo.formatVersion,
      );
    } else {
      if (currentRecoveryCode == null || currentRecoveryCode.isEmpty) {
        throw const BackupEncryptionException(
          'recovery_code_required_for_rotation',
        );
      }
      unlocked = await BackupKeyInfoCodec.unwrapWithRecoveryCode(
        entry: newest,
        rawRecoveryCode: currentRecoveryCode,
        formatVersion: keyInfo.formatVersion,
      );
    }

    final rotated = await BackupKeyInfoCodec.rotateRecoveryCode(
      entry: newest,
      masterKeyBytes: unlocked.masterKeyBytes,
      formatVersion: keyInfo.formatVersion,
    );
    final updatedFile = BackupKeyInfoFile(
      formatVersion: keyInfo.formatVersion,
      keys: [rotated.entry, ...keyInfo.keys.skip(1)],
    );

    await BackupKeyInfoCodec.writeKeyInfoAtomically(
      fileExchange: fileExchange,
      folder: folder,
      keyInfo: updatedFile,
      verifyUnwrap: (parsed) async {
        await BackupKeyInfoCodec.unwrapWithRecoveryCode(
          entry: parsed.newestKey!,
          rawRecoveryCode: rotated.newRecoveryCodeGrouped,
          formatVersion: parsed.formatVersion,
        );
      },
    );

    return rotated.newRecoveryCodeGrouped;
  }

  /// Persists Simple backup mode (raw uncompressed 1.7 JSON, plain photos, no keyinfo; D106).
  Future<void> chooseSimpleBackupMode() async {
    await settingsRepository.updateDeviceLocalSettings(
      backupEncryptionEnabled: false,
      backupModeChosen: true,
    );
  }

  /// Toggles `settings.backupEncryptionEnabled` (device-local; marks mode chosen per D106).
  Future<void> setBackupEncryptionEnabled(bool enabled) async {
    await settingsRepository.updateDeviceLocalSettings(
      backupEncryptionEnabled: enabled,
      backupModeChosen: true,
    );
  }

  // ==========================================================================
  // FOLDER SELECTION & STARTUP
  // ==========================================================================

  Future<BackupFolderRef?> pickAndSaveBackupFolder() async {
    final picked = await fileExchange.pickBackupFolder();
    if (picked == null) return null;
    if (await fileExchange.isInsideAppData(picked)) {
      throw const BackupFolderException();
    }
    await settingsRepository.updateDeviceLocalSettings(
      backupFolder: encodeBackupFolderRef(picked),
    );
    await fileExchange.ensureLayout(picked);
    // D87: Refill photo ledger after re-granting folder permission.
    await photoBackupLedger?.clear();
    return picked;
  }

  Future<void> ensureDefaultBackupFolderOnStartup() async {
    try {
      final settings = await settingsRepository.getSettingsOnce();
      var folder = decodeBackupFolderRef(settings.backupFolder);
      if (folder == null) {
        folder = await fileExchange.resolveDefaultBackupFolder();
        if (folder == null) return;
        if (await fileExchange.isInsideAppData(folder)) return;
        await settingsRepository.updateDeviceLocalSettings(
          backupFolder: encodeBackupFolderRef(folder),
        );
      }
      await fileExchange.ensureLayout(folder);
    } on Object {
      // Non-fatal at startup; Settings and backup reminder surface any issue.
    }
  }

  Future<void> setBackupFolder(BackupFolderRef folder) async {
    if (await fileExchange.isInsideAppData(folder)) {
      throw const BackupFolderException();
    }
    await settingsRepository.updateDeviceLocalSettings(
      backupFolder: encodeBackupFolderRef(folder),
    );
  }

  // ==========================================================================
  // AUTOMATIC BACKUP TRIGGERS (D42, D65, D66)
  // ==========================================================================

  Future<FolderBackupResult?> runAutoBackupOnLaunch() =>
      _runAutoBackup(trigger: engine.AutoBackupTrigger.launch);

  Future<FolderBackupResult?> runAutoBackupOnBackground() =>
      _runAutoBackup(trigger: engine.AutoBackupTrigger.background);

  Future<FolderBackupResult?> runAutoBackupOnWindowsClose() =>
      _runAutoBackup(trigger: engine.AutoBackupTrigger.windowsClose);

  Future<bool> _hasAnyRecordsOrParties() async {
    final hasBorrower =
        await (db.select(db.borrowers)..limit(1)).getSingleOrNull() != null;
    if (hasBorrower) return true;
    final hasLender =
        await (db.select(db.lenders)..limit(1)).getSingleOrNull() != null;
    if (hasLender) return true;
    final hasRecord =
        await (db.select(db.records)..limit(1)).getSingleOrNull() != null;
    return hasRecord;
  }

  Future<void> _postBackupSavedNotification(DateTime nowUtc) async {
    final svc = notificationService;
    if (svc == null) return;
    try {
      final localDt = nowUtc.toLocal();
      final hh = localDt.hour.toString().padLeft(2, '0');
      final mm = localDt.minute.toString().padLeft(2, '0');
      final dateTimeText =
          '${formatDate(DateOnly.fromDateTime(localDt))}, $hh:$mm';
      await svc.post(
        AppNotificationChannels.backup,
        AppNotificationIds.backupSuccess,
        AppText.notifBackupTitle,
        AppText.formatBackupSavedNotification(dateTimeText),
        AppRoute.settings.path,
      );
    } on Object {
      // Best-effort notification delivery.
    }
  }

  Future<void> _postBackupFailedNotification(String reason) async {
    final svc = notificationService;
    if (svc == null) return;
    try {
      await svc.post(
        AppNotificationChannels.backupFailed,
        AppNotificationIds.backupFailed,
        AppText.notifBackupTitle,
        AppText.formatBackupFailedNotification(reason),
        AppRoute.settings.path,
      );
    } on Object {
      // Best-effort notification delivery.
    }
  }

  Future<FolderBackupResult?> _runAutoBackup({
    required engine.AutoBackupTrigger trigger,
  }) async {
    if (_isRunning) return null;
    try {
      final settings = await settingsRepository.getSettingsOnce();
      final folder = decodeBackupFolderRef(settings.backupFolder);
      final hasAnyData = await _hasAnyRecordsOrParties();
      final shouldRun = engine.shouldRunAutomaticBackup(
        trigger: trigger,
        autoBackupEnabled: settings.autoBackupEnabled,
        hasBackupFolder: folder != null,
        hasAnyData: hasAnyData,
        dataRevision: settings.dataRevision,
        backedUpRevision: settings.backedUpRevision,
        lastBackupUtcEpoch: settings.lastBackupAt,
        currentUtcEpoch: Clock.nowUtcEpoch(),
        backupModeChosen: settings.backupModeChosen,
      );
      if (!shouldRun) return null;

      return await runFolderBackup(postNotifications: true);
    } on Object {
      return null;
    }
  }

  // ==========================================================================
  // FOLDER BACKUP & FULL PHOTO VERIFICATION (D72, D83–D87, D89)
  // ==========================================================================

  Future<int> _currentDatabaseSizeBytes() async {
    final appRoot = Directory(photoStore.imagesRootPath).parent.path;
    var total = 0;
    for (final suffix in const ['', '-wal']) {
      final f = File(p.join(appRoot, 'moneylending.sqlite$suffix'));
      if (await f.exists()) {
        total += await f.length();
      }
    }
    return total;
  }

  String _shardMonthFor(DateOnly date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    return '$y-$m';
  }

  Set<String> _recentTwoShardMonths() {
    final today = Clock.today();
    final prevMonth = engine.addMonths(DateOnly(today.year, today.month, 1), -1);
    return <String>{
      _shardMonthFor(today),
      _shardMonthFor(prevMonth),
    };
  }

  String _backupSubfolderForPhoto(PhotoFolder folder, String relativePath) {
    final shard = SavedPhoto.shardOf(relativePath);
    return shard != null
        ? 'Photos/${folder.dirName}/$shard'
        : 'Photos/${folder.dirName}';
  }

  Future<void> _copyOnePhotoToBackup({
    required BackupFolderRef folder,
    required PhotoFolder photoFolder,
    required String relativePath,
    required String sourcePath,
    required UnlockedBackupMasterKey? masterKey,
  }) async {
    final sub = _backupSubfolderForPhoto(photoFolder, relativePath);
    final baseName = SavedPhoto.fileNameOf(relativePath);

    if (masterKey == null) {
      await fileExchange.copyFromAppFile(folder, sub, baseName, sourcePath);
      return;
    }

    // D83: Encrypt photo to a temp cache file in compute(), copy via copyFromAppFile, delete temp.
    final plainBytes = await File(sourcePath).readAsBytes();
    final encryptedBytes = await compute(
      _encryptPhotoInIsolate,
      _EncryptPhotoJob(
        plainBytes: plainBytes,
        masterKeyBytes: masterKey.masterKeyBytes,
        keyIdBytes: masterKey.keyIdBytes,
      ),
    );

    final tempRoot = await _resolveTempDir();
    final tempEncDir = Directory(p.join(tempRoot.path, 'enc_photos'));
    await tempEncDir.create(recursive: true);
    final tempFile = File(p.join(tempEncDir.path, '$baseName.enc'));
    try {
      await tempFile.writeAsBytes(encryptedBytes, flush: true);
      await fileExchange.copyFromAppFile(
        folder,
        sub,
        '$baseName.enc',
        tempFile.path,
      );
    } finally {
      try {
        if (await tempFile.exists()) {
          await tempFile.delete();
        }
      } on Object {
        // Best-effort temp cleanup.
      }
    }
  }

  /// Runs full backup photo verification across every `yyyy-MM` shard (D87:
  /// monthly with Check data & from Settings "Check backup photos").
  Future<BackupPhotoVerificationResult> verifyAndRepairAllBackupPhotos() async {
    return runExclusive(() async {
      final settings = await settingsRepository.getSettingsOnce();
      final folder = decodeBackupFolderRef(settings.backupFolder);
      if (folder == null) {
        throw const BackupFolderException('no_backup_folder_set');
      }
      await fileExchange.ensureLayout(folder);

      UnlockedBackupMasterKey? masterKey;
      if (settings.backupEncryptionEnabled) {
        masterKey = await _resolveActiveEncryptionKey(folder);
      }

      final snapshot = await BackupRestoreService.readFullSnapshot(db);
      final ledger = photoBackupLedger;
      final existingBySub = <String, Set<String>>{};
      final missingFromFolder = <String>[];
      var repaired = 0;
      final refs = snapshot.referencedPhotos();

      for (final ref in refs) {
        final sub = _backupSubfolderForPhoto(ref.folder, ref.relativePath);
        final expectedName = masterKey != null
            ? '${SavedPhoto.fileNameOf(ref.relativePath)}.enc'
            : SavedPhoto.fileNameOf(ref.relativePath);
        final present = existingBySub[sub] ??= {
          for (final e in await fileExchange.listFiles(folder, sub)) e.name,
        };
        if (present.contains(expectedName)) {
          await ledger?.markCopied(ref.relativePath);
          continue;
        }
        missingFromFolder.add(ref.relativePath);
        final srcPath = photoStore.resolveFullPath(ref.relativePath);
        if (!File(srcPath).existsSync()) continue;
        await _copyOnePhotoToBackup(
          folder: folder,
          photoFolder: ref.folder,
          relativePath: ref.relativePath,
          sourcePath: srcPath,
          masterKey: masterKey,
        );
        present.add(expectedName);
        await ledger?.markCopied(ref.relativePath);
        repaired++;
      }

      if (missingFromFolder.isNotEmpty) {
        final stillMissing = [
          for (final path in missingFromFolder)
            if (!File(photoStore.resolveFullPath(path)).existsSync()) path,
        ];
        if (stillMissing.isNotEmpty) {
          await ledger?.removeMissing(stillMissing);
        }
      }

      return BackupPhotoVerificationResult(
        checkedPhotos: refs.length,
        missingRepaired: repaired,
      );
    });
  }

  Future<UnlockedBackupMasterKey> _resolveActiveEncryptionKey(
    BackupFolderRef folder,
  ) async {
    final keyInfo = await readFolderKeyInfo(folder);
    final stored = await readStoredMasterKey();

    if (keyInfo == null || keyInfo.newestKey == null) {
      // No keyinfo.mlkey yet: require explicit setup so the user writes down the recovery code.
      throw const BackupKeyRequiredException(keyIdHex: '', hasPassword: false);
    }

    final newest = keyInfo.newestKey!;
    if (stored != null && stored.keyIdHex == newest.keyIdHex) {
      return stored;
    }

    // Never silently create a second key when keyinfo.mlkey already exists (D83).
    throw BackupKeyRequiredException(
      keyIdHex: newest.keyIdHex,
      hasPassword: newest.hasPassword,
    );
  }

  /// Runs one full backup to `Documents/MoneyLending`:
  /// (1) ensure D64 layout & clean ONLY this deviceTag's leftover `.part` files (D72);
  /// (2) resolve D83 encryption key (when `backupEncryptionEnabled` is true);
  /// (3) read snapshot + `dataRevision` in ONE read transaction;
  /// (4) check D89 free-space guard on backup volume & app-private cache volume;
  /// (5) copy uncopied/missing photos into sharded `Photos/<folder>/<yyyy-MM>/` (encrypted `.enc`
  ///     when encryption on, D83/D87), updating `PhotoBackupLedger` only after each copy succeeds;
  /// (6) encode compact JSON + trailing D84 manifest (+ gzip + MLB1 envelope when encrypted)
  ///     in `compute()`, write `.part` in `Backups/`, read back & verify hash + recount + live match,
  ///     rename to non-colliding `backup-yyyyMMdd-HHmmss-<deviceTag>.(mlbak|json)`;
  /// (7) prune ONLY this `deviceTag` via D85 tiers (suspended if `dbSuspect` or data-check issues);
  /// (8) persist `backedUpRevision`, `lastBackupAt`, `lastDataBackupFile`, clear `lastBackupError`,
  ///     and run best-effort `wal_checkpoint(TRUNCATE)` (D89).
  Future<FolderBackupResult> runFolderBackup({
    Future<void> Function()? testAfterSnapshotHook,
    bool postNotifications = false,
  }) async {
    if (_isRunning) {
      throw StateError('A backup or restore operation is already in progress');
    }
    _isRunning = true;
    try {
      final settings = await settingsRepository.getSettingsOnce();
      final folder = decodeBackupFolderRef(settings.backupFolder);
      if (folder == null) {
        throw const BackupFolderException('no_backup_folder_set');
      }

      try {
        await fileExchange.ensureLayout(folder);

        // Resolve deviceTag (6 lowercase hex chars, D72)
        final deviceTag = settings.deviceTag.trim().toLowerCase();

        // Resolve D83 master key when encryption is on
        UnlockedBackupMasterKey? masterKey;
        if (settings.backupEncryptionEnabled) {
          masterKey = await _resolveActiveEncryptionKey(folder);
        }
        final isEncrypted = masterKey != null;

        // Clean ONLY this install's leftover .part files (never another device's, D72)
        final existingBackupsBefore =
            await fileExchange.listFiles(folder, 'Backups');
        for (final entry in existingBackupsBefore) {
          if (BackupRetention.isOwnBackupPartFile(entry.name, deviceTag)) {
            await fileExchange.delete(folder, 'Backups', entry.name);
          }
        }

        final tempRoot = await _resolveTempDir();
        final stageDir = Directory(p.join(tempRoot.path, 'backup_stage'));
        await stageDir.create(recursive: true);

        final nowUtc = Clock.nowUtc();
        final stageToken =
            '${nowUtc.millisecondsSinceEpoch}_${Clock.nowUtcEpoch()}';
        final plainStageFile =
            File(p.join(stageDir.path, 'plain_$stageToken.json'));
        final encStageFile =
            File(p.join(stageDir.path, 'enc_$stageToken.mlbak'));
        final readBackFile =
            File(p.join(stageDir.path, 'readback_$stageToken.bak'));
        UnwrappedBackupFile? readBackUnwrapped;

        try {
          // Single read transaction streaming 500-row batches directly to disk cache (D86, D95, D107)
          final exported = await BackupStreamWriter.writeSnapshotToFile(
            db: db,
            destJsonFile: plainStageFile,
            exportedAtUtc: nowUtc,
          );

          if (testAfterSnapshotHook != null) {
            await testAfterSnapshotHook();
          }

          // Determine uncopied photos using PhotoBackupLedger + current/previous month check (D87)
          final ledger = photoBackupLedger;
          final copiedInLedger =
              ledger != null ? await ledger.getAllCopiedFiles() : <String>{};
          final recentShards = _recentTwoShardMonths();
          final listedBySub = <String, Set<String>>{};
          final photosToCopy = <({
            String relativePath,
            PhotoFolder folder,
            String sourcePath,
            int sizeBytes,
          })>[];
          var uncopiedPhotoBytes = 0;
          var largestPhotoBytes = 0;

          for (final photoRef in exported.referencedPhotos) {
            final srcPath = photoStore.resolveFullPath(photoRef.relativePath);
            final srcFile = File(srcPath);
            if (!srcFile.existsSync()) continue;

            final shard = SavedPhoto.shardOf(photoRef.relativePath);
            final sub = _backupSubfolderForPhoto(
              photoRef.folder,
              photoRef.relativePath,
            );
            final expectedName = isEncrypted
                ? '${SavedPhoto.fileNameOf(photoRef.relativePath)}.enc'
                : SavedPhoto.fileNameOf(photoRef.relativePath);

            final alreadyInLedger =
                copiedInLedger.contains(photoRef.relativePath);
            final mustVerifyFolder = ledger == null ||
                !alreadyInLedger ||
                shard == null ||
                recentShards.contains(shard);

            var presentInFolder = false;
            if (mustVerifyFolder) {
              final present = listedBySub[sub] ??= {
                for (final f in await fileExchange.listFiles(folder, sub)) f.name,
              };
              presentInFolder = present.contains(expectedName);
              if (presentInFolder && !alreadyInLedger) {
                await ledger?.markCopied(photoRef.relativePath);
              } else if (!presentInFolder && alreadyInLedger) {
                await ledger?.removeMissing([photoRef.relativePath]);
              }
            } else {
              presentInFolder = true;
            }

            if (!presentInFolder) {
              final size = await srcFile.length();
              uncopiedPhotoBytes += size;
              if (size > largestPhotoBytes) largestPhotoBytes = size;
              photosToCopy.add((
                relativePath: photoRef.relativePath,
                folder: photoRef.folder,
                sourcePath: srcPath,
                sizeBytes: size,
              ));
            }
          }

          // D89 / D106 / Rev 6.42 Free-space guard BEFORE writing any photo or backup file:
          // Secure mode payload upper bound = 1x dbSize (compressed);
          // Simple mode payload upper bound = 2x dbSize (raw uncompressed JSON).
          if (diskSpaceService != null) {
            final dbSize = await _currentDatabaseSizeBytes();
            final payloadUpperBound = isEncrypted ? dbSize : (dbSize * 2);

            final backupRequired = payloadUpperBound +
                uncopiedPhotoBytes +
                _backupFreeSpaceMarginBytes;
            final backupAvail =
                await diskSpaceService!.getBackupFolderFreeSpaceBytes(folder);
            if (backupAvail != null && backupAvail < backupRequired) {
              throw InsufficientDiskSpaceException(
                requiredBytes: backupRequired,
                availableBytes: backupAvail,
              );
            }

            final appRoot = Directory(photoStore.imagesRootPath).parent.path;
            final appRequired = payloadUpperBound +
                (isEncrypted ? largestPhotoBytes : 0) +
                _backupFreeSpaceMarginBytes;
            final appAvail = await diskSpaceService!.getFreeSpaceBytes(appRoot);
            if (appAvail != null && appAvail < appRequired) {
              throw InsufficientDiskSpaceException(
                requiredBytes: appRequired,
                availableBytes: appAvail,
              );
            }
          }

          // 1. Copy missing photos one file at a time (D83, D87)
          var copiedPhotos = 0;
          for (final item in photosToCopy) {
            await _copyOnePhotoToBackup(
              folder: folder,
              photoFolder: item.folder,
              relativePath: item.relativePath,
              sourcePath: item.sourcePath,
              masterKey: masterKey,
            );
            await ledger?.markCopied(item.relativePath);
            copiedPhotos++;
          }

          // 2. Stage compressed + encrypted `.mlbak` in Secure mode, or raw JSON in Simple mode (D106, D107)
          final File uploadStageFile;
          if (isEncrypted) {
            await BackupEnvelopeCodec.encryptFileStreaming(
              sourceFile: plainStageFile,
              destFile: encStageFile,
              masterKeyBytes: masterKey.masterKeyBytes,
              keyIdBytes: masterKey.keyIdBytes,
              gzipInput: true,
            );
            uploadStageFile = encStageFile;
          } else {
            uploadStageFile = plainStageFile;
          }

          final stamp = backupStamp(nowUtc);
          final tagSuffix = deviceTag.isNotEmpty ? '-$deviceTag' : '';
          final ext = isEncrypted ? 'mlbak' : 'json';
          final targetFinalBase = 'backup-$stamp$tagSuffix.$ext';

          final existingBackupsAfter = {
            for (final f in await fileExchange.listFiles(folder, 'Backups'))
              f.name,
          };
          final nonCollidingFinal = _resolveNonCollidingName(
            existingBackupsAfter,
            targetFinalBase,
          );
          final partBase = '$nonCollidingFinal.part';

          await fileExchange.copyFromAppFile(
            folder,
            'Backups',
            partBase,
            uploadStageFile.path,
          );

          // 3. Normative D84 / D107 / Rev 6.42 read-back verification via copyToAppFile & BackupReader:
          //    copy back -> unwrap -> streaming SHA-256 -> 500-row validate -> recount == manifest == live
          try {
            await fileExchange.copyToAppFile(
              folder,
              'Backups',
              partBase,
              readBackFile.path,
            );
            readBackUnwrapped = await BackupReader.unwrapToPlainJsonFile(
              sourceFile: readBackFile,
              cacheDir: stageDir,
              decryptionKey: masterKey,
              readStoredMasterKey: readStoredMasterKey,
              readFolderKeyInfo: () => readFolderKeyInfo(folder),
            );
            final verified = await BackupReader.validateStreamedV17File(
              readBackUnwrapped.plainJsonFile,
              expectedLiveTally: exported.tally,
              expectedLiveRevision: exported.dataRevision,
            );
            if (!verified.hasManifest) {
              throw const BackupDamagedException('readback_missing_manifest');
            }
          } catch (_) {
            try {
              await fileExchange.delete(folder, 'Backups', partBase);
            } on Object {
              // Best-effort partial cleanup.
            }
            rethrow;
          }

          final renameRes = await fileExchange.rename(
            folder,
            'Backups',
            partBase,
            nonCollidingFinal,
          );

          final protectedDataFile = exported.hasAnyData
              ? renameRes.finalName
              : settings.lastDataBackupFile;

          // 4. Tag-only D72 + D85 tiered retention (suspended while dbSuspect or data-check issues)
          final pruningSuspended =
              settings.dbSuspect || (settings.lastDataCheckIssues ?? 0) > 0;
          final updatedBackupsList =
              await fileExchange.listFiles(folder, 'Backups');
          final toDelete = BackupRetention.selectFilesToDelete(
            entries: updatedBackupsList,
            deviceTag: deviceTag,
            protectedDataBackupFile: protectedDataFile,
            pruningSuspended: pruningSuspended,
          );
          for (final fileName in toDelete) {
            await fileExchange.delete(folder, 'Backups', fileName);
          }

          // 5. Persist backedUpRevision + lastBackupAt (+ lastDataBackupFile) ONLY after verified backup
          final finishEpoch = Clock.nowUtcEpoch();
          await settingsRepository.updateBackupMetadata(
            backedUpRevision: exported.dataRevision,
            lastBackupAt: finishEpoch,
            clearLastBackupError: true,
            lastDataBackupFile: exported.hasAnyData ? renameRes.finalName : null,
          );

          // 6. Best-effort WAL truncate after successful backup (D89)
          await db.runWalCheckpointTruncate();

          if (postNotifications) {
            await _postBackupSavedNotification(nowUtc);
          }

          return FolderBackupResult(
            fileName: renameRes.finalName,
            copiedPhotos: copiedPhotos,
            backedUpRevision: exported.dataRevision,
            usedRenameFallback: renameRes.usedFallback,
            isEncrypted: isEncrypted,
          );
        } finally {
          await readBackUnwrapped?.dispose();
          for (final tf in [plainStageFile, encStageFile, readBackFile]) {
            if (await tf.exists()) {
              try {
                await tf.delete();
              } on Object {
                // Best-effort stage cleanup.
              }
            }
          }
        }
      } catch (e) {
        await settingsRepository.updateBackupMetadata(
          lastBackupError: e.toString(),
        );
        if (postNotifications) {
          await _postBackupFailedNotification(e.toString());
        }
        rethrow;
      }
    } finally {
      _isRunning = false;
    }
  }

  /// Exports plain data-only JSON (`moneylending-data-yyyyMMdd-HHmmss.json`) without photos.
  /// Intentionally plain by design with UI warning (D83); NEVER sets `lastBackupAt` or `backedUpRevision`.
  Future<String?> exportDataOnlyJson({required bool isWindowsPlatform}) async {
    if (_isRunning) {
      throw StateError('A backup or restore operation is already in progress');
    }
    _isRunning = true;
    try {
      final nowUtc = Clock.nowUtc();
      final suggestedName = 'moneylending-data-${backupStamp(nowUtc)}.json';
      final tempRoot = tempDirectoryProvider != null
          ? await tempDirectoryProvider!()
          : await getTemporaryDirectory();
      final exportsDir =
          Directory(p.join(tempRoot.path, TempShareFolders.exports));
      if (!await exportsDir.exists()) {
        await exportsDir.create(recursive: true);
      }
      final tempFile = File(p.join(exportsDir.path, suggestedName));
      try {
        await BackupStreamWriter.writeSnapshotToFile(
          db: db,
          destJsonFile: tempFile,
          exportedAtUtc: nowUtc,
        );
        if (isWindowsPlatform) {
          return await fileExchange.saveAs(
            bytes: await tempFile.readAsBytes(),
            suggestedFileName: suggestedName,
            title: AppText.actionExportDataOnly,
          );
        }
        await fileExchange.shareFile(
          tempFile.path,
          AppText.actionExportDataOnly,
        );
        return null;
      } finally {
        try {
          if (await tempFile.exists()) {
            await tempFile.delete();
          }
        } on Object {
          // Best-effort export temp cleanup.
        }
      }
    } finally {
      _isRunning = false;
    }
  }

  /// Runs a guarded exclusive operation (blocks automatic backup while active).
  Future<T> runExclusive<T>(Future<T> Function() action) async {
    if (_isRunning) {
      throw StateError('A backup or restore operation is already in progress');
    }
    _isRunning = true;
    try {
      return await action();
    } finally {
      _isRunning = false;
    }
  }

  String _resolveNonCollidingName(Set<String> existingNames, String baseName) {
    if (!existingNames.contains(baseName)) return baseName;
    final dotIdx = baseName.lastIndexOf('.');
    final stem = dotIdx > 0 ? baseName.substring(0, dotIdx) : baseName;
    final ext = dotIdx > 0 ? baseName.substring(dotIdx) : '';
    var counter = 2;
    while (true) {
      final candidate = '$stem-$counter$ext';
      if (!existingNames.contains(candidate)) return candidate;
      counter++;
    }
  }
}
