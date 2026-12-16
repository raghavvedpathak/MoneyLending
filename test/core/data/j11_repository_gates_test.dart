import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:money_lending/core/clock/clock.dart';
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
import 'package:money_lending/core/domain/ledger_item.dart' as domain;
import 'package:money_lending/core/domain/ledger_record.dart';
import 'package:money_lending/core/domain/overdue.dart';
import 'package:money_lending/core/domain/payment.dart' as domain;
import 'package:money_lending/core/domain/photo_store.dart';
import 'package:money_lending/core/domain/record_draft.dart';
import 'package:money_lending/core/domain/record_type.dart';
import 'package:money_lending/core/domain/risk.dart' as domain_risk;
import 'package:money_lending/core/engine/ledger_engine.dart';
import 'package:money_lending/core/format/date_formatter.dart';
import 'package:money_lending/core/media/io_photo_store.dart';
import 'package:money_lending/core/ui/app_text.dart';
import 'package:path/path.dart' as p;

Uint8List _testPngBytes({int r = 10, int g = 150, int b = 220}) {
  final image = img.Image(width: 200, height: 200);
  img.fill(image, color: img.ColorRgb8(r, g, b));
  return Uint8List.fromList(img.encodePng(image));
}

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
    tempDir = await Directory.systemTemp.createTemp('ml_j11_');
    db = AppDatabase.inMemory();
    photoStore = IoPhotoStore(
      imagesRootPath: p.join(tempDir.path, 'images'),
      loadReferencedPaths: db.getReferencedPhotoPaths,
    );
    borrowerRepo = DriftBorrowerRepository(db, photoStore: photoStore);
    lenderRepo = DriftLenderRepository(db);
    recordRepo = DriftRecordRepository(db, photoStore: photoStore);
    settingsRepo = DriftSettingsRepository(db, photoStore: photoStore);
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

  group('§4.2 J.11 Repository Tests [R3]', () {
    test('Item 1: insertRecordWithSequence is atomic; failure on 3rd item leaves no record, items, or audit entry', () async {
      final b = await borrowerRepo.insertBorrowerWithSequence(name: 'Atomic B');
      final revBefore = (await settingsRepo.getSettingsOnce()).dataRevision;
      final auditBefore = (await auditRepo.getAllOnce()).length;

      final pSaved = await photoStore.save(
        _testPngBytes(),
        folder: PhotoFolder.ornaments,
        ownerDisplayId: 'TRAN0926',
      );
      final pFullFile = File(photoStore.resolveFullPath(pSaved.relativePath));
      expect(pFullFile.existsSync(), isTrue);

      final failingRecordRepo = DriftRecordRepository(
        db,
        photoStore: photoStore,
        debugOnInsertItem: (itemIndex) {
          if (itemIndex == 2) {
            throw StateError('Injected failure on 3rd item');
          }
        },
      );

      await expectLater(
        failingRecordRepo.insertRecordWithSequence(
          RecordDraft(
            type: RecordType.borrower,
            borrowerId: b.id,
            startDate: const DateOnly(2026, 9, 20),
            principalAmount: const Money(500000),
            interestRate: 200,
          ),
          [
            const ItemDraft(
              name: 'Item 1',
              itemCategory: 'Gold',
              weightMg: 1000,
              purityBp: 9160,
              rate: Money(600000),
              itemValue: Money(549600),
              lendPercentageBp: 7500,
              lendableAmount: Money(412200),
            ),
            const ItemDraft(
              name: 'Item 2',
              itemCategory: 'Gold',
              weightMg: 2000,
              purityBp: 9160,
              rate: Money(600000),
              itemValue: Money(1099200),
              lendPercentageBp: 7500,
              lendableAmount: Money(824400),
            ),
            ItemDraft(
              name: 'Item 3',
              itemCategory: 'Gold',
              weightMg: 3000,
              purityBp: 9160,
              rate: const Money(600000),
              itemValue: const Money(1648800),
              lendPercentageBp: 7500,
              lendableAmount: const Money(1236600),
              photos: [ItemPhotoInput.saved(pSaved)],
            ),
          ],
        ),
        throwsA(isA<StateError>()),
      );

      expect(await recordRepo.getAllRecordsOnce(), isEmpty);
      expect(await db.select(db.ledgerItems).get(), isEmpty);
      expect((await auditRepo.getAllOnce()).length, equals(auditBefore));
      expect((await settingsRepo.getSettingsOnce()).dataRevision, equals(revBefore));
      expect(pFullFile.existsSync(), isFalse);
    });

    test('Item 9 & Item 10: Typed constraint errors, party audits, photo-change party_edit, and rollback cleanup', () async {
      // Item 9: Non-existent borrower FK surfaces as typed ForeignKeyViolationException (never raw SqliteException)
      await expectLater(
        recordRepo.insertRecordWithSequence(
          const RecordDraft(
            type: RecordType.borrower,
            borrowerId: 'non-existent-borrower',
            startDate: DateOnly(2026, 9, 20),
            principalAmount: Money(100000),
            interestRate: 200,
          ),
          const [],
        ),
        throwsA(isA<ForeignKeyViolationException>()),
      );

      // Item 9: DB CHECK constraint via guardSqliteConstraints translates cleanly
      await expectLater(
        guardSqliteConstraints(() => db.into(db.records).insert(
              RecordsCompanion.insert(
                id: AppDatabase.newId(),
                transactionId: 'TRAN092601',
                type: RecordType.borrower,
                borrowerId: const Value(null),
                lenderId: const Value(null),
                startDate: const DateOnly(2026, 9, 20),
                principalAmount: const Money(100000),
                interestRate: 200,
                status: RecordStatus.active,
                createdAt: 0,
                updatedAt: 0,
              ),
            )),
        throwsA(isA<CheckConstraintViolationException>()),
      );

      // Item 10 (R613-5): Party creates/edits write party_create / party_edit and raise dataRevision by 1
      final revStart = (await settingsRepo.getSettingsOnce()).dataRevision;
      final b = await borrowerRepo.insertBorrowerWithSequence(name: 'Party A', phone: '999');
      expect((await settingsRepo.getSettingsOnce()).dataRevision, equals(revStart + 1));

      final auditsAfterCreate = await auditRepo.getAllOnce();
      expect(auditsAfterCreate.first.action, equals(AuditAction.party_create));
      expect(auditsAfterCreate.first.entityKind, equals(AuditEntityKind.borrower));

      // Borrower photo change writes party_edit and NEVER record_edit
      Clock.setTestDateTime(DateTime(2026, 9, 20, 10, 0, 5));
      final photo = await photoStore.save(
        _testPngBytes(),
        folder: PhotoFolder.borrowers,
        ownerDisplayId: b.displayId,
      );
      final bEdited = await borrowerRepo.updateBorrower(b, photo: photo);
      expect((await settingsRepo.getSettingsOnce()).dataRevision, equals(revStart + 2));

      final auditsAfterPhoto = await auditRepo.getAllOnce();
      expect(auditsAfterPhoto.first.action, equals(AuditAction.party_edit));
      expect(auditsAfterPhoto.any((a) => a.action == AuditAction.record_edit), isFalse);

      // Rolled-back party edit leaves no entry, no change, and unchanged dataRevision
      final auditCountBeforeRollback = auditsAfterPhoto.length;
      final revBeforeRollback = (await settingsRepo.getSettingsOnce()).dataRevision;
      final badPhoto = await photoStore.save(
        _testPngBytes(),
        folder: PhotoFolder.borrowers,
        ownerDisplayId: b.displayId,
      );
      await expectLater(
        borrowerRepo.updateBorrower(bEdited.copyWith(name: ''), photo: badPhoto),
        throwsA(isA<DomainValidationException>()),
      );
      expect((await auditRepo.getAllOnce()).length, equals(auditCountBeforeRollback));
      expect((await settingsRepo.getSettingsOnce()).dataRevision, equals(revBeforeRollback));
      expect((await borrowerRepo.getBorrowerById(b.id))!.name, equals('Party A'));
      expect(File(photoStore.resolveFullPath(badPhoto.relativePath)).existsSync(), isFalse);
    });

    test('Gate 2 & Gate 3: Exactness (12345.67 @ 2.5% 0.5mo = 15432p), replay consistency, FIX-FINANCIALS-NET-1', () async {
      // 12,345.67 at 2.5%/mo for 0.5 mo -> 1,234,567 * 250 * 1 / 20000 = 15,432.0875 -> 15,432 paise
      final recExact = LedgerRecord(
        id: 'exact-1',
        transactionId: 'TRAN012601',
        type: RecordType.borrower,
        startDate: const DateOnly(2026, 1, 1),
        principalAmount: const Money(1234567),
        interestRate: 250,
        status: RecordStatus.active,
        createdAt: 0,
        updatedAt: 0,
      );
      final finHalf = calculateRecordFinancials(recExact, const DateOnly(2026, 1, 15));
      expect(finHalf.totalInterest, equals(const Money(15432)));

      // Paying exact totalDue -> totalDue 0 and overpaymentAmount 0
      final recPaidFull = recExact.copyWith(
        payments: [
          domain.Payment(
            id: 'p1',
            recordId: 'exact-1',
            amount: finHalf.totalDue,
            date: const DateOnly(2026, 1, 15),
            interestPaid: const Money(15432),
            principalPaid: const Money(1234567),
            paymentId: 'PAY012601',
          ),
        ],
      );
      final finPaid = calculateRecordFinancials(recPaidFull, const DateOnly(2026, 1, 15));
      expect(finPaid.totalDue, equals(Money.zero));
      expect(finPaid.overpaymentAmount, equals(Money.zero));

      // Downward edit (₹12,345.67 -> ₹10,000.00):
      // New 0.5-mo interest at 2.5% = 10,000 * 250 * 1 / 20000 = 12,500p;
      // Paid = 1,249,999p -> overpayment = 1,249,999 - (1,000,000 + 12,500) = 237,499p.
      final recEditedDown = recPaidFull.copyWith(principalAmount: const Money(1000000));
      final finDown = calculateRecordFinancials(recEditedDown, const DateOnly(2026, 1, 15));
      expect(finDown.overpaymentAmount, equals(const Money(237499)));

      final recRefunded = recEditedDown.copyWith(
        payments: [
          ...recEditedDown.payments,
          const domain.Payment(
            id: 'p-ref',
            recordId: 'exact-1',
            amount: Money(-237499),
            date: DateOnly(2026, 1, 15),
            interestPaid: Money.zero,
            principalPaid: Money(-237499),
            paymentId: 'PAY012602',
          ),
        ],
      );
      expect(calculateRecordFinancials(recRefunded, const DateOnly(2026, 1, 15)).overpaymentAmount,
          equals(Money.zero));

      // Replay consistency in SQLite: full pay -> downward edit -> exact refund leaves 0 overpayment
      final bReplay = await borrowerRepo.insertBorrowerWithSequence(name: 'Replay Exact');
      var repoRec = await recordRepo.insertRecordWithSequence(
        RecordDraft(
          type: RecordType.borrower,
          borrowerId: bReplay.id,
          startDate: const DateOnly(2026, 1, 1),
          principalAmount: const Money(1234567),
          interestRate: 250,
        ),
        const [],
      );
      final dueOnHalfMo = calculateRecordFinancials(repoRec, const DateOnly(2026, 1, 15)).totalDue;
      expect(dueOnHalfMo, equals(const Money(1249999)));
      await recordRepo.addPayment(
        recordId: repoRec.id,
        amount: dueOnHalfMo,
        date: const DateOnly(2026, 1, 15),
        loadedUpdatedAt: repoRec.updatedAt,
      );
      repoRec = (await recordRepo.getRecordById(repoRec.id))!;
      repoRec = await recordRepo.updateRecord(
        repoRec.id,
        RecordDraft(
          type: RecordType.borrower,
          borrowerId: bReplay.id,
          startDate: const DateOnly(2026, 1, 1),
          principalAmount: const Money(1000000),
          interestRate: 250,
        ),
        const [],
        loadedUpdatedAt: repoRec.updatedAt,
      );
      final repoOverpay =
          calculateRecordFinancials(repoRec, const DateOnly(2026, 1, 15)).overpaymentAmount;
      expect(repoOverpay, equals(const Money(237499)));
      await recordRepo.addPayment(
        recordId: repoRec.id,
        amount: Money(-repoOverpay.paise),
        date: const DateOnly(2026, 1, 15),
        today: const DateOnly(2026, 1, 15),
        loadedUpdatedAt: repoRec.updatedAt,
      );
      repoRec = (await recordRepo.getRecordById(repoRec.id))!;
      final finAfterRepoRefund = calculateRecordFinancials(repoRec, const DateOnly(2026, 1, 15));
      expect(finAfterRepoRefund.totalDue, equals(Money.zero));
      expect(finAfterRepoRefund.overpaymentAmount, equals(Money.zero));

      // Gate 3(b): FIX-FINANCIALS-NET-1: 3% -> 2% after ₹600 payment -> 400 int + 200 prin, totalDue 9,800
      final b = await borrowerRepo.insertBorrowerWithSequence(name: 'Net Fix');
      var dbRec = await recordRepo.insertRecordWithSequence(
        RecordDraft(
          type: RecordType.borrower,
          borrowerId: b.id,
          startDate: const DateOnly(2026, 1, 1),
          principalAmount: const Money(1000000), // ₹10,000
          interestRate: 300, // 3%
        ),
        const [],
      );
      await recordRepo.addPayment(
        recordId: dbRec.id,
        amount: const Money(60000), // ₹600
        date: const DateOnly(2026, 3, 1),
        loadedUpdatedAt: dbRec.updatedAt,
      );
      dbRec = (await recordRepo.getRecordById(dbRec.id))!;
      final editedRateRec = await recordRepo.updateRecord(
        dbRec.id,
        RecordDraft(
          type: RecordType.borrower,
          borrowerId: b.id,
          startDate: const DateOnly(2026, 1, 1),
          principalAmount: const Money(1000000),
          interestRate: 200, // edited 3% -> 2%
        ),
        const [],
        loadedUpdatedAt: dbRec.updatedAt,
      );
      expect(editedRateRec.payments.first.interestPaid, equals(const Money(40000)));
      expect(editedRateRec.payments.first.principalPaid, equals(const Money(20000)));
      expect(
        calculateRecordFinancials(editedRateRec, const DateOnly(2026, 3, 1)).totalDue,
        equals(const Money(980000)),
      );
    });

    test('Gate 5 & Gate 6 & Gate 14: Reopen pledge check, out-of-order concurrent payments, settle refund guard & write-off', () async {
      final b = await borrowerRepo.insertBorrowerWithSequence(name: 'B');
      final l1 = await lenderRepo.insertLenderWithSequence(
        lenderType: LenderType.institution,
        name: 'First Lender',
        institutionDetails: 'Branch 1',
      );
      final l2 = await lenderRepo.insertLenderWithSequence(
        lenderType: LenderType.institution,
        name: 'Second Holding Lender',
        institutionDetails: 'Branch 2',
      );

      final bRec = await recordRepo.insertRecordWithSequence(
        RecordDraft(
          type: RecordType.borrower,
          borrowerId: b.id,
          startDate: const DateOnly(2026, 1, 1),
          principalAmount: const Money(100000), // ₹1,000 at 0%
          interestRate: 0,
        ),
        const [
          ItemDraft(
            name: 'Gold Chain',
            itemCategory: 'Gold',
            weightMg: 5000,
            purityBp: 9160,
            rate: Money(600000),
            itemValue: Money(2748000),
            lendPercentageBp: 7500,
            lendableAmount: Money(2061000),
          ),
        ],
      );

      // Gate 6: Settling refused while refund due (overpayment > 0)
      var loadedB = (await recordRepo.getRecordById(bRec.id))!;
      final pPay = await recordRepo.addPayment(
        recordId: bRec.id,
        amount: const Money(100000),
        date: const DateOnly(2026, 2, 1),
        loadedUpdatedAt: loadedB.updatedAt,
      );
      loadedB = (await recordRepo.getRecordById(bRec.id))!;
      loadedB = await recordRepo.updateRecord(
        bRec.id,
        RecordDraft(
          type: RecordType.borrower,
          borrowerId: b.id,
          startDate: const DateOnly(2026, 1, 1),
          principalAmount: const Money(80000), // downward edit creates ₹200 overpayment
          interestRate: 0,
        ),
        [
          ItemDraft(
            id: bRec.items.first.id,
            name: 'Gold Chain',
            itemCategory: 'Gold',
            weightMg: 5000,
            purityBp: 9160,
            rate: const Money(600000),
            itemValue: const Money(2748000),
            lendPercentageBp: 7500,
            lendableAmount: const Money(2061000),
          ),
        ],
        loadedUpdatedAt: loadedB.updatedAt,
      );
      await expectLater(
        recordRepo.settleRecord(
          bRec.id,
          settledDate: const DateOnly(2026, 2, 1),
          loadedUpdatedAt: loadedB.updatedAt,
        ),
        throwsA(isA<RefundDueException>()),
      );

      // Refund excess -> now settle with unpaid remainder / write-off works
      await recordRepo.addPayment(
        recordId: bRec.id,
        amount: const Money(-20000),
        date: const DateOnly(2026, 2, 2),
        loadedUpdatedAt: loadedB.updatedAt,
      );
      // Gate 14: Deleting pPay refused while refund depends on it
      loadedB = (await recordRepo.getRecordById(bRec.id))!;
      await expectLater(
        recordRepo.deletePayment(pPay.paymentId, loadedUpdatedAt: loadedB.updatedAt),
        throwsA(isA<PaymentRefundDependencyException>()
            .having((e) => e.onDate, 'onDate', const DateOnly(2026, 2, 2))),
      );

      // Check AppText badges & formatting (R621-c)
      expect(AppText.badgeWrittenOffAtSettlement, equals('Written off at settlement'));
      expect(AppText.displayOptionalValue(''), equals('—'));
      expect(
        AppText.formatRefundBeforePayment(const DateOnly(2026, 2, 2)),
        contains(formatDate(const DateOnly(2026, 2, 2))),
      );

      // Gate 5: Reopen ACTIVE throws RecordStatusException
      await expectLater(
        recordRepo.reopenRecord(bRec.id, loadedUpdatedAt: loadedB.updatedAt),
        throwsA(isA<RecordStatusException>()),
      );

      // Pledge item on lRec1, settle lRec1, pledge item on lRec2 -> reopening lRec1 MUST throw ItemPledgedException!
      final lRec1 = await recordRepo.insertRecordWithSequence(
        RecordDraft(
          type: RecordType.lender,
          lenderId: l1.id,
          linkedRecordId: bRec.id,
          startDate: const DateOnly(2026, 2, 1),
          principalAmount: const Money(50000),
          interestRate: 150,
        ),
        [
          ItemDraft(
            name: 'Gold Chain',
            itemCategory: 'Gold',
            weightMg: 5000,
            purityBp: 9160,
            rate: const Money(600000),
            itemValue: const Money(2748000),
            lendPercentageBp: 7500,
            lendableAmount: const Money(2061000),
            sourceItemId: bRec.items.first.id,
          ),
        ],
      );
      final settledL1 = await recordRepo.settleRecord(
        lRec1.id,
        settledDate: const DateOnly(2026, 3, 1),
        loadedUpdatedAt: lRec1.updatedAt,
      );

      // Pledge same source item onto lRec2 (now lRec1 is settled so allowed!)
      await recordRepo.insertRecordWithSequence(
        RecordDraft(
          type: RecordType.lender,
          lenderId: l2.id,
          linkedRecordId: bRec.id,
          startDate: const DateOnly(2026, 3, 5),
          principalAmount: const Money(60000),
          interestRate: 150,
        ),
        [
          ItemDraft(
            name: 'Gold Chain',
            itemCategory: 'Gold',
            weightMg: 5000,
            purityBp: 9160,
            rate: const Money(600000),
            itemValue: const Money(2748000),
            lendPercentageBp: 7500,
            lendableAmount: const Money(2061000),
            sourceItemId: bRec.items.first.id,
          ),
        ],
      );

      // Reopening lRec1 MUST throw ItemPledgedException naming 'Second Holding Lender' and write NOTHING!
      await expectLater(
        recordRepo.reopenRecord(lRec1.id, loadedUpdatedAt: settledL1.updatedAt),
        throwsA(isA<ItemPledgedException>().having(
          (e) => e.holdingPartyName,
          'holdingPartyName',
          'Second Holding Lender',
        )),
      );
      expect((await recordRepo.getRecordById(lRec1.id))!.status, equals(RecordStatus.settled));
    });

    test('Gate 9 & Gate 12: Boundary collateral separation and shouldNotify 5-row throttle table', () {
      final today = const DateOnly(2026, 6, 1);

      // Gate 9: live value != snapshot value.
      // Principal ₹1,000 (100,000) @ 5%/mo from 1 Jan 2026 -> today (1 Jun = 5 mo): interest = ₹250 -> totalDue = ₹1,250.
      // 2-month projection (1 Aug = 7 mo): interest = ₹350 -> projected = ₹1,350.
      // Make today's live value = ₹1,250 (== totalDue today -> triggers collateralDrop & collateralBreachedNow).
      // Make lending-time snapshot = ₹1,400 (> projected ₹1,350 -> NO overshoot!).
      final recLiveMatch = LedgerRecord(
        id: 'b-live',
        transactionId: 'TRAN012601',
        type: RecordType.borrower,
        startDate: const DateOnly(2026, 1, 1),
        principalAmount: const Money(100000),
        interestRate: 500,
        status: RecordStatus.active,
        createdAt: 0,
        updatedAt: 0,
        items: const [
          domain.LedgerItem(
            id: 'i-live',
            recordId: 'b-live',
            name: 'Gold Ring',
            itemCategory: 'Gold',
            weightMg: 1000, // 1g * 100% * live ₹1,250/g = ₹1,250
            purityBp: 10000,
            rate: Money(140000), // snapshot rate ₹1,400/g
            itemValue: Money(140000), // snapshot ₹1,400
            lendPercentageBp: 7500,
            lendableAmount: Money(105000),
          ),
        ],
      );

      final ratesLive = [
        const domain_risk.ItemRate(
          id: 'r1',
          itemCategory: 'Gold',
          ratePerUnit: Money(125000), // ₹1,250/g live
          effectiveDate: DateOnly(2026, 6, 1),
          updatedAt: 0,
        ),
      ];

      final risks = computeRecordRisks([recLiveMatch], ratesLive, today);
      expect(risks.single.collateralDrop, isTrue); // live == totalDue -> drop!
      expect(risks.single.overshoot, isFalse); // projected 1350 < snapshot 1400 -> no overshoot!
      final overdueNow = computeCollateralOverdue([recLiveMatch], ratesLive, today);
      expect(overdueNow.single.reason, equals(OverdueReason.collateralBreachedNow));

      // Now test projected == snapshot vs projected == live separately:
      // 2-month projected = ₹1,350. Snapshot = ₹1,350 (overshoot == snapshot!), Live = ₹2,000 (no drop, no projected overdue!).
      final recSnapMatch = LedgerRecord(
        id: 'b-snap',
        transactionId: 'TRAN012602',
        type: RecordType.borrower,
        startDate: const DateOnly(2026, 1, 1),
        principalAmount: const Money(100000),
        interestRate: 500,
        status: RecordStatus.active,
        createdAt: 0,
        updatedAt: 0,
        items: const [
          domain.LedgerItem(
            id: 'i-snap',
            recordId: 'b-snap',
            name: 'Gold Coin',
            itemCategory: 'Gold',
            weightMg: 1000,
            purityBp: 10000,
            rate: Money(135000),
            itemValue: Money(135000), // snapshot ₹1,350 == projected!
            lendPercentageBp: 7500,
            lendableAmount: Money(101250),
          ),
        ],
      );
      final ratesHigh = [
        const domain_risk.ItemRate(
          id: 'r2',
          itemCategory: 'Gold',
          ratePerUnit: Money(200000), // ₹2,000/g live
          effectiveDate: DateOnly(2026, 6, 1),
          updatedAt: 0,
        ),
      ];
      final snapRisks = computeRecordRisks([recSnapMatch], ratesHigh, today);
      expect(snapRisks.single.overshoot, isTrue); // Dashboard flags overshoot
      expect(computeCollateralOverdue([recSnapMatch], ratesHigh, today), isEmpty); // Overdue ignores snapshot!

      // Gate 12: shouldNotify 5 cases
      expect(shouldNotify(reasons: ['r1']), isTrue); // never notified -> true
      expect(
        shouldNotify(
          reasons: ['r1'],
          previousReasons: ['r1'],
          lastNotifiedDate: const DateOnly(2026, 5, 31),
          today: today, // yesterday
        ),
        isFalse,
      );
      expect(
        shouldNotify(
          reasons: ['r1'],
          previousReasons: ['r1'],
          lastNotifiedDate: const DateOnly(2026, 5, 25),
          today: today, // 7 days ago
        ),
        isTrue,
      );
      expect(
        shouldNotify(
          reasons: ['r1', 'r2'],
          previousReasons: ['r1'],
          lastNotifiedDate: const DateOnly(2026, 5, 31),
          today: today, // reasons changed -> true
        ),
        isTrue,
      );
      expect(shouldNotify(reasons: const []), isFalse); // empty reasons -> false
    });

    test('Party lock & R621(g): Full party lock sequence on Borrower & Lender records + audit display IDs', () async {
      // R621(g): record_edit present, record_update absent
      expect(AuditAction.values.map((e) => e.name), contains('record_edit'));
      expect(AuditAction.values.map((e) => e.name), isNot(contains('record_update')));

      final b1 = await borrowerRepo.insertBorrowerWithSequence(name: 'B One');
      final b2 = await borrowerRepo.insertBorrowerWithSequence(name: 'B Two');
      final l1 = await lenderRepo.insertLenderWithSequence(
        lenderType: LenderType.individual,
        name: 'L One',
      );
      final l2 = await lenderRepo.insertLenderWithSequence(
        lenderType: LenderType.individual,
        name: 'L Two',
      );

      // 1. Borrower record with 0 payments -> party change succeeds + writes party display IDs
      var rec = await recordRepo.insertRecordWithSequence(
        RecordDraft(
          type: RecordType.borrower,
          borrowerId: b1.id,
          startDate: const DateOnly(2026, 1, 1),
          principalAmount: const Money(100000),
          interestRate: 200,
        ),
        const [],
      );
      rec = await recordRepo.updateRecord(
        rec.id,
        RecordDraft(
          type: RecordType.borrower,
          borrowerId: b2.id,
          startDate: const DateOnly(2026, 1, 1),
          principalAmount: const Money(100000),
          interestRate: 200,
        ),
        const [],
        loadedUpdatedAt: rec.updatedAt,
      );
      expect(rec.borrowerId, equals(b2.id));

      final audits1 = await auditRepo.watchForRecord(rec.id).first;
      final edit1 = audits1.firstWhere((a) => a.action == AuditAction.record_edit);
      final oldMap = jsonDecode(edit1.oldValue!) as Map<String, dynamic>;
      final newMap = jsonDecode(edit1.newValue!) as Map<String, dynamic>;
      expect(oldMap['borrowerDisplayId'], equals(b1.displayId));
      expect(newMap['borrowerDisplayId'], equals(b2.displayId));

      // 2. Add 1 payment -> party change throws PartyLockedException(recordId, 1), writes NO audit entry
      final pay = await recordRepo.addPayment(
        recordId: rec.id,
        amount: const Money(5000),
        date: const DateOnly(2026, 2, 1),
        loadedUpdatedAt: rec.updatedAt,
      );
      rec = (await recordRepo.getRecordById(rec.id))!;
      final auditCountBeforeLock = (await auditRepo.watchForRecord(rec.id).first).length;

      await expectLater(
        recordRepo.updateRecord(
          rec.id,
          RecordDraft(
            type: RecordType.borrower,
            borrowerId: b1.id,
            startDate: const DateOnly(2026, 1, 1),
            principalAmount: const Money(100000),
            interestRate: 200,
          ),
          const [],
          loadedUpdatedAt: rec.updatedAt,
        ),
        throwsA(isA<PartyLockedException>()
            .having((e) => e.recordId, 'recordId', rec.id)
            .having((e) => e.paymentCount, 'paymentCount', 1)),
      );
      expect((await auditRepo.watchForRecord(rec.id).first).length, equals(auditCountBeforeLock));

      // Draft keeping SAME party succeeds even with payments!
      rec = await recordRepo.updateRecord(
        rec.id,
        RecordDraft(
          type: RecordType.borrower,
          borrowerId: b2.id, // same party!
          startDate: const DateOnly(2026, 1, 1),
          principalAmount: const Money(120000),
          interestRate: 200,
        ),
        const [],
        loadedUpdatedAt: rec.updatedAt,
      );
      expect(rec.principalAmount, equals(const Money(120000)));

      // 3. Delete payment -> changing party succeeds again!
      await recordRepo.deletePayment(pay.paymentId, loadedUpdatedAt: rec.updatedAt);
      rec = (await recordRepo.getRecordById(rec.id))!;
      rec = await recordRepo.updateRecord(
        rec.id,
        RecordDraft(
          type: RecordType.borrower,
          borrowerId: b1.id,
          startDate: const DateOnly(2026, 1, 1),
          principalAmount: const Money(120000),
          interestRate: 200,
        ),
        const [],
        loadedUpdatedAt: rec.updatedAt,
      );
      expect(rec.borrowerId, equals(b1.id));

      // Changing to non-existent party rejected by foreign key (typed ForeignKeyViolationException), writes nothing!
      final auditCountBeforeFk = (await auditRepo.watchForRecord(rec.id).first).length;
      await expectLater(
        recordRepo.updateRecord(
          rec.id,
          const RecordDraft(
            type: RecordType.borrower,
            borrowerId: 'does-not-exist-uuid',
            startDate: DateOnly(2026, 1, 1),
            principalAmount: Money(120000),
            interestRate: 200,
          ),
          const [],
          loadedUpdatedAt: rec.updatedAt,
        ),
        throwsA(isA<ForeignKeyViolationException>()),
      );
      expect((await auditRepo.watchForRecord(rec.id).first).length, equals(auditCountBeforeFk));
      expect((await recordRepo.getRecordById(rec.id))!.borrowerId, equals(b1.id));

      // 4. Lender record behaves identically
      var lRec = await recordRepo.insertRecordWithSequence(
        RecordDraft(
          type: RecordType.lender,
          lenderId: l1.id,
          startDate: const DateOnly(2026, 1, 1),
          principalAmount: const Money(100000),
          interestRate: 150,
        ),
        const [],
      );
      lRec = await recordRepo.updateRecord(
        lRec.id,
        RecordDraft(
          type: RecordType.lender,
          lenderId: l2.id,
          startDate: const DateOnly(2026, 1, 1),
          principalAmount: const Money(100000),
          interestRate: 150,
        ),
        const [],
        loadedUpdatedAt: lRec.updatedAt,
      );
      expect(lRec.lenderId, equals(l2.id));

      await recordRepo.addPayment(
        recordId: lRec.id,
        amount: const Money(5000),
        date: const DateOnly(2026, 2, 1),
        loadedUpdatedAt: lRec.updatedAt,
      );
      lRec = (await recordRepo.getRecordById(lRec.id))!;
      await expectLater(
        recordRepo.updateRecord(
          lRec.id,
          RecordDraft(
            type: RecordType.lender,
            lenderId: l1.id,
            startDate: const DateOnly(2026, 1, 1),
            principalAmount: const Money(100000),
            interestRate: 150,
          ),
          const [],
          loadedUpdatedAt: lRec.updatedAt,
        ),
        throwsA(isA<PartyLockedException>()
            .having((e) => e.paymentCount, 'paymentCount', 1)),
      );
    });

    test('Item 4 (out-of-order replay), Items 5-7 (rates concurrency/queries) & Gate 7 (Overdue)', () async {
      // Item 4: Inserting an earlier backdated payment & deleting it reallocates later splits in-tx
      final b = await borrowerRepo.insertBorrowerWithSequence(name: 'Order Check');
      var rec = await recordRepo.insertRecordWithSequence(
        RecordDraft(
          type: RecordType.borrower,
          borrowerId: b.id,
          startDate: const DateOnly(2026, 1, 1),
          principalAmount: const Money(100000), // ₹1,000 at 2%/mo -> ₹20/mo
          interestRate: 200,
        ),
        const [],
      );
      // Pay ₹60 on Mar 1 (2 months = ₹40 int -> 40 int, 20 prin; rem principal ₹980)
      final pMar = await recordRepo.addPayment(
        recordId: rec.id,
        amount: const Money(6000),
        date: const DateOnly(2026, 3, 1),
        loadedUpdatedAt: rec.updatedAt,
      );
      expect(pMar.interestPaid, equals(const Money(4000)));
      expect(pMar.principalPaid, equals(const Money(2000)));

      // Insert earlier backdated payment of ₹220 on Feb 1 (1 mo = ₹20 int -> 20 int, 200 prin)
      // Simple interest at Mar 1 on ₹1,000 @ 2% (2 mo) = ₹40 total; ₹20 already paid -> Mar reallocates to ₹20 int, ₹40 prin!
      rec = (await recordRepo.getRecordById(rec.id))!;
      final pFeb = await recordRepo.addPayment(
        recordId: rec.id,
        amount: const Money(22000),
        date: const DateOnly(2026, 2, 1),
        loadedUpdatedAt: rec.updatedAt,
      );
      rec = (await recordRepo.getRecordById(rec.id))!;
      final febStored = rec.payments.firstWhere((p) => p.id == pFeb.id);
      final marAfter = rec.payments.firstWhere((p) => p.id == pMar.id);
      expect(febStored.interestPaid, equals(const Money(2000)));
      expect(febStored.principalPaid, equals(const Money(20000)));
      expect(marAfter.interestPaid, equals(const Money(2000)));
      expect(marAfter.principalPaid, equals(const Money(4000)));

      // Delete pFeb -> pMar reallocates back to ₹40 int, ₹20 prin in same transaction
      await recordRepo.deletePayment(pFeb.paymentId, loadedUpdatedAt: rec.updatedAt);
      rec = (await recordRepo.getRecordById(rec.id))!;
      expect(rec.payments.single.interestPaid, equals(const Money(4000)));
      expect(rec.payments.single.principalPaid, equals(const Money(2000)));

      // Item 5: Concurrent upsertRate never creates two rows for the same (category, effectiveDate)
      await Future.wait([
        for (int i = 1; i <= 8; i++)
          rateRepo.upsertRate(
            domain_risk.ItemRate(
              id: '',
              itemCategory: i.isEven ? 'Gold' : ' gold ',
              ratePerUnit: Money(600000 + i * 100),
              effectiveDate: const DateOnly(2026, 9, 10),
              updatedAt: 0,
            ),
          ),
      ]);
      final goldRows = await (db.select(db.itemRates)
            ..where((r) => r.itemCategory.lower().equals('gold')))
          .get();
      expect(goldRows.length, equals(1));

      // Item 6 & Item 7: getRateAsOf ignores future dates; getCurrentRatesOnce returns 1 latest row per category
      await rateRepo.upsertRate(
        const domain_risk.ItemRate(
          id: '',
          itemCategory: 'Gold',
          ratePerUnit: Money(650000),
          effectiveDate: DateOnly(2026, 9, 25), // future relative to Sept 20
          updatedAt: 0,
        ),
      );
      await rateRepo.upsertRate(
        const domain_risk.ItemRate(
          id: '',
          itemCategory: 'Silver',
          ratePerUnit: Money(8000),
          effectiveDate: DateOnly(2026, 9, 1),
          updatedAt: 0,
        ),
      );
      await rateRepo.upsertRate(
        const domain_risk.ItemRate(
          id: '',
          itemCategory: 'Silver',
          ratePerUnit: Money(8500),
          effectiveDate: DateOnly(2026, 9, 18),
          updatedAt: 0,
        ),
      );

      final goldAsOf20 = await rateRepo.getRateAsOf('Gold', const DateOnly(2026, 9, 20));
      expect(goldAsOf20!.effectiveDate, equals(const DateOnly(2026, 9, 10)));
      expect(await rateRepo.getRateAsOf('Gold', const DateOnly(2026, 9, 1)), isNull);
      expect(await rateRepo.getRateAsOf('Platinum', const DateOnly(2026, 9, 20)), isNull);

      final currentRates = await rateRepo.getCurrentRatesOnce();
      expect(currentRates.length, equals(2));
      expect(
        currentRates
            .firstWhere((r) => r.itemCategory.toLowerCase() == 'gold')
            .ratePerUnit,
        equals(const Money(650000)),
      );
      expect(
        currentRates.firstWhere((r) => r.itemCategory == 'Silver').ratePerUnit,
        equals(const Money(8500)),
      );

      // Gate 7: lastActivityDate, getOverdue, mergeOverdueRecords priority order
      expect(lastActivityDate(rec), equals(const DateOnly(2026, 3, 1)));
      final settledRec = await recordRepo.settleRecord(
        rec.id,
        settledDate: const DateOnly(2026, 4, 1),
        loadedUpdatedAt: rec.updatedAt,
      );
      final noPayActive = await recordRepo.insertRecordWithSequence(
        RecordDraft(
          type: RecordType.borrower,
          borrowerId: b.id,
          startDate: const DateOnly(2026, 8, 1),
          principalAmount: const Money(50000),
          interestRate: 200,
        ),
        const [],
      );
      expect(lastActivityDate(noPayActive), equals(const DateOnly(2026, 8, 1)));
      final activityOverdue = getOverdue([settledRec, noPayActive], const DateOnly(2026, 9, 20));
      expect(activityOverdue.length, equals(1));
      expect(activityOverdue.single.record.id, equals(noPayActive.id));
      expect(activityOverdue.single.daysWithoutActivity, equals(50));

      final merged = mergeOverdueRecords(
        activityOverdue,
        [
          OverdueRecord(
            record: noPayActive,
            reason: OverdueReason.collateralBreachedNow,
          ),
        ],
      );
      expect(merged.single.reason, equals(OverdueReason.collateralBreachedNow));
    });
  });
}
