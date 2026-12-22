import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_lending/core/clock/clock.dart';
import 'package:money_lending/core/data/database/database.dart';
import 'package:money_lending/core/data/providers/repository_providers.dart';
import 'package:money_lending/core/data/repositories/drift_audit_repository.dart';
import 'package:money_lending/core/data/repositories/drift_borrower_repository.dart';
import 'package:money_lending/core/data/repositories/drift_lender_repository.dart';
import 'package:money_lending/core/data/repositories/drift_record_repository.dart';
import 'package:money_lending/core/data/repositories/drift_settings_repository.dart';
import 'package:money_lending/core/domain/advance.dart' as domain_adv;
import 'package:money_lending/core/domain/caps.dart';
import 'package:money_lending/core/domain/date_only.dart';
import 'package:money_lending/core/domain/enums.dart';
import 'package:money_lending/core/domain/exceptions.dart';
import 'package:money_lending/core/domain/ledger_row.dart';
import 'package:money_lending/core/domain/money.dart';
import 'package:money_lending/core/domain/record_draft.dart';
import 'package:money_lending/core/domain/record_type.dart';
import 'package:money_lending/core/domain/retired_id.dart';

void main() {
  late AppDatabase db;
  late DriftBorrowerRepository borrowerRepo;
  late DriftLenderRepository lenderRepo;
  late DriftRecordRepository recordRepo;
  late DriftAuditRepository auditRepo;
  late DriftSettingsRepository settingsRepo;

  setUp(() {
    Clock.reset();
    Clock.setTestDateTime(DateTime(2026, 9, 20, 10, 0, 0));
    db = AppDatabase.inMemory();
    borrowerRepo = DriftBorrowerRepository(db);
    lenderRepo = DriftLenderRepository(db);
    recordRepo = DriftRecordRepository(db);
    auditRepo = DriftAuditRepository(db);
    settingsRepo = DriftSettingsRepository(db);
  });

  tearDown(() async {
    await db.close();
    Clock.reset();
  });

  group('Rev 6.43 Batch C Part 2 — Advances, Guards & Settled Profit Indexing', () {
    test('addAdvance / deleteAdvance reallocates payments, logs audit paymentSplits & overLendableBy, and manages ADV IDs', () async {
      final borrower = await borrowerRepo.insertBorrowerWithSequence(
        name: 'Advance Borrower',
        phone: '9876543210',
      );
      final rec = await recordRepo.insertRecordWithSequence(
        RecordDraft(
          type: RecordType.borrower,
          borrowerId: borrower.id,
          startDate: const DateOnly(2026, 7, 1),
          principalAmount: const Money(1000000), // ₹10,000
          interestRate: 200, // 2%/mo
        ),
        const [],
        overLendableBy: const Money(250000), // ₹2,500
      );

      final createAudits = await auditRepo.watchForRecord(rec.id).first;
      final createJson =
          jsonDecode(createAudits.first.newValue!) as Map<String, Object?>;
      expect(createJson['overLendableBy'], equals(250000));

      // Payment of ₹600 on 2026-08-15 (1.5 months on ₹10,000 @ 2% = ₹300 int + ₹300 prin).
      final p1 = await recordRepo.addPayment(
        recordId: rec.id,
        amount: const Money(60000),
        date: const DateOnly(2026, 8, 15),
        loadedUpdatedAt: rec.updatedAt,
        today: const DateOnly(2026, 9, 20),
      );
      expect(p1.interestPaid, equals(const Money(30000)));
      expect(p1.principalPaid, equals(const Money(30000)));

      var loaded = (await recordRepo.getRecordById(rec.id))!;
      // Add ₹20,000 advance on 2026-07-10 -> +1.5m on ₹20,000 = ₹600 more interest (total ₹900),
      // so ₹600 payment shifts completely from (300 int / 300 prin) to (600 int / 0 prin).
      final adv1 = await recordRepo.addAdvance(
        recordId: rec.id,
        draft: const domain_adv.AdvanceDraft(
          amount: Money(2000000), // ₹20,000
          date: DateOnly(2026, 7, 10),
          notes: 'Extra cash',
          overLendableBy: Money(150000),
        ),
        loadedUpdatedAt: loaded.updatedAt,
        today: const DateOnly(2026, 9, 20),
      );
      expect(adv1.advanceId, equals('ADV072601'));

      loaded = (await recordRepo.getRecordById(rec.id))!;
      expect(loaded.advances.length, equals(1));
      expect(loaded.payments.single.interestPaid, equals(const Money(60000)));
      expect(loaded.payments.single.principalPaid, equals(Money.zero));

      final auditsAfterAdd = await auditRepo.watchForRecord(rec.id).first;
      final addEntry = auditsAfterAdd
          .firstWhere((e) => e.action == AuditAction.advance_add);
      final addNew = jsonDecode(addEntry.newValue!) as Map<String, Object?>;
      expect(addNew['advanceId'], equals('ADV072601'));
      expect(addNew['overLendableBy'], equals(150000));
      expect(addNew['paymentSplits'], isNotNull);

      // Delete adv1 -> frees highest ADV sequence in 07/26 and restores split (300 int / 300 prin)
      await recordRepo.deleteAdvance(
        adv1.id,
        loadedUpdatedAt: loaded.updatedAt,
      );
      loaded = (await recordRepo.getRecordById(rec.id))!;
      expect(loaded.advances, isEmpty);
      expect(loaded.payments.single.interestPaid, equals(const Money(30000)));
      expect(loaded.payments.single.principalPaid, equals(const Money(30000)));

      // Adding another advance in July 2026 reuses ADV072601
      final adv1Reused = await recordRepo.addAdvance(
        recordId: rec.id,
        draft: const domain_adv.AdvanceDraft(
          amount: Money(500000),
          date: DateOnly(2026, 7, 12),
        ),
        loadedUpdatedAt: loaded.updatedAt,
        today: const DateOnly(2026, 9, 20),
      );
      expect(adv1Reused.advanceId, equals('ADV072601'));

      // forceDeleteRecord retires IdKind.advance into retired_ids
      await recordRepo.forceDeleteRecord(rec.id);
      final retired = await (db.select(db.retiredIds)
            ..where((r) => r.kind.equalsValue(IdKind.advance)))
          .get();
      expect(retired.map((r) => r.displayId), contains('ADV072601'));
    });

    test('D92/D98 guards: advanceCount, RecordDateLocked, EndDateBeforeAdvance, PrincipalCap, and refundDependency', () async {
      final borrower = await borrowerRepo.insertBorrowerWithSequence(
        name: 'Guard Borrower',
        phone: '9876500001',
      );
      final rec = await recordRepo.insertRecordWithSequence(
        RecordDraft(
          type: RecordType.borrower,
          borrowerId: borrower.id,
          startDate: const DateOnly(2026, 6, 1),
          principalAmount: const Money(500000), // ₹5,000
          interestRate: 100, // 1%/mo
        ),
        const [],
      );

      final adv = await recordRepo.addAdvance(
        recordId: rec.id,
        draft: const domain_adv.AdvanceDraft(
          amount: Money(500000), // ₹5,000 on Jul 10
          date: DateOnly(2026, 7, 10),
        ),
        loadedUpdatedAt: rec.updatedAt,
        today: const DateOnly(2026, 9, 20),
      );
      var loaded = (await recordRepo.getRecordById(rec.id))!;

      // deleteRecord reports advanceCount == 1
      await expectLater(
        recordRepo.deleteRecord(rec.id, loadedUpdatedAt: loaded.updatedAt),
        throwsA(
          isA<RecordLinkedLenderRecordException>()
              .having((e) => e.advanceCount, 'advanceCount', 1)
              .having((e) => e.paymentCount, 'paymentCount', 0),
        ),
      );

      // updateRecord: changing startDate throws RecordDateLockedException
      await expectLater(
        recordRepo.updateRecord(
          rec.id,
          RecordDraft(
            type: RecordType.borrower,
            borrowerId: borrower.id,
            startDate: const DateOnly(2026, 6, 5),
            principalAmount: const Money(500000),
            interestRate: 100,
          ),
          const [],
          loadedUpdatedAt: loaded.updatedAt,
        ),
        throwsA(
          isA<RecordDateLockedException>()
              .having((e) => e.advanceCount, 'advanceCount', 1)
              .having((e) => e.paymentCount, 'paymentCount', 0),
        ),
      );

      // updateRecord: endDate before latest advance throws EndDateBeforeAdvanceException
      await expectLater(
        recordRepo.updateRecord(
          rec.id,
          RecordDraft(
            type: RecordType.borrower,
            borrowerId: borrower.id,
            startDate: const DateOnly(2026, 6, 1),
            endDate: const DateOnly(2026, 7, 5),
            principalAmount: const Money(500000),
            interestRate: 100,
          ),
          const [],
          loadedUpdatedAt: loaded.updatedAt,
        ),
        throwsA(
          isA<EndDateBeforeAdvanceException>().having(
            (e) => e.latestAdvanceDate,
            'latestAdvanceDate',
            const DateOnly(2026, 7, 10),
          ),
        ),
      );

      // updateRecord: opening principal + advances > maxPrincipalPaise throws PrincipalCapException
      await expectLater(
        recordRepo.updateRecord(
          rec.id,
          RecordDraft(
            type: RecordType.borrower,
            borrowerId: borrower.id,
            startDate: const DateOnly(2026, 6, 1),
            principalAmount: const Money(LedgerCaps.maxPrincipalPaise),
            interestRate: 100,
          ),
          const [],
          loadedUpdatedAt: loaded.updatedAt,
        ),
        throwsA(
          isA<PrincipalCapException>().having(
            (e) => e.room,
            'room',
            Money(LedgerCaps.maxPrincipalPaise - adv.amount.paise),
          ),
        ),
      );

      // Refund dependency: pay ₹10,150 on Aug 1 (clears ₹5k opening + ₹5k Jul 10 advance + ₹150 interest),
      // delete the ₹5k advance to leave an overpayment, refund ₹3,000 on Aug 5, then try inserting
      // an advance on Jun 15 that consumes that overpayment.
      final pFull = await recordRepo.addPayment(
        recordId: rec.id,
        amount: const Money(1015000),
        date: const DateOnly(2026, 8, 1),
        loadedUpdatedAt: loaded.updatedAt,
        today: const DateOnly(2026, 9, 20),
      );
      loaded = (await recordRepo.getRecordById(rec.id))!;
      expect(pFull.amount, equals(const Money(1015000)));

      await recordRepo.deleteAdvance(
        adv.id,
        loadedUpdatedAt: loaded.updatedAt,
      );
      loaded = (await recordRepo.getRecordById(rec.id))!;

      await recordRepo.addPayment(
        recordId: rec.id,
        amount: const Money(-300000),
        date: const DateOnly(2026, 8, 5),
        loadedUpdatedAt: loaded.updatedAt,
        today: const DateOnly(2026, 9, 20),
      );
      loaded = (await recordRepo.getRecordById(rec.id))!;

      await expectLater(
        recordRepo.addAdvance(
          recordId: rec.id,
          draft: const domain_adv.AdvanceDraft(
            amount: Money(1000000), // consumes overpayment needed by -3,000 refund
            date: DateOnly(2026, 6, 15),
          ),
          loadedUpdatedAt: loaded.updatedAt,
          today: const DateOnly(2026, 9, 20),
        ),
        throwsA(
          isA<InvalidAdvanceException>().having(
            (e) => e.check,
            'check',
            domain_adv.AdvanceCheck.refundDependency,
          ),
        ),
      );
    });

    test('settleRecord enforces earliestSettleDate across advances and reopenRecord preserves advances', () async {
      final borrower = await borrowerRepo.insertBorrowerWithSequence(
        name: 'Settle Borrower',
        phone: '9876500002',
      );
      final rec = await recordRepo.insertRecordWithSequence(
        RecordDraft(
          type: RecordType.borrower,
          borrowerId: borrower.id,
          startDate: const DateOnly(2026, 5, 1),
          principalAmount: const Money(1000000),
          interestRate: 200,
        ),
        const [],
      );
      await recordRepo.addAdvance(
        recordId: rec.id,
        draft: const domain_adv.AdvanceDraft(
          amount: Money(500000),
          date: DateOnly(2026, 8, 10),
        ),
        loadedUpdatedAt: rec.updatedAt,
        today: const DateOnly(2026, 9, 20),
      );
      final loaded = (await recordRepo.getRecordById(rec.id))!;

      // Before Aug 10 advance date -> ArgumentError
      await expectLater(
        recordRepo.settleRecord(
          rec.id,
          loadedUpdatedAt: loaded.updatedAt,
          settledDate: const DateOnly(2026, 8, 5),
        ),
        throwsArgumentError,
      );

      final settled = await recordRepo.settleRecord(
        rec.id,
        loadedUpdatedAt: loaded.updatedAt,
        settledDate: const DateOnly(2026, 9, 1),
      );
      expect(settled.status, equals(RecordStatus.settled));
      expect(settled.advances.length, equals(1));

      final reopened = await recordRepo.reopenRecord(
        rec.id,
        loadedUpdatedAt: settled.updatedAt,
      );
      expect(reopened.status, equals(RecordStatus.active));
      expect(reopened.advances.length, equals(1));
      expect(reopened.advances.single.amount, equals(const Money(500000)));
    });

    test('3-column Ledger keyset (startDate, txnSeq, id), openLinkedLenderCount, watchLinkedLenders & watchDealRecords', () async {
      final borrower = await borrowerRepo.insertBorrowerWithSequence(
        name: 'Keyset Borrower',
        phone: '9876500003',
      );
      final lender = await lenderRepo.insertLenderWithSequence(
        lenderType: LenderType.individual,
        name: 'Keyset Lender',
      );

      final r1 = await recordRepo.insertRecordWithSequence(
        RecordDraft(
          type: RecordType.borrower,
          borrowerId: borrower.id,
          startDate: const DateOnly(2026, 9, 10),
          principalAmount: const Money(100000),
          interestRate: 200,
        ),
        const [],
      );
      final r2 = await recordRepo.insertRecordWithSequence(
        RecordDraft(
          type: RecordType.borrower,
          borrowerId: borrower.id,
          startDate: const DateOnly(2026, 9, 10),
          principalAmount: const Money(200000),
          interestRate: 200,
        ),
        const [],
      );

      // Force identical (start_date, txn_seq) to prove the 3rd `id` column breaks ties cleanly.
      await (db.update(db.records)..where((r) => r.id.equals(r2.id)))
          .write(RecordsCompanion(txnSeq: Value(r1.txnSeq)));

      final p1Desc = await recordRepo.getLedgerPage(
        pageSize: 1,
      );
      expect(p1Desc.length, equals(1));
      final p2Desc = await recordRepo.getLedgerPage(
        cursor: LedgerPageCursor(
          startDate: p1Desc.first.startDate,
          txnSeq: p1Desc.first.txnSeq,
          id: p1Desc.first.id,
        ),
        pageSize: 1,
      );
      expect(p2Desc.length, equals(1));
      expect({p1Desc.first.id, p2Desc.first.id}, equals({r1.id, r2.id}));

      final p1Asc = await recordRepo.getLedgerPage(
        newestFirst: false,
        pageSize: 1,
      );
      final p2Asc = await recordRepo.getLedgerPage(
        newestFirst: false,
        cursor: LedgerPageCursor(
          startDate: p1Asc.first.startDate,
          txnSeq: p1Asc.first.txnSeq,
          id: p1Asc.first.id,
        ),
        pageSize: 1,
      );
      expect({p1Asc.first.id, p2Asc.first.id}, equals({r1.id, r2.id}));

      // Link active and settled lender records to r1
      final lActive = await recordRepo.insertRecordWithSequence(
        RecordDraft(
          type: RecordType.lender,
          lenderId: lender.id,
          linkedRecordId: r1.id,
          startDate: const DateOnly(2026, 9, 12),
          principalAmount: const Money(50000),
          interestRate: 150,
        ),
        const [],
      );
      final lToSettle = await recordRepo.insertRecordWithSequence(
        RecordDraft(
          type: RecordType.lender,
          lenderId: lender.id,
          linkedRecordId: r1.id,
          startDate: const DateOnly(2026, 9, 13),
          principalAmount: const Money(40000),
          interestRate: 150,
        ),
        const [],
      );
      await recordRepo.settleRecord(
        lToSettle.id,
        loadedUpdatedAt: lToSettle.updatedAt,
        settledDate: const DateOnly(2026, 9, 18),
      );
      await recordRepo.addAdvance(
        recordId: r1.id,
        draft: const domain_adv.AdvanceDraft(
          amount: Money(30000),
          date: DateOnly(2026, 9, 14),
        ),
        loadedUpdatedAt: r1.updatedAt,
        today: const DateOnly(2026, 9, 20),
      );

      final pageWithCounts = await recordRepo.getLedgerPage(
        typeFilter: RecordType.borrower,
        pageSize: 10,
      );
      final row1 = pageWithCounts.firstWhere((row) => row.id == r1.id);
      expect(row1.openLinkedLenderCount, equals(1));
      expect(row1.advancesTotal, equals(const Money(30000)));
      expect(row1.advances.length, equals(1));

      final countsMap = await recordRepo
          .watchOpenLinkedLenderCountsForBorrower(borrower.id)
          .first;
      expect(countsMap[r1.id], equals(1));

      final linked = await recordRepo.watchLinkedLenders(r1.id).first;
      expect(
        linked.map((e) => e.id).toSet(),
        equals({lActive.id, lToSettle.id}),
      );

      final deal = await recordRepo.watchDealRecords(lActive.id).first;
      expect(
        deal.map((e) => e.id).toSet(),
        equals({r1.id, lActive.id, lToSettle.id}),
      );
    });

    test('getSettledRecordsForProfitMonths & countSettledWithoutDate use records_status_settled_date_idx with zero SCAN', () async {
      final borrower = await borrowerRepo.insertBorrowerWithSequence(
        name: 'Profit Index Borrower',
        phone: '9876500004',
      );
      final rEarly = await recordRepo.insertRecordWithSequence(
        RecordDraft(
          type: RecordType.borrower,
          borrowerId: borrower.id,
          startDate: const DateOnly(2026, 1, 1),
          principalAmount: const Money(100000),
          interestRate: 200,
        ),
        const [],
      );
      await recordRepo.settleRecord(
        rEarly.id,
        loadedUpdatedAt: rEarly.updatedAt,
        settledDate: const DateOnly(2026, 2, 15),
      );

      final rRecent = await recordRepo.insertRecordWithSequence(
        RecordDraft(
          type: RecordType.borrower,
          borrowerId: borrower.id,
          startDate: const DateOnly(2026, 8, 1),
          principalAmount: const Money(200000),
          interestRate: 200,
        ),
        const [],
      );
      await recordRepo.settleRecord(
        rRecent.id,
        loadedUpdatedAt: rRecent.updatedAt,
        settledDate: const DateOnly(2026, 9, 10),
      );

      final rNullDate = await recordRepo.insertRecordWithSequence(
        RecordDraft(
          type: RecordType.borrower,
          borrowerId: borrower.id,
          startDate: const DateOnly(2026, 7, 1),
          principalAmount: const Money(150000),
          interestRate: 200,
        ),
        const [],
      );
      await (db.update(db.records)..where((r) => r.id.equals(rNullDate.id)))
          .write(const RecordsCompanion(status: Value(RecordStatus.settled)));

      expect(await recordRepo.countSettledWithoutDate(), equals(1));

      final batches = await recordRepo
          .getSettledRecordsForProfitMonths(
            const DateOnly(2026, 4, 1),
            batchSize: 1,
          )
          .toList();
      final fetched = [for (final b in batches) ...b];
      expect(fetched.map((r) => r.id).toList(), equals([rRecent.id]));

      final planBatch1 = await db
          .customSelect(
            "EXPLAIN QUERY PLAN SELECT id FROM records WHERE status = 'settled' "
            "AND settled_date >= '2026-04-01' ORDER BY settled_date ASC, id ASC LIMIT 500;",
          )
          .get();
      final details1 =
          planBatch1.map((r) => r.read<String>('detail')).join('\n');
      expect(details1, contains('records_status_settled_date_idx'));
      expect(details1.toUpperCase(), isNot(contains('SCAN records')));

      final planNull = await db
          .customSelect(
            "EXPLAIN QUERY PLAN SELECT COUNT(*) FROM records WHERE status = 'settled' AND settled_date IS NULL;",
          )
          .get();
      final detailsNull =
          planNull.map((r) => r.read<String>('detail')).join('\n');
      expect(detailsNull, contains('records_status_settled_date_idx'));
      expect(detailsNull.toUpperCase(), isNot(contains('SCAN records')));
    });

    test('repository_providers wire linkedLendersProvider, openLinkedLenderCountsByBorrowerProvider, dealRecordsProvider & backupModeChosen', () async {
      final tempDir = Directory.systemTemp.createTempSync('ml_prov_test_');
      addTearDown(() {
        if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
      });
      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          imagesRootPathProvider.overrideWithValue(tempDir.path),
        ],
      );
      addTearDown(container.dispose);

      // Pump settings stream first so backupReminderStatusProvider sees default backupModeChosen = false
      final settingsSub = container.listen(appSettingsProvider, (_, _) {});
      addTearDown(settingsSub.close);
      await container.read(appSettingsProvider.future);

      final reminderBefore = container.read(backupReminderStatusProvider);
      expect(reminderBefore.backupModeChosen, isFalse);
      expect(reminderBefore.shouldShow, isTrue);

      await settingsRepo.updateDeviceLocalSettings(backupModeChosen: true);
      await container.read(appSettingsProvider.future);
      // Give the stream provider a microtask to reflect the update
      await Future<void>.delayed(const Duration(milliseconds: 20));
      final reminderAfter = container.read(backupReminderStatusProvider);
      expect(reminderAfter.backupModeChosen, isTrue);

      final borrower = await borrowerRepo.insertBorrowerWithSequence(
        name: 'Provider Borrower',
        phone: '9876500005',
      );
      final lender = await lenderRepo.insertLenderWithSequence(
        lenderType: LenderType.individual,
        name: 'Provider Lender',
      );
      final bRec = await recordRepo.insertRecordWithSequence(
        RecordDraft(
          type: RecordType.borrower,
          borrowerId: borrower.id,
          startDate: const DateOnly(2026, 9, 1),
          principalAmount: const Money(100000),
          interestRate: 200,
        ),
        const [],
      );
      final lRec = await recordRepo.insertRecordWithSequence(
        RecordDraft(
          type: RecordType.lender,
          lenderId: lender.id,
          linkedRecordId: bRec.id,
          startDate: const DateOnly(2026, 9, 2),
          principalAmount: const Money(50000),
          interestRate: 150,
        ),
        const [],
      );

      final linkedSub = container.listen(
        linkedLendersProvider(bRec.id),
        (_, _) {},
      );
      addTearDown(linkedSub.close);
      final linked = await container.read(linkedLendersProvider(bRec.id).future);
      expect(linked.map((r) => r.id).toList(), equals([lRec.id]));

      final countsSub = container.listen(
        openLinkedLenderCountsByBorrowerProvider(borrower.id),
        (_, _) {},
      );
      addTearDown(countsSub.close);
      final counts = await container
          .read(openLinkedLenderCountsByBorrowerProvider(borrower.id).future);
      expect(counts[bRec.id], equals(1));

      final dealSub = container.listen(
        dealRecordsProvider(lRec.id),
        (_, _) {},
      );
      addTearDown(dealSub.close);
      final deal = await container.read(dealRecordsProvider(lRec.id).future);
      expect(deal.map((r) => r.id).toSet(), equals({bRec.id, lRec.id}));
    });
  });
}
