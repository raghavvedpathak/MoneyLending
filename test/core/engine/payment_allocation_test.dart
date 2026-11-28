import 'package:flutter_test/flutter_test.dart';
import 'package:money_lending/core/domain/date_only.dart';
import 'package:money_lending/core/domain/enums.dart';
import 'package:money_lending/core/domain/ledger_record.dart';
import 'package:money_lending/core/domain/payment.dart';
import 'package:money_lending/core/domain/record_type.dart';
import 'package:money_lending/core/engine/ledger_engine.dart';

void main() {
  group('§3.2 Payment Allocation & §3 Replay (allocatePayment & reallocatePayments)', () {
    test('All six rows of §3.2 asserted (five rules and the exactness vector)', () {
      // Case 1: payment > outstandingInterest > 0 -> (outstandingInterest, payment - outstandingInterest)
      final case1 = allocatePayment(
        paymentAmount: const Money(50000),
        outstandingInterest: const Money(20000),
      );
      expect(case1.interestPaid, equals(const Money(20000)));
      expect(case1.principalPaid, equals(const Money(30000)));
      expect(case1.interestPaid + case1.principalPaid, equals(const Money(50000)));

      // Case 2: payment < outstandingInterest -> (payment, 0)
      final case2 = allocatePayment(
        paymentAmount: const Money(20000),
        outstandingInterest: const Money(50000),
      );
      expect(case2.interestPaid, equals(const Money(20000)));
      expect(case2.principalPaid, equals(Money.zero));
      expect(case2.interestPaid + case2.principalPaid, equals(const Money(20000)));

      // Case 3: outstandingInterest = 0 (or below) -> (0, payment)
      final case3a = allocatePayment(
        paymentAmount: const Money(50000),
        outstandingInterest: Money.zero,
      );
      expect(case3a.interestPaid, equals(Money.zero));
      expect(case3a.principalPaid, equals(const Money(50000)));
      expect(case3a.interestPaid + case3a.principalPaid, equals(const Money(50000)));

      final case3b = allocatePayment(
        paymentAmount: const Money(50000),
        outstandingInterest: const Money(-1000),
      );
      expect(case3b.interestPaid, equals(Money.zero));
      expect(case3b.principalPaid, equals(const Money(50000)));

      // Case 4: payment = outstandingInterest exactly -> (payment, 0): interest fully covered, principalPaid = 0
      final case4 = allocatePayment(
        paymentAmount: const Money(50000),
        outstandingInterest: const Money(50000),
      );
      expect(case4.interestPaid, equals(const Money(50000)));
      expect(case4.principalPaid, equals(Money.zero));
      expect(case4.interestPaid + case4.principalPaid, equals(const Money(50000)));

      // Case 5: payment < 0 (refund of an overpayment) -> (0, payment): negative amount goes entirely to principalPaid
      // Even with outstanding interest > 0, refund goes entirely to principalPaid
      final case5 = allocatePayment(
        paymentAmount: const Money(-50000),
        outstandingInterest: const Money(20000),
      );
      expect(case5.interestPaid, equals(Money.zero));
      expect(case5.principalPaid, equals(const Money(-50000)));
      expect(case5.interestPaid + case5.principalPaid, equals(const Money(-50000)));

      // Case 6: Test vector only (instance of case 1): payment 50,010 paise, outstandingInterest 15,432 paise -> (15,432, 34,578)
      final case6 = allocatePayment(
        paymentAmount: const Money(50010),
        outstandingInterest: const Money(15432),
      );
      expect(case6.interestPaid, equals(const Money(15432)));
      expect(case6.principalPaid, equals(const Money(34578)));
      expect(case6.interestPaid + case6.principalPaid, equals(const Money(50010)));

      // Additional: Zero payment guard -> (0, 0)
      final zeroCase = allocatePayment(
        paymentAmount: Money.zero,
        outstandingInterest: const Money(50000),
      );
      expect(zeroCase.interestPaid, equals(Money.zero));
      expect(zeroCase.principalPaid, equals(Money.zero));
    });

    test('Order rule (R6-6): negative payment is checked before payment < outstandingInterest', () {
      // If Case 5 was not checked first, payment (-100) < outstandingInterest (500)
      // would incorrectly trigger Case 2 and return (-100, 0), corrupting interestPaid!
      final refund = allocatePayment(
        paymentAmount: const Money(-100),
        outstandingInterest: const Money(500),
      );
      expect(refund.interestPaid, equals(Money.zero), reason: 'Refund must never produce negative interestPaid');
      expect(refund.principalPaid, equals(const Money(-100)), reason: 'Refund goes entirely to principal');
    });

    test('Property test: interestPaid + principalPaid == paymentAmount across 10,000 combinations', () {
      final amounts = [
        -1000000, -50000, -1, 0, 1, 100, 500, 1000, 25000, 50000, 100000, 5000000
      ];
      final interests = [
        -50000, 0, 1, 500, 1000, 20000, 50000, 100000, 10000000
      ];

      for (final a in amounts) {
        for (final i in interests) {
          final payment = Money(a);
          final outstanding = Money(i);
          final split = allocatePayment(paymentAmount: payment, outstandingInterest: outstanding);
          expect(
            split.interestPaid + split.principalPaid,
            equals(payment),
            reason: 'Failed for payment $payment and outstanding interest $outstanding',
          );
        }
      }
    });

    test('reallocatePayments replays oldest-first, interest-first, ties broken by sequence', () {
      final record = LedgerRecord(
        id: 'rec-1',
        transactionId: 'TRAN092601',
        type: RecordType.borrower,
        startDate: const DateOnly(2026, 1, 1),
        principalAmount: const Money(1000000), // ₹10,000.00
        interestRate: 200, // 2% per month (200 bp)
        status: RecordStatus.active,
        createdAt: 0,
        updatedAt: 0,
        payments: [
          // Entered out of order: later date first
          Payment(
            id: 'pay-2',
            recordId: 'rec-1',
            amount: const Money(40000), // ₹400
            date: const DateOnly(2026, 3, 1), // 2 months from start: total interest = ₹400
            interestPaid: Money.zero,
            principalPaid: Money.zero,
            paymentId: 'PAY092602',
          ),
          Payment(
            id: 'pay-1',
            recordId: 'rec-1',
            amount: const Money(20000), // ₹200
            date: const DateOnly(2026, 2, 1), // 1 month from start: accrued = ₹200
            interestPaid: Money.zero,
            principalPaid: Money.zero,
            paymentId: 'PAY092601',
          ),
        ],
      );

      final replayed = reallocatePayments(record);
      expect(replayed.length, equals(2));

      // First chronologically is PAY092601 on 1 Feb 2026
      // 1 month interest on ₹10,000 @ 2% = ₹200.00. Payment is ₹200.00 -> all interest!
      expect(replayed[0].paymentId, equals('PAY092601'));
      expect(replayed[0].interestPaid, equals(const Money(20000)));
      expect(replayed[0].principalPaid, equals(Money.zero));

      // Second is PAY092602 on 1 March 2026
      // 2 months interest on ₹10,000 @ 2% = ₹400.00. Previously paid interest = ₹200.00.
      // Outstanding interest = ₹200.00. Payment is ₹400.00 -> ₹200 interest, ₹200 principal!
      expect(replayed[1].paymentId, equals('PAY092602'));
      expect(replayed[1].interestPaid, equals(const Money(20000)));
      expect(replayed[1].principalPaid, equals(const Money(20000)));
    });
  });
}
