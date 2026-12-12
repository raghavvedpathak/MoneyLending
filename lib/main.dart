import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'app/app_launchers.dart';
import 'app/bootstrap.dart';
import 'app/platform_services.dart';
import 'app/router.dart';
import 'core/data/backup/backup_restore_service.dart';
import 'core/data/providers/repository_providers.dart';
import 'core/pdf/temp_share_cleanup.dart';
import 'core/platform/platform_interfaces.dart';
import 'core/platform/platform_providers.dart';
import 'core/security/app_lock_controller.dart';
import 'core/ui/app_text.dart';
import 'core/ui/app_ui.dart';
import 'platform/windows/windows_close_backup_hook.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  ensureAppLaunchersRegistered();
  final imagesRootPath = await resolveAppImagesDirectory();

  final container = ProviderContainer(
    overrides: [
      imagesRootPathProvider.overrideWithValue(imagesRootPath),
    ],
  );

  await bootstrap(
    BootstrapCallbacks(
      // Step 1: Open database and run migrations
      openDatabaseAndMigrate: () async {
        final db = container.read(appDatabaseProvider);
        await db.customSelect('SELECT 1').get();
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
              await container.read(alertServiceProvider).checkAndShowPendingAlerts();
            },
          );
          await hook.attach();
        }

        runApp(
          UncontrolledProviderScope(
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
      },
    ),
  );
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
      ref.read(backupCoordinatorProvider).runAutoBackupOnBackground();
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
    final settings = ref.watch(appSettingsProvider).asData?.value;
    final lockState = ref.watch(appLockControllerProvider);
    final shouldSecure =
        (settings?.appLockEnabled ?? false) || lockState.enabled;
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
