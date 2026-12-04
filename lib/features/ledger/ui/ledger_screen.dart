import 'package:material_ui/material_ui.dart';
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
import '../../../core/format/format.dart';
import '../../../core/navigation/app_route.dart';
import '../../../core/navigation/navigation_helpers.dart';
import '../../../core/ui/app_ui.dart';

enum LedgerTypeFilter { all, borrower, lender }

enum LedgerStatusFilter { all, active, settled }

/// Ledger tab displaying all records with Borrower/Lender and Active/Settled
/// filters plus party/ID search (§Step 5).
class LedgerScreen extends ConsumerStatefulWidget {
  final String? selectedRecordId;
  final Widget Function(BuildContext context, String recordId)? detailBuilder;
  final ValueChanged<String>? onShrinkWithSelection;

  const LedgerScreen({
    super.key,
    this.selectedRecordId,
    this.detailBuilder,
    this.onShrinkWithSelection,
  });

  @override
  ConsumerState<LedgerScreen> createState() => _LedgerScreenState();
}

class _LedgerScreenState extends ConsumerState<LedgerScreen> {
  LedgerTypeFilter _typeFilter = LedgerTypeFilter.all;
  LedgerStatusFilter _statusFilter = LedgerStatusFilter.all;
  bool _newestFirst = true;
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();

  List<LedgerRecord>? _cachedSourceRecords;
  DateOnly? _cachedToday;
  Map<String, Financials> _cachedFinancials = const {};

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Financials _financialsFor(
    LedgerRecord rec,
    List<LedgerRecord> sourceRecords,
    DateOnly today,
  ) {
    if (!identical(_cachedSourceRecords, sourceRecords) ||
        _cachedToday != today) {
      _cachedSourceRecords = sourceRecords;
      _cachedToday = today;
      _cachedFinancials = <String, Financials>{};
    }
    return _cachedFinancials.putIfAbsent(
      rec.id,
      () => calculateRecordFinancials(rec, today),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isCompact = windowClassOf(context).isCompact;

    return Scaffold(
      appBar: AppBar(
        title: const Text(AppText.tabLedger),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: AppTokens.space12),
            child: AppButton.tonal(
              size: AppButtonSize.sm,
              leading: const Icon(AppIcons.add, size: 16),
              onPressed: () => showNewRecordTypeMenuAndSheet(context),
              child: Text(isCompact ? 'New' : AppText.actionNewRecord),
            ),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(
            height: 1,
            thickness: 1,
            color: theme.colorScheme.outlineVariant,
          ),
        ),
      ),
      body: AppCanvasBackdrop(
        child: SafeArea(
          top: false,
          bottom: false,
          child: AdaptiveListDetail(
            selectedId: widget.selectedRecordId,
            onShrinkWithSelection: widget.onShrinkWithSelection,
            listBuilder: _buildListPane,
            detailBuilder: widget.detailBuilder ??
                (context, id) => _RecordDetailPlaceholder(recordId: id),
          ),
        ),
      ),
    );
  }

  Widget _buildFilterChip({
    required String label,
    required bool selected,
    required VoidCallback onPressed,
  }) {
    return FilterChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onPressed(),
      showCheckmark: false,
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      labelPadding: const EdgeInsets.symmetric(horizontal: 4),
    );
  }

  Widget _buildListPane(BuildContext context) {
    final recordsAsync = ref.watch(allRecordsProvider);
    final borrowersAsync = ref.watch(borrowersProvider);
    final lendersAsync = ref.watch(lendersProvider);
    final today = ref.watch(todayProvider);
    final theme = Theme.of(context);
    final semantic = context.appColors;

    if (recordsAsync.isLoading ||
        borrowersAsync.isLoading ||
        lendersAsync.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (recordsAsync.hasError) {
      return Center(child: Text(recordsAsync.error.toString()));
    }

    final records = recordsAsync.asData?.value ?? const [];
    final recordsById = {
      for (final r in records) r.id: r,
    };
    final borrowers = {
      for (final b in (borrowersAsync.asData?.value ?? const <Borrower>[]))
        b.id: b,
    };
    final lenders = {
      for (final l in (lendersAsync.asData?.value ?? const <Lender>[]))
        l.id: l,
    };

    final query = _searchQuery.trim().toLowerCase();

    final filtered = <LedgerRecord>[];
    for (final rec in records) {
      if (_typeFilter == LedgerTypeFilter.borrower &&
          rec.type != RecordType.borrower) {
        continue;
      }
      if (_typeFilter == LedgerTypeFilter.lender &&
          rec.type != RecordType.lender) {
        continue;
      }
      if (_statusFilter == LedgerStatusFilter.active &&
          rec.status != RecordStatus.active) {
        continue;
      }
      if (_statusFilter == LedgerStatusFilter.settled &&
          rec.status != RecordStatus.settled) {
        continue;
      }

      if (query.isNotEmpty) {
        final partyName = rec.type == RecordType.borrower
            ? (borrowers[rec.borrowerId]?.name ?? '')
            : (lenders[rec.lenderId]?.name ?? '');
        final partyId = rec.type == RecordType.borrower
            ? (borrowers[rec.borrowerId]?.displayId ?? '')
            : (lenders[rec.lenderId]?.displayId ?? '');
        final linkedRec = rec.type == RecordType.lender && rec.linkedRecordId != null
            ? recordsById[rec.linkedRecordId!]
            : null;
        final linkedBorrower = linkedRec?.borrowerId != null
            ? borrowers[linkedRec!.borrowerId!]
            : null;

        final matchesTx = rec.transactionId.toLowerCase().contains(query);
        final matchesName = partyName.toLowerCase().contains(query);
        final matchesPartyId = partyId.toLowerCase().contains(query);
        final matchesLinkedBorrower = linkedRec != null &&
            ((linkedBorrower?.name.toLowerCase().contains(query) ?? false) ||
                (linkedBorrower?.displayId.toLowerCase().contains(query) ??
                    false) ||
                linkedRec.transactionId.toLowerCase().contains(query));
        if (!matchesTx &&
            !matchesName &&
            !matchesPartyId &&
            !matchesLinkedBorrower) {
          continue;
        }
      }

      filtered.add(rec);
    }

    // Sorted by startDate (newest first by default), tie-break on numeric sequence
    filtered.sort((a, b) {
      final dateCmp = _newestFirst
          ? b.startDate.compareTo(a.startDate)
          : a.startDate.compareTo(b.startDate);
      if (dateCmp != 0) return dateCmp;
      return _newestFirst
          ? parseNumericSequenceFromId(b.transactionId)
              .compareTo(parseNumericSequenceFromId(a.transactionId))
          : parseNumericSequenceFromId(a.transactionId)
              .compareTo(parseNumericSequenceFromId(b.transactionId));
    });

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppTokens.space12,
              AppTokens.space6,
              AppTokens.space12,
              AppTokens.space4,
            ),
            child: AppGlassCard(
              padding: const EdgeInsets.all(AppTokens.space12),
              child: Builder(
                builder: (context) {
                  final highScale =
                      MediaQuery.textScalerOf(context).scale(14) > 20;
                  final searchField = AppInput(
                    key: const Key('ledger_search_field'),
                    controller: _searchController,
                    placeholder: const Text('Search party, ID, or TRAN ID'),
                    leading: const Icon(
                      AppIcons.search,
                      size: AppTokens.iconSizeSmall,
                    ),
                    trailing: _searchQuery.isNotEmpty
                        ? ExcludeFocus(
                            child: AppIconButton.ghost(
                              width: 28,
                              height: 28,
                              padding: EdgeInsets.zero,
                              icon: const Icon(AppIcons.close, size: 16),
                              onPressed: () {
                                _searchController.clear();
                                setState(() => _searchQuery = '');
                              },
                            ),
                          )
                        : null,
                    onChanged: (value) => setState(() => _searchQuery = value),
                  );
                  final sortChip = FilterChip(
                    key: const Key('ledger_sort_toggle_chip'),
                    label: Text(_newestFirst ? 'Newest' : 'Oldest'),
                    selected: false,
                    onSelected: (_) =>
                        setState(() => _newestFirst = !_newestFirst),
                    showCheckmark: false,
                    visualDensity: VisualDensity.compact,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    labelPadding: const EdgeInsets.symmetric(horizontal: 4),
                  );

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (highScale)
                        searchField
                      else
                        Row(
                          children: [
                            Expanded(child: searchField),
                            const Gap(AppTokens.space8),
                            sortChip,
                          ],
                        ),
                      const Gap(AppTokens.space8),
                      AppTabs<LedgerTypeFilter>(
                        value: _typeFilter,
                        scrollable: highScale,
                        onChanged: (next) => setState(() => _typeFilter = next),
                        tabs: const [
                          AppTab(
                            value: LedgerTypeFilter.all,
                            child: Text('All types'),
                          ),
                          AppTab(
                            value: LedgerTypeFilter.borrower,
                            child: Text(AppText.tabBorrowers),
                          ),
                          AppTab(
                            value: LedgerTypeFilter.lender,
                            child: Text(AppText.tabLenders),
                          ),
                        ],
                      ),
                      const Gap(AppTokens.space8),
                      Wrap(
                        spacing: AppTokens.space6,
                        runSpacing: AppTokens.space4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        alignment: WrapAlignment.spaceBetween,
                        children: [
                          Wrap(
                            spacing: AppTokens.space6,
                            runSpacing: AppTokens.space4,
                            children: [
                              _buildFilterChip(
                                label: 'All statuses',
                                selected:
                                    _statusFilter == LedgerStatusFilter.all,
                                onPressed: () => setState(() =>
                                    _statusFilter = LedgerStatusFilter.all),
                              ),
                              _buildFilterChip(
                                label: 'Active',
                                selected:
                                    _statusFilter == LedgerStatusFilter.active,
                                onPressed: () => setState(() =>
                                    _statusFilter = LedgerStatusFilter.active),
                              ),
                              _buildFilterChip(
                                label: 'Settled',
                                selected:
                                    _statusFilter == LedgerStatusFilter.settled,
                                onPressed: () => setState(() =>
                                    _statusFilter = LedgerStatusFilter.settled),
                              ),
                              if (highScale) sortChip,
                            ],
                          ),
                          Text(
                            '${filtered.length} ${filtered.length == 1 ? 'record' : 'records'}',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
        if (filtered.isEmpty)
          const SliverFillRemaining(
            hasScrollBody: false,
            child: AppEmptyState(
              icon: AppIcons.ledger,
              title: AppText.emptyLedger,
              subtitle:
                  'No matching records found. Try another filter or add a new record.',
            ),
          )
        else
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              AppTokens.space12,
              AppTokens.space4,
              AppTokens.space12,
              MediaQuery.paddingOf(context).bottom + AppTokens.space16,
            ),
            sliver: SliverList.separated(
              itemCount: filtered.length,
              separatorBuilder: (_, _) => const Gap(AppTokens.space6),
              itemBuilder: (context, index) {
                final rec = filtered[index];
                final isSelected = rec.id == widget.selectedRecordId;
                final isBorrower = rec.type == RecordType.borrower;
                final party = isBorrower
                    ? borrowers[rec.borrowerId]
                    : lenders[rec.lenderId];
                final partyName = party is Borrower
                    ? party.name
                    : (party is Lender ? party.name : AppText.emptyValueDash);
                final partyDisplayId = party is Borrower
                    ? party.displayId
                    : (party is Lender
                        ? party.displayId
                        : AppText.emptyValueDash);
                final linkedBorrowerRec =
                    !isBorrower && rec.linkedRecordId != null
                        ? recordsById[rec.linkedRecordId!]
                        : null;
                final linkedBorrower = linkedBorrowerRec?.borrowerId != null
                    ? borrowers[linkedBorrowerRec!.borrowerId!]
                    : null;
                final fin = _financialsFor(rec, records, today);
                final isActive = rec.status == RecordStatus.active;
                final highScale =
                    MediaQuery.textScalerOf(context).scale(14) > 20;
                final String endSpanText;
                if (!isActive) {
                  endSpanText = rec.settledDate != null &&
                          rec.settledDate != rec.startDate
                      ? '→ ${formatDate(rec.settledDate!)}'
                      : '→ Settled';
                } else if (rec.endDate != null) {
                  endSpanText = '→ Ends ${formatDate(rec.endDate!)}';
                } else {
                  endSpanText = '→ Ongoing';
                }

                final dueWidget = ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: highScale ? double.infinity : 116,
                  ),
                  child: Column(
                    crossAxisAlignment: highScale
                        ? CrossAxisAlignment.start
                        : CrossAxisAlignment.end,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        formatCurrency(fin.totalDue),
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: isBorrower
                              ? theme.colorScheme.primary
                              : semantic.amber,
                          fontFeatures: AppTokens.tabularFigures,
                        ),
                      ),
                      const Gap(4),
                      AppStatusBadge(isActive: isActive),
                      const Gap(2),
                      Text(
                        endSpanText,
                        textAlign: highScale ? TextAlign.start : TextAlign.end,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                );

                return RepaintBoundary(
                  child: AppGlassCard(
                    padding: EdgeInsets.zero,
                    borderColor: isSelected
                        ? theme.colorScheme.secondary
                        : (isBorrower
                            ? null
                            : semantic.amber.withValues(alpha: 0.25)),
                    onTap: () =>
                        openDetail(context, AppRoute.recordDetail(rec.id)),
                    child: Padding(
                      key: ValueKey('ledger_row_${rec.id}'),
                      padding: const EdgeInsets.all(AppTokens.space12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              AppIconBadge(
                                icon: isBorrower
                                    ? AppIcons.borrowers
                                    : AppIcons.lenders,
                                backgroundColor: isBorrower
                                    ? theme.colorScheme.primaryContainer
                                    : semantic.amberContainer,
                                foregroundColor: isBorrower
                                    ? theme.colorScheme.onPrimaryContainer
                                    : semantic.amber,
                              ),
                              const Gap(AppTokens.space12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      partyName,
                                      maxLines: highScale ? 2 : 1,
                                      overflow: TextOverflow.ellipsis,
                                      style:
                                          theme.textTheme.titleSmall?.copyWith(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const Gap(2),
                                    Wrap(
                                      spacing: AppTokens.space6,
                                      runSpacing: 2,
                                      children: [
                                        Text(
                                          isBorrower ? 'Lent' : 'Borrowed',
                                          style: theme.textTheme.labelMedium
                                              ?.copyWith(
                                            fontWeight: FontWeight.w700,
                                            color: isBorrower
                                                ? theme.colorScheme.primary
                                                : semantic.amber,
                                          ),
                                        ),
                                        Text(
                                          '${rec.transactionId} · $partyDisplayId',
                                          style: theme.textTheme.labelMedium
                                              ?.copyWith(
                                            color: theme
                                                .colorScheme.onSurfaceVariant,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              if (!highScale) ...[
                                const Gap(AppTokens.space8),
                                dueWidget,
                              ],
                            ],
                          ),
                          if (linkedBorrowerRec != null) ...[
                            const Gap(AppTokens.space8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppTokens.space8,
                                vertical: AppTokens.space4,
                              ),
                              decoration: BoxDecoration(
                                color: theme.colorScheme.primaryContainer
                                    .withValues(alpha: 0.45),
                                borderRadius:
                                    BorderRadius.circular(AppTokens.radius8),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    AppIcons.link,
                                    size: 14,
                                    color:
                                        theme.colorScheme.onPrimaryContainer,
                                  ),
                                  const Gap(AppTokens.space6),
                                  Expanded(
                                    child: Text(
                                      'Linked borrower: ${linkedBorrower?.name ?? AppText.emptyValueDash} · ${linkedBorrowerRec.transactionId}',
                                      key: ValueKey(
                                        'ledger_row_linked_borrower_${rec.id}',
                                      ),
                                      style:
                                          theme.textTheme.bodySmall?.copyWith(
                                        color: theme
                                            .colorScheme.onPrimaryContainer,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          const Gap(AppTokens.space8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppTokens.space12,
                              vertical: AppTokens.space8,
                            ),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.surfaceContainerLow,
                              borderRadius:
                                  BorderRadius.circular(AppTokens.radius12),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Wrap(
                                  spacing: AppTokens.space12,
                                  runSpacing: 2,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          AppIcons.calendar,
                                          size: 13,
                                          color: theme
                                              .colorScheme.onSurfaceVariant,
                                        ),
                                        const Gap(4),
                                        Flexible(
                                          child: Text(
                                            formatDate(rec.startDate),
                                            style: theme.textTheme.bodySmall
                                                ?.copyWith(
                                              color: theme
                                                  .colorScheme.onSurfaceVariant,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    Text(
                                      'Principal: ${formatCurrency(rec.principalAmount)}',
                                      style:
                                          theme.textTheme.bodySmall?.copyWith(
                                        color: theme.colorScheme.onSurface,
                                        fontWeight: FontWeight.w600,
                                        fontFeatures: AppTokens.tabularFigures,
                                      ),
                                    ),
                                  ],
                                ),
                                const Gap(2),
                                Text(
                                  '${formatRate(rec.interestRate)}%/mo · ${isBorrower ? 'Interest' : 'Interest payable'}: ${formatCurrency(fin.totalInterest)}',
                                  key: ValueKey('ledger_row_interest_${rec.id}'),
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                    fontFeatures: AppTokens.tabularFigures,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (highScale) ...[
                            const Gap(AppTokens.space8),
                            dueWidget,
                          ],
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }
}

class _RecordDetailPlaceholder extends StatelessWidget {
  final String recordId;

  const _RecordDetailPlaceholder({required this.recordId});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Text('Record: $recordId'),
    );
  }
}
