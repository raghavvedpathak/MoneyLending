import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:money_lending/core/clock/clock.dart';
import 'package:money_lending/core/data/backup/backup_decode.dart';
import 'package:money_lending/core/data/database/database.dart';
import 'package:money_lending/core/data/repositories/drift_audit_repository.dart';
import 'package:money_lending/core/data/repositories/drift_borrower_repository.dart';
import 'package:money_lending/core/data/repositories/drift_item_rate_repository.dart';
import 'package:money_lending/core/data/repositories/drift_lender_repository.dart';
import 'package:money_lending/core/data/repositories/drift_record_repository.dart';
import 'package:money_lending/core/data/repositories/drift_settings_repository.dart';
import 'package:money_lending/core/domain/date_only.dart';
import 'package:money_lending/core/domain/enums.dart';
import 'package:money_lending/core/domain/exceptions.dart';
import 'package:money_lending/core/domain/ledger_record.dart';
import 'package:money_lending/core/domain/party_option.dart';
import 'package:money_lending/core/domain/record_draft.dart';
import 'package:money_lending/core/domain/record_type.dart';
import 'package:money_lending/core/domain/risk.dart' as domain_risk;
import 'package:money_lending/core/engine/ledger_engine.dart';
import 'package:money_lending/core/media/io_photo_store.dart';
import 'package:path/path.dart' as p;

void main() {
  late AppDatabase db;
  late Directory tempDir;
  late IoPhotoStore photoStore;
  late DriftBorrowerRepository borrowerRepo;
  late DriftLenderRepository lenderRepo;
  late DriftRecordRepository recordRepo;
  late DriftSettingsRepository settingsRepo;
  late DriftItemRateRepository rateRepo;
  late DriftAuditRepository auditRepo;

  setUp(() async {
    Clock.reset();
    Clock.setTestDateTime(DateTime(2026, 9, 20, 10, 0, 0));
    tempDir = await Directory.systemTemp.createTemp('ml_repo_test_');
    db = AppDatabase.inMemory();
    photoStore = IoPhotoStore(
      imagesRootPath: p.join(tempDir.path, 'images'),
      loadReferencedPaths: db.getReferencedPhotoPaths,
    );
    borrowerRepo = DriftBorrowerRepository(db, photoStore: photoStore);
    lenderRepo = DriftLenderRepository(db);
    recordRepo = DriftRecordRepository(db, photoStore: photoStore);
    settingsRepo = DriftSettingsRepository(db);
    rateRepo = DriftItemRateRepository(db);
    auditRepo = DriftAuditRepository(db);
  });

  tearDown(() async {
    await db.close();
    Clock.reset();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('§4 Multi-Table Streams & Legacy Mapping Gates', () {
    test('watchAllActiveRecords re-emits when item or payment is inserted', () async {
      final b = await borrowerRepo.insertBorrowerWithSequence(
        name: 'Stream Borrower',
        phone: '9999999999',
      );
      final rec = await recordRepo.insertRecordWithSequence(
        RecordDraft(
          type: RecordType.borrower,
          borrowerId: b.id,
          startDate: const DateOnly(2026, 1, 1),
          principalAmount: const Money(100000),
          interestRate: 200,
        ),
        const [],
      );

      final emissions = <List<LedgerRecord>>[];
      final sub = recordRepo.watchAllActiveRecords().listen(emissions.add);
      addTearDown(sub.cancel);

      // Wait for initial emission
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(emissions.length, greaterThanOrEqualTo(1));
      expect(emissions.last.length, equals(1));
      expect(emissions.last.first.items, isEmpty);
      expect(emissions.last.first.payments, isEmpty);

      // Insert an item directly into ledger_items -> stream must re-emit with full item!
      await db.into(db.ledgerItems).insert(
            LedgerItemsCompanion.insert(
              id: AppDatabase.newId(),
              recordId: rec.id,
              name: 'Gold Coin',
              itemCategory: 'Gold',
              weight: 10000,
              purity: 9990,
              rate: const Money(700000),
              itemValue: const Money(6993000),
              lendPercentage: 7500,
              lendableAmount: const Money(5244750),
            ),
          );
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(emissions.last.first.items.length, equals(1));
      expect(emissions.last.first.items.first.name, equals('Gold Coin'));

      // Insert a payment -> stream must re-emit with full payment!
      await recordRepo.addPayment(
        recordId: rec.id,
        amount: const Money(5000),
        date: const DateOnly(2026, 2, 1),
        loadedUpdatedAt: rec.updatedAt,
      );
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(emissions.last.first.payments.length, equals(1));
      expect(emissions.last.first.payments.first.amount, equals(const Money(5000)));
    });

    test('watchAllRecords returns SETTLED record that watchAllActiveRecords omits', () async {
      final b = await borrowerRepo.insertBorrowerWithSequence(
        name: 'Settled Test',
        phone: '9999999998',
      );
      final rec1 = await recordRepo.insertRecordWithSequence(
        RecordDraft(
          type: RecordType.borrower,
          borrowerId: b.id,
          startDate: const DateOnly(2026, 1, 1),
          principalAmount: const Money(100000),
          interestRate: 200,
        ),
        const [],
      );
      final rec2 = await recordRepo.insertRecordWithSequence(
        RecordDraft(
          type: RecordType.borrower,
          borrowerId: b.id,
          startDate: const DateOnly(2026, 2, 1),
          principalAmount: const Money(200000),
          interestRate: 200,
        ),
        const [],
      );

      await recordRepo.settleRecord(rec2.id, loadedUpdatedAt: rec2.updatedAt);

      final activeList = await recordRepo.watchAllActiveRecords().first;
      final allList = await recordRepo.watchAllRecords().first;

      expect(activeList.map((r) => r.id).toList(), equals([rec1.id]));
      expect(allList.map((r) => r.id).toSet(), equals({rec1.id, rec2.id}));
    });

    test('Kotlin-style backup with legacy GIVEN/ACTIVE values maps cleanly and emits in watchActiveBorrowerRecords', () async {
      final b = await borrowerRepo.insertBorrowerWithSequence(
        name: 'Legacy Borrower',
        phone: '9111111111',
      );

      final mappedType = BackupDecode.decodeRecordType('GIVEN');
      final mappedStatus = BackupDecode.decodeRecordStatus('ACTIVE');
      expect(mappedType, equals(RecordType.borrower));
      expect(mappedStatus, equals(RecordStatus.active));

      await db.into(db.records).insert(
            RecordsCompanion.insert(
              id: AppDatabase.newId(),
              transactionId: 'TXN-000001',
              type: mappedType,
              borrowerId: Value(b.id),
              startDate: const DateOnly(2025, 1, 10),
              principalAmount: const Money(500000),
              interestRate: 200,
              status: mappedStatus,
              createdAt: Clock.nowUtcEpoch(),
              updatedAt: Clock.nowUtcEpoch(),
            ),
          );

      final activeBorrowers = await recordRepo.watchActiveBorrowerRecords().first;
      expect(activeBorrowers.any((r) => r.transactionId == 'TXN-000001'), isTrue);
    });
  });

  group('§4 Repository Business Rules, Locks, Guards & Audits', () {
    test('Guarded writes throw StaleRecordException without modifying DB', () async {
      final b = await borrowerRepo.insertBorrowerWithSequence(name: 'Stale', phone: '90000');
      final rec = await recordRepo.insertRecordWithSequence(
        RecordDraft(
          type: RecordType.borrower,
          borrowerId: b.id,
          startDate: const DateOnly(2026, 1, 1),
          principalAmount: const Money(100000),
          interestRate: 200,
        ),
        const [],
      );
      final staleUpdatedAt = rec.updatedAt;

      Clock.setTestDateTime(DateTime(2026, 9, 21, 12, 0));
      final updated = await recordRepo.updateRecord(
        rec.id,
        RecordDraft(
          type: RecordType.borrower,
          borrowerId: b.id,
          startDate: const DateOnly(2026, 1, 1),
          principalAmount: const Money(150000),
          interestRate: 200,
        ),
        const [],
        loadedUpdatedAt: staleUpdatedAt,
      );

      // Attempt second write with old staleUpdatedAt -> MUST throw StaleRecordException
      await expectLater(
        recordRepo.updateRecord(
          rec.id,
          RecordDraft(
            type: RecordType.borrower,
            borrowerId: b.id,
            startDate: const DateOnly(2026, 1, 1),
            principalAmount: const Money(200000),
            interestRate: 200,
          ),
          const [],
          loadedUpdatedAt: staleUpdatedAt,
        ),
        throwsA(isA<StaleRecordException>()
            .having((e) => e.recordId, 'recordId', rec.id)
            .having((e) => e.loadedUpdatedAt, 'loadedUpdatedAt', staleUpdatedAt)
            .having((e) => e.currentUpdatedAt, 'currentUpdatedAt', updated.updatedAt)),
      );

      await expectLater(
        recordRepo.addPayment(
          recordId: rec.id,
          amount: const Money(10000),
          date: const DateOnly(2026, 2, 1),
          loadedUpdatedAt: staleUpdatedAt,
        ),
        throwsA(isA<StaleRecordException>()),
      );

      await expectLater(
        recordRepo.settleRecord(rec.id, loadedUpdatedAt: staleUpdatedAt),
        throwsA(isA<StaleRecordException>()),
      );

      // Verify DB principal remained ₹1,500 (150000) and no extra payment inserted
      final current = await recordRepo.getRecordById(rec.id);
      expect(current!.principalAmount, equals(const Money(150000)));
      expect(current.payments, isEmpty);
    });

    test('updateRecord preserves transactionId, logs payment split diffs, and throws PartyLockedException when payments exist', () async {
      final b1 = await borrowerRepo.insertBorrowerWithSequence(name: 'B1', phone: '1');
      final b2 = await borrowerRepo.insertBorrowerWithSequence(name: 'B2', phone: '2');
      final rec = await recordRepo.insertRecordWithSequence(
        RecordDraft(
          type: RecordType.borrower,
          borrowerId: b1.id,
          startDate: const DateOnly(2026, 1, 1),
          principalAmount: const Money(100000), // ₹1,000
          interestRate: 200, // 2% / mo -> 2 mo = ₹40
        ),
        const [],
      );

      Clock.setTestDateTime(DateTime(2026, 9, 21, 10, 0));
      final pay = await recordRepo.addPayment(
        recordId: rec.id,
        amount: const Money(10000), // ₹100 on 1 March (2 mo -> ₹40 int, ₹60 prin)
        date: const DateOnly(2026, 3, 1),
        loadedUpdatedAt: rec.updatedAt,
      );
      expect(pay.interestPaid, equals(const Money(4000)));
      expect(pay.principalPaid, equals(const Money(6000)));

      final loaded = (await recordRepo.getRecordById(rec.id))!;

      // Changing party when payments exist throws PartyLockedException
      await expectLater(
        recordRepo.updateRecord(
          rec.id,
          RecordDraft(
            type: RecordType.borrower,
            borrowerId: b2.id,
            startDate: const DateOnly(2026, 1, 1),
            principalAmount: const Money(100000),
            interestRate: 200,
          ),
          const [],
          loadedUpdatedAt: loaded.updatedAt,
        ),
        throwsA(isA<PartyLockedException>()),
      );

      // Editing interest rate reallocates existing payment splits inside same transaction
      Clock.setTestDateTime(DateTime(2026, 9, 22, 10, 0));
      final edited = await recordRepo.updateRecord(
        rec.id,
        RecordDraft(
          type: RecordType.borrower,
          borrowerId: b1.id,
          startDate: const DateOnly(2026, 1, 1),
          principalAmount: const Money(100000),
          interestRate: 300, // 3% -> 2 mo = ₹60 int, ₹40 prin
        ),
        const [],
        loadedUpdatedAt: loaded.updatedAt,
      );

      expect(edited.transactionId, equals(rec.transactionId)); // NEVER changes!
      expect(edited.payments.first.interestPaid, equals(const Money(6000)));
      expect(edited.payments.first.principalPaid, equals(const Money(4000)));

      final audits = await auditRepo.watchForRecord(rec.id).first;
      final editAudit = audits.firstWhere((a) => a.action == AuditAction.record_edit);
      final oldJson = jsonDecode(editAudit.oldValue!) as Map<String, dynamic>;
      final newJson = jsonDecode(editAudit.newValue!) as Map<String, dynamic>;
      expect(oldJson['interestRate'], equals(200));
      expect(newJson['interestRate'], equals(300));
      expect(oldJson['paymentSplits'], isNotEmpty);
      expect(newJson['paymentSplits'], isNotEmpty);
    });

    test('deleteRecord throws ItemPledgedException BEFORE RecordLinkedLenderRecordException (R621-2); forceDeleteRecord also blocked by pledge', () async {
      final b = await borrowerRepo.insertBorrowerWithSequence(name: 'B', phone: '1');
      final l = await lenderRepo.insertLenderWithSequence(
        lenderType: LenderType.institution,
        name: 'Bank',
        phone: '2',
        institutionDetails: 'City Branch',
      );

      // Borrower record with pledged item AND a payment
      final bRec = await recordRepo.insertRecordWithSequence(
        RecordDraft(
          type: RecordType.borrower,
          borrowerId: b.id,
          startDate: const DateOnly(2026, 1, 1),
          principalAmount: const Money(500000),
          interestRate: 200,
        ),
        const [
          ItemDraft(
            name: 'Gold Necklace',
            itemCategory: 'Gold',
            weightMg: 10000,
            purityBp: 9160,
            rate: Money(600000),
            itemValue: Money(5496000),
            lendPercentageBp: 7500,
            lendableAmount: Money(4122000),
          ),
        ],
      );
      final bAfterPay = await recordRepo.addPayment(
        recordId: bRec.id,
        amount: const Money(10000),
        date: const DateOnly(2026, 2, 1),
        loadedUpdatedAt: bRec.updatedAt,
      );
      expect(bAfterPay.paymentId, equals('PAY022601'));

      // Active Lender record linking to bRec and pledging bRec's item!
      final lRec = await recordRepo.insertRecordWithSequence(
        RecordDraft(
          type: RecordType.lender,
          lenderId: l.id,
          linkedRecordId: bRec.id,
          startDate: const DateOnly(2026, 1, 5),
          principalAmount: const Money(300000),
          interestRate: 150,
        ),
        [
          ItemDraft(
            name: 'Gold Necklace',
            itemCategory: 'Gold',
            weightMg: 10000,
            purityBp: 9160,
            rate: const Money(600000),
            itemValue: const Money(5496000),
            lendPercentageBp: 7500,
            lendableAmount: const Money(4122000),
            sourceItemId: bRec.items.first.id,
          ),
        ],
      );

      // Both deleteRecord AND forceDeleteRecord MUST throw ItemPledgedException FIRST!
      await expectLater(
        recordRepo.deleteRecord(bRec.id),
        throwsA(isA<ItemPledgedException>()),
      );
      await expectLater(
        recordRepo.forceDeleteRecord(bRec.id),
        throwsA(isA<ItemPledgedException>()),
      );

      // Now settle the Lender record -> pledge is no longer ACTIVE!
      await recordRepo.settleRecord(lRec.id, loadedUpdatedAt: lRec.updatedAt);

      // deleteRecord now sees 1 linked record + 1 payment -> RecordLinkedLenderRecordException(1, 1)!
      await expectLater(
        recordRepo.deleteRecord(bRec.id),
        throwsA(isA<RecordLinkedLenderRecordException>()
            .having((e) => e.linkedCount, 'linkedCount', 1)
            .having((e) => e.paymentCount, 'paymentCount', 1)),
      );

      // forceDeleteRecord succeeds now, retires IDs, clears link on L1, preserves audits!
      await recordRepo.forceDeleteRecord(bRec.id);
      expect(await recordRepo.getRecordById(bRec.id), isNull);

      final lRecAfter = await recordRepo.getRecordById(lRec.id);
      expect(lRecAfter!.linkedRecordId, isNull);

      // Next borrower record ID in 01/2026 does NOT reuse bRec's TRAN012601 (it was force-deleted & retired!)
      final bRecNext = await recordRepo.insertRecordWithSequence(
        RecordDraft(
          type: RecordType.borrower,
          borrowerId: b.id,
          startDate: const DateOnly(2026, 1, 15),
          principalAmount: const Money(100000),
          interestRate: 200,
        ),
        const [],
      );
      expect(bRecNext.transactionId, equals('TRAN012603')); // TRAN012601 retired, 02 was lender
    });

    test('Unlinked record delete frees highest transactionId for reuse', () async {
      final b = await borrowerRepo.insertBorrowerWithSequence(name: 'B', phone: '1');
      final r1 = await recordRepo.insertRecordWithSequence(
        RecordDraft(
          type: RecordType.borrower,
          borrowerId: b.id,
          startDate: const DateOnly(2026, 5, 1),
          principalAmount: const Money(100000),
          interestRate: 200,
        ),
        const [],
      );
      final r2 = await recordRepo.insertRecordWithSequence(
        RecordDraft(
          type: RecordType.borrower,
          borrowerId: b.id,
          startDate: const DateOnly(2026, 5, 2),
          principalAmount: const Money(100000),
          interestRate: 200,
        ),
        const [],
      );
      expect(r1.transactionId, equals('TRAN052601'));
      expect(r2.transactionId, equals('TRAN052602'));

      await recordRepo.deleteRecord(r2.id);

      final r3 = await recordRepo.insertRecordWithSequence(
        RecordDraft(
          type: RecordType.borrower,
          borrowerId: b.id,
          startDate: const DateOnly(2026, 5, 3),
          principalAmount: const Money(100000),
          interestRate: 200,
        ),
        const [],
      );
      expect(r3.transactionId, equals('TRAN052602'));
    });

    test('Payment delete rules, reopenRecord, getPaymentByPaymentId, and Borrower/Lender CRUD + delete rules', () async {
      final b = await borrowerRepo.insertBorrowerWithSequence(name: 'Old Name', phone: '111');
      final l = await lenderRepo.insertLenderWithSequence(
        lenderType: LenderType.individual,
        name: 'Old Lender',
        phone: '222',
      );
      expect(b.updatedAt, equals(b.createdAt));
      expect(l.updatedAt, equals(l.createdAt));

      // Cannot delete party with records
      final rec = await recordRepo.insertRecordWithSequence(
        RecordDraft(
          type: RecordType.borrower,
          borrowerId: b.id,
          startDate: const DateOnly(2026, 1, 1),
          principalAmount: const Money(60000), // ₹600 at 0%
          interestRate: 0,
        ),
        const [],
      );
      await expectLater(
        borrowerRepo.deleteBorrower(b.id),
        throwsA(isA<BorrowerHasRecordsException>()),
      );

      final lRec = await recordRepo.insertRecordWithSequence(
        RecordDraft(
          type: RecordType.lender,
          lenderId: l.id,
          startDate: const DateOnly(2026, 1, 1),
          principalAmount: const Money(50000),
          interestRate: 0,
        ),
        const [],
      );
      await expectLater(
        lenderRepo.deleteLender(l.id),
        throwsA(isA<LenderHasRecordsException>()),
      );

      // Update party preserves displayId and records changed fields in audit
      Clock.setTestDateTime(DateTime(2026, 9, 25));
      final updatedB = await borrowerRepo.updateBorrower(
        b.copyWith(name: 'New Name', displayId: 'HACKED-ID'),
      );
      expect(updatedB.displayId, equals(b.displayId)); // NEVER changes!
      expect(updatedB.name, equals('New Name'));

      // Add payments: +₹600, edit principal to ₹500 (overpay ₹100), then -₹100 refund
      var loaded = (await recordRepo.getRecordById(rec.id))!;
      final p1 = await recordRepo.addPayment(
        recordId: rec.id,
        amount: const Money(60000),
        date: const DateOnly(2026, 2, 1),
        loadedUpdatedAt: loaded.updatedAt,
      );
      loaded = (await recordRepo.getRecordById(rec.id))!;
      loaded = await recordRepo.updateRecord(
        rec.id,
        RecordDraft(
          type: RecordType.borrower,
          borrowerId: b.id,
          startDate: const DateOnly(2026, 1, 1),
          principalAmount: const Money(50000),
          interestRate: 0,
        ),
        const [],
        loadedUpdatedAt: loaded.updatedAt,
      );
      final pRefund = await recordRepo.addPayment(
        recordId: rec.id,
        amount: const Money(-10000),
        date: const DateOnly(2026, 2, 5),
        loadedUpdatedAt: loaded.updatedAt,
      );
      expect(pRefund.interestPaid, equals(Money.zero));
      expect(pRefund.principalPaid, equals(const Money(-10000)));

      // getPaymentByPaymentId resolves borrower vs lender via record.type
      loaded = (await recordRepo.getRecordById(lRec.id))!;
      final lPay = await recordRepo.addPayment(
        recordId: lRec.id,
        amount: const Money(5000),
        date: const DateOnly(2026, 2, 2),
        loadedUpdatedAt: loaded.updatedAt,
      );

      final bLink = await recordRepo.getPaymentByPaymentId(p1.paymentId);
      expect(bLink!.partyType, equals(PartyType.borrower));
      expect(bLink.partyId, equals(b.id));
      expect(bLink.partyName, equals('New Name'));

      final lLink = await recordRepo.getPaymentByPaymentId(lPay.paymentId);
      expect(lLink!.partyType, equals(PartyType.lender));
      expect(lLink.partyId, equals(l.id));
      expect(lLink.partyName, equals('Old Lender'));

      // Deleting p1 while refund depends on it throws PaymentRefundDependencyException
      loaded = (await recordRepo.getRecordById(rec.id))!;
      await expectLater(
        recordRepo.deletePayment(p1.paymentId, loadedUpdatedAt: loaded.updatedAt),
        throwsA(isA<PaymentRefundDependencyException>()),
      );

      // Deleting on SETTLED record throws RecordStatusException FIRST!
      final settled = await recordRepo.settleRecord(
        rec.id,
        loadedUpdatedAt: loaded.updatedAt,
      );
      await expectLater(
        recordRepo.deletePayment(p1.paymentId, loadedUpdatedAt: settled.updatedAt),
        throwsA(isA<RecordStatusException>()),
      );

      // Reopen record succeeds and runs reallocatePayments()
      final reopened = await recordRepo.reopenRecord(rec.id, loadedUpdatedAt: settled.updatedAt);
      expect(reopened.status, equals(RecordStatus.active));
      expect(reopened.settledDate, isNull);
      expect(reopened.calculatedInterest, isNull);

      // Deleting pRefund (PAY022602) leaves lPay (PAY022603) as highest -> gap 02 is NOT refilled!
      await recordRepo.deletePayment(pRefund.paymentId, loadedUpdatedAt: reopened.updatedAt);
      loaded = (await recordRepo.getRecordById(rec.id))!;
      loaded = await recordRepo.updateRecord(
        rec.id,
        RecordDraft(
          type: RecordType.borrower,
          borrowerId: b.id,
          startDate: const DateOnly(2026, 1, 1),
          principalAmount: const Money(70000),
          interestRate: 0,
        ),
        const [],
        loadedUpdatedAt: loaded.updatedAt,
      );
      final pAfterGap = await recordRepo.addPayment(
        recordId: rec.id,
        amount: const Money(1000),
        date: const DateOnly(2026, 2, 6),
        loadedUpdatedAt: loaded.updatedAt,
      );
      expect(pAfterGap.paymentId, equals('PAY022604')); // gap 02 not refilled while 03 exists

      // Deleting the highest payment (PAY022604) frees 04 for reuse!
      loaded = (await recordRepo.getRecordById(rec.id))!;
      await recordRepo.deletePayment(pAfterGap.paymentId, loadedUpdatedAt: loaded.updatedAt);
      loaded = (await recordRepo.getRecordById(rec.id))!;
      final pReusedHighest = await recordRepo.addPayment(
        recordId: rec.id,
        amount: const Money(1000),
        date: const DateOnly(2026, 2, 7),
        loadedUpdatedAt: loaded.updatedAt,
      );
      expect(pReusedHighest.paymentId, equals('PAY022604'));
    });

    test('Settings auto-insert on empty table & ItemRate getRateAsOf skips 0-rate rows', () async {
      // Clear settings table to simulate empty state
      await db.delete(db.settings).go();

      final watched = await settingsRepo.watchSettings().first;
      expect(watched.id, equals(1));
      expect(watched.defaultInterestRate, equals(0));

      // Upsert valid rates
      await rateRepo.upsertRate(const domain_risk.ItemRate(
        id: '',
        itemCategory: 'Gold',
        ratePerUnit: Money(600000),
        effectiveDate: DateOnly(2026, 1, 1),
        updatedAt: 0,
      ));
      // Legacy 0-rate row injected directly (simulating old backup import)
      await db.into(db.itemRates).insert(
            ItemRatesCompanion.insert(
              id: AppDatabase.newId(),
              itemCategory: 'Gold',
              ratePerUnit: Money.zero,
              effectiveDate: const DateOnly(2026, 5, 1),
              updatedAt: Clock.nowUtcEpoch(),
            ),
          );

      // getRateAsOf skips the 0-rate row on 2026-05-01 and returns 2026-01-01 usable rate!
      final rateAsOfJune = await rateRepo.getRateAsOf('gold', const DateOnly(2026, 6, 1));
      expect(rateAsOfJune, isNotNull);
      expect(rateAsOfJune!.ratePerUnit, equals(const Money(600000)));
      expect(rateAsOfJune.effectiveDate, equals(const DateOnly(2026, 1, 1)));

      // Hard cap / zero validation in upsertRate
      expect(
        () => rateRepo.upsertRate(const domain_risk.ItemRate(
          id: '',
          itemCategory: 'Gold',
          ratePerUnit: Money.zero,
          effectiveDate: DateOnly(2026, 6, 1),
          updatedAt: 0,
        )),
        throwsA(
          isA<InvalidRateException>().having(
            (e) => e.rate,
            'rate',
            Money.zero,
          ),
        ),
      );
    });
  });

  group('§4.3 Data-Layer Performance Gate on Seeded Database', () {
    test('Seeds 200 active records with items & payments and verifies read + engine budgets', () async {
      final b = await borrowerRepo.insertBorrowerWithSequence(name: 'Seed B', phone: '90001');
      final today = const DateOnly(2026, 9, 20);

      // Batch seed 200 borrower records with items & payments cleanly
      await db.transactionWithDataRevision(() async {
        final now = Clock.nowUtcEpoch();
        for (int i = 1; i <= 200; i++) {
          final recId = AppDatabase.newId();
          final txId = 'TRAN0926${i.toString().padLeft(2, '0')}';
          await db.into(db.records).insert(
                RecordsCompanion.insert(
                  id: recId,
                  transactionId: txId,
                  type: RecordType.borrower,
                  borrowerId: Value(b.id),
                  startDate: const DateOnly(2026, 1, 1),
                  principalAmount: const Money(1000000),
                  interestRate: 200,
                  status: RecordStatus.active,
                  createdAt: now,
                  updatedAt: now,
                ),
              );
          await db.into(db.ledgerItems).insert(
                LedgerItemsCompanion.insert(
                  id: AppDatabase.newId(),
                  recordId: recId,
                  name: 'Item $i',
                  itemCategory: 'Gold',
                  weight: 5000,
                  purity: 9160,
                  rate: const Money(650000),
                  itemValue: const Money(2977000),
                  lendPercentage: 7500,
                  lendableAmount: const Money(2232750),
                ),
              );
          await db.into(db.payments).insert(
                PaymentsCompanion.insert(
                  id: AppDatabase.newId(),
                  recordId: recId,
                  amount: const Money(50000),
                  date: const DateOnly(2026, 3, 1),
                  interestPaid: const Money(40000),
                  principalPaid: const Money(10000),
                  paymentId: 'PAY0326${i.toString().padLeft(2, '0')}',
                ),
              );
        }
      });

      final swLoad = Stopwatch()..start();
      final activeRecords = await recordRepo.getAllActiveRecordsOnce();
      swLoad.stop();
      expect(activeRecords.length, equals(200));
      expect(activeRecords.first.items.length, equals(1));
      expect(activeRecords.first.payments.length, equals(1));
      // Multi-table load of 200 full records completes comfortably under 500ms
      expect(swLoad.elapsedMilliseconds, lessThan(500));

      final swEngine = Stopwatch()..start();
      final dash = getDashboard(activeRecords, today);
      final risks = computeRecordRisks(activeRecords, const [], today);
      final reports = getBorrowerReports(activeRecords, today);
      final monthly = getMonthlyInterest(activeRecords);
      swEngine.stop();

      expect(dash.activeBorrowerCount, equals(200));
      expect(risks.length, equals(200));
      expect(reports.length, equals(1));
      expect(monthly.length, equals(1));
      // Engine computation across 200 records completes comfortably under 250ms
      expect(swEngine.elapsedMilliseconds, lessThan(250));
    });
  });
}
