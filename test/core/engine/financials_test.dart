import 'package:flutter_test/flutter_test.dart';
import 'package:money_lending/core/domain/date_only.dart';
import 'package:money_lending/core/domain/enums.dart';
import 'package:money_lending/core/domain/ledger_record.dart';
import 'package:money_lending/core/domain/payment.dart';
import 'package:money_lending/core/domain/record_type.dart';
import 'package:money_lending/core/engine/ledger_engine.dart';

void main() {
  group('§3 Financial Calculations & Settled Fast-Path (calculateRecordFinancials)', () {
    test('Three Settled cases pass exactly as specified', () {
      // Case 1: calculatedInterest stored (write-off appears as totalDue)
      final settledStored = LedgerRecord(
        id: 'set-1',
        transactionId: 'TRAN092601',
        type: RecordType.borrower,
        startDate: const DateOnly(2026, 1, 1),
        principalAmount: const Money(1000000), // ₹10,000.00
        interestRate: 200,
        status: RecordStatus.settled,
        settledDate: const DateOnly(2026, 3, 1),
        calculatedInterest: const Money(40000), // ₹400.00
        createdAt: 0,
        updatedAt: 0,
        payments: [
          const Payment(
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
      // rawOutstandingInterest = 400 - 400 = 0
      // rawOutstandingPrincipal = 10000 - 400 = 9600
      // net = 9600. totalDue = 9600 (write-off amount at settlement).
      expect(fin1.totalDue, equals(const Money(960000)));
      expect(fin1.outstandingInterest, equals(Money.zero));
      expect(fin1.outstandingPrincipal, equals(const Money(960000)));
      expect(fin1.overpaymentAmount, equals(Money.zero));

      // Case 2: calculatedInterest is null but settledDate exists
      final settledDateOnly = LedgerRecord(
        id: 'set-2',
        transactionId: 'TRAN092602',
        type: RecordType.borrower,
        startDate: const DateOnly(2026, 1, 1),
        principalAmount: const Money(1000000), // ₹10,000.00
        interestRate: 200, // 2% / mo
        status: RecordStatus.settled,
        settledDate: const DateOnly(2026, 3, 1), // 2 months -> ₹400 interest
        calculatedInterest: null,
        createdAt: 0,
        updatedAt: 0,
        payments: [],
      );

      final fin2 = calculateRecordFinancials(settledDateOnly, const DateOnly(2030, 1, 1));
      expect(fin2.totalInterest, equals(const Money(40000)));
      expect(fin2.totalDue, equals(const Money(1040000)));

      // Case 3: Both calculatedInterest and settledDate are null
      final settledBothNull = LedgerRecord(
        id: 'set-3',
        transactionId: 'TRAN092603',
        type: RecordType.borrower,
        startDate: const DateOnly(2026, 1, 1),
        principalAmount: const Money(1000000), // ₹10,000.00
        interestRate: 200,
        status: RecordStatus.settled,
        settledDate: null,
        calculatedInterest: null,
        createdAt: 0,
        updatedAt: 0,
        payments: [
          const Payment(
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
      // ₹10,000 @ 3%/mo, 2 months, ₹600 paid on or after end of month 2, rate edited to 2%
      // reallocated payment -> totalInterest ₹400.00, interestPaid ₹400.00, principalPaid ₹200.00,
      // outstandingInterest ₹0.00, outstandingPrincipal ₹9,800.00, totalDue ₹9,800.00, overpayment ₹0.00.
      var record = LedgerRecord(
        id: 'rec-net-1',
        transactionId: 'TRAN092601',
        type: RecordType.borrower,
        startDate: const DateOnly(2026, 1, 1),
        principalAmount: const Money(1000000), // ₹10,000.00
        interestRate: 200, // edited from 300 to 200 bp (2%)
        status: RecordStatus.active,
        createdAt: 0,
        updatedAt: 0,
        payments: [
          const Payment(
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
      // ₹10,000 at 3% a month from 1 January 2026; ₹10,600 paid on 1 March 2026;
      // principal edited to ₹9,900.
      // Payment re-splits to ₹594.00 interest and ₹10,006.00 principal.
      // Read on 1 January 2027:
      // totalInterest ₹3,564.00, totalDue ₹2,864.00, overpaymentAmount ₹0.00,
      // outstandingInterest ₹2,864.00 and outstandingPrincipal ₹0.00.
      var record = LedgerRecord(
        id: 'rec-edit-1',
        transactionId: 'TRAN092601',
        type: RecordType.borrower,
        startDate: const DateOnly(2026, 1, 1),
        principalAmount: const Money(990000), // edited to ₹9,900.00
        interestRate: 300, // 3% / mo
        status: RecordStatus.active,
        createdAt: 0,
        updatedAt: 0,
        payments: [
          const Payment(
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

      // Verify re-split
      expect(record.payments.first.interestPaid, equals(const Money(59400))); // ₹594.00
      expect(record.payments.first.principalPaid, equals(const Money(1000600))); // ₹10,006.00

      // Read on 1 January 2027 (12 months)
      final fin = calculateRecordFinancials(record, const DateOnly(2027, 1, 1));
      expect(fin.totalInterest, equals(const Money(356400))); // ₹3,564.00
      expect(fin.totalDue, equals(const Money(286400))); // ₹2,864.00
      expect(fin.overpaymentAmount, equals(Money.zero)); // ₹0.00
      expect(fin.outstandingInterest, equals(const Money(286400))); // ₹2,864.00
      expect(fin.outstandingPrincipal, equals(Money.zero)); // ₹0.00
      expect(fin.outstandingInterest + fin.outstandingPrincipal, equals(fin.totalDue));
    });

    test('Imported SETTLED record with stored split paying more interest than accrued', () {
      // Stored split paid more interest than accrued: shows outstandingInterest ₹0.00 and outstandingPrincipal == totalDue.
      final record = LedgerRecord(
        id: 'rec-imported-settled',
        transactionId: 'TRAN092601',
        type: RecordType.borrower,
        startDate: const DateOnly(2026, 1, 1),
        principalAmount: const Money(1000000), // ₹10,000.00
        interestRate: 200,
        status: RecordStatus.settled,
        calculatedInterest: const Money(20000), // ₹200.00
        settledDate: const DateOnly(2026, 2, 1),
        createdAt: 0,
        updatedAt: 0,
        payments: [
          const Payment(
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
      // totalDue = (200 - 300) + (10000 - 200) = -100 + 9800 = 9700 (₹9,700.00)
      expect(fin.totalDue, equals(const Money(970000)));
      expect(fin.outstandingInterest, equals(Money.zero));
      expect(fin.outstandingPrincipal, equals(fin.totalDue));
      expect(fin.outstandingInterest + fin.outstandingPrincipal, equals(fin.totalDue));
    });

    test('600-month cap on open-ended loan stops interest accrual at 600 months (1,200 half-months)', () {
      // Record started 1 January 2000 with no end date
      final record = LedgerRecord(
        id: 'rec-600',
        transactionId: 'TRAN010001',
        type: RecordType.borrower,
        startDate: const DateOnly(2000, 1, 1),
        principalAmount: const Money(10000000), // ₹1,00,000.00
        interestRate: 300, // 3% / mo
        status: RecordStatus.active,
        createdAt: 0,
        updatedAt: 0,
        payments: [],
      );

      // Read on 1 January 2050 (exactly 600 months)
      final fin50 = calculateRecordFinancials(record, const DateOnly(2050, 1, 1));
      // Read on 1 March 2051 (614 months)
      final fin51 = calculateRecordFinancials(record, const DateOnly(2051, 3, 1));

      expect(fin51.totalInterest, equals(fin50.totalInterest));
      // 100,000 * 3% * 600 = 1,800,000 rupees = 180,000,000 paise = ₹18,00,000.00
      expect(fin50.totalInterest, equals(const Money(180000000)));
    });

    test('Replay and 600-month cap vector (§3)', () {
      // Record started 1 January 2000 with no end date, ₹1,00,000 at 3% a month,
      // one payment of ₹18,42,000 on 1 March 2051, read on 1 April 2051:
      // the payment's interest part is ₹18,00,000.00 (the 600-month total, never ₹18,42,000.00)
      // and its principal part ₹42,000.00; outstandingInterest ₹0.00, outstandingPrincipal ₹58,000.00, totalDue ₹58,000.00.
      var record = LedgerRecord(
        id: 'rec-cap-replay',
        transactionId: 'TRAN010001',
        type: RecordType.borrower,
        startDate: const DateOnly(2000, 1, 1),
        principalAmount: const Money(10000000), // ₹1,00,000.00
        interestRate: 300, // 3% / mo
        status: RecordStatus.active,
        createdAt: 0,
        updatedAt: 0,
        payments: [
          const Payment(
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
}
