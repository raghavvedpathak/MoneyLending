import 'dart:async';

import 'package:flutter/widgets.dart';

/// Delegate callbacks representing the startup steps (Step 1, D49).
/// Keeps every startup phase explicit so tests verify the exact call order.
class BootstrapCallbacks {
  final Future<void> Function() openDatabaseAndMigrate;
  final Future<void> Function() handleInterruptedRestore;
  final Future<void> Function() cleanTempFiles;
  final Future<void> Function() sweepOrphans;
  final Future<void> Function()? initializeAlarmManager; // Android only
  final Future<void> Function()? recoverLostCameraPhoto; // Android only (Step 6.2)
  final FutureOr<void> Function() runApp;
  final Future<void> Function() postFirstFrameBackgroundJobs;

  const BootstrapCallbacks({
    required this.openDatabaseAndMigrate,
    required this.handleInterruptedRestore,
    required this.cleanTempFiles,
    required this.sweepOrphans,
    this.initializeAlarmManager,
    this.recoverLostCameraPhoto,
    required this.runApp,
    required this.postFirstFrameBackgroundJobs,
  });
}

/// Centralized startup sequence (D49).
///
/// Strict execution order:
/// (1) Open database and run migrations (Step 2).
/// (2) Finish or discard an interrupted restore (`restore.pending`, Step 10).
/// (3) Delete temporary share files in `pdfs/` and `exports/` (Step 9),
///     then run `sweepOrphans()` (Step 4) — never while `restore.pending` exists.
/// (4) On Android, await `AndroidAlarmManager.initialize()` once (Step 11)
///     and recover lost camera capture if any (Step 6.2).
/// (5) `runApp` (lock screen first when app lock is enabled).
/// (6) After the first frame: create notification channels, schedule the
///     next 10:00 check (Step 11), and start the launch automatic backup (Step 10).
Future<void> bootstrap(BootstrapCallbacks callbacks) async {
  // Step 1: Open database and run migrations
  await callbacks.openDatabaseAndMigrate();

  // Step 2: Finish or discard any interrupted restore
  await callbacks.handleInterruptedRestore();

  // Step 3: Clean temp share files, then sweep orphaned photos
  await callbacks.cleanTempFiles();
  await callbacks.sweepOrphans();

  // Step 4: Android-only startup hooks
  if (callbacks.initializeAlarmManager != null) {
    await callbacks.initializeAlarmManager!();
  }
  if (callbacks.recoverLostCameraPhoto != null) {
    await callbacks.recoverLostCameraPhoto!();
  }

  // Step 5: Mount UI (lock screen first if locked)
  await callbacks.runApp();

  // Step 6: Post-first-frame background jobs
  WidgetsBinding.instance.addPostFrameCallback((_) {
    unawaited(
      callbacks.postFirstFrameBackgroundJobs().catchError((Object error, StackTrace stack) {
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: error,
            stack: stack,
            library: 'bootstrap',
            context: ErrorDescription('during post-first-frame background jobs'),
          ),
        );
      }),
    );
  });
}
