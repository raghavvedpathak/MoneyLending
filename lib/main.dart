import 'dart:io' show Platform;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/material.dart';

import 'app/app_launchers.dart';
import 'app/bootstrap.dart';
import 'app/platform_services.dart';
import 'app/router.dart';
import 'core/data/backup/backup_restore_service.dart';
import 'core/data/providers/repository_providers.dart';
import 'core/pdf/temp_share_cleanup.dart';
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
      // Step 4: Android-only startup hooks (alarm init wired in Step 11)
      initializeAlarmManager: null,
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
                  .runAutoBackupOnBackground();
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
      // Step 6: Post-first-frame background jobs
      // (Notification channels + 10:00 scheduling added here in Step 11)
      postFirstFrameBackgroundJobs: () async {
        await container.read(backupCoordinatorProvider).runAutoBackupOnLaunch();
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
  bool? _lastAppliedSecureFlag;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      ref.read(appLockControllerProvider.notifier).recordBackgrounded();
      ref.read(backupCoordinatorProvider).runAutoBackupOnBackground();
    } else if (state == AppLifecycleState.resumed) {
      ref.read(appLockControllerProvider.notifier).checkInactivityTimeout();
    }
  }

  @override
  void dispose() {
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
