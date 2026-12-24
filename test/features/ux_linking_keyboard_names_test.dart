import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter/material.dart';
import 'package:money_lending/app/app_launchers.dart';
import 'package:money_lending/app/router.dart';
import 'package:money_lending/core/clock/clock.dart';
import 'package:money_lending/core/data/database/database.dart' show AppDatabase;
import 'package:money_lending/core/data/providers/repository_providers.dart';
import 'package:money_lending/core/domain/date_only.dart';
import 'package:money_lending/core/domain/enums.dart';
import 'package:money_lending/core/domain/money.dart';
import 'package:money_lending/core/domain/period.dart';
import 'package:money_lending/core/domain/record_draft.dart';
import 'package:money_lending/core/domain/record_type.dart';
import 'package:money_lending/core/engine/ledger_engine.dart';
import 'package:money_lending/core/platform/platform_interfaces.dart';
import 'package:money_lending/core/platform/platform_providers.dart';
import 'package:money_lending/core/ui/app_text.dart';
import 'package:money_lending/core/ui/app_ui.dart';
import 'package:money_lending/features/ledger/ui/ledger_screen.dart';
import 'package:money_lending/features/record_entry/ui/add_edit_record_sheet.dart';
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

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late AppDatabase db;
  late Directory tempDir;

  setUp(() async {
    Clock.reset();
    Clock.setTestDateTime(DateTime(2026, 9, 20, 10, 0, 0));
    tempDir = await Directory.systemTemp.createTemp('ml_ux_link_');
    db = AppDatabase.inMemory();
    ensureAppLaunchersRegistered();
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
    String initialLocation = '/ledger',
    Size size = const Size(390, 844),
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
          themeMode: ThemeMode.light,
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

  test(
    'AppTheme uses smooth GPU AppSlideFadePageTransitionsBuilder on Android and Windows',
    () {
      final builders = AppTheme.lightTheme.pageTransitionsTheme.builders;
      expect(
        builders[TargetPlatform.android],
        isA<AppSlideFadePageTransitionsBuilder>(),
      );
      expect(
        builders[TargetPlatform.windows],
        isA<AppSlideFadePageTransitionsBuilder>(),
      );
    },
  );

  testWidgets(
    'Modern parallax route transition and dialog scale-fade transition work cleanly',
    (tester) async {
      final controller = AnimationController(
        vsync: const TestVSync(),
        duration: AppTokens.durationRouteEnter,
        value: 0.5,
      );
      final secondary = AnimationController(
        vsync: const TestVSync(),
        duration: AppTokens.durationRouteEnter,
        value: 0.4,
      );
      addTearDown(controller.dispose);
      addTearDown(secondary.dispose);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Builder(
            builder: (context) => Column(
              children: [
                KeyedSubtree(
                  key: const Key('route_transition_probe'),
                  child: buildSmoothRouteTransition(
                    context,
                    controller,
                    secondary,
                    const Text('TransitionChild'),
                  ),
                ),
                ElevatedButton(
                  key: const Key('open_modern_dialog_btn'),
                  onPressed: () => showAppDialog<void>(
                    context: context,
                    builder: (_) => const AlertDialog(
                      title: Text('Modern Dialog'),
                    ),
                  ),
                  child: const Text('Open'),
                ),
              ],
            ),
          ),
        ),
      );

      final probe = find.byKey(const Key('route_transition_probe'));
      expect(
        find.descendant(of: probe, matching: find.byType(SlideTransition)),
        findsNWidgets(2),
      );
      expect(
        find.descendant(of: probe, matching: find.byType(FadeTransition)),
        findsNothing,
      );

      await tester.tap(find.byKey(const Key('open_modern_dialog_btn')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 80));
      expect(find.text('Modern Dialog'), findsOneWidget);
      expect(find.byType(ScaleTransition), findsWidgets);
    },
  );

  testWidgets(
    'Borrow from Lender linked picker shows Linked badge + searchable filter',
    (tester) async {
      final (container, router) = await pumpApp(tester);
      try {
        final bRepo = container.read(borrowerRepositoryProvider);
        final lRepo = container.read(lenderRepositoryProvider);
        final rRepo = container.read(recordRepositoryProvider);

        final b1 = await bRepo.insertBorrowerWithSequence(name: 'Ramesh Patil');
        final b2 = await bRepo.insertBorrowerWithSequence(name: 'Sita Verma');
        final b3 = await bRepo.insertBorrowerWithSequence(name: 'Kiran Joshi');
        final b4 = await bRepo.insertBorrowerWithSequence(name: 'Mohan Rao');
        final lender = await lRepo.insertLenderWithSequence(
          lenderType: LenderType.institution,
          name: 'Surya Finance',
          institutionDetails: 'Branch 1',
        );

        final rec1 = await rRepo.insertRecordWithSequence(
          RecordDraft(
            type: RecordType.borrower,
            borrowerId: b1.id,
            startDate: const DateOnly(2026, 8, 1),
            principalAmount: const Money(1000000),
            interestRate: 200,
          ),
          const [],
        );
        await rRepo.insertRecordWithSequence(
          RecordDraft(
            type: RecordType.borrower,
            borrowerId: b2.id,
            startDate: const DateOnly(2026, 8, 2),
            principalAmount: const Money(1500000),
            interestRate: 200,
          ),
          const [],
        );
        await rRepo.insertRecordWithSequence(
          RecordDraft(
            type: RecordType.borrower,
            borrowerId: b3.id,
            startDate: const DateOnly(2026, 8, 3),
            principalAmount: const Money(2000000),
            interestRate: 200,
          ),
          const [],
        );
        await rRepo.insertRecordWithSequence(
          RecordDraft(
            type: RecordType.borrower,
            borrowerId: b4.id,
            startDate: const DateOnly(2026, 8, 4),
            principalAmount: const Money(2500000),
            interestRate: 200,
          ),
          const [],
        );

        // Link rec1 to a Lender record
        final linkedL = await rRepo.insertRecordWithSequence(
          RecordDraft(
            type: RecordType.lender,
            lenderId: lender.id,
            linkedRecordId: rec1.id,
            startDate: const DateOnly(2026, 8, 5),
            principalAmount: const Money(500000),
            interestRate: 100,
          ),
          const [],
        );

        final ctx = tester.element(find.byType(LedgerScreen));
        unawaited(
          AddEditRecordBottomSheet.show(ctx, initialType: RecordType.lender),
        );
        await _pumpUntilSettled(tester);

        await tester.ensureVisible(
          find.byKey(const Key('linked_borrower_record_dropdown')),
        );
        await _pumpUntilSettled(tester);
        await tester.tap(
          find.byKey(const Key('linked_borrower_record_dropdown')),
        );
        await _pumpUntilSettled(tester);

        // Already-linked borrower record displays 'Linked' badge & Lender info
        expect(find.text('Linked'), findsOneWidget);
        expect(
          find.textContaining('Linked to Surya Finance (${linkedL.transactionId})'),
          findsOneWidget,
        );

        // Search bar appears (>3 records) and filters options inside modal
        final searchField = find.byKey(const Key('select_picker_search_field'));
        expect(searchField, findsOneWidget);
        await tester.enterText(searchField, 'Sita');
        await _pumpUntilSettled(tester);
        expect(find.textContaining('Sita Verma ·'), findsOneWidget);
        expect(find.textContaining('Mohan Rao ·'), findsNothing);
      } finally {
        await cleanupApp(tester, container, router);
      }
    },
  );

  testWidgets(
    'Keyboard Done/Enter closes keyboard only and never closes Record Entry modal',
    (tester) async {
      final (container, router) = await pumpApp(tester);
      try {
        final bRepo = container.read(borrowerRepositoryProvider);
        await bRepo.insertBorrowerWithSequence(name: 'Ramesh');

        final ctx = tester.element(find.byType(LedgerScreen));
        unawaited(
          AddEditRecordBottomSheet.show(ctx, initialType: RecordType.borrower),
        );
        await _pumpUntilSettled(tester);

        // Select borrower so all required fields will become valid
        await tester.tap(find.textContaining('Ramesh').first);
        await _pumpUntilSettled(tester);

        final principalField =
            find.byKey(const Key('record_principal_field'));
        await tester.ensureVisible(principalField);
        await _pumpUntilSettled(tester);
        await tester.tap(principalField);
        await _pumpUntilSettled(tester);
        await tester.enterText(principalField, '12000');
        await _pumpUntilSettled(tester);

        final rateField =
            find.byKey(const Key('record_interest_rate_field'));
        await tester.ensureVisible(rateField);
        await _pumpUntilSettled(tester);
        await tester.tap(rateField);
        await _pumpUntilSettled(tester);
        await tester.enterText(rateField, '2');
        await _pumpUntilSettled(tester);

        // Trigger both Done action and Enter key — sheet MUST remain open!
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await _pumpUntilSettled(tester);
        expect(find.byType(AddEditRecordBottomSheet), findsOneWidget);

        await tester.tap(rateField);
        await _pumpUntilSettled(tester);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await _pumpUntilSettled(tester);
        expect(find.byType(AddEditRecordBottomSheet), findsOneWidget);

        // Record should NOT have been saved yet
        expect(
          await container.read(recordRepositoryProvider).getAllActiveRecordsOnce(),
          isEmpty,
        );
      } finally {
        await cleanupApp(tester, container, router);
      }
    },
  );

  testWidgets(
    'Ledger Lenders view & Parties detail screens show party and linked names cleanly',
    (tester) async {
      final (container, router) = await pumpApp(tester);
      try {
        final bRepo = container.read(borrowerRepositoryProvider);
        final lRepo = container.read(lenderRepositoryProvider);
        final rRepo = container.read(recordRepositoryProvider);

        final borrower =
            await bRepo.insertBorrowerWithSequence(name: 'Anita Sharma');
        final lender = await lRepo.insertLenderWithSequence(
          lenderType: LenderType.individual,
          name: 'Vikram Capital',
        );

        final bRec = await rRepo.insertRecordWithSequence(
          RecordDraft(
            type: RecordType.borrower,
            borrowerId: borrower.id,
            startDate: const DateOnly(2026, 8, 1),
            principalAmount: const Money(1000000),
            interestRate: 200,
          ),
          const [],
        );
        final lRec = await rRepo.insertRecordWithSequence(
          RecordDraft(
            type: RecordType.lender,
            lenderId: lender.id,
            linkedRecordId: bRec.id,
            startDate: const DateOnly(2026, 8, 5),
            principalAmount: const Money(500000),
            interestRate: 100,
          ),
          const [],
        );

        // 1. Ledger -> Lenders filter shows Lender name AND Linked borrower name
        await _pumpUntilSettled(tester);
        await tester.tap(find.text('Lenders'));
        await _pumpUntilSettled(tester);

        expect(find.text('Vikram Capital'), findsOneWidget);
        expect(
          find.byKey(ValueKey('ledger_row_linked_borrower_${lRec.id}')),
          findsOneWidget,
        );
        expect(
          find.text('Linked borrower: Anita Sharma · ${bRec.transactionId}'),
          findsOneWidget,
        );

        // Searching borrower name in Lenders filter finds the linked Lender record
        await tester.enterText(
          find.byKey(const Key('ledger_search_field')),
          'Anita',
        );
        await _pumpUntilSettled(tester);
        expect(find.text('Vikram Capital'), findsOneWidget);

        // 2. Parties -> Lender detail shows Lender name + Linked borrower name on record card
        router.go('/lender/${lender.id}');
        await _pumpUntilSettled(tester);
        expect(
          find.text('Vikram Capital · ${lRec.transactionId}'),
          findsOneWidget,
        );
        expect(
          find.byKey(ValueKey('lender_record_linked_borrower_${lRec.id}')),
          findsOneWidget,
        );
        expect(
          find.text('Linked borrower: Anita Sharma · ${bRec.transactionId}'),
          findsOneWidget,
        );

        // 3. Parties -> Borrower detail shows Borrower name + Linked lender name on record card
        router.go('/borrower/${borrower.id}');
        await _pumpUntilSettled(tester);
        expect(
          find.text('Anita Sharma · ${bRec.transactionId}'),
          findsOneWidget,
        );
        expect(
          find.byKey(ValueKey('borrower_record_linked_lender_${bRec.id}')),
          findsOneWidget,
        );
        expect(
          find.text('Linked lender: Vikram Capital · ${lRec.transactionId}'),
          findsOneWidget,
        );

        // 4. Record detail shows clickable linked borrower / lender link button
        router.go('/record/${lRec.id}');
        await _pumpUntilSettled(tester);
        expect(
          find.byKey(const Key('record_detail_linked_borrower_btn')),
          findsOneWidget,
        );
      } finally {
        await cleanupApp(tester, container, router);
      }
    },
  );

  testWidgets(
    'Ledger & Parties show date spans and toggle Newest <-> Oldest cleanly',
    (tester) async {
      final (container, router) = await pumpApp(tester);
      try {
        final bRepo = container.read(borrowerRepositoryProvider);
        final rRepo = container.read(recordRepositoryProvider);

        final oldBorrower =
            await bRepo.insertBorrowerWithSequence(name: 'Early Party');
        final newBorrower =
            await bRepo.insertBorrowerWithSequence(name: 'Recent Party');

        final rOld = await rRepo.insertRecordWithSequence(
          RecordDraft(
            type: RecordType.borrower,
            borrowerId: oldBorrower.id,
            startDate: const DateOnly(2026, 7, 1),
            principalAmount: const Money(500000),
            interestRate: 200,
          ),
          const [],
        );
        final rNew = await rRepo.insertRecordWithSequence(
          RecordDraft(
            type: RecordType.borrower,
            borrowerId: newBorrower.id,
            startDate: const DateOnly(2026, 8, 1),
            principalAmount: const Money(700000),
            interestRate: 200,
          ),
          const [],
        );
        final rNewer = await rRepo.insertRecordWithSequence(
          RecordDraft(
            type: RecordType.borrower,
            borrowerId: newBorrower.id,
            startDate: const DateOnly(2026, 9, 10),
            principalAmount: const Money(900000),
            interestRate: 200,
          ),
          const [],
        );

        await _pumpUntilSettled(tester);

        // Ledger shows date span ('→ Ongoing') and sorts newest first by default
        expect(find.text('→ Ongoing'), findsWidgets);
        final newLedgerDy =
            tester.getTopLeft(find.byKey(ValueKey('ledger_row_${rNewer.id}'))).dy;
        final oldLedgerDy =
            tester.getTopLeft(find.byKey(ValueKey('ledger_row_${rOld.id}'))).dy;
        expect(newLedgerDy, lessThan(oldLedgerDy));

        // Toggle Ledger sort -> Oldest puts older record first
        await tester.tap(find.byKey(const Key('ledger_sort_toggle_chip')));
        await _pumpUntilSettled(tester);
        expect(find.text('Oldest'), findsOneWidget);
        final oldAfterDy =
            tester.getTopLeft(find.byKey(ValueKey('ledger_row_${rOld.id}'))).dy;
        final newAfterDy =
            tester.getTopLeft(find.byKey(ValueKey('ledger_row_${rNewer.id}'))).dy;
        expect(oldAfterDy, lessThan(newAfterDy));

        // Parties screen sorts newest-activity party first & shows newest-to-first date span
        router.go('/borrowers');
        await _pumpUntilSettled(tester);

        expect(
          find.byKey(ValueKey('borrower_row_dates_${newBorrower.id}')),
          findsOneWidget,
        );
        expect(
          find.textContaining('Newest: 10 September 2026 · First: 1 August 2026'),
          findsOneWidget,
        );
        final recentPartyDy =
            tester.getTopLeft(find.byKey(ValueKey('borrower_row_${newBorrower.id}'))).dy;
        final earlyPartyDy =
            tester.getTopLeft(find.byKey(ValueKey('borrower_row_${oldBorrower.id}'))).dy;
        expect(recentPartyDy, lessThan(earlyPartyDy));

        // Flip Parties sort -> Oldest → Newest
        await tester.tap(find.byKey(const Key('borrowers_sort_toggle_chip')));
        await _pumpUntilSettled(tester);
        final earlyAfterDy =
            tester.getTopLeft(find.byKey(ValueKey('borrower_row_${oldBorrower.id}'))).dy;
        final recentAfterDy =
            tester.getTopLeft(find.byKey(ValueKey('borrower_row_${newBorrower.id}'))).dy;
        expect(earlyAfterDy, lessThan(recentAfterDy));

        // Sanity keep rNew referenced
        expect(rNew.transactionId, isNotEmpty);
      } finally {
        await cleanupApp(tester, container, router);
      }
    },
  );

  testWidgets(
    'Reports Borrowers & Lenders show summary cards and To collect / To pay labels',
    (tester) async {
      final (container, router) =
          await pumpApp(tester, initialLocation: '/reports');
      try {
        final bRepo = container.read(borrowerRepositoryProvider);
        final lRepo = container.read(lenderRepositoryProvider);
        final rRepo = container.read(recordRepositoryProvider);

        final borrower =
            await bRepo.insertBorrowerWithSequence(name: 'Neha Kulkarni');
        final lender = await lRepo.insertLenderWithSequence(
          lenderType: LenderType.institution,
          name: 'Axis Co-op',
          institutionDetails: 'Main Branch',
        );

        await rRepo.insertRecordWithSequence(
          RecordDraft(
            type: RecordType.borrower,
            borrowerId: borrower.id,
            startDate: const DateOnly(2026, 8, 1),
            principalAmount: const Money(1000000),
            interestRate: 200,
          ),
          const [],
        );
        await rRepo.insertRecordWithSequence(
          RecordDraft(
            type: RecordType.lender,
            lenderId: lender.id,
            startDate: const DateOnly(2026, 8, 5),
            principalAmount: const Money(400000),
            interestRate: 100,
          ),
          const [],
        );
        await _pumpUntilSettled(tester);

        // Borrowers tab
        await tester.ensureVisible(find.byKey(const Key('reports_tab_borrowers')));
        await _pumpUntilSettled(tester);
        await tester.tap(find.byKey(const Key('reports_tab_borrowers')));
        await _pumpUntilSettled(tester);
        expect(
          find.byKey(const Key('reports_borrowers_summary_card')),
          findsOneWidget,
        );
        expect(find.text('Total due from borrowers'), findsOneWidget);
        expect(find.text('To collect'), findsOneWidget);

        // Lenders tab
        await tester.ensureVisible(find.byKey(const Key('reports_tab_lenders')));
        await _pumpUntilSettled(tester);
        await tester.tap(find.byKey(const Key('reports_tab_lenders')));
        await _pumpUntilSettled(tester);
        expect(
          find.byKey(const Key('reports_lenders_summary_card')),
          findsOneWidget,
        );
        expect(find.text('Total due to lenders'), findsOneWidget);
        expect(find.text('To pay'), findsOneWidget);
      } finally {
        await cleanupApp(tester, container, router);
      }
    },
  );

  testWidgets(
    'Amount field keeps focus and stays visible when soft keyboard viewInsets animate open',
    (tester) async {
      final (container, router) = await pumpApp(
        tester,
        size: const Size(390, 844),
      );
      addTearDown(tester.view.resetViewInsets);
      try {
        final ctx = tester.element(find.byType(LedgerScreen));
        unawaited(
          AddEditRecordBottomSheet.show(ctx, initialType: RecordType.borrower),
        );
        await _pumpUntilSettled(tester);

        final principalField =
            find.byKey(const Key('record_principal_field'));
        await tester.ensureVisible(principalField);
        await _pumpUntilSettled(tester);
        await tester.tap(principalField);
        await _pumpUntilSettled(tester);

        final editableFinder = find.descendant(
          of: principalField,
          matching: find.byType(EditableText),
        );
        final stateBefore = tester.state<EditableTextState>(editableFinder);
        expect(stateBefore.widget.focusNode.hasFocus, isTrue);

        // Simulate Android soft keyboard opening past 480 dp remaining height
        tester.view.viewInsets = const FakeViewPadding(bottom: 380);
        await _pumpUntilSettled(tester);

        final stateAfter = tester.state<EditableTextState>(editableFinder);
        expect(identical(stateBefore, stateAfter), isTrue);
        expect(stateAfter.widget.focusNode.hasFocus, isTrue);

        await tester.ensureVisible(principalField);
        await _pumpUntilSettled(tester);
        expect(tester.getRect(principalField).bottom, lessThanOrEqualTo(844 - 380 + 4.0));

        await tester.enterText(principalField, '5000');
        await _pumpUntilSettled(tester);
        expect(stateAfter.textEditingValue.text, '5000');
      } finally {
        await cleanupApp(tester, container, router);
      }
    },
  );

  testWidgets(
    'Ledger cards show elapsed & charged months, paid amount, past-end-date badge & clear filters CTA',
    (tester) async {
      final (container, router) = await pumpApp(
        tester,
        size: const Size(390, 844),
      );
      try {
        final bRepo = container.read(borrowerRepositoryProvider);
        final rRepo = container.read(recordRepositoryProvider);
        final borrower = await bRepo.insertBorrowerWithSequence(
          name: 'Kavita Deshmukh',
        );
        final bRec = await rRepo.insertRecordWithSequence(
          RecordDraft(
            type: RecordType.borrower,
            borrowerId: borrower.id,
            startDate: const DateOnly(2026, 8, 3),
            endDate: const DateOnly(2026, 9, 10),
            principalAmount: const Money(1000000),
            interestRate: 200,
          ),
          const [],
        );
        final bRecOngoing = await rRepo.insertRecordWithSequence(
          RecordDraft(
            type: RecordType.borrower,
            borrowerId: borrower.id,
            startDate: const DateOnly(2026, 8, 3),
            principalAmount: const Money(500000),
            interestRate: 200,
          ),
          const [],
        );
        await rRepo.addPayment(
          recordId: bRec.id,
          amount: const Money(100000), // ₹1,000 paid
          date: const DateOnly(2026, 9, 5),
          loadedUpdatedAt: bRec.updatedAt,
          today: const DateOnly(2026, 9, 20),
        );
        await _pumpUntilSettled(tester);

        expect(
          find.byKey(ValueKey('ledger_row_${bRec.id}')),
          findsOneWidget,
        );
        expect(find.text(AppText.filterAllTypes), findsNothing);
        expect(find.text(AppText.filterAllStatuses), findsNothing);
        expect(find.textContaining(bRec.transactionId), findsNothing);
        expect(find.textContaining(borrower.displayId), findsNothing);
        expect(
          find.byKey(ValueKey('ledger_row_period_${bRec.id}')),
          findsOneWidget,
        );
        expect(
          find.text(
            AppText.formatLedgerPeriodSummary(
              const RecordPeriod(
                opening: ElapsedPeriod(months: 1, days: 7),
                openingHalfMonths: 3,
              ),
            ),
          ),
          findsOneWidget,
        );
        expect(
          find.text(
            AppText.formatLedgerPeriodSummary(
              const RecordPeriod(
                opening: ElapsedPeriod(months: 1, days: 17),
                openingHalfMonths: 4,
              ),
            ),
          ),
          findsOneWidget,
        );
        expect(
          find.byKey(ValueKey('ledger_row_${bRecOngoing.id}')),
          findsOneWidget,
        );
        expect(
          find.byKey(ValueKey('ledger_row_overdue_${bRec.id}')),
          findsOneWidget,
        );
        expect(find.text(AppText.badgePastEndDateShort), findsOneWidget);
        expect(
          find.byKey(ValueKey('ledger_row_paid_${bRec.id}')),
          findsOneWidget,
        );
        expect(find.textContaining(AppText.reportColToCollect), findsWidgets);

        // Search with no matches -> Clear filters CTA restores the list
        await tester.enterText(
          find.byKey(const Key('ledger_search_field')),
          'NoSuchBorrower999',
        );
        await _pumpUntilSettled(tester);
        expect(find.byKey(const Key('ledger_clear_filters_btn')), findsOneWidget);

        await tester.tap(find.byKey(const Key('ledger_clear_filters_btn')));
        await _pumpUntilSettled(tester);
        expect(
          find.byKey(ValueKey('ledger_row_${bRec.id}')),
          findsOneWidget,
        );
        expect(find.text(AppText.filterAllTypes), findsNothing);
        expect(find.text(AppText.filterAllStatuses), findsNothing);
        expect(find.textContaining(bRec.transactionId), findsNothing);
        expect(find.textContaining(borrower.displayId), findsNothing);
      } finally {
        await cleanupApp(tester, container, router);
      }
    },
  );

  testWidgets(
    'Parties Active-only filter, Party Detail period & pre-selected Lend CTA, and RecordDetail inline Advance CTA',
    (tester) async {
      final (container, router) = await pumpApp(
        tester,
        initialLocation: '/borrowers',
        size: const Size(390, 844),
      );
      try {
        final bRepo = container.read(borrowerRepositoryProvider);
        final rRepo = container.read(recordRepositoryProvider);
        final activeBorrower = await bRepo.insertBorrowerWithSequence(
          name: 'Meena Joshi',
        );
        final idleBorrower = await bRepo.insertBorrowerWithSequence(
          name: 'Settled Only Party',
        );
        final bRec = await rRepo.insertRecordWithSequence(
          RecordDraft(
            type: RecordType.borrower,
            borrowerId: activeBorrower.id,
            startDate: const DateOnly(2026, 8, 3),
            principalAmount: const Money(1000000),
            interestRate: 200,
          ),
          const [],
        );
        await _pumpUntilSettled(tester);

        // Both borrowers visible, "+ Borrower" button shown
        expect(
          find.descendant(
            of: find.byKey(const Key('borrowers_new_btn')),
            matching: find.text(AppText.reportColBorrower),
          ),
          findsOneWidget,
        );
        expect(
          find.byKey(ValueKey('borrower_row_${activeBorrower.id}')),
          findsOneWidget,
        );
        expect(
          find.byKey(ValueKey('borrower_row_${idleBorrower.id}')),
          findsOneWidget,
        );

        // Toggle Active only hides idleBorrower
        await tester.tap(find.byKey(const Key('borrowers_active_only_chip')));
        await _pumpUntilSettled(tester);
        expect(
          find.byKey(ValueKey('borrower_row_${activeBorrower.id}')),
          findsOneWidget,
        );
        expect(
          find.byKey(ValueKey('borrower_row_${idleBorrower.id}')),
          findsNothing,
        );

        // Navigate to Borrower Detail: shows period badge on record card + Lend money CTA
        router.go('/borrower/${activeBorrower.id}');
        await _pumpUntilSettled(tester);
        expect(
          find.byKey(ValueKey('borrower_record_period_${bRec.id}')),
          findsOneWidget,
        );
        expect(
          find.text(
            AppText.formatLedgerPeriodSummary(
              const RecordPeriod(
                opening: ElapsedPeriod(months: 1, days: 17),
                openingHalfMonths: 4,
              ),
            ),
          ),
          findsOneWidget,
        );

        // Tapping Lend money pre-selects activeBorrower in New Record Sheet
        await tester.tap(find.byKey(const Key('borrower_detail_new_record_btn')));
        await _pumpUntilSettled(tester);
        expect(find.textContaining('Meena Joshi'), findsWidgets);
        expect(find.text(AppText.recordFooterMissingAmount), findsOneWidget);
        await tester.tap(find.byKey(const Key('record_cancel_btn')));
        await _pumpUntilSettled(tester);

        // Navigate to Record Detail: shows inline Add advance button + empty hint
        router.go('/record/${bRec.id}');
        await _pumpUntilSettled(tester);
        expect(
          find.byKey(const Key('record_detail_inline_add_advance_btn')),
          findsOneWidget,
        );
        expect(find.text(AppText.noAdvancesYet), findsOneWidget);
      } finally {
        await cleanupApp(tester, container, router);
      }
    },
  );
}
