import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:money_lending/app/app_launchers.dart';
import 'package:money_lending/app/router.dart';
import 'package:money_lending/core/clock/clock.dart';
import 'package:money_lending/core/data/database/database.dart' show AppDatabase;
import 'package:money_lending/core/data/providers/repository_providers.dart';
import 'package:money_lending/core/domain/advance.dart';
import 'package:money_lending/core/domain/app_settings.dart';
import 'package:money_lending/core/domain/date_only.dart';
import 'package:money_lending/core/domain/enums.dart';
import 'package:money_lending/core/domain/ledger_record.dart';
import 'package:money_lending/core/domain/money.dart';
import 'package:money_lending/core/domain/party.dart';
import 'package:money_lending/core/domain/period.dart';
import 'package:money_lending/core/domain/record_draft.dart';
import 'package:money_lending/core/domain/record_type.dart';
import 'package:money_lending/core/domain/risk.dart';
import 'package:money_lending/core/pdf/package_pdf_generator.dart';
import 'package:money_lending/core/pdf/pdf_text_rasterizer.dart';
import 'package:money_lending/core/pdf/pdf_view_models.dart';
import 'package:money_lending/core/platform/platform_interfaces.dart';
import 'package:money_lending/core/platform/platform_providers.dart';
import 'package:money_lending/core/ui/app_text.dart';
import 'package:money_lending/core/ui/app_ui.dart';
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

ItemDraft _goldDraft(
  String name, {
  int weightMg = 10000, // 10.0 g
  int purityBp = 9000, // 90%
  Money rate = const Money(800000), // ₹8,000/g -> value ₹72,000
  int lendPercentageBp = 7500, // 75% -> lendable ₹54,000
}) {
  const value = Money(7200000);
  const lendable = Money(5400000);
  return ItemDraft(
    name: name,
    itemCategory: 'Gold',
    weightMg: weightMg,
    purityBp: purityBp,
    rate: rate,
    itemValue: value,
    lendPercentageBp: lendPercentageBp,
    lendableAmount: lendable,
  );
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late AppDatabase db;
  late Directory tempDir;

  setUp(() async {
    Clock.reset();
    Clock.setTestDateTime(DateTime(2026, 9, 20, 10, 0, 0));
    tempDir = await Directory.systemTemp.createTemp('ml_rev643_e2_');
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
    Size size = const Size(1280, 900),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWith((ref) => db),
        imagesRootPathProvider.overrideWithValue(p.join(tempDir.path, 'images')),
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

  group('Rev 6.43 Batch E2 Gates (D92, D94, D96, D98, D100)', () {
    testWidgets(
      'New record over-lendable Save anyway dialog, AddAdvanceDialog headroom/Add anyway, pre-payment split confirm, D98 refund block & Edit Sheet Opening amount',
      (tester) async {
        final (container, router) = await pumpApp(tester);
        try {
          final bRepo = container.read(borrowerRepositoryProvider);
          final rRepo = container.read(recordRepositoryProvider);
          final rateRepo = container.read(itemRateRepositoryProvider);

          await rateRepo.upsertRate(
            const ItemRate(
              id: 'rate-gold-1',
              itemCategory: 'Gold',
              ratePerUnit: Money(800000), // ₹8,000/g -> lendable ₹54,000
              effectiveDate: DateOnly(2026, 9, 20),
              updatedAt: 1000,
            ),
          );
          final borrower = await bRepo.insertBorrowerWithSequence(name: 'Meera');

          // 1. New record over lendable value triggers "Above lendable value" / "Save anyway"
          // ignore: unawaited_futures
          AddEditRecordBottomSheet.show(
            tester.element(find.byType(Scaffold).first),
            initialType: RecordType.borrower,
          );
          await _pumpUntilSettled(tester);

          // Select borrower (picker starts expanded when no party is selected)
          final borrowerOption = find.byKey(ValueKey('party_option_${borrower.id}'));
          await tester.ensureVisible(borrowerOption);
          await _pumpUntilSettled(tester);
          await tester.tap(borrowerOption);
          await _pumpUntilSettled(tester);

          // Add an item worth lendable ₹54,000
          await tester.ensureVisible(find.byKey(const Key('item_name_field')));
          await tester.enterText(
            find.byKey(const Key('item_name_field')),
            'Gold Bangle',
          );
          await tester.ensureVisible(find.byKey(const Key('item_weight_field')));
          await tester.enterText(
            find.byKey(const Key('item_weight_field')),
            '10',
          );
          await tester.ensureVisible(find.byKey(const Key('item_purity_field')));
          await tester.enterText(
            find.byKey(const Key('item_purity_field')),
            '90',
          );
          await tester.ensureVisible(
            find.byKey(const Key('item_lend_percent_field')),
          );
          await tester.enterText(
            find.byKey(const Key('item_lend_percent_field')),
            '75',
          );
          await _pumpUntilSettled(tester);
          await tester.ensureVisible(
            find.byKey(const Key('item_subform_commit_btn')),
          );
          await tester.tap(find.byKey(const Key('item_subform_commit_btn')));
          await _pumpUntilSettled(tester);

          // Enter principal ₹60,000 (> ₹54,000 lendable) + rate 2% -> Save -> shows Above lendable value dialog
          await tester.ensureVisible(
            find.byKey(const Key('record_principal_field')),
          );
          await tester.enterText(
            find.byKey(const Key('record_principal_field')),
            '60000',
          );
          await tester.ensureVisible(
            find.byKey(const Key('record_interest_rate_field')),
          );
          await tester.enterText(
            find.byKey(const Key('record_interest_rate_field')),
            '2',
          );
          await _pumpUntilSettled(tester);
          await tester.tap(find.byKey(const Key('record_save_btn')));
          await _pumpUntilSettled(tester);

          expect(find.text(AppText.newRecordOverLendableTitle), findsOneWidget);
          await tester.tap(find.byKey(const Key('over_lendable_save_anyway_btn')));
          await _pumpUntilSettled(tester);

          final created = (await rRepo.getAllActiveRecordsOnce()).single;
          expect(created.principalAmount, const Money(6000000));

          // 2. Open RecordDetail -> AddAdvanceDialog shows headroom & "Add anyway" when over lendable
          router.go('/record/${created.id}');
          await _pumpUntilSettled(tester);

          await tester.tap(find.byKey(const Key('record_detail_add_advance_btn')));
          await _pumpUntilSettled(tester);
          expect(find.byKey(const Key('add_advance_dialog')), findsOneWidget);
          expect(find.byKey(const Key('advance_headroom_text')), findsOneWidget);
          expect(find.textContaining('Lendable today'), findsOneWidget);

          await tester.enterText(find.byKey(const Key('advance_amount_field')), '5000');
          await _pumpUntilSettled(tester);
          expect(find.byKey(const Key('advance_over_lendable_warning')), findsOneWidget);
          expect(find.text(AppText.actionAddAnyway), findsOneWidget);

          await tester.tap(find.byKey(const Key('advance_save_btn')));
          await _pumpUntilSettled(tester);

          // Detail now shows Advances (1), advance row, Opening amount + Total principal summary
          expect(find.text(AppText.formatAdvancesHeading(1)), findsOneWidget);
          expect(find.byKey(const Key('record_detail_advances_summary')), findsOneWidget);
          expect(find.byKey(const Key('record_detail_total_principal')), findsOneWidget);
          expect(find.textContaining('₹65,000.00'), findsWidgets);

          // 3. Edit sheet on record with advance shows "Opening amount", summary text & locked date hint
          await tester.tap(find.byKey(const Key('record_detail_edit_btn')));
          await _pumpUntilSettled(tester);
          expect(find.text('${AppText.fieldOpeningAmount} *'), findsOneWidget);
          expect(find.byKey(const Key('edit_advances_summary_text')), findsOneWidget);
          expect(find.text(AppText.dateLockedWithAdvancesHint), findsOneWidget);
          await tester.tap(find.byKey(const Key('record_cancel_btn')));
          await _pumpUntilSettled(tester);

          // 4. Add a pre-dated advance on a record with a later payment & refund:
          //    - Create overpayment legally by editing principal down after full payment
          //    - D98 blocks an advance large enough to break the refund dependency
          //    - smaller advance triggers pre-payment split recalculation confirmation!
          final bRec2 = await rRepo.insertRecordWithSequence(
            RecordDraft(
              type: RecordType.borrower,
              borrowerId: borrower.id,
              startDate: const DateOnly(2026, 7, 1),
              principalAmount: const Money(200000), // ₹2,000 @ 0%
              interestRate: 0,
            ),
            const [],
          );
          final p1 = await rRepo.addPayment(
            recordId: bRec2.id,
            amount: const Money(200000), // pays ₹2,000 in full
            date: const DateOnly(2026, 8, 1),
            loadedUpdatedAt: bRec2.updatedAt,
            today: const DateOnly(2026, 9, 20),
          );
          final afterP1 = (await rRepo.getRecordById(bRec2.id))!;
          final editedBRec2 = await rRepo.updateRecord(
            bRec2.id,
            RecordDraft(
              type: RecordType.borrower,
              borrowerId: borrower.id,
              startDate: const DateOnly(2026, 7, 1),
              principalAmount: const Money(150000), // lowers to ₹1,500 -> ₹500 overpayment
              interestRate: 0,
            ),
            const [],
            loadedUpdatedAt: afterP1.updatedAt,
          );
          await rRepo.addPayment(
            recordId: bRec2.id,
            amount: const Money(-40000), // ₹400 refund (leaves ₹100 buffer)
            date: const DateOnly(2026, 8, 15),
            loadedUpdatedAt: editedBRec2.updatedAt,
            today: const DateOnly(2026, 9, 20),
          );
          expect(p1.amount, const Money(200000));

          router.go('/record/${bRec2.id}');
          await _pumpUntilSettled(tester);
          await tester.tap(find.byKey(const Key('record_detail_add_advance_btn')));
          await _pumpUntilSettled(tester);

          // Advance dated 01/07/2026 (before payment + refund)
          final advDateTf = find.descendant(
            of: find.byKey(const Key('advance_date_field')),
            matching: find.byType(AppTextField),
          );
          await tester.tap(advDateTf);
          await tester.pump();
          await tester.enterText(advDateTf, '01/07/2026');
          await _pumpUntilSettled(tester);

          // ₹200 advance leaves ₹1,700 principal vs ₹2,000 paid -> ₹300 overpayment < ₹400 refund -> D98 block!
          await tester.enterText(find.byKey(const Key('advance_amount_field')), '200');
          await _pumpUntilSettled(tester);
          expect(find.textContaining('refund'), findsWidgets);
          expect(
            tester.widget<AppButton>(find.byKey(const Key('advance_save_btn'))).enabled,
            isFalse,
          );

          // ₹50 advance keeps ₹1,550 principal vs ₹2,000 paid -> ₹450 > ₹400 refund -> allowed + prompts split confirm!
          await tester.enterText(find.byKey(const Key('advance_amount_field')), '50');
          await _pumpUntilSettled(tester);
          await tester.tap(find.byKey(const Key('advance_save_btn')));
          await _pumpUntilSettled(tester);
          expect(find.text(AppText.recalculateSplitsTitle), findsOneWidget);
          await tester.tap(find.byKey(const Key('advance_resplit_confirm_btn')));
          await _pumpUntilSettled(tester);

          final advToDelete = (await rRepo.getRecordById(bRec2.id))!.advances.single;
          expect(advToDelete.amount, const Money(5000));

          // Delete advance via UI confirmation button
          final delAdvBtn = find.byKey(ValueKey('delete_advance_btn_${advToDelete.id}'));
          await tester.ensureVisible(delAdvBtn);
          await _pumpUntilSettled(tester);
          await tester.tap(delAdvBtn);
          await _pumpUntilSettled(tester);
          await tester.tap(find.byKey(const Key('delete_advance_confirm_btn')));
          await _pumpUntilSettled(tester);
          expect((await rRepo.getRecordById(bRec2.id))!.advances, isEmpty);
        } finally {
          await cleanupApp(tester, container, router);
        }
      },
    );

    testWidgets(
      'RecordDetailScreen + SettleDialog: D96 Linked Lender section/banner/deal-closed, upfront pledge block, non-blocking open-lender notice, Lender link line & D100 period lines',
      (tester) async {
        final (container, router) = await pumpApp(tester);
        try {
          final bRepo = container.read(borrowerRepositoryProvider);
          final lRepo = container.read(lenderRepositoryProvider);
          final rRepo = container.read(recordRepositoryProvider);

          final borrower = await bRepo.insertBorrowerWithSequence(name: 'Ramesh');
          final lender = await lRepo.insertLenderWithSequence(
            lenderType: LenderType.individual,
            name: 'Suresh Financier',
          );

          final bRec = await rRepo.insertRecordWithSequence(
            RecordDraft(
              type: RecordType.borrower,
              borrowerId: borrower.id,
              startDate: const DateOnly(2026, 7, 10),
              principalAmount: const Money(500000),
              interestRate: 200,
            ),
            [_goldDraft('Gold Chain')],
          );
          final pledgedItem = bRec.items.single;

          // Linked Lender L1 holding pledgedItem
          final lPledged = await rRepo.insertRecordWithSequence(
            RecordDraft(
              type: RecordType.lender,
              lenderId: lender.id,
              linkedRecordId: bRec.id,
              startDate: const DateOnly(2026, 7, 15),
              principalAmount: const Money(200000),
              interestRate: 150,
            ),
            [
              ItemDraft(
                name: pledgedItem.name,
                itemCategory: pledgedItem.itemCategory,
                weightMg: pledgedItem.weightMg,
                purityBp: pledgedItem.purityBp,
                rate: pledgedItem.rate,
                itemValue: pledgedItem.itemValue,
                lendPercentageBp: pledgedItem.lendPercentageBp,
                lendableAmount: pledgedItem.lendableAmount,
                sourceItemId: pledgedItem.id,
              ),
            ],
          );

          // Linked Lender L2 WITHOUT copied items (open after L1 settles)
          final lUnpledged = await rRepo.insertRecordWithSequence(
            RecordDraft(
              type: RecordType.lender,
              lenderId: lender.id,
              linkedRecordId: bRec.id,
              startDate: const DateOnly(2026, 7, 20),
              principalAmount: const Money(100000),
              interestRate: 150,
            ),
            const [],
          );

          // 1. Borrower detail shows D96 open-lenders banner, both linked lender rows & D100 period lines
          router.go('/record/${bRec.id}');
          await _pumpUntilSettled(tester);

          expect(find.byKey(const Key('record_detail_period_line')), findsOneWidget);
          expect(find.byKey(const Key('record_detail_charged_months_line')), findsOneWidget);
          expect(find.byKey(const Key('record_detail_open_lenders_banner')), findsOneWidget);
          expect(find.byKey(ValueKey('linked_lender_row_${lPledged.id}')), findsOneWidget);
          expect(find.byKey(ValueKey('linked_lender_row_${lUnpledged.id}')), findsOneWidget);

          // 2. SettleDialog upfront blocks when pledged item is out on L1 (hides date field, disables Settle)
          await tester.tap(find.byKey(const Key('record_detail_settle_btn')));
          await _pumpUntilSettled(tester);
          expect(find.byKey(const Key('settle_pledged_block_box')), findsOneWidget);
          expect(find.text(AppText.settleBlockedItemsPledgedTitle), findsOneWidget);
          expect(find.byKey(const Key('settle_date_field')), findsNothing);
          expect(
            tester.widget<AppButton>(find.byKey(const Key('settle_confirm_btn'))).enabled,
            isFalse,
          );

          // Tapping blocker row navigates to holding Lender record L1!
          await tester.tap(find.byKey(ValueKey('settle_pledge_blocker_${lPledged.id}')));
          await _pumpUntilSettled(tester);
          expect(find.text(lPledged.transactionId), findsWidgets);
          expect(find.byKey(const Key('record_detail_linked_borrower_btn')), findsOneWidget);
          expect(
            find.text(
              AppText.formatLinkedToBorrowerLine(bRec.transactionId, true, null),
            ),
            findsOneWidget,
          );

          // Settle L1 -> shows post-settle Deal still open toast!
          await tester.tap(find.byKey(const Key('record_detail_settle_btn')));
          await _pumpUntilSettled(tester);
          expect(find.byKey(const Key('settle_period_line')), findsOneWidget);
          expect(find.byKey(const Key('settle_charged_months_line')), findsOneWidget);
          await tester.tap(find.byKey(const Key('settle_confirm_btn')));
          await _pumpUntilSettled(tester);
          await tester.tap(find.byKey(const Key('settle_writeoff_confirm_btn')));
          await _pumpUntilSettled(tester);
          expect(
            find.text('${AppText.recordSettledMessage} ${AppText.dealStillOpenBorrowerActive}'),
            findsOneWidget,
          );

          // 3. Back on Borrower detail: item is no longer pledged, L2 is still open ->
          //    SettleDialog shows non-blocking amber notice & allows settling!
          router.go('/record/${bRec.id}');
          await _pumpUntilSettled(tester);
          await tester.tap(find.byKey(const Key('record_detail_settle_btn')));
          await _pumpUntilSettled(tester);

          expect(find.byKey(const Key('settle_pledged_block_box')), findsNothing);
          expect(find.byKey(const Key('settle_open_lenders_notice')), findsOneWidget);
          expect(
            tester.widget<AppButton>(find.byKey(const Key('settle_confirm_btn'))).enabled,
            isTrue,
          );
          await tester.tap(find.byKey(const Key('settle_confirm_btn')));
          await _pumpUntilSettled(tester);
          await tester.tap(find.byKey(const Key('settle_writeoff_confirm_btn')));
          await _pumpUntilSettled(tester);

          // Post-settle Borrower dialog with View lender records & Print receipt
          expect(find.byKey(const Key('post_settle_view_lenders_btn')), findsOneWidget);
          expect(find.byKey(const Key('post_settle_print_receipt_btn')), findsOneWidget);
          await tester.tap(find.byKey(const Key('post_settle_view_lenders_btn')));
          await _pumpUntilSettled(tester);

          // Settled Borrower with open L2 shows settled-open-lenders banner
          expect(find.byKey(const Key('record_detail_open_lenders_banner')), findsOneWidget);
          expect(find.byKey(const Key('record_detail_deal_closed_line')), findsNothing);

          // 4. Settle remaining L2 -> Borrower detail now shows Deal closed line!
          final latestL2 = (await rRepo.getRecordById(lUnpledged.id))!;
          await rRepo.settleRecord(
            latestL2.id,
            settledDate: const DateOnly(2026, 9, 20),
            loadedUpdatedAt: latestL2.updatedAt,
          );
          await _pumpUntilSettled(tester);
          expect(find.byKey(const Key('record_detail_open_lenders_banner')), findsNothing);
          expect(find.byKey(const Key('record_detail_deal_closed_line')), findsOneWidget);
        } finally {
          await cleanupApp(tester, container, router);
        }
      },
    );
  });

  group('Rev 6.43 Batch E2 PDF Gates (D92, D96 Privacy, D100)', () {
    test('Statement & Settlement Receipt ViewModels include D92 advances + D100 periods and leak zero D96 linked-lender info', () async {
      const today = DateOnly(2026, 9, 20);
      final settings = const AppSettings.defaults().copyWith(
        name: 'Shree Finance',
        phone: '9800011223',
        address: 'Pune',
      );
      const borrower = Borrower(
        id: 'b1',
        displayId: 'CUST26-27-01',
        name: 'Rani',
        createdAt: 1000,
        updatedAt: 1000,
      );
      const lender = Lender(
        id: 'l1',
        displayId: 'LEND26-27-01',
        name: 'SECRET_LENDER_NAME',
        lenderType: LenderType.individual,
        createdAt: 1000,
        updatedAt: 1000,
      );

      final bRecord = LedgerRecord(
        id: 'rec-b1',
        transactionId: 'TRAN072601',
        type: RecordType.borrower,
        borrowerId: borrower.id,
        startDate: const DateOnly(2026, 7, 10),
        principalAmount: const Money(100000), // ₹1,000 opening
        interestRate: 200,
        status: RecordStatus.settled,
        settledDate: const DateOnly(2026, 9, 20),
        createdAt: 1000,
        updatedAt: 1000,
        advances: const [
          Advance(
            id: 'adv1',
            recordId: 'rec-b1',
            advanceId: 'ADV082601',
            amount: Money(50000), // ₹500 advance
            date: DateOnly(2026, 8, 5),
            createdAt: 1000,
          ),
        ],
      );
      final linkedLenderRecord = LedgerRecord(
        id: 'rec-l1',
        transactionId: 'TRAN072699',
        type: RecordType.lender,
        lenderId: lender.id,
        linkedRecordId: bRecord.id,
        startDate: const DateOnly(2026, 7, 12),
        principalAmount: const Money(80000),
        interestRate: 150,
        status: RecordStatus.active,
        createdAt: 1000,
        updatedAt: 1000,
      );

      // Build Borrower statement (including linked lender in records list to verify D96 exclusion)
      final stmtVm = buildBorrowerStatementViewModel(
        borrower,
        [bRecord, linkedLenderRecord],
        settings,
        today,
      );
      final recVm = stmtVm.settledRecords.single;
      expect(recVm.openingAmount, '₹1,000.00');
      expect(recVm.principal, '₹1,500.00');
      expect(recVm.advances.length, 1);
      expect(recVm.advances.single.advanceId, 'ADV082601');
      expect(recVm.advances.single.amount, '₹500.00');
      expect(recVm.advances.single.periodLine, isNotNull);
      expect(
        recVm.periodLine,
        AppText.formatPeriodLine(
          const ElapsedPeriod(months: 2, days: 10),
          hasAdvances: true,
        ),
      );
      expect(recVm.chargedMonthsLine, AppText.formatInterestChargedFor(5));

      // Settlement Receipt ViewModel
      final receiptVm = buildSettlementReceiptViewModel(
        record: bRecord,
        borrower: borrower,
        businessInfo: settings,
        today: today,
      );
      expect(receiptVm.openingAmountValue, '₹1,000.00');
      expect(receiptVm.amountValue, '₹1,500.00');
      expect(receiptVm.advances.length, 1);
      expect(receiptVm.periodLine, recVm.periodLine);
      expect(receiptVm.chargedMonthsLine, recVm.chargedMonthsLine);

      // Render PDFs & confirm valid non-empty bytes and zero D96 linked-lender leakage in ViewModels
      final serializedStmt = [
        stmtVm.documentTitle,
        ...stmtVm.partyInfo.lines.map((l) => '${l.label}:${l.value}'),
        recVm.transactionId,
        recVm.openingAmount ?? '',
        recVm.principal,
        recVm.periodLine ?? '',
        recVm.chargedMonthsLine ?? '',
        ...recVm.advances.map((a) => '${a.advanceId}:${a.amount}:${a.periodLine}'),
      ].join('\n');
      expect(serializedStmt.contains('SECRET_LENDER_NAME'), isFalse);
      expect(serializedStmt.contains('TRAN072699'), isFalse);
      expect(serializedStmt.contains('LEND26-27-01'), isFalse);

      final fonts = await PdfFontLoader.loadWithDevanagari(
        candidateTexts: const [],
      );
      const gen = PackagePdfGenerator();
      final stmtBytes = await gen.generateBorrowerStatement(
        borrower,
        [bRecord, linkedLenderRecord],
        settings,
        fonts,
        generatedDate: today,
      );
      final receiptBytes = await gen.generateSettlementReceipt(
        bRecord,
        settings,
        fonts,
        borrower: borrower,
        generatedDate: today,
      );
      expect(stmtBytes.length, greaterThan(500));
      expect(receiptBytes.length, greaterThan(500));
    });

  });

  group('New Record Chooser, Picker Create New & Footer Status Gates', () {
    testWidgets(
      'New record chooser, unmatched party Create new flow, and sticky footer uncommitted item status',
      (tester) async {
        final (container, router) = await pumpApp(
          tester,
          initialLocation: '/dashboard',
        );
        try {
          await container
              .read(borrowerRepositoryProvider)
              .insertBorrowerWithSequence(name: 'Suresh Verma');
          await _pumpUntilSettled(tester);

          // Open chooser -> Lend to a Borrower
          await tester.tap(find.byKey(const Key('new_record_fab')));
          await _pumpUntilSettled(tester);
          expect(find.text(AppText.lendToBorrower), findsOneWidget);
          expect(find.text(AppText.borrowFromLender), findsOneWidget);

          await tester.tap(find.text(AppText.lendToBorrower));
          await _pumpUntilSettled(tester);

          // Initially prompts to select a borrower with Save disabled
          expect(
            find.byKey(const Key('record_footer_status_text')),
            findsOneWidget,
          );
          expect(find.text(AppText.recordFooterMissingBorrower), findsOneWidget);
          expect(
            tester.widget<AppButton>(find.byKey(const Key('record_save_btn'))).enabled,
            isFalse,
          );

          // Picker starts expanded when no party is selected; search unmatched name -> Create new CTA
          expect(find.text(AppText.pickerSelectBorrowerPrompt), findsOneWidget);
          await tester.ensureVisible(
            find.byKey(const Key('borrower_picker_search')),
          );
          await tester.enterText(
            find.byKey(const Key('borrower_picker_search')),
            'Rohan Patil',
          );
          await _pumpUntilSettled(tester);
          expect(find.text(AppText.pickerNoMatchingParties), findsOneWidget);
          expect(find.text(AppText.actionCreateNew), findsOneWidget);

          // Create & auto-select new borrower via inline Create new CTA
          await tester.ensureVisible(find.text(AppText.actionCreateNew));
          await tester.tap(find.text(AppText.actionCreateNew));
          await _pumpUntilSettled(tester);
          await tester.enterText(
            find.byKey(const Key('borrower_name_field')),
            'Rohan Patil',
          );
          await _pumpUntilSettled(tester);
          await tester.tap(find.byKey(const Key('borrower_save_btn')));
          await _pumpUntilSettled(tester);

          expect(find.textContaining('Rohan Patil'), findsWidgets);
          expect(find.text(AppText.recordFooterMissingAmount), findsOneWidget);

          // Enter principal & rate -> ready summary
          await tester.ensureVisible(
            find.byKey(const Key('record_principal_field')),
          );
          await tester.enterText(
            find.byKey(const Key('record_principal_field')),
            '10000',
          );
          await tester.ensureVisible(
            find.byKey(const Key('record_interest_rate_field')),
          );
          await tester.enterText(
            find.byKey(const Key('record_interest_rate_field')),
            '2',
          );
          await _pumpUntilSettled(tester);
          final expectedReadyText = AppText.formatRecordFooterReady(
            principal: const Money(1000000),
            rateBp: 200,
            itemCount: 0,
          );
          expect(find.text(expectedReadyText), findsOneWidget);
          expect(
            tester.widget<AppButton>(find.byKey(const Key('record_save_btn'))).enabled,
            isTrue,
          );

          // Start typing an item draft -> uncommitted draft blocker disables Save
          await tester.ensureVisible(find.byKey(const Key('item_name_field')));
          await tester.enterText(
            find.byKey(const Key('item_name_field')),
            'Gold Ring',
          );
          await _pumpUntilSettled(tester);
          expect(find.text(AppText.recordFooterUncommittedItem), findsOneWidget);
          expect(
            tester.widget<AppButton>(find.byKey(const Key('record_save_btn'))).enabled,
            isFalse,
          );

          // Clear draft -> ready again
          await tester.ensureVisible(find.byKey(const Key('item_subform_clear_btn')));
          await tester.tap(find.byKey(const Key('item_subform_clear_btn')));
          await _pumpUntilSettled(tester);
          expect(find.text(expectedReadyText), findsOneWidget);
          expect(
            tester.widget<AppButton>(find.byKey(const Key('record_save_btn'))).enabled,
            isTrue,
          );

          await tester.tap(find.byKey(const Key('record_cancel_btn')));
          await _pumpUntilSettled(tester);
          final discardConfirm = find.text(AppText.actionDiscard);
          if (discardConfirm.evaluate().isNotEmpty) {
            await tester.tap(discardConfirm);
            await _pumpUntilSettled(tester);
          }
        } finally {
          await cleanupApp(tester, container, router);
        }
      },
    );
  });
}
