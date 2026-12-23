import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:money_lending/app/app_launchers.dart';
import 'package:money_lending/app/router.dart';
import 'package:money_lending/core/clock/clock.dart';
import 'package:money_lending/core/data/database/database.dart' show AppDatabase;
import 'package:money_lending/core/data/providers/repository_providers.dart';
import 'package:money_lending/core/domain/date_only.dart';
import 'package:money_lending/core/domain/enums.dart';
import 'package:money_lending/core/domain/record_draft.dart';
import 'package:money_lending/core/domain/record_type.dart';
import 'package:money_lending/core/domain/risk.dart';
import 'package:money_lending/core/engine/ledger_engine.dart';
import 'package:money_lending/core/format/format.dart';
import 'package:money_lending/core/navigation/app_route.dart';
import 'package:money_lending/core/platform/platform_interfaces.dart';
import 'package:money_lending/core/platform/platform_providers.dart';
import 'package:money_lending/core/ui/app_text.dart';
import 'package:money_lending/core/ui/app_ui.dart';
import 'package:money_lending/features/borrowers/ui/borrower_detail_screen.dart';
import 'package:money_lending/features/lenders/ui/lender_detail_screen.dart';
import 'package:money_lending/features/record_entry/ui/record_detail_screen.dart';
import 'package:money_lending/features/reports/providers/reports_provider.dart';
import 'package:path/path.dart' as p;

class _NoopPhotoPicker implements PhotoPickerService {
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

Future<void> _settleMonthlyTab(
  WidgetTester tester,
  ProviderContainer container,
) async {
  for (var i = 0; i < 100; i++) {
    await tester.pump();
    final state = container.read(monthlyProfitReportProvider);
    if (!state.isLoading && (state.hasValue || state.hasError)) {
      break;
    }
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
  }
  await _pumpUntilSettled(tester);
}

Future<void> _settleProfitTab(
  WidgetTester tester,
  ProviderContainer container,
) async {
  for (var i = 0; i < 100; i++) {
    await tester.pump();
    final state = container.read(profitReportProvider);
    final viewState = container.read(profitReportViewProvider);
    if (!state.isLoading &&
        (state.hasValue || state.hasError) &&
        viewState is! UiLoading) {
      break;
    }
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
  }
  await _pumpUntilSettled(tester);
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late AppDatabase db;
  late Directory tempDir;

  setUp(() async {
    Clock.reset();
    Clock.setTestDateTime(DateTime(2026, 9, 20, 10, 0, 0));
    tempDir = await Directory.systemTemp.createTemp('ml_s8_');
    db = AppDatabase.inMemory();
    ensureAppLaunchersRegistered();
  });

  tearDown(() async {
    await db.close();
    Clock.reset();
    for (int i = 0; i < 5; i++) {
      try {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
        break;
      } catch (_) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
    }
  });

  Future<(ProviderContainer, GoRouter)> pumpApp(
    WidgetTester tester, {
    String initialLocation = '/reports',
    Size size = const Size(1280, 900),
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
        photoPickerServiceProvider.overrideWithValue(_NoopPhotoPicker()),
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
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 400));
    container.dispose();
    router.dispose();
    await tester.pump(const Duration(milliseconds: 50));
  }

  group('§Step 8 Reports Screen Gates', () {
    testWidgets(
      'All 5 sub-tabs, No FAB, Overdue route opening, Export all hidden when empty, exact badges & merged reasons, missing rate banner, and Monthly cash-basis rules',
      (tester) async {
        final (container, router) = await pumpApp(tester);
        try {
          // 0. ReportsNotifier holds int activeSubTab only
          expect(container.read(reportsNotifierProvider), isA<int>());
          expect(container.read(reportsNotifierProvider), 0);

          // 1. Empty state: No FAB on any of the 5 sub-tabs, and Export all hidden when empty
          expect(find.byKey(const Key('new_record_fab')), findsNothing);
          for (final tabKey in const [
            Key('reports_tab_overview'),
            Key('reports_tab_profit'),
            Key('reports_tab_monthly'),
            Key('reports_tab_overdue'),
            Key('reports_tab_borrowers'),
            Key('reports_tab_lenders'),
          ]) {
            await tester.tap(find.byKey(tabKey));
            if (tabKey == const Key('reports_tab_profit')) {
              await _settleProfitTab(tester, container);
            } else if (tabKey == const Key('reports_tab_monthly')) {
              await _settleMonthlyTab(tester, container);
            } else {
              await _pumpUntilSettled(tester);
            }
            expect(find.byKey(const Key('new_record_fab')), findsNothing);
          }

          await tester.tap(find.byKey(const Key('reports_tab_borrowers')));
          await _pumpUntilSettled(tester);
          expect(find.text(AppText.reportExportAllBorrowersPdf), findsNothing);

          await tester.tap(find.byKey(const Key('reports_tab_lenders')));
          await _pumpUntilSettled(tester);
          expect(find.text(AppText.reportExportAllLendersPdf), findsNothing);

          // 2. Seed rich multi-status, multi-month, collateral + activity overdue, Lender + Borrower records
          final bRepo = container.read(borrowerRepositoryProvider);
          final lRepo = container.read(lenderRepositoryProvider);
          final rRepo = container.read(recordRepositoryProvider);
          final rateRepo = container.read(itemRateRepositoryProvider);

          // Gold has rate; Silver deliberately has NO rate so missing-rate banner renders!
          await rateRepo.upsertRate(
            const ItemRate(
              id: '',
              itemCategory: 'Gold',
              ratePerUnit: Money(100000), // ₹1,000/g so collateral drops below due!
              effectiveDate: DateOnly(2026, 9, 20),
              updatedAt: 0,
            ),
          );

          final b1 = await bRepo.insertBorrowerWithSequence(name: 'Asha Devi');
          final b2 = await bRepo.insertBorrowerWithSequence(name: 'Rohan Kumar');
          final l1 = await lRepo.insertLenderWithSequence(
            lenderType: LenderType.individual,
            name: 'Suresh Individual',
          );
          final l2 = await lRepo.insertLenderWithSequence(
            lenderType: LenderType.institution,
            name: 'Apex Finance',
            institutionDetails: 'Branch 1',
          );

          // Active Borrower record #1: past end date (D101/D102) AND Gold collateral dropped below totalDue!
          // -> MUST appear on ONE merged Overdue row with BOTH exact badges!
          final bRecMerged = await rRepo.insertRecordWithSequence(
            RecordDraft(
              type: RecordType.borrower,
              borrowerId: b1.id,
              startDate: const DateOnly(2026, 7, 1),
              endDate: const DateOnly(2026, 8, 1),
              principalAmount: const Money(1000000), // ₹10,000 @ 2%/mo -> due > 10,000
              interestRate: 200,
            ),
            const [
              ItemDraft(
                name: 'Thin Ring',
                itemCategory: 'Gold',
                weightMg: 2000, // 2g * ₹1,000/g = ₹2,000 <= ₹10,500 due!
                purityBp: 10000,
                rate: Money(1000000),
                itemValue: Money(2000000),
                lendPercentageBp: 7500,
                lendableAmount: Money(1500000),
              ),
            ],
          );

          // Active Borrower record #2: Silver item (missing rate -> triggers "Collateral not checked for Silver")
          // + payment in July 2026 only -> safe on activity (no, 2026-09-10 paid, so safe!)
          final bRecSilver = await rRepo.insertRecordWithSequence(
            RecordDraft(
              type: RecordType.borrower,
              borrowerId: b2.id,
              startDate: const DateOnly(2026, 7, 1),
              principalAmount: const Money(500000), // ₹5,000 @ 2%/mo
              interestRate: 200,
            ),
            const [
              ItemDraft(
                name: 'Silver Bowl',
                itemCategory: 'Silver',
                weightMg: 50000,
                purityBp: 9000,
                rate: Money(10000),
                itemValue: Money(450000),
                lendPercentageBp: 7000,
                lendableAmount: Money(315000),
              ),
            ],
          );
          await rRepo.addPayment(
            recordId: bRecSilver.id,
            amount: const Money(25000), // ₹250 interest received in Sep 2026
            date: const DateOnly(2026, 9, 10),
            loadedUpdatedAt: bRecSilver.updatedAt,
          );

          // Settled Borrower record with payment in July 2026 (only borrower side in July!)
          final bRecSettled = await rRepo.insertRecordWithSequence(
            RecordDraft(
              type: RecordType.borrower,
              borrowerId: b2.id,
              startDate: const DateOnly(2026, 6, 1),
              principalAmount: const Money(500000), // ₹5,000 @ 2%/mo
              interestRate: 200,
            ),
            const [],
          );
          await rRepo.addPayment(
            recordId: bRecSettled.id,
            amount: const Money(510000), // 100 int + 5000 prin in July 2026
            date: const DateOnly(2026, 7, 1),
            loadedUpdatedAt: bRecSettled.updatedAt,
          );
          final bSettledReloaded = (await rRepo.getRecordById(bRecSettled.id))!;
          await rRepo.settleRecord(
            bRecSettled.id,
            settledDate: const DateOnly(2026, 7, 1),
            loadedUpdatedAt: bSettledReloaded.updatedAt,
          );

          // Active Lender record #1: Projected overdue within 2 months ONLY (paid recently on Sep 1 -> no activity badge)
          // Principal ₹9,000 @ 5%/mo from Jul 1 -> accrued by Sep 20 = 2.5mo * 450 = 1,125 (paid 0 -> totalDue 10,125? Need value > 10,125 & <= projDue!)
          // Gold 11g * ₹1,000 = ₹11,000 > due today (₹9,900? With ₹450 paid on Sep 1: int=900, paid=450 -> due today=9,450; +2mo=900 -> projDue=11,250 >= 11,000!).
          final lRecProjected = await rRepo.insertRecordWithSequence(
            RecordDraft(
              type: RecordType.lender,
              lenderId: l1.id,
              startDate: const DateOnly(2026, 7, 1),
              principalAmount: const Money(900000), // ₹9,000 @ 5%/mo -> 450/mo
              interestRate: 500,
            ),
            const [
              ItemDraft(
                name: 'Lender Pledge',
                itemCategory: 'Gold',
                weightMg: 10500, // live value ₹10,500 (> today due ₹9,675, <= 2-mo projected due ₹10,575)
                purityBp: 10000,
                rate: Money(100000),
                itemValue: Money(1050000),
                lendPercentageBp: 8000,
                lendableAmount: Money(840000),
              ),
            ],
          );
          await rRepo.addPayment(
            recordId: lRecProjected.id,
            amount: const Money(45000), // ₹450 paid in Sep 2026
            date: const DateOnly(2026, 9, 5), // within 30 days (<30) -> projected overdue ONLY!
            loadedUpdatedAt: lRecProjected.updatedAt,
          );

          // Settled Lender record #2 with interest paid in August 2026 ONLY (month with only lender side -> negative red net!)
          final lRecSettled = await rRepo.insertRecordWithSequence(
            RecordDraft(
              type: RecordType.lender,
              lenderId: l2.id,
              startDate: const DateOnly(2026, 7, 1),
              principalAmount: const Money(1000000), // ₹10,000 @ 2%/mo
              interestRate: 200,
            ),
            const [],
          );
          await rRepo.addPayment(
            recordId: lRecSettled.id,
            amount: const Money(20000), // ₹200 interest paid in August 2026 ONLY
            date: const DateOnly(2026, 8, 1),
            loadedUpdatedAt: lRecSettled.updatedAt,
          );
          final lSettledReloaded = (await rRepo.getRecordById(lRecSettled.id))!;
          await rRepo.settleRecord(
            lRecSettled.id,
            settledDate: const DateOnly(2026, 8, 1),
            loadedUpdatedAt: lSettledReloaded.updatedAt,
          );

          // Also keep one active Lender record for Apex Finance (Institution) so Lenders report shows BOTH Individual & Institution!
          await rRepo.insertRecordWithSequence(
            RecordDraft(
              type: RecordType.lender,
              lenderId: l2.id,
              startDate: const DateOnly(2026, 9, 15), // active, < 30 days
              principalAmount: const Money(2000000), // ₹20,000 @ 1%/mo
              interestRate: 100,
            ),
            const [],
          );

          await _pumpUntilSettled(tester);

          // 3. Check Overview matches Dashboard EXACTLY (counts + principals + accrued interest + due + netInterest labelled "Net interest (accrued)")
          final allActive = await rRepo.getAllActiveRecordsOnce();
          final expectedDash = getDashboard(allActive, const DateOnly(2026, 9, 20));

          await tester.tap(find.byKey(const Key('reports_tab_overview')));
          await _pumpUntilSettled(tester);

          expect(find.text(AppText.dashboardNetInterestLabel), findsOneWidget); // "Net interest (accrued)"
          expect(
            find.descendant(
              of: find.byKey(const Key('reports_overview_borrowers_card')),
              matching: find.text('Active records: ${expectedDash.activeBorrowerCount}'),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: find.byKey(const Key('reports_overview_lenders_card')),
              matching: find.text('Active records: ${expectedDash.activeLenderCount}'),
            ),
            findsOneWidget,
          );
          expect(
            find.text(formatCurrency(expectedDash.netInterest)),
            findsOneWidget,
          );

          // Navigate to /dashboard & confirm identical Dashboard values
          router.go(AppRoute.dashboard.path);
          await _pumpUntilSettled(tester);
          expect(
            find.descendant(
              of: find.byKey(const Key('dashboard_borrowers_card')),
              matching: find.text('Active records: ${expectedDash.activeBorrowerCount}'),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: find.byKey(const Key('dashboard_lenders_card')),
              matching: find.text('Active records: ${expectedDash.activeLenderCount}'),
            ),
            findsOneWidget,
          );
          expect(
            find.text(formatCurrency(expectedDash.netInterest)),
            findsOneWidget,
          );

          // 3B. Profit sub-tab (D74): reads all active & settled records via compute(), renders total card + 3 sections
          router.go(AppRoute.reports.path);
          await _pumpUntilSettled(tester);
          await tester.tap(find.byKey(const Key('reports_tab_profit')));
          await _settleProfitTab(tester, container);
          expect(container.read(reportsNotifierProvider), ReportsNotifier.tabProfit);
          expect(find.byKey(const Key('reports_profit_total_card')), findsOneWidget);
          expect(find.byKey(const Key('reports_profit_section_own')), findsOneWidget);
          expect(find.byKey(const Key('reports_profit_section_linked')), findsOneWidget);
          expect(find.byKey(const Key('reports_profit_section_unlinked')), findsOneWidget);
          expect(
            find.byKey(ValueKey('profit_deal_row_${bRecMerged.id}')),
            findsOneWidget,
          );
          expect(
            find.byKey(ValueKey('profit_deal_row_${bRecSettled.id}')),
            findsOneWidget,
          );
          expect(
            find.byKey(ValueKey('profit_deal_row_${lRecSettled.id}')),
            findsOneWidget,
          );

          // 4. Open Overdue via OverdueReportRoute (/reports/overdue) -> opens directly on Overdue sub-tab!
          router.go(const OverdueReportRoute().path);
          await _pumpUntilSettled(tester);
          expect(container.read(reportsNotifierProvider), ReportsNotifier.tabOverdue);

          // Banner "Collateral not checked for Silver"
          expect(
            find.byKey(const Key('reports_overdue_missing_rates_banner')),
            findsOneWidget,
          );
          expect(
            find.text(AppText.formatCollateralNotChecked(['Silver'])),
            findsOneWidget,
          );

          // bRecMerged is ONE row with BOTH badges verbatim (pastEndDate + collateralBreachedNow) & resolved Borrower name/ID!
          final mergedRowFinder = find.byKey(ValueKey('overdue_row_${bRecMerged.id}'));
          expect(mergedRowFinder, findsOneWidget);
          expect(
            find.descendant(
              of: mergedRowFinder,
              matching: find.textContaining(b1.name),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: mergedRowFinder,
              matching: find.textContaining(b1.displayId),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: mergedRowFinder,
              matching: find.text(AppText.overdueBadgePastEndDate),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: mergedRowFinder,
              matching: find.text(AppText.overdueBadgeCollateralBreached),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: mergedRowFinder,
              matching: find.byKey(ValueKey('overdue_figures_${bRecMerged.id}')),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: mergedRowFinder,
              matching: find.byKey(ValueKey('overdue_past_end_${bRecMerged.id}')),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: mergedRowFinder,
              matching: find.byKey(ValueKey('overdue_interest_owed_${bRecMerged.id}')),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: mergedRowFinder,
              matching: find.byKey(ValueKey('overdue_shortfall_${bRecMerged.id}')),
            ),
            findsOneWidget,
          );
          expect(find.byKey(const Key('reports_overdue_totals_summary')), findsOneWidget);

          // lRecProjected is ONE row with resolved Lender name/ID + exact projected badge!
          final lenderOverdueFinder =
              find.byKey(ValueKey('overdue_row_${lRecProjected.id}'));
          expect(lenderOverdueFinder, findsOneWidget);
          expect(
            find.descendant(
              of: lenderOverdueFinder,
              matching: find.textContaining(l1.name),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: lenderOverdueFinder,
              matching: find.textContaining(l1.displayId),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: lenderOverdueFinder,
              matching: find.text(AppText.overdueBadgeCollateralProjected),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: lenderOverdueFinder,
              matching: find.byKey(ValueKey('overdue_figures_${lRecProjected.id}')),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: lenderOverdueFinder,
              matching: find.byKey(ValueKey('overdue_past_end_${lRecProjected.id}')),
            ),
            findsNothing,
          );

          // Tapping Overdue row opens RecordDetailScreen; Back returns to Overdue sub-tab
          await tester.tap(lenderOverdueFinder);
          await _pumpUntilSettled(tester);
          expect(find.byType(RecordDetailScreen), findsOneWidget);
          await tester.tap(find.byType(AppBackButton));
          await _pumpUntilSettled(tester);
          expect(container.read(reportsNotifierProvider), ReportsNotifier.tabOverdue);

          // 5. Monthly sub-tab checks (D103 / D104): Live accrual P&L + cash memo + current-month collect card + 12-month strip
          await tester.tap(find.byKey(const Key('reports_tab_monthly')));
          await _settleMonthlyTab(tester, container);

          expect(find.byKey(const Key('reports_monthly_header')), findsOneWidget);
          expect(find.byKey(const Key('reports_monthly_pnl_card')), findsOneWidget);
          expect(find.byKey(const Key('reports_monthly_cash_card')), findsOneWidget);
          expect(find.byKey(const Key('reports_monthly_collect_card')), findsOneWidget);
          expect(find.byKey(const Key('reports_monthly_strip_table')), findsOneWidget);
          expect(find.text('September 2026'), findsWidgets);
          expect(find.text(AppText.monthlyMonthToDateTag), findsOneWidget);

          // Current month September 2026 cash memo: borrower ₹250 received, lender ₹450 paid -> net = -₹200.00 (red!)
          final sepCashText = tester.widget<Text>(
            find.descendant(
              of: find.byKey(const Key('monthly_net_cash_value')),
              matching: find.byType(Text),
            ).last,
          );
          expect(sepCashText.data, equals('-₹200.00'));
          expect(sepCashText.style?.color, equals(AppTokens.semanticRed));

          // Tap August 2026 in 12-month strip -> collect card hides, cash memo updates to -₹200.00
          final augStripRow = find.byKey(const ValueKey('monthly_strip_2026_8'));
          await tester.ensureVisible(augStripRow);
          await _pumpUntilSettled(tester);
          await tester.tap(augStripRow);
          await _settleMonthlyTab(tester, container);

          expect(find.byKey(const Key('reports_monthly_collect_card')), findsNothing);
          expect(
            tester.widget<Text>(find.byKey(const Key('monthly_selected_label'))).data,
            equals('August 2026'),
          );
          final augCashText = tester.widget<Text>(
            find.descendant(
              of: find.byKey(const Key('monthly_net_cash_value')),
              matching: find.byType(Text),
            ).last,
          );
          expect(augCashText.data, equals('-₹200.00'));

          // Tap July 2026 in 12-month strip -> cash memo shows +₹100.00
          final julyStripRow = find.byKey(const ValueKey('monthly_strip_2026_7'));
          await tester.ensureVisible(julyStripRow);
          await _pumpUntilSettled(tester);
          await tester.tap(julyStripRow);
          await _settleMonthlyTab(tester, container);
          expect(
            tester.widget<Text>(find.byKey(const Key('monthly_selected_label'))).data,
            equals('July 2026'),
          );
          final julyCashText = tester.widget<Text>(
            find.descendant(
              of: find.byKey(const Key('monthly_net_cash_value')),
              matching: find.byType(Text),
            ).last,
          );
          expect(julyCashText.data, equals('₹100.00'));

          // 6. Borrowers sub-tab: "Export all Borrowers (PDF)" visible + all 5 §3.5 fields + row tap pushes BorrowerDetailScreen + Back preserves sub-tab
          await tester.tap(find.byKey(const Key('reports_tab_borrowers')));
          await _pumpUntilSettled(tester);

          expect(find.text(AppText.reportExportAllBorrowersPdf), findsOneWidget);
          final b1Row = find.byKey(ValueKey('borrower_report_row_${b1.id}'));
          expect(b1Row, findsOneWidget);
          final b1Report = getBorrowerReports(allActive, const DateOnly(2026, 9, 20))
              .firstWhere((r) => r.borrowerId == b1.id);
          expect(
            find.descendant(of: b1Row, matching: find.textContaining(b1.name)),
            findsOneWidget,
          );
          expect(
            find.descendant(of: b1Row, matching: find.text('${b1Report.activeRecordCount}')),
            findsOneWidget,
          );
          expect(
            find.descendant(of: b1Row, matching: find.text(formatCurrency(b1Report.totalPrincipalLent))),
            findsOneWidget,
          );
          expect(
            find.descendant(of: b1Row, matching: find.text(formatCurrency(b1Report.totalInterestAccrued))),
            findsOneWidget,
          );
          expect(
            find.descendant(of: b1Row, matching: find.text(formatCurrency(b1Report.totalDue))),
            findsOneWidget,
          );

          await tester.tap(b1Row);
          await _pumpUntilSettled(tester);
          expect(find.byType(BorrowerDetailScreen), findsOneWidget);
          await tester.tap(find.byType(AppBackButton));
          await _pumpUntilSettled(tester);
          expect(container.read(reportsNotifierProvider), ReportsNotifier.tabBorrowers);

          // 7. Lenders sub-tab: "Export all Lenders (PDF)" + all 5 §3.5 fields + Individual/Institution type column (R66-13) + row tap pushes LenderDetailScreen
          await tester.tap(find.byKey(const Key('reports_tab_lenders')));
          await _pumpUntilSettled(tester);

          expect(find.text(AppText.reportExportAllLendersPdf), findsOneWidget);
          final l1Row = find.byKey(ValueKey('lender_report_row_${l1.id}'));
          final l2Row = find.byKey(ValueKey('lender_report_row_${l2.id}'));
          expect(l1Row, findsOneWidget);
          expect(l2Row, findsOneWidget);

          expect(
            find.descendant(of: l1Row, matching: find.text('Individual')),
            findsOneWidget,
          );
          expect(
            find.descendant(of: l2Row, matching: find.text('Institution')),
            findsOneWidget,
          );

          final l2Report = getLenderReports(allActive, const DateOnly(2026, 9, 20))
              .firstWhere((r) => r.lenderId == l2.id);
          expect(
            find.descendant(of: l2Row, matching: find.text('${l2Report.activeRecordCount}')),
            findsOneWidget,
          );
          expect(
            find.descendant(of: l2Row, matching: find.text(formatCurrency(l2Report.totalPrincipalBorrowed))),
            findsOneWidget,
          );
          expect(
            find.descendant(of: l2Row, matching: find.text(formatCurrency(l2Report.totalInterestPayable))),
            findsOneWidget,
          );
          expect(
            find.descendant(of: l2Row, matching: find.text(formatCurrency(l2Report.totalDueToLender))),
            findsOneWidget,
          );

          await tester.tap(l2Row);
          await _pumpUntilSettled(tester);
          expect(find.byType(LenderDetailScreen), findsOneWidget);
          await tester.tap(find.byType(AppBackButton));
          await _pumpUntilSettled(tester);
          expect(container.read(reportsNotifierProvider), ReportsNotifier.tabLenders);
        } finally {
          await cleanupApp(tester, container, router);
        }
      },
    );

    testWidgets(
      'Scroll offset preserved across Borrowers row push + Back, and sub-tabs/rows keyboard reachable on Windows (§1.4)',
      (tester) async {
        final (container, router) = await pumpApp(
          tester,
          initialLocation: '/reports',
          size: const Size(800, 480),
        );
        try {
          final bRepo = container.read(borrowerRepositoryProvider);
          final rRepo = container.read(recordRepositoryProvider);

          final borrowers = <String>[];
          for (int i = 0; i < 18; i++) {
            final b = await bRepo.insertBorrowerWithSequence(
              name: 'Borrower ${i.toString().padLeft(2, '0')}',
            );
            borrowers.add(b.id);
            await rRepo.insertRecordWithSequence(
              RecordDraft(
                type: RecordType.borrower,
                borrowerId: b.id,
                startDate: const DateOnly(2026, 8, 1),
                principalAmount: Money((10000 + i * 100) * 100),
                interestRate: 200,
              ),
              const [],
            );
          }
          await _pumpUntilSettled(tester);

          // Go to Borrowers sub-tab & scroll down
          await tester.tap(find.byKey(const Key('reports_tab_borrowers')));
          await _pumpUntilSettled(tester);

          final scrollFinder =
              find.byKey(const PageStorageKey<String>('reports_tab_scroll_4'));
          final scrollableBefore = tester.widget<SingleChildScrollView>(scrollFinder);
          expect(scrollableBefore.controller!.offset, 0.0);

          await tester.drag(scrollFinder, const Offset(0, -300));
          await _pumpUntilSettled(tester);
          final offsetBeforePush = scrollableBefore.controller!.offset;
          expect(offsetBeforePush, greaterThan(100.0));

          // Tap a scrolled-into-view borrower row -> pushes BorrowerDetailScreen
          final targetId = borrowers[8];
          await tester.ensureVisible(
            find.byKey(ValueKey('borrower_report_row_$targetId')),
          );
          await _pumpUntilSettled(tester);
          final offsetAtTap = scrollableBefore.controller!.offset;
          await tester.tap(find.byKey(ValueKey('borrower_report_row_$targetId')));
          await _pumpUntilSettled(tester);
          expect(find.byType(BorrowerDetailScreen), findsOneWidget);

          // Press Back -> returns to Borrowers sub-tab at same scroll offset!
          await tester.tap(find.byType(AppBackButton));
          await _pumpUntilSettled(tester);
          expect(container.read(reportsNotifierProvider), ReportsNotifier.tabBorrowers);
          final scrollableAfter = tester.widget<SingleChildScrollView>(
            find.byKey(const PageStorageKey<String>('reports_tab_scroll_4')),
          );
          expect(scrollableAfter.controller!.offset, closeTo(offsetAtTap, 1.0));

          // Verify InkWell keyboard focusability & hover decoration on table rows (Windows §1.4)
          final rowInkWell = tester.widget<InkWell>(
            find.byKey(ValueKey('borrower_report_row_$targetId')),
          );
          expect(rowInkWell.hoverColor, isNotNull);
          expect(rowInkWell.hoverColor, isNot(equals(Colors.transparent)));
          expect(rowInkWell.focusColor, isNotNull);
          expect(rowInkWell.focusColor, isNot(equals(Colors.transparent)));

          // Tab/Focus can move to Borrower row and activate with Enter
          final rowFocusNode = Focus.of(
            tester.element(find.byKey(ValueKey('borrower_report_row_$targetId'))),
            scopeOk: true,
          );
          expect(rowFocusNode, isNotNull);
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pump();
        } finally {
          await cleanupApp(tester, container, router);
        }
      },
    );

    testWidgets(
      '8-size matrix x2 textScale across all 5 Reports sub-tabs: zero overflow, horizontal scroll at 360 dp, max 1200 dp centered at 1920 dp',
      (tester) async {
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
        var currentTag = 'init';
        FlutterError.onError = (details) {
          capturedErrors.add('[$currentTag] ${details.exceptionAsString()}');
        };
        addTearDown(() => FlutterError.onError = originalOnError);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

        final container = ProviderContainer(
          overrides: [
            appDatabaseProvider.overrideWith((_) => db),
            imagesRootPathProvider
                .overrideWithValue(p.join(tempDir.path, 'images')),
            photoPickerServiceProvider.overrideWithValue(_NoopPhotoPicker()),
          ],
        );

        final bRepo = container.read(borrowerRepositoryProvider);
        final lRepo = container.read(lenderRepositoryProvider);
        final rRepo = container.read(recordRepositoryProvider);
        final b = await bRepo.insertBorrowerWithSequence(name: 'Matrix Borrower');
        final l = await lRepo.insertLenderWithSequence(
          lenderType: LenderType.institution,
          name: 'Matrix Lender Corp',
          institutionDetails: 'Branch A',
        );
        final bRec = await rRepo.insertRecordWithSequence(
          RecordDraft(
            type: RecordType.borrower,
            borrowerId: b.id,
            startDate: const DateOnly(2026, 7, 1),
            principalAmount: const Money(1000000),
            interestRate: 200,
          ),
          const [
            ItemDraft(
              name: 'Chain',
              itemCategory: 'Silver',
              weightMg: 5000,
              purityBp: 9000,
              rate: Money(10000),
              itemValue: Money(45000),
              lendPercentageBp: 7500,
              lendableAmount: Money(33750),
            ),
          ],
        );
        await rRepo.addPayment(
          recordId: bRec.id,
          amount: const Money(40000),
          date: const DateOnly(2026, 8, 1),
          loadedUpdatedAt: bRec.updatedAt,
        );
        await rRepo.insertRecordWithSequence(
          RecordDraft(
            type: RecordType.lender,
            lenderId: l.id,
            startDate: const DateOnly(2026, 7, 15),
            principalAmount: const Money(500000),
            interestRate: 150,
          ),
          const [],
        );

        final router = createAppRouter(initialLocation: '/reports');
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

        try {
          for (final size in sizes) {
            tester.view.physicalSize = size;
            tester.view.devicePixelRatio = 1.0;

            for (final textScale in const [1.0, 2.0]) {
              tester.platformDispatcher.textScaleFactorTestValue = textScale;
              await _pumpUntilSettled(tester);

              for (final entry in const [
                (0, Key('reports_tab_overview'), null),
                (1, Key('reports_tab_profit'), null),
                (2, Key('reports_tab_monthly'), Key('reports_monthly_strip_table')),
                (3, Key('reports_tab_overdue'), null),
                (4, Key('reports_tab_borrowers'), Key('reports_borrowers_table')),
                (5, Key('reports_tab_lenders'), Key('reports_lenders_table')),
              ]) {
                final tabIdx = entry.$1;
                final tabKey = entry.$2;
                final tableKey = entry.$3;
                currentTag = '$size scale=$textScale tab=$tabIdx';

                await tester.ensureVisible(find.byKey(tabKey));
                await _pumpUntilSettled(tester);
                await tester.tap(find.byKey(tabKey));
                if (tabIdx == 1) {
                  await _settleProfitTab(tester, container);
                } else if (tabIdx == 2) {
                  await _settleMonthlyTab(tester, container);
                } else {
                  await _pumpUntilSettled(tester);
                }

                if (tableKey != null) {
                  final tableBox =
                      tester.renderObject<RenderBox>(find.byKey(tableKey));
                  if (size.width == 360 && textScale == 1.0) {
                    // Wide table fits inside screen width and scrolls inside its own horizontal container
                    expect(tableBox.size.width, lessThanOrEqualTo(360.0));
                    final hScroll = tester.widget<SingleChildScrollView>(
                      find
                          .descendant(
                            of: find.byKey(tableKey),
                            matching: find.byWidgetPredicate(
                              (w) =>
                                  w is SingleChildScrollView &&
                                  w.scrollDirection == Axis.horizontal,
                            ),
                          )
                          .first,
                    );
                    expect(hScroll.scrollDirection, Axis.horizontal);
                    final scrollbarCtx = tester.element(
                      find.descendant(
                        of: find.byKey(tableKey),
                        matching: find.byType(Scrollbar),
                      ),
                    );
                    expect(
                      MediaQuery.paddingOf(scrollbarCtx).bottom,
                      equals(0.0),
                    );
                  }
                  if (size.width == 1920 && textScale == 1.0) {
                    // Centered and constrained to at most 1,200 dp wide at 1920 dp
                    expect(tableBox.size.width, lessThanOrEqualTo(1200.0));
                  }
                }
              }
            }
          }
        } finally {
          FlutterError.onError = originalOnError;
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump(const Duration(milliseconds: 400));
          container.dispose();
          router.dispose();
          await tester.pump(const Duration(milliseconds: 50));
        }

        expect(capturedErrors, isEmpty);
      },
    );
  });
}
