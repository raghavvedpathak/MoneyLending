import 'dart:async';
import 'dart:convert';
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
import 'package:money_lending/core/data/backup/backup_restore_service.dart';
import 'package:money_lending/core/data/backup/backup_serializer.dart';
import 'package:money_lending/core/data/backup/in_memory_file_exchange_service.dart';
import 'package:money_lending/core/data/database/database.dart' show AppDatabase;
import 'package:money_lending/core/data/providers/repository_providers.dart';
import 'package:money_lending/core/domain/date_only.dart';
import 'package:money_lending/core/domain/enums.dart';
import 'package:money_lending/core/domain/exceptions.dart';
import 'package:money_lending/core/domain/ledger_item.dart';
import 'package:money_lending/core/domain/record_draft.dart';
import 'package:money_lending/core/domain/record_type.dart';
import 'package:money_lending/core/domain/risk.dart';
import 'package:money_lending/core/engine/ledger_engine.dart';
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
  String? id,
  String? sourceItemId,
}) {
  return ItemDraft(
    id: id,
    name: name,
    itemCategory: 'Gold',
    description: '22K item',
    weightMg: 10000,
    purityBp: 9160,
    rate: const Money(700000),
    itemValue: const Money(6412000),
    lendPercentageBp: 7500,
    lendableAmount: const Money(4809000),
    sourceItemId: sourceItemId,
  );
}

ItemDraft _copyFromLedgerItem(LedgerItem source) {
  return ItemDraft(
    name: source.name,
    itemCategory: source.itemCategory,
    description: source.description,
    weightMg: source.weightMg,
    purityBp: source.purityBp,
    rate: source.rate,
    itemValue: source.itemValue,
    lendPercentageBp: source.lendPercentageBp,
    lendableAmount: source.lendableAmount,
    sourceItemId: source.id,
  );
}

ItemDraft _keepExistingItem(LedgerItem item) {
  return ItemDraft(
    id: item.id,
    name: item.name,
    itemCategory: item.itemCategory,
    description: item.description,
    weightMg: item.weightMg,
    purityBp: item.purityBp,
    rate: item.rate,
    itemValue: item.itemValue,
    lendPercentageBp: item.lendPercentageBp,
    lendableAmount: item.lendableAmount,
    sourceItemId: item.sourceItemId,
  );
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late AppDatabase db;
  late Directory tempDir;

  setUp(() async {
    Clock.reset();
    Clock.setTestDateTime(DateTime(2026, 9, 20, 10, 0, 0));
    tempDir = await Directory.systemTemp.createTemp('ml_s6_1_');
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
    Size size = const Size(480, 900),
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
    await tester.pump(const Duration(milliseconds: 200));
    container.dispose();
    router.dispose();
    await tester.pump(const Duration(milliseconds: 50));
  }

  group('§Step 6.1 Item Custody Chain Gates', () {
    test(
      'derived isItemPledgedOut query, rules (a)-(e), and pledge release on settle/forceDelete',
      () async {
        final container = ProviderContainer(
          overrides: [
            appDatabaseProvider.overrideWith((ref) => db),
            imagesRootPathProvider
                .overrideWithValue(p.join(tempDir.path, 'images')),
          ],
        );
        addTearDown(container.dispose);

        final bRepo = container.read(borrowerRepositoryProvider);
        final lRepo = container.read(lenderRepositoryProvider);
        final rRepo = container.read(recordRepositoryProvider);

        final borrower = await bRepo.insertBorrowerWithSequence(
          name: 'Ramesh',
        );
        final lender1 = await lRepo.insertLenderWithSequence(
          lenderType: LenderType.individual,
          name: 'Financier One',
        );
        final lender2 = await lRepo.insertLenderWithSequence(
          lenderType: LenderType.institution,
          name: 'Bank Two',
          institutionDetails: 'Main Branch',
        );

        final bRec = await rRepo.insertRecordWithSequence(
          RecordDraft(
            type: RecordType.borrower,
            borrowerId: borrower.id,
            startDate: const DateOnly(2026, 8, 1),
            principalAmount: const Money(5000000),
            interestRate: 200,
          ),
          [_goldDraft('Chain'), _goldDraft('Ring')],
        );
        final itemA = bRec.items[0];
        final itemB = bRec.items[1];

        // Initially unpledged
        expect(await rRepo.isItemPledgedOut(itemA.id), isFalse);
        expect(await rRepo.isItemPledgedOut(itemB.id), isFalse);

        // Pledge itemA to Lender L1
        final l1Rec = await rRepo.insertRecordWithSequence(
          RecordDraft(
            type: RecordType.lender,
            lenderId: lender1.id,
            linkedRecordId: bRec.id,
            startDate: const DateOnly(2026, 8, 5),
            principalAmount: const Money(3000000),
            interestRate: 150,
          ),
          [_copyFromLedgerItem(itemA)],
        );

        expect(await rRepo.isItemPledgedOut(itemA.id), isTrue);
        expect(
          await rRepo.isItemPledgedOut(itemA.id, excludeRecordId: l1Rec.id),
          isFalse,
        );
        expect(await rRepo.isItemPledgedOut(itemB.id), isFalse);

        // Rule (d): save-time re-check rejects double pledge while L1 is ACTIVE
        await expectLater(
          () => rRepo.insertRecordWithSequence(
            RecordDraft(
              type: RecordType.lender,
              lenderId: lender2.id,
              linkedRecordId: bRec.id,
              startDate: const DateOnly(2026, 8, 10),
              principalAmount: const Money(2000000),
              interestRate: 120,
            ),
            [_copyFromLedgerItem(itemA)],
          ),
          throwsA(
            isA<ItemPledgedException>()
                .having((e) => e.itemId, 'itemId', itemA.id)
                .having((e) => e.holdingRecordId, 'holdingRecordId', l1Rec.id)
                .having(
                  (e) => e.holdingPartyName,
                  'holdingPartyName',
                  'Financier One',
                )
                .having(
                  (e) => e.toString(),
                  'toString',
                  allOf(
                    contains(l1Rec.transactionId),
                    contains('Financier One'),
                  ),
                ),
          ),
        );

        // Gate 1 data check: pledging itemB (unpledged) to L2 alongside same Borrower succeeds
        final l2Rec = await rRepo.insertRecordWithSequence(
          RecordDraft(
            type: RecordType.lender,
            lenderId: lender2.id,
            linkedRecordId: bRec.id,
            startDate: const DateOnly(2026, 8, 10),
            principalAmount: const Money(2000000),
            interestRate: 120,
          ),
          [_copyFromLedgerItem(itemB)],
        );
        expect(await rRepo.isItemPledgedOut(itemB.id), isTrue);

        // Rule (a): removing pledged-out itemA when updating Borrower record throws ItemPledgedException
        final latestB = (await rRepo.getRecordById(bRec.id))!;
        await expectLater(
          () => rRepo.updateRecord(
            bRec.id,
            RecordDraft(
              type: RecordType.borrower,
              borrowerId: borrower.id,
              startDate: latestB.startDate,
              principalAmount: latestB.principalAmount,
              interestRate: latestB.interestRate,
            ),
            [_keepExistingItem(itemB)],
            loadedUpdatedAt: latestB.updatedAt,
          ),
          throwsA(
            isA<ItemPledgedException>()
                .having((e) => e.itemId, 'itemId', itemA.id)
                .having((e) => e.holdingRecordId, 'holdingRecordId', l1Rec.id)
                .having(
                  (e) => e.holdingPartyName,
                  'holdingPartyName',
                  'Financier One',
                ),
          ),
        );

        // Rule (b): settling Borrower record with pledged-out items throws ItemPledgedException
        await expectLater(
          () => rRepo.settleRecord(
            bRec.id,
            loadedUpdatedAt: latestB.updatedAt,
          ),
          throwsA(
            isA<ItemPledgedException>()
                .having(
                  (e) => e.holdingRecordId,
                  'holdingRecordId',
                  anyOf(l1Rec.id, l2Rec.id),
                )
                .having(
                  (e) => e.holdingPartyName,
                  'holdingPartyName',
                  anyOf('Financier One', 'Bank Two'),
                ),
          ),
        );
        expect((await rRepo.getRecordById(bRec.id))!.status, RecordStatus.active);

        // Rule (c): deleteRecord AND forceDeleteRecord both throw ItemPledgedException (forceDelete does NOT bypass)
        await expectLater(
          () => rRepo.deleteRecord(bRec.id),
          throwsA(isA<ItemPledgedException>()),
        );
        await expectLater(
          () => rRepo.forceDeleteRecord(bRec.id),
          throwsA(isA<ItemPledgedException>()),
        );
        expect(await rRepo.getRecordById(bRec.id), isNotNull);

        // Settle L1 (using full interest/principal pay or writeOff? Force-delete L1 vs pay & settle L1)
        final l1Fin = calculateRecordFinancials(
          l1Rec,
          const DateOnly(2026, 9, 20),
        );
        await rRepo.addPayment(
          recordId: l1Rec.id,
          amount: l1Fin.totalDue,
          date: const DateOnly(2026, 9, 20),
          loadedUpdatedAt: l1Rec.updatedAt,
        );
        final l1AfterPay = (await rRepo.getRecordById(l1Rec.id))!;
        await rRepo.settleRecord(
          l1Rec.id,
          settledDate: const DateOnly(2026, 9, 20),
          loadedUpdatedAt: l1AfterPay.updatedAt,
        );

        // Re-pledging itemA is now allowed after settling L1!
        expect(await rRepo.isItemPledgedOut(itemA.id), isFalse);
        final l3Rec = await rRepo.insertRecordWithSequence(
          RecordDraft(
            type: RecordType.lender,
            lenderId: lender2.id,
            linkedRecordId: bRec.id,
            startDate: const DateOnly(2026, 9, 20),
            principalAmount: const Money(1500000),
            interestRate: 100,
          ),
          [_copyFromLedgerItem(itemA)],
        );
        expect(await rRepo.isItemPledgedOut(itemA.id), isTrue);

        // Unpledged-borrower settle succeeds once all holding Lender records (L2, L3) are settled/deleted
        await rRepo.forceDeleteRecord(l2Rec.id);
        await rRepo.forceDeleteRecord(l3Rec.id);
        expect(await rRepo.isItemPledgedOut(itemA.id), isFalse);
        expect(await rRepo.isItemPledgedOut(itemB.id), isFalse);

        final latestB2 = (await rRepo.getRecordById(bRec.id))!;
        final bFin = calculateRecordFinancials(
          latestB2,
          const DateOnly(2026, 9, 20),
        );
        await rRepo.addPayment(
          recordId: bRec.id,
          amount: bFin.totalDue,
          date: const DateOnly(2026, 9, 20),
          loadedUpdatedAt: latestB2.updatedAt,
        );
        final latestB3 = (await rRepo.getRecordById(bRec.id))!;
        final settledB = await rRepo.settleRecord(
          bRec.id,
          settledDate: const DateOnly(2026, 9, 20),
          loadedUpdatedAt: latestB3.updatedAt,
        );
        expect(settledB.status, RecordStatus.settled);

        // Rule (e): linking a new or edited Lender record to a SETTLED Borrower record throws RecordStatusException
        await expectLater(
          () => rRepo.insertRecordWithSequence(
            RecordDraft(
              type: RecordType.lender,
              lenderId: lender1.id,
              linkedRecordId: settledB.id,
              startDate: const DateOnly(2026, 9, 20),
              principalAmount: const Money(500000),
              interestRate: 100,
            ),
            const [],
          ),
          throwsA(isA<RecordStatusException>()),
        );

        final unlinkedLender = await rRepo.insertRecordWithSequence(
          RecordDraft(
            type: RecordType.lender,
            lenderId: lender1.id,
            startDate: const DateOnly(2026, 9, 20),
            principalAmount: const Money(500000),
            interestRate: 100,
          ),
          const [],
        );
        await expectLater(
          () => rRepo.updateRecord(
            unlinkedLender.id,
            RecordDraft(
              type: RecordType.lender,
              lenderId: lender1.id,
              linkedRecordId: settledB.id,
              startDate: unlinkedLender.startDate,
              principalAmount: unlinkedLender.principalAmount,
              interestRate: unlinkedLender.interestRate,
            ),
            const [],
            loadedUpdatedAt: unlinkedLender.updatedAt,
          ),
          throwsA(isA<RecordStatusException>()),
        );
        expect(
          (await rRepo.getRecordById(unlinkedLender.id))!.linkedRecordId,
          isNull,
        );
      },
    );

    testWidgets(
      'ItemPicker pre-checks unpledged items and disables pledged items with [LenderName] ([recordId]) tooltip',
      (tester) async {
        final (container, router) = await pumpApp(tester);
        try {
          final bRepo = container.read(borrowerRepositoryProvider);
          final lRepo = container.read(lenderRepositoryProvider);
          final rRepo = container.read(recordRepositoryProvider);

          final borrower = await bRepo.insertBorrowerWithSequence(name: 'Meena');
          final lender1 = await lRepo.insertLenderWithSequence(
            lenderType: LenderType.individual,
            name: 'Surya Finance',
          );
          final lender2 = await lRepo.insertLenderWithSequence(
            lenderType: LenderType.institution,
            name: 'Apex Bank',
            institutionDetails: 'Main Branch',
          );

          final bRec = await rRepo.insertRecordWithSequence(
            RecordDraft(
              type: RecordType.borrower,
              borrowerId: borrower.id,
              startDate: const DateOnly(2026, 8, 1),
              principalAmount: const Money(4000000),
              interestRate: 200,
            ),
            [_goldDraft('Bangle'), _goldDraft('Necklace')],
          );
          final bangle = bRec.items[0];
          final necklace = bRec.items[1];

          final l1Rec = await rRepo.insertRecordWithSequence(
            RecordDraft(
              type: RecordType.lender,
              lenderId: lender1.id,
              linkedRecordId: bRec.id,
              startDate: const DateOnly(2026, 8, 5),
              principalAmount: const Money(2000000),
              interestRate: 100,
            ),
            [_copyFromLedgerItem(bangle)],
          );

          // Open new Lender sheet cleanly via root navigator context
          final ctx = tester.element(find.byType(Scaffold).first);
          unawaited(
            showAdaptiveModal<void>(
              context: ctx,
              builder: (_) => const AddEditRecordBottomSheet(
                initialType: RecordType.lender,
              ),
            ),
          );
          await _pumpUntilSettled(tester);

          // Select Lender 2 (to satisfy party requirement) and link Borrower record
          await tester.tap(find.byKey(const Key('linked_borrower_record_dropdown')));
          await _pumpUntilSettled(tester);
          await tester.tap(find.textContaining(bRec.transactionId).last);
          await _pumpUntilSettled(tester);

          // Bangle (pledged to L1) is disabled with "Currently pledged out" + tooltip "Surya Finance (LN...)"
          final bangleTileFinder =
              find.byKey(ValueKey('linked_copy_check_${bangle.id}'));
          final necklaceTileFinder =
              find.byKey(ValueKey('linked_copy_check_${necklace.id}'));

          await tester.ensureVisible(necklaceTileFinder);
          await _pumpUntilSettled(tester);

          final bangleTile = tester.widget<AppCheckbox>(bangleTileFinder);
          final necklaceTile = tester.widget<AppCheckbox>(necklaceTileFinder);
          expect(bangleTile.enabled, isFalse);
          expect(bangleTile.value, isFalse);
          expect(necklaceTile.enabled, isTrue);
          expect(necklaceTile.value, isTrue);

          expect(find.text(AppText.chipCurrentlyPledgedOut), findsOneWidget);
          final expectedTooltip = '${lender1.name} (${l1Rec.transactionId})';
          final tooltipFinder = find.ancestor(
            of: bangleTileFinder,
            matching: find.byType(AppTooltip),
          );
          expect(tooltipFinder, findsOneWidget);
          final builtTooltip = tester
              .widget<AppTooltip>(tooltipFinder)
              .builder(tester.element(tooltipFinder));
          expect(builtTooltip, isA<Text>());
          expect((builtTooltip as Text).data, expectedTooltip);
          expect(lender2.name, 'Apex Bank');
        } finally {
          await cleanupApp(tester, container, router);
        }
      },
    );

    testWidgets(
      'RecordDetailScreen shows bidirectional clickable custody chips and removes chip when holding Lender settles',
      (tester) async {
        final (container, router) = await pumpApp(tester);
        try {
          final bRepo = container.read(borrowerRepositoryProvider);
          final lRepo = container.read(lenderRepositoryProvider);
          final rRepo = container.read(recordRepositoryProvider);

          final borrower = await bRepo.insertBorrowerWithSequence(name: 'Anil');
          final lender = await lRepo.insertLenderWithSequence(
            lenderType: LenderType.individual,
            name: 'Kiran Lending',
          );

          final bRec = await rRepo.insertRecordWithSequence(
            RecordDraft(
              type: RecordType.borrower,
              borrowerId: borrower.id,
              startDate: const DateOnly(2026, 8, 1),
              principalAmount: const Money(5000000),
              interestRate: 200,
            ),
            [_goldDraft('Coin')],
          );
          final origItem = bRec.items.first;

          final lRec = await rRepo.insertRecordWithSequence(
            RecordDraft(
              type: RecordType.lender,
              lenderId: lender.id,
              linkedRecordId: bRec.id,
              startDate: const DateOnly(2026, 8, 4),
              principalAmount: const Money(2500000),
              interestRate: 120,
            ),
            [_copyFromLedgerItem(origItem)],
          );
          final copiedItem = lRec.items.first;

          // 1. Open Borrower detail -> sees clickable "Out on pledge" chip
          router.go('/record/${bRec.id}');
          await _pumpUntilSettled(tester);

          final outChip = find.byKey(ValueKey('out_on_pledge_${origItem.id}'));
          expect(outChip, findsOneWidget);
          expect(find.text(AppText.chipOutOnPledge), findsOneWidget);

          // 2. Tap "Out on pledge" -> navigates to holding Lender detail showing "Re-pledged from ..."
          await tester.ensureVisible(outChip);
          await _pumpUntilSettled(tester);
          await tester.tap(outChip);
          await _pumpUntilSettled(tester);

          expect(find.textContaining(lRec.transactionId), findsWidgets);
          final repledgeChip =
              find.byKey(ValueKey('repledged_from_${copiedItem.id}'));
          expect(repledgeChip, findsOneWidget);
          expect(
            find.text(
              AppText.formatRepledgedFrom(bRec.transactionId, borrower.name),
            ),
            findsOneWidget,
          );

          // 3. Tap "Re-pledged from ..." -> navigates back to source Borrower detail
          await tester.ensureVisible(repledgeChip);
          await _pumpUntilSettled(tester);
          await tester.tap(repledgeChip);
          await _pumpUntilSettled(tester);

          expect(find.textContaining(bRec.transactionId), findsWidgets);
          expect(
            find.byKey(ValueKey('out_on_pledge_${origItem.id}')),
            findsOneWidget,
          );

          // 4. Settle holding Lender record -> "Out on pledge" chip disappears reactively
          final lFin = calculateRecordFinancials(
            lRec,
            const DateOnly(2026, 9, 20),
          );
          await rRepo.addPayment(
            recordId: lRec.id,
            amount: lFin.totalDue,
            date: const DateOnly(2026, 9, 20),
            loadedUpdatedAt: lRec.updatedAt,
          );
          final lAfterPay = (await rRepo.getRecordById(lRec.id))!;
          await rRepo.settleRecord(
            lRec.id,
            settledDate: const DateOnly(2026, 9, 20),
            loadedUpdatedAt: lAfterPay.updatedAt,
          );

          await _pumpUntilSettled(tester);
          expect(
            find.byKey(ValueKey('out_on_pledge_${origItem.id}')),
            findsNothing,
          );
        } finally {
          await cleanupApp(tester, container, router);
        }
      },
    );

    test(
      'Gate 6: Backup export/import preserves sourceItemId custody chain and legacy backup defaults missing sourceItemId to null',
      () async {
        final container1 = ProviderContainer(
          overrides: [
            appDatabaseProvider.overrideWith((ref) => db),
            imagesRootPathProvider
                .overrideWithValue(p.join(tempDir.path, 'images')),
          ],
        );
        addTearDown(container1.dispose);

        final bRepo1 = container1.read(borrowerRepositoryProvider);
        final lRepo1 = container1.read(lenderRepositoryProvider);
        final rRepo1 = container1.read(recordRepositoryProvider);
        final rateRepo1 = container1.read(itemRateRepositoryProvider);

        await rateRepo1.upsertRate(
          const ItemRate(
            id: 'rate-gold-1',
            itemCategory: 'Gold',
            ratePerUnit: Money(700000),
            effectiveDate: DateOnly(2026, 8, 1),
            updatedAt: 1,
          ),
        );
        final borrower = await bRepo1.insertBorrowerWithSequence(name: 'Deepa');
        final lender = await lRepo1.insertLenderWithSequence(
          lenderType: LenderType.individual,
          name: 'Kaveri Capital',
        );
        final bRec = await rRepo1.insertRecordWithSequence(
          RecordDraft(
            type: RecordType.borrower,
            borrowerId: borrower.id,
            startDate: const DateOnly(2026, 8, 1),
            principalAmount: const Money(5000000),
            interestRate: 200,
          ),
          [_goldDraft('Bracelet'), _goldDraft('Earrings')],
        );
        final pledgedSource = bRec.items[0];
        final lRec = await rRepo1.insertRecordWithSequence(
          RecordDraft(
            type: RecordType.lender,
            lenderId: lender.id,
            linkedRecordId: bRec.id,
            startDate: const DateOnly(2026, 8, 3),
            principalAmount: const Money(2500000),
            interestRate: 120,
          ),
          [_copyFromLedgerItem(pledgedSource)],
        );
        final copiedItemId = lRec.items.first.id;

        // Export JSON via BackupRestoreService + BackupSerializer
        final snap = await BackupRestoreService.readFullSnapshot(db);
        final exportedJson = BackupSerializer.encodeSnapshot(
          snap,
          exportedAtUtc: Clock.nowUtc(),
        );

        // Import into fresh in-memory DB -> sourceItemId & custody state preserved!
        final db2 = AppDatabase.inMemory();
        addTearDown(db2.close);
        final restore2 = BackupRestoreService(
          db: db2,
          fileExchange: InMemoryFileExchangeService(),
          imagesRootPath: p.join(tempDir.path, 'images_db2'),
        );
        final prep2 = await restore2.preparePreviewFromJson(
          exportedJson,
          sourceLabel: 'custody.json',
        );
        await restore2.executeRestore(validated: prep2.validated);
        final container2 = ProviderContainer(
          overrides: [
            appDatabaseProvider.overrideWith((ref) => db2),
            imagesRootPathProvider
                .overrideWithValue(p.join(tempDir.path, 'images')),
          ],
        );
        addTearDown(container2.dispose);
        final rRepo2 = container2.read(recordRepositoryProvider);

        final importedB = await rRepo2.getRecordById(bRec.id);
        final importedL = await rRepo2.getRecordById(lRec.id);
        expect(importedB, isNotNull);
        expect(importedL, isNotNull);
        expect(importedL!.linkedRecordId, bRec.id);
        expect(importedL.items.first.id, copiedItemId);
        expect(importedL.items.first.sourceItemId, pledgedSource.id);
        expect(await rRepo2.isItemPledgedOut(pledgedSource.id), isTrue);

        final bCustody = await rRepo2.watchRecordCustody(bRec.id).first;
        expect(bCustody.activeHoldingsByItemId[pledgedSource.id]?.holdingRecordId, lRec.id);
        final lCustody = await rRepo2.watchRecordCustody(lRec.id).first;
        expect(
          lCustody.repledgedSourcesByItemId[copiedItemId]?.sourceTransactionId,
          bRec.transactionId,
        );

        // Simulate legacy backup JSON (omits 'sourceItemId' key completely) -> defaults to null
        final legacyDecoded = jsonDecode(exportedJson) as Map<String, Object?>;
        for (final recObj in legacyDecoded['records']! as List<Object?>) {
          final recMap = recObj! as Map<String, Object?>;
          for (final itemObj in recMap['items']! as List<Object?>) {
            (itemObj! as Map<String, Object?>).remove('sourceItemId');
          }
        }
        final legacyJson = jsonEncode(legacyDecoded);

        final db3 = AppDatabase.inMemory();
        addTearDown(db3.close);
        final restore3 = BackupRestoreService(
          db: db3,
          fileExchange: InMemoryFileExchangeService(),
          imagesRootPath: p.join(tempDir.path, 'images_db3'),
        );
        final prep3 = await restore3.preparePreviewFromJson(
          legacyJson,
          sourceLabel: 'custody_legacy.json',
        );
        await restore3.executeRestore(validated: prep3.validated);
        final container3 = ProviderContainer(
          overrides: [
            appDatabaseProvider.overrideWith((ref) => db3),
            imagesRootPathProvider
                .overrideWithValue(p.join(tempDir.path, 'images')),
          ],
        );
        addTearDown(container3.dispose);
        final rRepo3 = container3.read(recordRepositoryProvider);

        final legacyL = await rRepo3.getRecordById(lRec.id);
        expect(legacyL, isNotNull);
        expect(legacyL!.items.first.sourceItemId, isNull);
        expect(await rRepo3.isItemPledgedOut(pledgedSource.id), isFalse);
      },
    );
  });
}
