import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/material.dart';
import 'package:shadcn_ui/shadcn_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_lending/app/app_launchers.dart';
import 'package:money_lending/app/bootstrap.dart';
import 'package:money_lending/core/clock/clock.dart';
import 'package:money_lending/core/data/database/database.dart' show AppDatabase;
import 'package:money_lending/core/data/providers/repository_providers.dart';
import 'package:money_lending/core/ui/app_ui.dart';
import 'package:money_lending/core/ui/ui_state.dart';
import 'package:money_lending/features/dashboard/ui/dashboard_screen.dart';
import 'package:money_lending/features/reports/providers/reports_provider.dart';
import 'package:money_lending/features/reports/ui/reports_screen.dart';
import 'package:money_lending/main.dart' show MoneyLendingApp;

void main() {
  group('§1.7 / Step 1 Bootstrap startup sequence (R65-3, D49)', () {
    test('Executes startup sequence in strict, non-negotiable order', () async {
      final callSequence = <String>[];

      final callbacks = BootstrapCallbacks(
        openDatabaseAndMigrate: () async {
          callSequence.add('openDatabaseAndMigrate');
        },
        handleInterruptedRestore: () async {
          callSequence.add('handleInterruptedRestore');
        },
        cleanTempFilesAndSweepOrphans: () async {
          callSequence.add('cleanTempFilesAndSweepOrphans');
        },
        initializeAlarmManager: () async {
          callSequence.add('initializeAlarmManager');
        },
        runApp: () {
          callSequence.add('runApp');
        },
        postFirstFrameBackgroundJobs: () async {
          callSequence.add('postFirstFrameBackgroundJobs');
        },
      );

      TestWidgetsFlutterBinding.ensureInitialized();

      await bootstrap(callbacks);

      // Verify synchronous sequence prior to post-frame callback
      expect(callSequence, [
        'openDatabaseAndMigrate',
        'handleInterruptedRestore',
        'cleanTempFilesAndSweepOrphans',
        'initializeAlarmManager',
        'runApp',
      ]);

      // Trigger post-frame callback
      WidgetsBinding.instance.handleBeginFrame(Duration.zero);
      WidgetsBinding.instance.handleDrawFrame();

      expect(callSequence, [
        'openDatabaseAndMigrate',
        'handleInterruptedRestore',
        'cleanTempFilesAndSweepOrphans',
        'initializeAlarmManager',
        'runApp',
        'postFirstFrameBackgroundJobs',
      ]);
    });

    test('cleanTempFilesAndSweepOrphans guarantees sweepOrphans runs AFTER restore check', () async {
      bool restoreCheckCompleted = false;
      bool sweepOrphansExecuted = false;

      final callbacks = BootstrapCallbacks(
        openDatabaseAndMigrate: () async {},
        handleInterruptedRestore: () async {
          restoreCheckCompleted = true;
        },
        cleanTempFilesAndSweepOrphans: () async {
          expect(restoreCheckCompleted, isTrue,
              reason: 'sweepOrphans must NEVER run before handleInterruptedRestore completes');
          sweepOrphansExecuted = true;
        },
        runApp: () {},
        postFirstFrameBackgroundJobs: () async {},
      );

      TestWidgetsFlutterBinding.ensureInitialized();

      await bootstrap(callbacks);
      expect(sweepOrphansExecuted, isTrue);
    });
  });

  group('Startup & UiError Overflow Regression Gates', () {
    testWidgets('MoneyLendingApp renders Dashboard with imagesRootPathProvider override and no RenderFlex overflow', (tester) async {
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      Clock.reset();
      Clock.setTestDateTime(DateTime(2026, 9, 20, 10, 0, 0));
      final db = AppDatabase.inMemory();
      ensureAppLaunchersRegistered();
      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWith((ref) => db),
          imagesRootPathProvider.overrideWithValue('.'),
        ],
      );

      tester.view.physicalSize = const Size(1024, 577);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      try {
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const MoneyLendingApp(),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        await tester.pumpAndSettle();

        expect(find.byType(DashboardScreen), findsOneWidget);
        expect(find.textContaining('UnimplementedError'), findsNothing);
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 400));
        container.dispose();
        await tester.pump(const Duration(milliseconds: 50));
        Clock.reset();
      }
    });

    testWidgets('DashboardScreen and ReportsScreen UiError states scroll smoothly without RenderFlex overflow on massive stacktraces', (tester) async {
      final hugeError = List.filled(400, 'Massive stacktrace line for overflow guard').join('\n');
      final container = ProviderContainer(
        overrides: [
          allActiveRecordsProvider.overrideWith((ref) => Stream.value(const [])),
          borrowersProvider.overrideWith((ref) => Stream.error(hugeError)),
          currentRatesProvider.overrideWith((ref) => Stream.value(const [])),
          reportsDataProvider.overrideWithValue(UiError(hugeError)),
        ],
      );

      tester.view.physicalSize = const Size(926, 577);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      try {
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: ShadApp(
              theme: AppTheme.lightTheme,
              materialThemeBuilder: AppTheme.buildMaterialTheme,
              home: const DashboardScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.textContaining('Massive stacktrace line'), findsOneWidget);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: ShadApp(
              theme: AppTheme.lightTheme,
              materialThemeBuilder: AppTheme.buildMaterialTheme,
              home: const ReportsScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.textContaining('Massive stacktrace line'), findsOneWidget);
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 400));
        container.dispose();
        await tester.pump(const Duration(milliseconds: 50));
      }
    });
  });
}
