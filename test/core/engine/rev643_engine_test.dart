import 'package:flutter_test/flutter_test.dart';
import 'package:money_lending/core/domain/advance.dart';
import 'package:money_lending/core/domain/caps.dart';
import 'package:money_lending/core/domain/data_check.dart';
import 'package:money_lending/core/domain/date_only.dart';
import 'package:money_lending/core/domain/enums.dart';
import 'package:money_lending/core/domain/ledger_item.dart';
import 'package:money_lending/core/domain/ledger_record.dart';
import 'package:money_lending/core/domain/overdue.dart';
import 'package:money_lending/core/domain/party.dart';
import 'package:money_lending/core/domain/payment.dart';
import 'package:money_lending/core/domain/period.dart';
import 'package:money_lending/core/domain/record_type.dart';
import 'package:money_lending/core/domain/retired_id.dart';
import 'package:money_lending/core/domain/risk.dart';
import 'package:money_lending/core/engine/ledger_engine.dart';

void main() {
  group('Rev 6.43 Engine — D100 ElapsedPeriod & RecordPeriod', () {
    test('Table 3.5: all 16 calendar (months, days) rows incl. month-end clamp', () {
      final rows = <({DateOnly s, DateOnly e, int m, int d})>[
        (s: const DateOnly(2026, 1, 1), e: const DateOnly(2026, 1, 1), m: 0, d: 0),
        (s: const DateOnly(2026, 5, 1), e: const DateOnly(2026, 4, 1), m: 0, d: 0),
        (s: const DateOnly(2026, 1, 31), e: const DateOnly(2026, 2, 27), m: 0, d: 27),
        (s: const DateOnly(2026, 1, 31), e: const DateOnly(2026, 2, 28), m: 1, d: 0),
        (s: const DateOnly(2024, 1, 31), e: const DateOnly(2024, 2, 29), m: 1, d: 0),
        (s: const DateOnly(2026, 1, 31), e: const DateOnly(2026, 3, 5), m: 1, d: 5),
        (s: const DateOnly(2026, 1, 1), e: const DateOnly(2026, 12, 18), m: 11, d: 17),
        (s: const DateOnly(2026, 7, 20), e: const DateOnly(2026, 9, 20), m: 2, d: 0),
        (s: const DateOnly(2026, 1, 20), e: const DateOnly(2026, 2, 5), m: 0, d: 16),
        (s: const DateOnly(2026, 2, 28), e: const DateOnly(2026, 3, 31), m: 1, d: 3),
        (s: const DateOnly(2026, 12, 15), e: const DateOnly(2027, 1, 1), m: 0, d: 17),
        (s: const DateOnly(2026, 1, 1), e: const DateOnly(2027, 1, 1), m: 12, d: 0),
        (s: const DateOnly(2026, 3, 31), e: const DateOnly(2026, 4, 30), m: 1, d: 0),
        (s: const DateOnly(2026, 3, 31), e: const DateOnly(2026, 5, 1), m: 1, d: 1),
        (s: const DateOnly(2025, 2, 28), e: const DateOnly(2026, 2, 28), m: 12, d: 0),
        (s: const DateOnly(2024, 2, 29), e: const DateOnly(2025, 2, 28), m: 12, d: 0),
      ];

      expect(rows.length, equals(16));
      for (final row in rows) {
        expect(
          getElapsedPeriod(row.s, row.e),
          equals(ElapsedPeriod(months: row.m, days: row.d)),
          reason: 'Mismatch for ${row.s.toIsoDateString()} -> ${row.e.toIsoDateString()}',
        );
      }
    });

    test('getRecordPeriod handles settled null, endDate clip, and half-month parity', () {
      const settledNoDate = LedgerRecord(
        id: 'r0',
        transactionId: 'TRAN012601',
        type: RecordType.borrower,
        borrowerId: 'b1',
        startDate: DateOnly(2026, 1, 1),
        principalAmount: Money(1000000),
        interestRate: 200,
        status: RecordStatus.settled,
        createdAt: 0,
        updatedAt: 0,
      );
      expect(getRecordPeriod(settledNoDate, const DateOnly(2026, 6, 1)), isNull);

      final rec = LedgerRecord(
        id: 'r1',
        transactionId: 'TRAN012602',
        type: RecordType.borrower,
        borrowerId: 'b1',
        startDate: const DateOnly(2026, 1, 1),
        endDate: const DateOnly(2026, 5, 1),
        principalAmount: const Money(1000000),
        interestRate: 200,
        status: RecordStatus.active,
        createdAt: 0,
        updatedAt: 0,
        advances: const [
          Advance(
            id: 'a2',
            recordId: 'r1',
            advanceId: 'ADV062602',
            amount: Money(100000),
            date: DateOnly(2026, 6, 1), // past endDate
            createdAt: 0,
          ),
          Advance(
            id: 'a1',
            recordId: 'r1',
            advanceId: 'ADV032601',
            amount: Money(200000),
            date: DateOnly(2026, 3, 1),
            createdAt: 0,
          ),
        ],
      );

      final rp = getRecordPeriod(rec, const DateOnly(2026, 8, 1))!;
      expect(rp.hasAdvances, isTrue);
      expect(rp.opening, equals(const ElapsedPeriod(months: 4, days: 0)));
      expect(
        rp.openingHalfMonths,
        equals(getHalfMonthsBetween(rec.startDate, const DateOnly(2026, 5, 1))),
      );
      expect(rp.advances.map((e) => e.advanceId).toList(), equals(['ADV032601', 'ADV062602']));
      expect(rp.advances[0].period, equals(const ElapsedPeriod(months: 2, days: 0)));
      expect(rp.advances[0].halfMonths, equals(4));
      expect(rp.advances[1].period, equals(ElapsedPeriod.zero));
      expect(rp.advances[1].halfMonths, equals(0));
    });
  });

  group('Rev 6.43 Engine — D92 / D94 / D98 Layered Advances', () {
    test('Advance vectors, top-up, and computeFinancialsSummary', () {
      const start = DateOnly(2025, 1, 1);
      final rec = LedgerRecord(
        id: 'rec-adv',
        transactionId: 'TRAN012501',
        type: RecordType.borrower,
        borrowerId: 'b1',
        startDate: start,
        principalAmount: const Money(1000000), // ₹10,000.00
        interestRate: 200, // 2%/mo
        status: RecordStatus.active,
        createdAt: 0,
        updatedAt: 0,
        advances: const [
          Advance(
            id: 'adv-1',
            recordId: 'rec-adv',
            advanceId: 'ADV042501',
            amount: Money(300000), // ₹3,000.00
            date: DateOnly(2025, 4, 1),
            createdAt: 0,
          ),
        ],
      );

      // On 2025-07-01: 6m on ₹10k = ₹1,200 + 3m on ₹3k = ₹180 -> ₹1,380 int, ₹14,380 total
      final sum6m = computeFinancialsSummary(rec, const DateOnly(2025, 7, 1));
      expect(sum6m.totalPrincipal, equals(const Money(1300000)));
      expect(sum6m.advancesTotal, equals(const Money(300000)));
      expect(sum6m.financials.totalInterest, equals(const Money(138000)));
      expect(sum6m.totalObligation, equals(const Money(1438000)));

      // Top-up with +18 months -> 24m on ₹10k (₹4,800) + 12m on ₹3k (₹720) = ₹5,520 / ₹18,520
      final sumLong = computeFinancialsSummary(
        rec.copyWith(
          advances: const [
            Advance(
              id: 'adv-1',
              recordId: 'rec-adv',
              advanceId: 'ADV012601',
              amount: Money(300000),
              date: DateOnly(2026, 1, 1),
              createdAt: 0,
            ),
          ],
        ),
        const DateOnly(2027, 1, 1),
      );
      expect(sumLong.financials.totalInterest, equals(const Money(552000)));
      expect(sumLong.totalObligation, equals(const Money(1852000)));
    });

    test('Pre-advance payment overpays principalAsOf by ₹200.00 and earliestSettleDate', () {
      final rec = LedgerRecord(
        id: 'rec-prepay',
        transactionId: 'TRAN012601',
        type: RecordType.borrower,
        borrowerId: 'b1',
        startDate: const DateOnly(2026, 1, 1),
        principalAmount: const Money(1000000), // ₹10,000
        interestRate: 200,
        status: RecordStatus.active,
        createdAt: 0,
        updatedAt: 0,
        advances: const [
          Advance(
            id: 'a1',
            recordId: 'rec-prepay',
            advanceId: 'ADV042601',
            amount: Money(500000), // ₹5,000 added AFTER payment date
            date: DateOnly(2026, 4, 1),
            createdAt: 0,
          ),
        ],
      );

      // On 2026-02-01 (before advance): principal=10,000 + interest=200 = 10,200.
      // Paying 10,400 overpays by 200.00.
      final check = checkPaymentInsert(
        record: rec,
        date: const DateOnly(2026, 2, 1),
        today: const DateOnly(2026, 5, 1),
        enteredAmount: const Money(1040000),
      );
      expect(check.check, equals(PaymentCheck.overpays));
      expect(check.excess, equals(const Money(20000)));

      expect(earliestSettleDate(rec), equals(const DateOnly(2026, 4, 1)));
    });

    test('checkAdvanceInsert exact order & D98 refundDependency on 1 April 2026', () {
      final base = LedgerRecord(
        id: 'rec-chk',
        transactionId: 'TRAN012601',
        type: RecordType.borrower,
        borrowerId: 'b1',
        startDate: const DateOnly(2026, 1, 1),
        endDate: const DateOnly(2026, 6, 1),
        principalAmount: const Money(1000000), // ₹10,000
        interestRate: 0,
        status: RecordStatus.active,
        createdAt: 0,
        updatedAt: 0,
        payments: const [
          Payment(
            id: 'p1',
            recordId: 'rec-chk',
            paymentId: 'PAY032601',
            amount: Money(1100000), // +₹11,000 (₹1,000 overpaid)
            date: DateOnly(2026, 3, 1),
            interestPaid: Money.zero,
            principalPaid: Money(1100000),
          ),
          Payment(
            id: 'p2',
            recordId: 'rec-chk',
            paymentId: 'PAY042601',
            amount: Money(-100000), // -₹1,000 refund on 1 April 2026
            date: DateOnly(2026, 4, 1),
            interestPaid: Money.zero,
            principalPaid: Money(-100000),
          ),
        ],
      );
      const today = DateOnly(2026, 5, 1);

      expect(
        checkAdvanceInsert(
          record: base,
          date: const DateOnly(2026, 2, 1),
          today: today,
          enteredAmount: Money.zero,
        ).check,
        equals(AdvanceCheck.notPositive),
      );
      expect(
        checkAdvanceInsert(
          record: base,
          date: const DateOnly(2026, 2, 1),
          today: today,
          enteredAmount: const Money(100),
          hasExtraDecimals: true,
        ).check,
        equals(AdvanceCheck.tooManyDecimals),
      );
      expect(
        checkAdvanceInsert(
          record: base,
          date: const DateOnly(2026, 2, 1),
          today: today,
          enteredAmount: const Money(LedgerCaps.maxAdvancePaise + 1),
        ).check,
        equals(AdvanceCheck.tooLarge),
      );
      final tooHighTotal = checkAdvanceInsert(
        record: base,
        date: const DateOnly(2026, 2, 1),
        today: today,
        enteredAmount: const Money(LedgerCaps.maxPrincipalPaise),
      );
      expect(tooHighTotal.check, equals(AdvanceCheck.principalTooLarge));
      expect(
        tooHighTotal.room,
        equals(const Money(LedgerCaps.maxPrincipalPaise - 1000000)),
      );
      expect(
        checkAdvanceInsert(
          record: base,
          date: const DateOnly(2025, 12, 31),
          today: today,
          enteredAmount: const Money(50000),
        ).check,
        equals(AdvanceCheck.beforeStart),
      );
      expect(
        checkAdvanceInsert(
          record: base,
          date: const DateOnly(2026, 5, 2),
          today: today,
          enteredAmount: const Money(50000),
        ).check,
        equals(AdvanceCheck.inFuture),
      );
      expect(
        checkAdvanceInsert(
          record: base,
          date: const DateOnly(2026, 6, 2),
          today: const DateOnly(2026, 7, 1),
          enteredAmount: const Money(50000),
        ).check,
        equals(AdvanceCheck.afterEnd),
      );

      // D98: advance of ₹500 on 2026-02-01 makes 2026-04-01 ₹1,000 refund invalid!
      final refDep = checkAdvanceInsert(
        record: base,
        date: const DateOnly(2026, 2, 1),
        today: today,
        enteredAmount: const Money(50000),
      );
      expect(refDep.check, equals(AdvanceCheck.refundDependency));
      expect(refDep.onDate, equals(const DateOnly(2026, 4, 1)));

      // Advance AFTER the refund (2026-04-15) passes cleanly!
      expect(
        checkAdvanceInsert(
          record: base,
          date: const DateOnly(2026, 4, 15),
          today: today,
          enteredAmount: const Money(50000),
        ).check,
        equals(AdvanceCheck.ok),
      );
    });

    test('D94 headroom helpers & D95 advance IDs', () {
      const rate = ItemRate(
        id: 'rt1',
        itemCategory: 'Gold',
        ratePerUnit: Money(700000), // ₹7,000/g
        effectiveDate: DateOnly(2026, 5, 1),
        updatedAt: 0,
      );
      final rec = LedgerRecord(
        id: 'r1',
        transactionId: 'TRAN012601',
        type: RecordType.borrower,
        borrowerId: 'b1',
        startDate: const DateOnly(2026, 5, 1),
        principalAmount: const Money(3000000), // ₹30,000
        interestRate: 0,
        status: RecordStatus.active,
        createdAt: 0,
        updatedAt: 0,
        items: const [
          LedgerItem(
            id: 'i1',
            recordId: 'r1',
            name: 'Chain',
            itemCategory: 'Gold',
            weightMg: 10000, // 10 g
            purityBp: 10000, // 100%
            rate: Money(600000),
            itemValue: Money(6000000),
            lendPercentageBp: 7500, // 75% -> 75% of 70k = ₹52,500
            lendableAmount: Money(4500000),
          ),
        ],
      );

      final hr = calculateLendableHeadroom(
        rec,
        const [rate],
        const DateOnly(2026, 5, 1),
      )!;
      expect(hr.lendableToday, equals(const Money(5250000)));
      expect(hr.owedToday, equals(const Money(3000000)));
      expect(hr.headroom, equals(const Money(2250000)));
      expect(overLendableBy(hr, const Money(2500000)), equals(const Money(250000)));
      expect(overLendableBy(hr, const Money(1000000)), equals(Money.zero));
      expect(
        overLendableForNewRecord(const Money(5000000), rec.items),
        equals(const Money(500000)),
      );
      expect(
        overLendableForAmounts(const Money(5000000), const [Money(4500000)]),
        equals(const Money(500000)),
      );

      expect(advanceIdPrefix(DateTime(2026, 9, 20)), equals('ADV0926'));
      expect(isValidDisplayId('ADV0926105', IdKind.advance), isTrue);
      expect(isValidDisplayId('ADV132601', IdKind.advance), isFalse);
      expect(parseNumericSequenceFromId('ADV0926105'), equals(105));
    });
  });

  group('Rev 6.43 Engine — D96, D99, D102, D103, D90 & D106', () {
    test('D96 summarizeLinkedLenders & linkedBorrowerLine', () {
      const bRec = LedgerRecord(
        id: 'bRec1',
        transactionId: 'TRAN012601',
        type: RecordType.borrower,
        borrowerId: 'b1',
        startDate: DateOnly(2026, 1, 1),
        principalAmount: Money(1000000),
        interestRate: 200,
        status: RecordStatus.active,
        createdAt: 0,
        updatedAt: 0,
      );
      const lenders = {
        'l1': Lender(
          id: 'l1',
          displayId: 'LEND25-26-01',
          lenderType: LenderType.individual,
          name: 'Lender One',
          createdAt: 0,
          updatedAt: 0,
        ),
      };
      final lActive = LedgerRecord(
        id: 'lRec1',
        transactionId: 'TRAN022601',
        txnSeq: 1,
        type: RecordType.lender,
        lenderId: 'l1',
        linkedRecordId: 'bRec1',
        startDate: const DateOnly(2026, 2, 1),
        principalAmount: const Money(500000),
        interestRate: 0,
        status: RecordStatus.active,
        createdAt: 0,
        updatedAt: 0,
        items: const [
          LedgerItem(
            id: 'li1',
            recordId: 'lRec1',
            name: 'Ring',
            itemCategory: 'Gold',
            weightMg: 5000,
            purityBp: 9160,
            rate: Money(600000),
            itemValue: Money(2748000),
            lendPercentageBp: 7500,
            lendableAmount: Money(2061000),
            sourceItemId: 'bi1',
          ),
        ],
      );
      const lSettled = LedgerRecord(
        id: 'lRec2',
        transactionId: 'TRAN012602',
        txnSeq: 2,
        type: RecordType.lender,
        lenderId: 'l1',
        linkedRecordId: 'bRec1',
        startDate: DateOnly(2026, 1, 10),
        settledDate: DateOnly(2026, 2, 10),
        principalAmount: Money(300000),
        interestRate: 0,
        status: RecordStatus.settled,
        createdAt: 0,
        updatedAt: 0,
        payments: [
          Payment(
            id: 'lp1',
            recordId: 'lRec2',
            paymentId: 'PAY022601',
            amount: Money(200000),
            date: DateOnly(2026, 2, 10),
            interestPaid: Money.zero,
            principalPaid: Money(200000),
          ),
        ],
      );

      final summary = summarizeLinkedLenders(
        borrowerRecord: bRec,
        lenderRecords: [lActive, lSettled],
        lendersById: lenders,
        today: const DateOnly(2026, 3, 1),
      );
      expect(summary.linkedCount, equals(2));
      expect(summary.openCount, equals(1));
      expect(summary.openDueToday, equals(const Money(500000)));
      expect(summary.rows.first.recordId, equals('lRec2')); // 2026-01-10 before 2026-02-01
      expect(summary.rows.first.writtenOff, equals(const Money(100000)));
      expect(summary.rows.last.pledgedItemCount, equals(1));

      final linkedInfo = linkedBorrowerLine(
        lenderRecord: lActive,
        borrowerRecord: bRec,
      );
      expect(linkedInfo?.transactionId, equals('TRAN012601'));
      expect(linkedInfo?.status, equals(RecordStatus.active));
    });

    test('D99 computeStaleRateInfo & D102 getPastEndDateOverdue + shortfall', () {
      const today = DateOnly(2026, 6, 10);
      final staleInfo = computeStaleRateInfo(
        const [
          ItemRate(
            id: 'r1',
            itemCategory: 'Gold',
            ratePerUnit: Money(700000),
            effectiveDate: DateOnly(2026, 6, 8),
            updatedAt: 0,
          ),
          ItemRate(
            id: 'r2',
            itemCategory: 'Silver',
            ratePerUnit: Money(8000),
            effectiveDate: DateOnly(2026, 6, 10),
            updatedAt: 0,
          ),
        ],
        today,
        defaultItemCategory: 'Gold',
      );
      expect(staleInfo.oldestStaleDate, equals(const DateOnly(2026, 6, 8)));
      expect(staleInfo.defaultCategoryIsStale, isTrue);

      const recPast = LedgerRecord(
        id: 'past1',
        transactionId: 'TRAN012601',
        type: RecordType.borrower,
        borrowerId: 'b1',
        startDate: DateOnly(2026, 1, 1),
        endDate: DateOnly(2026, 6, 1), // < today
        principalAmount: Money(1000000), // 10,000 + 1,000 int (5m @ 2%) = 11,000
        interestRate: 200,
        status: RecordStatus.active,
        createdAt: 0,
        updatedAt: 0,
        items: [
          LedgerItem(
            id: 'i1',
            recordId: 'past1',
            name: 'Coin',
            itemCategory: 'Gold',
            weightMg: 1000, // 1g * 100% * ₹7,000 = ₹7,000
            purityBp: 10000,
            rate: Money(700000),
            itemValue: Money(700000),
            lendPercentageBp: 7500,
            lendableAmount: Money(525000),
          ),
        ],
      );

      final pastEnd = getPastEndDateOverdue([recPast], today);
      expect(pastEnd.length, equals(1));
      expect(pastEnd.single.reason, equals(OverdueReason.pastEndDate));
      expect(pastEnd.single.totalDueToday, equals(const Money(1100000)));
      expect(pastEnd.single.interestOwedToday, equals(const Money(100000)));

      const rates = [
        ItemRate(
          id: 'r1',
          itemCategory: 'Gold',
          ratePerUnit: Money(700000),
          effectiveDate: today,
          updatedAt: 0,
        ),
      ];
      final col = computeCollateralOverdue([recPast], rates, today);
      final merged = mergeOverdueRecords(pastEnd, col, rates: rates);
      expect(merged.length, equals(1));
      expect(
        merged.single.reasons,
        equals([OverdueReason.collateralBreachedNow, OverdueReason.pastEndDate]),
      );
      expect(merged.single.shortfallToday, equals(const Money(400000))); // 11,000 - 7,000
      expect(overdueBannerCount([recPast], rates, today), equals(1));
    });

    test('D103 Monthly P&L vectors & sum-of-months == getProfitReport grand total', () {
      // (a) Borrower loan + Linked lender loan + (b) Settled with write-off + calculatedInterest
      const bActive = LedgerRecord(
        id: 'bA',
        transactionId: 'TRAN012601',
        type: RecordType.borrower,
        borrowerId: 'b1',
        startDate: DateOnly(2026, 1, 1),
        principalAmount: Money(1000000), // ₹10,000 @ 2%/mo -> ₹200/mo
        interestRate: 200,
        status: RecordStatus.active,
        createdAt: 0,
        updatedAt: 0,
        payments: [
          Payment(
            id: 'pA1',
            recordId: 'bA',
            paymentId: 'PAY022601',
            amount: Money(20000),
            date: DateOnly(2026, 2, 1),
            interestPaid: Money(20000),
            principalPaid: Money.zero,
          ),
        ],
      );
      const lActive = LedgerRecord(
        id: 'lA',
        transactionId: 'TRAN012602',
        type: RecordType.lender,
        lenderId: 'l1',
        linkedRecordId: 'bA',
        startDate: DateOnly(2026, 1, 1),
        principalAmount: Money(500000), // ₹5,000 @ 1%/mo -> ₹50/mo
        interestRate: 100,
        status: RecordStatus.active,
        createdAt: 0,
        updatedAt: 0,
      );
      const bSettledWo = LedgerRecord(
        id: 'bS',
        transactionId: 'TRAN012603',
        type: RecordType.borrower,
        borrowerId: 'b1',
        startDate: DateOnly(2026, 1, 1),
        settledDate: DateOnly(2026, 2, 1),
        principalAmount: Money(200000), // ₹2,000 @ 2%/mo -> ₹40 accrued, settled w/ override ₹30
        interestRate: 200,
        calculatedInterest: Money(3000),
        status: RecordStatus.settled,
        createdAt: 0,
        updatedAt: 0,
        payments: [
          Payment(
            id: 'pS1',
            recordId: 'bS',
            paymentId: 'PAY022602',
            amount: Money(190000), // ₹1,900 paid -> ₹30 int + ₹1,870 prin -> ₹130 write-off
            date: DateOnly(2026, 2, 1),
            interestPaid: Money(3000),
            principalPaid: Money(187000),
          ),
        ],
      );

      final records = [bActive, lActive, bSettledWo];
      const today = DateOnly(2026, 3, 1);

      // Jan 2026 (full month Jan 1 -> Jan 31):
      // bA=₹200 (0.5m+0.5m? Jan 1->Jan 31 is dayDiff 30 > 15 => 1.0m = ₹200),
      // lA=₹50, bS=₹40 -> earned ₹240, cost ₹50, margin ₹190
      final jan = getMonthlyProfit(records, 2026, 1, today);
      expect(jan.interestEarned, equals(const Money(24000)));
      expect(jan.interestCost, equals(const Money(5000)));
      expect(jan.profit, equals(const Money(19000)));
      expect(jan.isPartialMonth, isFalse);

      // Feb 2026: bA adds +₹200, lA adds +₹50, bS settles with calc=30 (true-up -10) and writeOff=130
      final feb = getMonthlyProfit(records, 2026, 2, today);
      expect(feb.writtenOff, equals(const Money(13000)));

      // Future month (Apr 2026) -> all zeros, isPartialMonth false
      final apr = getMonthlyProfit(records, 2026, 4, today);
      expect(apr.profit, equals(Money.zero));
      expect(apr.isPartialMonth, isFalse);

      // Partial current month (Mar 2026)
      final report = getMonthlyProfitReport(
        records: records,
        cashRows: const [],
        rates: const [],
        year: 2026,
        month: 3,
        today: today,
      );
      expect(report.selectedMonth.isPartialMonth, isTrue);
      expect(report.strip12Months.length, equals(12));
      expect(report.uncollectedInterestToday, isNotNull);

      // Property test: sum across months == getProfitReport grandTotal accruedProfit
      final sumProfitPaise = report.strip12Months.fold<int>(
        0,
        (acc, m) => acc + m.profit.paise,
      );
      final overall = getProfitReport(records, today);
      expect(Money(sumProfitPaise), equals(overall.grandTotals.accruedProfit));
    });

    test('D106 backupModeChosen guards & D90 checkLedger advance rules', () {
      expect(
        shouldRunAutomaticBackup(
          trigger: AutoBackupTrigger.launch,
          autoBackupEnabled: true,
          hasBackupFolder: true,
          hasAnyData: true,
          dataRevision: 2,
          backedUpRevision: 1,
          lastBackupUtcEpoch: null,
          currentUtcEpoch: 1000,
          backupModeChosen: false,
        ),
        isFalse,
      );
      expect(
        shouldShowBackupReminder(
          hasBackupFolder: true,
          lastBackupError: null,
          dataRevision: 1,
          backedUpRevision: 1,
          hasAnyData: false,
          lastBackupUtcEpoch: 1000,
          currentUtcEpoch: 2000,
          backupModeChosen: false,
        ),
        isTrue,
      );

      const b = Borrower(
        id: 'b1',
        displayId: 'CUST25-26-01',
        name: 'A',
        createdAt: 0,
        updatedAt: 0,
      );
      final badRec = LedgerRecord(
        id: 'r1',
        transactionId: 'TRAN012601',
        txnSeq: 1,
        type: RecordType.borrower,
        borrowerId: 'b1',
        startDate: const DateOnly(2026, 2, 1),
        endDate: const DateOnly(2026, 5, 1),
        principalAmount: const Money(100000),
        interestRate: 0,
        status: RecordStatus.active,
        createdAt: 0,
        updatedAt: 0,
        advances: const [
          Advance(
            id: 'a1',
            recordId: 'r1',
            advanceId: 'BAD-ADV',
            amount: Money.zero,
            date: DateOnly(2026, 1, 15), // before startDate
            createdAt: 0,
          ),
        ],
      );

      final issues = checkLedger(
        records: [badRec],
        borrowers: const [b],
        lenders: const [],
        today: const DateOnly(2026, 3, 1),
      );
      expect(
        issues.any((i) => i.kind == DataCheckIssueKind.invalidOrDuplicateId),
        isTrue,
      );
      expect(
        issues.any((i) => i.kind == DataCheckIssueKind.advanceInvalid),
        isTrue,
      );
    });
  });
}
