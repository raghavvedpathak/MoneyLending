import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter/material.dart';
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
import 'package:money_lending/core/domain/exceptions.dart';
import 'package:money_lending/core/domain/ledger_record.dart';
import 'package:money_lending/core/domain/payment.dart';
import 'package:money_lending/core/domain/period.dart';
import 'package:money_lending/core/domain/record_draft.dart';
import 'package:money_lending/core/domain/record_type.dart';
import 'package:money_lending/core/domain/risk.dart';
import 'package:money_lending/core/engine/ledger_engine.dart';
import 'package:money_lending/core/format/format.dart';
import 'package:money_lending/core/platform/platform_interfaces.dart';
import 'package:money_lending/core/platform/platform_providers.dart';
import 'package:money_lending/core/ui/app_text.dart';
import 'package:money_lending/core/ui/app_ui.dart';
import 'package:money_lending/features/lenders/ui/add_edit_lender_dialog.dart';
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
    tempDir = await Directory.systemTemp.createTemp('ml_s7_');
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

  group('§Step 7 ProfitState unit & Lender screen Gates', () {
    test('ProfitState 4 unit tests (NoProfit unlinked, NoProfit missing, InterimProfit active, NetProfit settled)', () {
      const today = DateOnly(2026, 9, 20);
      final bRecActive = LedgerRecord(
        id: 'b1',
        transactionId: 'TRAN082601',
        type: RecordType.borrower,
        borrowerId: 'cust1',
        startDate: const DateOnly(2026, 8, 20),
        principalAmount: const Money(1000000), // ₹10,000 @ 2%/mo -> ₹200 interest
        interestRate: 200,
        status: RecordStatus.active,
        createdAt: 1,
        updatedAt: 1,
      );
      final bRecSettled = LedgerRecord(
        id: 'b2',
        transactionId: 'TRAN082602',
        type: RecordType.borrower,
        borrowerId: 'cust1',
        startDate: const DateOnly(2026, 8, 20),
        principalAmount: const Money(1000000),
        interestRate: 200,
        status: RecordStatus.settled,
        settledDate: const DateOnly(2026, 9, 20),
        calculatedInterest: const Money(25000), // ₹250
        createdAt: 1,
        updatedAt: 1,
        payments: const [
          Payment(
            id: 'p_b2',
            recordId: 'b2',
            paymentId: 'PAY092699',
            amount: Money(1025000),
            date: DateOnly(2026, 9, 20),
            interestPaid: Money(25000),
            principalPaid: Money(1000000),
          ),
        ],
      );

      final lUnlinked = LedgerRecord(
        id: 'l0',
        transactionId: 'TRAN082603',
        type: RecordType.lender,
        lenderId: 'lend1',
        startDate: const DateOnly(2026, 8, 20),
        principalAmount: const Money(800000),
        interestRate: 100, // ₹80 interest
        status: RecordStatus.active,
        createdAt: 1,
        updatedAt: 1,
      );

      // 1. Null linkedRecordId -> NoProfit
      expect(
        resolveProfitState(lenderRecord: lUnlinked, allRecords: [bRecActive], today: today),
        const NoProfit(),
      );

      // 2. Missing linked record -> NoProfit
      final lMissing = lUnlinked.copyWith(linkedRecordId: 'does_not_exist');
      expect(
        resolveProfitState(lenderRecord: lMissing, allRecords: [bRecActive], today: today),
        const NoProfit(),
      );

      // 3. Linked ACTIVE -> InterimProfit(20000 - 8000 = 12000 paise = ₹120)
      final lLinkedActive = lUnlinked.copyWith(linkedRecordId: 'b1');
      expect(
        resolveProfitState(
          lenderRecord: lLinkedActive,
          allRecords: [bRecActive],
          today: today,
        ),
        const InterimProfit(Money(12000)),
      );

      // 4. D74: Borrower SETTLED while Lender is still ACTIVE -> InterimProfit(25000 - 8000 = ₹170)
      final lLinkedSettledB = lUnlinked.copyWith(linkedRecordId: 'b2');
      expect(
        resolveProfitState(
          lenderRecord: lLinkedSettledB,
          allRecords: [bRecSettled],
          today: today,
        ),
        const InterimProfit(Money(17000)),
      );

      // 5. D74: Both Borrower AND Lender SETTLED (no write-off) -> NetProfit(₹170)
      final lBothSettled = LedgerRecord(
        id: 'l0',
        transactionId: 'TRAN082603',
        type: RecordType.lender,
        lenderId: 'lend1',
        linkedRecordId: 'b2',
        startDate: const DateOnly(2026, 8, 20),
        principalAmount: const Money(800000),
        interestRate: 100,
        status: RecordStatus.settled,
        settledDate: const DateOnly(2026, 9, 20),
        calculatedInterest: const Money(8000),
        createdAt: 1,
        updatedAt: 1,
        payments: const [
          Payment(
            id: 'p_l0',
            recordId: 'l0',
            paymentId: 'PAY092698',
            amount: Money(808000),
            date: DateOnly(2026, 9, 20),
            interestPaid: Money(8000),
            principalPaid: Money(800000),
          ),
        ],
      );
      expect(
        resolveProfitState(
          lenderRecord: lBothSettled,
          allRecords: [bRecSettled],
          today: today,
        ),
        const NetProfit(Money(17000)),
      );
    });

    testWidgets(
      'LenderListScreen LEND ID + type badge, AddEditLenderDialog rules (R621-5), and LenderDetailScreen Interim -> Net Profit transitions live',
      (tester) async {
        final (container, router) = await pumpApp(
          tester,
          initialLocation: '/borrowers?segment=lenders',
        );
        try {
          final bRepo = container.read(borrowerRepositoryProvider);
          final lRepo = container.read(lenderRepositoryProvider);
          final rRepo = container.read(recordRepositoryProvider);

          final borrower = await bRepo.insertBorrowerWithSequence(name: 'Raju');
          final bRec = await rRepo.insertRecordWithSequence(
            RecordDraft(
              type: RecordType.borrower,
              borrowerId: borrower.id,
              startDate: const DateOnly(2026, 8, 20),
              principalAmount: const Money(1000000),
              interestRate: 200,
            ),
            const [],
          );

          // 1. Open "+ New" on LenderListScreen: Institution requires details; Individual works without phone/details
          await tester.tap(find.byKey(const Key('lenders_new_btn')));
          await _pumpUntilSettled(tester);
          expect(find.byType(AddEditLenderDialog), findsOneWidget);

          await tester.tap(find.text('Institution'));
          await _pumpUntilSettled(tester);
          await tester.enterText(
            find.byKey(const Key('lender_name_field')),
            'Gold Bank',
          );
          await tester.tap(find.byKey(const Key('lender_save_btn')));
          await _pumpUntilSettled(tester);
          expect(find.text('Institution details are required'), findsOneWidget);

          await tester.enterText(
            find.byKey(const Key('lender_institution_field')),
            'Main Branch',
          );
          await tester.tap(find.byKey(const Key('lender_save_btn')));
          await _pumpUntilSettled(tester);

          final lenders = await lRepo.getAllLendersOnce();
          final bank = lenders.single;
          expect(bank.displayId, startsWith('LEND'));
          expect(find.textContaining(bank.displayId), findsWidgets);
          expect(
            find.byKey(ValueKey('lender_type_badge_${bank.id}')),
            findsOneWidget,
          );

          // 2. Link a Lender record and check Interim Profit -> Settle Borrower -> Net Profit!
          final lRecLinked = await rRepo.insertRecordWithSequence(
            RecordDraft(
              type: RecordType.lender,
              lenderId: bank.id,
              linkedRecordId: bRec.id,
              startDate: const DateOnly(2026, 8, 20),
              principalAmount: const Money(800000),
              interestRate: 100,
            ),
            const [],
          );
          final lRecUnlinked = await rRepo.insertRecordWithSequence(
            RecordDraft(
              type: RecordType.lender,
              lenderId: bank.id,
              startDate: const DateOnly(2026, 9, 1),
              principalAmount: const Money(500000),
              interestRate: 100,
            ),
            const [],
          );

          router.go('/lender/${bank.id}');
          await _pumpUntilSettled(tester);

          // Linked row shows Interim Profit: ₹120.00 (200 - 80); unlinked shows NO profit line
          expect(
            find.text('${AppText.profitInterim}: ₹120.00'),
            findsOneWidget,
          );
          expect(
            find.byKey(ValueKey('lender_profit_${lRecUnlinked.id}')),
            findsNothing,
          );

          // Settle Borrower (paid in full) while Lender active -> stays Interim Profit under D74;
          // settle Lender (paid in full) -> live UI switches to Net Profit!
          await rRepo.addPayment(
            recordId: bRec.id,
            amount: const Money(1020000),
            date: const DateOnly(2026, 9, 20),
            loadedUpdatedAt: bRec.updatedAt,
            today: const DateOnly(2026, 9, 20),
          );
          final bPaid = (await rRepo.getRecordById(bRec.id))!;
          await rRepo.settleRecord(
            bRec.id,
            settledDate: const DateOnly(2026, 9, 20),
            loadedUpdatedAt: bPaid.updatedAt,
          );
          await _pumpUntilSettled(tester);

          expect(
            find.text('${AppText.profitInterim}: ₹120.00'),
            findsOneWidget,
          );

          await rRepo.addPayment(
            recordId: lRecLinked.id,
            amount: const Money(808000),
            date: const DateOnly(2026, 9, 20),
            loadedUpdatedAt: lRecLinked.updatedAt,
            today: const DateOnly(2026, 9, 20),
          );
          final lPaid = (await rRepo.getRecordById(lRecLinked.id))!;
          await rRepo.settleRecord(
            lRecLinked.id,
            settledDate: const DateOnly(2026, 9, 20),
            loadedUpdatedAt: lPaid.updatedAt,
          );
          await _pumpUntilSettled(tester);

          expect(find.text('${AppText.profitNet}: ₹120.00'), findsOneWidget);
          expect(
            find.byKey(ValueKey('lender_profit_${lRecLinked.id}')),
            findsOneWidget,
          );
        } finally {
          await cleanupApp(tester, container, router);
        }
      },
    );
  });

  group('§Step 7 Financials Summary, Payments, Settle, Reopen, Delete & Audit Gates', () {
    testWidgets(
      'Financials 7 lines, edited-record R617-1 invariant, live item Value today, Ledger tap, R610-4, and Written off at settlement',
      (tester) async {
        final (container, router) = await pumpApp(tester);
        try {
          final bRepo = container.read(borrowerRepositoryProvider);
          final lRepo = container.read(lenderRepositoryProvider);
          final rRepo = container.read(recordRepositoryProvider);
          final rateRepo = container.read(itemRateRepositoryProvider);

          await rateRepo.upsertRate(
            const ItemRate(
              id: '',
              itemCategory: 'Gold',
              ratePerUnit: Money(1400000), // ₹14,000/g
              effectiveDate: DateOnly(2026, 9, 20),
              updatedAt: 0,
            ),
          );

          final b = await bRepo.insertBorrowerWithSequence(name: 'Meena');
          final l = await lRepo.insertLenderWithSequence(
            lenderType: LenderType.individual,
            name: 'Suresh',
          );

          // 1. Borrower record with 2 items, 1 payment -> inspect all Financials lines & live Value today
          final bRec = await rRepo.insertRecordWithSequence(
            RecordDraft(
              type: RecordType.borrower,
              borrowerId: b.id,
              startDate: const DateOnly(2026, 7, 20),
              principalAmount: const Money(1000000), // ₹10,000 @ 2%/mo -> 2 mo = ₹400 interest
              interestRate: 200,
            ),
            const [
              ItemDraft(
                name: 'Chain',
                itemCategory: 'Gold',
                weightMg: 5000, // 5g
                purityBp: 9000, // 90% -> fine 4.5g * 14,000 = ₹63,000
                rate: Money(1400000),
                itemValue: Money(6300000),
                lendPercentageBp: 8000,
                lendableAmount: Money(5040000),
              ),
            ],
          );
          await rRepo.addPayment(
            recordId: bRec.id,
            amount: const Money(30000), // ₹300 -> all to ₹400 interest -> 100 int + 10,000 prin due
            date: const DateOnly(2026, 9, 20),
            loadedUpdatedAt: bRec.updatedAt,
          );
          await _pumpUntilSettled(tester);

          // Verify Ledger row opens RecordDetailScreen + NO long-press edit on lists (R610-4)
          await tester.tap(find.byKey(ValueKey('ledger_row_${bRec.id}')));
          await _pumpUntilSettled(tester);

          // Dates formatted as "20 September 2026"
          expect(find.textContaining('20 July 2026'), findsWidgets);
          expect(find.textContaining('20 September 2026'), findsWidgets);

          // Financials lines: Borrower RecordLabels + exact breakdown + Total (amount + interest)
          expect(find.text('Amount lent'), findsOneWidget);
          expect(
            find.text('Interest: 2%/month (₹200.00 per month)'),
            findsOneWidget,
          );
          expect(find.text('Total interest accrued'), findsOneWidget);
          expect(find.text('Amount received'), findsOneWidget);
          expect(find.text('Total due today'), findsOneWidget);
          expect(find.text(AppText.financialsTotalLifetime), findsOneWidget);
          expect(find.text('₹10,400.00'), findsWidgets); // lifetime total 10,000 + 400
          expect(find.text('₹10,100.00'), findsWidgets); // total due
          expect(find.textContaining('Written off at settlement'), findsNothing);

          // Live item Value today & Total collateral value today
          expect(
            find.byKey(ValueKey('item_live_value_${bRec.items.first.id}')),
            findsOneWidget,
          );
          expect(find.text('Value today: ₹63,000.00'), findsOneWidget);
          expect(
            find.text('${AppText.financialsTotalCollateralToday}: ₹63,000.00'),
            findsOneWidget,
          );

          // R610-4: long-pressing a list row does NOT open edit sheet
          router.go('/ledger');
          await _pumpUntilSettled(tester);
          await tester.longPress(find.byKey(ValueKey('ledger_row_${bRec.id}')));
          await _pumpUntilSettled(tester);
          expect(find.byType(AddEditRecordBottomSheet), findsNothing);

          // 2. Edited-record R617-1 vector: reduce principal downward after payment -> breakdown matches totalDue
          final latestB = (await rRepo.getRecordById(bRec.id))!;
          final editedB = await rRepo.updateRecord(
            bRec.id,
            RecordDraft(
              type: RecordType.borrower,
              borrowerId: b.id,
              startDate: latestB.startDate,
              principalAmount: const Money(500000), // ₹5,000 @ 2% * 2mo = ₹200 interest -> ₹300 paid covers 200 int + 100 prin
              interestRate: 200,
            ),
            const [
              ItemDraft(
                name: 'Chain',
                itemCategory: 'Gold',
                weightMg: 5000,
                purityBp: 9000,
                rate: Money(1400000),
                itemValue: Money(6300000),
                lendPercentageBp: 8000,
                lendableAmount: Money(5040000),
              ),
            ],
            loadedUpdatedAt: latestB.updatedAt,
          );
          final editedFin = calculateRecordFinancials(
            editedB,
            const DateOnly(2026, 9, 20),
          );
          expect(
            editedFin.outstandingInterest + editedFin.outstandingPrincipal,
            equals(editedFin.totalDue),
          );

          // Settle with unpaid write-off -> 7th line "Written off at settlement" appears!
          await rRepo.settleRecord(
            bRec.id,
            settledDate: const DateOnly(2026, 9, 20),
            loadedUpdatedAt: editedB.updatedAt,
          );
          router.go('/record/${bRec.id}');
          await _pumpUntilSettled(tester);

          expect(find.text(AppText.badgeWrittenOffAtSettlement), findsOneWidget);
          expect(find.byKey(const Key('record_detail_edit_btn')), findsNothing);

          // 3. Lender record uses Lender RecordLabels
          final lRec = await rRepo.insertRecordWithSequence(
            RecordDraft(
              type: RecordType.lender,
              lenderId: l.id,
              startDate: const DateOnly(2026, 8, 20),
              principalAmount: const Money(500000),
              interestRate: 150,
            ),
            const [],
          );
          router.go('/record/${lRec.id}');
          await _pumpUntilSettled(tester);

          expect(find.text('Amount borrowed'), findsOneWidget);
          expect(find.text('Interest payable'), findsOneWidget);
          expect(find.text('Amount paid'), findsOneWidget);
          expect(find.text('Total due to lender today'), findsOneWidget);
        } finally {
          await cleanupApp(tester, container, router);
        }
      },
    );

    testWidgets(
      'PaymentModal live checks (single date error under field), backdated/out-of-order/overpays/refund rules, delete payment R619-1 & ID reuse',
      (tester) async {
        final (container, router) = await pumpApp(tester);
        try {
          final bRepo = container.read(borrowerRepositoryProvider);
          final rRepo = container.read(recordRepositoryProvider);

          final b = await bRepo.insertBorrowerWithSequence(name: 'Kavitha');
          final rec = await rRepo.insertRecordWithSequence(
            RecordDraft(
              type: RecordType.borrower,
              borrowerId: b.id,
              startDate: const DateOnly(2026, 7, 1),
              principalAmount: const Money(1000000), // ₹10,000 @ 2%/mo
              interestRate: 200,
            ),
            const [],
          );

          router.go('/record/${rec.id}');
          await _pumpUntilSettled(tester);

          // Open PaymentModal
          await tester.tap(find.byKey(const Key('record_detail_add_payment_btn')));
          await _pumpUntilSettled(tester);

          // 1. Before-start date & future date show ONLY 1 message (checkPaymentInsert text) under Payment date field
          final dateTf = find.descendant(
            of: find.byKey(const Key('payment_date_field')),
            matching: find.byType(AppTextField),
          );
          final amountTf = find.descendant(
            of: find.byKey(const Key('payment_amount_field')),
            matching: find.byType(AppTextField),
          );

          await tester.enterText(amountTf, '100');
          await tester.pump();
          await tester.tap(dateTf);
          await tester.pump();
          await tester.enterText(dateTf, '15/06/2026');
          await tester.pump();
          // Blur by focusing amount field
          await tester.tap(amountTf);
          await _pumpUntilSettled(tester);

          final beforeStartMsg =
              AppText.formatPaymentBeforeStart(rec.startDate);
          expect(beforeStartMsg, 'Cannot be before 1 July 2026.');
          expect(find.text(beforeStartMsg), findsOneWidget);

          // Future date -> single message under Payment date
          await tester.tap(dateTf);
          await tester.pump();
          await tester.enterText(dateTf, '25/09/2026');
          await tester.pump();
          await tester.tap(amountTf);
          await _pumpUntilSettled(tester);
          expect(AppText.paymentInFuture, 'Cannot be in the future.');
          expect(find.text(AppText.paymentInFuture), findsOneWidget);

          // Restore valid date (01/09/2026 -> 2 months = ₹400 interest)
          await tester.tap(dateTf);
          await tester.pump();
          await tester.enterText(dateTf, '01/09/2026');
          await tester.pump();
          await tester.tap(amountTf);
          await _pumpUntilSettled(tester);

          // notPositive (zero), tooManyDecimals (>2 decimals), tooLarge (>₹100 Cr) inline under amount while Save disabled
          await tester.enterText(amountTf, '0');
          await _pumpUntilSettled(tester);
          expect(
            find.text('Enter an amount greater than zero.'),
            findsOneWidget,
          );
          expect(
            tester.widget<AppButton>(find.byKey(const Key('payment_save_btn'))),
            isA<AppButton>().having(
              (b) => b.enabled && b.onPressed != null,
              'enabled',
              isFalse,
            ),
          );

          await tester.enterText(amountTf, '12.345');
          await _pumpUntilSettled(tester);
          expect(
            find.text('Amount can have at most 2 decimal places.'),
            findsOneWidget,
          );
          expect(
            tester.widget<AppButton>(find.byKey(const Key('payment_save_btn'))),
            isA<AppButton>().having(
              (b) => b.enabled && b.onPressed != null,
              'enabled',
              isFalse,
            ),
          );

          await tester.enterText(amountTf, '1000000001');
          await _pumpUntilSettled(tester);
          expect(
            find.text('Amount cannot exceed ₹1,00,00,00,000.00.'),
            findsOneWidget,
          );
          expect(
            tester.widget<AppButton>(find.byKey(const Key('payment_save_btn'))),
            isA<AppButton>().having(
              (b) => b.enabled && b.onPressed != null,
              'enabled',
              isFalse,
            ),
          );

          // Overpayment (> principal + accrued) rejected with verbatim J.3 overpays text under amount
          await tester.enterText(amountTf, '20000');
          await _pumpUntilSettled(tester);
          expect(
            find.text(
              'Payments in date order would exceed the amount owed on 1 September 2026 by ₹9,600.00. Reduce the amount or check the date.',
            ),
            findsOneWidget,
          );
          expect(
            tester.widget<AppButton>(find.byKey(const Key('payment_save_btn'))),
            isA<AppButton>().having(
              (b) => b.enabled && b.onPressed != null,
              'enabled',
              isFalse,
            ),
          );

          // Save September payment (₹3,500 -> allocated against interest on 01 Sep)
          await tester.enterText(amountTf, '3500');
          await _pumpUntilSettled(tester);
          expect(
            find.byKey(const Key('payment_live_preview_card')),
            findsOneWidget,
          );
          await tester.tap(find.byKey(const Key('payment_save_btn')));
          await _pumpUntilSettled(tester);

          final afterSepPay = (await rRepo.getRecordById(rec.id))!;
          expect(afterSepPay.payments.single.paymentId, 'PAY092601');

          // Backdated August payment ACCEPTED (gets PAY082601) & splits recalculated
          await tester.tap(find.byKey(const Key('record_detail_add_payment_btn')));
          await _pumpUntilSettled(tester);
          await tester.tap(dateTf);
          await tester.pump();
          await tester.enterText(dateTf, '01/08/2026');
          await tester.pump();
          await tester.tap(amountTf);
          await _pumpUntilSettled(tester);
          await tester.enterText(amountTf, '500');
          await _pumpUntilSettled(tester);
          await tester.tap(find.byKey(const Key('payment_save_btn')));
          await _pumpUntilSettled(tester);

          final afterAugPay = (await rRepo.getRecordById(rec.id))!;
          expect(
            afterAugPay.payments.map((p) => p.paymentId),
            containsAll(['PAY082601', 'PAY092601']),
          );

          // Backdated payment that pushes cumulative principalPaid > principal rejected as overpays
          final backdateCheck = checkPaymentInsert(
            record: afterAugPay,
            enteredAmount: const Money(800000),
            date: const DateOnly(2026, 8, 15),
            today: const DateOnly(2026, 9, 20),
          );
          expect(backdateCheck.check, PaymentCheck.overpays);
          expect(backdateCheck.onDate, const DateOnly(2026, 9, 1));
          expect(backdateCheck.excess, isNotNull);

          // Edit principal downward -> refund banner shown on RecordDetail + BorrowerDetail!
          await rRepo.updateRecord(
            rec.id,
            RecordDraft(
              type: RecordType.borrower,
              borrowerId: b.id,
              startDate: afterAugPay.startDate,
              principalAmount: const Money(300000), // ₹3,000 vs ₹4,000 paid -> overpayment due!
              interestRate: 200,
            ),
            const [],
            loadedUpdatedAt: afterAugPay.updatedAt,
          );
          await _pumpUntilSettled(tester);
          expect(
            find.byKey(const Key('record_detail_refund_banner')),
            findsOneWidget,
          );
          expect(find.textContaining('Refund due to borrower'), findsOneWidget);

          router.go('/borrower/${b.id}');
          await _pumpUntilSettled(tester);
          expect(find.textContaining('Refund due to borrower'), findsOneWidget);

          // Return to RecordDetail & test Refund validation + exact refund clearing banner + R619-1 delete guard
          router.go('/record/${rec.id}');
          await _pumpUntilSettled(tester);
          final overpaidRec = (await rRepo.getRecordById(rec.id))!;
          final overpaidAmt = calculateRecordFinancials(
            overpaidRec,
            const DateOnly(2026, 9, 20),
          ).overpaymentAmount;
          expect(overpaidAmt > Money.zero, isTrue);

          // Settle blocked on overpaid Borrower record with verbatim RecordLabels.settleRefundLabel
          await tester.tap(find.byKey(const Key('record_detail_settle_btn')));
          await _pumpUntilSettled(tester);
          expect(
            find.text(
              'A refund of ${formatCurrency(overpaidAmt)} is due to the borrower. Record the refund first.',
            ),
            findsOneWidget,
          );
          expect(
            RecordLabels.forType(RecordType.lender).formatSettleRefund(overpaidAmt),
            'A refund of ${formatCurrency(overpaidAmt)} is due from the lender. Record the refund first.',
          );
          await tester.tap(find.text(AppText.actionCancel));
          await _pumpUntilSettled(tester);

          await tester.tap(find.byKey(const Key('record_detail_add_payment_btn')));
          await _pumpUntilSettled(tester);
          await tester.tap(find.byKey(const Key('payment_refund_toggle')));
          await _pumpUntilSettled(tester);

          // Refund before its payment (15 Jul 2026 < 01 Aug payment) -> verbatim refundBeforePayment rejected
          await tester.tap(dateTf);
          await tester.pump();
          await tester.enterText(dateTf, '15/07/2026');
          await tester.pump();
          await tester.tap(amountTf);
          await _pumpUntilSettled(tester);
          await tester.enterText(amountTf, '100');
          await _pumpUntilSettled(tester);
          expect(
            find.text(
              'This refund would leave the total paid below zero on 15 July 2026. Choose a date on or after the payment it refunds.',
            ),
            findsOneWidget,
          );

          // Restore today -> refund exceeding overpaid amount while keeping net paid positive -> verbatim refundTooLarge
          await tester.tap(dateTf);
          await tester.pump();
          await tester.enterText(dateTf, '20/09/2026');
          await tester.pump();
          await tester.tap(amountTf);
          await _pumpUntilSettled(tester);
          await tester.enterText(amountTf, '1000');
          await _pumpUntilSettled(tester);
          expect(
            find.text(
              'Refund cannot exceed the overpaid amount (${formatCurrency(overpaidAmt)}).',
            ),
            findsOneWidget,
          );

          // Exact refund amount -> saves and clears banner cleanly while keeping prior interestPaid!
          final exactRupees = paiseToExportNum(overpaidAmt.paise).toString();
          await tester.enterText(amountTf, exactRupees);
          await _pumpUntilSettled(tester);
          await tester.tap(find.byKey(const Key('payment_save_btn')));
          await _pumpUntilSettled(tester);

          expect(
            find.byKey(const Key('record_detail_refund_banner')),
            findsNothing,
          );

          // R619-1 / D58: Trying to delete earlier payment that refund depends on shows verbatim message in delete dialog!
          final withRefund = (await rRepo.getRecordById(rec.id))!;
          final augPay = withRefund.payments.firstWhere((p) => p.paymentId == 'PAY082601');
          final sepPay = withRefund.payments.firstWhere((p) => p.paymentId == 'PAY092601');
          final refundPay = withRefund.payments.firstWhere((p) => p.amount.isNegative);

          await tester.ensureVisible(
            find.byKey(ValueKey('delete_payment_btn_${sepPay.id}')),
          );
          await _pumpUntilSettled(tester);
          await tester.tap(
            find.byKey(ValueKey('delete_payment_btn_${sepPay.id}')),
          );
          await _pumpUntilSettled(tester);
          expect(
            find.text(
              'This payment cannot be deleted: the refund dated 20 September 2026 depends on it. Delete the refund first.',
            ),
            findsOneWidget,
          );
          await tester.tap(
            find.byKey(const Key('payment_delete_blocked_ok_btn')),
          );
          await _pumpUntilSettled(tester);

          // Delete refund first -> now sepPay deletes cleanly, highest PAY092601 is reused, gap tested!
          await tester.ensureVisible(
            find.byKey(ValueKey('delete_payment_btn_${refundPay.id}')),
          );
          await _pumpUntilSettled(tester);
          await tester.tap(
            find.byKey(ValueKey('delete_payment_btn_${refundPay.id}')),
          );
          await _pumpUntilSettled(tester);
          await tester.tap(find.byKey(const Key('payment_delete_confirm_btn')));
          await _pumpUntilSettled(tester);

          final latestAfterRefundDel = (await rRepo.getRecordById(rec.id))!;
          expect(latestAfterRefundDel.payments.length, 2);

          await tester.ensureVisible(
            find.byKey(ValueKey('delete_payment_btn_${sepPay.id}')),
          );
          await _pumpUntilSettled(tester);
          await tester.tap(
            find.byKey(ValueKey('delete_payment_btn_${sepPay.id}')),
          );
          await _pumpUntilSettled(tester);
          await tester.tap(find.byKey(const Key('payment_delete_confirm_btn')));
          await _pumpUntilSettled(tester);

          final afterSepDel = (await rRepo.getRecordById(rec.id))!;
          expect(afterSepDel.payments.single.id, augPay.id);

          // Next September payment reuses PAY092601 since it was highest of month 0926!
          final reissuedSep = await rRepo.addPayment(
            recordId: rec.id,
            amount: const Money(50000),
            date: const DateOnly(2026, 9, 10),
            loadedUpdatedAt: afterSepDel.updatedAt,
          );
          expect(reissuedSep.paymentId, 'PAY092601');
        } finally {
          await cleanupApp(tester, container, router);
        }
      },
    );

    testWidgets(
      'Settle refund/write-off + earlier settledDate, Reopen (R67-1 + pledge block), Delete Record/Party (R66-1), StaleRecordException, and AuditLogScreen',
      (tester) async {
        final (container, router) = await pumpApp(tester);
        try {
          final bRepo = container.read(borrowerRepositoryProvider);
          final lRepo = container.read(lenderRepositoryProvider);
          final rRepo = container.read(recordRepositoryProvider);

          final borrower = await bRepo.insertBorrowerWithSequence(name: 'Ramesh');
          final lender = await lRepo.insertLenderWithSequence(
            lenderType: LenderType.individual,
            name: 'Financier A',
          );

          final bRec = await rRepo.insertRecordWithSequence(
            RecordDraft(
              type: RecordType.borrower,
              borrowerId: borrower.id,
              startDate: const DateOnly(2026, 7, 1),
              principalAmount: const Money(1000000),
              interestRate: 200,
            ),
            const [
              ItemDraft(
                name: 'Coin',
                itemCategory: 'Gold',
                weightMg: 5000,
                purityBp: 9160,
                rate: Money(700000),
                itemValue: Money(3206000),
                lendPercentageBp: 7500,
                lendableAmount: Money(2404500),
              ),
            ],
          );

          // 1. Delete Borrower refused while records exist ("This borrower still has 1 record(s). Delete them first.")
          router.go('/borrower/${borrower.id}');
          await _pumpUntilSettled(tester);
          await tester.tap(find.byKey(const Key('borrower_detail_overflow_btn')));
          await _pumpUntilSettled(tester);
          await tester.tap(
            find.byKey(const Key('borrower_detail_delete_menu_item')),
          );
          await _pumpUntilSettled(tester);
          expect(
            find.text(
              AppText.formatConfirmDeleteParty(borrower.name, borrower.displayId),
            ),
            findsOneWidget,
          );
          await tester.tap(find.byKey(const Key('delete_party_confirm_btn')));
          await _pumpUntilSettled(tester);
          expect(find.text(AppText.formatBorrowerHasRecords(1)), findsOneWidget);
          await tester.tap(find.text('OK'));
          await _pumpUntilSettled(tester);

          // 2. StaleRecordException on SettleDialog: open dialog -> mutate record concurrently -> confirm -> Stale message, nothing written, no audit!
          router.go('/record/${bRec.id}');
          await _pumpUntilSettled(tester);
          await tester.tap(find.byKey(const Key('record_detail_settle_btn')));
          await _pumpUntilSettled(tester);
          expect(find.byKey(const Key('settle_dialog')), findsOneWidget);

          final auditsBeforeStale =
              (await container.read(auditRepositoryProvider).getAllOnce()).length;
          // Advance simulated clock so concurrent DB mutation advances updatedAt
          Clock.setTestDateTime(DateTime(2026, 9, 20, 10, 0, 1));
          // Mutate concurrently via repository
          await rRepo.addPayment(
            recordId: bRec.id,
            amount: const Money(10000),
            date: const DateOnly(2026, 8, 1),
            loadedUpdatedAt: bRec.updatedAt,
          );
          final auditsAfterPayment =
              (await container.read(auditRepositoryProvider).getAllOnce()).length;
          expect(auditsAfterPayment, auditsBeforeStale + 1);

          await tester.tap(find.byKey(const Key('settle_confirm_btn')));
          await _pumpUntilSettled(tester);
          // Write-off dialog appears first (unpaid balance) -> confirm write-off
          await tester.tap(find.byKey(const Key('settle_writeoff_confirm_btn')));
          await _pumpUntilSettled(tester);
          expect(
            find.text(AppText.errorRecordChangedConcurrently),
            findsOneWidget,
          );
          expect(
            (await container.read(auditRepositoryProvider).getAllOnce()).length,
            auditsAfterPayment, // NO settle audit written!
          );
          // Close stale settle dialog
          await tester.tap(find.text(AppText.actionCancel));
          await _pumpUntilSettled(tester);

          // 3. Re-open SettleDialog with earlier "Settled on" (01/09/2026) -> stops interest there & writes all 3 settled fields + audit
          await tester.tap(find.byKey(const Key('record_detail_settle_btn')));
          await _pumpUntilSettled(tester);
          final settleDateTf = find.descendant(
            of: find.byKey(const Key('settle_date_field')),
            matching: find.byType(AppTextField),
          );
          await tester.tap(settleDateTf);
          await tester.pump();
          await tester.enterText(settleDateTf, '01/09/2026');
          await tester.pump();
          await tester.tap(find.byKey(const Key('settle_confirm_btn')));
          await _pumpUntilSettled(tester);
          expect(
            find.text(
              '₹10,300.00 is still unpaid. Settling closes this record and writes that amount off. Settle anyway?',
            ),
            findsOneWidget,
          );
          await tester.tap(find.byKey(const Key('settle_writeoff_confirm_btn')));
          await _pumpUntilSettled(tester);

          final settled = (await rRepo.getRecordById(bRec.id))!;
          expect(settled.status, RecordStatus.settled);
          expect(settled.settledDate, const DateOnly(2026, 9, 1));
          expect(settled.calculatedInterest, const Money(40000)); // 2 months (Jul 1 -> Sep 1), stopped early!

          // 4. Reopen flow (R67-1): overflow Reopen -> exact dialog -> ACTIVE, settledDate/calculatedInterest cleared!
          await tester.tap(find.byKey(const Key('record_detail_overflow_btn')));
          await _pumpUntilSettled(tester);
          await tester.tap(
            find.byKey(const Key('record_detail_reopen_menu_item')),
          );
          await _pumpUntilSettled(tester);
          expect(
            find.text(AppText.formatReopenRecordDialog(bRec.transactionId)),
            findsOneWidget,
          );
          await tester.tap(find.byKey(const Key('reopen_confirm_btn')));
          await _pumpUntilSettled(tester);
          expect(
            find.byType(AppDialog),
            findsNothing,
            reason: 'Unexpected AppDialog still open after reopen',
          );

          final reopened = (await rRepo.getRecordById(bRec.id))!;
          expect(reopened.status, RecordStatus.active);
          expect(reopened.settledDate, isNull);
          expect(reopened.calculatedInterest, isNull);
          expect(reopened.payments.length, 1);

          // Reopen on ACTIVE record throws RecordStatusException
          await expectLater(
            () => rRepo.reopenRecord(
              reopened.id,
              loadedUpdatedAt: reopened.updatedAt,
            ),
            throwsA(isA<RecordStatusException>()),
          );

          // 5. Delete record with 1 payment & 0 links sets DeleteConfirmationState and retires TRAN + PAY on forceDelete!
          await tester.tap(find.byKey(const Key('record_detail_overflow_btn')));
          await _pumpUntilSettled(tester);
          await tester.tap(
            find.byKey(const Key('record_detail_delete_menu_item')),
          );
          await _pumpUntilSettled(tester);
          expect(
            find.text(AppText.formatDeleteRecordConfirmation(1, 0)),
            findsOneWidget,
          );
          await tester.tap(
            find.byKey(const Key('force_delete_record_confirm_btn')),
          );
          await _pumpUntilSettled(tester);

          expect(await rRepo.getRecordById(bRec.id), isNull);
          // Retired IDs skip retired PAY & TRAN numbers; unlinked highest frees number!
          final unlinkedRec = await rRepo.insertRecordWithSequence(
            RecordDraft(
              type: RecordType.borrower,
              borrowerId: borrower.id,
              startDate: const DateOnly(2026, 7, 1),
              principalAmount: const Money(500000),
              interestRate: 200,
            ),
            const [],
          );
          expect(unlinkedRec.transactionId, 'TRAN072602'); // skipped retired TRAN072601!
          await rRepo.deleteRecord(unlinkedRec.id);
          final reusedRec = await rRepo.insertRecordWithSequence(
            RecordDraft(
              type: RecordType.borrower,
              borrowerId: borrower.id,
              startDate: const DateOnly(2026, 7, 1),
              principalAmount: const Money(500000),
              interestRate: 200,
            ),
            const [],
          );
          expect(reusedRec.transactionId, 'TRAN072602'); // unlinked highest reused!
          await rRepo.deleteRecord(reusedRec.id);

          // Now borrower has 0 records -> delete borrower succeeds!
          router.go('/borrower/${borrower.id}');
          await _pumpUntilSettled(tester);
          await tester.tap(find.byKey(const Key('borrower_detail_overflow_btn')));
          await _pumpUntilSettled(tester);
          await tester.tap(
            find.byKey(const Key('borrower_detail_delete_menu_item')),
          );
          await _pumpUntilSettled(tester);
          await tester.tap(find.byKey(const Key('delete_party_confirm_btn')));
          await _pumpUntilSettled(tester);
          expect(await bRepo.getBorrowerById(borrower.id), isNull);

          // 6. Lender delete guard + free deletion once unlinked
          final lRec = await rRepo.insertRecordWithSequence(
            RecordDraft(
              type: RecordType.lender,
              lenderId: lender.id,
              startDate: const DateOnly(2026, 9, 1),
              principalAmount: const Money(500000),
              interestRate: 100,
            ),
            const [],
          );
          router.go('/lender/${lender.id}');
          await _pumpUntilSettled(tester);
          await tester.tap(find.byKey(const Key('lender_detail_overflow_btn')));
          await _pumpUntilSettled(tester);
          await tester.tap(
            find.byKey(const Key('lender_detail_delete_menu_item')),
          );
          await _pumpUntilSettled(tester);
          await tester.tap(find.byKey(const Key('delete_party_confirm_btn')));
          await _pumpUntilSettled(tester);
          expect(find.text(AppText.formatLenderHasRecords(1)), findsOneWidget);
          await tester.tap(find.text('OK'));
          await _pumpUntilSettled(tester);

          await rRepo.deleteRecord(lRec.id);
          await tester.tap(find.byKey(const Key('lender_detail_overflow_btn')));
          await _pumpUntilSettled(tester);
          await tester.tap(
            find.byKey(const Key('lender_detail_delete_menu_item')),
          );
          await _pumpUntilSettled(tester);
          await tester.tap(find.byKey(const Key('delete_party_confirm_btn')));
          await _pumpUntilSettled(tester);
          expect(await lRepo.getLenderById(lender.id), isNull);

          // 7. AuditLogScreen filters by recordDisplayId and AuditAction
          router.go('/settings/audit-log');
          await _pumpUntilSettled(tester);
          expect(find.textContaining('Audit Log'), findsWidgets);
          await tester.enterText(
            find.byKey(const Key('audit_log_search_field')),
            bRec.transactionId,
          );
          await _pumpUntilSettled(tester);
          expect(find.textContaining(AuditAction.record_reopen.name), findsWidgets);
          await tester.tap(find.byKey(const Key('audit_log_action_dropdown')));
          await _pumpUntilSettled(tester);
          await tester.tap(find.text(AuditAction.record_settle.name).last);
          await _pumpUntilSettled(tester);
          expect(find.textContaining(AuditAction.record_reopen.name), findsNothing);
          expect(find.textContaining(AuditAction.record_settle.name), findsWidgets);
        } finally {
          await cleanupApp(tester, container, router);
        }
      },
    );

    testWidgets(
      'Reopen pledged Lender record refused naming holding lender; PaymentModal & Edit Sheet handle StaleRecordException/RecordStatusException',
      (tester) async {
        final (container, router) = await pumpApp(tester);
        try {
          final bRepo = container.read(borrowerRepositoryProvider);
          final lRepo = container.read(lenderRepositoryProvider);
          final rRepo = container.read(recordRepositoryProvider);

          final b = await bRepo.insertBorrowerWithSequence(name: 'Vikram');
          final l1 = await lRepo.insertLenderWithSequence(
            lenderType: LenderType.individual,
            name: 'Lender One',
          );
          final l2 = await lRepo.insertLenderWithSequence(
            lenderType: LenderType.institution,
            name: 'Lender Two',
            institutionDetails: 'Bank Branch',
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
                name: 'Bangle',
                itemCategory: 'Gold',
                weightMg: 5000,
                purityBp: 9160,
                rate: Money(1400000),
                itemValue: Money(6412000),
                lendPercentageBp: 7500,
                lendableAmount: Money(4809000),
              ),
            ],
          );
          final srcItem = bRec.items.single;

          // 1. Pledge item to lRec1, settle lRec1, then re-pledge same source item to active lRec2
          final lRec1 = await rRepo.insertRecordWithSequence(
            RecordDraft(
              type: RecordType.lender,
              lenderId: l1.id,
              startDate: const DateOnly(2026, 7, 10),
              principalAmount: const Money(500000),
              interestRate: 100,
              linkedRecordId: bRec.id,
            ),
            [
              ItemDraft(
                name: srcItem.name,
                itemCategory: srcItem.itemCategory,
                weightMg: srcItem.weightMg,
                purityBp: srcItem.purityBp,
                rate: srcItem.rate,
                itemValue: srcItem.itemValue,
                lendPercentageBp: srcItem.lendPercentageBp,
                lendableAmount: srcItem.lendableAmount,
                sourceItemId: srcItem.id,
              ),
            ],
          );
          await rRepo.settleRecord(
            lRec1.id,
            settledDate: const DateOnly(2026, 9, 20),
            loadedUpdatedAt: lRec1.updatedAt,
          );
          final lRec2 = await rRepo.insertRecordWithSequence(
            RecordDraft(
              type: RecordType.lender,
              lenderId: l2.id,
              startDate: const DateOnly(2026, 9, 20),
              principalAmount: const Money(400000),
              interestRate: 100,
              linkedRecordId: bRec.id,
            ),
            [
              ItemDraft(
                name: srcItem.name,
                itemCategory: srcItem.itemCategory,
                weightMg: srcItem.weightMg,
                purityBp: srcItem.purityBp,
                rate: srcItem.rate,
                itemValue: srcItem.itemValue,
                lendPercentageBp: srcItem.lendPercentageBp,
                lendableAmount: srcItem.lendableAmount,
                sourceItemId: srcItem.id,
              ),
            ],
          );

          // Try Reopen on settled lRec1 -> refused naming holding party "Lender Two"
          router.go('/record/${lRec1.id}');
          await _pumpUntilSettled(tester);
          await tester.tap(find.byKey(const Key('record_detail_reopen_btn')));
          await _pumpUntilSettled(tester);
          await tester.tap(find.byKey(const Key('reopen_confirm_btn')));
          await _pumpUntilSettled(tester);
          expect(find.text('Cannot reopen record'), findsOneWidget);
          expect(find.textContaining('Lender Two'), findsOneWidget);
          await tester.tap(find.text('OK'));
          await _pumpUntilSettled(tester);

          // 2. PaymentModal StaleRecordException on concurrent settle
          router.go('/record/${lRec2.id}');
          await _pumpUntilSettled(tester);
          await tester.tap(find.byKey(const Key('record_detail_add_payment_btn')));
          await _pumpUntilSettled(tester);
          final payAmtTf = find.descendant(
            of: find.byKey(const Key('payment_amount_field')),
            matching: find.byType(AppTextField),
          );
          await tester.enterText(payAmtTf, '100');
          await _pumpUntilSettled(tester);

          Clock.setTestDateTime(DateTime(2026, 9, 20, 10, 0, 5));
          await rRepo.settleRecord(
            lRec2.id,
            settledDate: const DateOnly(2026, 9, 20),
            loadedUpdatedAt: lRec2.updatedAt,
          );
          await tester.tap(find.byKey(const Key('payment_save_btn')));
          await _pumpUntilSettled(tester);
          expect(
            find.text(
              AppText.formatRecordCannotAcceptPayments(
                RecordStatus.settled.name,
              ),
            ),
            findsOneWidget,
          );
          await tester.tap(find.text(AppText.actionCancel));
          await _pumpUntilSettled(tester);
          expect(find.text(AppText.dialogDiscardChangesTitle), findsOneWidget);
          await tester.tap(find.text(AppText.actionDiscard));
          await _pumpUntilSettled(tester);

          // 3. Edit sheet StaleRecordException on active Borrower record
          router.go('/record/${bRec.id}');
          await _pumpUntilSettled(tester);
          await tester.tap(find.byKey(const Key('record_detail_edit_btn')));
          await _pumpUntilSettled(tester);
          expect(find.byType(AddEditRecordBottomSheet), findsOneWidget);

          Clock.setTestDateTime(DateTime(2026, 9, 20, 10, 0, 10));
          await rRepo.addPayment(
            recordId: bRec.id,
            amount: const Money(10000),
            date: const DateOnly(2026, 9, 10),
            loadedUpdatedAt: bRec.updatedAt,
          );
          await tester.tap(find.byKey(const Key('record_save_btn')));
          await _pumpUntilSettled(tester);
          expect(
            find.text(AppText.errorRecordChangedConcurrently),
            findsOneWidget,
          );
          await tester.tap(find.byKey(const Key('record_cancel_btn')));
          await _pumpUntilSettled(tester);
        } finally {
          await cleanupApp(tester, container, router);
        }
      },
    );

    testWidgets(
      'Lender interest calculation shows across Ledger, LenderList, LenderDetail, RecordDetail, and Add/Edit Lender sheet',
      (tester) async {
        final (container, router) = await pumpApp(
          tester,
          initialLocation: '/borrowers?segment=lenders',
        );
        try {
          final lRepo = container.read(lenderRepositoryProvider);
          final rRepo = container.read(recordRepositoryProvider);

          final lender = await lRepo.insertLenderWithSequence(
            name: 'Shree Finance',
            lenderType: LenderType.individual,
          );
          final lRec = await rRepo.insertRecordWithSequence(
            RecordDraft(
              type: RecordType.lender,
              lenderId: lender.id,
              startDate: const DateOnly(2026, 7, 20), // 2 months to 20 Sep 2026
              principalAmount: const Money(1000000), // ₹10,000 @ 1.5%/mo -> ₹150/mo, ₹300 payable
              interestRate: 150,
            ),
            const [],
          );
          await _pumpUntilSettled(tester);

          // 1. LenderListScreen shows Interest payable badge/subtitle
          expect(
            find.byKey(ValueKey('lender_row_interest_${lender.id}')),
            findsOneWidget,
          );
          expect(find.text('Interest payable: ₹300.00'), findsOneWidget);

          // 2. LenderDetailScreen shows total Interest payable & per-record interest formula line
          router.go('/lender/${lender.id}');
          await _pumpUntilSettled(tester);
          expect(
            find.byKey(const Key('lender_detail_total_interest')),
            findsOneWidget,
          );
          expect(find.text('Interest payable'), findsOneWidget);
          expect(find.text('₹300.00'), findsWidgets);
          expect(
            find.byKey(ValueKey('lender_record_interest_${lRec.id}')),
            findsOneWidget,
          );
          expect(
            find.text('1.5%/month (₹150.00/mo) · Interest payable: ₹300.00'),
            findsOneWidget,
          );

          // 3. LedgerScreen shows rate & Interest payable on Lender row
          router.go('/ledger');
          await _pumpUntilSettled(tester);
          expect(
            find.byKey(ValueKey('ledger_row_interest_${lRec.id}')),
            findsOneWidget,
          );
          expect(find.text('1.5%/mo · Interest payable: ₹300.00'), findsOneWidget);

          // 4. RecordDetailScreen shows monthly rate, elapsed duration & date range for Lender
          router.go('/record/${lRec.id}');
          await _pumpUntilSettled(tester);
          expect(
            find.text('Interest: 1.5%/month (₹150.00 per month)'),
            findsOneWidget,
          );
          expect(
            find.text(AppText.formatPeriodLine(const ElapsedPeriod(months: 2, days: 0))),
            findsOneWidget,
          );
          expect(
            find.text(AppText.formatInterestChargedFor(4)),
            findsOneWidget,
          );

          // 4b. Partial-month duration displays calendar months + days alongside billed half-month slab (D100)
          final partialRec = await rRepo.insertRecordWithSequence(
            RecordDraft(
              type: RecordType.lender,
              lenderId: lender.id,
              startDate: const DateOnly(2025, 10, 3), // 11m 17d to 2026-09-20 -> 12m billed
              principalAmount: const Money(1000000),
              interestRate: 200,
            ),
            const [],
          );
          router.go('/record/${partialRec.id}');
          await _pumpUntilSettled(tester);
          expect(
            find.text(AppText.formatPeriodLine(const ElapsedPeriod(months: 11, days: 17))),
            findsOneWidget,
          );
          expect(
            find.text(AppText.formatInterestChargedFor(24)),
            findsOneWidget,
          );

          // 5. AddEditRecordBottomSheet for Lender renders live interest preview card
          router.go('/ledger');
          await _pumpUntilSettled(tester);
          // Launch directly from Scaffold context (viewport-independent)
          // ignore: unawaited_futures
          AddEditRecordBottomSheet.show(
            tester.element(find.byType(Scaffold).first),
            initialType: RecordType.lender,
          );
          await _pumpUntilSettled(tester);
          expect(find.byType(AddEditRecordBottomSheet), findsOneWidget);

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
            '1.5',
          );
          await _pumpUntilSettled(tester);

          expect(
            find.byKey(const Key('record_interest_preview_card')),
            findsOneWidget,
          );
          expect(
            find.text('Monthly interest: ₹150.00/month'),
            findsOneWidget,
          );

          await tester.tap(find.byKey(const Key('record_cancel_btn')));
          await _pumpUntilSettled(tester);
        } finally {
          await cleanupApp(tester, container, router);
        }
      },
    );
  });
}
