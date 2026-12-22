import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/clock/today_provider.dart';
import '../../../core/data/providers/repository_providers.dart';
import '../../../core/domain/app_settings.dart';
import '../../../core/domain/dashboard_stats.dart';
import '../../../core/domain/date_only.dart';
import '../../../core/domain/enums.dart';
import '../../../core/domain/ledger_record.dart';
import '../../../core/domain/ledger_row.dart';
import '../../../core/domain/overdue.dart';
import '../../../core/domain/party.dart';
import '../../../core/domain/record_type.dart';
import '../../../core/domain/reports.dart';
import '../../../core/domain/risk.dart';
import '../../../core/engine/ledger_engine.dart';
import '../../../core/pdf/pdf_export_service.dart';
import '../../../core/ui/app_text.dart';
import '../../../core/ui/ui_state.dart';

/// Enriched row rendered on the Overdue sub-tab (Step 8, D80, D101, D102).
@immutable
class OverdueReportRow {
  const OverdueReportRow({
    required this.record,
    required this.reasons,
    required this.partyId,
    required this.partyName,
    required this.partyDisplayId,
    required this.totalDue,
    required this.interestOwedToday,
    required this.dateIn2Months,
    this.endDate,
    this.collateralValueToday,
    this.shortfallToday,
    this.totalDueIn2Months,
  });

  final LedgerRecord record;
  final List<OverdueReason> reasons;
  final String partyId;
  final String partyName;
  final String partyDisplayId;
  final Money totalDue;
  final Money interestOwedToday;
  final DateOnly dateIn2Months;
  final DateOnly? endDate;
  final Money? collateralValueToday;
  final Money? shortfallToday;
  final Money? totalDueIn2Months;

  OverdueReason get primaryReason => reasons.first;

  bool get hasCollateralReason =>
      reasons.contains(OverdueReason.collateralBreachedNow) ||
      reasons.contains(OverdueReason.collateralProjected2Months);

  bool get hasPastEndDateReason => reasons.contains(OverdueReason.pastEndDate);
}

/// Borrower-only totals line beneath the Overdue list (D102).
@immutable
class OverdueBorrowerTotals {
  const OverdueBorrowerTotals({
    this.recordCount = 0,
    this.totalOwed = Money.zero,
    this.interestOwed = Money.zero,
    this.totalShortfall = Money.zero,
  });

  final int recordCount;
  final Money totalOwed;
  final Money interestOwed;
  final Money totalShortfall;
}

/// Enriched row rendered on the Lenders sub-tab (Step 8).
@immutable
class LenderReportRow {
  const LenderReportRow({
    required this.report,
    required this.lenderType,
  });

  final LenderReport report;
  final LenderType lenderType;
}

/// Pre-computed summary totals for the Borrowers or Lenders sub-tab card (D56).
@immutable
class PartyReportTotals {
  const PartyReportTotals({
    this.activeRecords = 0,
    this.principal = Money.zero,
    this.interest = Money.zero,
    this.paid = Money.zero,
    this.due = Money.zero,
  });

  final int activeRecords;
  final Money principal;
  final Money interest;
  final Money paid;
  final Money due;
}

/// Enriched Profit deal row carrying resolved party & linked lender names (D74).
@immutable
class ProfitDealViewRow {
  const ProfitDealViewRow({
    required this.deal,
    required this.primaryPartyName,
    required this.primaryPartyDisplayId,
    this.linkedLenderNames = const [],
  });

  final ProfitDeal deal;
  final String primaryPartyName;
  final String primaryPartyDisplayId;
  final List<String> linkedLenderNames;
}

/// Immutable Profit sub-tab view snapshot built from `getProfitReport()` (D74, D88).
@immutable
class ProfitReportViewData {
  const ProfitReportViewData({
    required this.report,
    required this.ownMoneyRows,
    required this.linkedRows,
    required this.unlinkedRows,
  });

  final ProfitReport report;
  final List<ProfitDealViewRow> ownMoneyRows;
  final List<ProfitDealViewRow> linkedRows;
  final List<ProfitDealViewRow> unlinkedRows;
}

/// Immutable snapshot driving Overview, Overdue, Borrowers, and Lenders sub-tabs
/// (Step 8, Step 9, D80, D88, D101, D102).
@immutable
class ReportsViewData {
  const ReportsViewData({
    required this.today,
    required this.overview,
    required this.monthlyEarnings,
    required this.overdueRows,
    required this.overdueBorrowerTotals,
    required this.missingRateCategories,
    required this.borrowerReports,
    required this.lenderRows,
    this.borrowersTotals = const PartyReportTotals(),
    this.lendersTotals = const PartyReportTotals(),
    this.businessInfo = const AppSettings.defaults(),
    this.overdueRecordIds = const <String>{},
    this.activeRecords = const <LedgerRecord>[],
    this.borrowers = const <Borrower>[],
    this.lenders = const <Lender>[],
  });

  factory ReportsViewData.compute({
    required DateOnly today,
    required List<LedgerRecord> activeRecords,
    List<MonthlyEarning>? monthlyEarnings,
    List<LedgerRecord>? allRecords,
    required List<Borrower> borrowers,
    required List<Lender> lenders,
    required List<ItemRate> rates,
    AppSettings businessInfo = const AppSettings.defaults(),
  }) {
    final borrowersById = <String, Borrower>{
      for (final b in borrowers) b.id: b,
    };
    final lendersById = <String, Lender>{
      for (final l in lenders) l.id: l,
    };

    // 1. Overview — exact same getDashboard(activeRecords, today) as Dashboard
    final overview = getDashboard(activeRecords, today);

    // 2. Cash monthly memo — SQL aggregate (D88)
    final resolvedMonthly =
        monthlyEarnings ?? getMonthlyInterest(allRecords ?? activeRecords);

    // 3. Overdue — D101/D102: pastEndDate + collateral only (no noActivity)
    final dateIn2Months = addMonths(today, 2);
    final pastEndOverdue = getPastEndDateOverdue(activeRecords, today);
    final collateralOverdue =
        computeCollateralOverdue(activeRecords, rates, today);
    final mergedOverdue = mergeOverdueRecords(
      pastEndOverdue,
      collateralOverdue,
      rates: rates,
    );

    int reasonRank(OverdueReason reason) => switch (reason) {
          OverdueReason.collateralBreachedNow => 0,
          OverdueReason.collateralProjected2Months => 1,
          OverdueReason.pastEndDate => 2,
        };

    final overdueIds = <String>{};
    final overdueRows = <OverdueReportRow>[];
    var overdueBorrowerCount = 0;
    var overdueBorrowerOwedPaise = 0;
    var overdueBorrowerIntPaise = 0;
    var overdueBorrowerShortfallPaise = 0;

    for (final m in mergedOverdue) {
      final rec = m.record;
      overdueIds.add(rec.id);

      final String partyId;
      final String partyName;
      final String partyDisplayId;
      if (rec.type == RecordType.borrower) {
        final b =
            rec.borrowerId != null ? borrowersById[rec.borrowerId!] : null;
        partyId = rec.borrowerId ?? '';
        partyName = b?.name ?? '';
        partyDisplayId = b?.displayId ?? '';

        overdueBorrowerCount++;
        overdueBorrowerOwedPaise =
            safeAdd(overdueBorrowerOwedPaise, m.totalDueToday.paise);
        overdueBorrowerIntPaise =
            safeAdd(overdueBorrowerIntPaise, m.interestOwedToday.paise);
        if (m.shortfallToday != null) {
          overdueBorrowerShortfallPaise =
              safeAdd(overdueBorrowerShortfallPaise, m.shortfallToday!.paise);
        }
      } else {
        final l = rec.lenderId != null ? lendersById[rec.lenderId!] : null;
        partyId = rec.lenderId ?? '';
        partyName = l?.name ?? '';
        partyDisplayId = l?.displayId ?? '';
      }

      overdueRows.add(
        OverdueReportRow(
          record: rec,
          reasons: m.reasons,
          partyId: partyId,
          partyName: partyName,
          partyDisplayId: partyDisplayId,
          totalDue: m.totalDueToday,
          interestOwedToday: m.interestOwedToday,
          dateIn2Months: dateIn2Months,
          endDate: m.endDate,
          collateralValueToday: m.collateralValueToday,
          shortfallToday: m.shortfallToday,
          totalDueIn2Months: m.totalDueIn2Months,
        ),
      );
    }

    overdueRows.sort((a, b) {
      final cmpReason =
          reasonRank(a.primaryReason).compareTo(reasonRank(b.primaryReason));
      if (cmpReason != 0) return cmpReason;
      final cmpDue = b.totalDue.compareTo(a.totalDue);
      if (cmpDue != 0) return cmpDue;
      return a.record.startDate.compareTo(b.record.startDate);
    });

    final missingRateCategories =
        categoriesMissingRates(activeRecords, rates).toList()
          ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));

    // 4. Borrowers
    final rawBorrowerReports = getBorrowerReports(
      activeRecords,
      today,
      overdueRecordIds: overdueIds,
    );
    var bRecords = 0;
    var bPrincipal = Money.zero;
    var bInterest = Money.zero;
    var bPaid = Money.zero;
    var bDue = Money.zero;
    final borrowerReports = <BorrowerReport>[];
    for (final r in rawBorrowerReports) {
      bRecords += r.activeRecordCount;
      bPrincipal += r.totalPrincipalLent;
      bInterest += r.totalInterestAccrued;
      bPaid += r.totalPaid;
      bDue += r.totalDue;
      final b = borrowersById[r.borrowerId];
      borrowerReports.add(
        BorrowerReport(
          borrowerId: r.borrowerId,
          displayId: b?.displayId ?? r.displayId,
          name: b?.name ?? r.name,
          phone: b?.phone ?? r.phone,
          activeRecordCount: r.activeRecordCount,
          totalPrincipalLent: r.totalPrincipalLent,
          totalInterestAccrued: r.totalInterestAccrued,
          totalPaid: r.totalPaid,
          totalDue: r.totalDue,
          isOverdue: r.isOverdue,
        ),
      );
    }
    borrowerReports.sort((a, b) {
      final cmpDue = b.totalDue.compareTo(a.totalDue);
      if (cmpDue != 0) return cmpDue;
      final cmpName = a.name.toLowerCase().compareTo(b.name.toLowerCase());
      if (cmpName != 0) return cmpName;
      return a.displayId.compareTo(b.displayId);
    });

    // 5. Lenders
    final rawLenderReports = getLenderReports(
      activeRecords,
      today,
      overdueRecordIds: overdueIds,
    );
    var lRecords = 0;
    var lPrincipal = Money.zero;
    var lInterest = Money.zero;
    var lPaid = Money.zero;
    var lDue = Money.zero;
    final lenderRows = <LenderReportRow>[];
    for (final r in rawLenderReports) {
      lRecords += r.activeRecordCount;
      lPrincipal += r.totalPrincipalBorrowed;
      lInterest += r.totalInterestPayable;
      lPaid += r.totalPaid;
      lDue += r.totalDueToLender;
      final l = lendersById[r.lenderId];
      final lType = l?.lenderType ?? LenderType.individual;
      lenderRows.add(
        LenderReportRow(
          report: LenderReport(
            lenderId: r.lenderId,
            displayId: l?.displayId ?? r.displayId,
            lenderType: lType,
            name: l?.name ?? r.name,
            phone: l?.phone ?? r.phone,
            activeRecordCount: r.activeRecordCount,
            totalPrincipalBorrowed: r.totalPrincipalBorrowed,
            totalInterestPayable: r.totalInterestPayable,
            totalPaid: r.totalPaid,
            totalDueToLender: r.totalDueToLender,
            isOverdue: r.isOverdue,
          ),
          lenderType: lType,
        ),
      );
    }
    lenderRows.sort((a, b) {
      final cmpDue =
          b.report.totalDueToLender.compareTo(a.report.totalDueToLender);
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
      monthlyEarnings: resolvedMonthly,
      overdueRows: overdueRows,
      overdueBorrowerTotals: OverdueBorrowerTotals(
        recordCount: overdueBorrowerCount,
        totalOwed: Money(overdueBorrowerOwedPaise),
        interestOwed: Money(overdueBorrowerIntPaise),
        totalShortfall: Money(overdueBorrowerShortfallPaise),
      ),
      missingRateCategories: missingRateCategories,
      borrowerReports: borrowerReports,
      lenderRows: lenderRows,
      borrowersTotals: PartyReportTotals(
        activeRecords: bRecords,
        principal: bPrincipal,
        interest: bInterest,
        paid: bPaid,
        due: bDue,
      ),
      lendersTotals: PartyReportTotals(
        activeRecords: lRecords,
        principal: lPrincipal,
        interest: lInterest,
        paid: lPaid,
        due: lDue,
      ),
      businessInfo: businessInfo,
      overdueRecordIds: overdueIds,
      activeRecords: activeRecords,
      borrowers: borrowers,
      lenders: lenders,
    );
  }

  final DateOnly today;
  final DashboardStats overview;
  final List<MonthlyEarning> monthlyEarnings;
  final List<OverdueReportRow> overdueRows;
  final OverdueBorrowerTotals overdueBorrowerTotals;
  final List<String> missingRateCategories;
  final List<BorrowerReport> borrowerReports;
  final List<LenderReportRow> lenderRows;
  final PartyReportTotals borrowersTotals;
  final PartyReportTotals lendersTotals;
  final AppSettings businessInfo;
  final Set<String> overdueRecordIds;
  final List<LedgerRecord> activeRecords;
  final List<Borrower> borrowers;
  final List<Lender> lenders;
}

/// Manages active sub-tab index ONLY (`0..5`; no selectedBorrower/selectedLender) (Step 8, D74, D103).
class ReportsNotifier extends Notifier<int> {
  static const int tabOverview = 0;
  static const int tabProfit = 1;
  static const int tabMonthly = 2;
  static const int tabOverdue = 3;
  static const int tabBorrowers = 4;
  static const int tabLenders = 5;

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

// ============================================================================
// D103 LIVE ACCRUAL MONTHLY PROFIT & LOSS (MonthlyProfitNotifier)
// ============================================================================

/// Selected `(year, month)` for the Reports Monthly Profit & Loss tab (D103).
class MonthlyProfitNotifier extends Notifier<({int year, int month})> {
  @override
  ({int year, int month}) build() {
    final today = ref.watch(todayProvider);
    return (year: today.year, month: today.month);
  }

  void selectMonth(int year, int month) {
    final today = ref.read(todayProvider);
    final selectedIdx = year * 12 + (month - 1);
    final maxIdx = today.year * 12 + (today.month - 1);
    if (selectedIdx > maxIdx) return;
    if (state.year != year || state.month != month) {
      state = (year: year, month: month);
    }
  }

  void previousMonth() {
    final d = addMonths(DateOnly(state.year, state.month, 1), -1);
    selectMonth(d.year, d.month);
  }

  void nextMonth() {
    final d = addMonths(DateOnly(state.year, state.month, 1), 1);
    selectMonth(d.year, d.month);
  }
}

final monthlyProfitSelectionProvider =
    NotifierProvider<MonthlyProfitNotifier, ({int year, int month})>(
  MonthlyProfitNotifier.new,
);

class _MonthlyProfitCache {
  int? dataRevision;
  DateOnly? today;
  int? year;
  int? month;
  MonthlyProfitReport? report;
}

final _monthlyProfitCacheProvider = Provider<_MonthlyProfitCache>(
  (ref) => _MonthlyProfitCache(),
);

MonthlyProfitReport _computeMonthlyProfitInIsolate(
  ({
    List<LedgerRecord> records,
    List<MonthlyInterestRow> cashRows,
    List<ItemRate> rates,
    int year,
    int month,
    DateOnly today,
    int unplacedSettledCount,
  }) job,
) {
  return getMonthlyProfitReport(
    records: job.records,
    cashRows: job.cashRows,
    rates: job.rates,
    year: job.year,
    month: job.month,
    today: job.today,
    unplacedSettledCount: job.unplacedSettledCount,
  );
}

/// D88 SQL cash aggregate (used as cash memo lines on Monthly P&L).
final monthlyInterestRowsProvider =
    FutureProvider<List<MonthlyInterestRow>>((ref) async {
  ref.watch(appSettingsProvider.select((s) => s.asData?.value.dataRevision));
  return ref.watch(recordRepositoryProvider).getMonthlyInterestRows();
});

final monthlyEarningsProvider = FutureProvider<List<MonthlyEarning>>((ref) async {
  final rows = await ref.watch(monthlyInterestRowsProvider.future);
  return getMonthlyInterestFromRows(rows);
});

/// D103 Accrual Monthly Profit & Loss computed in `compute()`, cached by
/// `(dataRevision, today, year, month)`, reading ACTIVE records from the live
/// snapshot and ONLY window SETTLED records via `getSettledRecordsForProfitMonths`.
final monthlyProfitReportProvider =
    FutureProvider.autoDispose<MonthlyProfitReport>((ref) async {
  final dataRevision =
      ref.watch(appSettingsProvider.select((s) => s.asData?.value.dataRevision));
  final today = ref.watch(todayProvider);
  final selected = ref.watch(monthlyProfitSelectionProvider);
  final activeRecords = await ref.watch(allActiveRecordsProvider.future);
  final rates = await ref.watch(currentRatesProvider.future);
  final cashRows = await ref.watch(monthlyInterestRowsProvider.future);

  final cache = ref.watch(_monthlyProfitCacheProvider);
  if (dataRevision != null &&
      cache.dataRevision == dataRevision &&
      cache.today == today &&
      cache.year == selected.year &&
      cache.month == selected.month &&
      cache.report != null) {
    return cache.report!;
  }

  final repo = ref.watch(recordRepositoryProvider);
  final windowStart =
      addMonths(DateOnly(selected.year, selected.month, 1), -11);
  final settledInWindow = <LedgerRecord>[];
  await for (final batch
      in repo.getSettledRecordsForProfitMonths(windowStart, batchSize: 500)) {
    settledInWindow.addAll(batch);
  }
  final unplacedCount = await repo.countSettledWithoutDate();

  final report = await compute(
    _computeMonthlyProfitInIsolate,
    (
      records: <LedgerRecord>[...activeRecords, ...settledInWindow],
      cashRows: cashRows,
      rates: rates,
      year: selected.year,
      month: selected.month,
      today: today,
      unplacedSettledCount: unplacedCount,
    ),
  );

  if (dataRevision != null) {
    cache
      ..dataRevision = dataRevision
      ..today = today
      ..year = selected.year
      ..month = selected.month
      ..report = report;
  }
  return report;
});

// ============================================================================
// D74 / D88 / REV 6.43 LAZY PROFIT REPORT (ONLY RECOMPUTES WHEN TAB IS VISIBLE)
// ============================================================================

class _ProfitReportCache {
  int? dataRevision;
  DateOnly? today;
  ProfitReport? report;
}

final _profitReportCacheProvider = Provider<_ProfitReportCache>(
  (ref) => _ProfitReportCache(),
);

ProfitReport _computeProfitReportInIsolate(
  ({List<LedgerRecord> records, DateOnly today}) job,
) {
  return getProfitReport(job.records, job.today);
}

/// AutoDispose Profit report notifier:
/// - Never computes while the Profit tab is off-screen (edits elsewhere only leave cache stale).
/// - On tab open, returns cache immediately if `(dataRevision, today)` matches, else computes now.
/// - While the tab stays open and `dataRevision` changes, debounces recompute by 2 s (Rev 6.43).
class ProfitReportNotifier extends Notifier<AsyncValue<ProfitReport>> {
  Timer? _debounceTimer;
  int _generation = 0;
  bool _hasInitializedOnce = false;

  @override
  AsyncValue<ProfitReport> build() {
    ref.onDispose(() {
      _debounceTimer?.cancel();
      _debounceTimer = null;
    });

    final dataRevision = ref.watch(
      appSettingsProvider.select((s) => s.asData?.value.dataRevision),
    );
    final today = ref.watch(todayProvider);
    final cache = ref.watch(_profitReportCacheProvider);

    if (dataRevision != null &&
        cache.dataRevision == dataRevision &&
        cache.today == today &&
        cache.report != null) {
      _hasInitializedOnce = true;
      return AsyncData(cache.report!);
    }

    final gen = ++_generation;
    _debounceTimer?.cancel();

    final isLiveEditWhileOpen = _hasInitializedOnce && cache.report != null;
    _hasInitializedOnce = true;

    if (isLiveEditWhileOpen) {
      _debounceTimer = Timer(const Duration(seconds: 2), () {
        unawaited(_runCompute(dataRevision, today, gen));
      });
      return AsyncData(cache.report!);
    }

    Future<void>.microtask(() => _runCompute(dataRevision, today, gen));
    return const AsyncLoading();
  }

  Future<void> _runCompute(int? dataRevision, DateOnly today, int gen) async {
    try {
      final repo = ref.read(recordRepositoryProvider);
      final collected = <LedgerRecord>[];
      await for (final batch in repo.streamAllRecordsInBatches(batchSize: 500)) {
        collected.addAll(batch);
      }
      final report = await compute(
        _computeProfitReportInIsolate,
        (records: collected, today: today),
      );
      if (!ref.mounted || gen != _generation) return;

      final cache = ref.read(_profitReportCacheProvider);
      if (dataRevision != null) {
        cache
          ..dataRevision = dataRevision
          ..today = today
          ..report = report;
      }
      state = AsyncData(report);
    } on Object catch (e, st) {
      if (!ref.mounted || gen != _generation) return;
      state = AsyncError(e, st);
    }
  }
}

final profitReportProvider =
    NotifierProvider.autoDispose<ProfitReportNotifier, AsyncValue<ProfitReport>>(
  ProfitReportNotifier.new,
);

/// Enriches [profitReportProvider] with party & linked lender names for `ReportsProfitTab`.
final profitReportViewProvider =
    Provider.autoDispose<UiState<ProfitReportViewData>>((ref) {
  final profitAsync = ref.watch(profitReportProvider);
  final borrowersAsync = ref.watch(borrowersProvider);
  final lendersAsync = ref.watch(lendersProvider);

  if (profitAsync.hasError) {
    return UiState.error(profitAsync.error.toString());
  }
  if (borrowersAsync.hasError) {
    return UiState.error(borrowersAsync.error.toString());
  }
  if (lendersAsync.hasError) {
    return UiState.error(lendersAsync.error.toString());
  }

  final report = profitAsync.asData?.value;
  final borrowers = borrowersAsync.asData?.value;
  final lenders = lendersAsync.asData?.value;
  if (report == null || borrowers == null || lenders == null) {
    return const UiState.loading();
  }

  final borrowersById = {for (final b in borrowers) b.id: b};
  final lendersById = {for (final l in lenders) l.id: l};

  ProfitDealViewRow enrich(ProfitDeal deal) {
    final rec = deal.primaryRecord;
    final String name;
    final String displayId;
    if (rec.type.isBorrower) {
      final b = rec.borrowerId != null ? borrowersById[rec.borrowerId!] : null;
      name = b?.name ?? AppText.emptyValueDash;
      displayId = b?.displayId ?? '';
    } else {
      final l = rec.lenderId != null ? lendersById[rec.lenderId!] : null;
      name = l?.name ?? AppText.emptyValueDash;
      displayId = l?.displayId ?? '';
    }

    final linkedLenderNames = <String>[
      for (final lr in deal.linkedLenderRecords)
        lendersById[lr.lenderId]?.name ?? AppText.emptyValueDash,
    ];

    return ProfitDealViewRow(
      deal: deal,
      primaryPartyName: name,
      primaryPartyDisplayId: displayId,
      linkedLenderNames: linkedLenderNames,
    );
  }

  return UiState.success(
    ProfitReportViewData(
      report: report,
      ownMoneyRows: [for (final d in report.ownMoneyDeals) enrich(d)],
      linkedRows: [for (final d in report.linkedDeals) enrich(d)],
      unlinkedRows: [for (final d in report.unlinkedBorrowingDeals) enrich(d)],
    ),
  );
});

/// Reactive provider aggregating live active streams for Overview, Overdue,
/// Borrowers, and Lenders sub-tabs (never loads settled full records, D88).
final reportsDataProvider = Provider<UiState<ReportsViewData>>((ref) {
  final today = ref.watch(todayProvider);
  final activeAsync = ref.watch(allActiveRecordsProvider);
  final monthlyAsync = ref.watch(monthlyEarningsProvider);
  final borrowersAsync = ref.watch(borrowersProvider);
  final lendersAsync = ref.watch(lendersProvider);
  final ratesAsync = ref.watch(currentRatesProvider);
  final settingsAsync = ref.watch(appSettingsProvider);

  for (final asyncVal in [
    activeAsync,
    monthlyAsync,
    borrowersAsync,
    lendersAsync,
    ratesAsync,
  ]) {
    if (asyncVal.hasError) {
      return UiState.error(asyncVal.error.toString());
    }
  }

  final activeRecords = activeAsync.asData?.value;
  final monthlyEarnings = monthlyAsync.asData?.value;
  final borrowers = borrowersAsync.asData?.value;
  final lenders = lendersAsync.asData?.value;
  final rates = ratesAsync.asData?.value;

  if (activeRecords == null ||
      monthlyEarnings == null ||
      borrowers == null ||
      lenders == null ||
      rates == null) {
    return const UiState.loading();
  }

  return UiState.success(
    ReportsViewData.compute(
      today: today,
      activeRecords: activeRecords,
      monthlyEarnings: monthlyEarnings,
      borrowers: borrowers,
      lenders: lenders,
      rates: rates,
      businessInfo:
          settingsAsync.asData?.value ?? const AppSettings.defaults(),
    ),
  );
});

/// Feature-level PDF export coordinator for [ReportsScreen] (Step 1, Step 9).
class ReportsExportActions {
  const ReportsExportActions(this._ref);

  final Ref _ref;

  Future<String?> exportAllBorrowersReport({
    required List<Borrower> borrowers,
    required List<LedgerRecord> records,
    required Set<String> overdueRecordIds,
    required AppSettings businessInfo,
    required DateOnly generatedDate,
  }) {
    return _ref.read(pdfExportServiceProvider).exportAllBorrowersReport(
          borrowers: borrowers,
          records: records,
          overdueRecordIds: overdueRecordIds,
          businessInfo: businessInfo,
          generatedDate: generatedDate,
        );
  }

  Future<String?> exportAllLendersReport({
    required List<Lender> lenders,
    required List<LedgerRecord> records,
    required Set<String> overdueRecordIds,
    required AppSettings businessInfo,
    required DateOnly generatedDate,
  }) {
    return _ref.read(pdfExportServiceProvider).exportAllLendersReport(
          lenders: lenders,
          records: records,
          overdueRecordIds: overdueRecordIds,
          businessInfo: businessInfo,
          generatedDate: generatedDate,
        );
  }

  Future<bool> openSavedPdf(String filePath) {
    return _ref.read(pdfExportServiceProvider).openSavedPdf(filePath);
  }
}

final reportsExportActionsProvider = Provider<ReportsExportActions>(
  ReportsExportActions.new,
);
