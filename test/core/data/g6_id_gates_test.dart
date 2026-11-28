import 'dart:io';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:money_lending/core/clock/clock.dart';
import 'package:money_lending/core/data/database/database.dart';
import 'package:money_lending/core/data/repositories/drift_borrower_repository.dart';
import 'package:money_lending/core/data/repositories/drift_lender_repository.dart';
import 'package:money_lending/core/data/repositories/drift_record_repository.dart';
import 'package:money_lending/core/data/repositories/drift_settings_repository.dart';
import 'package:money_lending/core/domain/date_only.dart';
import 'package:money_lending/core/domain/enums.dart';
import 'package:money_lending/core/domain/exceptions.dart';
import 'package:money_lending/core/domain/id_scheme.dart';
import 'package:money_lending/core/domain/party_option.dart';
import 'package:money_lending/core/domain/record_draft.dart';
import 'package:money_lending/core/domain/record_type.dart';
import 'package:money_lending/core/domain/retired_id.dart';
import 'package:money_lending/core/engine/ledger_engine.dart';
import 'package:money_lending/core/format/date_formatter.dart';
import 'package:path/path.dart' as p;

void main() {
  late AppDatabase db;
  late DriftBorrowerRepository borrowerRepo;
  late DriftLenderRepository lenderRepo;
  late DriftRecordRepository recordRepo;
  late DriftSettingsRepository settingsRepo;

  setUp(() {
    Clock.reset();
    Clock.setTestDateTime(DateTime(2026, 9, 20, 10, 0, 0));
    db = AppDatabase.inMemory();
    borrowerRepo = DriftBorrowerRepository(db);
    lenderRepo = DriftLenderRepository(db);
    recordRepo = DriftRecordRepository(db);
    settingsRepo = DriftSettingsRepository(db);
  });

  tearDown(() async {
    await db.close();
    Clock.reset();
  });

  group('§4.1 G.6 ID Tests & v1-37 Gates [R3]', () {
    test('Gate 1 & Gate 16: Pure engine prefix functions & formatDisplayId exact assertions', () {
      expect(borrowerIdPrefix(DateTime(2026, 3, 31, 23, 59, 59)), equals('CUST25-26-'));
      expect(borrowerIdPrefix(DateTime(2026, 4, 1, 0, 0, 0)), equals('CUST26-27-'));
      expect(borrowerIdPrefix(DateTime(2027, 1, 1)), equals('CUST26-27-'));
      expect(borrowerIdPrefix(DateTime(2099, 4, 1)), equals('CUST99-00-'));

      expect(transactionIdPrefix(DateTime(2026, 9, 30, 23, 59, 59)), equals('TRAN0926'));
      expect(transactionIdPrefix(DateTime(2026, 10, 1, 0, 0, 0)), equals('TRAN1026'));
      expect(paymentIdPrefix(DateTime(2026, 9, 30)), equals('PAY0926'));

      expect(formatDisplayId('TRAN0926', 1), equals('TRAN092601'));
      expect(formatDisplayId('TRAN0926', 99), equals('TRAN092699'));
      expect(formatDisplayId('TRAN0926', 100), equals('TRAN0926100'));
      expect(formatDisplayId('PAY0926', 1), equals('PAY092601'));

      // Gate 16: Lender prefixes & formatting
      expect(lenderIdPrefix(DateTime(2026, 3, 31)), equals('LEND25-26-'));
      expect(lenderIdPrefix(DateTime(2026, 4, 1)), equals('LEND26-27-'));
      expect(formatDisplayId('LEND26-27-', 1), equals('LEND26-27-01'));
      expect(formatDisplayId('LEND26-27-', 100), equals('LEND26-27-100'));
    });

    test('Gate 2 & Rule 7: Automatic FY reset for borrowers & lenders, month rollover for tx & payments', () async {
      // Three borrowers in FY 25-26 (March 2026)
      Clock.setTestDateTime(DateTime(2026, 3, 31, 23, 59, 59));
      final b25_1 = await borrowerRepo.insertBorrowerWithSequence(name: 'B1');
      final b25_2 = await borrowerRepo.insertBorrowerWithSequence(name: 'B2');
      final b25_3 = await borrowerRepo.insertBorrowerWithSequence(name: 'B3');
      expect(b25_1.displayId, equals('CUST25-26-01'));
      expect(b25_2.displayId, equals('CUST25-26-02'));
      expect(b25_3.displayId, equals('CUST25-26-03'));

      // 01/04/2026 resets to CUST26-27-01
      Clock.setTestDateTime(DateTime(2026, 4, 1, 0, 0, 0));
      final b26_1 = await borrowerRepo.insertBorrowerWithSequence(name: 'B4');
      expect(b26_1.displayId, equals('CUST26-27-01'));

      // Rule 7: 31 March 2027 -> CUST26-27-NN; 1 April 2027 -> CUST27-28-01
      Clock.setTestDateTime(DateTime(2027, 3, 31));
      final b26End = await borrowerRepo.insertBorrowerWithSequence(name: 'B5');
      expect(b26End.displayId, equals('CUST26-27-02'));

      Clock.setTestDateTime(DateTime(2027, 4, 1));
      final b27_1 = await borrowerRepo.insertBorrowerWithSequence(name: 'B6');
      expect(b27_1.displayId, equals('CUST27-28-01'));

      // Month rollover on transactions and payments
      Clock.setTestDateTime(DateTime(2026, 10, 5));
      final rSept = await recordRepo.insertRecordWithSequence(
        RecordDraft(
          type: RecordType.borrower,
          borrowerId: b26_1.id,
          startDate: const DateOnly(2026, 9, 25),
          principalAmount: const Money(100000),
          interestRate: 200,
        ),
        const [],
      );
      final rOct = await recordRepo.insertRecordWithSequence(
        RecordDraft(
          type: RecordType.borrower,
          borrowerId: b26_1.id,
          startDate: const DateOnly(2026, 10, 1),
          principalAmount: const Money(100000),
          interestRate: 200,
        ),
        const [],
      );
      expect(rSept.transactionId, equals('TRAN092601'));
      expect(rOct.transactionId, equals('TRAN102601'));

      final pSept = await recordRepo.addPayment(
        recordId: rSept.id,
        amount: const Money(5000),
        date: const DateOnly(2026, 9, 28),
        loadedUpdatedAt: rSept.updatedAt,
      );
      final pOct = await recordRepo.addPayment(
        recordId: rOct.id,
        amount: const Money(5000),
        date: const DateOnly(2026, 10, 2),
        loadedUpdatedAt: rOct.updatedAt,
      );
      expect(pSept.paymentId, equals('PAY092601'));
      expect(pOct.paymentId, equals('PAY102601'));
    });

    test('Gate 3 & Rule 1: Numeric max handles 99 -> 100 -> 101 across transactions and borrowers', () async {
      final b = await borrowerRepo.insertBorrowerWithSequence(name: 'Seed');
      final now = Clock.nowUtcEpoch();

      // Seed TRAN092699 and TRAN0926100
      for (final tx in ['TRAN092699', 'TRAN0926100']) {
        await db.into(db.records).insert(
              RecordsCompanion.insert(
                id: AppDatabase.newId(),
                transactionId: tx,
                type: RecordType.borrower,
                borrowerId: Value(b.id),
                startDate: const DateOnly(2026, 9, 1),
                principalAmount: const Money(100000),
                interestRate: 200,
                status: RecordStatus.active,
                createdAt: now,
                updatedAt: now,
              ),
            );
      }

      final nextTx = await recordRepo.insertRecordWithSequence(
        RecordDraft(
          type: RecordType.borrower,
          borrowerId: b.id,
          startDate: const DateOnly(2026, 9, 15),
          principalAmount: const Money(100000),
          interestRate: 200,
        ),
        const [],
      );
      expect(nextTx.transactionId, equals('TRAN0926101'));

      // Seed CUST26-27-99 and CUST26-27-100
      for (final disp in ['CUST26-27-99', 'CUST26-27-100']) {
        await db.into(db.borrowers).insert(
              BorrowersCompanion.insert(
                id: AppDatabase.newId(),
                displayId: disp,
                name: disp,
                phone: '',
                address: '',
                createdAt: now,
                updatedAt: now,
              ),
            );
      }

      Clock.setTestDateTime(DateTime(2026, 9, 20));
      final nextB = await borrowerRepo.insertBorrowerWithSequence(name: 'B101');
      expect(nextB.displayId, equals('CUST26-27-101'));
    });

    test('Rules 2, 3, 4, 10 & Gates 4, 5: Reuse highest, gap preservation, narrow retirement', () async {
      // Create 01..05 borrowers
      final b1 = await borrowerRepo.insertBorrowerWithSequence(name: 'B1');
      final b2 = await borrowerRepo.insertBorrowerWithSequence(name: 'B2');
      final b3 = await borrowerRepo.insertBorrowerWithSequence(name: 'B3');
      final b4 = await borrowerRepo.insertBorrowerWithSequence(name: 'B4');
      final b5 = await borrowerRepo.insertBorrowerWithSequence(name: 'B5');
      expect(b5.displayId, equals('CUST26-27-05'));

      // Rule 2: Delete highest (05) -> next IS 05; verify retired_ids NOT written (Rule 10)
      await borrowerRepo.deleteBorrower(b5.id);
      expect(await db.select(db.retiredIds).get(), isEmpty);
      final bReused = await borrowerRepo.insertBorrowerWithSequence(name: 'B5_new');
      expect(bReused.displayId, equals('CUST26-27-05'));

      // Rule 3: Delete middle (03 of 01..05) -> next is 06, gap is NOT refilled
      await borrowerRepo.deleteBorrower(b3.id);
      final b6 = await borrowerRepo.insertBorrowerWithSequence(name: 'B6');
      expect(b6.displayId, equals('CUST26-27-06'));

      // Gate 5: deleteBorrower with record throws BorrowerHasRecordsException and deletes nothing
      final rec = await recordRepo.insertRecordWithSequence(
        RecordDraft(
          type: RecordType.borrower,
          borrowerId: b1.id,
          startDate: const DateOnly(2026, 9, 10),
          principalAmount: const Money(100000),
          interestRate: 200,
        ),
        const [],
      );
      final pay = await recordRepo.addPayment(
        recordId: rec.id,
        amount: const Money(1000),
        date: const DateOnly(2026, 9, 12),
        loadedUpdatedAt: rec.updatedAt,
      );

      await expectLater(
        borrowerRepo.deleteBorrower(b1.id),
        throwsA(isA<BorrowerHasRecordsException>()),
      );
      expect(await borrowerRepo.getBorrowerById(b1.id), isNotNull);

      // Gate 4 / Rule 4 / Rule 10: record with payment cannot use deleteRecord; forceDeleteRecord retires tx & payment
      await expectLater(
        recordRepo.deleteRecord(rec.id),
        throwsA(isA<RecordLinkedLenderRecordException>()
            .having((e) => e.paymentCount, 'paymentCount', 1)),
      );
      await recordRepo.forceDeleteRecord(rec.id);

      final retired = await db.select(db.retiredIds).get();
      expect(retired.map((r) => r.displayId).toSet(), equals({rec.transactionId, pay.paymentId}));

      // Next record & payment skip retired IDs
      final recNext = await recordRepo.insertRecordWithSequence(
        RecordDraft(
          type: RecordType.borrower,
          borrowerId: b2.id,
          startDate: const DateOnly(2026, 9, 10),
          principalAmount: const Money(100000),
          interestRate: 200,
        ),
        const [],
      );
      expect(recNext.transactionId, equals('TRAN092602'));
      final payNext = await recordRepo.addPayment(
        recordId: recNext.id,
        amount: const Money(1000),
        date: const DateOnly(2026, 9, 15),
        loadedUpdatedAt: recNext.updatedAt,
      );
      expect(payNext.paymentId, equals('PAY092602'));

      // Narrow retirement (Rule 10): deletePayment and deleteRecord(unlinked) do NOT add to retired_ids
      final retiredCountBefore = retired.length;
      await recordRepo.deletePayment(payNext.paymentId, loadedUpdatedAt: recNext.updatedAt);
      await recordRepo.deleteRecord(recNext.id);
      await borrowerRepo.deleteBorrower(b4.id);
      expect((await db.select(db.retiredIds).get()).length, equals(retiredCountBefore));
    });

    test('Rule 6, Gate 6, Gate 7, Gate 14: Party-agnostic payment links & distinct TRAN vs PAY IDs', () async {
      final b = await borrowerRepo.insertBorrowerWithSequence(name: 'Rajesh', phone: '111');
      final l = await lenderRepo.insertLenderWithSequence(
        lenderType: LenderType.institution,
        name: 'HDFC Gold',
        institutionDetails: 'MG Road Branch',
      );

      final bRec = await recordRepo.insertRecordWithSequence(
        RecordDraft(
          type: RecordType.borrower,
          borrowerId: b.id,
          startDate: const DateOnly(2026, 9, 1),
          principalAmount: const Money(100000),
          interestRate: 200,
        ),
        const [],
      );
      final lRec = await recordRepo.insertRecordWithSequence(
        RecordDraft(
          type: RecordType.lender,
          lenderId: l.id,
          startDate: const DateOnly(2026, 9, 1),
          principalAmount: const Money(100000),
          interestRate: 150,
        ),
        const [],
      );

      final bPay = await recordRepo.addPayment(
        recordId: bRec.id,
        amount: const Money(5000),
        date: const DateOnly(2026, 9, 10),
        loadedUpdatedAt: bRec.updatedAt,
      );
      final lPay = await recordRepo.addPayment(
        recordId: lRec.id,
        amount: const Money(4000),
        date: const DateOnly(2026, 9, 11),
        loadedUpdatedAt: lRec.updatedAt,
      );

      expect(bRec.transactionId, equals('TRAN092601'));
      expect(bPay.paymentId, equals('PAY092601'));
      expect(bRec.transactionId, isNot(equals(bPay.paymentId)));

      // Borrower payment link
      final bLink = await recordRepo.getPaymentByPaymentId('PAY092601');
      expect(bLink, isNotNull);
      expect(bLink!.partyType, equals(PartyType.borrower));
      expect(bLink.partyDisplayId, equals(b.displayId));
      expect(bLink.partyName, equals('Rajesh'));
      expect(bLink.transactionId, equals('TRAN092601'));
      expect(bLink.paymentId, equals('PAY092601'));

      // Lender payment link
      final lLink = await recordRepo.getPaymentByPaymentId(lPay.paymentId);
      expect(lLink, isNotNull);
      expect(lLink!.partyType, equals(PartyType.lender));
      expect(lLink.partyDisplayId, equals(l.displayId));
      expect(lLink.partyName, equals('HDFC Gold'));
      expect(lLink.transactionId, equals('TRAN092602'));
    });

    test('Rule 8, Gate 8, Gate 11: Month boundary 23:59:59.900 & backdating in August saved in September', () async {
      final b = await borrowerRepo.insertBorrowerWithSequence(name: 'Boundary B');

      // Gate 8: 23:59:59.900 on 30 September -> September startDate and TRAN09xx ID
      final septBoundary = DateTime(2026, 9, 30, 23, 59, 59, 900);
      final rSeptEnd = await recordRepo.insertRecordWithSequence(
        RecordDraft(
          type: RecordType.borrower,
          borrowerId: b.id,
          startDate: DateOnly.fromDateTime(septBoundary),
          principalAmount: const Money(100000),
          interestRate: 200,
        ),
        const [],
      );
      expect(rSeptEnd.startDate, equals(const DateOnly(2026, 9, 30)));
      expect(rSeptEnd.transactionId, startsWith('TRAN0926'));

      // Gate 11: Seed TRAN082601 and TRAN082602
      final now = Clock.nowUtcEpoch();
      for (final tx in ['TRAN082601', 'TRAN082602']) {
        await db.into(db.records).insert(
              RecordsCompanion.insert(
                id: AppDatabase.newId(),
                transactionId: tx,
                type: RecordType.borrower,
                borrowerId: Value(b.id),
                startDate: const DateOnly(2026, 8, 1),
                principalAmount: const Money(100000),
                interestRate: 200,
                status: RecordStatus.active,
                createdAt: now,
                updatedAt: now,
              ),
            );
      }

      // Saved in September (clock is 20 Sept 2026), backdated to 5 August 2026 -> TRAN082603
      final augBackdated = await recordRepo.insertRecordWithSequence(
        RecordDraft(
          type: RecordType.borrower,
          borrowerId: b.id,
          startDate: const DateOnly(2026, 8, 5),
          principalAmount: const Money(100000),
          interestRate: 200,
        ),
        const [],
      );
      expect(augBackdated.transactionId, equals('TRAN082603'));
      expect(formatDate(augBackdated.startDate), equals('5 August 2026'));

      // Next September record continues September sequence (TRAN092602)
      final septNext = await recordRepo.insertRecordWithSequence(
        RecordDraft(
          type: RecordType.borrower,
          borrowerId: b.id,
          startDate: const DateOnly(2026, 9, 20),
          principalAmount: const Money(100000),
          interestRate: 200,
        ),
        const [],
      );
      expect(septNext.transactionId, equals('TRAN092602'));

      // Payment dated 5 August 2026 saved in September gets PAY082601
      final augPay = await recordRepo.addPayment(
        recordId: augBackdated.id,
        amount: const Money(2000),
        date: const DateOnly(2026, 8, 5),
        loadedUpdatedAt: augBackdated.updatedAt,
      );
      expect(augPay.paymentId, equals('PAY082601'));
      expect(formatDate(augPay.date), equals('5 August 2026'));
    });

    test('Gate 10: Regex pattern acceptance & wrong-prefix / legacy validation', () {
      expect(IdScheme.isValidId('CUST26-27-01', IdKind.borrower), isTrue);
      expect(IdScheme.isValidId('CUST-0001', IdKind.borrower), isTrue);
      expect(IdScheme.isValidId('TRAN092601', IdKind.transaction), isTrue);
      expect(IdScheme.isValidId('TXN-000001', IdKind.transaction), isTrue);
      expect(IdScheme.isValidId('PAY092601', IdKind.payment), isTrue);
      expect(IdScheme.isValidId('LEND26-27-01', IdKind.lender), isTrue);

      // Rejects wrong prefix in column (e.g. PAY... in transactionId)
      expect(IdScheme.isValidId('PAY092601', IdKind.transaction), isFalse);
      expect(IdScheme.isValidId('TRAN092601', IdKind.payment), isFalse);
      expect(IdScheme.isValidId('CUST26-27-01', IdKind.lender), isFalse);
    });

    test('Gate 13: Institution lender requires name + institutionDetails; individual requires name only; phone optional for both', () async {
      // Institution without institutionDetails rejected
      await expectLater(
        lenderRepo.insertLenderWithSequence(
          lenderType: LenderType.institution,
          name: 'Muthoot Finance',
        ),
        throwsA(isA<DomainValidationException>()),
      );

      // Institution with name + institutionDetails succeeds EVEN WITH empty phone!
      final instLender = await lenderRepo.insertLenderWithSequence(
        lenderType: LenderType.institution,
        name: 'Muthoot Finance',
        institutionDetails: 'Main Branch, Pune',
      );
      expect(instLender.phone, isEmpty);
      expect(instLender.institutionDetails, equals('Main Branch, Pune'));

      // Individual with name only succeeds with empty phone!
      final indLender = await lenderRepo.insertLenderWithSequence(
        lenderType: LenderType.individual,
        name: 'Uncle Mohan',
      );
      expect(indLender.phone, isEmpty);
      expect(indLender.displayId, equals('LEND26-27-02'));
    });

    test('Rule 9, Gate 15, Gate 16, Gate 17, Gate 18: Concurrency + Lender sequences, delete guard, retired lender IDs & clearAllData', () async {
      // Gate 16: Same day borrower & lender have independent 01 sequences
      final bSameDay = await borrowerRepo.insertBorrowerWithSequence(name: 'B');
      final lSameDay = await lenderRepo.insertLenderWithSequence(
        lenderType: LenderType.individual,
        name: 'L1',
      );
      expect(bSameDay.displayId, equals('CUST26-27-01'));
      expect(lSameDay.displayId, equals('LEND26-27-01'));

      // Gate 15: Lender delete guard throws LenderHasRecordsException(recordCount)
      final lRec = await recordRepo.insertRecordWithSequence(
        RecordDraft(
          type: RecordType.lender,
          lenderId: lSameDay.id,
          startDate: const DateOnly(2026, 9, 1),
          principalAmount: const Money(100000),
          interestRate: 200,
        ),
        const [],
      );
      await expectLater(
        lenderRepo.deleteLender(lSameDay.id),
        throwsA(isA<LenderHasRecordsException>()
            .having((e) => e.recordCount, 'recordCount', 1)),
      );
      expect(await lenderRepo.getLenderById(lSameDay.id), isNotNull);

      await recordRepo.deleteRecord(lRec.id);
      await lenderRepo.deleteLender(lSameDay.id);
      // Deleted highest LEND26-27-01 -> freed for reuse!
      final lReused = await lenderRepo.insertLenderWithSequence(
        lenderType: LenderType.individual,
        name: 'L_reused',
      );
      expect(lReused.displayId, equals('LEND26-27-01'));

      // Gate 17: Concurrent lender inserts on two independent connections yield distinct IDs
      final prevWarn = driftRuntimeOptions.dontWarnAboutMultipleDatabases;
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      final tempDir = await Directory.systemTemp.createTemp('ml_g6_conc_');
      final dbFile = File(p.join(tempDir.path, 'g6_conc.sqlite'));
      final dbA = AppDatabase.forTesting(openFileConnection(dbFile));
      final dbB = AppDatabase.forTesting(openFileConnection(dbFile));
      addTearDown(() async {
        driftRuntimeOptions.dontWarnAboutMultipleDatabases = prevWarn;
        await dbA.close();
        await dbB.close();
        if (await tempDir.exists()) await tempDir.delete(recursive: true);
      });

      final lRepoA = DriftLenderRepository(dbA);
      final lRepoB = DriftLenderRepository(dbB);
      // Ensure dbA initializes schema v1 before both connections execute concurrent writes
      await dbA.customSelect('SELECT 1;').get();
      await dbB.customSelect('SELECT 1;').get();

      final concLenders = await Future.wait([
        lRepoA.insertLenderWithSequence(lenderType: LenderType.individual, name: 'LA'),
        lRepoB.insertLenderWithSequence(lenderType: LenderType.individual, name: 'LB'),
      ]);
      expect(concLenders[0].displayId, isNot(equals(concLenders[1].displayId)));

      // Gate 17: Lender numeric max 99 -> 100, middle gap, retired_ids never reissued
      final now = Clock.nowUtcEpoch();
      for (final d in ['LEND26-27-99']) {
        await db.into(db.lenders).insert(
              LendersCompanion.insert(
                id: AppDatabase.newId(),
                displayId: d,
                lenderType: LenderType.individual,
                name: d,
                phone: '',
                createdAt: now,
                updatedAt: now,
              ),
            );
      }
      final l100 = await lenderRepo.insertLenderWithSequence(
        lenderType: LenderType.individual,
        name: 'L100',
      );
      expect(l100.displayId, equals('LEND26-27-100'));

      // Retire LEND26-27-101 directly (simulating restore/import)
      await db.into(db.retiredIds).insert(
            RetiredIdsCompanion(
              kind: const Value(IdKind.lender),
              displayId: const Value('LEND26-27-101'),
              retiredAt: Value(now),
            ),
          );
      final l102 = await lenderRepo.insertLenderWithSequence(
        lenderType: LenderType.individual,
        name: 'L102',
      );
      expect(l102.displayId, equals('LEND26-27-102'));

      // Gate 18: Clear-all-data empties lenders (and all data tables)
      await settingsRepo.clearAllData();
      expect(await lenderRepo.getAllLendersOnce(), isEmpty);
      expect(await borrowerRepo.getAllBorrowersOnce(), isEmpty);
      expect(await recordRepo.getAllRecordsOnce(), isEmpty);
      expect(await db.select(db.retiredIds).get(), isEmpty);
    });

    test('Gate 19: Record party invariant throws ArgumentError when missing partyId or both present', () async {
      final b = await borrowerRepo.insertBorrowerWithSequence(name: 'B');
      final l = await lenderRepo.insertLenderWithSequence(
        lenderType: LenderType.individual,
        name: 'L',
      );

      // 1. Borrower record without borrowerId
      await expectLater(
        recordRepo.insertRecordWithSequence(
          const RecordDraft(
            type: RecordType.borrower,
            borrowerId: null,
            startDate: DateOnly(2026, 9, 1),
            principalAmount: Money(100000),
            interestRate: 200,
          ),
          const [],
        ),
        throwsArgumentError,
      );

      // 2. Lender record without lenderId
      await expectLater(
        recordRepo.insertRecordWithSequence(
          const RecordDraft(
            type: RecordType.lender,
            lenderId: null,
            startDate: DateOnly(2026, 9, 1),
            principalAmount: Money(100000),
            interestRate: 200,
          ),
          const [],
        ),
        throwsArgumentError,
      );

      // 3. Record carrying both borrowerId and lenderId
      await expectLater(
        recordRepo.insertRecordWithSequence(
          RecordDraft(
            type: RecordType.borrower,
            borrowerId: b.id,
            lenderId: l.id,
            startDate: const DateOnly(2026, 9, 1),
            principalAmount: const Money(100000),
            interestRate: 200,
          ),
          const [],
        ),
        throwsArgumentError,
      );
    });

    test('Gate 20: ItemPledgedException.holdingPartyName equals the name of the Lender on the holding Lender record', () async {
      final b = await borrowerRepo.insertBorrowerWithSequence(name: 'Borrower X');
      final l = await lenderRepo.insertLenderWithSequence(
        lenderType: LenderType.institution,
        name: 'Manappuram Gold Finance',
        institutionDetails: 'Kothrud Branch',
      );

      final bRec = await recordRepo.insertRecordWithSequence(
        RecordDraft(
          type: RecordType.borrower,
          borrowerId: b.id,
          startDate: const DateOnly(2026, 9, 1),
          principalAmount: const Money(200000),
          interestRate: 200,
        ),
        const [
          ItemDraft(
            name: 'Gold Bangle',
            itemCategory: 'Gold',
            weightMg: 8000,
            purityBp: 9160,
            rate: Money(650000),
            itemValue: Money(4763200),
            lendPercentageBp: 7500,
            lendableAmount: Money(3572400),
          ),
        ],
      );

      await recordRepo.insertRecordWithSequence(
        RecordDraft(
          type: RecordType.lender,
          lenderId: l.id,
          linkedRecordId: bRec.id,
          startDate: const DateOnly(2026, 9, 5),
          principalAmount: const Money(150000),
          interestRate: 150,
        ),
        [
          ItemDraft(
            name: 'Gold Bangle',
            itemCategory: 'Gold',
            weightMg: 8000,
            purityBp: 9160,
            rate: const Money(650000),
            itemValue: const Money(4763200),
            lendPercentageBp: 7500,
            lendableAmount: const Money(3572400),
            sourceItemId: bRec.items.first.id,
          ),
        ],
      );

      await expectLater(
        recordRepo.deleteRecord(bRec.id),
        throwsA(isA<ItemPledgedException>().having(
          (e) => e.holdingPartyName,
          'holdingPartyName',
          'Manappuram Gold Finance',
        )),
      );
    });
  });
}
