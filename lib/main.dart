import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import 'app/app_launchers.dart';
import 'app/platform_services.dart';
import 'app/router.dart';
import 'core/data/backup/backup_restore_service.dart';
import 'core/data/providers/repository_providers.dart';
import 'core/pdf/temp_share_cleanup.dart';
import 'core/platform/platform_providers.dart';
import 'core/security/app_lock_controller.dart';
import 'core/ui/app_lock_gate.dart';
import 'core/ui/app_ui.dart';
import 'platform/windows/windows_close_backup_hook.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  ensureAppLaunchersRegistered();
  final imagesRootPath = await resolveAppImagesDirectory();
  try {
    await cleanupTempShareDirectories();
  } catch (_) {
    // Non-fatal in headless environments lacking temp path plugin.
  }
  final container = ProviderContainer(
    overrides: [
      imagesRootPathProvider.overrideWithValue(imagesRootPath),
    ],
  );

  // Crash recovery runs BEFORE sweepOrphans() and before any UI reads photos (R63-4).
  await BackupRestoreService.recoverPendingRestoreIfAny(
    container.read(appDatabaseProvider),
    imagesRootPath: imagesRootPath,
  );

  await container.read(photoStoreProvider).sweepOrphans();
  await container.read(appLockControllerProvider.notifier).initializeOnStartup();

  final picker = container.read(photoPickerServiceProvider);
  await recoverLostCameraPhoto(
    picker: picker,
    container: container,
  );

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
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(backupCoordinatorProvider).runAutoBackupOnLaunch();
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
      child: AppShortcuts(
        child: ShadApp.router(
          title: 'Money Lending',
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: ThemeMode.light,
          materialThemeBuilder: AppTheme.buildMaterialTheme,
          routerConfig: router,
          debugShowCheckedModeBanner: false,
          builder: (context, child) {
            return AppLockGate(
              child: child ?? const SizedBox.shrink(),
            );
          },
        ),
      ),
    );
  }
}
