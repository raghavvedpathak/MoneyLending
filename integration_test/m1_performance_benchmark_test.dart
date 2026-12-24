import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:money_lending/core/clock/clock.dart';
import 'package:money_lending/core/data/database/database.dart';
import 'package:money_lending/core/data/repositories/drift_item_rate_repository.dart';
import 'package:money_lending/core/data/repositories/drift_record_repository.dart';
import 'package:money_lending/core/domain/date_only.dart';
import 'package:money_lending/core/domain/ledger_record.dart';
import 'package:money_lending/core/engine/ledger_engine.dart';
import 'package:path/path.dart' as p;

import 'perf_seeder.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  const int budgetMs = 300;
  const today = DateOnly(2026, 9, 20);

  late Directory tempDir;
  late File dbFile;
  late AppDatabase db;
  late DriftRecordRepository recordRepo;
  late DriftItemRateRepository rateRepo;

  setUp(() async {
    Clock.reset();
    Clock.setTestDateTime(DateTime(2026, 9, 20, 10, 0, 0));
    tempDir = await Directory.systemTemp.createTemp('ml_perf_bench_');
    dbFile = File(p.join(tempDir.path, 'perf_bench.sqlite'));
    db = AppDatabase.forTesting(openFileConnection(dbFile));
    recordRepo = DriftRecordRepository(db);
    rateRepo = DriftItemRateRepository(db);
  });

  tearDown(() async {
    await db.close();
    Clock.reset();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('§4.3 M1 Performance Budget Gate (5k records / 10k items / 20k payments)', () {
    testWidgets(
      'Data layer and pure engine budgets each finish in at most 300 ms',
      (tester) async {
        final seedSummary = await const PerfSeeder(seed: 4202026).seedDatabase(db);
        expect(seedSummary.borrowers, equals(PerfSeeder.targetBorrowers));
        expect(seedSummary.lenders, equals(PerfSeeder.targetLenders));
        expect(seedSummary.records, equals(PerfSeeder.targetRecords));
        expect(seedSummary.items, equals(PerfSeeder.targetItems));
        expect(seedSummary.payments, equals(PerfSeeder.targetPayments));

        // 1. First emission of watchAllActiveRecords() (fresh DB connection to reflect real launch read)
        await db.close();
        db = AppDatabase.forTesting(openFileConnection(dbFile));
        recordRepo = DriftRecordRepository(db);
        rateRepo = DriftItemRateRepository(db);

        final swWatchActive = Stopwatch()..start();
        final List<LedgerRecord> activeRecords =
            await recordRepo.watchAllActiveRecords().first;
        swWatchActive.stop();

        expect(activeRecords.length, equals(seedSummary.activeRecords));

        // Load all records (all statuses) for cash-basis Monthly tab calculation
        final allRecords = await recordRepo.getAllRecordsOnce();
        expect(allRecords.length, equals(PerfSeeder.targetRecords));

        final currentRates = await rateRepo.getCurrentRatesOnce();
        expect(currentRates.length, equals(2));

        // 2. getDashboard()
        final swDashboard = Stopwatch()..start();
        final dashboard = getDashboard(activeRecords, today);
        swDashboard.stop();
        expect(dashboard.activeBorrowerCount, greaterThan(0));

        // 3. getBorrowerReports()
        final swBorrowerReports = Stopwatch()..start();
        final borrowerReports = getBorrowerReports(activeRecords, today);
        swBorrowerReports.stop();
        expect(borrowerReports.length, equals(PerfSeeder.targetBorrowers));

        // 4. getLenderReports()
        final swLenderReports = Stopwatch()..start();
        final lenderReports = getLenderReports(activeRecords, today);
        swLenderReports.stop();
        expect(lenderReports.length, equals(PerfSeeder.targetLenders));

        // 5. getMonthlyInterest() across all 5,000 records / 20,000 payments
        final swMonthly = Stopwatch()..start();
        final monthly = getMonthlyInterest(allRecords);
        swMonthly.stop();
        expect(monthly, isNotEmpty);

        // 6. getPastEndDateOverdue() + computeCollateralOverdue()
        final swOverdue = Stopwatch()..start();
        final pastEndOverdue = getPastEndDateOverdue(activeRecords, today);
        final collateralOverdue =
            computeCollateralOverdue(activeRecords, currentRates, today);
        final mergedOverdue = mergeOverdueRecords(
          pastEndOverdue,
          collateralOverdue,
          rates: currentRates,
        );
        swOverdue.stop();
        expect(mergedOverdue, isNotNull);

        debugPrint('=== §4.3 M1 PERFORMANCE TIMINGS (budget <= $budgetMs ms) ===');
        debugPrint('  Seed 5k/10k/20k/500/50     : ${seedSummary.elapsedMs} ms');
        debugPrint('  watchAllActiveRecords.first: ${swWatchActive.elapsedMilliseconds} ms');
        debugPrint('  getDashboard()             : ${swDashboard.elapsedMilliseconds} ms');
        debugPrint('  getBorrowerReports()       : ${swBorrowerReports.elapsedMilliseconds} ms');
        debugPrint('  getLenderReports()         : ${swLenderReports.elapsedMilliseconds} ms');
        debugPrint('  getMonthlyInterest()       : ${swMonthly.elapsedMilliseconds} ms');
        debugPrint('  getOverdue + collateral    : ${swOverdue.elapsedMilliseconds} ms');
        debugPrint('=============================================================');

        binding.reportData = <String, dynamic>{
          'm1_timings_ms': <String, int>{
            'seed_ms': seedSummary.elapsedMs,
            'watchAllActiveRecords_first_ms': swWatchActive.elapsedMilliseconds,
            'getDashboard_ms': swDashboard.elapsedMilliseconds,
            'getBorrowerReports_ms': swBorrowerReports.elapsedMilliseconds,
            'getLenderReports_ms': swLenderReports.elapsedMilliseconds,
            'getMonthlyInterest_ms': swMonthly.elapsedMilliseconds,
            'getOverdue_plus_collateral_ms': swOverdue.elapsedMilliseconds,
          },
        };

        expect(
          swWatchActive.elapsedMilliseconds,
          lessThanOrEqualTo(budgetMs),
          reason: 'watchAllActiveRecords().first exceeded $budgetMs ms',
        );
        expect(
          swDashboard.elapsedMilliseconds,
          lessThanOrEqualTo(budgetMs),
          reason: 'getDashboard() exceeded $budgetMs ms',
        );
        expect(
          swBorrowerReports.elapsedMilliseconds,
          lessThanOrEqualTo(budgetMs),
          reason: 'getBorrowerReports() exceeded $budgetMs ms',
        );
        expect(
          swLenderReports.elapsedMilliseconds,
          lessThanOrEqualTo(budgetMs),
          reason: 'getLenderReports() exceeded $budgetMs ms',
        );
        expect(
          swMonthly.elapsedMilliseconds,
          lessThanOrEqualTo(budgetMs),
          reason: 'getMonthlyInterest() exceeded $budgetMs ms',
        );
        expect(
          swOverdue.elapsedMilliseconds,
          lessThanOrEqualTo(budgetMs),
          reason: 'getOverdue() + computeCollateralOverdue() exceeded $budgetMs ms',
        );
      },
    );
  });
}
