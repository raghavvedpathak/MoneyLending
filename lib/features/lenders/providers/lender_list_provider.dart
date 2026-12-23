import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/clock/today_provider.dart';
import '../../../core/data/providers/repository_providers.dart';
import '../../../core/domain/date_only.dart';
import '../../../core/domain/enums.dart';
import '../../../core/domain/ledger_record.dart';
import '../../../core/domain/party.dart';
import '../../../core/engine/ledger_engine.dart';
import '../../../core/ui/ui_state.dart';

class LenderListFilterState {
  const LenderListFilterState({
    this.searchQuery = '',
    this.newestFirst = true,
    this.activeOnly = false,
  });

  final String searchQuery;
  final bool newestFirst;
  final bool activeOnly;

  bool get hasActiveFilters =>
      activeOnly || searchQuery.trim().isNotEmpty;

  LenderListFilterState copyWith({
    String? searchQuery,
    bool? newestFirst,
    bool? activeOnly,
  }) {
    return LenderListFilterState(
      searchQuery: searchQuery ?? this.searchQuery,
      newestFirst: newestFirst ?? this.newestFirst,
      activeOnly: activeOnly ?? this.activeOnly,
    );
  }
}

class LenderListFilterNotifier extends Notifier<LenderListFilterState> {
  @override
  LenderListFilterState build() => const LenderListFilterState();

  void setSearchQuery(String query) =>
      state = state.copyWith(searchQuery: query);

  void toggleSortOrder() =>
      state = state.copyWith(newestFirst: !state.newestFirst);

  void toggleActiveOnly() =>
      state = state.copyWith(activeOnly: !state.activeOnly);

  void clearFilters() =>
      state = LenderListFilterState(newestFirst: state.newestFirst);
}

final lenderListFilterProvider =
    NotifierProvider<LenderListFilterNotifier, LenderListFilterState>(
  LenderListFilterNotifier.new,
);

class LenderRowViewData {
  const LenderRowViewData({
    required this.lender,
    required this.activeCount,
    required this.activeInterest,
    required this.activeDue,
    required this.createdDate,
    this.firstDate,
    this.latestDate,
  });

  final Lender lender;
  final int activeCount;
  final Money activeInterest;
  final Money activeDue;
  final DateOnly createdDate;
  final DateOnly? firstDate;
  final DateOnly? latestDate;
}

class LenderListViewData {
  const LenderListViewData({
    required this.totalCount,
    required this.rows,
  });

  final int totalCount;
  final List<LenderRowViewData> rows;
}

/// Pre-aggregates per-lender financials once per data/today change so search
/// typing does not recompute financials across thousands of records (§4.3).
final _allLenderRowsProvider =
    Provider<UiState<List<LenderRowViewData>>>((ref) {
  final lendersAsync = ref.watch(lendersProvider);
  final activeRecordsAsync = ref.watch(allActiveRecordsProvider);
  final today = ref.watch(todayProvider);

  if (lendersAsync.hasError) {
    return UiState.error(lendersAsync.error.toString());
  }
  final lenders = lendersAsync.asData?.value;
  if (lenders == null) {
    return const UiState.loading();
  }

  final activeRecords =
      activeRecordsAsync.asData?.value ?? const <LedgerRecord>[];

  final activeCountByLender = <String, int>{};
  final activeInterestByLender = <String, Money>{};
  final activeDueByLender = <String, Money>{};
  final firstDateByLender = <String, DateOnly>{};
  final latestDateByLender = <String, DateOnly>{};

  for (final rec in activeRecords) {
    if (rec.type.isLender && rec.lenderId != null) {
      final lid = rec.lenderId!;
      final fin = calculateRecordFinancials(rec, today);
      activeCountByLender[lid] = (activeCountByLender[lid] ?? 0) + 1;
      activeInterestByLender[lid] =
          (activeInterestByLender[lid] ?? Money.zero) + fin.totalInterest;
      activeDueByLender[lid] =
          (activeDueByLender[lid] ?? Money.zero) + fin.totalDue;

      final existingFirst = firstDateByLender[lid];
      if (existingFirst == null || rec.startDate < existingFirst) {
        firstDateByLender[lid] = rec.startDate;
      }
      final existingLatest = latestDateByLender[lid];
      if (existingLatest == null || rec.startDate > existingLatest) {
        latestDateByLender[lid] = rec.startDate;
      }
    }
  }

  final rows = [
    for (final l in lenders)
      LenderRowViewData(
        lender: l,
        activeCount: activeCountByLender[l.id] ?? 0,
        activeInterest: activeInterestByLender[l.id] ?? Money.zero,
        activeDue: activeDueByLender[l.id] ?? Money.zero,
        createdDate: DateOnly.fromDateTime(
          DateTime.fromMillisecondsSinceEpoch(l.createdAt, isUtc: true)
              .toLocal(),
        ),
        firstDate: firstDateByLender[l.id],
        latestDate: latestDateByLender[l.id],
      ),
  ];

  return UiState.success(rows);
});

final lenderListProvider = Provider<UiState<LenderListViewData>>((ref) {
  final allRowsState = ref.watch(_allLenderRowsProvider);
  final filter = ref.watch(lenderListFilterProvider);

  return switch (allRowsState) {
    UiLoading<List<LenderRowViewData>>() => const UiState.loading(),
    UiError<List<LenderRowViewData>>(:final message) => UiState.error(message),
    UiSuccess<List<LenderRowViewData>>(data: final allRows) => () {
        final query = filter.searchQuery.trim().toLowerCase();
        final filtered = [
          for (final row in allRows)
            if ((!filter.activeOnly || row.activeCount > 0) &&
                (query.isEmpty ||
                    row.lender.name.toLowerCase().contains(query) ||
                    row.lender.displayId.toLowerCase().contains(query) ||
                    (row.lender.phone?.toLowerCase().contains(query) ??
                        false) ||
                    (row.lender.institutionDetails
                            ?.toLowerCase()
                            .contains(query) ??
                        false)))
              row,
        ];

        DateOnly activityDateFor(LenderRowViewData r) =>
            r.latestDate ?? r.createdDate;

        filtered.sort((a, b) {
          final dateCmp = filter.newestFirst
              ? activityDateFor(b).compareTo(activityDateFor(a))
              : activityDateFor(a).compareTo(activityDateFor(b));
          if (dateCmp != 0) return dateCmp;
          return filter.newestFirst
              ? b.lender.createdAt.compareTo(a.lender.createdAt)
              : a.lender.createdAt.compareTo(b.lender.createdAt);
        });

        return UiState.success(
          LenderListViewData(totalCount: allRows.length, rows: filtered),
        );
      }(),
  };
});

/// Encapsulates Lender persistence writes for `AddEditLenderDialog` (D63, D67).
class LenderFormActions {
  const LenderFormActions(this._ref);

  final Ref _ref;

  Future<Lender> saveLender({
    required LenderType lenderType,
    required String name,
    required String phone,
    required String institutionDetails,
    Lender? existing,
  }) async {
    final repo = _ref.read(lenderRepositoryProvider);
    final today = _ref.read(todayProvider);
    final trimmedName = name.trim();
    final trimmedPhone = phone.trim();
    final trimmedInst = institutionDetails.trim();

    if (existing == null) {
      return repo.insertLenderWithSequence(
        lenderType: lenderType,
        name: trimmedName,
        phone: trimmedPhone.isEmpty ? null : trimmedPhone,
        institutionDetails: lenderType.isInstitution ? trimmedInst : null,
        createdDate: today,
      );
    }

    return repo.updateLender(
      existing.copyWith(
        lenderType: lenderType,
        name: trimmedName,
        phone: trimmedPhone.isEmpty ? null : trimmedPhone,
        clearPhone: trimmedPhone.isEmpty,
        institutionDetails: lenderType.isInstitution ? trimmedInst : null,
        clearInstitutionDetails: !lenderType.isInstitution,
      ),
    );
  }
}

final lenderFormActionsProvider = Provider<LenderFormActions>(
  LenderFormActions.new,
);
