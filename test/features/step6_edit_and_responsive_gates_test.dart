import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:image/image.dart' as img;
import 'package:money_lending/app/app_launchers.dart';
import 'package:money_lending/app/router.dart';
import 'package:money_lending/core/clock/clock.dart';
import 'package:money_lending/core/data/database/database.dart' show AppDatabase;
import 'package:money_lending/core/data/providers/repository_providers.dart';
import 'package:money_lending/core/domain/date_only.dart';
import 'package:money_lending/core/domain/enums.dart';
import 'package:money_lending/core/domain/exceptions.dart';
import 'package:money_lending/core/domain/record_draft.dart';
import 'package:money_lending/core/domain/record_type.dart';
import 'package:money_lending/core/domain/risk.dart';
import 'package:money_lending/core/engine/ledger_engine.dart';
import 'package:money_lending/core/platform/platform_interfaces.dart';
import 'package:money_lending/core/platform/platform_providers.dart';
import 'package:money_lending/core/ui/app_text.dart';
import 'package:money_lending/core/ui/app_ui.dart';
import 'package:money_lending/core/ui/full_screen_photo_viewer.dart';
import 'package:money_lending/features/record_entry/ui/add_edit_record_sheet.dart';
import 'package:path/path.dart' as p;

Uint8List _testPng({int r = 200, int g = 160, int b = 40}) {
  final image = img.Image(width: 120, height: 120);
  img.fill(image, color: img.ColorRgb8(r, g, b));
  return Uint8List.fromList(img.encodePng(image));
}

class _QueuePhotoPicker implements PhotoPickerService {
  bool allowCamera = false;
  final List<Uint8List?> queue = [];

  @override
  bool get canTakePhoto => allowCamera;

  @override
  Future<Uint8List?> pickPhoto() async =>
      queue.isEmpty ? null : queue.removeAt(0);

  @override
  Future<Uint8List?> takePhoto() async =>
      queue.isEmpty ? null : queue.removeAt(0);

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
  late _QueuePhotoPicker picker;

  setUp(() async {
    Clock.reset();
    Clock.setTestDateTime(DateTime(2026, 9, 20, 10, 0, 0));
    tempDir = await Directory.systemTemp.createTemp('ml_s6_edit_');
    db = AppDatabase.inMemory();
    picker = _QueuePhotoPicker();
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
    double textScale = 1.0,
    EdgeInsets viewInsets = EdgeInsets.zero,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    tester.view.viewInsets = FakeViewPadding(
      bottom: viewInsets.bottom,
      left: viewInsets.left,
      right: viewInsets.right,
      top: viewInsets.top,
    );
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);

    final container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWith((ref) => db),
        imagesRootPathProvider
            .overrideWithValue(p.join(tempDir.path, 'images')),
        photoPickerServiceProvider.overrideWithValue(picker),
      ],
    );

    final router = createAppRouter(initialLocation: initialLocation);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(
          theme: AppTheme.lightTheme,
          routerConfig: router,
          builder: (context, child) {
            return MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: TextScaler.linear(textScale),
              ),
              child: child!,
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

  group('§Step 6 Edit Mode, Confirmations, Photos, Keyboard & Matrix', () {
    testWidgets(
      'Edit mode entry point (hidden on SETTLED), D62 party change -> locked + race hint, linkedRecordId preserved, & date/endDate rules',
      (tester) async {
        final (container, router) = await pumpApp(tester);
        try {
          final bRepo = container.read(borrowerRepositoryProvider);
          final lRepo = container.read(lenderRepositoryProvider);
          final rRepo = container.read(recordRepositoryProvider);

          final b1 = await bRepo.insertBorrowerWithSequence(name: 'Alpha B');
          final b2 = await bRepo.insertBorrowerWithSequence(name: 'Beta B');
          final l1 = await lRepo.insertLenderWithSequence(
            lenderType: LenderType.individual,
            name: 'Lender One',
          );

          final bRec = await rRepo.insertRecordWithSequence(
            RecordDraft(
              type: RecordType.borrower,
              borrowerId: b1.id,
              startDate: const DateOnly(2026, 7, 10),
              principalAmount: const Money(1000000), // ₹10,000
              interestRate: 200,
            ),
            const [],
          );
          final lRec = await rRepo.insertRecordWithSequence(
            RecordDraft(
              type: RecordType.lender,
              lenderId: l1.id,
              linkedRecordId: bRec.id,
              startDate: const DateOnly(2026, 8, 1),
              principalAmount: const Money(800000),
              interestRate: 100,
            ),
            const [],
          );

          // 1. Open RecordDetail for lRec -> Edit shows pre-populated linked Borrower record + saves preserving link!
          router.go('/record/${lRec.id}');
          await _pumpUntilSettled(tester);
          expect(find.byKey(const Key('record_detail_edit_btn')), findsOneWidget);
          await tester.tap(find.byKey(const Key('record_detail_edit_btn')));
          await _pumpUntilSettled(tester);

          // Linked Borrower record name shown in picker
          expect(find.textContaining('Alpha B'), findsWidgets);
          expect(find.textContaining(bRec.transactionId), findsWidgets);

          // Lender date before linked Borrower start (10 July 2026) -> "Cannot be before 10 July 2026"
          final lenderStartTf = find.descendant(
            of: find.byType(DateInputField).first,
            matching: find.byType(AppTextField),
          );
          await scrollAndEnterText(tester, lenderStartTf, '01/07/2026');
          await scrollAndEnterText(
            tester,
            find.byKey(const Key('record_principal_field')),
            '8500',
          );
          expect(
            find.text(AppText.formatCannotBeBefore(const DateOnly(2026, 7, 10))),
            findsOneWidget,
          );
          final saveBtnWidget = tester.widget<AppButton>(
            find.byKey(const Key('record_save_btn')),
          );
          expect(
            saveBtnWidget.enabled && saveBtnWidget.onPressed != null,
            isFalse,
          );

          // Valid backdate + keep link -> saves keeping transactionId & linkedRecordId!
          await scrollAndEnterText(tester, lenderStartTf, '05/08/2026');
          await scrollAndEnterText(
            tester,
            find.byKey(const Key('record_principal_field')),
            '8500',
          );
          await tester.tap(find.byKey(const Key('record_save_btn')));
          await _pumpUntilSettled(tester);

          final updatedLRec = (await rRepo.getRecordById(lRec.id))!;
          expect(updatedLRec.transactionId, equals(lRec.transactionId));
          expect(updatedLRec.startDate, equals(const DateOnly(2026, 8, 5)));
          expect(updatedLRec.linkedRecordId, equals(bRec.id));

          // 2. Open Edit on Borrower record bRec (0 payments):
          // Move date AFTER earliest linked Lender date (5 Aug 2026) -> "Cannot be after 5 August 2026"
          router.go('/record/${bRec.id}');
          await _pumpUntilSettled(tester);
          await tester.tap(find.byKey(const Key('record_detail_edit_btn')));
          await _pumpUntilSettled(tester);

          final bStartTf = find.descendant(
            of: find.byType(DateInputField).first,
            matching: find.byType(AppTextField),
          );
          await scrollAndEnterText(tester, bStartTf, '10/08/2026');
          await scrollAndEnterText(
            tester,
            find.byKey(const Key('record_principal_field')),
            '10000',
          );
          expect(
            find.text(AppText.formatCannotBeAfter(const DateOnly(2026, 8, 5))),
            findsOneWidget,
          );
          await scrollAndEnterText(tester, bStartTf, '10/07/2026');

          // Change party (0 payments -> party picker offered!) from Alpha B -> Beta B
          await scrollAndTap(
            tester,
            find.byKey(const Key('borrower_picker_selector')),
          );
          await scrollAndTap(
            tester,
            find.byKey(ValueKey('party_option_${b2.id}')),
          );
          await tester.tap(find.byKey(const Key('record_save_btn')));
          await _pumpUntilSettled(tester);

          var reloadedB = (await rRepo.getRecordById(bRec.id))!;
          expect(reloadedB.borrowerId, equals(b2.id));
          final auditsAfterParty = (await tester.runAsync(
            () => container
                .read(auditRepositoryProvider)
                .watchForRecord(bRec.id)
                .first,
          ))!;
          final partyAudit = auditsAfterParty
              .where((a) => a.action == AuditAction.record_edit)
              .first;
          expect(
            jsonDecode(partyAudit.oldValue!)['borrowerDisplayId'],
            equals(b1.displayId),
          );
          expect(
            jsonDecode(partyAudit.newValue!)['borrowerDisplayId'],
            equals(b2.displayId),
          );

          // 3. Concurrency race (D62): open edit while 0 payments, add payment in background, change party & save -> PartyLocked hint & writes nothing!
          await tester.tap(find.byKey(const Key('record_detail_edit_btn')));
          await _pumpUntilSettled(tester);
          await scrollAndTap(
            tester,
            find.byKey(const Key('borrower_picker_selector')),
          );
          await scrollAndTap(
            tester,
            find.byKey(ValueKey('party_option_${b1.id}')),
          );

          // Concurrent payment added while sheet open!
          await rRepo.addPayment(
            recordId: bRec.id,
            amount: const Money(50000),
            date: const DateOnly(2026, 8, 10),
            loadedUpdatedAt: reloadedB.updatedAt,
          );
          await tester.tap(find.byKey(const Key('record_save_btn')));
          await _pumpUntilSettled(tester);

          // PartyLocked switches sheet to read-only + shows hint & writes nothing!
          expect(find.text(AppText.partyLockedHint), findsOneWidget);
          expect((await rRepo.getRecordById(bRec.id))!.borrowerId, equals(b2.id));
          await tester.tap(find.byKey(const Key('record_cancel_btn')));
          await _pumpUntilSettled(tester);

          // 4. Reopen Edit after payment exists -> Party AND Date both show read-only + hints!
          await tester.tap(find.byKey(const Key('record_detail_edit_btn')));
          await _pumpUntilSettled(tester);
          expect(find.text(AppText.partyLockedHint), findsOneWidget);
          expect(find.text(AppText.dateLockedWithAdvancesHint), findsOneWidget);
          // Saving without changing party succeeds!
          await tester.tap(find.byKey(const Key('record_save_btn')));
          await _pumpUntilSettled(tester);

          // 5. Settled Borrower record still allows unchanged linked Lender edit, and hides Edit button on SETTLED detail!
          await rRepo.settleRecord(
            bRec.id,
            settledDate: const DateOnly(2026, 9, 20),
            loadedUpdatedAt: (await rRepo.getRecordById(bRec.id))!.updatedAt,
          );
          router.go('/record/${bRec.id}');
          await _pumpUntilSettled(tester);
          expect(find.byKey(const Key('record_detail_edit_btn')), findsNothing);

          // Edit active lRec linked to settled bRec -> link is read-only & saves cleanly; relinking to settled refuses with RecordStatusException
          router.go('/record/${lRec.id}');
          await _pumpUntilSettled(tester);
          await tester.tap(find.byKey(const Key('record_detail_edit_btn')));
          await _pumpUntilSettled(tester);
          expect(
            find.byKey(const Key('linked_record_readonly_card')),
            findsOneWidget,
          );
          await scrollAndEnterText(
            tester,
            find.byKey(const Key('record_interest_rate_field')),
            '1.5',
          );
          await tester.tap(find.byKey(const Key('record_save_btn')));
          await _pumpUntilSettled(tester);
          expect((await rRepo.getRecordById(lRec.id))!.interestRate, equals(150));

          final currL = (await rRepo.getRecordById(lRec.id))!;
          final extraL = await rRepo.insertRecordWithSequence(
            RecordDraft(
              type: RecordType.lender,
              lenderId: l1.id,
              startDate: const DateOnly(2026, 8, 10),
              principalAmount: const Money(500000),
              interestRate: 100,
            ),
            const [],
          );
          await expectLater(
            rRepo.updateRecord(
              extraL.id,
              RecordDraft(
                type: RecordType.lender,
                lenderId: l1.id,
                linkedRecordId: bRec.id, // relinking to settled Borrower record!
                startDate: const DateOnly(2026, 8, 10),
                principalAmount: const Money(500000),
                interestRate: 100,
              ),
              const [],
              loadedUpdatedAt: extraL.updatedAt,
            ),
            throwsA(isA<RecordStatusException>()),
          );
          expect(currL.linkedRecordId, equals(bRec.id));
        } finally {
          await cleanupApp(tester, container, router);
        }
      },
    );

    testWidgets(
      'EndDate caps & flat interest, split confirmation (Cancel/Confirm), item description/photo audit w/o confirm & 5-photo viewer',
      (tester) async {
        final (container, router) = await pumpApp(tester);
        try {
          final b = await container
              .read(borrowerRepositoryProvider)
              .insertBorrowerWithSequence(name: 'EndDate B');
          final rRepo = container.read(recordRepositoryProvider);
          await container.read(itemRateRepositoryProvider).upsertRate(
                const ItemRate(
                  id: '',
                  itemCategory: 'Gold',
                  ratePerUnit: Money(1400000),
                  effectiveDate: DateOnly(2026, 9, 20),
                  updatedAt: 0,
                ),
              );

          var rec = await rRepo.insertRecordWithSequence(
            RecordDraft(
              type: RecordType.borrower,
              borrowerId: b.id,
              startDate: const DateOnly(2026, 9, 20),
              principalAmount: const Money(1000000), // ₹10,000 @ 2%/mo -> ₹200/mo
              interestRate: 200,
            ),
            const [
              ItemDraft(
                name: 'Chain',
                itemCategory: 'Gold',
                description: 'Original desc',
                weightMg: 5000,
                purityBp: 9000,
                rate: Money(1400000),
                itemValue: Money(6300000),
                lendPercentageBp: 8000,
                lendableAmount: Money(5040000),
              ),
            ],
          );

          // Add a payment on 20 Sep 2026
          await rRepo.addPayment(
            recordId: rec.id,
            amount: const Money(50000),
            date: const DateOnly(2026, 9, 20),
            loadedUpdatedAt: rec.updatedAt,
          );

          router.go('/record/${rec.id}');
          await _pumpUntilSettled(tester);

          // 1. Edit ONLY item description & add photos (up to 5) -> NO split confirmation & writes record_edit audit!
          await tester.tap(find.byKey(const Key('record_detail_edit_btn')));
          await _pumpUntilSettled(tester);

          await scrollAndTap(tester, find.byKey(const ValueKey('edit_item_btn_0')));
          await scrollAndEnterText(
            tester,
            find.byKey(const Key('item_description_field')),
            'Updated 22k description',
          );

          // Add 5 photos -> 6th blocked (choose button disabled) -> remove 1 -> tap thumb -> FullScreenPhotoViewer!
          for (int i = 0; i < 5; i++) {
            picker.queue.add(_testPng(r: 50 + i * 30, g: 120, b: 200));
            await scrollAndTap(
              tester,
              find.byKey(const Key('item_photo_choose_btn')),
            );
            // Allow compute isolate image processing
            for (int tick = 0; tick < 60; tick++) {
              await tester.runAsync(
                  () => Future<void>.delayed(const Duration(milliseconds: 25)));
              await tester.pump(const Duration(milliseconds: 25));
              if (find.text('Item photos (${i + 1}/5)').evaluate().isNotEmpty) {
                break;
              }
            }
          }
          final choosePhotoBtn = tester.widget<AppButton>(
            find.byKey(const Key('item_photo_choose_btn')),
          );
          expect(
            choosePhotoBtn.enabled && choosePhotoBtn.onPressed != null,
            isFalse,
          );

          // Remove 1 photo so 4 remain, then tap thumbnail to open full-screen viewer
          final removeButtons = find.byWidgetPredicate(
            (w) =>
                w.key is ValueKey<String> &&
                (w.key as ValueKey<String>).value.startsWith('remove_photo_'),
          );
          await scrollAndTap(tester, removeButtons.last);
          expect(find.text('Item photos (4/5)'), findsOneWidget);

          await scrollAndTap(
            tester,
            find.byKey(const Key('item_photo_thumb_0')),
          );
          expect(find.byType(FullScreenPhotoViewer), findsOneWidget);
          await tester.tap(find.byIcon(AppIcons.close).first);
          await _pumpUntilSettled(tester);

          await scrollAndTap(
            tester,
            find.byKey(const Key('item_subform_commit_btn')),
          );

          final auditsBeforeDescSave = (await tester.runAsync(
            () => container
                .read(auditRepositoryProvider)
                .watchForRecord(rec.id)
                .first,
          ))!
              .length;
          await tester.tap(find.byKey(const Key('record_save_btn')));
          for (int tick = 0; tick < 80; tick++) {
            await tester.runAsync(
                () => Future<void>.delayed(const Duration(milliseconds: 25)));
            await tester.pump(const Duration(milliseconds: 25));
            if (find.byType(AddEditRecordBottomSheet).evaluate().isEmpty) {
              break;
            }
          }
          await _pumpUntilSettled(tester);

          // Saved directly WITHOUT split confirmation dialog!
          expect(find.text('Recalculate payment splits?'), findsNothing);
          final auditsAfterDescSave = (await tester.runAsync(
            () => container
                .read(auditRepositoryProvider)
                .watchForRecord(rec.id)
                .first,
          ))!;
          expect(auditsAfterDescSave.length, equals(auditsBeforeDescSave + 1));

          // 2. Edit End Date validation rules + Cancel confirmation writes NOTHING + Confirm reallocates
          await tester.tap(find.byKey(const Key('record_detail_edit_btn')));
          await _pumpUntilSettled(tester);

          await scrollAndTap(
            tester,
            find.byKey(const Key('no_end_date_checkbox')),
          );
          final endDateTf = find.descendant(
            of: find.byType(DateInputField).last,
            matching: find.byType(AppTextField),
          );

          // Before start rejected
          await scrollAndEnterText(tester, endDateTf, '19/09/2026');
          await scrollAndEnterText(
            tester,
            find.byKey(const Key('record_interest_rate_field')),
            '2',
          );
          expect(find.text(AppText.errorEndDateBeforeStart), findsOneWidget);

          // > 600 months rejected (20 Sep 2076 + 1 month)
          await scrollAndEnterText(tester, endDateTf, '21/10/2076');
          await scrollAndEnterText(
            tester,
            find.byKey(const Key('record_interest_rate_field')),
            '2',
          );
          expect(find.text(AppText.errorSpanExceeds600Months), findsOneWidget);

          // Set 20 Nov 2026 & change rate to 3% -> Confirmation shows "This recalculates 1 payment splits...", old & new Total due; Cancel writes nothing!
          await scrollAndEnterText(tester, endDateTf, '20/11/2026');
          await scrollAndEnterText(
            tester,
            find.byKey(const Key('record_interest_rate_field')),
            '3',
          );
          await tester.tap(find.byKey(const Key('record_save_btn')));
          await _pumpUntilSettled(tester);

          expect(
            find.text(AppText.formatRecalculatesSplits(1)),
            findsOneWidget,
          );
          expect(find.textContaining('Previous Total due:'), findsOneWidget);
          expect(find.textContaining('New Total due:'), findsOneWidget);

          final countBeforeCancelConfirm = (await tester.runAsync(
            () => container
                .read(auditRepositoryProvider)
                .watchForRecord(rec.id)
                .first,
          ))!
              .length;
          await tester.tap(find.byKey(const Key('split_confirm_cancel_btn')));
          await _pumpUntilSettled(tester);
          expect(
            (await tester.runAsync(
              () => container
                  .read(auditRepositoryProvider)
                  .watchForRecord(rec.id)
                  .first,
            ))!
                .length,
            equals(countBeforeCancelConfirm),
          );
          expect((await rRepo.getRecordById(rec.id))!.interestRate, equals(200));

          // Now Confirm -> updates endDate, reallocates splits (Step 3 invariant holds), RecordDetail shows "Interest stops on 20 November 2026", interest flat after 20 Nov 2026!
          await tester.tap(find.byKey(const Key('record_save_btn')));
          await _pumpUntilSettled(tester);
          await tester.tap(find.byKey(const Key('split_confirm_proceed_btn')));
          await _pumpUntilSettled(tester);

          expect(
            find.text(AppText.formatInterestStopsOn(const DateOnly(2026, 11, 20))),
            findsOneWidget,
          );

          final finalRec = (await rRepo.getRecordById(rec.id))!;
          expect(finalRec.endDate, equals(const DateOnly(2026, 11, 20)));
          expect(finalRec.interestRate, equals(300));
          // Flat after 20 Nov 2026: accrued at 20 Dec 2026 == accrued at 20 Nov 2026
          final finNov = calculateRecordFinancials(
            finalRec,
            const DateOnly(2026, 11, 20),
          );
          final finDec = calculateRecordFinancials(
            finalRec,
            const DateOnly(2026, 12, 20),
          );
          expect(finDec.totalInterest, equals(finNov.totalInterest));
          expect(
            finalRec.payments.single.interestPaid +
                finalRec.payments.single.principalPaid,
            equals(finalRec.payments.single.amount),
          );
        } finally {
          await cleanupApp(tester, container, router);
        }
      },
    );

    testWidgets(
      'Windows Tab order, Enter in sub-form adds item vs Enter outside submits, Esc cancels',
      (tester) async {
        final (container, router) = await pumpApp(
          tester,
          initialLocation: '/dashboard',
          size: const Size(1280, 900),
        );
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
          final b = await container
              .read(borrowerRepositoryProvider)
              .insertBorrowerWithSequence(name: 'Key B');

          await tester.tap(find.byKey(const Key('new_record_fab')));
          await _pumpUntilSettled(tester);
          await tester.tap(find.text(AppText.lendToBorrower));
          await _pumpUntilSettled(tester);

          // Centered dialog maxWidth <= 640 dp on Windows desktop width
          final dialogBox = tester.getSize(
            find.byKey(const Key('adaptive_modal_dialog_surface')),
          );
          expect(dialogBox.width, lessThanOrEqualTo(640.0));

          // Esc closes cleanly when untouched
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await _pumpUntilSettled(tester);
          expect(find.byType(AddEditRecordBottomSheet), findsNothing);

          // Dirty form + Esc prompts "Discard changes?" before closing (Step 1 FIX-TARGETSDK-1)
          await tester.tap(find.byKey(const Key('new_record_fab')));
          await _pumpUntilSettled(tester);
          await tester.tap(find.text(AppText.lendToBorrower));
          await _pumpUntilSettled(tester);
          await scrollAndEnterText(
            tester,
            find.byKey(const Key('record_principal_field')),
            '5000',
          );
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await _pumpUntilSettled(tester);
          expect(find.text(AppText.dialogDiscardChangesTitle), findsOneWidget);
          await tester.tap(find.text(AppText.actionKeepEditing));
          await _pumpUntilSettled(tester);
          expect(find.byType(AddEditRecordBottomSheet), findsOneWidget);
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await _pumpUntilSettled(tester);
          await tester.tap(find.text(AppText.actionDiscard));
          await _pumpUntilSettled(tester);
          expect(find.byType(AddEditRecordBottomSheet), findsNothing);

          // Reopen
          await tester.tap(find.byKey(const Key('new_record_fab')));
          await _pumpUntilSettled(tester);
          await tester.tap(find.text(AppText.lendToBorrower));
          await _pumpUntilSettled(tester);

          await scrollAndTap(tester, find.byKey(ValueKey('party_option_${b.id}')));
          await scrollAndEnterText(
            tester,
            find.byKey(const Key('record_principal_field')),
            '20000',
          );
          await scrollAndEnterText(
            tester,
            find.byKey(const Key('record_interest_rate_field')),
            '2',
          );

          // Pick Gold category then verify Tab order inside ItemEntrySubForm: Name -> Category -> Weight -> Purity -> Rate -> Lend %
          await scrollAndTap(
            tester,
            find.byKey(const Key('item_category_picker')),
          );
          await tester.tap(find.textContaining('Gold (₹14,500.00/g)').last);
          await _pumpUntilSettled(tester);

          final nameFinder = find.byKey(const Key('item_name_field'));
          await tester.ensureVisible(nameFinder);
          await tester.tap(nameFinder);
          await tester.pump();
          await tester.enterText(nameFinder, 'Tab Chain');
          await tester.pump();

          await tester.sendKeyEvent(LogicalKeyboardKey.tab); // -> Category
          await tester.pump();
          await tester.sendKeyEvent(LogicalKeyboardKey.tab); // -> Weight
          await tester.pump();
          expect(
            tester.widget<AppTextField>(find.byKey(const Key('item_weight_field'))).focusNode!.hasFocus,
            isTrue,
          );
          await tester.enterText(find.byKey(const Key('item_weight_field')), '5');

          await tester.sendKeyEvent(LogicalKeyboardKey.tab); // -> Purity
          await tester.pump();
          expect(
            tester.widget<AppTextField>(find.byKey(const Key('item_purity_field'))).focusNode!.hasFocus,
            isTrue,
          );
          await tester.enterText(find.byKey(const Key('item_purity_field')), '90');

          await tester.sendKeyEvent(LogicalKeyboardKey.tab); // -> Rate
          await tester.pump();
          await tester.sendKeyEvent(LogicalKeyboardKey.tab); // -> Lend %
          await tester.pump();
          expect(
            tester.widget<AppTextField>(find.byKey(const Key('item_lend_percent_field'))).focusNode!.hasFocus,
            isTrue,
          );
          await tester.enterText(find.byKey(const Key('item_lend_percent_field')), '80');
          await tester.pump();

          // D82: Soft-keyboard Done on Android closes keyboard / moves focus only and never commits or submits!
          await tester.testTextInput.receiveAction(TextInputAction.done);
          await _pumpUntilSettled(tester);
          expect(find.byType(AddEditRecordBottomSheet), findsOneWidget);
          expect(find.byKey(const ValueKey('committed_item_0')), findsNothing);

          // On last record field (interest rate), Android Done unfocuses keyboard without closing sheet
          await scrollAndTap(
            tester,
            find.byKey(const Key('record_interest_rate_field')),
          );
          await tester.testTextInput.receiveAction(TextInputAction.done);
          await _pumpUntilSettled(tester);
          expect(find.byType(AddEditRecordBottomSheet), findsOneWidget);
          expect(
            tester.binding.focusManager.primaryFocus?.context
                ?.findAncestorWidgetOfExactType<EditableText>(),
            isNull,
          );

          // Close Android sheet cleanly before testing Windows Enter-to-commit & Enter-to-submit
          await scrollAndTap(
            tester,
            find.byKey(const Key('record_cancel_btn')),
          );
          await tester.tap(find.text(AppText.actionDiscard));
          await _pumpUntilSettled(tester);

          // D82: Windows platform — reopen sheet so AppFormScope & AppTextField mount for Windows
          debugDefaultTargetPlatformOverride = TargetPlatform.windows;
          try {
            await tester.tap(find.byKey(const Key('new_record_fab')));
            await _pumpUntilSettled(tester);
            await tester.tap(find.text(AppText.lendToBorrower));
            await _pumpUntilSettled(tester);

            await scrollAndTap(tester, find.byKey(ValueKey('party_option_${b.id}')));
            await scrollAndEnterText(
              tester,
              find.byKey(const Key('record_principal_field')),
              '20000',
            );
            await scrollAndEnterText(
              tester,
              find.byKey(const Key('record_interest_rate_field')),
              '2',
            );
            await scrollAndTap(
              tester,
              find.byKey(const Key('item_category_picker')),
            );
            await tester.tap(find.textContaining('Gold (₹14,500.00/g)').last);
            await _pumpUntilSettled(tester);
            await scrollAndEnterText(
              tester,
              find.byKey(const Key('item_name_field')),
              'Win Enter Chain',
            );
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
            await scrollAndEnterText(
              tester,
              find.byKey(const Key('item_lend_percent_field')),
              '80',
            );

            // Enter inside sub-form commits item WITHOUT closing sheet
            await tester.tap(find.byKey(const Key('item_lend_percent_field')));
            await tester.pump();
            await tester.sendKeyEvent(LogicalKeyboardKey.enter);
            await _pumpUntilSettled(tester);
            expect(find.byType(AddEditRecordBottomSheet), findsOneWidget);
            expect(find.byKey(const ValueKey('committed_item_0')), findsOneWidget);

            // Enter outside sub-form (on Principal) submits & closes cleanly
            await scrollAndTap(
              tester,
              find.byKey(const Key('record_principal_field')),
            );
            await tester.sendKeyEvent(LogicalKeyboardKey.enter);
            await _pumpUntilSettled(tester);
            expect(find.byType(AddEditRecordBottomSheet), findsNothing);
          } finally {
            debugDefaultTargetPlatformOverride = null;
          }

          final saved = (await container
                  .read(recordRepositoryProvider)
                  .getAllActiveRecordsOnce())
              .single;
          expect(saved.items, hasLength(1));
        } finally {
          await cleanupApp(tester, container, router);
        }
      },
    );

    testWidgets(
      '8-size matrix x 2.0 text scale + keyboard viewInsets: Compact bottom sheet vs >=600 centered dialog, zero overflow & focused field above keyboard',
      (tester) async {
        const matrixSizes = <Size>[
          Size(360, 640),
          Size(390, 844),
          Size(600, 960),
          Size(768, 1024),
          Size(840, 720),
          Size(1024, 768),
          Size(1280, 800),
          Size(1600, 1000),
        ];

        for (final size in matrixSizes) {
          final isCompact = size.width < 600.0;
          final (container, router) = await pumpApp(
            tester,
            initialLocation: '/dashboard',
            size: size,
            textScale: 2.0,
            viewInsets: const EdgeInsets.only(bottom: 240),
          );
          try {
            await tester.tap(find.byKey(const Key('new_record_fab')));
            await _pumpUntilSettled(tester);
            await tester.tap(find.text(AppText.lendToBorrower));
            await _pumpUntilSettled(tester);

            expect(tester.takeException(), isNull);
            if (isCompact) {
              expect(find.byKey(const Key('adaptive_modal_sheet_surface')), findsOneWidget);
              expect(
                find.byKey(const Key('adaptive_modal_dialog_surface')),
                findsNothing,
              );
            } else {
              expect(
                find.byKey(const Key('adaptive_modal_dialog_surface')),
                findsOneWidget,
              );
              final dialogSize = tester.getSize(
                find.byKey(const Key('adaptive_modal_dialog_surface')),
              );
              expect(dialogSize.width, lessThanOrEqualTo(640.0));
            }

            // Focus lower field (interest rate) with 240px keyboard viewInsets -> must remain visible above keyboard!
            final rateField = find.byKey(const Key('record_interest_rate_field'));
            await tester.ensureVisible(rateField);
            await tester.tap(rateField);
            await _pumpUntilSettled(tester);
            final rect = tester.getRect(rateField);
            expect(rect.bottom, lessThanOrEqualTo(size.height - 240.0 + 4.0));
            expect(tester.takeException(), isNull);
          } finally {
            await cleanupApp(tester, container, router);
          }
        }
      },
    );
  });
}
