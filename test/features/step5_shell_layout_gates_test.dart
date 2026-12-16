import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:money_lending/app/router.dart';
import 'package:money_lending/core/clock/clock.dart';
import 'package:money_lending/core/data/database/database.dart' show AppDatabase;
import 'package:money_lending/core/data/providers/repository_providers.dart';
import 'package:money_lending/core/domain/date_only.dart';
import 'package:money_lending/core/domain/record_draft.dart';
import 'package:money_lending/core/domain/record_type.dart';
import 'package:money_lending/core/domain/risk.dart';
import 'package:money_lending/core/engine/ledger_engine.dart';
import 'package:money_lending/core/navigation/app_route.dart';
import 'package:money_lending/core/platform/platform_interfaces.dart';
import 'package:money_lending/core/platform/platform_providers.dart';
import 'package:money_lending/core/ui/app_text.dart';
import 'package:money_lending/core/ui/app_ui.dart';
import 'package:money_lending/features/borrowers/ui/add_edit_borrower_dialog.dart';
import 'package:path/path.dart' as p;

class _TestPhotoPicker implements PhotoPickerService {
  @override
  bool get canTakePhoto => false;

  @override
  Future<Uint8List?> pickPhoto() async => null;

  @override
  Future<Uint8List?> takePhoto() async => null;

  @override
  Future<Uint8List?> retrieveLostPhoto() async => null;
}

Future<void> _pumpUntilSettled(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
  await tester.pumpAndSettle();
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late AppDatabase db;
  late Directory tempDir;

  setUp(() async {
    Clock.reset();
    Clock.setTestDateTime(DateTime(2026, 9, 20, 10, 0, 0));
    tempDir = await Directory.systemTemp.createTemp('ml_s5_layout_');
    db = AppDatabase.inMemory();
  });

  tearDown(() async {
    await db.close();
    Clock.reset();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  Future<(ProviderContainer, GoRouter)> pumpApp(
    WidgetTester tester, {
    String initialLocation = '/dashboard',
    EdgeInsets systemPadding = EdgeInsets.zero,
    EdgeInsets viewInsets = EdgeInsets.zero,
  }) async {
    final container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWith((ref) => db),
        imagesRootPathProvider
            .overrideWithValue(p.join(tempDir.path, 'images')),
        photoPickerServiceProvider.overrideWithValue(_TestPhotoPicker()),
      ],
    );

    final router = createAppRouter(initialLocation: initialLocation);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: Builder(
          builder: (context) {
            final baseMedia = MediaQuery.of(context);
            return MediaQuery(
              data: baseMedia.copyWith(
                padding: systemPadding,
                viewPadding: systemPadding,
                viewInsets: viewInsets,
              ),
              child: MaterialApp.router(
                theme: AppTheme.lightTheme,
                routerConfig: router,
                builder: (innerCtx, child) {
                  final m = MediaQuery.of(innerCtx);
                  return MediaQuery(
                    data: m.copyWith(
                      padding: systemPadding,
                      viewPadding: systemPadding,
                      viewInsets: viewInsets,
                    ),
                    child: child ?? const SizedBox.shrink(),
                  );
                },
              ),
            );
          },
        ),
      ),
    );
    await _pumpUntilSettled(tester);
    return (container, router);
  }

  Future<void> cleanupApp(
    WidgetTester tester,
    ProviderContainer container,
    GoRouter router,
  ) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 400));
    container.dispose();
    router.dispose();
    await tester.pump(const Duration(milliseconds: 50));
  }

  group('§Step 5 Shell, Navigation, Two-Pane & Responsive Gates', () {
    test('windowClassForWidth boundary values + cardGridColumnCount formula', () {
      expect(windowClassForWidth(599.9), WindowClass.compact);
      expect(windowClassForWidth(600.0), WindowClass.medium);
      expect(windowClassForWidth(839.9), WindowClass.medium);
      expect(windowClassForWidth(840.0), WindowClass.expanded);
      expect(windowClassForWidth(1199.9), WindowClass.expanded);
      expect(windowClassForWidth(1200.0), WindowClass.large);

      // Summary card column counts = floor(width / 320), clamped to [1, 3]
      expect(cardGridColumnCount(200), equals(1));
      expect(cardGridColumnCount(360), equals(1));
      expect(cardGridColumnCount(639), equals(1));
      expect(cardGridColumnCount(640), equals(2));
      expect(cardGridColumnCount(959), equals(2));
      expect(cardGridColumnCount(960), equals(3));
      expect(cardGridColumnCount(1920), equals(3));
    });

    test('No emoji in AppText strings or messageTable (§Step 5 Wording Gate)', () {
      final allStrings = <String>[
        ...AppText.messageTable,
        AppText.dashboardRateManagementTitle,
        AppText.dashboardCollectionsTitle,
        AppText.dashboardBorrowersTitle,
        AppText.dashboardLendersTitle,
        AppText.dashboardBorrowersSubtitle,
        AppText.dashboardLendersSubtitle,
        AppText.dashboardNetInterestLabel,
        AppText.emptyItemCategories,
        AppText.addFirstRatePrompt,
        AppText.formatRiskSummary(3, const Money(50000)),
        AppText.formatRateMissingChip('Gold'),
        AppText.formatStaleRatesBanner(const DateOnly(2026, 9, 1)),
        AppText.formatOverdueBanner(1),
        AppText.formatOverdueBanner(3),
      ];

      for (final s in allStrings) {
        for (final rune in s.runes) {
          final isEmoji = rune == 0xFE0F ||
              (rune >= 0x2600 && rune <= 0x26FF) ||
              (rune >= 0x1F300 && rune <= 0x1FAFF);
          expect(
            isEmoji,
            isFalse,
            reason: 'Disallowed emoji code point U+${rune.toRadixString(16)} in "$s"',
          );
        }
      }
    });

    testWidgets(
      '8-size matrix x2 text scale across Dashboard, Ledger and Borrowers: zero overflow, right nav & panes',
      (tester) async {
        // Seed sample borrower, rate, and record so every screen renders real content
        final seedContainer = ProviderContainer(
          overrides: [
            appDatabaseProvider.overrideWith((_) => db),
            imagesRootPathProvider
                .overrideWithValue(p.join(tempDir.path, 'images')),
          ],
        );
        final borrowerRepo = seedContainer.read(borrowerRepositoryProvider);
        final rateRepo = seedContainer.read(itemRateRepositoryProvider);
        final recordRepo = seedContainer.read(recordRepositoryProvider);
        final b = await borrowerRepo.insertBorrowerWithSequence(
          name: 'Rajeshwari Devi',
          phone: '9876543210',
        );
        await rateRepo.upsertRate(
          const ItemRate(
            id: '',
            itemCategory: 'Gold',
            ratePerUnit: Money(600000),
            effectiveDate: DateOnly(2026, 9, 10),
            updatedAt: 0,
          ),
        );
        await recordRepo.insertRecordWithSequence(
          RecordDraft(
            type: RecordType.borrower,
            borrowerId: b.id,
            startDate: const DateOnly(2026, 1, 1),
            principalAmount: const Money(1000000),
            interestRate: 200,
          ),
          const [],
        );
        seedContainer.dispose();

        const sizes = <Size>[
          Size(360, 800),
          Size(412, 915),
          Size(600, 960),
          Size(800, 1280),
          Size(1280, 800),
          Size(911, 512),
          Size(1920, 1080),
          Size(800, 480),
        ];

        final originalOnError = FlutterError.onError;
        final capturedErrors = <String>[];
        FlutterError.onError = (details) {
          capturedErrors.add(details.exceptionAsString());
        };

        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final (container, router) = await pumpApp(tester);

        try {
          for (final size in sizes) {
            tester.view.physicalSize = size;
            tester.view.devicePixelRatio = 1.0;

            for (final textScale in const [1.0, 2.0]) {
              tester.platformDispatcher.textScaleFactorTestValue = textScale;

              for (final route in const ['/dashboard', '/ledger', '/borrowers']) {
                final beforeErrCount = capturedErrors.length;
                router.go(route);
                await _pumpUntilSettled(tester);

                if (capturedErrors.length > beforeErrCount) {
                  final newErrs =
                      capturedErrors.sublist(beforeErrCount).join(' | ');
                  capturedErrors[beforeErrCount] =
                      '[$size scale=$textScale route=$route] $newErrs';
                }

                final wc = windowClassForWidth(size.width);
                if (wc.isCompact) {
                  expect(find.byType(NavigationBar), findsOneWidget);
                  expect(find.byType(NavigationRail), findsNothing);
                  expect(find.byType(NavigationSidebar), findsNothing);
                } else if (wc.isExtendedRail) {
                  expect(find.byType(NavigationBar), findsNothing);
                  expect(find.byType(NavigationSidebar), findsOneWidget);
                } else {
                  expect(find.byType(NavigationBar), findsNothing);
                  expect(find.byType(NavigationRail), findsOneWidget);
                }

                if (route == '/ledger' || route == '/borrowers') {
                  if (wc.isTwoPane) {
                    expect(find.text(AppText.selectARecord), findsOneWidget);
                    expect(find.byType(AdaptiveListDetail), findsOneWidget);
                  } else {
                    expect(find.text(AppText.selectARecord), findsNothing);
                  }
                }
              }
            }
          }
        } finally {
          FlutterError.onError = originalOnError;
          await cleanupApp(tester, container, router);
        }

        expect(
          capturedErrors,
          isEmpty,
          reason: 'Overflow/layout errors:\n${capturedErrors.join('\n')}',
        );
      },
    );

    testWidgets(
      'Simulated system insets (top 48, bottom 34, left cutout 40) & keyboard keeps focused field visible',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        // First verify simulated system insets (cutouts) keep content clear
        final (c1, r1) = await pumpApp(
          tester,
          initialLocation: '/ledger',
          systemPadding: const EdgeInsets.fromLTRB(40, 48, 0, 34),
        );
        try {
          final searchBoxRect =
              tester.getRect(find.byKey(const Key('ledger_search_field')));
          expect(searchBoxRect.left, greaterThanOrEqualTo(40));
          expect(searchBoxRect.top, greaterThanOrEqualTo(48));
        } finally {
          await cleanupApp(tester, c1, r1);
        }

        // Now verify keyboard viewInsets push focused field inside dialog above keyboard
        final (c2, r2) = await pumpApp(
          tester,
          initialLocation: '/borrowers',
          viewInsets: const EdgeInsets.only(bottom: 300),
        );
        try {
          await tester.tap(find.byKey(const Key('borrowers_new_btn')));
          await _pumpUntilSettled(tester);

          await tester.tap(find.byKey(const Key('borrower_address_field')));
          await _pumpUntilSettled(tester);

          final addressRect =
              tester.getRect(find.byKey(const Key('borrower_address_field')));
          expect(addressRect.bottom, lessThanOrEqualTo(915 - 300));
          expect(find.byType(AddEditBorrowerDialog), findsOneWidget);
        } finally {
          await cleanupApp(tester, c2, r2);
        }
      },
    );

    testWidgets(
      'Two-pane selection, shrink/grow resize, Back stack, and external alert push at >= 840 dp',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final container = ProviderContainer(
          overrides: [
            appDatabaseProvider.overrideWith((ref) => db),
            imagesRootPathProvider
                .overrideWithValue(p.join(tempDir.path, 'images')),
            photoPickerServiceProvider.overrideWithValue(_TestPhotoPicker()),
          ],
        );
        final router = createAppRouter(initialLocation: '/ledger');

        try {

        final b = await container
            .read(borrowerRepositoryProvider)
            .insertBorrowerWithSequence(name: 'Two Pane Borrower');
        await container.read(itemRateRepositoryProvider).upsertRate(
              const ItemRate(
                id: '',
                itemCategory: 'Gold',
                ratePerUnit: Money(100000), // drop risk so alert card shows on Dashboard
                effectiveDate: DateOnly(2026, 9, 20),
                updatedAt: 0,
              ),
            );
        final rec = await container
            .read(recordRepositoryProvider)
            .insertRecordWithSequence(
              RecordDraft(
                type: RecordType.borrower,
                borrowerId: b.id,
                startDate: const DateOnly(2026, 1, 1),
                principalAmount: const Money(500000),
                interestRate: 200,
              ),
              const [
                ItemDraft(
                  name: 'Ring',
                  itemCategory: 'Gold',
                  weightMg: 2000,
                  purityBp: 9160,
                  rate: Money(100000),
                  itemValue: Money(183200),
                  lendPercentageBp: 7500,
                  lendableAmount: Money(137400),
                ),
              ],
            );

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp.router(
              theme: AppTheme.lightTheme,
              routerConfig: router,
            ),
          ),
        );
        await _pumpUntilSettled(tester);

        // 1. At 1280 >= 840 dp with nothing selected: right pane reads "Select a record"
        expect(find.text(AppText.selectARecord), findsOneWidget);

        // 2. Selecting ledger row updates route to /ledger/{recordId} and shows detail on right
        await tester.tap(find.byKey(ValueKey('ledger_row_${rec.id}')));
        await _pumpUntilSettled(tester);
        expect(
          router.routerDelegate.currentConfiguration.uri.path,
          equals('/ledger/${rec.id}'),
        );
        expect(find.text('Record: ${rec.id}'), findsOneWidget);

        // 2b. Pressing Esc clears two-pane selection back to /ledger
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await _pumpUntilSettled(tester);
        expect(
          router.routerDelegate.currentConfiguration.uri.path,
          equals('/ledger'),
        );
        expect(find.text(AppText.selectARecord), findsOneWidget);

        // Re-select row before shrink/grow resize checks
        await tester.tap(find.byKey(ValueKey('ledger_row_${rec.id}')));
        await _pumpUntilSettled(tester);
        expect(
          router.routerDelegate.currentConfiguration.uri.path,
          equals('/ledger/${rec.id}'),
        );

        // 3. Shrink below 840 dp -> detail stays open full screen over list, and Back returns to list
        tester.view.physicalSize = const Size(500, 800);
        await _pumpUntilSettled(tester);
        expect(find.text('Record: ${rec.id}'), findsOneWidget);
        expect(find.text('Record Detail'), findsOneWidget);

        // 4. Grow back >= 840 dp -> pushed detail is gone, right pane shows record again
        tester.view.physicalSize = const Size(1280, 800);
        await _pumpUntilSettled(tester);
        expect(find.text('Record Detail'), findsNothing);
        expect(find.text('Record: ${rec.id}'), findsOneWidget);
        expect(
          router.routerDelegate.currentConfiguration.uri.path,
          equals('/ledger/${rec.id}'),
        );

        // Verify Shrink + Back actually pops to /ledger
        tester.view.physicalSize = const Size(500, 800);
        await _pumpUntilSettled(tester);
        await tester.tap(find.byType(AppBackButton));
        await _pumpUntilSettled(tester);
        expect(
          router.routerDelegate.currentConfiguration.uri.path,
          equals('/ledger'),
        );
        expect(find.text('Record Detail'), findsNothing);

        // 5. Opening ItemRates via Manage button from Dashboard and Back returns to Dashboard;
        //    pushing RecordDetailRoute externally at >= 840 dp opens full screen (never two-pane!) and Back returns to Dashboard
        tester.view.physicalSize = const Size(1280, 800);
        router.go('/dashboard');
        await _pumpUntilSettled(tester);

        await tester.tap(find.byKey(const Key('dash_manage_rates_btn')));
        await _pumpUntilSettled(tester);
        expect(find.text(AppText.itemRatesScreenTitle), findsOneWidget);
        await tester.tap(find.byType(AppBackButton));
        await _pumpUntilSettled(tester);
        expect(
          router.routerDelegate.currentConfiguration.uri.path,
          equals('/dashboard'),
        );

        unawaited(router.push(AppRoute.recordDetail(rec.id).path));
        await _pumpUntilSettled(tester);
        expect(find.text('Record Detail'), findsOneWidget);
        expect(find.byType(NavigationRail), findsNothing); // full screen!
        expect(find.byType(NavigationSidebar), findsNothing);

        await tester.tap(find.byType(AppBackButton));
        await _pumpUntilSettled(tester);
        expect(
          router.routerDelegate.currentConfiguration.uri.path,
          equals('/dashboard'),
        );
        } finally {
          await cleanupApp(tester, container, router);
        }
      },
    );

    testWidgets('Route segment test: segment=lenders opens Lenders; missing/unknown opens Borrowers',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final (container, router) = await pumpApp(
        tester,
        initialLocation: AppRoute.borrowersLendersSegment.path,
      );
      try {
        expect(find.byKey(const Key('lender_search_field')), findsOneWidget);
        expect(find.byKey(const Key('borrower_search_field')), findsNothing);

        router.go('/borrowers');
        await _pumpUntilSettled(tester);
        expect(find.byKey(const Key('borrower_search_field')), findsOneWidget);

        router.go('/borrowers?segment=unknown');
        await _pumpUntilSettled(tester);
        expect(find.byKey(const Key('borrower_search_field')), findsOneWidget);
      } finally {
        await cleanupApp(tester, container, router);
      }
    });
  });
}
