import 'package:flutter/widgets.dart';

/// Delegate callbacks representing the startup steps (§1.7, R65-3, D49).
/// Allows testing the exact startup sequence with mocks/fakes.
class BootstrapCallbacks {
  final Future<void> Function() openDatabaseAndMigrate;
  final Future<void> Function() handleInterruptedRestore;
  final Future<void> Function() cleanTempFilesAndSweepOrphans;
  final Future<void> Function()? initializeAlarmManager; // Android only
  final Future<void> Function()? recoverLostCameraPhoto; // Android only (Step 6.2)
  final void Function() runApp;
  final Future<void> Function() postFirstFrameBackgroundJobs;

  const BootstrapCallbacks({
    required this.openDatabaseAndMigrate,
    required this.handleInterruptedRestore,
    required this.cleanTempFilesAndSweepOrphans,
    this.initializeAlarmManager,
    this.recoverLostCameraPhoto,
    required this.runApp,
    required this.postFirstFrameBackgroundJobs,
  });
}

/// §1.7 Startup sequence (R65-3, D49).
///
/// Holds the strict, non-negotiable startup order:
/// (1) open the database and run the migrations (Step 2);
/// (2) finish or discard an interrupted restore (restore.pending, Step 10);
/// (3) delete the temporary share files in pdfs/ and exports/ (Step 9),
///     then run sweepOrphans() (Step 4), which never runs while restore.pending exists;
/// (4) on Android, await AndroidAlarmManager.initialize() once (Step 11);
/// (5) runApp, with the lock screen first when the app lock is on;
/// (6) after the first frame, in the background: create the notification channels,
///     schedule the next 10:00 check (Step 11) and start the launch automatic backup (Step 10).
///
/// Steps 1 to 3 finish before any screen reads a photo or a record.
Future<void> bootstrap(BootstrapCallbacks callbacks) async {
  // Step 1: Open database and migrate
  await callbacks.openDatabaseAndMigrate();

  // Step 2: Handle interrupted restore
  await callbacks.handleInterruptedRestore();

  // Step 3: Cleanup temporary files and sweep orphans (guaranteed after restore check)
  await callbacks.cleanTempFilesAndSweepOrphans();

  // Step 4: Platform alarm manager and lost camera recovery on Android
  if (callbacks.initializeAlarmManager != null) {
    await callbacks.initializeAlarmManager!();
  }
  if (callbacks.recoverLostCameraPhoto != null) {
    await callbacks.recoverLostCameraPhoto!();
  }

  // Step 5: Render UI (lock screen first if locked)
  callbacks.runApp();

  // Step 6: Post-first-frame background jobs
  WidgetsBinding.instance.addPostFrameCallback((_) {
    callbacks.postFirstFrameBackgroundJobs();
  });
}
