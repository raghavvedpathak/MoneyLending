import 'dart:io';

import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:image/image.dart' as img;
import 'package:money_lending/app/router.dart';
import 'package:money_lending/core/clock/clock.dart';
import 'package:money_lending/core/clock/today_provider.dart';
import 'package:money_lending/core/data/database/database.dart'
    show AppDatabase, ItemRatesCompanion;
import 'package:money_lending/core/data/providers/repository_providers.dart';
import 'package:money_lending/core/domain/advance.dart';
import 'package:money_lending/core/domain/date_only.dart';
import 'package:money_lending/core/domain/enums.dart';
import 'package:money_lending/core/domain/money.dart';
import 'package:money_lending/core/domain/record_draft.dart';
import 'package:money_lending/core/domain/record_type.dart';
import 'package:money_lending/core/domain/risk.dart';
import 'package:money_lending/core/engine/ledger_engine.dart';
import 'package:money_lending/core/navigation/app_route.dart';
import 'package:money_lending/core/platform/platform_interfaces.dart';
import 'package:money_lending/core/platform/platform_providers.dart';
import 'package:money_lending/core/security/app_lock_controller.dart';
import 'package:money_lending/core/ui/app_text.dart';
import 'package:money_lending/core/ui/app_ui.dart';
import 'package:path/path.dart' as p;

Uint8List _testPng({int r = 20, int g = 140, int b = 220}) {
  final image = img.Image(width: 240, height: 240);
  img.fill(image, color: img.ColorRgb8(r, g, b));
  return Uint8List.fromList(img.encodePng(image));
}

class _MutablePhotoPicker implements PhotoPickerService {
  bool allowCamera = false;
  Uint8List? nextPickBytes;
  Uint8List? nextCameraBytes;

  _MutablePhotoPicker();

  @override
  bool get canTakePhoto => allowCamera;

  @override
  Future<Uint8List?> pickPhoto() async => nextPickBytes;

  @override
  Future<Uint8List?> takePhoto() async => nextCameraBytes;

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
  late _MutablePhotoPicker fakePicker;

  setUp(() async {
    Clock.reset();
    Clock.setTestDateTime(DateTime(2026, 9, 20, 10, 0, 0));
    tempDir = await Directory.systemTemp.createTemp('ml_s5_screens_');
    db = AppDatabase.inMemory();
    fakePicker = _MutablePhotoPicker();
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
    Size size = const Size(1280, 800),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWith((ref) => db),
        imagesRootPathProvider
            .overrideWithValue(p.join(tempDir.path, 'images')),
        photoPickerServiceProvider.overrideWithValue(fakePicker),
      ],
    );

    final router = createAppRouter(initialLocation: initialLocation);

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
    return (container, router);
  }

  Future<void> cleanupApp(
    WidgetTester tester,
    ProviderContainer container,
    GoRouter router,
  ) async {
    PaintingBinding.instance.imageCache.clear();
    PaintingBinding.instance.imageCache.clearLiveImages();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 400));
    container.dispose();
    router.dispose();
    await tester.pump(const Duration(milliseconds: 50));
  }

  Future<void> pumpUntilThumbsCount(
    WidgetTester tester,
    int expectedCount, {
    Key? previousAvatarKey,
  }) async {
    final thumbsDir = Directory(p.join(tempDir.path, 'images', 'thumbs'));
    for (int i = 0; i < 160; i++) {
      await tester
          .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump(const Duration(milliseconds: 20));
      final filesReady = thumbsDir.existsSync() &&
          thumbsDir.listSync().whereType<File>().length >= expectedCount;
      final uiUpdated =
          find.byKey(const Key('borrower_photo_remove_btn')).evaluate().isNotEmpty &&
              (previousAvatarKey == null ||
                  find.byKey(previousAvatarKey).evaluate().isEmpty);
      if (filesReady && uiUpdated) {
        break;
      }
    }
    await tester.pumpAndSettle();
  }

  Future<void> pumpUntilDialogCloses(WidgetTester tester) async {
    for (int i = 0; i < 80; i++) {
      await tester
          .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 25)));
      await tester.pump(const Duration(milliseconds: 50));
      if (find.byKey(const Key('borrower_save_btn')).evaluate().isEmpty) {
        break;
      }
    }
    expect(find.byKey(const Key('borrower_save_btn')), findsNothing);
    await _pumpUntilSettled(tester);
  }

  group('§Step 5 Dashboard, Ledger, Borrowers & ItemRates Gates', () {
    testWidgets(
      'Dashboard figures match getDashboard(), empty side visible, settled drops out, net interest colors, FAB fixed-type sheet & midnight refresh',
      (tester) async {
        final (container, router) = await pumpApp(tester);
        try {
          // Initially empty -> both sides show Active records: 0 & ₹0.00; no D80 alert summary / no overdue banner
        expect(find.text('Active records: 0'), findsNWidgets(2));
        expect(find.text(AppText.allRecordsSafeToday), findsNothing);
        expect(find.byKey(const Key('dash_overdue_banner')), findsNothing);

        // Seed 1 borrower record + 1 lender record such that netInterest > 0
        final b = await container
            .read(borrowerRepositoryProvider)
            .insertBorrowerWithSequence(name: 'Dash B');
        final l = await container
            .read(lenderRepositoryProvider)
            .insertLenderWithSequence(
              lenderType: LenderType.individual,
              name: 'Dash L',
            );
        final bRec = await container
            .read(recordRepositoryProvider)
            .insertRecordWithSequence(
              RecordDraft(
                type: RecordType.borrower,
                borrowerId: b.id,
                startDate: const DateOnly(2026, 7, 20),
                principalAmount: const Money(100000), // ₹1,000 @ 3% = ₹60 over 2 mo
                interestRate: 300,
              ),
              const [],
            );
        await container.read(recordRepositoryProvider).insertRecordWithSequence(
              RecordDraft(
                type: RecordType.lender,
                lenderId: l.id,
                startDate: const DateOnly(2026, 7, 20),
                principalAmount: const Money(100000), // ₹1,000 @ 1% = ₹20 over 2 mo
                interestRate: 100,
              ),
              const [],
            );
        await _pumpUntilSettled(tester);

        // Net interest = ₹60 - ₹20 = ₹40.00 (green)
        final netText = tester
            .widget<Text>(find.byKey(const Key('dashboard_net_interest_value')));
        expect(netText.data, equals('₹40.00'));
        expect(netText.style?.color, equals(AppTokens.semanticGreen));

        // Settling borrower record removes it at once -> net interest becomes negative (-₹20.00, red)
        await container.read(recordRepositoryProvider).settleRecord(
              bRec.id,
              settledDate: const DateOnly(2026, 9, 20),
              loadedUpdatedAt: bRec.updatedAt,
            );
        await _pumpUntilSettled(tester);

        expect(find.text('Active records: 0'), findsOneWidget);
        expect(find.text('Active records: 1'), findsOneWidget);
        final netNegText = tester
            .widget<Text>(find.byKey(const Key('dashboard_net_interest_value')));
        expect(netNegText.data, equals('-₹20.00'));
        expect(netNegText.style?.color, equals(AppTokens.semanticRed));

        // Midnight rollover with fake Clock refreshes figures without restart
        Clock.setTestDateTime(DateTime(2026, 9, 21, 0, 1, 0)); // 2 mo + 1 day -> 2.5 mo => ₹25.00!
        container.read(todayProvider.notifier).refresh();
        await _pumpUntilSettled(tester);
        expect(
          tester
              .widget<Text>(
                  find.byKey(const Key('dashboard_net_interest_value')))
              .data,
          equals('-₹25.00'),
        );

        // FAB opens menu -> "Lend to a Borrower" / "Borrow from a Lender" -> sheet with fixed type
        await tester.tap(find.byKey(const Key('new_record_fab')));
        await _pumpUntilSettled(tester);
        expect(find.text(AppText.lendToBorrower), findsOneWidget);
        expect(find.text(AppText.borrowFromLender), findsOneWidget);

        await tester.tap(find.text(AppText.lendToBorrower));
        await _pumpUntilSettled(tester);
        expect(find.text('New Record — Lent to Borrower'), findsOneWidget);
        await tester.tap(find.text(AppText.actionCancel));
        await _pumpUntilSettled(tester);

        // Ctrl+N desktop shortcut opens New Record type chooser
        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyN);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await _pumpUntilSettled(tester);
        expect(find.text(AppText.lendToBorrower), findsOneWidget);
        expect(find.text(AppText.borrowFromLender), findsOneWidget);
        await tester.tapAt(const Offset(10, 10));
        await _pumpUntilSettled(tester);

        // Card taps navigate to Borrowers vs Lenders segments
        await tester.tap(find.byKey(const Key('dashboard_lenders_card')));
        await _pumpUntilSettled(tester);
        expect(
          router.routerDelegate.currentConfiguration.uri.toString(),
          equals('/borrowers?segment=lenders'),
        );

        router.go('/dashboard');
        await _pumpUntilSettled(tester);
        await tester.tap(find.byKey(const Key('dashboard_borrowers_card')));
        await _pumpUntilSettled(tester);
        expect(
          router.routerDelegate.currentConfiguration.uri.toString(),
          equals('/borrowers'),
        );
        } finally {
          await cleanupApp(tester, container, router);
        }
      },
    );

    testWidgets(
      'Dashboard Stale-rate banner (D99 scroll vs ItemRates), immediate overdue refresh (Rev 6.41), R67-5 styling & Overdue banner (D101)',
      (tester) async {
        final (container, router) = await pumpApp(tester);
        try {

        final b = await container
            .read(borrowerRepositoryProvider)
            .insertBorrowerWithSequence(name: 'Risky Customer');
        // Older rate from 10 Sep 2026 (high enough initially so NO drop, and snapshot > projected so safe!)
        await container.read(itemRateRepositoryProvider).upsertRate(
              const ItemRate(
                id: '',
                itemCategory: 'Gold',
                ratePerUnit: Money(1000000), // ₹10,000/g -> safe!
                effectiveDate: DateOnly(2026, 9, 10),
                updatedAt: 0,
              ),
            );
        final rec = await container
            .read(recordRepositoryProvider)
            .insertRecordWithSequence(
              RecordDraft(
                type: RecordType.borrower,
                borrowerId: b.id,
                startDate: const DateOnly(2026, 9, 1), // < 30 days ago -> not activity-overdue yet
                principalAmount: const Money(500000), // ₹5,000 -> totalDue ~ ₹5,100
                interestRate: 200,
              ),
              const [
                ItemDraft(
                  name: 'Chain',
                  itemCategory: 'Gold',
                  weightMg: 1000, // 1g * 100% * 10,000 = ₹10,000 live & snapshot -> safe initially
                  purityBp: 10000,
                  rate: Money(1000000),
                  itemValue: Money(1000000),
                  lendPercentageBp: 7500,
                  lendableAmount: Money(750000),
                ),
              ],
            );
        await tester.pump(const Duration(milliseconds: 350));
        await _pumpUntilSettled(tester);

        // Safe record: D80 removed Collection Alerts cards/Risk Summary; Stale-rate banner visible; NO Overdue banner!
        expect(find.byKey(ValueKey('alert_card_${rec.id}')), findsNothing);
        expect(find.text(AppText.allRecordsSafeToday), findsNothing);
        expect(find.text(AppText.dashboardCollectionsTitle), findsNothing);
        expect(
          find.text(
              AppText.formatStaleRatesBanner(const DateOnly(2026, 9, 10))),
          findsOneWidget,
        );
        expect(find.byKey(const Key('dash_overdue_banner')), findsNothing);

        // Tap Stale-rate banner -> scrolls cleanly to Rate Management Card
        await tester.tap(
          find.text(
              AppText.formatStaleRatesBanner(const DateOnly(2026, 9, 10))),
        );
        await _pumpUntilSettled(tester);

        // Dashboard has NO Add category row; shows ONLY the selected default category (Gold by default) + Manage button,
        // and updates dynamically when defaultItemCategory changes in Rate Management.
        expect(find.byKey(const Key('dash_add_category_btn')), findsNothing);
        expect(find.byKey(const Key('dash_add_category_name')), findsNothing);
        expect(find.byKey(const Key('dash_manage_rates_btn')), findsOneWidget);
        expect(find.byKey(const ValueKey('dash_rate_Gold')), findsOneWidget);
        expect(find.byKey(const ValueKey('dash_rate_Silver')), findsNothing);
        // Rate Management sits below the Borrowers/Lenders/Net summary cards.
        expect(
          tester.getTopLeft(find.byKey(const Key('dash_manage_rates_btn'))).dy,
          greaterThan(
            tester.getBottomLeft(find.byKey(const Key('dashboard_borrowers_card'))).dy,
          ),
        );

        await container
            .read(settingsRepositoryProvider)
            .setDefaultItemCategory('Silver');
        await _pumpUntilSettled(tester);
        expect(find.byKey(const ValueKey('dash_rate_Gold')), findsNothing);
        expect(find.byKey(const ValueKey('dash_rate_Silver')), findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('dash_rate_Silver')),
            matching: find.text(AppText.rateNotSet),
          ),
          findsOneWidget,
        );

        // D99: When only a non-default category (Gold) is stale while Silver is default,
        // tapping the stale-rate banner opens ItemRatesScreen.
        await tester.ensureVisible(
          find.text(
            AppText.formatStaleRatesBanner(const DateOnly(2026, 9, 10)),
          ),
        );
        await _pumpUntilSettled(tester);
        await tester.tap(
          find.text(
            AppText.formatStaleRatesBanner(const DateOnly(2026, 9, 10)),
          ),
        );
        await _pumpUntilSettled(tester);
        expect(find.text(AppText.itemRatesScreenTitle), findsOneWidget);
        await tester.tap(find.byType(AppBackButton));
        await _pumpUntilSettled(tester);
        expect(find.text(AppText.itemRatesScreenTitle), findsNothing);
        expect(
          router.routerDelegate.currentConfiguration.uri.path,
          equals('/dashboard'),
        );

        await container
            .read(settingsRepositoryProvider)
            .setDefaultItemCategory('Gold');
        await _pumpUntilSettled(tester);
        expect(find.byKey(const ValueKey('dash_rate_Gold')), findsOneWidget);
        expect(find.byKey(const ValueKey('dash_rate_Silver')), findsNothing);

        // Zero-rate & over-cap (> ₹1,00,000/g, D68) updates are rejected inline on Dashboard
        await tester.enterText(
            find.byKey(const Key('dash_rate_input_Gold')), '0');
        await tester.ensureVisible(find.byKey(const Key('dash_rate_update_Gold')));
        await tester.tap(find.byKey(const Key('dash_rate_update_Gold')));
        await _pumpUntilSettled(tester);
        expect(find.text(AppText.errorRateMustBePositive), findsOneWidget);

        await tester.enterText(
            find.byKey(const Key('dash_rate_input_Gold')), '100001');
        await tester.tap(find.byKey(const Key('dash_rate_update_Gold')));
        await _pumpUntilSettled(tester);
        expect(find.text(AppText.errorItemRateExceedsCap), findsOneWidget);

        // Update Gold rate to ₹4,000/g (< ₹5,100 totalDue -> triggers collateral breach overdue!)
        // Rev 6.41: No 300 ms delay — overdue banner refreshes immediately.
        await tester.enterText(
            find.byKey(const Key('dash_rate_input_Gold')), '4000');
        await tester.ensureVisible(find.byKey(const Key('dash_rate_update_Gold')));
        await tester.tap(find.byKey(const Key('dash_rate_update_Gold')));
        await _pumpUntilSettled(tester);
        expect(find.byKey(const Key('dash_overdue_banner')), findsOneWidget);

        // Overdue banner shows "1 overdue record · View Overdue report" and opens Overdue sub-tab + Back returns to Dashboard
        final overdueFinder =
            find.text('1 overdue record · View Overdue report');
        expect(overdueFinder, findsOneWidget);
        await tester.ensureVisible(overdueFinder);
        await _pumpUntilSettled(tester);
        await tester.tap(overdueFinder);
        await _pumpUntilSettled(tester);
        expect(
          router.routerDelegate.currentConfiguration.uri.path,
          equals('/reports/overdue'),
        );
        await tester.tap(find.byType(AppBackButton));
        await _pumpUntilSettled(tester);
        expect(
          router.routerDelegate.currentConfiguration.uri.path,
          equals('/dashboard'),
        );

        // Add 2 more records overdue under D101 (past end date / collateral breach) -> total 3 overdue!
        await container.read(recordRepositoryProvider).insertRecordWithSequence(
              RecordDraft(
                type: RecordType.borrower,
                borrowerId: b.id,
                startDate: const DateOnly(2026, 1, 1),
                endDate: const DateOnly(2026, 9, 10), // D101: past end date with unpaid due -> overdue
                principalAmount: const Money(100000),
                interestRate: 200,
              ),
              const [
                ItemDraft(
                  name: 'Silver Bar',
                  itemCategory: 'Platinum', // ₹3,500 * 100g -> safe collateral, overdue via past end date
                  weightMg: 100000,
                  purityBp: 10000,
                  rate: Money(350000),
                  itemValue: Money(35000000),
                  lendPercentageBp: 7500,
                  lendableAmount: Money(26250000),
                ),
              ],
            );
        // Add record with collateral breach on unrated category / past end date -> 3 total overdue
        await container.read(recordRepositoryProvider).insertRecordWithSequence(
              RecordDraft(
                type: RecordType.borrower,
                borrowerId: b.id,
                startDate: const DateOnly(2026, 2, 1),
                endDate: const DateOnly(2026, 9, 10),
                principalAmount: const Money(100000),
                interestRate: 200,
              ),
              const [
                ItemDraft(
                  name: 'Ring',
                  itemCategory: 'Diamond',
                  weightMg: 1000,
                  purityBp: 10000,
                  rate: Money(10000),
                  itemValue: Money(10000),
                  lendPercentageBp: 7500,
                  lendableAmount: Money(7500),
                ),
              ],
            );
        await _pumpUntilSettled(tester);
        expect(find.text('3 overdue records · View Overdue report'), findsOneWidget);
        } finally {
          await cleanupApp(tester, container, router);
        }

        // Overdue banner survives relaunch (fresh container + router on same seeded DB)
        final (relaunchContainer, relaunchRouter) = await pumpApp(tester);
        try {
          expect(find.text('3 overdue records · View Overdue report'), findsOneWidget);
        } finally {
          await cleanupApp(tester, relaunchContainer, relaunchRouter);
        }
      },
    );

    testWidgets(
      'Ledger filters, search, date formatting ("20 September 2026") & chronological-sequence sort',
      (tester) async {
        final (container, router) =
            await pumpApp(tester, initialLocation: '/ledger');
        try {

        final b = await container
            .read(borrowerRepositoryProvider)
            .insertBorrowerWithSequence(name: 'Ananya');
        final l = await container
            .read(lenderRepositoryProvider)
            .insertLenderWithSequence(
              lenderType: LenderType.institution,
              name: 'Bank Corp',
              institutionDetails: 'Main',
            );

        final r1 = await container.read(recordRepositoryProvider).insertRecordWithSequence(
              RecordDraft(
                type: RecordType.borrower,
                borrowerId: b.id,
                startDate: const DateOnly(2026, 9, 20),
                principalAmount: const Money(100000),
                interestRate: 200,
              ),
              const [],
            );
        final r2 = await container.read(recordRepositoryProvider).insertRecordWithSequence(
              RecordDraft(
                type: RecordType.borrower,
                borrowerId: b.id,
                startDate: const DateOnly(2026, 9, 20), // same date, higher sequence!
                principalAmount: const Money(200000),
                interestRate: 200,
              ),
              const [],
            );
        final r3 = await container.read(recordRepositoryProvider).insertRecordWithSequence(
              RecordDraft(
                type: RecordType.lender,
                lenderId: l.id,
                startDate: const DateOnly(2026, 8, 15),
                principalAmount: const Money(300000),
                interestRate: 150,
              ),
              const [],
            );
        await container.read(recordRepositoryProvider).settleRecord(
              r1.id,
              settledDate: const DateOnly(2026, 9, 20),
              loadedUpdatedAt: r1.updatedAt,
            );
        await _pumpUntilSettled(tester);

        // Date format check
        expect(find.text('20 September 2026'), findsWidgets);

        // Sort newest first: r2 (20 Sep, seq 2) before r1 (20 Sep, seq 1) before r3 (15 Aug)
        final r2Top = tester.getTopLeft(find.byKey(ValueKey('ledger_row_${r2.id}'))).dy;
        final r1Top = tester.getTopLeft(find.byKey(ValueKey('ledger_row_${r1.id}'))).dy;
        final r3Top = tester.getTopLeft(find.byKey(ValueKey('ledger_row_${r3.id}'))).dy;
        expect(r2Top, lessThan(r1Top));
        expect(r1Top, lessThan(r3Top));

        expect(find.text(AppText.filterAllTypes), findsNothing);
        expect(find.text(AppText.filterAllStatuses), findsNothing);

        // Filter Lenders
        await tester.tap(find.byKey(const Key('ledger_filter_lenders')));
        await _pumpUntilSettled(tester);
        expect(find.byKey(ValueKey('ledger_row_${r3.id}')), findsOneWidget);
        expect(find.byKey(ValueKey('ledger_row_${r2.id}')), findsNothing);

        // Toggle Lenders off -> all types + Settled
        await tester.tap(find.byKey(const Key('ledger_filter_lenders')));
        await tester.tap(find.byKey(const Key('ledger_filter_settled')));
        await _pumpUntilSettled(tester);
        expect(find.byKey(ValueKey('ledger_row_${r1.id}')), findsOneWidget);
        expect(find.byKey(ValueKey('ledger_row_${r2.id}')), findsNothing);

        // Toggle Settled off -> Search by party name across all statuses
        await tester.tap(find.byKey(const Key('ledger_filter_settled')));
        await tester.enterText(
            find.byKey(const Key('ledger_search_field')), 'Bank Corp');
        await _pumpUntilSettled(tester);
        expect(find.byKey(ValueKey('ledger_row_${r3.id}')), findsOneWidget);
        expect(find.byKey(ValueKey('ledger_row_${r2.id}')), findsNothing);
        } finally {
          await cleanupApp(tester, container, router);
        }
      },
    );

    testWidgets(
      'Borrowers CUST ID + blank rejection + Photo create/thumb/detail/replace/remove + Android vs Windows actions',
      (tester) async {
        final (container, router) =
            await pumpApp(tester, initialLocation: '/borrowers');
        final photoStore = container.read(photoStoreProvider);
        try {

        // 1. Open "+ New", verify Windows shows ONLY Choose from storage (no Take photo)
        await tester.tap(find.byKey(const Key('borrowers_new_btn')));
        await _pumpUntilSettled(tester);
        expect(find.byKey(const Key('borrower_photo_take_btn')), findsNothing);
        expect(
            find.byKey(const Key('borrower_photo_choose_btn')), findsOneWidget);

        // Empty name rejected & nothing saved
        await tester.tap(find.byKey(const Key('borrower_save_btn')));
        await _pumpUntilSettled(tester);
        expect(find.text('Name cannot be blank'), findsOneWidget);
        expect(
          await container.read(borrowerRepositoryProvider).getAllBorrowersOnce(),
          isEmpty,
        );

        // Pick photo on create and save
        fakePicker.nextPickBytes = _testPng(r: 255, g: 0, b: 0);
        await tester.tap(find.byKey(const Key('borrower_photo_choose_btn')));
        await pumpUntilThumbsCount(tester, 1);
        await tester.enterText(
            find.byKey(const Key('borrower_name_field')), 'Kiran Rao');
        await tester.tap(find.byKey(const Key('borrower_save_btn')));
        await pumpUntilDialogCloses(tester);

        final created = (await container
                .read(borrowerRepositoryProvider)
                .getAllBorrowersOnce())
            .single;
        expect(created.displayId, equals('CUST26-27-01'));
        expect(created.photoFile, isNotNull);

        // List row shows 256px thumbnail; tap row shows full photo in detail header!
        expect(
          find.byKey(ValueKey('borrower_thumb_${created.id}')),
          findsOneWidget,
        );
        final firstPhotoPath = created.photoFile!;
        expect(File(photoStore.resolveThumbPath(firstPhotoPath)).existsSync(), isTrue);
        expect(File(photoStore.resolveFullPath(firstPhotoPath)).existsSync(), isTrue);

        await tester.tap(find.byKey(ValueKey('borrower_row_${created.id}')));
        await _pumpUntilSettled(tester);
        expect(
          find.byKey(ValueKey('borrower_detail_photo_${created.id}')),
          findsOneWidget,
        );

        // 2. Edit -> Replace photo (simulate Android so Take photo also appears!)
        fakePicker.allowCamera = true;
        fakePicker.nextCameraBytes = _testPng(r: 0, g: 200, b: 0);
        await tester.tap(find.byKey(ValueKey('borrower_detail_edit_${created.id}')));
        await _pumpUntilSettled(tester);
        expect(
            find.byKey(const Key('borrower_photo_take_btn')), findsOneWidget);
        expect(
            find.byKey(const Key('borrower_photo_remove_btn')), findsOneWidget);

        await tester.tap(find.byKey(const Key('borrower_photo_take_btn')));
        await pumpUntilThumbsCount(
          tester,
          2,
          previousAvatarKey: ValueKey('dialog_avatar_$firstPhotoPath'),
        );
        await tester.tap(find.byKey(const Key('borrower_save_btn')));
        await pumpUntilDialogCloses(tester);

        final replaced = (await container
                .read(borrowerRepositoryProvider)
                .getBorrowerById(created.id))!;
        expect(replaced.photoFile, isNot(equals(firstPhotoPath)));
        // Old files deleted after commit!
        expect(File(photoStore.resolveFullPath(firstPhotoPath)).existsSync(),
            isFalse);
        expect(File(photoStore.resolveThumbPath(firstPhotoPath)).existsSync(),
            isFalse);

        // 3. Edit -> Remove photo -> old files deleted after commit, initials shown
        final secondPhotoPath = replaced.photoFile!;
        await tester.tap(find.byKey(ValueKey('borrower_detail_edit_${created.id}')));
        await _pumpUntilSettled(tester);
        await tester.tap(find.byKey(const Key('borrower_photo_remove_btn')));
        await _pumpUntilSettled(tester);
        await tester.tap(find.byKey(const Key('borrower_save_btn')));
        await pumpUntilDialogCloses(tester);

        final removed = (await container
                .read(borrowerRepositoryProvider)
                .getBorrowerById(created.id))!;
        expect(removed.photoFile, isNull);
        expect(File(photoStore.resolveFullPath(secondPhotoPath)).existsSync(),
            isFalse);
        expect(
          find.byKey(ValueKey('borrower_initials_${created.id}')),
          findsWidgets,
        );
        } finally {
          await cleanupApp(tester, container, router);
        }
      },
    );

    testWidgets(
      'ItemRatesScreen rejects 0 rate & blank/duplicate categories; valid rate appears in ItemCategoryPicker',
      (tester) async {
        final (container, router) = await pumpApp(
          tester,
          initialLocation: '/settings/item-rates',
        );
        try {

        // D81: Built-in Gold & Silver always appear first with "Rate not set", plus Default category selector
        expect(find.byKey(const Key('item_rates_default_category')), findsOneWidget);
        expect(find.byKey(const ValueKey('item_rates_row_Gold')), findsOneWidget);
        expect(find.byKey(const ValueKey('item_rates_row_Silver')), findsOneWidget);
        expect(find.text(AppText.rateNotSet), findsNWidgets(2));
        expect(find.text(AppText.emptyItemCategories), findsNothing);
        expect(
          tester.getTopLeft(find.byKey(const ValueKey('item_rates_row_Gold'))).dy,
          lessThan(
            tester.getTopLeft(find.byKey(const ValueKey('item_rates_row_Silver'))).dy,
          ),
        );

        // Blank name rejected
        await tester.ensureVisible(find.byKey(const Key('item_rates_add_btn')));
        await tester.tap(find.byKey(const Key('item_rates_add_btn')));
        await _pumpUntilSettled(tester);
        expect(find.text(AppText.errorCategoryNameBlank), findsOneWidget);

        // Built-in category duplicate (case-insensitive, even before setting its rate) rejected (D81)
        await tester.enterText(
            find.byKey(const Key('item_rates_add_name')), 'sIlVeR');
        await tester.enterText(
            find.byKey(const Key('item_rates_add_rate')), '100');
        await tester.tap(find.byKey(const Key('item_rates_add_btn')));
        await _pumpUntilSettled(tester);
        expect(find.text(AppText.errorCategoryAlreadyExists), findsOneWidget);

        // 0 rate and over-cap (> ₹1,00,000/g, D68) rejected on new custom category
        await tester.enterText(
            find.byKey(const Key('item_rates_add_name')), 'Platinum');
        await tester.enterText(find.byKey(const Key('item_rates_add_rate')), '0');
        await tester.tap(find.byKey(const Key('item_rates_add_btn')));
        await _pumpUntilSettled(tester);
        expect(find.text(AppText.errorRateMustBePositive), findsOneWidget);

        await tester.enterText(
            find.byKey(const Key('item_rates_add_rate')), '100001');
        await tester.tap(find.byKey(const Key('item_rates_add_btn')));
        await _pumpUntilSettled(tester);
        expect(find.text(AppText.errorItemRateExceedsCap), findsOneWidget);

        // Valid add
        await tester.enterText(
            find.byKey(const Key('item_rates_add_rate')), '95');
        await tester.tap(find.byKey(const Key('item_rates_add_btn')));
        await _pumpUntilSettled(tester);
        expect(
          find.byKey(const ValueKey('item_rates_row_Platinum')),
          findsOneWidget,
        );
        // Gold & Silver stay ahead of Platinum (D81)
        expect(
          tester.getTopLeft(find.byKey(const ValueKey('item_rates_row_Silver'))).dy,
          lessThan(
            tester.getTopLeft(find.byKey(const ValueKey('item_rates_row_Platinum'))).dy,
          ),
        );

        // Duplicate (case-insensitive) custom category rejected
        await tester.enterText(
            find.byKey(const Key('item_rates_add_name')), 'pLaTiNuM');
        await tester.enterText(
            find.byKey(const Key('item_rates_add_rate')), '100');
        await tester.tap(find.byKey(const Key('item_rates_add_btn')));
        await _pumpUntilSettled(tester);
        expect(find.text(AppText.errorCategoryAlreadyExists), findsOneWidget);

        // Default category selector switches to Silver and persists in settings (D81)
        await tester.ensureVisible(
            find.byKey(const Key('item_rates_default_category')));
        await tester.tap(find.byKey(const Key('item_rates_default_category')));
        await _pumpUntilSettled(tester);
        await tester.tap(find.text('Silver').last);
        await _pumpUntilSettled(tester);
        expect(
          await container.read(settingsRepositoryProvider).getDefaultItemCategory(),
          equals('Silver'),
        );

        // Existing row Update button opens modal dialog, rejects over-cap (D68), and sets Silver's first rate!
        await tester.ensureVisible(
            find.byKey(const ValueKey('item_rates_update_Silver')));
        await tester.tap(find.byKey(const ValueKey('item_rates_update_Silver')));
        await _pumpUntilSettled(tester);
        await tester.enterText(
            find.byKey(const Key('item_rates_dialog_rate')), '100001');
        await tester.tap(find.byKey(const Key('item_rates_dialog_save')));
        await _pumpUntilSettled(tester);
        expect(find.text(AppText.errorItemRateExceedsCap), findsOneWidget);

        await tester.enterText(
            find.byKey(const Key('item_rates_dialog_rate')), '110');
        await tester.tap(find.byKey(const Key('item_rates_dialog_save')));
        await _pumpUntilSettled(tester);
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('item_rates_row_Silver')),
            matching: find.text('₹110.00/g'),
          ),
          findsOneWidget,
        );

        // Zero rate (imported backup row) must NOT appear as usable in ItemCategoryPicker
        await db.into(db.itemRates).insert(
              ItemRatesCompanion(
                id: Value(AppDatabase.newId()),
                itemCategory: const Value('ZeroLegacy'),
                ratePerUnit: const Value(Money.zero),
                effectiveDate: const Value(DateOnly(2026, 9, 20)),
                updatedAt: Value(Clock.nowUtcEpoch()),
              ),
            );

        // Verify newly added updated rate appears in ItemCategoryPicker and ZeroLegacy is excluded!
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: Scaffold(
                body: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Consumer(
                    builder: (_, ref, _) {
                      final ratesAsync = ref.watch(currentRatesProvider);
                      return ItemCategoryPicker(
                        rates: ratesAsync.asData?.value ?? const [],
                        isLoading: ratesAsync.isLoading && !ratesAsync.hasValue,
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        );
        await _pumpUntilSettled(tester);
        await tester.tap(find.byType(AppSelect<String>));
        await _pumpUntilSettled(tester);
        expect(find.textContaining('Silver (₹110.00/g)'), findsWidgets);
        expect(find.textContaining('ZeroLegacy'), findsNothing);
        } finally {
          await cleanupApp(tester, container, router);
        }

        // Fresh DB (no rates yet) still shows Gold & Silver with "Rate not set" + helper hint (D81)
        final emptyDb = AppDatabase.inMemory();
        addTearDown(emptyDb.close);
        final emptyContainer = ProviderContainer(
          overrides: [appDatabaseProvider.overrideWith((ref) => emptyDb)],
        );
        try {
          String? pickedCat;
          await tester.pumpWidget(
            UncontrolledProviderScope(
              container: emptyContainer,
              child: MaterialApp(
                theme: AppTheme.lightTheme,
                home: StatefulBuilder(
                  builder: (_, setLocalState) => Scaffold(
                    body: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Consumer(
                        builder: (_, ref, _) {
                          final catsAsync = ref.watch(itemCategoriesProvider);
                          return ItemCategoryPicker(
                            categories: catsAsync.asData?.value,
                            selectedCategory: pickedCat,
                            isLoading:
                                catsAsync.isLoading && !catsAsync.hasValue,
                            onCategorySelected: (c) =>
                                setLocalState(() => pickedCat = c?.category),
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
          for (int i = 0; i < 40; i++) {
            await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 20)),
            );
            await tester.pump(const Duration(milliseconds: 20));
            if (find.byType(AppSelect<String>).evaluate().isNotEmpty) {
              break;
            }
          }
          await _pumpUntilSettled(tester);
          await tester.tap(find.byType(AppSelect<String>));
          await _pumpUntilSettled(tester);
          expect(find.text('Gold (Rate not set)'), findsOneWidget);
          expect(find.text('Silver (Rate not set)'), findsOneWidget);
          await tester.tap(find.text('Gold (Rate not set)').last);
          await _pumpUntilSettled(tester);
          expect(
            find.text(AppText.formatNoRateForCategoryHint('Gold')),
            findsOneWidget,
          );
        } finally {
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump();
          emptyContainer.dispose();
          await tester.pump(const Duration(milliseconds: 50));
        }
      },
    );

    testWidgets(
      'D92 totalPrincipal (principal + advances) and D96 Lender open badge on Ledger, BorrowerDetail & LenderDetail',
      (tester) async {
        final (container, router) =
            await pumpApp(tester, initialLocation: '/ledger');
        try {
          final bRepo = container.read(borrowerRepositoryProvider);
          final lRepo = container.read(lenderRepositoryProvider);
          final rRepo = container.read(recordRepositoryProvider);

          final b = await bRepo.insertBorrowerWithSequence(name: 'Rani Devi');
          final l = await lRepo.insertLenderWithSequence(
            name: 'Apex Finance',
            lenderType: LenderType.institution,
            institutionDetails: 'NBFC',
          );

          // Borrower record (₹1,000 + ₹500 advance = ₹1,500) + linked active lender (₹2,000 + ₹1,000 advance = ₹3,000)
          final bSettled = await rRepo.insertRecordWithSequence(
            RecordDraft(
              type: RecordType.borrower,
              borrowerId: b.id,
              startDate: const DateOnly(2026, 7, 20),
              principalAmount: const Money(100000),
              interestRate: 200,
            ),
            const [],
          );
          await rRepo.addAdvance(
            recordId: bSettled.id,
            draft: const AdvanceDraft(
              amount: Money(50000),
              date: DateOnly(2026, 8, 1),
            ),
            loadedUpdatedAt: bSettled.updatedAt,
          );

          final lOpen = await rRepo.insertRecordWithSequence(
            RecordDraft(
              type: RecordType.lender,
              lenderId: l.id,
              linkedRecordId: bSettled.id,
              startDate: const DateOnly(2026, 7, 25),
              principalAmount: const Money(200000),
              interestRate: 150,
            ),
            const [],
          );
          await rRepo.addAdvance(
            recordId: lOpen.id,
            draft: const AdvanceDraft(
              amount: Money(100000),
              date: DateOnly(2026, 8, 5),
            ),
            loadedUpdatedAt: lOpen.updatedAt,
          );

          // Settle borrower record while linked lender stays active (D96)
          final bSettledReloaded = (await rRepo.getRecordById(bSettled.id))!;
          await rRepo.settleRecord(
            bSettledReloaded.id,
            settledDate: const DateOnly(2026, 9, 20),
            loadedUpdatedAt: bSettledReloaded.updatedAt,
          );

          await _pumpUntilSettled(tester);

          // 1. LedgerScreen shows totalPrincipal (₹1,500.00 / ₹3,000.00) & D96 badge ONLY on settled borrower row
          expect(find.textContaining('₹1,500.00'), findsWidgets);
          expect(find.textContaining('₹3,000.00'), findsWidgets);
          expect(
            find.byKey(ValueKey('ledger_row_lender_open_${bSettled.id}')),
            findsOneWidget,
          );
          expect(
            find.byKey(ValueKey('ledger_row_lender_open_${lOpen.id}')),
            findsNothing,
          );
          expect(find.text(AppText.badgeLenderOpen), findsOneWidget);

          // 2. BorrowerDetailScreen shows D96 badge + ₹1,500.00 totalPrincipal
          router.go(AppRoute.borrowerSelection(b.id).path);
          await _pumpUntilSettled(tester);
          expect(
            find.byKey(ValueKey('borrower_record_lender_open_${bSettled.id}')),
            findsOneWidget,
          );
          expect(find.textContaining('₹1,500.00'), findsWidgets);

          // 3. LenderDetailScreen sums totalPrincipal (₹3,000.00 active principal)
          router.go(AppRoute.lenderSelection(l.id).path);
          await _pumpUntilSettled(tester);
          expect(find.textContaining('₹3,000.00'), findsWidgets);
        } finally {
          await cleanupApp(tester, container, router);
        }
      },
    );

    testWidgets(
      'Compact Dashboard FAB floats strictly above floating_nav_dock (no overlap) and opens New Record menu',
      (tester) async {
        tester.view.viewPadding = const FakeViewPadding(bottom: 24);
        addTearDown(tester.view.resetViewPadding);

        final (container, router) = await pumpApp(
          tester,
          initialLocation: '/dashboard',
          size: const Size(360, 800),
        );
        try {
          final fabFinder = find.byKey(const Key('new_record_fab'));
          final dockFinder = find.byKey(const Key('floating_nav_dock'));
          expect(fabFinder, findsOneWidget);
          expect(dockFinder, findsOneWidget);

          final fabRect = tester.getRect(fabFinder);
          final dockRect = tester.getRect(dockFinder);
          expect(
            fabRect.bottom,
            lessThanOrEqualTo(dockRect.top - kFloatingActionButtonMargin + 0.5),
          );

          // Verify FAB location equality & zero blink animation when Dashboard rebuilds
          // and when AppLockController records pointer-down user activity.
          final fabScaffoldFinder = find.byWidgetPredicate(
            (w) => w is Scaffold && w.floatingActionButton != null,
          );
          final locBefore =
              tester.widget<Scaffold>(fabScaffoldFinder).floatingActionButtonLocation;
          container.read(appLockControllerProvider.notifier).recordUserActivity();
          container.invalidate(todayProvider);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 50));
          await tester.pump(const Duration(milliseconds: 100));
          final locAfter =
              tester.widget<Scaffold>(fabScaffoldFinder).floatingActionButtonLocation;
          expect(locAfter, equals(locBefore));
          expect(tester.getRect(fabFinder), equals(fabRect));

          await tester.tap(fabFinder);
          await _pumpUntilSettled(tester);
          expect(find.text(AppText.lendToBorrower), findsOneWidget);
          expect(find.text(AppText.borrowFromLender), findsOneWidget);
          await tester.tapAt(const Offset(10, 10));
          await _pumpUntilSettled(tester);
        } finally {
          await cleanupApp(tester, container, router);
        }
      },
    );
  });
}
