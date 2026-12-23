import 'dart:async';
import 'dart:io' show Directory, File, Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app_launchers.dart';
import 'app/bootstrap.dart';
import 'app/platform_services.dart';
import 'app/router.dart';
import 'core/clock/clock.dart';
import 'core/data/backup/backup_restore_service.dart';
import 'core/data/database/database.dart';
import 'core/data/providers/repository_providers.dart';
import 'core/domain/data_check.dart';
import 'core/domain/date_only.dart';
import 'core/domain/exceptions.dart';
import 'core/navigation/app_route.dart';
import 'core/pdf/temp_share_cleanup.dart';
import 'core/platform/platform_interfaces.dart';
import 'core/platform/platform_providers.dart';
import 'core/security/app_lock_controller.dart';
import 'core/ui/app_text.dart';
import 'core/ui/app_ui.dart';
import 'platform/windows/windows_close_backup_hook.dart';

bool _thirdPartyLicensesRegistered = false;

/// Registers SQLCipher and OpenSSL license notices required by Step 10 / Step 12 (D71).
void _registerThirdPartyLicenses() {
  if (_thirdPartyLicensesRegistered) return;
  _thirdPartyLicensesRegistered = true;

  LicenseRegistry.addLicense(() async* {
    yield const LicenseEntryWithLineBreaks(
      ['SQLCipher'],
      'Copyright (c) 2008-2025, ZETETIC LLC\n'
      'All rights reserved.\n\n'
      'Redistribution and use in source and binary forms, with or without '
      'modification, are permitted provided that the following conditions are met:\n'
      '* Redistributions of source code must retain the above copyright notice, '
      'this list of conditions and the following disclaimer.\n'
      '* Redistributions in binary form must reproduce the above copyright notice, '
      'this list of conditions and the following disclaimer in the documentation '
      'and/or other materials provided with the distribution.\n'
      '* Neither the name of the ZETETIC LLC nor the names of its contributors '
      'may be used to endorse or promote products derived from this software '
      'without specific prior written permission.\n\n'
      'THIS SOFTWARE IS PROVIDED BY ZETETIC LLC "AS IS" AND ANY EXPRESS OR '
      'IMPLIED WARRANTIES ARE DISCLAIMED.',
    );
    yield const LicenseEntryWithLineBreaks(
      ['OpenSSL'],
      'This product includes software developed by the OpenSSL Project for use '
      'in the OpenSSL Toolkit (https://www.openssl.org/).\n\n'
      'Licensed under the Apache License, Version 2.0 (the "License"); '
      'you may not use this file except in compliance with the License.\n'
      'You may obtain a copy of the License at '
      'https://www.openssl.org/licenses/LICENSE-2.0\n\n'
      'Unless required by applicable law or agreed to in writing, software '
      'distributed under the License is distributed on an "AS IS" BASIS, '
      'WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.',
    );
  });
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  _registerThirdPartyLicenses();
  ensureAppLaunchersRegistered();
  await _launchApp();
}

/// Runs startup bootstrap, catching unreadable/unencrypted DB failures before
/// `sweepOrphans()` runs and mounting [AppUnreadableDatabaseScreen] (Step 2, D71).
Future<void> _launchApp() async {
  final imagesRootPath = await resolveAppImagesDirectory();

  final container = ProviderContainer(
    overrides: [
      imagesRootPathProvider.overrideWithValue(imagesRootPath),
    ],
  );

  try {
    await bootstrap(
      BootstrapCallbacks(
        // Step 1: Open database, run PRAGMA quick_check, migrations, and PRAGMA optimize (D89)
        openDatabaseAndMigrate: () async {
          final db = container.read(appDatabaseProvider);
          await db.customSelect('SELECT 1').get();
          final ok = await db.runQuickCheck();
          if (!ok) {
            await db.setDbSuspect(true);
          }
          await db.runOptimize();
        },
        // Step 2: Finish or discard interrupted restore BEFORE any cleanup or UI read
        handleInterruptedRestore: () async {
          await BackupRestoreService.recoverPendingRestoreIfAny(
            container.read(appDatabaseProvider),
            imagesRootPath: imagesRootPath,
          );
        },
        // Step 3a: Clean temporary share directories (pdfs/ and exports/)
        cleanTempFiles: () async {
          try {
            await cleanupTempShareDirectories();
          } on Object {
            // Non-fatal in headless environments lacking temp path plugin.
          }
        },
        // Step 3b: Sweep orphaned photo files (guaranteed after restore recovery)
        sweepOrphans: () async {
          await container.read(photoStoreProvider).sweepOrphans();
        },
        // Step 4: Android-only startup hooks
        initializeAlarmManager: Platform.isAndroid
            ? () => container.read(alertServiceProvider).initializeAlarmManager()
            : null,
        recoverLostCameraPhoto: Platform.isAndroid
            ? () async {
                final picker = container.read(photoPickerServiceProvider);
                await recoverLostCameraPhoto(
                  picker: picker,
                  container: container,
                );
              }
            : null,
        // Step 5: Prepare lock state, desktop close hook, and mount UI
        runApp: () async {
          await container
              .read(appLockControllerProvider.notifier)
              .initializeOnStartup();

          if (Platform.isWindows) {
            final hook = WindowsCloseBackupHook(
              onBeforeCloseBackup: () async {
                await container
                    .read(backupCoordinatorProvider)
                    .runAutoBackupOnWindowsClose();
              },
              onWindowFocused: () async {
                await container
                    .read(alertServiceProvider)
                    .checkAndShowPendingAlerts();
              },
            );
            await hook.attach();
          }

          runApp(
            UncontrolledProviderScope(
              key: ObjectKey(container),
              container: container,
              child: const MoneyLendingApp(),
            ),
          );
        },
        // Step 6: Post-first-frame background jobs (Step 11 channels, scheduling, D64/D66 backup)
        postFirstFrameBackgroundJobs: () async {
          final notifService = container.read(notificationServiceProvider);
          await notifService.ensureChannels();

          final initialRoute = await notifService.getInitialRoutePayload();
          if (initialRoute != null && initialRoute.isNotEmpty) {
            final navContext = rootNavigatorKey.currentContext;
            if (navContext != null && navContext.mounted) {
              GoRouter.of(navContext).go(initialRoute);
            }
          }

          final alertService = container.read(alertServiceProvider);
          await alertService.scheduleDailyTenAmAlert();
          if (Platform.isWindows) {
            await alertService.checkAndShowPendingAlerts();
          }

          if (Platform.isAndroid &&
              await alertService.shouldPromptExactAlarmSettings()) {
            final dialogCtx = rootNavigatorKey.currentContext;
            if (dialogCtx != null && dialogCtx.mounted) {
              final openSettings = await showAppDialog<bool>(
                context: dialogCtx,
                builder: (ctx) => AppDialog.alert(
                  title: const Text(AppText.exactAlarmDialogTitle),
                  description: const Text(AppText.exactAlarmDialogMessage),
                  actions: [
                    AppButton.ghost(
                      onPressed: () => closeAppModal<bool>(ctx, false),
                      child: const Text(AppText.actionCancel),
                    ),
                    AppButton(
                      onPressed: () => closeAppModal<bool>(ctx, true),
                      child: const Text(AppText.exactAlarmOpenSettings),
                    ),
                  ],
                ),
              );
              if (openSettings == true) {
                await alertService.openExactAlarmSettings();
              }
            }
          }

          final coordinator = container.read(backupCoordinatorProvider);
          await coordinator.ensureDefaultBackupFolderOnStartup();
          await coordinator.runAutoBackupOnLaunch();

          await _runMonthlyMaintenance(container);
          await _maybeShowFirstRunPinPrompt(container);
        },
      ),
    );
  } on DatabaseUnreadableException {
    await _showUnreadableDatabaseScreen(container, imagesRootPath);
  } on DatabaseCipherMissingException {
    await _showUnreadableDatabaseScreen(container, imagesRootPath);
  }
}

/// D90 + D105 monthly idle maintenance: runs read-only DataCheck once per month
/// and immediately triggers `auditRepository.purgeOldEntries(...)` when due.
Future<void> _runMonthlyMaintenance(ProviderContainer container) async {
  try {
    final settings =
        await container.read(settingsRepositoryProvider).getSettingsOnce();
    final today = Clock.today();
    final nowMs = Clock.nowUtcEpoch();
    final currentYm =
        '${today.year.toString().padLeft(4, '0')}-${today.month.toString().padLeft(2, '0')}';

    bool isCurrentMonth(int? epochMs) {
      if (epochMs == null) return false;
      final d = DateOnly.fromDateTime(
        DateTime.fromMillisecondsSinceEpoch(epochMs, isUtc: true).toLocal(),
      );
      return d.year == today.year && d.month == today.month;
    }

    DataCheckResult? checkResult;
    if (!isCurrentMonth(settings.lastDataCheckAt)) {
      checkResult =
          await container.read(dataCheckServiceProvider).runCheck(today: today);
    }

    if (settings.auditRetentionMonths > 0 &&
        settings.lastAuditPurgeMonth != currentYm) {
      final hasBrokenChain = checkResult?.hasBrokenAuditChain ?? false;
      await container.read(auditRepositoryProvider).purgeOldEntries(
            retentionMonths: settings.auditRetentionMonths,
            today: today,
            nowUtcEpoch: nowMs,
            hasBrokenAuditChain: hasBrokenChain,
          );
    }
  } on Object {
    // Non-fatal in headless tests or early exit.
  }
}

Future<void> _maybeShowFirstRunPinPrompt(ProviderContainer container) async {
  try {
    final settings =
        await container.read(settingsRepositoryProvider).getSettingsOnce();
    if (settings.appLockEnabled || settings.lockPromptDismissed) return;

    final prefs = await SharedPreferences.getInstance();
    const shownKey = 'first_run_pin_prompt_shown';
    if (prefs.getBool(shownKey) ?? false) return;
    await prefs.setBool(shownKey, true);

    final dialogCtx = rootNavigatorKey.currentContext;
    if (dialogCtx == null || !dialogCtx.mounted) return;
    final goSetPin = await showAppDialog<bool>(
      context: dialogCtx,
      builder: (ctx) => AppDialog.alert(
        title: const Text(AppText.appLockFirstRunTitle),
        description: const Text(AppText.appLockFirstRunMessage),
        actions: [
          AppButton.ghost(
            onPressed: () => closeAppModal<bool>(ctx, false),
            child: const Text(AppText.actionNotNow),
          ),
          AppButton(
            onPressed: () => closeAppModal<bool>(ctx, true),
            child: const Text(AppText.actionSetPin),
          ),
        ],
      ),
    );
    if (goSetPin == true) {
      final navCtx = rootNavigatorKey.currentContext;
      if (navCtx != null && navCtx.mounted) {
        GoRouter.of(navCtx).go(AppRoute.settings.path);
      }
    }
  } on Object {
    // Non-fatal in headless tests or before navigator mounts.
  }
}

Future<void> _showUnreadableDatabaseScreen(
  ProviderContainer failedContainer,
  String imagesRootPath,
) async {
  // Close any partial DB handle before disposing container (important for Windows file locks).
  try {
    await failedContainer.read(appDatabaseProvider).close();
  } on Object {
    // Ignore if DB never finished opening.
  }
  failedContainer.dispose();

  runApp(
    MaterialApp(
      title: AppText.appName,
      theme: AppTheme.lightTheme,
      debugShowCheckedModeBanner: false,
      home: AppUnreadableDatabaseScreen(
        onTryAgain: _launchApp,
        onResetApp: () async {
          await _resetCorruptLocalStorageOnly(imagesRootPath);
          await _launchApp();
        },
      ),
    ),
  );
}

/// Deletes ONLY app-private local database files, `db.key` + PIN secure-storage keys,
/// and local `images/` / `images.prev/` / `images.new/` / `safety/` / `restore.pending`.
/// NEVER touches `Documents/MoneyLending` (Step 2, D66, D71).
Future<void> _resetCorruptLocalStorageOnly(String imagesRootPath) async {
  try {
    const keyStore = SecureStorageDatabaseKeyStore();
    await keyStore.deleteKey();
    await keyStore.deleteBackupMasterKey();
  } on MissingPluginException {
    // Ignore in headless environments without secure storage plugin.
  } on PlatformException {
    // Best-effort key cleanup.
  }

  final pinFactory = PlatformServiceRegistry.pinSecureStorageFactory;
  if (pinFactory != null) {
    final pinStore = pinFactory();
    await pinStore.delete(PinStorageKeys.pinHash);
    await pinStore.delete(PinStorageKeys.failedAttempts);
    await pinStore.delete(PinStorageKeys.lockoutUntilUtcMs);
  }

  final supportDir = await getApplicationSupportDirectory();
  for (final suffix in const ['', '-wal', '-shm']) {
    final dbFile = File(p.join(supportDir.path, 'moneylending.sqlite$suffix'));
    if (await dbFile.exists()) {
      await dbFile.delete();
    }
  }

  final pendingFile = File(p.join(supportDir.path, 'restore.pending'));
  if (await pendingFile.exists()) {
    await pendingFile.delete();
  }

  for (final dirPath in <String>[
    imagesRootPath,
    p.join(supportDir.path, 'images.prev'),
    p.join(supportDir.path, 'images.new'),
    p.join(supportDir.path, 'safety'),
  ]) {
    final dir = Directory(dirPath);
    if (await dir.exists()) {
      await dir.delete(recursive: true);
    }
  }
}

class MoneyLendingApp extends ConsumerStatefulWidget {
  const MoneyLendingApp({super.key});

  @override
  ConsumerState<MoneyLendingApp> createState() => _MoneyLendingAppState();
}

class _MoneyLendingAppState extends ConsumerState<MoneyLendingApp>
    with WidgetsBindingObserver {
  late final router = createAppRouter();
  late final NotificationService _notificationService;
  bool? _lastAppliedSecureFlag;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _notificationService = ref.read(notificationServiceProvider);
    _notificationService.setRoutePayloadHandler((payload) {
      if (mounted && payload.isNotEmpty) {
        router.go(payload);
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      ref.read(appLockControllerProvider.notifier).recordBackgrounded();
      unawaited(ref.read(backupCoordinatorProvider).runAutoBackupOnBackground());
      unawaited(
        Future<void>(() async {
          final db = ref.read(appDatabaseProvider);
          await db.runOptimize();
          await db.runWalCheckpointTruncate();
        }),
      );
    } else if (state == AppLifecycleState.resumed) {
      ref.read(appLockControllerProvider.notifier).checkInactivityTimeout();
      unawaited(ref.read(alertServiceProvider).onAppResumed());
    }
  }

  @override
  void dispose() {
    _notificationService.setRoutePayloadHandler(null);
    WidgetsBinding.instance.removeObserver(this);
    router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settingsEnabled = ref.watch(
      appSettingsProvider.select((v) => v.asData?.value.appLockEnabled ?? false),
    );
    final lockEnabled = ref.watch(
      appLockControllerProvider.select((s) => s.enabled),
    );
    final shouldSecure = kReleaseMode || settingsEnabled || lockEnabled;
    if (_lastAppliedSecureFlag != shouldSecure) {
      _lastAppliedSecureFlag = shouldSecure;
      ref
          .read(screenSecurityServiceProvider)
          .setSecureScreenEnabled(shouldSecure);
    }

    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) =>
          ref.read(appLockControllerProvider.notifier).recordUserActivity(),
      child: MaterialApp.router(
        title: AppText.appName,
        theme: AppTheme.lightTheme,
        routerConfig: router,
        debugShowCheckedModeBanner: false,
        builder: (context, child) {
          return AppLockGate(
            child: child ?? const SizedBox.shrink(),
          );
        },
      ),
    );
  }
}
