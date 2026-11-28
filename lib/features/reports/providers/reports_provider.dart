import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/clock/today_provider.dart';
import '../../../core/data/providers/repository_providers.dart';
import '../../../core/domain/dashboard_stats.dart';
import '../../../core/domain/date_only.dart';
import '../../../core/domain/enums.dart';
import '../../../core/domain/ledger_record.dart';
import '../../../core/domain/overdue.dart';
import '../../../core/domain/party.dart';
import '../../../core/domain/record_type.dart';
import '../../../core/domain/reports.dart';
import '../../../core/domain/risk.dart';
import '../../../core/engine/ledger_engine.dart';
import '../../../core/ui/ui_state.dart';

/// Enriched row rendered on the Overdue sub-tab (§Step 8, R66-10).
///
/// Merges all distinct [OverdueReason] badges for one record onto a single row
/// and resolves party name + displayId according to [LedgerRecord.type].
class OverdueReportRow {
  final LedgerRecord record;
  final List<OverdueReason> reasons;
  final int daysWithoutActivity;
  final String partyId;
  final String partyName;
  final String partyDisplayId;
  final Money totalDue;

  const OverdueReportRow({
    required this.record,
    required this.reasons,
    required this.daysWithoutActivity,
    required this.partyId,
    required this.partyName,
    required this.partyDisplayId,
    required this.totalDue,
  });

  OverdueReason get primaryReason => reasons.first;
}

/// Enriched row rendered on the Lenders sub-tab (§Step 8, R66-13).
class LenderReportRow {
  final LenderReport report;
  final LenderType lenderType;

  const LenderReportRow({
    required this.report,
    required this.lenderType,
  });
}

/// Immutable snapshot driving all 5 Reports sub-tabs (§Step 8).
class ReportsViewData {
  final DateOnly today;
  final DashboardStats overview;
  final List<MonthlyEarning> monthlyEarnings;
  final List<OverdueReportRow> overdueRows;
  final List<String> missingRateCategories;
  final List<BorrowerReport> borrowerReports;
  final List<LenderReportRow> lenderRows;
  final Set<String> overdueRecordIds;
  final List<LedgerRecord> activeRecords;
  final List<Borrower> borrowers;
  final List<Lender> lenders;

  const ReportsViewData({
    required this.today,
    required this.overview,
    required this.monthlyEarnings,
    required this.overdueRows,
    required this.missingRateCategories,
    required this.borrowerReports,
    required this.lenderRows,
    this.overdueRecordIds = const <String>{},
    this.activeRecords = const <LedgerRecord>[],
    this.borrowers = const <Borrower>[],
    this.lenders = const <Lender>[],
  });

  factory ReportsViewData.compute({
    required DateOnly today,
    required List<LedgerRecord> activeRecords,
    required List<LedgerRecord> allRecords,
    required List<Borrower> borrowers,
    required List<Lender> lenders,
    required List<ItemRate> rates,
  }) {
    final borrowersById = <String, Borrower>{
      for (final b in borrowers) b.id: b,
    };
    final lendersById = <String, Lender>{
      for (final l in lenders) l.id: l,
    };

    // 1. Overview — exact same getDashboard(activeRecords, today) as Dashboard
    final overview = getDashboard(activeRecords, today);

    // 2. Monthly — cash-basis across EVERY status (watchAllRecords)
    final monthlyEarnings = getMonthlyInterest(allRecords);

    // 3. Overdue — getOverdue + computeCollateralOverdue + mergeOverdueRecords
    final activityOverdue = getOverdue(activeRecords, today);
    final collateralOverdue = computeCollateralOverdue(activeRecords, rates, today);
    final mergedOverdue = mergeOverdueRecords(activityOverdue, collateralOverdue);

    final reasonsByRecordId = <String, Set<OverdueReason>>{};
    final daysByRecordId = <String, int>{};
    for (final o in activityOverdue) {
      reasonsByRecordId.putIfAbsent(o.record.id, () => <OverdueReason>{}).add(o.reason);
      daysByRecordId[o.record.id] = o.daysWithoutActivity;
    }
    for (final o in collateralOverdue) {
      reasonsByRecordId.putIfAbsent(o.record.id, () => <OverdueReason>{}).add(o.reason);
    }

    int reasonRank(OverdueReason reason) {
      switch (reason) {
        case OverdueReason.collateralBreachedNow:
          return 0;
        case OverdueReason.collateralProjected2Months:
          return 1;
        case OverdueReason.noActivity:
          return 2;
      }
    }

    final overdueIds = <String>{};
    final overdueRows = <OverdueReportRow>[];
    for (final m in mergedOverdue) {
      final rec = m.record;
      overdueIds.add(rec.id);

      final rawReasons =
          reasonsByRecordId[rec.id] ?? <OverdueReason>{m.reason};
      final sortedReasons = rawReasons.toList()
        ..sort((a, b) => reasonRank(a).compareTo(reasonRank(b)));

      final String partyId;
      final String partyName;
      final String partyDisplayId;
      if (rec.type == RecordType.borrower) {
        final b = rec.borrowerId != null ? borrowersById[rec.borrowerId!] : null;
        partyId = rec.borrowerId ?? '';
        partyName = b?.name ?? '';
        partyDisplayId = b?.displayId ?? '';
      } else {
        final l = rec.lenderId != null ? lendersById[rec.lenderId!] : null;
        partyId = rec.lenderId ?? '';
        partyName = l?.name ?? '';
        partyDisplayId = l?.displayId ?? '';
      }

      overdueRows.add(
        OverdueReportRow(
          record: rec,
          reasons: sortedReasons,
          daysWithoutActivity: daysByRecordId[rec.id] ?? m.daysWithoutActivity,
          partyId: partyId,
          partyName: partyName,
          partyDisplayId: partyDisplayId,
          totalDue: calculateRecordFinancials(rec, today).totalDue,
        ),
      );
    }

    overdueRows.sort((a, b) {
      final cmpReason =
          reasonRank(a.primaryReason).compareTo(reasonRank(b.primaryReason));
      if (cmpReason != 0) return cmpReason;
      final cmpDue = b.totalDue.paise.compareTo(a.totalDue.paise);
      if (cmpDue != 0) return cmpDue;
      return a.record.startDate.compareTo(b.record.startDate);
    });

    final missingRateCategories =
        categoriesMissingRates(activeRecords, rates).toList()
          ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));

    // 4. Borrowers — enrich 5 §3.5 fields from borrowersById
    final rawBorrowerReports = getBorrowerReports(
      activeRecords,
      today,
      overdueRecordIds: overdueIds,
    );
    final borrowerReports = <BorrowerReport>[
      for (final r in rawBorrowerReports)
        BorrowerReport(
          borrowerId: r.borrowerId,
          displayId: borrowersById[r.borrowerId]?.displayId ?? r.displayId,
          name: borrowersById[r.borrowerId]?.name ?? r.name,
          phone: borrowersById[r.borrowerId]?.phone ?? r.phone,
          activeRecordCount: r.activeRecordCount,
          totalPrincipalLent: r.totalPrincipalLent,
          totalInterestAccrued: r.totalInterestAccrued,
          totalPaid: r.totalPaid,
          totalDue: r.totalDue,
          isOverdue: r.isOverdue,
        ),
    ]..sort((a, b) {
        final cmpDue = b.totalDue.paise.compareTo(a.totalDue.paise);
        if (cmpDue != 0) return cmpDue;
        final cmpName = a.name.toLowerCase().compareTo(b.name.toLowerCase());
        if (cmpName != 0) return cmpName;
        return a.displayId.compareTo(b.displayId);
      });

    // 5. Lenders — enrich 5 §3.5 fields + LenderType (R66-13)
    final rawLenderReports = getLenderReports(
      activeRecords,
      today,
      overdueRecordIds: overdueIds,
    );
    final lenderRows = <LenderReportRow>[
      for (final r in rawLenderReports)
        LenderReportRow(
          report: LenderReport(
            lenderId: r.lenderId,
            displayId: lendersById[r.lenderId]?.displayId ?? r.displayId,
            name: lendersById[r.lenderId]?.name ?? r.name,
            phone: lendersById[r.lenderId]?.phone ?? r.phone,
            activeRecordCount: r.activeRecordCount,
            totalPrincipalBorrowed: r.totalPrincipalBorrowed,
            totalInterestPayable: r.totalInterestPayable,
            totalPaid: r.totalPaid,
            totalDueToLender: r.totalDueToLender,
            isOverdue: r.isOverdue,
          ),
          lenderType:
              lendersById[r.lenderId]?.lenderType ?? LenderType.individual,
        ),
    ]..sort((a, b) {
        final cmpDue = b.report.totalDueToLender.paise
            .compareTo(a.report.totalDueToLender.paise);
        if (cmpDue != 0) return cmpDue;
        final cmpName = a.report.name
            .toLowerCase()
            .compareTo(b.report.name.toLowerCase());
        if (cmpName != 0) return cmpName;
        return a.report.displayId.compareTo(b.report.displayId);
      });

    return ReportsViewData(
      today: today,
      overview: overview,
      monthlyEarnings: monthlyEarnings,
      overdueRows: overdueRows,
      missingRateCategories: missingRateCategories,
      borrowerReports: borrowerReports,
      lenderRows: lenderRows,
      overdueRecordIds: overdueIds,
      activeRecords: activeRecords,
      borrowers: borrowers,
      lenders: lenders,
    );
  }
}

/// Manages active sub-tab index ONLY (`0..4`; no selectedBorrower/selectedLender) (§Step 8).
class ReportsNotifier extends Notifier<int> {
  static const int tabOverview = 0;
  static const int tabMonthly = 1;
  static const int tabOverdue = 2;
  static const int tabBorrowers = 3;
  static const int tabLenders = 4;

  @override
  int build() => tabOverview;

  int get activeSubTab => state;

  void setSubTab(int index) {
    final clamped = index.clamp(tabOverview, tabLenders);
    if (state != clamped) {
      state = clamped;
    }
  }
}

final reportsNotifierProvider = NotifierProvider<ReportsNotifier, int>(
  ReportsNotifier.new,
);

/// Reactive provider aggregating live Streams + todayProvider for [ReportsScreen].
final reportsDataProvider = Provider<UiState<ReportsViewData>>((ref) {
  final today = ref.watch(todayProvider);
  final activeAsync = ref.watch(allActiveRecordsProvider);
  final allAsync = ref.watch(allRecordsProvider);
  final borrowersAsync = ref.watch(borrowersProvider);
  final lendersAsync = ref.watch(lendersProvider);
  final ratesAsync = ref.watch(currentRatesProvider);

  for (final asyncVal in [
    activeAsync,
    allAsync,
    borrowersAsync,
    lendersAsync,
    ratesAsync,
  ]) {
    if (asyncVal.hasError) {
      return UiState.error(asyncVal.error.toString());
    }
  }

  final activeRecords = activeAsync.asData?.value;
  final allRecords = allAsync.asData?.value;
  final borrowers = borrowersAsync.asData?.value;
  final lenders = lendersAsync.asData?.value;
  final rates = ratesAsync.asData?.value;

  if (activeRecords == null ||
      allRecords == null ||
      borrowers == null ||
      lenders == null ||
      rates == null) {
    return const UiState.loading();
  }

  return UiState.success(
    ReportsViewData.compute(
      today: today,
      activeRecords: activeRecords,
      allRecords: allRecords,
      borrowers: borrowers,
      lenders: lenders,
      rates: rates,
    ),
  );
});
