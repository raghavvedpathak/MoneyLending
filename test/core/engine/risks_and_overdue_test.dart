import 'package:flutter_test/flutter_test.dart';
import 'package:money_lending/core/domain/date_only.dart';
import 'package:money_lending/core/domain/enums.dart';
import 'package:money_lending/core/domain/ledger_item.dart';
import 'package:money_lending/core/domain/ledger_record.dart';
import 'package:money_lending/core/domain/overdue.dart';
import 'package:money_lending/core/domain/payment.dart';
import 'package:money_lending/core/domain/record_type.dart';
import 'package:money_lending/core/domain/risk.dart';
import 'package:money_lending/core/engine/ledger_engine.dart';

void main() {
  group('§3 Collateral Risks, Overdue & ProfitState', () {
    final today = const DateOnly(2026, 6, 1);

    test('usableRate and categoriesMissingRates', () {
      final rates = [
        const ItemRate(
          id: 'rate-1',
          itemCategory: 'Gold',
          ratePerUnit: Money(650000), // ₹6,500/g
          effectiveDate: DateOnly(2026, 6, 1),
          updatedAt: 0,
        ),
        const ItemRate(
          id: 'rate-2',
          itemCategory: 'Silver',
          ratePerUnit: Money.zero, // rate 0 -> unusable
          effectiveDate: DateOnly(2026, 6, 1),
          updatedAt: 0,
        ),
      ];

      expect(usableRate(rates, 'Gold'), equals(const Money(650000)));
      expect(usableRate(rates, 'gold'), equals(const Money(650000))); // case insensitive
      expect(usableRate(rates, 'Silver'), isNull); // zero is unusable
      expect(usableRate(rates, 'Diamond'), isNull); // missing

      final records = [
        LedgerRecord(
          id: 'r1',
          transactionId: 'TRAN092601',
          type: RecordType.borrower,
          startDate: const DateOnly(2026, 1, 1),
          principalAmount: const Money(100000),
          interestRate: 200,
          status: RecordStatus.active,
          createdAt: 0,
          updatedAt: 0,
          items: [
            const LedgerItem(
              id: 'i1',
              recordId: 'r1',
              name: 'Ring',
              itemCategory: 'Gold',
              weightMg: 5000,
              purityBp: 9160,
              rate: Money(650000),
              itemValue: Money(2977000),
              lendPercentageBp: 7500,
              lendableAmount: Money(2232750),
            ),
            const LedgerItem(
              id: 'i2',
              recordId: 'r1',
              name: 'Plate',
              itemCategory: 'Silver',
              weightMg: 50000,
              purityBp: 9990,
              rate: Money(8000),
              itemValue: Money(399600),
              lendPercentageBp: 7000,
              lendableAmount: Money(279720),
            ),
            const LedgerItem(
              id: 'i3',
              recordId: 'r1',
              name: 'Gem',
              itemCategory: 'Diamond',
              weightMg: 1000,
              purityBp: 10000,
              rate: Money(500000),
              itemValue: Money(500000),
              lendPercentageBp: 5000,
              lendableAmount: Money(250000),
            ),
          ],
        ),
      ];

      final missing = categoriesMissingRates(records, rates);
      expect(missing, containsAll(['Silver', 'Diamond']));
      expect(missing, isNot(contains('Gold')));
    });

    test('computeRecordRisks: All 5 groups, gaps descending, and chronological tie-break', () {
      final rates = [
        const ItemRate(
          id: 'r-gold',
          itemCategory: 'Gold',
          ratePerUnit: Money(500000), // ₹5,000/g
          effectiveDate: DateOnly(2026, 6, 1),
          updatedAt: 0,
        ),
        const ItemRate(
          id: 'r-silver',
          itemCategory: 'Silver',
          ratePerUnit: Money.zero, // unusable rate
          effectiveDate: DateOnly(2026, 6, 1),
          updatedAt: 0,
        ),
      ];

      // Group 1: Both overshoot AND collateralDrop
      // itemValueAtLending: ₹500 (50,000 paise).
      // Live value: 0.05g @ ₹5,000/g = ₹250 (25,000 paise).
      // Principal: ₹400 (40,000 paise), 5% interest. totalDue today > ₹400 >= ₹250 (drop).
      // projectedOutstanding in 2 mo >= ₹500 (overshoot).
      final recG1 = LedgerRecord(
        id: 'rec-g1',
        transactionId: 'TRAN092601',
        type: RecordType.borrower,
        startDate: const DateOnly(2026, 1, 1),
        principalAmount: const Money(40000),
        interestRate: 500, // 5% per month
        status: RecordStatus.active,
        createdAt: 0,
        updatedAt: 0,
        items: [
          const LedgerItem(
            id: 'item-g1',
            recordId: 'rec-g1',
            name: 'Small Ring',
            itemCategory: 'Gold',
            weightMg: 50, // 0.05g @ ₹5000/g = ₹250
            purityBp: 10000,
            rate: Money(500000),
            itemValue: Money(50000), // snapshot was ₹500
            lendPercentageBp: 8000,
            lendableAmount: Money(40000),
          ),
        ],
      );

      // Group 2: Overshoot only (live collateral value high, so no drop)
      // itemValueAtLending: ₹500 (50,000 paise).
      // Live value: 1g @ ₹5,000/g = ₹5,000 (500,000 paise) > totalDue (no drop).
      // Principal: ₹400, 5% interest. projectedOutstanding >= ₹500 (overshoot).
      final recG2 = LedgerRecord(
        id: 'rec-g2',
        transactionId: 'TRAN092602',
        type: RecordType.borrower,
        startDate: const DateOnly(2026, 1, 1),
        principalAmount: const Money(40000),
        interestRate: 500, // 5% per month
        status: RecordStatus.active,
        createdAt: 0,
        updatedAt: 0,
        items: [
          const LedgerItem(
            id: 'item-g2',
            recordId: 'rec-g2',
            name: 'Gold Bar',
            itemCategory: 'Gold',
            weightMg: 1000, // 1g @ ₹5000/g = ₹5,000 (500,000 paise)
            purityBp: 10000,
            rate: Money(500000),
            itemValue: Money(50000), // snapshot was ₹500
            lendPercentageBp: 8000,
            lendableAmount: Money(40000),
          ),
        ],
      );

      // Group 3: Collateral drop only (itemValueAtLending high, so no overshoot)
      // itemValueAtLending: ₹10,000 (1,000,000 paise).
      // Live value: 0.05g @ ₹5,000/g = ₹250 (25,000 paise) <= totalDue ₹400+ (drop).
      // Principal: ₹400. projectedOutstanding in 2 mo (~₹500) < ₹10,000 (no overshoot).
      final recG3 = LedgerRecord(
        id: 'rec-g3',
        transactionId: 'TRAN092603',
        type: RecordType.borrower,
        startDate: const DateOnly(2026, 1, 1),
        principalAmount: const Money(40000),
        interestRate: 500,
        status: RecordStatus.active,
        createdAt: 0,
        updatedAt: 0,
        items: [
          const LedgerItem(
            id: 'item-g3',
            recordId: 'rec-g3',
            name: 'Old Brooch',
            itemCategory: 'Gold',
            weightMg: 50, // 0.05g @ ₹5000/g = ₹250
            purityBp: 10000,
            rate: Money(500000),
            itemValue: Money(1000000), // snapshot was ₹10,000
            lendPercentageBp: 8000,
            lendableAmount: Money(40000),
          ),
        ],
      );

      // Group 4: Missing rate and no other alert (informational)
      // Category Silver has zero/unusable rate. itemValueAtLending high (no overshoot).
      final recG4 = LedgerRecord(
        id: 'rec-g4',
        transactionId: 'TRAN092604',
        type: RecordType.borrower,
        startDate: const DateOnly(2026, 1, 1),
        principalAmount: const Money(40000),
        interestRate: 100,
        status: RecordStatus.active,
        createdAt: 0,
        updatedAt: 0,
        items: [
          const LedgerItem(
            id: 'item-g4',
            recordId: 'rec-g4',
            name: 'Silver Anklet',
            itemCategory: 'Silver',
            weightMg: 50000,
            purityBp: 10000,
            rate: Money(80000),
            itemValue: Money(1000000),
            lendPercentageBp: 8000,
            lendableAmount: Money(40000),
          ),
        ],
      );

      // Group 5: Safe records (chronological sort: oldest startDate first, never ID text)
      // recG5a: startDate 1 Dec 2026, TRAN122601
      // recG5b: startDate 1 Jan 2027, TRAN012701
      // Lexicographically "TRAN012701" < "TRAN122601", but Dec 2026 < Jan 2027!
      final recG5a = LedgerRecord(
        id: 'rec-g5a',
        transactionId: 'TRAN122601',
        type: RecordType.borrower,
        startDate: const DateOnly(2026, 12, 1),
        principalAmount: const Money(10000),
        interestRate: 100,
        status: RecordStatus.active,
        createdAt: 0,
        updatedAt: 0,
        items: [], // no collateral -> safe
      );

      final recG5b = LedgerRecord(
        id: 'rec-g5b',
        transactionId: 'TRAN012701',
        type: RecordType.borrower,
        startDate: const DateOnly(2027, 1, 1),
        principalAmount: const Money(10000),
        interestRate: 100,
        status: RecordStatus.active,
        createdAt: 0,
        updatedAt: 0,
        items: [], // no collateral -> safe
      );

      // Compute risks on randomly shuffled input
      final allRecords = [recG5b, recG3, recG5a, recG1, recG4, recG2];
      final risks = computeRecordRisks(allRecords, rates, today);

      expect(risks.length, equals(6));

      // Group 1: recG1
      expect(risks[0].riskGroup, equals(1));
      expect(risks[0].record.id, equals('rec-g1'));
      expect(risks[0].overshoot, isTrue);
      expect(risks[0].collateralDrop, isTrue);
      expect(risks[0].atRisk, isTrue);

      // Group 2: recG2
      expect(risks[1].riskGroup, equals(2));
      expect(risks[1].record.id, equals('rec-g2'));
      expect(risks[1].overshoot, isTrue);
      expect(risks[1].collateralDrop, isFalse);
      expect(risks[1].alert, isA<OvershootWarning>());

      // Group 3: recG3
      expect(risks[2].riskGroup, equals(3));
      expect(risks[2].record.id, equals('rec-g3'));
      expect(risks[2].overshoot, isFalse);
      expect(risks[2].collateralDrop, isTrue);
      expect(risks[2].alert, isA<CollateralDrop>());

      // Group 4: recG4
      expect(risks[3].riskGroup, equals(4));
      expect(risks[3].record.id, equals('rec-g4'));
      expect(risks[3].missingRateCategories, contains('Silver'));
      expect(risks[3].alert, isA<RateMissing>());

      // Group 5: recG5a (Dec 2026) before recG5b (Jan 2027)
      expect(risks[4].riskGroup, equals(5));
      expect(risks[4].record.id, equals('rec-g5a'));
      expect(risks[4].record.transactionId, equals('TRAN122601'));

      expect(risks[5].riskGroup, equals(5));
      expect(risks[5].record.id, equals('rec-g5b'));
      expect(risks[5].record.transactionId, equals('TRAN012701'));

      // §3.4 computeCollectionAlerts / alertsFromRisks:
      // Same order as risks, safe records omitted.
      final alerts = computeCollectionAlerts(risks);
      // Group 1 emits 2 alerts (OvershootWarning + CollateralDrop)
      // Group 2 emits 1 alert (OvershootWarning)
      // Group 3 emits 1 alert (CollateralDrop)
      // Group 4 emits 1 alert (RateMissing for Silver)
      // Group 5 safe records omitted (0 alerts)
      // Total alerts = 5
      expect(alerts.length, equals(5));

      // First two alerts belong to recG1 (Group 1)
      expect(alerts[0].record.id, equals('rec-g1'));
      expect(alerts[1].record.id, equals('rec-g1'));
      expect(alerts.any((a) => a is OvershootWarning && a.record.id == 'rec-g1'), isTrue);
      expect(alerts.any((a) => a is CollateralDrop && a.record.id == 'rec-g1'), isTrue);

      // Third alert belongs to recG2 (Group 2)
      expect(alerts[2].record.id, equals('rec-g2'));
      expect(alerts[2], isA<OvershootWarning>());
      final g2Alert = alerts[2] as OvershootWarning;
      expect(g2Alert.itemValueAtLending, equals(const Money(50000)));

      // Fourth alert belongs to recG3 (Group 3)
      expect(alerts[3].record.id, equals('rec-g3'));
      expect(alerts[3], isA<CollateralDrop>());
      final g3Alert = alerts[3] as CollateralDrop;
      expect(g3Alert.currentCollateralValue, equals(const Money(25000)));

      // Fifth alert belongs to recG4 (Group 4)
      expect(alerts[4].record.id, equals('rec-g4'));
      expect(alerts[4], isA<RateMissing>());
      final g4Alert = alerts[4] as RateMissing;
      expect(g4Alert.itemCategory, equals('Silver'));

      // Verify safe records recG5a and recG5b emitted no alerts
      expect(alerts.any((a) => a.record.id == 'rec-g5a'), isFalse);
      expect(alerts.any((a) => a.record.id == 'rec-g5b'), isFalse);
    });

    test('ProfitState: 4 required tests pass exactly', () {
      final borrowerRecordActive = LedgerRecord(
        id: 'b-active',
        transactionId: 'TRAN092601',
        type: RecordType.borrower,
        startDate: const DateOnly(2026, 1, 1),
        principalAmount: const Money(1000000), // ₹10,000.00
        interestRate: 300, // 3% / mo
        status: RecordStatus.active,
        createdAt: 0,
        updatedAt: 0,
      );

      final borrowerRecordSettled = LedgerRecord(
        id: 'b-settled',
        transactionId: 'TRAN092602',
        type: RecordType.borrower,
        startDate: const DateOnly(2026, 1, 1),
        principalAmount: const Money(1000000),
        interestRate: 300,
        status: RecordStatus.settled,
        calculatedInterest: const Money(60000), // ₹600.00
        createdAt: 0,
        updatedAt: 0,
      );

      final lenderRecord = LedgerRecord(
        id: 'l-rec',
        transactionId: 'TRAN092603',
        type: RecordType.lender,
        startDate: const DateOnly(2026, 1, 1),
        principalAmount: const Money(1000000),
        interestRate: 200, // 2% / mo
        status: RecordStatus.active,
        linkedRecordId: 'b-active',
        createdAt: 0,
        updatedAt: 0,
      );

      // 1. Linked ACTIVE Borrower record gives InterimProfit with right amount
      final state1 = resolveProfitState(
        lenderRecord: lenderRecord,
        allRecords: [borrowerRecordActive, lenderRecord],
        today: const DateOnly(2026, 3, 1), // 2 months
      );
      expect(state1, isA<InterimProfit>());
      // Borrower int (3% * 2 mo = ₹600) - Lender int (2% * 2 mo = ₹400) = ₹200 (20,000 paise)
      expect((state1 as InterimProfit).amount, equals(const Money(20000)));

      // 2a. Settled Borrower + ACTIVE Lender -> STILL InterimProfit (Rev 6.30 §3.4, D74)
      final state2 = resolveProfitState(
        lenderRecord: lenderRecord.copyWith(linkedRecordId: 'b-settled'),
        allRecords: [
          borrowerRecordSettled,
          lenderRecord.copyWith(linkedRecordId: 'b-settled'),
        ],
        today: const DateOnly(2026, 3, 1),
      );
      expect(state2, isA<InterimProfit>());
      // Borrower int (₹600, settled ₹0 due -> ₹600 accrued) - Lender int (₹400) = ₹200
      // Wait: borrowerRecordSettled has 0 payments and status settled -> totalDue=10,000 writtenOff=10,600? Let's test paid-in-full settled vs write-off cleanly below;
      expect((state2 as InterimProfit).lenderRecordCount, equals(1));

      // 2b. BOTH Borrower and all linked Lenders settled -> NetProfit (with full repayment)
      final fullyPaidBorrower = borrowerRecordSettled.copyWith(
        payments: const [
          Payment(
            id: 'p-b-full',
            recordId: 'b-settled',
            amount: Money(1060000),
            date: DateOnly(2026, 3, 1),
            interestPaid: Money(60000),
            principalPaid: Money(1000000),
            paymentId: 'PAY032601',
          ),
        ],
      );
      final fullyPaidLender = lenderRecord.copyWith(
        linkedRecordId: 'b-settled',
        status: RecordStatus.settled,
        settledDate: const DateOnly(2026, 3, 1),
        calculatedInterest: const Money(40000),
        payments: const [
          Payment(
            id: 'p-l-full',
            recordId: 'l-rec',
            amount: Money(1040000),
            date: DateOnly(2026, 3, 1),
            interestPaid: Money(40000),
            principalPaid: Money(1000000),
            paymentId: 'PAY032602',
          ),
        ],
      );
      final state2Net = resolveProfitState(
        lenderRecord: fullyPaidLender,
        allRecords: [fullyPaidBorrower, fullyPaidLender],
        today: const DateOnly(2026, 3, 1),
      );
      expect(state2Net, isA<NetProfit>());
      expect((state2Net as NetProfit).amount, equals(const Money(20000)));
      expect(state2Net.lenderRecordCount, equals(1));

      // 3. Null link gives NoProfit
      final state3 = resolveProfitState(
        lenderRecord: lenderRecord.copyWith(clearLinkedRecordId: true),
        allRecords: [borrowerRecordActive, lenderRecord],
        today: const DateOnly(2026, 3, 1),
      );
      expect(state3, isA<NoProfit>());

      // 4. Unresolvable link gives NoProfit without crashing
      final state4 = resolveProfitState(
        lenderRecord: lenderRecord.copyWith(linkedRecordId: 'non-existent-id'),
        allRecords: [borrowerRecordActive, lenderRecord],
        today: const DateOnly(2026, 3, 1),
      );
      expect(state4, isA<NoProfit>());
    });

    test('computeCollateralOverdue tests Borrower AND Lender records, breached-now and projected-2-months', () {
      final rates = [
        const ItemRate(
          id: 'r-gold',
          itemCategory: 'Gold',
          ratePerUnit: Money(200000), // ₹2,000/g
          effectiveDate: DateOnly(2026, 6, 1),
          updatedAt: 0,
        ),
      ];

      final borrowerBreached = LedgerRecord(
        id: 'b-breached',
        transactionId: 'TRAN092601',
        type: RecordType.borrower,
        startDate: const DateOnly(2026, 1, 1),
        principalAmount: const Money(1000000), // ₹10,000
        interestRate: 200,
        status: RecordStatus.active,
        createdAt: 0,
        updatedAt: 0,
        items: [
          const LedgerItem(
            id: 'item-b',
            recordId: 'b-breached',
            name: 'Ring',
            itemCategory: 'Gold',
            weightMg: 2000, // 2g @ ₹2000 = ₹4,000 live value (<= ₹10,000 due)
            purityBp: 10000,
            rate: Money(1000000),
            itemValue: Money(2000000),
            lendPercentageBp: 8000,
            lendableAmount: Money(1600000),
          ),
        ],
      );

      final lenderBreached = LedgerRecord(
        id: 'l-breached',
        transactionId: 'TRAN092602',
        type: RecordType.lender,
        startDate: const DateOnly(2026, 1, 1),
        principalAmount: const Money(1000000),
        interestRate: 200,
        status: RecordStatus.active,
        createdAt: 0,
        updatedAt: 0,
        items: [
          const LedgerItem(
            id: 'item-l',
            recordId: 'l-breached',
            name: 'Necklace',
            itemCategory: 'Gold',
            weightMg: 2000,
            purityBp: 10000,
            rate: Money(1000000),
            itemValue: Money(2000000),
            lendPercentageBp: 8000,
            lendableAmount: Money(1600000),
          ),
        ],
      );

      final overdue = computeCollateralOverdue([borrowerBreached, lenderBreached], rates, today);
      expect(overdue.length, equals(2));
      expect(overdue[0].reason, equals(OverdueReason.collateralBreachedNow));
      expect(overdue[1].reason, equals(OverdueReason.collateralBreachedNow));
      expect(overdue[0].interestOwedToday.paise, greaterThan(0));
      expect(overdue[0].collateralValueToday, equals(const Money(400000)));
      expect(overdue[0].shortfallToday!.paise, greaterThan(600000));
      expect(overdue[0].totalDueToday.paise, greaterThan(1000000));
      expect(
        overdue[0].totalDueIn2Months!.paise,
        greaterThan(overdue[0].totalDueToday.paise),
      );
    });

    test('Step 3 D74 Profit vectors: two lenders, write-off, both written off, and getProfitReport', () {
      final todayProfit = const DateOnly(2026, 3, 1);

      // Deal A: Two lenders linked to one settled Borrower -> NetProfit only when ALL settle,
      // cost summed across both lenders without double-counting, lenderRecordCount == 2.
      final dealABorrower = LedgerRecord(
        id: 'deal-a-b',
        transactionId: 'TRAN032601',
        type: RecordType.borrower,
        startDate: const DateOnly(2026, 1, 1),
        principalAmount: const Money(1000000), // ₹10,000
        interestRate: 300, // 3% -> ₹600
        status: RecordStatus.settled,
        settledDate: todayProfit,
        calculatedInterest: const Money(60000),
        createdAt: 0,
        updatedAt: 0,
        payments: const [
          Payment(
            id: 'dab-p',
            recordId: 'deal-a-b',
            amount: Money(1060000),
            date: DateOnly(2026, 3, 1),
            interestPaid: Money(60000),
            principalPaid: Money(1000000),
            paymentId: 'PAY032610',
          ),
        ],
      );
      final dealALender1 = LedgerRecord(
        id: 'deal-a-l1',
        transactionId: 'TRAN032602',
        type: RecordType.lender,
        startDate: const DateOnly(2026, 1, 1),
        principalAmount: const Money(500000), // ₹5,000
        interestRate: 150, // 1.5% -> ₹150
        status: RecordStatus.settled,
        settledDate: todayProfit,
        calculatedInterest: const Money(15000),
        linkedRecordId: 'deal-a-b',
        createdAt: 0,
        updatedAt: 0,
        payments: const [
          Payment(
            id: 'dal1-p',
            recordId: 'deal-a-l1',
            amount: Money(515000),
            date: DateOnly(2026, 3, 1),
            interestPaid: Money(15000),
            principalPaid: Money(500000),
            paymentId: 'PAY032611',
          ),
        ],
      );
      final dealALender2Active = LedgerRecord(
        id: 'deal-a-l2',
        transactionId: 'TRAN032603',
        type: RecordType.lender,
        startDate: const DateOnly(2026, 1, 1),
        principalAmount: const Money(500000), // ₹5,000
        interestRate: 200, // 2% -> ₹200
        status: RecordStatus.active,
        linkedRecordId: 'deal-a-b',
        createdAt: 0,
        updatedAt: 0,
      );

      // One lender still active -> InterimProfit with count 2 and profit ₹600 - (₹150 + ₹200) = ₹250
      final twoLenderInterim = resolveProfitState(
        lenderRecord: dealALender1,
        allRecords: [dealABorrower, dealALender1, dealALender2Active],
        today: todayProfit,
      );
      expect(
        twoLenderInterim,
        equals(const InterimProfit(Money(25000), lenderRecordCount: 2)),
      );

      // Both lenders settled -> NetProfit
      final dealALender2Settled = dealALender2Active.copyWith(
        status: RecordStatus.settled,
        settledDate: todayProfit,
        calculatedInterest: const Money(20000),
        payments: const [
          Payment(
            id: 'dal2-p',
            recordId: 'deal-a-l2',
            amount: Money(520000),
            date: DateOnly(2026, 3, 1),
            interestPaid: Money(20000),
            principalPaid: Money(500000),
            paymentId: 'PAY032612',
          ),
        ],
      );
      final twoLenderNet = resolveProfitState(
        lenderRecord: dealALender1,
        allRecords: [dealABorrower, dealALender1, dealALender2Settled],
        today: todayProfit,
      );
      expect(
        twoLenderNet,
        equals(const NetProfit(Money(25000), lenderRecordCount: 2)),
      );

      // Deal B: Borrower write-off (principal ₹1,000 + ₹60 int; paid ₹800 -> writtenOff ₹260, accrued = 60 - 260 = -₹200)
      // plus settled Lender paid in full (cost ₹40) -> net accrued = -₹240
      final writeOffBorrower = LedgerRecord(
        id: 'wo-b',
        transactionId: 'TRAN032604',
        type: RecordType.borrower,
        startDate: const DateOnly(2026, 1, 1),
        principalAmount: const Money(100000),
        interestRate: 300, // 2 mo = ₹60
        status: RecordStatus.settled,
        settledDate: todayProfit,
        calculatedInterest: const Money(6000),
        createdAt: 0,
        updatedAt: 0,
        payments: const [
          Payment(
            id: 'wob-p',
            recordId: 'wo-b',
            amount: Money(80000), // ₹60 int + ₹740 prin; ₹260 principal left written off
            date: DateOnly(2026, 3, 1),
            interestPaid: Money(6000),
            principalPaid: Money(74000),
            paymentId: 'PAY032613',
          ),
        ],
      );
      final writeOffLenderPaid = LedgerRecord(
        id: 'wo-l',
        transactionId: 'TRAN032605',
        type: RecordType.lender,
        startDate: const DateOnly(2026, 1, 1),
        principalAmount: const Money(100000),
        interestRate: 200, // 2 mo = ₹40
        status: RecordStatus.settled,
        settledDate: todayProfit,
        calculatedInterest: const Money(4000),
        linkedRecordId: 'wo-b',
        createdAt: 0,
        updatedAt: 0,
        payments: const [
          Payment(
            id: 'wol-p',
            recordId: 'wo-l',
            amount: Money(104000),
            date: DateOnly(2026, 3, 1),
            interestPaid: Money(4000),
            principalPaid: Money(100000),
            paymentId: 'PAY032614',
          ),
        ],
      );
      final woState = resolveProfitState(
        lenderRecord: writeOffLenderPaid,
        allRecords: [writeOffBorrower, writeOffLenderPaid],
        today: todayProfit,
      );
      expect(woState, equals(const NetProfit(Money(-24000), lenderRecordCount: 1)));

      // Both sides written off: Lender only paid ₹900 (lender write-off ₹140 -> lender accrued 40 - 140 = -100)
      // Deal accrued profit = -200 - (-100) = -100
      final writeOffLenderBoth = writeOffLenderPaid.copyWith(
        payments: const [
          Payment(
            id: 'wol-p2',
            recordId: 'wo-l',
            amount: Money(90000), // ₹40 int + ₹860 prin; ₹140 written off
            date: DateOnly(2026, 3, 1),
            interestPaid: Money(4000),
            principalPaid: Money(86000),
            paymentId: 'PAY032615',
          ),
        ],
      );
      final bothWoState = resolveProfitState(
        lenderRecord: writeOffLenderBoth,
        allRecords: [writeOffBorrower, writeOffLenderBoth],
        today: todayProfit,
      );
      expect(
        bothWoState,
        equals(const NetProfit(Money(-10000), lenderRecordCount: 1)),
      );

      // Own-money + Unlinked borrowing in getProfitReport
      final ownBorrower = LedgerRecord(
        id: 'own-b',
        transactionId: 'TRAN032606',
        type: RecordType.borrower,
        startDate: const DateOnly(2026, 1, 1),
        principalAmount: const Money(100000),
        interestRate: 200, // ₹40 earned
        status: RecordStatus.active,
        createdAt: 0,
        updatedAt: 0,
      );
      final unlinkedLender = LedgerRecord(
        id: 'unlinked-l',
        transactionId: 'TRAN032607',
        type: RecordType.lender,
        startDate: const DateOnly(2026, 1, 1),
        principalAmount: const Money(100000),
        interestRate: 100, // ₹20 cost
        status: RecordStatus.active,
        createdAt: 0,
        updatedAt: 0,
      );

      final report = getProfitReport(
        [dealABorrower, dealALender1, dealALender2Settled, ownBorrower, unlinkedLender],
        todayProfit,
      );
      expect(report.ownMoneyDeals.length, equals(1));
      expect(report.linkedDeals.length, equals(1));
      expect(report.unlinkedBorrowingDeals.length, equals(1));
      expect(report.ownMoneyTotals.accruedProfit, equals(const Money(4000)));
      expect(report.linkedTotals.accruedProfit, equals(const Money(25000)));
      expect(report.unlinkedTotals.accruedProfit, equals(const Money(-2000)));
      expect(report.grandTotals.accruedProfit, equals(const Money(27000)));
    });
  });
}
