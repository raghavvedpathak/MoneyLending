import 'package:flutter_test/flutter_test.dart';
import 'package:money_lending/core/domain/date_only.dart';
import 'package:money_lending/core/domain/enums.dart';
import 'package:money_lending/core/domain/ledger_record.dart';
import 'package:money_lending/core/domain/payment.dart';
import 'package:money_lending/core/domain/record_type.dart';
import 'package:money_lending/core/engine/ledger_engine.dart';

void main() {
  group('§3 Aggregates (getDashboard, getReports, getMonthlyInterest)', () {
    final today = const DateOnly(2026, 6, 1);

    test('getDashboard: counts + netInterest tested positive, zero, and negative', () {
      // 1. Positive netInterest: Borrower accrued interest > Lender payable interest
      final bRec = LedgerRecord(
        id: 'b1',
        transactionId: 'TRAN092601',
        type: RecordType.borrower,
        startDate: const DateOnly(2026, 1, 1),
        principalAmount: const Money(1000000), // ₹10,000
        interestRate: 300, // 3% / mo -> 5 months = ₹1,500
        status: RecordStatus.active,
        createdAt: 0,
        updatedAt: 0,
      );

      final lRec = LedgerRecord(
        id: 'l1',
        transactionId: 'TRAN092602',
        type: RecordType.lender,
        startDate: const DateOnly(2026, 1, 1),
        principalAmount: const Money(1000000), // ₹10,000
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
      expect(dashPos.totalInterestAccruedBorrowers, equals(const Money(150000))); // 5 mo * 3% on ₹10k = ₹1,500
      expect(dashPos.totalInterestPayableLenders, equals(const Money(100000))); // 5 mo * 2% on ₹10k = ₹1,000
      expect(dashPos.totalDueBorrowers, equals(const Money(1150000))); // ₹11,500
      expect(dashPos.totalDueLenders, equals(const Money(1100000))); // ₹11,000
      // netInterest = 1500 - 1000 = ₹500 (50,000 paise) > 0
      expect(dashPos.netInterest, equals(const Money(50000)));
      expect(dashPos.netInterest.isPositive, isTrue);

      // 2. Zero netInterest: equal accrued interest
      final lRecEqual = lRec.copyWith(interestRate: 300);
      final dashZero = getDashboard([bRec, lRecEqual], today);
      expect(dashZero.netInterest, equals(Money.zero));
      expect(dashZero.netInterest.isZero, isTrue);

      // 3. Negative netInterest: Lender payable interest > Borrower accrued interest
      final lRecLarger = lRec.copyWith(interestRate: 500); // 5 months = ₹2,500
      final dashNeg = getDashboard([bRec, lRecLarger], today);
      // netInterest = 1500 - 2500 = -₹1,000 (-100,000 paise) < 0
      expect(dashNeg.netInterest, equals(const Money(-100000)));
      expect(dashNeg.netInterest.isNegative, isTrue);
    });

    test('getBorrowerReports & getLenderReports (§3.5) with derived overdue flag', () {
      final bRec1 = LedgerRecord(
        id: 'b-rec-1',
        transactionId: 'TRAN092601',
        type: RecordType.borrower,
        borrowerId: 'cust-1',
        startDate: const DateOnly(2026, 1, 1),
        principalAmount: const Money(1000000), // ₹10,000
        interestRate: 200, // 2% / mo -> 5 mo = ₹1,000
        status: RecordStatus.active,
        createdAt: 0,
        updatedAt: 0,
      );

      final bRec2 = LedgerRecord(
        id: 'b-rec-2',
        transactionId: 'TRAN092602',
        type: RecordType.borrower,
        borrowerId: 'cust-1',
        startDate: const DateOnly(2026, 3, 1),
        principalAmount: const Money(500000), // ₹5,000
        interestRate: 200, // 2% / mo -> 3 mo = ₹300
        status: RecordStatus.active,
        createdAt: 0,
        updatedAt: 0,
      );

      final lRec = LedgerRecord(
        id: 'l-rec-1',
        transactionId: 'TRAN092603',
        type: RecordType.lender,
        lenderId: 'lend-1',
        startDate: const DateOnly(2026, 1, 1),
        principalAmount: const Money(2000000), // ₹20,000
        interestRate: 150, // 1.5% / mo -> 5 mo = ₹1,500
        status: RecordStatus.active,
        createdAt: 0,
        updatedAt: 0,
      );

      // Borrower reports with b-rec-2 flagged as overdue in the overdue list
      final bReports = getBorrowerReports(
        [bRec1, bRec2],
        today,
        overdueRecordIds: {'b-rec-2'},
      );
      expect(bReports.length, equals(1));
      final bRep = bReports.first;
      expect(bRep.borrowerId, equals('cust-1'));
      expect(bRep.activeRecordCount, equals(2));
      expect(bRep.totalPrincipalLent, equals(const Money(1500000))); // ₹15,000
      expect(bRep.totalInterestAccrued, equals(const Money(130000))); // ₹1,300
      expect(bRep.totalDue, equals(const Money(1630000))); // ₹16,300
      expect(bRep.isOverdue, isTrue); // Derived from overdue list, never stored

      // Lender reports without overdue
      final lReports = getLenderReports(
        [lRec],
        today,
        overdueRecordIds: {},
      );
      expect(lReports.length, equals(1));
      final lRep = lReports.first;
      expect(lRep.lenderId, equals('lend-1'));
      expect(lRep.activeRecordCount, equals(1));
      expect(lRep.totalPrincipalBorrowed, equals(const Money(2000000))); // ₹20,000
      expect(lRep.totalInterestPayable, equals(const Money(150000))); // ₹1,500
      expect(lRep.totalDueToLender, equals(const Money(2150000))); // ₹21,500
      expect(lRep.isOverdue, isFalse);
    });

    test('getMonthlyInterest: cash-basis, Lender-record interest never in received, settled loan counts', () {
      final records = [
        // Borrower record (active) with payments in Jan and Feb 2026
        LedgerRecord(
          id: 'b-rec',
          transactionId: 'TRAN092601',
          type: RecordType.borrower,
          startDate: const DateOnly(2026, 1, 1),
          principalAmount: const Money(1000000),
          interestRate: 200,
          status: RecordStatus.active,
          createdAt: 0,
          updatedAt: 0,
          payments: [
            const Payment(
              id: 'p-b-1',
              recordId: 'b-rec',
              amount: Money(20000), // ₹200 int in Jan 2026
              date: DateOnly(2026, 1, 15),
              interestPaid: Money(20000),
              principalPaid: Money.zero,
              paymentId: 'PAY012601',
            ),
            const Payment(
              id: 'p-b-2',
              recordId: 'b-rec',
              amount: Money(30000), // ₹300 int in Feb 2026
              date: DateOnly(2026, 2, 15),
              interestPaid: Money(30000),
              principalPaid: Money.zero,
              paymentId: 'PAY022601',
            ),
          ],
        ),
        // Lender record (settled!) with payment in Feb and March 2026
        LedgerRecord(
          id: 'l-rec',
          transactionId: 'TRAN092602',
          type: RecordType.lender,
          startDate: const DateOnly(2026, 1, 1),
          principalAmount: const Money(1000000),
          interestRate: 200,
          status: RecordStatus.settled,
          createdAt: 0,
          updatedAt: 0,
          payments: [
            const Payment(
              id: 'p-l-1',
              recordId: 'l-rec',
              amount: Money(15000), // ₹150 int paid in Feb 2026
              date: DateOnly(2026, 2, 20),
              interestPaid: Money(15000),
              principalPaid: Money.zero,
              paymentId: 'PAY022602',
            ),
            const Payment(
              id: 'p-l-2',
              recordId: 'l-rec',
              amount: Money(10000), // ₹100 int paid in March 2026 (only lender side!)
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

      // Month 1: 2026-01 (Borrower side only)
      expect(monthly[0].year, equals(2026));
      expect(monthly[0].month, equals(1));
      expect(monthly[0].interestReceived, equals(const Money(20000))); // ₹200
      expect(monthly[0].interestPaid, equals(Money.zero));
      expect(monthly[0].net, equals(const Money(20000)));

      // Month 2: 2026-02 (Both sides)
      expect(monthly[1].year, equals(2026));
      expect(monthly[1].month, equals(2));
      expect(monthly[1].interestReceived, equals(const Money(30000))); // ₹300
      expect(monthly[1].interestPaid, equals(const Money(15000))); // ₹150
      expect(monthly[1].net, equals(const Money(15000))); // 300 - 150 = ₹150

      // Month 3: 2026-03 (Lender side only - Lender interest never in received!)
      expect(monthly[2].year, equals(2026));
      expect(monthly[2].month, equals(3));
      expect(monthly[2].interestReceived, equals(Money.zero));
      expect(monthly[2].interestPaid, equals(const Money(10000))); // ₹100
      expect(monthly[2].net, equals(const Money(-10000))); // 0 - 100 = -₹100
    });
  });
}
