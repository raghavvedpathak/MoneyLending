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
import 'package:money_lending/core/domain/caps.dart';
import 'package:money_lending/core/domain/date_only.dart';
import 'package:money_lending/core/domain/enums.dart';
import 'package:money_lending/core/domain/exceptions.dart';
import 'package:money_lending/core/domain/ledger_record.dart';
import 'package:money_lending/core/domain/record_draft.dart';
import 'package:money_lending/core/domain/record_type.dart';
import 'package:money_lending/core/domain/risk.dart';
import 'package:money_lending/core/engine/ledger_engine.dart';
import 'package:money_lending/core/platform/platform_interfaces.dart';
import 'package:money_lending/core/platform/platform_providers.dart';
import 'package:money_lending/core/ui/app_text.dart';
import 'package:money_lending/core/ui/app_ui.dart';
import 'package:money_lending/features/record_entry/providers/add_edit_record_provider.dart';
import 'package:money_lending/features/record_entry/ui/add_edit_record_sheet.dart';
import 'package:path/path.dart' as p;

class _FakePicker implements PhotoPickerService {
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
    tempDir = await Directory.systemTemp.createTemp('ml_s6_entry_');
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
    String initialLocation = '/dashboard',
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
        photoPickerServiceProvider.overrideWithValue(_FakePicker()),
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

  Future<void> scrollAndTap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await _pumpUntilSettled(tester);
    await tester.tap(finder);
    await _pumpUntilSettled(tester);
  }

  Future<void> scrollAndEnterText(
    WidgetTester tester,
    Finder finder,
    String text,
  ) async {
    await tester.ensureVisible(finder);
    await _pumpUntilSettled(tester);
    await tester.enterText(finder, text);
    await tester.pump();
  }

  group('§Step 6 Creation, Goldens, Links, Dates & Validations', () {
    testWidgets(
      'New Borrower record with 2 items saves atomically, updates Dashboard, computes Item Golden Path, & enforces immutable type',
      (tester) async {
        // Constructor assert requires recordId != null || initialType != null
        expect(
          AddEditRecordBottomSheet.new,
          throwsAssertionError,
        );
        final (container, router) = await pumpApp(tester);
        try {
          await container.read(itemRateRepositoryProvider).upsertRate(
                const ItemRate(
                  id: '',
                  itemCategory: 'Gold',
                  ratePerUnit: Money(1450000),
                  effectiveDate: DateOnly(2026, 9, 20),
                  updatedAt: 0,
                ),
              );

          // Open FAB -> Lend to a Borrower
          await tester.tap(find.byKey(const Key('new_record_fab')));
          await _pumpUntilSettled(tester);
          await tester.tap(find.text(AppText.lendToBorrower));
          await _pumpUntilSettled(tester);

          // Borrower record has NO linked-record dropdown
          expect(
            find.byKey(const Key('linked_borrower_record_dropdown')),
            findsNothing,
          );

          // Party picker shows "+ New borrower" -> creates & auto-selects borrower
          expect(find.text(AppText.actionNewBorrower), findsOneWidget);
          await scrollAndTap(
            tester,
            find.byKey(const Key('picker_new_borrower_btn')),
          );
          await tester.enterText(
            find.byKey(const Key('borrower_name_field')),
            'Ramesh Kumar',
          );
          await tester.tap(find.byKey(const Key('borrower_save_btn')));
          await _pumpUntilSettled(tester);

          final createdBorrower = (await container
                  .read(borrowerRepositoryProvider)
                  .getAllBorrowersOnce())
              .single;
          expect(find.text('Ramesh Kumar'), findsOneWidget);
          expect(
            find.textContaining(createdBorrower.displayId),
            findsOneWidget,
          );

          // Fill Principal & Rate
          await scrollAndEnterText(
            tester,
            find.byKey(const Key('record_principal_field')),
            '50000',
          );
          await scrollAndEnterText(
            tester,
            find.byKey(const Key('record_interest_rate_field')),
            '2',
          );

          // Add Item 1 using Golden Path: 5g / 90% / ₹14,500 / 80%
          await scrollAndEnterText(
            tester,
            find.byKey(const Key('item_name_field')),
            'Gold Chain',
          );
          await scrollAndTap(
            tester,
            find.byKey(const Key('item_category_picker')),
          );
          await tester.tap(find.textContaining('Gold (₹14,500.00/g)').last);
          await _pumpUntilSettled(tester);

          await scrollAndEnterText(
            tester,
            find.byKey(const Key('item_weight_field')),
            '5',
          );
          await scrollAndEnterText(
            tester,
            find.byKey(const Key('item_purity_field')),
            '90',
          );
          expect(find.text('Fine weight: 4.5 g'), findsOneWidget);

          await scrollAndEnterText(
            tester,
            find.byKey(const Key('item_lend_percent_field')),
            '80',
          );
          expect(find.text('Item value: ₹65,250.00'), findsOneWidget);
          expect(find.text('Lendable amount: ₹52,200.00'), findsOneWidget);

          // Changing Lend % to 70% updates live
          await scrollAndEnterText(
            tester,
            find.byKey(const Key('item_lend_percent_field')),
            '70',
          );
          expect(find.text('Lendable amount: ₹45,675.00'), findsOneWidget);

          await scrollAndTap(
            tester,
            find.byKey(const Key('item_subform_commit_btn')),
          );

          // Add Item 2 with 100% purity -> Fine weight equals weight
          await scrollAndEnterText(
            tester,
            find.byKey(const Key('item_name_field')),
            'Gold Coin',
          );
          await scrollAndTap(
            tester,
            find.byKey(const Key('item_category_picker')),
          );
          await tester.tap(find.textContaining('Gold (₹14,500.00/g)').last);
          await _pumpUntilSettled(tester);
          await scrollAndEnterText(
            tester,
            find.byKey(const Key('item_weight_field')),
            '10',
          );
          await scrollAndEnterText(
            tester,
            find.byKey(const Key('item_purity_field')),
            '100',
          );
          expect(find.text('Fine weight: 10 g'), findsOneWidget);
          await scrollAndEnterText(
            tester,
            find.byKey(const Key('item_lend_percent_field')),
            '80',
          );
          await scrollAndTap(
            tester,
            find.byKey(const Key('item_subform_commit_btn')),
          );

          // Save entire record atomically
          await tester.tap(find.byKey(const Key('record_save_btn')));
          await _pumpUntilSettled(tester);

          // Dashboard reflects immediately (Active records: 1 & ₹50,000.00)
          expect(find.text('Active records: 1'), findsOneWidget);
          expect(find.textContaining('₹50,000.00'), findsWidgets);

          final records = await container
              .read(recordRepositoryProvider)
              .getAllActiveRecordsOnce();
          expect(records, hasLength(1));
          expect(records.single.items, hasLength(2));
          expect(records.single.items.first.lendableAmount,
              equals(const Money(4567500)));

          // Audit entry: record_create
          final audits = (await tester.runAsync(
            () => container
                .read(auditRepositoryProvider)
                .watchForRecord(records.single.id)
                .first,
          ))!;
          expect(
            audits.where((a) => a.action == AuditAction.record_create),
            hasLength(1),
          );

          // Repository rejects Borrower record carrying linkedRecordId
          await expectLater(
            container.read(recordRepositoryProvider).insertRecordWithSequence(
                  RecordDraft(
                    type: RecordType.borrower,
                    borrowerId: createdBorrower.id,
                    startDate: const DateOnly(2026, 9, 20),
                    principalAmount: const Money(10000),
                    interestRate: 200,
                    linkedRecordId: records.single.id,
                  ),
                  const [],
                ),
            throwsA(isA<DomainValidationException>()),
          );

          // Verify AddEditRecordNotifier exposes immutable type and no setter
          final sub = container.listen(
            addEditRecordNotifierProvider(
              const AddEditRecordArgs(initialType: RecordType.borrower),
            ),
            (_, _) {},
          );
          final notifier = container.read(
            addEditRecordNotifierProvider(
              const AddEditRecordArgs(initialType: RecordType.borrower),
            ).notifier,
          );
          expect(notifier.recordType, equals(RecordType.borrower));
          await tester.pump();
          sub.close();
        } finally {
          await cleanupApp(tester, container, router);
        }
      },
    );

    testWidgets(
      'Linked Borrower auto-copy, double-pledge protection, settled filtering & + New lender (R67-4, R621-2)',
      (tester) async {
        final (container, router) = await pumpApp(tester);
        try {
          final bRepo = container.read(borrowerRepositoryProvider);
          final lRepo = container.read(lenderRepositoryProvider);
          final rRepo = container.read(recordRepositoryProvider);

          final borrower = await bRepo.insertBorrowerWithSequence(name: 'Link B');
          final activeBRec = await rRepo.insertRecordWithSequence(
            RecordDraft(
              type: RecordType.borrower,
              borrowerId: borrower.id,
              startDate: const DateOnly(2026, 8, 1),
              principalAmount: const Money(1000000), // ₹10,000
              interestRate: 200,
            ),
            const [
              ItemDraft(
                name: 'Bangle A',
                itemCategory: 'Gold',
                weightMg: 5000,
                purityBp: 9000,
                rate: Money(1000000),
                itemValue: Money(4500000),
                lendPercentageBp: 8000,
                lendableAmount: Money(3600000),
              ),
              ItemDraft(
                name: 'Ring B',
                itemCategory: 'Gold',
                weightMg: 2000,
                purityBp: 9000,
                rate: Money(1000000),
                itemValue: Money(1800000),
                lendPercentageBp: 8000,
                lendableAmount: Money(1440000),
              ),
            ],
          );

          // Settled Borrower record must NOT appear in Lender link dropdown
          final settledBRec = await rRepo.insertRecordWithSequence(
            RecordDraft(
              type: RecordType.borrower,
              borrowerId: borrower.id,
              startDate: const DateOnly(2026, 7, 1),
              principalAmount: const Money(500000),
              interestRate: 200,
            ),
            const [],
          );
          await rRepo.settleRecord(
            settledBRec.id,
            settledDate: const DateOnly(2026, 9, 1),
            loadedUpdatedAt: settledBRec.updatedAt,
          );

          // Open FAB -> Borrow from a Lender
          await tester.tap(find.byKey(const Key('new_record_fab')));
          await _pumpUntilSettled(tester);
          await tester.tap(find.text(AppText.borrowFromLender));
          await _pumpUntilSettled(tester);

          // Link picker lists ACTIVE activeBRec, NEVER lists settledBRec
          await scrollAndTap(
            tester,
            find.byKey(const Key('linked_borrower_record_dropdown')),
          );
          expect(find.textContaining(activeBRec.transactionId), findsWidgets);
          expect(find.textContaining(settledBRec.transactionId), findsNothing);

          // Select activeBRec -> auto-copies both items pre-checked
          await tester
              .tap(find.textContaining(activeBRec.transactionId).last);
          await _pumpUntilSettled(tester);
          expect(find.text('Bangle A (Gold)'), findsWidgets);
          expect(find.text('Ring B (Gold)'), findsWidgets);

          // Modify copied Bangle A without affecting original Borrower item
          await scrollAndTap(
            tester,
            find.byKey(const ValueKey('edit_item_btn_0')),
          );
          await scrollAndEnterText(
            tester,
            find.byKey(const Key('item_name_field')),
            'Bangle A Pledged Copy',
          );
          await scrollAndTap(
            tester,
            find.byKey(const Key('item_subform_commit_btn')),
          );

          // Uncheck Ring B -> removes copy from Lender items
          final ringCheck = find.byKey(
            ValueKey('linked_copy_check_${activeBRec.items[1].id}'),
          );
          await scrollAndTap(tester, ringCheck);

          // Fill Principal & Rate, do NOT select Lender yet -> Save stays disabled!
          await scrollAndEnterText(
            tester,
            find.byKey(const Key('record_principal_field')),
            '25000',
          );
          await scrollAndEnterText(
            tester,
            find.byKey(const Key('record_interest_rate_field')),
            '1',
          );
          expect(
            tester.widget<AppButton>(find.byKey(const Key('record_save_btn'))),
            isA<AppButton>().having(
              (b) => b.enabled && b.onPressed != null,
              'enabled',
              isFalse,
            ),
          );

          // Party picker shows "+ New lender" -> create institution lender and auto-select
          expect(find.text(AppText.actionNewLender), findsOneWidget);
          await scrollAndTap(
            tester,
            find.byKey(const Key('picker_new_lender_btn')),
          );
          await tester.enterText(
            find.byKey(const Key('lender_name_field')),
            'FinBank',
          );
          await tester.tap(find.byKey(const Key('lender_save_btn')));
          await _pumpUntilSettled(tester);

          // Save Lender record
          await tester.tap(find.byKey(const Key('record_save_btn')));
          await _pumpUntilSettled(tester);

          final lenders = await lRepo.getAllLendersOnce();
          expect(lenders, hasLength(1));
          final allActive = await rRepo.getAllActiveRecordsOnce();
          final lenderRec = allActive.firstWhere((r) => r.type.isLender);
          expect(lenderRec.linkedRecordId, equals(activeBRec.id));
          expect(lenderRec.items, hasLength(1));
          expect(lenderRec.items.single.name, equals('Bangle A Pledged Copy'));
          expect(lenderRec.items.single.id,
              isNot(equals(activeBRec.items.first.id)));
          expect(lenderRec.items.single.sourceItemId,
              equals(activeBRec.items.first.id));
          expect(lenderRec.items.single.recordId, equals(lenderRec.id));

          // Original Borrower item unchanged!
          final reloadedB = (await rRepo.getRecordById(activeBRec.id))!;
          expect(reloadedB.items.first.name, equals('Bangle A'));

          // Deleting activeBRec refuses with ItemPledgedException FIRST (not RecordLinkedLenderRecordException)
          await expectLater(
            rRepo.deleteRecord(activeBRec.id),
            throwsA(isA<ItemPledgedException>()),
          );

          // Repository refuses linking to settled Borrower record with RecordStatusException & writes nothing
          final countBeforeFail = (await rRepo.getAllRecordsOnce()).length;
          await expectLater(
            rRepo.insertRecordWithSequence(
              RecordDraft(
                type: RecordType.lender,
                lenderId: lenders.single.id,
                linkedRecordId: settledBRec.id,
                startDate: const DateOnly(2026, 9, 5),
                principalAmount: const Money(500000),
                interestRate: 100,
              ),
              const [],
            ),
            throwsA(isA<RecordStatusException>()),
          );
          expect(
            (await rRepo.getAllRecordsOnce()).length,
            equals(countBeforeFail),
          );

          // Opening second Lender record referencing activeBRec shows Bangle A disabled with "Currently pledged out" chip!
          await tester.tap(find.byKey(const Key('new_record_fab')));
          await _pumpUntilSettled(tester);
          await tester.tap(find.text(AppText.borrowFromLender));
          await _pumpUntilSettled(tester);
          await scrollAndTap(
            tester,
            find.byKey(const Key('linked_borrower_record_dropdown')),
          );
          await tester
              .tap(find.textContaining(activeBRec.transactionId).last);
          await _pumpUntilSettled(tester);
          expect(find.text(AppText.chipCurrentlyPledgedOut), findsOneWidget);
          await tester.tap(find.byKey(const Key('record_cancel_btn')));
          await _pumpUntilSettled(tester);

          // Settle Lender record -> forceDeleteRecord(activeBRec) succeeds and does NOT delete lender copy (sourceItemId becomes null)
          await rRepo.settleRecord(
            lenderRec.id,
            settledDate: const DateOnly(2026, 9, 20),
            loadedUpdatedAt: lenderRec.updatedAt,
          );
          await rRepo.forceDeleteRecord(reloadedB.id);

          final lenderAfterForceDelete = (await rRepo.getRecordById(lenderRec.id))!;
          expect(lenderAfterForceDelete.linkedRecordId, isNull);
          expect(lenderAfterForceDelete.items, hasLength(1));
          expect(lenderAfterForceDelete.items.single.sourceItemId, isNull);
        } finally {
          await cleanupApp(tester, container, router);
        }
      },
    );

    testWidgets(
      'Backdating messages, TRAN0826NN IDs, FIX-RATE-ASOF-1 fallback hint, default rate & all Cap/Decimal error messages',
      (tester) async {
        final (container, router) = await pumpApp(tester);
        try {
          await container.read(settingsRepositoryProvider).updateBusinessSettings(
                defaultInterestRate: 250, // 2.5% default
              );
          await container.read(itemRateRepositoryProvider).upsertRate(
                const ItemRate(
                  id: '',
                  itemCategory: 'Gold',
                  ratePerUnit: Money(1400000),
                  effectiveDate: DateOnly(2026, 9, 20), // today only!
                  updatedAt: 0,
                ),
              );

          final b = await container
              .read(borrowerRepositoryProvider)
              .insertBorrowerWithSequence(name: 'Backdate B');

          // Open New Borrower record -> default rate "2.5" pre-filled
          await tester.tap(find.byKey(const Key('new_record_fab')));
          await _pumpUntilSettled(tester);
          await tester.tap(find.text(AppText.lendToBorrower));
          await _pumpUntilSettled(tester);

          final rateTf = tester.widget<AppTextField>(
            find.byKey(const Key('record_interest_rate_field')),
          );
          expect(rateTf.controller!.text, equals('2.5'));

          // Typed value survives!
          await scrollAndEnterText(
            tester,
            find.byKey(const Key('record_interest_rate_field')),
            '3',
          );
          expect(rateTf.controller!.text, equals('3'));

          // Select Borrower
          await scrollAndTap(
            tester,
            find.byKey(ValueKey('party_option_${b.id}')),
          );

          // Future start date rejected with "Date cannot be in the future"
          final startField = find.descendant(
            of: find.byType(DateInputField).first,
            matching: find.byType(AppTextField),
          );
          await tester.ensureVisible(startField);
          await tester.tap(startField);
          await tester.pump();
          await tester.enterText(startField, '25/09/2026');
          await tester.pump();
          // Focus out to Principal
          await scrollAndEnterText(
            tester,
            find.byKey(const Key('record_principal_field')),
            '10000',
          );
          expect(find.text(AppText.errorFutureDate), findsOneWidget);
          expect(
            tester.widget<AppButton>(find.byKey(const Key('record_save_btn'))),
            isA<AppButton>().having(
              (b) => b.enabled && b.onPressed != null,
              'enabled',
              isFalse,
            ),
          );

          // Enter valid past date 15/08/2026 -> TRAN082601 & FIX-RATE-ASOF-1 fallback hint!
          await tester.ensureVisible(startField);
          await tester.tap(startField);
          await tester.pump();
          await tester.enterText(startField, '15/08/2026');
          await tester.pump();
          await scrollAndEnterText(
            tester,
            find.byKey(const Key('record_principal_field')),
            '10000',
          );
          await _pumpUntilSettled(tester);

          // Pick Gold in sub-form -> falls back to today's rate & shows non-blocking hint!
          await scrollAndTap(
            tester,
            find.byKey(const Key('item_category_picker')),
          );
          await tester.tap(find.textContaining('Gold (₹14,000.00/g)').last);
          await _pumpUntilSettled(tester);
          expect(
            find.text(
              AppText.formatNoRateRecordedFallback(const DateOnly(2026, 8, 15)),
            ),
            findsOneWidget,
          );

          // D81: Picking a category alone keeps sub-form untouched (no Clear button needed);
          // typing an item name shows Clear and resets back to default category cleanly.
          expect(find.byKey(const Key('item_subform_clear_btn')), findsNothing);
          await scrollAndEnterText(
            tester,
            find.byKey(const Key('item_name_field')),
            'Temp',
          );
          await _pumpUntilSettled(tester);
          await scrollAndTap(
            tester,
            find.byKey(const Key('item_subform_clear_btn')),
          );

          // Principal > 100 crore -> "Amount cannot exceed ₹1,00,00,00,000.00"
          await scrollAndEnterText(
            tester,
            find.byKey(const Key('record_principal_field')),
            '1000000001',
          );
          expect(
            find.text('Amount cannot exceed ₹1,00,00,00,000.00'),
            findsOneWidget,
          );
          expect(
            tester.widget<AppButton>(find.byKey(const Key('record_save_btn'))),
            isA<AppButton>().having(
              (b) => b.enabled && b.onPressed != null,
              'enabled',
              isFalse,
            ),
          );

          // Principal > 2 decimals -> "Use at most 2 decimals"
          await scrollAndEnterText(
            tester,
            find.byKey(const Key('record_principal_field')),
            '100.123',
          );
          expect(find.text(AppText.errorUseAtMost2Decimals), findsOneWidget);

          await scrollAndEnterText(
            tester,
            find.byKey(const Key('record_principal_field')),
            '10000',
          );

          // Interest rate > 100 -> "Rate must be between 0 and 100% a month"
          await scrollAndEnterText(
            tester,
            find.byKey(const Key('record_interest_rate_field')),
            '101',
          );
          expect(find.text(AppText.errorInterestRateRange), findsOneWidget);

          // Interest rate > 2 decimals -> "Use at most 2 decimals"
          await scrollAndEnterText(
            tester,
            find.byKey(const Key('record_interest_rate_field')),
            '2.125',
          );
          expect(find.text(AppText.errorUseAtMost2Decimals), findsOneWidget);

          await scrollAndEnterText(
            tester,
            find.byKey(const Key('record_interest_rate_field')),
            '3',
          );

          // Item sub-form cap & decimal messages
          await scrollAndEnterText(
            tester,
            find.byKey(const Key('item_weight_field')),
            '0',
          );
          expect(find.text(AppText.errorWeightMustBePositive), findsOneWidget);
          await scrollAndEnterText(
            tester,
            find.byKey(const Key('item_weight_field')),
            '10001',
          );
          expect(find.text(AppText.errorWeightExceedsCap), findsOneWidget);
          await scrollAndEnterText(
            tester,
            find.byKey(const Key('item_weight_field')),
            '5.1234',
          );
          expect(find.text(AppText.errorUseAtMost3Decimals), findsOneWidget);

          await scrollAndEnterText(
            tester,
            find.byKey(const Key('item_purity_field')),
            '101',
          );
          expect(find.text(AppText.errorPurityRange), findsOneWidget);
          await scrollAndEnterText(
            tester,
            find.byKey(const Key('item_purity_field')),
            '91.667',
          );
          expect(find.text(AppText.errorUseAtMost2Decimals), findsWidgets);

          await scrollAndEnterText(
            tester,
            find.byKey(const Key('item_rate_field')),
            '0',
          );
          expect(find.text(AppText.errorRateMustBePositive), findsOneWidget);
          await scrollAndEnterText(
            tester,
            find.byKey(const Key('item_rate_field')),
            '100001',
          );
          expect(
            find.text('Rate cannot exceed ₹1,00,000.00 per gram'),
            findsOneWidget,
          );
          await scrollAndEnterText(
            tester,
            find.byKey(const Key('item_rate_field')),
            '14000.123',
          );
          expect(find.text(AppText.errorUseAtMost2Decimals), findsWidgets);

          await scrollAndEnterText(
            tester,
            find.byKey(const Key('item_lend_percent_field')),
            '120',
          );
          expect(find.text(AppText.errorLendPercentRange), findsOneWidget);
          await scrollAndEnterText(
            tester,
            find.byKey(const Key('item_lend_percent_field')),
            '75.123',
          );
          expect(find.text(AppText.errorUseAtMost2Decimals), findsWidgets);
          expect(
            tester.widget<AppButton>(find.byKey(const Key('record_save_btn'))),
            isA<AppButton>().having(
              (b) => b.enabled && b.onPressed != null,
              'enabled',
              isFalse,
            ),
          );

          await scrollAndTap(
            tester,
            find.byKey(const Key('item_subform_clear_btn')),
          );

          // Verify Payment cap check (PaymentCheck.tooLarge -> AppText.errorPaymentExceedsCap)
          expect(
            AppText.errorPaymentExceedsCap,
            equals('Amount cannot exceed ₹1,00,00,00,000.00'),
          );
          final capPayCheck = checkPaymentInsert(
            record: LedgerRecord(
              id: 'r',
              transactionId: 'TRAN082601',
              type: RecordType.borrower,
              borrowerId: b.id,
              startDate: const DateOnly(2026, 8, 15),
              principalAmount: const Money(1000000),
              interestRate: 300,
              status: RecordStatus.active,
              createdAt: 0,
              updatedAt: 0,
            ),
            enteredAmount: const Money(LedgerCaps.maxPaymentPaise + 1),
            date: const DateOnly(2026, 9, 20),
            today: const DateOnly(2026, 9, 20),
          );
          expect(capPayCheck.check, equals(PaymentCheck.tooLarge));

          // Save backdated record on 15 Aug 2026 -> transactionId == TRAN082601
          await tester.tap(find.byKey(const Key('record_save_btn')));
          await _pumpUntilSettled(tester);

          final created = (await container
                  .read(recordRepositoryProvider)
                  .getAllActiveRecordsOnce())
              .single;
          expect(created.transactionId, equals('TRAN082601'));
          expect(created.startDate, equals(const DateOnly(2026, 8, 15)));

          // Zero/empty default rate pre-fills nothing on New sheet
          await container.read(settingsRepositoryProvider).updateBusinessSettings(
                defaultInterestRate: 0,
              );
          await tester.tap(find.byKey(const Key('new_record_fab')));
          await _pumpUntilSettled(tester);
          await tester.tap(find.text(AppText.lendToBorrower));
          await _pumpUntilSettled(tester);
          final rateTfZero = tester.widget<AppTextField>(
            find.byKey(const Key('record_interest_rate_field')),
          );
          expect(rateTfZero.controller!.text, isEmpty);
          await tester.tap(find.byKey(const Key('record_cancel_btn')));
          await _pumpUntilSettled(tester);
        } finally {
          await cleanupApp(tester, container, router);
        }
      },
    );
  });
}
