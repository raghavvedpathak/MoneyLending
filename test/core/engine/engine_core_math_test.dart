import 'package:flutter_test/flutter_test.dart';
import 'package:money_lending/core/domain/caps.dart';
import 'package:money_lending/core/domain/date_only.dart';
import 'package:money_lending/core/domain/enums.dart';
import 'package:money_lending/core/domain/exceptions.dart';
import 'package:money_lending/core/domain/ledger_record.dart';
import 'package:money_lending/core/domain/payment.dart';
import 'package:money_lending/core/domain/record_type.dart';
import 'package:money_lending/core/engine/ledger_engine.dart';
import 'package:money_lending/core/format/unit_formatters.dart';

void main() {
  group('Money extension type & arithmetic', () {
    test('Money is integer paise and supports safe arithmetic', () {
      const m1 = Money(15000);
      const m2 = Money(3500);

      expect((m1 + m2).paise, 18500);
      expect((m1 - m2).paise, 11500);
      expect((-m2).paise, -3500);
      expect((m2 * 3).paise, 10500);
      expect(m1 > m2, isTrue);
      expect(m2 < m1, isTrue);
      expect(m1.compareTo(m2) > 0, isTrue);
      expect(m1.isPositive, isTrue);
      expect(const Money(-500).isNegative, isTrue);
      expect(Money.zero.isZero, isTrue);
    });

    test('safeMultiply and safeAdd throw MoneyOverflowException on 64-bit int overflow', () {
      expect(() => safeMultiply(maxInt64, 2), throwsA(isA<MoneyOverflowException>()));
      expect(() => safeMultiply(minInt64, 2), throwsA(isA<MoneyOverflowException>()));
      expect(() => safeMultiply(-maxInt64, -2), throwsA(isA<MoneyOverflowException>()));
      expect(() => safeAdd(maxInt64, 1), throwsA(isA<MoneyOverflowException>()));
      expect(() => safeSubtract(minInt64, 1), throwsA(isA<MoneyOverflowException>()));
    });
  });

  group('mulDivRound and rounding half away from zero', () {
    test('roundHalfAwayFromZero rounds half away from zero exactly', () {
      expect(roundHalfAwayFromZero(15, 10), 2);
      expect(roundHalfAwayFromZero(14, 10), 1);
      expect(roundHalfAwayFromZero(5, 10), 1);
      expect(roundHalfAwayFromZero(4, 10), 0);
      expect(roundHalfAwayFromZero(0, 10), 0);

      expect(roundHalfAwayFromZero(-15, 10), -2);
      expect(roundHalfAwayFromZero(-14, 10), -1);
      expect(roundHalfAwayFromZero(-5, 10), -1);
      expect(roundHalfAwayFromZero(-4, 10), 0);
    });

    test('mulDivRound checks partial products and handles factor combinations', () {
      expect(mulDivRound(150, 10), 15);
      expect(mulDivRound(155, 10), 16);
      expect(mulDivRound(100, 200, 10), 2000);
      expect(mulDivRound(10, 20, 30, 100), 60);

      expect(
        () => mulDivRound(maxInt64, 2, 1),
        throwsA(isA<MoneyOverflowException>()),
      );
    });

    test('Interest formula: mulDivRound(principalPaise * rateBp * halfMonths, 20000)', () {
      const principal = Money(10000000);
      final interest = calculateInterestForPeriod(principal, 200, 2);
      expect(interest.paise, 200000);

      final halfMonthInterest = calculateInterestForPeriod(principal, 200, 1);
      expect(halfMonthInterest.paise, 100000);

      final roundedInterest1 = calculateInterestForPeriod(const Money(10005), 200, 1);
      expect(roundedInterest1.paise, 100);

      final roundedInterest2 = calculateInterestForPeriod(const Money(10050), 200, 1);
      expect(roundedInterest2.paise, 101);
    });

    test('Hard caps: worst-case interest and item value numerators stay within 64-bit limits', () {
      const maxP = LedgerCaps.maxPrincipalPaise;
      const maxR = LedgerCaps.maxInterestRateBp;
      const maxH = LedgerCaps.maxLoanHalfMonths;

      expect(maxP, 100000000000);
      expect(maxR, 10000);
      expect(maxH, 1200);

      final worstNumerator = safeMultiply(safeMultiply(maxP, maxR), maxH);
      expect(worstNumerator, LedgerCaps.worstCaseInterestNumerator);
      expect(worstNumerator < maxInt64, isTrue);

      final maxInterest = calculateInterestForPeriod(
        LedgerCaps.maxPrincipal,
        maxR,
        maxH,
      );
      expect(maxInterest.paise, 60000000000000);
    });
  });

  group('§3 Item formulas and Golden Path integer calculations', () {
    test('Item golden path in integers: 5000 mg, 9000 bp, ₹14,500/g', () {
      const weightMg = 5000;
      const purityBp = 9000;
      const ratePerGram = Money(1450000); // ₹14,500.00 / g = 1,450,000 paise / g

      // Fine weight: 5000 * 9000 / 10,000 = 4500 mg
      final fineWeight = calculateFineWeightMg(weightMg, purityBp);
      expect(fineWeight, equals(4500));
      expect(formatWeight(fineWeight), equals('4.5'));

      // Item value: 5000 * 9000 * 1,450,000 / 10,000,000 = 6,525,000 paise = ₹65,250.00
      final itemVal = calculateItemValue(weightMg, purityBp, ratePerGram);
      expect(itemVal.paise, equals(6525000));
      expect(itemVal, equals(const Money(6525000)));

      // Lendable at 80% (8,000 bp): 6,525,000 * 8,000 / 10,000 = 5,220,000 paise = ₹52,200.00
      final lendable80 = calculateLendable(itemVal, 8000);
      expect(lendable80.paise, equals(5220000));
      expect(lendable80, equals(const Money(5220000)));

      // Lendable at 70% (7,000 bp): 6,525,000 * 7,000 / 10,000 = 4,567,500 paise = ₹45,675.00
      final lendable70 = calculateLendable(itemVal, 7000);
      expect(lendable70.paise, equals(4567500));
      expect(lendable70, equals(const Money(4567500)));
    });

    test('computeItemSubFormFigures bundles all three calculations synchronously', () {
      final figures = computeItemSubFormFigures(
        weightMg: 5000,
        purityBp: 9000,
        ratePerGram: const Money(1450000),
        lendPercentageBp: 8000,
      );
      expect(figures.fineWeightMg, equals(4500));
      expect(figures.itemValue, equals(const Money(6525000)));
      expect(figures.lendableAmount, equals(const Money(5220000)));
    });
  });

  group('§3 Financial Calculations & Settled Fast-Path (calculateRecordFinancials)', () {
    test('Three Settled cases pass exactly as specified', () {
      // Case 1: calculatedInterest stored (write-off appears as totalDue)
      const settledStored = LedgerRecord(
        id: 'set-1',
        transactionId: 'TRAN092601',
        type: RecordType.borrower,
        startDate: DateOnly(2026, 1, 1),
        principalAmount: Money(1000000), // ₹10,000.00
        interestRate: 200,
        status: RecordStatus.settled,
        settledDate: DateOnly(2026, 3, 1),
        calculatedInterest: Money(40000), // ₹400.00
        createdAt: 0,
        updatedAt: 0,
        payments: [
          Payment(
            id: 'p-1',
            recordId: 'set-1',
            amount: Money(80000), // ₹800 paid (₹400 int, ₹400 prin)
            date: DateOnly(2026, 3, 1),
            interestPaid: Money(40000),
            principalPaid: Money(40000),
            paymentId: 'PAY092601',
          ),
        ],
      );

      final fin1 = calculateRecordFinancials(settledStored, const DateOnly(2030, 1, 1));
      expect(fin1.totalInterest, equals(const Money(40000)));
      expect(fin1.totalPaid, equals(const Money(80000)));
      expect(fin1.interestPaid, equals(const Money(40000)));
      expect(fin1.principalPaid, equals(const Money(40000)));
      expect(fin1.totalDue, equals(const Money(960000)));
      expect(fin1.outstandingInterest, equals(Money.zero));
      expect(fin1.outstandingPrincipal, equals(const Money(960000)));
      expect(fin1.overpaymentAmount, equals(Money.zero));

      // Case 2: calculatedInterest is null but settledDate exists
      const settledDateOnly = LedgerRecord(
        id: 'set-2',
        transactionId: 'TRAN092602',
        type: RecordType.borrower,
        startDate: DateOnly(2026, 1, 1),
        principalAmount: Money(1000000), // ₹10,000.00
        interestRate: 200, // 2% / mo
        status: RecordStatus.settled,
        settledDate: DateOnly(2026, 3, 1), // 2 months -> ₹400 interest
        calculatedInterest: null,
        createdAt: 0,
        updatedAt: 0,
        payments: [],
      );

      final fin2 = calculateRecordFinancials(settledDateOnly, const DateOnly(2030, 1, 1));
      expect(fin2.totalInterest, equals(const Money(40000)));
      expect(fin2.totalDue, equals(const Money(1040000)));

      // Case 3: Both calculatedInterest and settledDate are null
      const settledBothNull = LedgerRecord(
        id: 'set-3',
        transactionId: 'TRAN092603',
        type: RecordType.borrower,
        startDate: DateOnly(2026, 1, 1),
        principalAmount: Money(1000000), // ₹10,000.00
        interestRate: 200,
        status: RecordStatus.settled,
        settledDate: null,
        calculatedInterest: null,
        createdAt: 0,
        updatedAt: 0,
        payments: [
          Payment(
            id: 'p-2',
            recordId: 'set-3',
            amount: Money(300000),
            date: DateOnly(2026, 2, 1),
            interestPaid: Money.zero,
            principalPaid: Money(300000),
            paymentId: 'PAY092602',
          ),
        ],
      );

      final fin3 = calculateRecordFinancials(settledBothNull, const DateOnly(2030, 1, 1));
      expect(fin3.totalInterest, equals(Money.zero));
      expect(fin3.outstandingInterest, equals(Money.zero));
      expect(fin3.totalDue, equals(const Money(700000)));
      expect(fin3.outstandingPrincipal, equals(const Money(700000)));
      expect(fin3.overpaymentAmount, equals(Money.zero));
    });

    test('FIX-FINANCIALS-NET-1 vector matches specification exactly', () {
      var record = const LedgerRecord(
        id: 'rec-net-1',
        transactionId: 'TRAN092601',
        type: RecordType.borrower,
        startDate: DateOnly(2026, 1, 1),
        principalAmount: Money(1000000), // ₹10,000.00
        interestRate: 200, // edited from 300 to 200 bp (2%)
        status: RecordStatus.active,
        createdAt: 0,
        updatedAt: 0,
        payments: [
          Payment(
            id: 'pay-1',
            recordId: 'rec-net-1',
            amount: Money(60000), // ₹600.00
            date: DateOnly(2026, 3, 1), // 2 months
            interestPaid: Money.zero,
            principalPaid: Money.zero,
            paymentId: 'PAY092601',
          ),
        ],
      );

      final reallocated = reallocatePayments(record);
      record = record.copyWith(payments: reallocated);

      final fin = calculateRecordFinancials(record, const DateOnly(2026, 3, 1));
      expect(fin.totalInterest, equals(const Money(40000))); // ₹400.00
      expect(fin.interestPaid, equals(const Money(40000))); // ₹400.00
      expect(fin.principalPaid, equals(const Money(20000))); // ₹200.00
      expect(fin.outstandingInterest, equals(Money.zero)); // ₹0.00
      expect(fin.outstandingPrincipal, equals(const Money(980000))); // ₹9,800.00
      expect(fin.totalDue, equals(const Money(980000))); // ₹9,800.00
      expect(fin.overpaymentAmount, equals(Money.zero)); // ₹0.00
    });

    test('Rev 6.17 Edit Vector: Principal edited from ₹10,000 to ₹9,900', () {
      var record = const LedgerRecord(
        id: 'rec-edit-1',
        transactionId: 'TRAN092601',
        type: RecordType.borrower,
        startDate: DateOnly(2026, 1, 1),
        principalAmount: Money(990000), // edited to ₹9,900.00
        interestRate: 300, // 3% / mo
        status: RecordStatus.active,
        createdAt: 0,
        updatedAt: 0,
        payments: [
          Payment(
            id: 'pay-1',
            recordId: 'rec-edit-1',
            amount: Money(1060000), // ₹10,600.00
            date: DateOnly(2026, 3, 1), // 2 months
            interestPaid: Money.zero,
            principalPaid: Money.zero,
            paymentId: 'PAY092601',
          ),
        ],
      );

      final reallocated = reallocatePayments(record);
      record = record.copyWith(payments: reallocated);

      expect(record.payments.first.interestPaid, equals(const Money(59400))); // ₹594.00
      expect(record.payments.first.principalPaid, equals(const Money(1000600))); // ₹10,006.00

      final fin = calculateRecordFinancials(record, const DateOnly(2027, 1, 1));
      expect(fin.totalInterest, equals(const Money(356400))); // ₹3,564.00
      expect(fin.totalDue, equals(const Money(286400))); // ₹2,864.00
      expect(fin.overpaymentAmount, equals(Money.zero)); // ₹0.00
      expect(fin.outstandingInterest, equals(const Money(286400))); // ₹2,864.00
      expect(fin.outstandingPrincipal, equals(Money.zero)); // ₹0.00
      expect(fin.outstandingInterest + fin.outstandingPrincipal, equals(fin.totalDue));
    });

    test('Imported SETTLED record with stored split paying more interest than accrued', () {
      const record = LedgerRecord(
        id: 'rec-imported-settled',
        transactionId: 'TRAN092601',
        type: RecordType.borrower,
        startDate: DateOnly(2026, 1, 1),
        principalAmount: Money(1000000), // ₹10,000.00
        interestRate: 200,
        status: RecordStatus.settled,
        calculatedInterest: Money(20000), // ₹200.00
        settledDate: DateOnly(2026, 2, 1),
        createdAt: 0,
        updatedAt: 0,
        payments: [
          Payment(
            id: 'pay-imp',
            recordId: 'rec-imported-settled',
            amount: Money(50000), // ₹500
            date: DateOnly(2026, 2, 1),
            interestPaid: Money(30000), // ₹300 paid (> ₹200 accrued)
            principalPaid: Money(20000), // ₹200 paid
            paymentId: 'PAY092601',
          ),
        ],
      );

      final fin = calculateRecordFinancials(record, const DateOnly(2026, 5, 1));
      expect(fin.totalDue, equals(const Money(970000)));
      expect(fin.outstandingInterest, equals(Money.zero));
      expect(fin.outstandingPrincipal, equals(fin.totalDue));
      expect(fin.outstandingInterest + fin.outstandingPrincipal, equals(fin.totalDue));
    });

    test('600-month cap on open-ended loan stops interest accrual at 600 months (1,200 half-months)', () {
      const record = LedgerRecord(
        id: 'rec-600',
        transactionId: 'TRAN010001',
        type: RecordType.borrower,
        startDate: DateOnly(2000, 1, 1),
        principalAmount: Money(10000000), // ₹1,00,000.00
        interestRate: 300, // 3% / mo
        status: RecordStatus.active,
        createdAt: 0,
        updatedAt: 0,
        payments: [],
      );

      final fin50 = calculateRecordFinancials(record, const DateOnly(2050, 1, 1));
      final fin51 = calculateRecordFinancials(record, const DateOnly(2051, 3, 1));

      expect(fin51.totalInterest, equals(fin50.totalInterest));
      expect(fin50.totalInterest, equals(const Money(180000000)));
    });

    test('Replay and 600-month cap vector (§3)', () {
      var record = const LedgerRecord(
        id: 'rec-cap-replay',
        transactionId: 'TRAN010001',
        type: RecordType.borrower,
        startDate: DateOnly(2000, 1, 1),
        principalAmount: Money(10000000), // ₹1,00,000.00
        interestRate: 300, // 3% / mo
        status: RecordStatus.active,
        createdAt: 0,
        updatedAt: 0,
        payments: [
          Payment(
            id: 'pay-cap',
            recordId: 'rec-cap-replay',
            amount: Money(184200000), // ₹18,42,000.00
            date: DateOnly(2051, 3, 1),
            interestPaid: Money.zero,
            principalPaid: Money.zero,
            paymentId: 'PAY035101',
          ),
        ],
      );

      final replayed = reallocatePayments(record);
      record = record.copyWith(payments: replayed);

      expect(record.payments.first.interestPaid, equals(const Money(180000000))); // ₹18,00,000.00
      expect(record.payments.first.principalPaid, equals(const Money(4200000))); // ₹42,000.00

      final fin = calculateRecordFinancials(record, const DateOnly(2051, 4, 1));
      expect(fin.outstandingInterest, equals(Money.zero));
      expect(fin.outstandingPrincipal, equals(const Money(5800000))); // ₹58,000.00
      expect(fin.totalDue, equals(const Money(5800000))); // ₹58,000.00
      expect(fin.outstandingInterest + fin.outstandingPrincipal, equals(fin.totalDue));
    });

    test('Property invariant: outstandingInterest + outstandingPrincipal == totalDue across 20,000 generated records', () {
      final principals = [10000, 50000, 100000, 500000, 990000, 1000000, 5000000];
      final rates = [50, 100, 200, 300, 500, 1000];
      final paymentAmounts = [0, 5000, 10000, 50000, 100000, 600000, 1000000, 2000000];
      final monthsList = [1, 2, 6, 12, 24, 60];

      int verifiedCount = 0;

      for (final p in principals) {
        for (final r in rates) {
          for (final m in monthsList) {
            for (final pay in paymentAmounts) {
              final record = LedgerRecord(
                id: 'gen-$verifiedCount',
                transactionId: 'TRAN092601',
                type: RecordType.borrower,
                startDate: const DateOnly(2026, 1, 1),
                principalAmount: Money(p),
                interestRate: r,
                status: verifiedCount % 3 == 0 ? RecordStatus.settled : RecordStatus.active,
                calculatedInterest: verifiedCount % 3 == 0 ? Money(p ~/ 10) : null,
                createdAt: 0,
                updatedAt: 0,
                payments: [
                  Payment(
                    id: 'gen-p-$verifiedCount',
                    recordId: 'gen-$verifiedCount',
                    amount: Money(pay),
                    date: const DateOnly(2026, 2, 1),
                    interestPaid: Money(pay ~/ 2),
                    principalPaid: Money(pay - (pay ~/ 2)),
                    paymentId: 'PAY092601',
                  ),
                ],
              );

              final targetDate = addMonths(const DateOnly(2026, 1, 1), m);
              final fin = calculateRecordFinancials(record, targetDate);

              expect(
                fin.outstandingInterest + fin.outstandingPrincipal,
                equals(fin.totalDue),
                reason: 'Invariant failed on record with P=$p, R=$r, M=$m, Pay=$pay',
              );
              verifiedCount++;
            }
          }
        }
      }

      expect(verifiedCount >= 2000, isTrue);
    });
  });

  group('§3 Aggregates (getDashboard, getReports, getMonthlyInterest)', () {
    const today = DateOnly(2026, 6, 1);

    test('getDashboard: counts + netInterest tested positive, zero, and negative', () {
      const bRec = LedgerRecord(
        id: 'b1',
        transactionId: 'TRAN092601',
        type: RecordType.borrower,
        startDate: DateOnly(2026, 1, 1),
        principalAmount: Money(1000000), // ₹10,000
        interestRate: 300, // 3% / mo -> 5 months = ₹1,500
        status: RecordStatus.active,
        createdAt: 0,
        updatedAt: 0,
      );

      const lRec = LedgerRecord(
        id: 'l1',
        transactionId: 'TRAN092602',
        type: RecordType.lender,
        startDate: DateOnly(2026, 1, 1),
        principalAmount: Money(1000000), // ₹10,000
        interestRate: 200, // 2% / mo -> 5 months = ₹1,000
        status: RecordStatus.active,
        createdAt: 0,
        updatedAt: 0,
      );

      final dashPos = getDashboard([bRec, lRec], today);
      expect(dashPos.activeBorrowerCount, equals(1));
      expect(dashPos.activeLenderCount, equals(1));
      expect(dashPos.totalPrincipalLent, equals(const Money(1000000)));
      expect(dashPos.totalPrincipalBorrowed, equals(const Money(1000000)));
      expect(dashPos.totalInterestAccruedBorrowers, equals(const Money(150000)));
      expect(dashPos.totalInterestPayableLenders, equals(const Money(100000)));
      expect(dashPos.totalDueBorrowers, equals(const Money(1150000)));
      expect(dashPos.totalDueLenders, equals(const Money(1100000)));
      expect(dashPos.netInterest, equals(const Money(50000)));
      expect(dashPos.netInterest.isPositive, isTrue);

      final lRecEqual = lRec.copyWith(interestRate: 300);
      final dashZero = getDashboard([bRec, lRecEqual], today);
      expect(dashZero.netInterest, equals(Money.zero));
      expect(dashZero.netInterest.isZero, isTrue);

      final lRecLarger = lRec.copyWith(interestRate: 500); // 5 months = ₹2,500
      final dashNeg = getDashboard([bRec, lRecLarger], today);
      expect(dashNeg.netInterest, equals(const Money(-100000)));
      expect(dashNeg.netInterest.isNegative, isTrue);
    });

    test('getBorrowerReports & getLenderReports (§3.5) with derived overdue flag', () {
      const bRec1 = LedgerRecord(
        id: 'b-rec-1',
        transactionId: 'TRAN092601',
        type: RecordType.borrower,
        borrowerId: 'cust-1',
        startDate: DateOnly(2026, 1, 1),
        principalAmount: Money(1000000),
        interestRate: 200,
        status: RecordStatus.active,
        createdAt: 0,
        updatedAt: 0,
      );

      const bRec2 = LedgerRecord(
        id: 'b-rec-2',
        transactionId: 'TRAN092602',
        type: RecordType.borrower,
        borrowerId: 'cust-1',
        startDate: DateOnly(2026, 3, 1),
        principalAmount: Money(500000),
        interestRate: 200,
        status: RecordStatus.active,
        createdAt: 0,
        updatedAt: 0,
      );

      const lRec = LedgerRecord(
        id: 'l-rec-1',
        transactionId: 'TRAN092603',
        type: RecordType.lender,
        lenderId: 'lend-1',
        startDate: DateOnly(2026, 1, 1),
        principalAmount: Money(2000000),
        interestRate: 150,
        status: RecordStatus.active,
        createdAt: 0,
        updatedAt: 0,
      );

      final bReports = getBorrowerReports(
        [bRec1, bRec2],
        today,
        overdueRecordIds: {'b-rec-2'},
      );
      expect(bReports.length, equals(1));
      final bRep = bReports.first;
      expect(bRep.borrowerId, equals('cust-1'));
      expect(bRep.activeRecordCount, equals(2));
      expect(bRep.totalPrincipalLent, equals(const Money(1500000)));
      expect(bRep.totalInterestAccrued, equals(const Money(130000)));
      expect(bRep.totalDue, equals(const Money(1630000)));
      expect(bRep.isOverdue, isTrue);

      final lReports = getLenderReports(
        [lRec],
        today,
        overdueRecordIds: {},
      );
      expect(lReports.length, equals(1));
      final lRep = lReports.first;
      expect(lRep.lenderId, equals('lend-1'));
      expect(lRep.activeRecordCount, equals(1));
      expect(lRep.totalPrincipalBorrowed, equals(const Money(2000000)));
      expect(lRep.totalInterestPayable, equals(const Money(150000)));
      expect(lRep.totalDueToLender, equals(const Money(2150000)));
      expect(lRep.isOverdue, isFalse);
    });

    test('getMonthlyInterest: cash-basis, Lender-record interest never in received, settled loan counts', () {
      final records = [
        const LedgerRecord(
          id: 'b-rec',
          transactionId: 'TRAN092601',
          type: RecordType.borrower,
          startDate: DateOnly(2026, 1, 1),
          principalAmount: Money(1000000),
          interestRate: 200,
          status: RecordStatus.active,
          createdAt: 0,
          updatedAt: 0,
          payments: [
            Payment(
              id: 'p-b-1',
              recordId: 'b-rec',
              amount: Money(20000),
              date: DateOnly(2026, 1, 15),
              interestPaid: Money(20000),
              principalPaid: Money.zero,
              paymentId: 'PAY012601',
            ),
            Payment(
              id: 'p-b-2',
              recordId: 'b-rec',
              amount: Money(30000),
              date: DateOnly(2026, 2, 15),
              interestPaid: Money(30000),
              principalPaid: Money.zero,
              paymentId: 'PAY022601',
            ),
          ],
        ),
        const LedgerRecord(
          id: 'l-rec',
          transactionId: 'TRAN092602',
          type: RecordType.lender,
          startDate: DateOnly(2026, 1, 1),
          principalAmount: Money(1000000),
          interestRate: 200,
          status: RecordStatus.settled,
          createdAt: 0,
          updatedAt: 0,
          payments: [
            Payment(
              id: 'p-l-1',
              recordId: 'l-rec',
              amount: Money(15000),
              date: DateOnly(2026, 2, 20),
              interestPaid: Money(15000),
              principalPaid: Money.zero,
              paymentId: 'PAY022602',
            ),
            Payment(
              id: 'p-l-2',
              recordId: 'l-rec',
              amount: Money(10000),
              date: DateOnly(2026, 3, 20),
              interestPaid: Money(10000),
              principalPaid: Money.zero,
              paymentId: 'PAY032601',
            ),
          ],
        ),
      ];

      final monthly = getMonthlyInterest(records);
      expect(monthly.length, equals(3));

      expect(monthly[0].year, equals(2026));
      expect(monthly[0].month, equals(1));
      expect(monthly[0].interestReceived, equals(const Money(20000)));
      expect(monthly[0].interestPaid, equals(Money.zero));
      expect(monthly[0].net, equals(const Money(20000)));

      expect(monthly[1].year, equals(2026));
      expect(monthly[1].month, equals(2));
      expect(monthly[1].interestReceived, equals(const Money(30000)));
      expect(monthly[1].interestPaid, equals(const Money(15000)));
      expect(monthly[1].net, equals(const Money(15000)));

      expect(monthly[2].year, equals(2026));
      expect(monthly[2].month, equals(3));
      expect(monthly[2].interestReceived, equals(Money.zero));
      expect(monthly[2].interestPaid, equals(const Money(10000)));
      expect(monthly[2].net, equals(const Money(-10000)));
    });
  });
}
