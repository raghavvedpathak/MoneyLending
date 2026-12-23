import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/clock/today_provider.dart';
import '../../../core/data/providers/repository_providers.dart';
import '../../../core/domain/date_only.dart';
import '../../../core/domain/enums.dart';
import '../../../core/domain/financials.dart';
import '../../../core/domain/ledger_row.dart';
import '../../../core/domain/money.dart';
import '../../../core/domain/period.dart';
import '../../../core/domain/record_type.dart';
import '../../../core/engine/ledger_engine.dart';
import '../../../core/ui/app_text.dart';
import '../../../core/ui/ui_state.dart';

enum LedgerTypeFilter { all, borrower, lender }

enum LedgerStatusFilter { all, active, settled }

class LedgerFilterState {
  const LedgerFilterState({
    this.typeFilter = LedgerTypeFilter.all,
    this.statusFilter = LedgerStatusFilter.all,
    this.newestFirst = true,
    this.searchQuery = '',
  });

  final LedgerTypeFilter typeFilter;
  final LedgerStatusFilter statusFilter;
  final bool newestFirst;
  final String searchQuery;

  RecordType? get recordType => switch (typeFilter) {
        LedgerTypeFilter.all => null,
        LedgerTypeFilter.borrower => RecordType.borrower,
        LedgerTypeFilter.lender => RecordType.lender,
      };

  RecordStatus? get recordStatus => switch (statusFilter) {
        LedgerStatusFilter.all => null,
        LedgerStatusFilter.active => RecordStatus.active,
        LedgerStatusFilter.settled => RecordStatus.settled,
      };

  bool get hasActiveFilters =>
      typeFilter != LedgerTypeFilter.all ||
      statusFilter != LedgerStatusFilter.all ||
      searchQuery.trim().isNotEmpty;

  LedgerFilterState copyWith({
    LedgerTypeFilter? typeFilter,
    LedgerStatusFilter? statusFilter,
    bool? newestFirst,
    String? searchQuery,
  }) {
    return LedgerFilterState(
      typeFilter: typeFilter ?? this.typeFilter,
      statusFilter: statusFilter ?? this.statusFilter,
      newestFirst: newestFirst ?? this.newestFirst,
      searchQuery: searchQuery ?? this.searchQuery,
    );
  }
}

class LedgerFilterNotifier extends Notifier<LedgerFilterState> {
  @override
  LedgerFilterState build() => const LedgerFilterState();

  void setTypeFilter(LedgerTypeFilter filter) =>
      state = state.copyWith(typeFilter: filter);

  void toggleTypeFilter(LedgerTypeFilter filter) => state = state.copyWith(
        typeFilter:
            state.typeFilter == filter ? LedgerTypeFilter.all : filter,
      );

  void setStatusFilter(LedgerStatusFilter filter) =>
      state = state.copyWith(statusFilter: filter);

  void toggleStatusFilter(LedgerStatusFilter filter) => state = state.copyWith(
        statusFilter:
            state.statusFilter == filter ? LedgerStatusFilter.all : filter,
      );

  void toggleSortOrder() =>
      state = state.copyWith(newestFirst: !state.newestFirst);

  void setSearchQuery(String query) =>
      state = state.copyWith(searchQuery: query);

  void clearFilters() => state = LedgerFilterState(
        newestFirst: state.newestFirst,
      );
}

final ledgerFilterProvider =
    NotifierProvider<LedgerFilterNotifier, LedgerFilterState>(
  LedgerFilterNotifier.new,
);

/// Pre-resolved immutable row view data delivered to `LedgerScreen` (D56, D88, D100).
class LedgerRowViewData {
  const LedgerRowViewData({
    required this.row,
    required this.financials,
    this.period,
    this.isPastEndDate = false,
  });

  final LedgerRow row;
  final Financials financials;
  final RecordPeriod? period;
  final bool isPastEndDate;

  Money get totalPrincipal => row.principalAmount + row.advancesTotal;
  bool get hasPaid => financials.totalPaid > Money.zero;
  bool get hasRefundDue => financials.overpaymentAmount > Money.zero;
  bool get hasAdvances => row.advances.isNotEmpty;
  int get advanceCount => row.advances.length;
  Money get primaryHeadlineAmount =>
      hasRefundDue ? financials.overpaymentAmount : financials.totalDue;
  String get id => row.id;
  String get transactionId => row.transactionId;
  String get partyName =>
      row.partyName.isEmpty ? AppText.emptyValueDash : row.partyName;
  String get partyDisplayId =>
      row.partyDisplayId.isEmpty ? AppText.emptyValueDash : row.partyDisplayId;
  String? get linkedBorrowerName => row.linkedBorrowerName;
  String? get linkedBorrowerTransactionId => row.linkedBorrowerTransactionId;
}

LedgerRowViewData _toRowViewData(LedgerRow r, DateOnly today) {
  final isPastEndDate = r.status == RecordStatus.active &&
      r.endDate != null &&
      today > r.endDate!;
  return LedgerRowViewData(
    row: r,
    financials: calculateLedgerRowFinancials(r, today),
    period: calculateLedgerRowPeriod(r, today),
    isPastEndDate: isPastEndDate,
  );
}

class LedgerPageViewData {
  const LedgerPageViewData({
    required this.rows,
    required this.hasMore,
    required this.isLoadingMore,
    this.isRefreshing = false,
  });

  final List<LedgerRowViewData> rows;
  final bool hasMore;
  final bool isLoadingMore;
  final bool isRefreshing;
}

const int ledgerPageSize = 50;

/// Reactive page-1 stream for the active filter & search (D88).
/// Auto-updates on any record/payment/party write without scanning settled records.
final _ledgerFirstPageStreamProvider = StreamProvider<List<LedgerRow>>((ref) {
  final repo = ref.watch(recordRepositoryProvider);
  final filter = ref.watch(ledgerFilterProvider);
  return repo.watchLedgerPage(
    typeFilter: filter.recordType,
    statusFilter: filter.recordStatus,
    searchQuery: filter.searchQuery,
    newestFirst: filter.newestFirst,
    pageSize: ledgerPageSize,
  );
});

/// Keyset-paged Ledger state (50 rows per page; page 1 reactive, pages 2+ loaded via cursor).
class LedgerPageNotifier extends Notifier<UiState<LedgerPageViewData>> {
  final List<LedgerRow> _extraRows = <LedgerRow>[];
  bool _hasMore = false;
  bool _isLoadingMore = false;
  int _generation = 0;

  @override
  UiState<LedgerPageViewData> build() {
    ref.watch(ledgerFilterProvider);
    final today = ref.watch(todayProvider);
    final firstPageAsync = ref.watch(_ledgerFirstPageStreamProvider);

    // Reset extra pages whenever filter or reactive page-1 snapshot changes.
    _extraRows.clear();
    _isLoadingMore = false;
    _generation++;

    if (firstPageAsync.hasError && !firstPageAsync.hasValue) {
      return UiState.error(firstPageAsync.error.toString());
    }
    if (!firstPageAsync.hasValue) {
      return const UiState.loading();
    }
    final firstPage = firstPageAsync.value ?? const <LedgerRow>[];

    _hasMore = firstPage.length >= ledgerPageSize;
    return UiState.success(
      LedgerPageViewData(
        rows: [for (final r in firstPage) _toRowViewData(r, today)],
        hasMore: _hasMore,
        isLoadingMore: false,
        isRefreshing: firstPageAsync.isLoading,
      ),
    );
  }

  /// Appends the next keyset page (`50` rows) using `(startDate, txnSeq)` cursor (D88).
  Future<void> loadNextPage() async {
    final current = state.dataOrNull;
    if (current == null ||
        !_hasMore ||
        _isLoadingMore ||
        current.rows.isEmpty) {
      return;
    }

    _isLoadingMore = true;
    final gen = _generation;
    state = UiState.success(
      LedgerPageViewData(
        rows: current.rows,
        hasMore: _hasMore,
        isLoadingMore: true,
      ),
    );

    try {
      final filter = ref.read(ledgerFilterProvider);
      final today = ref.read(todayProvider);
      final lastRow = current.rows.last.row;
      final nextBatch = await ref.read(recordRepositoryProvider).getLedgerPage(
            typeFilter: filter.recordType,
            statusFilter: filter.recordStatus,
            searchQuery: filter.searchQuery,
            newestFirst: filter.newestFirst,
            cursor: LedgerPageCursor(
              startDate: lastRow.startDate,
              txnSeq: lastRow.txnSeq,
              id: lastRow.id,
            ),
            pageSize: ledgerPageSize,
          );
      if (!ref.mounted || gen != _generation) return;

      _extraRows.addAll(nextBatch);
      _hasMore = nextBatch.length >= ledgerPageSize;
      _isLoadingMore = false;

      final combined = <LedgerRowViewData>[
        ...current.rows,
        for (final r in nextBatch) _toRowViewData(r, today),
      ];

      state = UiState.success(
        LedgerPageViewData(
          rows: combined,
          hasMore: _hasMore,
          isLoadingMore: false,
        ),
      );
    } on Object {
      if (!ref.mounted || gen != _generation) return;
      _isLoadingMore = false;
      state = UiState.success(
        LedgerPageViewData(
          rows: current.rows,
          hasMore: _hasMore,
          isLoadingMore: false,
        ),
      );
    }
  }
}

final ledgerPageProvider =
    NotifierProvider<LedgerPageNotifier, UiState<LedgerPageViewData>>(
  LedgerPageNotifier.new,
);

/// Backwards-compatible list projection of loaded Ledger rows.
final ledgerRowsProvider = Provider<UiState<List<LedgerRowViewData>>>((ref) {
  return switch (ref.watch(ledgerPageProvider)) {
    UiLoading<LedgerPageViewData>() => const UiState.loading(),
    UiError<LedgerPageViewData>(:final message) => UiState.error(message),
    UiSuccess<LedgerPageViewData>(:final data) => UiState.success(data.rows),
  };
});
