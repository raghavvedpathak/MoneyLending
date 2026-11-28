import 'dart:math';

import 'package:drift/drift.dart';
import 'package:money_lending/core/clock/clock.dart';
import 'package:money_lending/core/data/database/database.dart';
import 'package:money_lending/core/domain/date_only.dart';
import 'package:money_lending/core/domain/enums.dart';
import 'package:money_lending/core/domain/record_type.dart';
import 'package:money_lending/core/engine/ledger_engine.dart';

/// Result counts returned by [PerfSeeder.seed].
class PerfSeedSummary {
  final int borrowers;
  final int lenders;
  final int records;
  final int activeRecords;
  final int items;
  final int payments;
  final int elapsedMs;

  const PerfSeedSummary({
    required this.borrowers,
    required this.lenders,
    required this.records,
    required this.activeRecords,
    required this.items,
    required this.payments,
    required this.elapsedMs,
  });
}

/// Fixed-seed performance dataset generator (§4.3).
///
/// Builds from a fixed seed:
/// - 500 borrowers
/// - 50 lenders
/// - 5,000 records
/// - 10,000 items
/// - 20,000 payments
class PerfSeeder {
  static const int targetBorrowers = 500;
  static const int targetLenders = 50;
  static const int targetRecords = 5000;
  static const int targetItems = 10000;
  static const int targetPayments = 20000;

  final int seed;

  const PerfSeeder({this.seed = 4202026});

  String _nextUuidV4(Random rng) {
    final bytes = List<int>.generate(16, (_) => rng.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    String hex2(int v) => v.toRadixString(16).padLeft(2, '0');
    return '${hex2(bytes[0])}${hex2(bytes[1])}${hex2(bytes[2])}${hex2(bytes[3])}-'
        '${hex2(bytes[4])}${hex2(bytes[5])}-'
        '${hex2(bytes[6])}${hex2(bytes[7])}-'
        '${hex2(bytes[8])}${hex2(bytes[9])}-'
        '${hex2(bytes[10])}${hex2(bytes[11])}${hex2(bytes[12])}'
        '${hex2(bytes[13])}${hex2(bytes[14])}${hex2(bytes[15])}';
  }

  /// Populates [db] deterministically inside a single transaction using chunked batches.
  Future<PerfSeedSummary> seedDatabase(AppDatabase db) async {
    final sw = Stopwatch()..start();
    final rng = Random(seed);
    final nowEpoch = Clock.nowUtcEpoch();

    // Start months in FY 2025-26 across 10 months (Jun 2025 .. Mar 2026)
    const startMonths = <({int year, int month})>[
      (year: 2025, month: 6),
      (year: 2025, month: 7),
      (year: 2025, month: 8),
      (year: 2025, month: 9),
      (year: 2025, month: 10),
      (year: 2025, month: 11),
      (year: 2025, month: 12),
      (year: 2026, month: 1),
      (year: 2026, month: 2),
      (year: 2026, month: 3),
    ];

    final borrowerIds = <String>[];
    final borrowerCompanions = <BorrowersCompanion>[];
    for (int i = 1; i <= targetBorrowers; i++) {
      final id = _nextUuidV4(rng);
      borrowerIds.add(id);
      final displayId = 'CUST25-26-${i.toString().padLeft(2, '0')}';
      borrowerCompanions.add(
        BorrowersCompanion.insert(
          id: id,
          displayId: displayId,
          name: 'Customer $i',
          phone: '98${(10000000 + rng.nextInt(89999999)).toString()}',
          address: '${10 + (i % 90)} Market Road, Ward ${1 + (i % 15)}',
          photoFile: Value('borrowers/${displayId}_photo_$i.jpg'),
          createdAt: nowEpoch - (targetBorrowers - i) * 60,
          updatedAt: nowEpoch - (targetBorrowers - i) * 60,
        ),
      );
    }

    final lenderIds = <String>[];
    final lenderCompanions = <LendersCompanion>[];
    for (int i = 1; i <= targetLenders; i++) {
      final id = _nextUuidV4(rng);
      lenderIds.add(id);
      final isInst = i % 3 == 0;
      lenderCompanions.add(
        LendersCompanion.insert(
          id: id,
          displayId: 'LEND25-26-${i.toString().padLeft(2, '0')}',
          lenderType: isInst ? LenderType.institution : LenderType.individual,
          name: isInst ? 'Finance Bank $i' : 'Lender $i',
          phone: '97${(10000000 + rng.nextInt(89999999)).toString()}',
          institutionDetails: Value(
            isInst ? 'Branch $i, Commercial Complex' : null,
          ),
          notes: Value(isInst ? 'Gold credit line $i' : null),
          createdAt: nowEpoch - (targetLenders - i) * 120,
          updatedAt: nowEpoch - (targetLenders - i) * 120,
        ),
      );
    }

    final rateCompanions = <ItemRatesCompanion>[
      ItemRatesCompanion.insert(
        id: _nextUuidV4(rng),
        itemCategory: 'Gold',
        ratePerUnit: const Money(620000),
        effectiveDate: const DateOnly(2026, 1, 1),
        updatedAt: nowEpoch,
      ),
      ItemRatesCompanion.insert(
        id: _nextUuidV4(rng),
        itemCategory: 'Gold',
        ratePerUnit: const Money(650000),
        effectiveDate: const DateOnly(2026, 9, 1),
        updatedAt: nowEpoch,
      ),
      ItemRatesCompanion.insert(
        id: _nextUuidV4(rng),
        itemCategory: 'Silver',
        ratePerUnit: const Money(8000),
        effectiveDate: const DateOnly(2026, 1, 1),
        updatedAt: nowEpoch,
      ),
      ItemRatesCompanion.insert(
        id: _nextUuidV4(rng),
        itemCategory: 'Silver',
        ratePerUnit: const Money(8500),
        effectiveDate: const DateOnly(2026, 9, 1),
        updatedAt: nowEpoch,
      ),
    ];

    final txSeqPerPrefix = <String, int>{};
    final paySeqPerPrefix = <String, int>{};
    final recordCompanions = <RecordsCompanion>[];
    final itemCompanions = <LedgerItemsCompanion>[];
    final paymentCompanions = <PaymentsCompanion>[];

    // Track borrower records and their first item so lender records can link cleanly
    final borrowerRecordIds = <String>[];
    final borrowerFirstItemIds = <String>[];

    int activeCount = 0;

    for (int i = 0; i < targetRecords; i++) {
      final isBorrowerRecord = i < 4000; // 4,000 borrower + 1,000 lender
      // Distribute settled records evenly per party so all 500 borrowers & 50 lenders stay active.
      final bool isActive = isBorrowerRecord
          ? ((i ~/ targetBorrowers) % 5 != 0)
          : (((i - 4000) ~/ targetLenders) % 5 != 0);
      if (isActive) activeCount++;

      final monthSlot = startMonths[i % startMonths.length];
      final day = 1 + (rng.nextInt(26));
      final startDate = DateOnly(monthSlot.year, monthSlot.month, day);
      final txPrefix =
          'TRAN${monthSlot.month.toString().padLeft(2, '0')}${(monthSlot.year % 100).toString().padLeft(2, '0')}';
      final txSeq = (txSeqPerPrefix[txPrefix] ?? 0) + 1;
      txSeqPerPrefix[txPrefix] = txSeq;
      final transactionId = formatDisplayId(txPrefix, txSeq);

      final principalRupees = 10000 + rng.nextInt(90000);
      final principal = Money(principalRupees * 100);
      final interestRateBp = isBorrowerRecord
          ? 200 + rng.nextInt(4) * 50 // 2.00%..3.50%
          : 125 + rng.nextInt(3) * 25; // 1.25%..1.75%

      final recId = _nextUuidV4(rng);
      String? linkedRecordId;
      String? linkedSourceItemId;
      if (!isBorrowerRecord && borrowerRecordIds.isNotEmpty) {
        final linkIndex = i % borrowerRecordIds.length;
        linkedRecordId = borrowerRecordIds[linkIndex];
        linkedSourceItemId = borrowerFirstItemIds[linkIndex];
      }

      final settledDate = isActive ? null : const DateOnly(2026, 8, 25);
      final calcInterest = isActive
          ? null
          : Money(mulDivRound(principal.paise * interestRateBp, 10, 20000));

      recordCompanions.add(
        RecordsCompanion.insert(
          id: recId,
          transactionId: transactionId,
          type: isBorrowerRecord ? RecordType.borrower : RecordType.lender,
          borrowerId: Value(
            isBorrowerRecord ? borrowerIds[i % targetBorrowers] : null,
          ),
          lenderId: Value(
            isBorrowerRecord ? null : lenderIds[i % targetLenders],
          ),
          startDate: startDate,
          principalAmount: principal,
          interestRate: interestRateBp,
          status: isActive ? RecordStatus.active : RecordStatus.settled,
          settledDate: Value(settledDate),
          calculatedInterest: Value(calcInterest),
          linkedRecordId: Value(linkedRecordId),
          createdAt: nowEpoch - (targetRecords - i) * 30,
          updatedAt: nowEpoch - (targetRecords - i) * 30,
        ),
      );

      // 2 items per record => 10,000 items
      for (int itemIdx = 0; itemIdx < 2; itemIdx++) {
        final itemId = _nextUuidV4(rng);
        if (isBorrowerRecord && itemIdx == 0) {
          borrowerRecordIds.add(recId);
          borrowerFirstItemIds.add(itemId);
        }

        final isGold = (i + itemIdx) % 4 != 3; // 75% Gold, 25% Silver
        final category = isGold ? 'Gold' : 'Silver';
        final rate = isGold ? const Money(650000) : const Money(8500);
        final weightMg = isGold
            ? 5000 + rng.nextInt(45000)
            : 25000 + rng.nextInt(200000);
        final purityBp = isGold ? 9160 : 9250;
        final itemVal = Money(
          mulDivRound(mulDivRound(weightMg, purityBp, 10000), rate.paise, 1000),
        );
        const lendPct = 7500;
        final lendable = Money(mulDivRound(itemVal.paise, lendPct, 10000));

        itemCompanions.add(
          LedgerItemsCompanion.insert(
            id: itemId,
            recordId: recId,
            name: '$category Ornament ${i * 2 + itemIdx + 1}',
            itemCategory: category,
            weight: weightMg,
            purity: purityBp,
            rate: rate,
            itemValue: itemVal,
            lendPercentage: lendPct,
            lendableAmount: lendable,
            sourceItemId: Value(
              (!isBorrowerRecord && itemIdx == 0) ? linkedSourceItemId : null,
            ),
          ),
        );
      }

      // 4 payments per record => 20,000 payments
      for (int payIdx = 0; payIdx < 4; payIdx++) {
        final payDate = addMonths(startDate, payIdx + 1);
        final pMonth = payDate.month.toString().padLeft(2, '0');
        final pYear = (payDate.year % 100).toString().padLeft(2, '0');
        final payPrefix = 'PAY$pMonth$pYear';
        final paySeq = (paySeqPerPrefix[payPrefix] ?? 0) + 1;
        paySeqPerPrefix[payPrefix] = paySeq;

        final intPaid = Money(mulDivRound(principal.paise, interestRateBp, 10000));
        final prinPaid = const Money(50000);
        final totalPay = intPaid + prinPaid;

        paymentCompanions.add(
          PaymentsCompanion.insert(
            id: _nextUuidV4(rng),
            recordId: recId,
            amount: totalPay,
            date: payDate,
            interestPaid: intPaid,
            principalPaid: prinPaid,
            paymentId: formatDisplayId(payPrefix, paySeq),
          ),
        );
      }
    }

    await db.transaction(() async {
      await db.into(db.settings).insertOnConflictUpdate(
            const SettingsCompanion(
              id: Value(1),
              defaultInterestRate: Value(200),
              dataRevision: Value(1),
            ),
          );
      await _batchInsert(db, db.borrowers, borrowerCompanions);
      await _batchInsert(db, db.lenders, lenderCompanions);
      await _batchInsert(db, db.itemRates, rateCompanions);
      await _batchInsert(db, db.records, recordCompanions);
      await _batchInsert(db, db.ledgerItems, itemCompanions);
      await _batchInsert(db, db.payments, paymentCompanions);
    });

    sw.stop();
    return PerfSeedSummary(
      borrowers: borrowerCompanions.length,
      lenders: lenderCompanions.length,
      records: recordCompanions.length,
      activeRecords: activeCount,
      items: itemCompanions.length,
      payments: paymentCompanions.length,
      elapsedMs: sw.elapsedMilliseconds,
    );
  }

  Future<void> _batchInsert<T extends Table, D>(
    AppDatabase db,
    TableInfo<T, D> table,
    List<Insertable<D>> rows,
  ) async {
    const chunkSize = 1000;
    for (int offset = 0; offset < rows.length; offset += chunkSize) {
      final end = min(offset + chunkSize, rows.length);
      final slice = rows.sublist(offset, end);
      await db.batch((batch) {
        batch.insertAll(table, slice);
      });
    }
  }
}
