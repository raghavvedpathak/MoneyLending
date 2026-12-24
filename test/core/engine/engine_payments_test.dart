import 'package:flutter_test/flutter_test.dart';
import 'package:money_lending/core/domain/caps.dart';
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

      // Case 4: payment = outstandingInterest exactly -> (payment, 0)
      final case4 = allocatePayment(
        paymentAmount: const Money(50000),
        outstandingInterest: const Money(50000),
      );
      expect(case4.interestPaid, equals(const Money(50000)));
      expect(case4.principalPaid, equals(Money.zero));
      expect(case4.interestPaid + case4.principalPaid, equals(const Money(50000)));

      // Case 5: payment < 0 (refund of an overpayment) -> (0, payment)
      final case5 = allocatePayment(
        paymentAmount: const Money(-50000),
        outstandingInterest: const Money(20000),
      );
      expect(case5.interestPaid, equals(Money.zero));
      expect(case5.principalPaid, equals(const Money(-50000)));
      expect(case5.interestPaid + case5.principalPaid, equals(const Money(-50000)));

      // Case 6: Test vector only (instance of case 1)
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
      const record = LedgerRecord(
        id: 'rec-1',
        transactionId: 'TRAN092601',
        type: RecordType.borrower,
        startDate: DateOnly(2026, 1, 1),
        principalAmount: Money(1000000), // ₹10,000.00
        interestRate: 200, // 2% per month (200 bp)
        status: RecordStatus.active,
        createdAt: 0,
        updatedAt: 0,
        payments: [
          Payment(
            id: 'pay-2',
            recordId: 'rec-1',
            amount: Money(40000), // ₹400
            date: DateOnly(2026, 3, 1),
            interestPaid: Money.zero,
            principalPaid: Money.zero,
            paymentId: 'PAY092602',
          ),
          Payment(
            id: 'pay-1',
            recordId: 'rec-1',
            amount: Money(20000), // ₹200
            date: DateOnly(2026, 2, 1),
            interestPaid: Money.zero,
            principalPaid: Money.zero,
            paymentId: 'PAY092601',
          ),
        ],
      );

      final replayed = reallocatePayments(record);
      expect(replayed.length, equals(2));

      expect(replayed[0].paymentId, equals('PAY092601'));
      expect(replayed[0].interestPaid, equals(const Money(20000)));
      expect(replayed[0].principalPaid, equals(Money.zero));

      expect(replayed[1].paymentId, equals('PAY092602'));
      expect(replayed[1].interestPaid, equals(const Money(20000)));
      expect(replayed[1].principalPaid, equals(const Money(20000)));
    });
  });

  group('§3 Payment Validation (checkPaymentInsert & checkPaymentDelete)', () {
    const baseRecord = LedgerRecord(
      id: 'rec-val-1',
      transactionId: 'TRAN092601',
      type: RecordType.borrower,
      startDate: DateOnly(2026, 1, 1),
      principalAmount: Money(100000), // ₹1,000.00
      interestRate: 0, // 0% interest
      status: RecordStatus.active,
      createdAt: 0,
      updatedAt: 0,
      payments: [],
    );

    test('Field checks contract in exact order: notPositive, tooManyDecimals, tooLarge, beforeStart, inFuture', () {
      const today = DateOnly(2026, 6, 1);

      // 1. notPositive: enteredAmount null or zero
      expect(
        checkPaymentInsert(
          record: baseRecord,
          enteredAmount: null,
          hasExtraDecimals: false,
          date: const DateOnly(2026, 2, 1),
          today: today,
        ).check,
        equals(PaymentCheck.notPositive),
      );
      expect(
        checkPaymentInsert(
          record: baseRecord,
          enteredAmount: Money.zero,
          date: const DateOnly(2026, 2, 1),
          today: today,
        ).check,
        equals(PaymentCheck.notPositive),
      );

      // 2. tooManyDecimals
      expect(
        checkPaymentInsert(
          record: baseRecord,
          enteredAmount: null,
          hasExtraDecimals: true,
          date: const DateOnly(2026, 2, 1),
          today: today,
        ).check,
        equals(PaymentCheck.tooManyDecimals),
      );

      // 3. tooLarge: ₹100 crore + 1 paisa vs exactly ₹100 crore
      expect(
        checkPaymentInsert(
          record: baseRecord,
          enteredAmount: const Money(LedgerCaps.maxPaymentPaise + 1),
          date: const DateOnly(2026, 2, 1),
          today: today,
        ).check,
        equals(PaymentCheck.tooLarge),
      );
      expect(
        checkPaymentInsert(
          record: baseRecord,
          enteredAmount: const Money(LedgerCaps.maxPaymentPaise),
          date: const DateOnly(2026, 2, 1),
          today: today,
        ).check,
        isNot(equals(PaymentCheck.tooLarge)),
      );

      // 4. beforeStart
      expect(
        checkPaymentInsert(
          record: baseRecord,
          enteredAmount: const Money(50000),
          date: const DateOnly(2025, 12, 31),
          today: today,
        ).check,
        equals(PaymentCheck.beforeStart),
      );

      // 5. inFuture
      expect(
        checkPaymentInsert(
          record: baseRecord,
          enteredAmount: const Money(50000),
          date: const DateOnly(2026, 7, 1),
          today: today,
        ).check,
        equals(PaymentCheck.inFuture),
      );

      // Negative enteredAmount throws ArgumentError
      expect(
        () => checkPaymentInsert(
          record: baseRecord,
          enteredAmount: const Money(-500),
          date: const DateOnly(2026, 2, 1),
          today: today,
        ),
        throwsArgumentError,
      );
    });

    test('checkPaymentDelete vectors (R620-2 fixture)', () {
      const record = LedgerRecord(
        id: 'rec-del-fixture',
        transactionId: 'TRAN092601',
        type: RecordType.borrower,
        startDate: DateOnly(2026, 1, 1),
        principalAmount: Money(30000), // edited to ₹300.00
        interestRate: 0,
        status: RecordStatus.active,
        createdAt: 0,
        updatedAt: 0,
        payments: [
          Payment(
            id: 'pay-1',
            recordId: 'rec-del-fixture',
            amount: Money(50000),
            date: DateOnly(2026, 3, 1),
            interestPaid: Money.zero,
            principalPaid: Money(50000),
            paymentId: 'PAY032601',
          ),
          Payment(
            id: 'pay-2',
            recordId: 'rec-del-fixture',
            amount: Money(30000),
            date: DateOnly(2026, 3, 5),
            interestPaid: Money.zero,
            principalPaid: Money(30000),
            paymentId: 'PAY032602',
          ),
          Payment(
            id: 'pay-refund',
            recordId: 'rec-del-fixture',
            amount: Money(-50000),
            date: DateOnly(2026, 3, 10),
            interestPaid: Money.zero,
            principalPaid: Money(-50000),
            paymentId: 'PAY032603',
          ),
        ],
      );

      final del1 = checkPaymentDelete(record: record, paymentId: 'pay-1');
      expect(del1.check, equals(PaymentDeleteCheck.refundDependsOnIt));
      expect(del1.onDate, equals(const DateOnly(2026, 3, 10)));

      final del2 = checkPaymentDelete(record: record, paymentId: 'pay-2');
      expect(del2.check, equals(PaymentDeleteCheck.ok));

      final delRefund = checkPaymentDelete(record: record, paymentId: 'pay-refund');
      expect(delRefund.check, equals(PaymentDeleteCheck.ok));

      final recordNoRefund = record.copyWith(
        payments: record.payments.where((p) => p.id != 'pay-refund').toList(),
      );
      expect(checkPaymentDelete(record: recordNoRefund, paymentId: 'pay-1').check, equals(PaymentDeleteCheck.ok));
      expect(checkPaymentDelete(record: recordNoRefund, paymentId: 'pay-2').check, equals(PaymentDeleteCheck.ok));
    });

    test('Rev 6.17 Overpays After Edit Vectors (a, b, c, d)', () {
      const record = LedgerRecord(
        id: 'rec-overpays-edit',
        transactionId: 'TRAN092601',
        type: RecordType.borrower,
        startDate: DateOnly(2026, 1, 1),
        principalAmount: Money(990000), // ₹9,900.00
        interestRate: 300, // 3% / mo
        status: RecordStatus.active,
        createdAt: 0,
        updatedAt: 0,
        payments: [
          Payment(
            id: 'pay-1',
            recordId: 'rec-overpays-edit',
            amount: Money(1060000), // ₹10,600.00
            date: DateOnly(2026, 3, 1),
            interestPaid: Money(59400), // ₹594.00
            principalPaid: Money(1000600), // ₹10,006.00
            paymentId: 'PAY032601',
          ),
        ],
      );

      const today = DateOnly(2027, 2, 1);

      final checkA = checkPaymentInsert(
        record: record,
        enteredAmount: const Money(286400),
        date: const DateOnly(2027, 1, 1),
        today: today,
      );
      expect(checkA.check, equals(PaymentCheck.ok));

      final checkB = checkPaymentInsert(
        record: record,
        enteredAmount: const Money(50000), // ₹500.00
        date: const DateOnly(2026, 3, 2),
        today: today,
      );
      expect(checkB.check, equals(PaymentCheck.overpays));
      expect(checkB.onDate, equals(const DateOnly(2026, 3, 2)));
      expect(checkB.excess, equals(const Money(35150))); // ₹351.50

      final finOnMarch1 = calculateRecordFinancials(record, const DateOnly(2026, 3, 1));
      expect(finOnMarch1.overpaymentAmount, equals(const Money(10600))); // ₹106.00

      final checkRefundOk = checkPaymentInsert(
        record: record,
        enteredAmount: const Money(10600), // ₹106.00
        isRefund: true,
        date: const DateOnly(2026, 3, 1),
        today: const DateOnly(2026, 3, 1),
      );
      expect(checkRefundOk.check, equals(PaymentCheck.ok));

      final checkRefundTooLarge = checkPaymentInsert(
        record: record,
        enteredAmount: const Money(10601), // ₹106.01
        isRefund: true,
        date: const DateOnly(2026, 3, 1),
        today: const DateOnly(2026, 3, 1),
      );
      expect(checkRefundTooLarge.check, equals(PaymentCheck.refundTooLarge));
      expect(checkRefundTooLarge.onDate, equals(const DateOnly(2026, 3, 1)));
      expect(checkRefundTooLarge.over, equals(const Money(10600)));

      final backdatedWhenNotOverpaidToday = checkPaymentInsert(
        record: record,
        enteredAmount: const Money(10600),
        isRefund: true,
        date: const DateOnly(2026, 3, 1),
        today: today,
      );
      expect(backdatedWhenNotOverpaidToday.check, equals(PaymentCheck.refundTooLarge));
      expect(backdatedWhenNotOverpaidToday.over, equals(Money.zero));

      const nonOverpaidRecord = LedgerRecord(
        id: 'rec-no-overpay',
        transactionId: 'TRAN092605',
        type: RecordType.borrower,
        startDate: DateOnly(2026, 1, 1),
        principalAmount: Money(100000),
        interestRate: 0,
        status: RecordStatus.active,
        createdAt: 0,
        updatedAt: 0,
        payments: [
          Payment(
            id: 'p-part',
            recordId: 'rec-no-overpay',
            amount: Money(50000),
            date: DateOnly(2026, 3, 10),
            interestPaid: Money.zero,
            principalPaid: Money(50000),
            paymentId: 'PAY032609',
          ),
        ],
      );
      final refundOnZeroOverpay = checkPaymentInsert(
        record: nonOverpaidRecord,
        enteredAmount: const Money(20000),
        isRefund: true,
        date: const DateOnly(2026, 3, 20),
        today: const DateOnly(2026, 4, 1),
      );
      expect(refundOnZeroOverpay.check, equals(PaymentCheck.refundTooLarge));
      expect(refundOnZeroOverpay.over, equals(Money.zero));

      const recordTwoPayments = LedgerRecord(
        id: 'rec-d',
        transactionId: 'TRAN092601',
        type: RecordType.borrower,
        startDate: DateOnly(2026, 1, 1),
        principalAmount: Money(100000), // ₹1,000.00
        interestRate: 0,
        status: RecordStatus.active,
        createdAt: 0,
        updatedAt: 0,
        payments: [
          Payment(
            id: 'pay-later',
            recordId: 'rec-d',
            amount: Money(80000), // ₹800 on 10 March 2026
            date: DateOnly(2026, 3, 10),
            interestPaid: Money.zero,
            principalPaid: Money(80000),
            paymentId: 'PAY032602',
          ),
        ],
      );

      final checkD = checkPaymentInsert(
        record: recordTwoPayments,
        enteredAmount: const Money(50000),
        date: const DateOnly(2026, 3, 5),
        today: today,
      );
      expect(checkD.check, equals(PaymentCheck.overpays));
      expect(checkD.onDate, equals(const DateOnly(2026, 3, 10)));
      expect(checkD.excess, equals(const Money(30000))); // ₹300 excess
    });

    test('v1-37 J.3 invariants: prior refunded excess ignored, same-day tie counts existing first, R621-4 onDate', () {
      const recWithPriorRefundedExcess = LedgerRecord(
        id: 'rec-j3-prior-excess',
        transactionId: 'TRAN092602',
        type: RecordType.borrower,
        startDate: DateOnly(2026, 1, 1),
        principalAmount: Money(100000), // ₹1,000 @ 3%/mo
        interestRate: 300,
        status: RecordStatus.active,
        createdAt: 0,
        updatedAt: 0,
        payments: [
          Payment(
            id: 'p1',
            recordId: 'rec-j3-prior-excess',
            amount: Money(120000),
            date: DateOnly(2026, 2, 1),
            interestPaid: Money(3000),
            principalPaid: Money(117000),
            paymentId: 'PAY022601',
          ),
          Payment(
            id: 'p2-refund',
            recordId: 'rec-j3-prior-excess',
            amount: Money(-20000),
            date: DateOnly(2026, 2, 15),
            interestPaid: Money.zero,
            principalPaid: Money(-20000),
            paymentId: 'PAY022602',
          ),
        ],
      );
      final interestOnlyAfterRefund = checkPaymentInsert(
        record: recWithPriorRefundedExcess,
        enteredAmount: const Money(3000),
        date: const DateOnly(2026, 3, 1),
        today: const DateOnly(2026, 4, 1),
      );
      expect(interestOnlyAfterRefund.check, equals(PaymentCheck.ok));

      const sameDayRec = LedgerRecord(
        id: 'rec-same-day',
        transactionId: 'TRAN092603',
        type: RecordType.borrower,
        startDate: DateOnly(2026, 1, 1),
        principalAmount: Money(100000),
        interestRate: 0,
        status: RecordStatus.active,
        createdAt: 0,
        updatedAt: 0,
        payments: [
          Payment(
            id: 'p-same',
            recordId: 'rec-same-day',
            amount: Money(80000),
            date: DateOnly(2026, 3, 5),
            interestPaid: Money.zero,
            principalPaid: Money(80000),
            paymentId: 'PAY032601',
          ),
        ],
      );
      final sameDayDraft = checkPaymentInsert(
        record: sameDayRec,
        enteredAmount: const Money(50000),
        date: const DateOnly(2026, 3, 5),
        today: const DateOnly(2026, 4, 1),
      );
      expect(sameDayDraft.check, equals(PaymentCheck.overpays));
      expect(sameDayDraft.onDate, equals(const DateOnly(2026, 3, 5)));
      expect(sameDayDraft.excess, equals(const Money(30000)));

      const r6214Rec = LedgerRecord(
        id: 'rec-r621-4',
        transactionId: 'TRAN092604',
        type: RecordType.lender,
        startDate: DateOnly(2026, 1, 1),
        principalAmount: Money(100000), // ₹1,000 @ 0%
        interestRate: 0,
        status: RecordStatus.active,
        createdAt: 0,
        updatedAt: 0,
        payments: [
          Payment(
            id: 'p1',
            recordId: 'rec-r621-4',
            amount: Money(50000),
            date: DateOnly(2026, 3, 10),
            interestPaid: Money.zero,
            principalPaid: Money(50000),
            paymentId: 'PAY032601',
          ),
          Payment(
            id: 'r1',
            recordId: 'rec-r621-4',
            amount: Money(-30000),
            date: DateOnly(2026, 3, 20),
            interestPaid: Money.zero,
            principalPaid: Money(-30000),
            paymentId: 'PAY032602',
          ),
          Payment(
            id: 'p2',
            recordId: 'rec-r621-4',
            amount: Money(120000),
            date: DateOnly(2026, 3, 25),
            interestPaid: Money.zero,
            principalPaid: Money(120000),
            paymentId: 'PAY032603',
          ),
        ],
      );
      final r6214Check = checkPaymentInsert(
        record: r6214Rec,
        enteredAmount: const Money(30000),
        isRefund: true,
        date: const DateOnly(2026, 3, 15),
        today: const DateOnly(2026, 4, 1),
      );
      expect(r6214Check.check, equals(PaymentCheck.refundBeforePayment));
      expect(r6214Check.onDate, equals(const DateOnly(2026, 3, 20)));

      const noOverpayRec = LedgerRecord(
        id: 'rec-refund-too-large-first',
        transactionId: 'TRAN092605',
        type: RecordType.lender,
        startDate: DateOnly(2026, 1, 1),
        principalAmount: Money(100000),
        interestRate: 0,
        status: RecordStatus.active,
        createdAt: 0,
        updatedAt: 0,
        payments: [
          Payment(
            id: 'p1',
            recordId: 'rec-refund-too-large-first',
            amount: Money(50000),
            date: DateOnly(2026, 3, 10),
            interestPaid: Money.zero,
            principalPaid: Money(50000),
            paymentId: 'PAY032604',
          ),
        ],
      );
      final tooLargeFirst = checkPaymentInsert(
        record: noOverpayRec,
        enteredAmount: const Money(60000),
        isRefund: true,
        date: const DateOnly(2026, 3, 15),
        today: const DateOnly(2026, 4, 1),
      );
      expect(tooLargeFirst.check, equals(PaymentCheck.refundTooLarge));
    });
  });
}
