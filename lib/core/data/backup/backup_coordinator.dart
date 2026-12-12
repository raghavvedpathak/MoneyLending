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
import 'backup_restore_service.dart';
import 'backup_serializer.dart';

/// Top-level `compute()` payload for off-thread JSON serialization (§Step 10).
class _EncodeBackupJob {
  final DatabaseBackupSnapshot snapshot;
  final DateTime exportedAtUtc;

  const _EncodeBackupJob({
    required this.snapshot,
    required this.exportedAtUtc,
  });
}

String _encodeSnapshotInIsolate(_EncodeBackupJob job) {
  return BackupSerializer.encodeSnapshot(
    job.snapshot,
    exportedAtUtc: job.exportedAtUtc,
  );
}

/// Evaluates whether the in-app backup reminder banner must be shown
/// (Dashboard + Settings, §Step 10):
/// - no backup folder set
/// - lastBackupError set
/// - dataRevision > backedUpRevision AND (lastBackupAt null OR older than 3 days)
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

  const FolderBackupResult({
    required this.fileName,
    required this.copiedPhotos,
    required this.backedUpRevision,
    required this.usedRenameFallback,
  });
}

/// One keepAlive [BackupCoordinator] serializing ALL backup, restore, import,
/// and clear-all-data operations so concurrent runs never overlap (R63-7, R612-6, R614-5).
///
/// Uses [FileExchangeService] strictly for ALL backup folder paths (zero `dart:io`
/// on backup folders) and zero `double` keywords.
class BackupCoordinator {
  static const int maxRetainedBackups = 7;
  static const int launchMinCooldownMs = 10 * 60 * 1000; // 10 minutes
  static const int backgroundMinCooldownMs = 60 * 1000; // 60 seconds

  final AppDatabase db;
  final SettingsRepository settingsRepository;
  final FileExchangeService fileExchange;
  final PhotoStore photoStore;
  final BackupRestoreService restoreService;
  final NotificationService? notificationService;
  final Future<Directory> Function()? tempDirectoryProvider;

  bool _isRunning = false;

  BackupCoordinator({
    required this.db,
    required this.settingsRepository,
    required this.fileExchange,
    required this.photoStore,
    required this.restoreService,
    this.notificationService,
    this.tempDirectoryProvider,
  });

  bool get isBusy => _isRunning;

  /// Prompts folder picker, rejects folders inside app data (D38), persists
  /// selection into `settings.backupFolder`, and ensures D64 layout immediately.
  /// Returns the selected ref or `null` if cancelled.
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
    return picked;
  }

  /// Ensures the fixed `Documents\MoneyLending` backup folder and sub-folders exist
  /// automatically on Windows at startup without prompting (D64).
  /// On Android, `resolveDefaultBackupFolder()` returns `null` (user grants once via SAF).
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

  /// Validates and saves an explicit [BackupFolderRef] (e.g. from settings or test).
  Future<void> setBackupFolder(BackupFolderRef folder) async {
    if (await fileExchange.isInsideAppData(folder)) {
      throw const BackupFolderException();
    }
    await settingsRepository.updateDeviceLocalSettings(
      backupFolder: encodeBackupFolderRef(folder),
    );
  }

  /// Launch automatic backup trigger (10-minute rule, D66 empty-DB skip, R614-5). Never throws.
  Future<FolderBackupResult?> runAutoBackupOnLaunch() async {
    return _runAutoBackup(trigger: engine.AutoBackupTrigger.launch);
  }

  /// App-going-to-background (`hidden` / `paused`) trigger
  /// (ignores 10-minute launch rule; applies 60-second anti-churn guard, D66, R612-6).
  Future<FolderBackupResult?> runAutoBackupOnBackground() async {
    return _runAutoBackup(trigger: engine.AutoBackupTrigger.background);
  }

  /// Windows window-close automatic backup trigger (D42, D66). Never throws.
  Future<FolderBackupResult?> runAutoBackupOnWindowsClose() async {
    return _runAutoBackup(trigger: engine.AutoBackupTrigger.windowsClose);
  }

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
      // Never block or fail backup lifecycle if OS notifications are unavailable.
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
      // Never block or fail backup lifecycle if OS notifications are unavailable.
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
      );
      if (!shouldRun) {
        return null;
      }

      return await runFolderBackup(postNotifications: true);
    } on Object {
      // Errors are stored on settings.lastBackupError inside runFolderBackup;
      // automatic backup failure NEVER blocks or crashes the app (R63-7).
      return null;
    }
  }

  /// Runs one full backup to the configured backup folder:
  /// (1) ensure D64 layout (`Backups/`, `Photos/borrowers/`, `Photos/ornaments/`) & clean `.part`;
  /// (2) read dataRevision + full snapshot in ONE read transaction;
  /// (3) copy missing photos 1 file at a time into `Photos/<type>/`;
  /// (4) encode JSON in compute(), write `.part` in `Backups/`, read back & parse, rename to final
  ///     non-colliding `backup-yyyyMMdd-HHmmss.json` (UTC, D69);
  /// (5) prune to newest 7 backups while preserving `lastDataBackupFile` (D66) and never deleting photos;
  /// (6) set `backedUpRevision` + `lastBackupAt` + optional `lastDataBackupFile` and clear `lastBackupError`.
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

        // Delete any leftover .part files from an interrupted earlier run
        for (final sub in const ['Backups', '']) {
          final existing = await fileExchange.listFiles(folder, sub);
          for (final entry in existing) {
            if (entry.name.endsWith('.part')) {
              await fileExchange.delete(folder, sub, entry.name);
            }
          }
        }

        // Single read transaction matching snapshot + dataRevision
        final snapshot = await BackupRestoreService.readFullSnapshot(db);

        if (testAfterSnapshotHook != null) {
          await testAfterSnapshotHook();
        }

        // 1. Copy missing photos one file at a time via FileExchangeService (D64: Photos/)
        int copiedPhotos = 0;
        final existingBySubdir = <String, Set<String>>{};
        for (final photoRef in snapshot.referencedPhotos()) {
          final subfolder = 'Photos/${photoRef.folder.dirName}';
          final existingNames = existingBySubdir[subfolder] ??= {
            for (final f in await fileExchange.listFiles(folder, subfolder))
              f.name,
          };
          final fileName = SavedPhoto.fileNameOf(photoRef.relativePath);
          if (existingNames.contains(fileName)) continue;

          final srcPath = photoStore.resolveFullPath(photoRef.relativePath);
          if (!File(srcPath).existsSync()) continue;

          await fileExchange.copyFromAppFile(
            folder,
            subfolder,
            fileName,
            srcPath,
          );
          existingNames.add(fileName);
          copiedPhotos++;
        }

        // 2. Encode JSON off UI thread in compute() using UTC timestamp (D69)
        final nowUtc = Clock.nowUtc();
        final jsonText = await compute(
          _encodeSnapshotInIsolate,
          _EncodeBackupJob(
            snapshot: snapshot,
            exportedAtUtc: nowUtc,
          ),
        );
        final jsonBytes = Uint8List.fromList(utf8.encode(jsonText));

        final stamp = backupStamp(nowUtc);
        final targetFinalBase = 'backup-$stamp.json';
        final existingBackupsAfter = {
          for (final f in await fileExchange.listFiles(folder, 'Backups'))
            f.name,
        };
        final nonCollidingFinal = _resolveNonCollidingName(
          existingBackupsAfter,
          targetFinalBase,
        );
        final partBase = '$nonCollidingFinal.part';

        final writtenPartName = await fileExchange.writeBytes(
          folder,
          'Backups',
          partBase,
          jsonBytes,
        );

        // Read back .part & verify valid JSON before renaming (R63-7)
        try {
          final readBackBytes =
              await fileExchange.readBytes(folder, 'Backups', writtenPartName);
          final parsed = jsonDecode(utf8.decode(readBackBytes));
          if (parsed is! Map ||
              parsed['backupVersion'] != BackupSerializer.currentVersion) {
            throw const FormatException(
              'Backup verification failed on .part read-back',
            );
          }
        } catch (e) {
          try {
            await fileExchange.delete(folder, 'Backups', writtenPartName);
          } on Object {
            // Ignore secondary cleanup failure.
          }
          rethrow;
        }

        final renameRes = await fileExchange.rename(
          folder,
          'Backups',
          writtenPartName,
          nonCollidingFinal,
        );

        final snapshotHasData = snapshot.borrowers.isNotEmpty ||
            snapshot.lenders.isNotEmpty ||
            snapshot.records.isNotEmpty;
        final protectedDataFile =
            snapshotHasData ? renameRes.finalName : settings.lastDataBackupFile;

        // 3. Keep newest 7 backup files + protected lastDataBackupFile (D66); photos are NEVER deleted
        final updatedBackupsList =
            await fileExchange.listFiles(folder, 'Backups');
        final sortedBackups = sortBackupEntriesNewestFirst(updatedBackupsList);
        for (int i = maxRetainedBackups; i < sortedBackups.length; i++) {
          final candidate = sortedBackups[i].fileName;
          if (protectedDataFile != null && candidate == protectedDataFile) {
            continue;
          }
          await fileExchange.delete(folder, 'Backups', candidate);
        }

        // 4. Persist backedUpRevision + lastBackupAt (+ lastDataBackupFile when non-empty) ONLY after verified backup
        final finishEpoch = Clock.nowUtcEpoch();
        await settingsRepository.updateBackupMetadata(
          backedUpRevision: snapshot.dataRevision,
          lastBackupAt: finishEpoch,
          clearLastBackupError: true,
          lastDataBackupFile: snapshotHasData ? renameRes.finalName : null,
        );

        if (postNotifications) {
          await _postBackupSavedNotification(nowUtc);
        }

        return FolderBackupResult(
          fileName: renameRes.finalName,
          copiedPhotos: copiedPhotos,
          backedUpRevision: snapshot.dataRevision,
          usedRenameFallback: renameRes.usedFallback,
        );
      } catch (e) {
        // Persist failure text on lastBackupError without raising dataRevision or changing backedUpRevision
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

  /// Exports data-only JSON (`moneylending-data-yyyyMMdd-HHmmss.json`) without photos.
  ///
  /// NEVER modifies `settings.lastBackupAt` or `settings.backedUpRevision` (R63-8).
  Future<String?> exportDataOnlyJson({required bool isWindowsPlatform}) async {
    if (_isRunning) {
      throw StateError('A backup or restore operation is already in progress');
    }
    _isRunning = true;
    try {
      final nowUtc = Clock.nowUtc();
      final snapshot = await BackupRestoreService.readFullSnapshot(db);
      final jsonText = await compute(
        _encodeSnapshotInIsolate,
        _EncodeBackupJob(
          snapshot: snapshot,
          exportedAtUtc: nowUtc,
        ),
      );
      final bytes = Uint8List.fromList(utf8.encode(jsonText));
      final suggestedName = 'moneylending-data-${backupStamp(nowUtc)}.json';

      if (isWindowsPlatform) {
        return await fileExchange.saveAs(
          bytes: bytes,
          suggestedFileName: suggestedName,
          title: AppText.actionExportDataOnly,
        );
      }

      final tempRoot = tempDirectoryProvider != null
          ? await tempDirectoryProvider!()
          : await getTemporaryDirectory();
      final exportsDir =
          Directory(p.join(tempRoot.path, TempShareFolders.exports));
      if (!await exportsDir.exists()) {
        await exportsDir.create(recursive: true);
      }
      final tempFile = File(p.join(exportsDir.path, suggestedName));
      await tempFile.writeAsBytes(bytes, flush: true);
      try {
        await fileExchange.shareFile(
          tempFile.path,
          AppText.actionExportDataOnly,
        );
      } finally {
        try {
          if (await tempFile.exists()) {
            await tempFile.delete();
          }
        } on Object {
          // Ignore temp file deletion errors.
        }
      }
      return null;
    } finally {
      _isRunning = false;
    }
  }

  /// Runs a guarded restore operation (blocks automatic backup while active).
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
    int counter = 2;
    while (true) {
      final candidate = '$stem-$counter$ext';
      if (!existingNames.contains(candidate)) return candidate;
      counter++;
    }
  }
}
