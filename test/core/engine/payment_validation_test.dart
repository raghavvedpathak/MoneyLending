import 'package:flutter_test/flutter_test.dart';
import 'package:money_lending/core/domain/caps.dart';
import 'package:money_lending/core/domain/date_only.dart';
import 'package:money_lending/core/domain/enums.dart';
import 'package:money_lending/core/domain/ledger_record.dart';
import 'package:money_lending/core/domain/payment.dart';
import 'package:money_lending/core/domain/record_type.dart';
import 'package:money_lending/core/engine/ledger_engine.dart';

void main() {
  group('§3 Payment Validation (checkPaymentInsert & checkPaymentDelete)', () {
    final baseRecord = LedgerRecord(
      id: 'rec-val-1',
      transactionId: 'TRAN092601',
      type: RecordType.borrower,
      startDate: const DateOnly(2026, 1, 1),
      principalAmount: const Money(100000), // ₹1,000.00
      interestRate: 0, // 0% interest
      status: RecordStatus.active,
      createdAt: 0,
      updatedAt: 0,
      payments: [],
    );

    test('Field checks contract in exact order: notPositive, tooManyDecimals, tooLarge, beforeStart, inFuture', () {
      final today = const DateOnly(2026, 6, 1);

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
      // Fixture: Borrower record ₹1,000.00 at 0% from 1 Jan 2026;
      // payments +₹500.00 on 1 March 2026 and +₹300.00 on 5 March 2026;
      // principal edited to ₹300.00 (leaves ₹500.00 overpaid);
      // refund of -₹500.00 on 10 March 2026 is accepted.
      final record = LedgerRecord(
        id: 'rec-del-fixture',
        transactionId: 'TRAN092601',
        type: RecordType.borrower,
        startDate: const DateOnly(2026, 1, 1),
        principalAmount: const Money(30000), // edited to ₹300.00
        interestRate: 0,
        status: RecordStatus.active,
        createdAt: 0,
        updatedAt: 0,
        payments: [
          const Payment(
            id: 'pay-1',
            recordId: 'rec-del-fixture',
            amount: Money(50000), // +₹500.00
            date: DateOnly(2026, 3, 1),
            interestPaid: Money.zero,
            principalPaid: Money(50000),
            paymentId: 'PAY032601',
          ),
          const Payment(
            id: 'pay-2',
            recordId: 'rec-del-fixture',
            amount: Money(30000), // +₹300.00
            date: DateOnly(2026, 3, 5),
            interestPaid: Money.zero,
            principalPaid: Money(30000),
            paymentId: 'PAY032602',
          ),
          const Payment(
            id: 'pay-refund',
            recordId: 'rec-del-fixture',
            amount: Money(-50000), // -₹500.00 refund
            date: DateOnly(2026, 3, 10),
            interestPaid: Money.zero,
            principalPaid: Money(-50000),
            paymentId: 'PAY032603',
          ),
        ],
      );

      // Deleting +₹500.00 payment returns refundDependsOnIt with onDate 10 March 2026 (running net -₹200.00)
      final del1 = checkPaymentDelete(record: record, paymentId: 'pay-1');
      expect(del1.check, equals(PaymentDeleteCheck.refundDependsOnIt));
      expect(del1.onDate, equals(const DateOnly(2026, 3, 10)));

      // Deleting +₹300.00 payment returns ok (running net ₹0.00)
      final del2 = checkPaymentDelete(record: record, paymentId: 'pay-2');
      expect(del2.check, equals(PaymentDeleteCheck.ok));

      // Deleting the refund returns ok
      final delRefund = checkPaymentDelete(record: record, paymentId: 'pay-refund');
      expect(delRefund.check, equals(PaymentDeleteCheck.ok));

      // With refund removed first, either payment deletes
      final recordNoRefund = record.copyWith(
        payments: record.payments.where((p) => p.id != 'pay-refund').toList(),
      );
      expect(checkPaymentDelete(record: recordNoRefund, paymentId: 'pay-1').check, equals(PaymentDeleteCheck.ok));
      expect(checkPaymentDelete(record: recordNoRefund, paymentId: 'pay-2').check, equals(PaymentDeleteCheck.ok));
    });

    test('Rev 6.17 Overpays After Edit Vectors (a, b, c, d)', () {
      // Fixture: ₹10,000 at 3% a month from 1 January 2026, ₹10,600 paid on 1 March 2026,
      // principal edited to ₹9,900; payment is split ₹594.00 and ₹10,006.00,
      // so principalPaid is ₹106.00 above principal.
      final record = LedgerRecord(
        id: 'rec-overpays-edit',
        transactionId: 'TRAN092601',
        type: RecordType.borrower,
        startDate: const DateOnly(2026, 1, 1),
        principalAmount: const Money(990000), // ₹9,900.00
        interestRate: 300, // 3% / mo
        status: RecordStatus.active,
        createdAt: 0,
        updatedAt: 0,
        payments: [
          const Payment(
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

      final today = const DateOnly(2027, 2, 1);

      // (a) A new payment of ₹2,864.00 on 1 January 2027 returns ok (it is all interest)
      // and leaves totalDue ₹0.00 and overpaymentAmount ₹0.00
      final checkA = checkPaymentInsert(
        record: record,
        enteredAmount: const Money(286400),
        date: const DateOnly(2027, 1, 1),
        today: today,
      );
      expect(checkA.check, equals(PaymentCheck.ok));

      // (b) A new payment of ₹500.00 on 2 March 2026 returns overpays with onDate 2 March 2026
      // and excess ₹351.50 (the part of its principal that adds to existing ₹106.00 excess; interest part is ₹148.50)
      final checkB = checkPaymentInsert(
        record: record,
        enteredAmount: const Money(50000), // ₹500.00
        date: const DateOnly(2026, 3, 2),
        today: today,
      );
      expect(checkB.check, equals(PaymentCheck.overpays));
      expect(checkB.onDate, equals(const DateOnly(2026, 3, 2)));
      expect(checkB.excess, equals(const Money(35150))); // ₹351.50

      // (c) Read on 1 March 2026 the record shows overpaymentAmount ₹106.00;
      // a refund of ₹106.00 dated 1 March 2026 returns ok, ₹106.01 returns refundTooLarge,
      // and neither returns overpays.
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

      // Backdated refund dated 1 March 2026 when today is 1 Feb 2027 (no longer overpaid today)
      // must be rejected as refundTooLarge with live over == 0.
      final backdatedWhenNotOverpaidToday = checkPaymentInsert(
        record: record,
        enteredAmount: const Money(10600),
        isRefund: true,
        date: const DateOnly(2026, 3, 1),
        today: today,
      );
      expect(backdatedWhenNotOverpaidToday.check, equals(PaymentCheck.refundTooLarge));
      expect(backdatedWhenNotOverpaidToday.over, equals(Money.zero));

      // Refund dated after payments on a non-overpaid record (running net >= 0, overpaid == 0)
      // still returns refundTooLarge (never ok).
      final nonOverpaidRecord = LedgerRecord(
        id: 'rec-no-overpay',
        transactionId: 'TRAN092605',
        type: RecordType.borrower,
        startDate: const DateOnly(2026, 1, 1),
        principalAmount: const Money(100000),
        interestRate: 0,
        status: RecordStatus.active,
        createdAt: 0,
        updatedAt: 0,
        payments: const [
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

      // (d) An earlier-dated payment that pushes a later one past principal returns overpays with the later date
      final recordTwoPayments = LedgerRecord(
        id: 'rec-d',
        transactionId: 'TRAN092601',
        type: RecordType.borrower,
        startDate: const DateOnly(2026, 1, 1),
        principalAmount: const Money(100000), // ₹1,000.00
        interestRate: 0,
        status: RecordStatus.active,
        createdAt: 0,
        updatedAt: 0,
        payments: [
          const Payment(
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

      // Draft payment of ₹500 on 5 March 2026 (before 10 March).
      // Total principal paid becomes 500 + 800 = 1300 (> 1000).
      // Pushes the 10 March payment past principal by ₹300!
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
      // 1. Pre-existing excess on 1 Feb (1,200 vs 1,000) refunded on 15 Feb (-200 -> 0 excess at 15 Feb).
      // An interest-only or non-overpaying payment on 1 Mar must NOT falsely report the 1 Feb excess!
      final recWithPriorRefundedExcess = LedgerRecord(
        id: 'rec-j3-prior-excess',
        transactionId: 'TRAN092602',
        type: RecordType.borrower,
        startDate: const DateOnly(2026, 1, 1),
        principalAmount: const Money(100000), // ₹1,000 @ 3%/mo
        interestRate: 300,
        status: RecordStatus.active,
        createdAt: 0,
        updatedAt: 0,
        payments: const [
          Payment(
            id: 'p1',
            recordId: 'rec-j3-prior-excess',
            amount: Money(120000), // 30 int + 1170 prin -> 170 excess on 1 Feb
            date: DateOnly(2026, 2, 1),
            interestPaid: Money(3000),
            principalPaid: Money(117000),
            paymentId: 'PAY022601',
          ),
          Payment(
            id: 'p2-refund',
            recordId: 'rec-j3-prior-excess',
            amount: Money(-20000), // -200 refund on 15 Feb -> cumPrin 970
            date: DateOnly(2026, 2, 15),
            interestPaid: Money.zero,
            principalPaid: Money(-20000),
            paymentId: 'PAY022602',
          ),
        ],
      );
      final interestOnlyAfterRefund = checkPaymentInsert(
        record: recWithPriorRefundedExcess,
        enteredAmount: const Money(3000), // ₹30 accrued on 1 Mar -> 0 principal
        date: const DateOnly(2026, 3, 1),
        today: const DateOnly(2026, 4, 1),
      );
      expect(interestOnlyAfterRefund.check, equals(PaymentCheck.ok));

      // 2. Existing payment on the same day counts first -> draft gets onDate = same day
      final sameDayRec = LedgerRecord(
        id: 'rec-same-day',
        transactionId: 'TRAN092603',
        type: RecordType.borrower,
        startDate: const DateOnly(2026, 1, 1),
        principalAmount: const Money(100000),
        interestRate: 0,
        status: RecordStatus.active,
        createdAt: 0,
        updatedAt: 0,
        payments: const [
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

      // 3. R621-4: refundTooLarge is checked before refundBeforePayment (Step 3, J.3).
      // Ensure live overpaymentAmount covers the draft refund so refundBeforePayment
      // is reached and reports the later existing refund date where running net drops negative.
      final r6214Rec = LedgerRecord(
        id: 'rec-r621-4',
        transactionId: 'TRAN092604',
        type: RecordType.lender,
        startDate: const DateOnly(2026, 1, 1),
        principalAmount: const Money(100000), // ₹1,000 @ 0%
        interestRate: 0,
        status: RecordStatus.active,
        createdAt: 0,
        updatedAt: 0,
        payments: const [
          Payment(
            id: 'p1',
            recordId: 'rec-r621-4',
            amount: Money(50000), // +500 on 10 Mar
            date: DateOnly(2026, 3, 10),
            interestPaid: Money.zero,
            principalPaid: Money(50000),
            paymentId: 'PAY032601',
          ),
          Payment(
            id: 'r1',
            recordId: 'rec-r621-4',
            amount: Money(-30000), // -300 on 20 Mar
            date: DateOnly(2026, 3, 20),
            interestPaid: Money.zero,
            principalPaid: Money(-30000),
            paymentId: 'PAY032602',
          ),
          Payment(
            id: 'p2',
            recordId: 'rec-r621-4',
            amount: Money(120000), // +1,200 on 25 Mar -> live overpayment ₹400
            date: DateOnly(2026, 3, 25),
            interestPaid: Money.zero,
            principalPaid: Money(120000),
            paymentId: 'PAY032603',
          ),
        ],
      );
      final r6214Check = checkPaymentInsert(
        record: r6214Rec,
        enteredAmount: const Money(30000), // ₹300 <= ₹400 live overpayment; net at 15 Mar = +200, drops -100 on 20 Mar!
        isRefund: true,
        date: const DateOnly(2026, 3, 15),
        today: const DateOnly(2026, 4, 1),
      );
      expect(r6214Check.check, equals(PaymentCheck.refundBeforePayment));
      expect(r6214Check.onDate, equals(const DateOnly(2026, 3, 20)));

      // 4. With zero live overpayment, refundTooLarge fires BEFORE refundBeforePayment
      final noOverpayRec = LedgerRecord(
        id: 'rec-refund-too-large-first',
        transactionId: 'TRAN092605',
        type: RecordType.lender,
        startDate: const DateOnly(2026, 1, 1),
        principalAmount: const Money(100000),
        interestRate: 0,
        status: RecordStatus.active,
        createdAt: 0,
        updatedAt: 0,
        payments: const [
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
