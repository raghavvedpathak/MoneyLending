import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/clock/today_provider.dart';
import '../../../core/data/providers/repository_providers.dart';
import '../../../core/domain/date_only.dart';
import '../../../core/domain/enums.dart';
import '../../../core/domain/financials.dart';
import '../../../core/domain/ledger_record.dart';
import '../../../core/domain/party.dart';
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

  void setStatusFilter(LedgerStatusFilter filter) =>
      state = state.copyWith(statusFilter: filter);

  void toggleSortOrder() =>
      state = state.copyWith(newestFirst: !state.newestFirst);

  void setSearchQuery(String query) =>
      state = state.copyWith(searchQuery: query);
}

final ledgerFilterProvider =
    NotifierProvider<LedgerFilterNotifier, LedgerFilterState>(
  LedgerFilterNotifier.new,
);

/// Pre-resolved immutable row view data delivered to `LedgerScreen` (D56).
class LedgerRowViewData {
  const LedgerRowViewData({
    required this.record,
    required this.partyName,
    required this.partyDisplayId,
    required this.financials,
    this.linkedBorrowerName,
    this.linkedBorrowerTransactionId,
  });

  final LedgerRecord record;
  final String partyName;
  final String partyDisplayId;
  final Financials financials;
  final String? linkedBorrowerName;
  final String? linkedBorrowerTransactionId;
}

/// Caches per-record `Financials` for the current `(records, today)` snapshot so
/// filter/search toggles and 5,000-row scrolling stay O(1) (§4.3 perf budget).
class _LedgerFinancialsCache {
  List<LedgerRecord>? _sourceRecords;
  DateOnly? _today;
  Map<String, Financials> _byId = const {};

  Financials get(
    LedgerRecord rec,
    List<LedgerRecord> sourceRecords,
    DateOnly today,
  ) {
    if (!identical(_sourceRecords, sourceRecords) || _today != today) {
      _sourceRecords = sourceRecords;
      _today = today;
      _byId = <String, Financials>{};
    }
    return _byId.putIfAbsent(
      rec.id,
      () => calculateRecordFinancials(rec, today),
    );
  }
}

final _ledgerFinancialsCacheProvider =
    Provider<_LedgerFinancialsCache>((ref) => _LedgerFinancialsCache());

/// Authoritative derived list state for `LedgerScreen` (zero math in UI).
final ledgerRowsProvider = Provider<UiState<List<LedgerRowViewData>>>((ref) {
  final recordsAsync = ref.watch(allRecordsProvider);
  final borrowersAsync = ref.watch(borrowersProvider);
  final lendersAsync = ref.watch(lendersProvider);
  final today = ref.watch(todayProvider);
  final filter = ref.watch(ledgerFilterProvider);
  final cache = ref.watch(_ledgerFinancialsCacheProvider);

  if (recordsAsync.hasError) {
    return UiState.error(recordsAsync.error.toString());
  }
  if (borrowersAsync.hasError) {
    return UiState.error(borrowersAsync.error.toString());
  }
  if (lendersAsync.hasError) {
    return UiState.error(lendersAsync.error.toString());
  }

  final records = recordsAsync.asData?.value;
  final borrowersList = borrowersAsync.asData?.value;
  final lendersList = lendersAsync.asData?.value;
  if (records == null || borrowersList == null || lendersList == null) {
    return const UiState.loading();
  }

  final recordsById = <String, LedgerRecord>{
    for (final r in records) r.id: r,
  };
  final borrowers = <String, Borrower>{
    for (final b in borrowersList) b.id: b,
  };
  final lenders = <String, Lender>{
    for (final l in lendersList) l.id: l,
  };

  final query = filter.searchQuery.trim().toLowerCase();
  final matched = <({int seq, LedgerRowViewData row})>[];

  for (final rec in records) {
    if (filter.typeFilter == LedgerTypeFilter.borrower &&
        rec.type != RecordType.borrower) {
      continue;
    }
    if (filter.typeFilter == LedgerTypeFilter.lender &&
        rec.type != RecordType.lender) {
      continue;
    }
    if (filter.statusFilter == LedgerStatusFilter.active &&
        rec.status != RecordStatus.active) {
      continue;
    }
    if (filter.statusFilter == LedgerStatusFilter.settled &&
        rec.status != RecordStatus.settled) {
      continue;
    }

    final isBorrower = rec.type == RecordType.borrower;
    final partyName = isBorrower
        ? (borrowers[rec.borrowerId]?.name ?? AppText.emptyValueDash)
        : (lenders[rec.lenderId]?.name ?? AppText.emptyValueDash);
    final partyDisplayId = isBorrower
        ? (borrowers[rec.borrowerId]?.displayId ?? AppText.emptyValueDash)
        : (lenders[rec.lenderId]?.displayId ?? AppText.emptyValueDash);

    final linkedRec = !isBorrower && rec.linkedRecordId != null
        ? recordsById[rec.linkedRecordId!]
        : null;
    final linkedBorrower = linkedRec?.borrowerId != null
        ? borrowers[linkedRec!.borrowerId!]
        : null;

    if (query.isNotEmpty) {
      final matchesTx = rec.transactionId.toLowerCase().contains(query);
      final matchesName = partyName.toLowerCase().contains(query);
      final matchesPartyId = partyDisplayId.toLowerCase().contains(query);
      final matchesLinked = linkedRec != null &&
          ((linkedBorrower?.name.toLowerCase().contains(query) ?? false) ||
              (linkedBorrower?.displayId.toLowerCase().contains(query) ??
                  false) ||
              linkedRec.transactionId.toLowerCase().contains(query));
      if (!matchesTx && !matchesName && !matchesPartyId && !matchesLinked) {
        continue;
      }
    }

    matched.add((
      seq: parseNumericSequenceFromId(rec.transactionId),
      row: LedgerRowViewData(
        record: rec,
        partyName: partyName,
        partyDisplayId: partyDisplayId,
        financials: cache.get(rec, records, today),
        linkedBorrowerName: linkedRec != null
            ? (linkedBorrower?.name ?? AppText.emptyValueDash)
            : null,
        linkedBorrowerTransactionId: linkedRec?.transactionId,
      ),
    ));
  }

  matched.sort((a, b) {
    final dateCmp = filter.newestFirst
        ? b.row.record.startDate.compareTo(a.row.record.startDate)
        : a.row.record.startDate.compareTo(b.row.record.startDate);
    if (dateCmp != 0) return dateCmp;
    return filter.newestFirst ? b.seq.compareTo(a.seq) : a.seq.compareTo(b.seq);
  });

  return UiState.success([for (final item in matched) item.row]);
});
