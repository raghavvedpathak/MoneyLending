import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/domain/enums.dart';
import '../../../core/domain/record_type.dart';
import '../../../core/format/format.dart';
import '../../../core/navigation/app_route.dart';
import '../../../core/navigation/navigation_helpers.dart';
import '../../../core/ui/app_text.dart';
import '../../../core/ui/app_ui.dart';
import '../providers/ledger_provider.dart';

export '../providers/ledger_provider.dart'
    show LedgerStatusFilter, LedgerTypeFilter;

/// Ledger tab displaying all records with Borrower/Lender and Active/Settled
/// filters plus party/ID search (Step 5, D26, D47, D56, D82).
class LedgerScreen extends ConsumerStatefulWidget {
  const LedgerScreen({
    super.key,
    this.selectedRecordId,
    this.detailBuilder,
    this.onShrinkWithSelection,
    this.onClearSelection,
  });

  final String? selectedRecordId;
  final Widget Function(BuildContext context, String recordId)? detailBuilder;
  final ValueChanged<String>? onShrinkWithSelection;
  final VoidCallback? onClearSelection;

  @override
  ConsumerState<LedgerScreen> createState() => _LedgerScreenState();
}

class _LedgerScreenState extends ConsumerState<LedgerScreen> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _searchController.text = ref.read(ledgerFilterProvider).searchQuery;
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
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
              leading: const Icon(
                AppIcons.add,
                size: AppTokens.iconSizeSmall,
              ),
              onPressed: () => showNewRecordTypeMenuAndSheet(context),
              child: Text(isCompact ? AppText.actionNew : AppText.actionNewRecord),
            ),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(AppTokens.elevation1),
          child: Divider(
            height: AppTokens.elevation1,
            thickness: AppTokens.elevation1,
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
            onClearSelection: widget.onClearSelection,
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
      padding: const EdgeInsets.symmetric(
        horizontal: AppTokens.space6,
        vertical: AppTokens.space2,
      ),
      labelPadding: const EdgeInsets.symmetric(horizontal: AppTokens.space4),
    );
  }

  Widget _buildFilterCard(
    BuildContext context, {
    required LedgerFilterState filter,
    required LedgerFilterNotifier filterNotifier,
    required int loadedCount,
    required bool hasMore,
  }) {
    final theme = Theme.of(context);
    final highScale =
        MediaQuery.textScalerOf(context).scale(AppTokens.space12) >
            AppTokens.space16 + AppTokens.space2;

    final searchField = AppTextField(
      key: const Key('ledger_search_field'),
      controller: _searchController,
      hintText: AppText.ledgerSearchHint,
      isLastField: true,
      leading: const Icon(
        AppIcons.search,
        size: AppTokens.iconSizeSmall,
      ),
      trailing: filter.searchQuery.isNotEmpty
          ? ExcludeFocus(
              child: AppIconButton.ghost(
                width: AppTokens.space32,
                height: AppTokens.space32,
                padding: EdgeInsets.zero,
                icon: const Icon(
                  AppIcons.close,
                  size: AppTokens.iconSizeSmall,
                ),
                onPressed: () {
                  _searchController.clear();
                  filterNotifier.setSearchQuery('');
                },
              ),
            )
          : null,
      onChanged: filterNotifier.setSearchQuery,
    );

    final sortChip = FilterChip(
      key: const Key('ledger_sort_toggle_chip'),
      avatar: const Icon(
        AppIcons.sort,
        size: AppTokens.iconSizeSmall,
      ),
      label: Text(
        filter.newestFirst ? AppText.sortNewest : AppText.sortOldest,
      ),
      selected: false,
      onSelected: (_) => filterNotifier.toggleSortOrder(),
      showCheckmark: false,
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      padding: const EdgeInsets.symmetric(
        horizontal: AppTokens.space6,
        vertical: AppTokens.space2,
      ),
      labelPadding: const EdgeInsets.symmetric(
        horizontal: AppTokens.space4,
      ),
    );

    return AppGlassCard(
      padding: const EdgeInsets.all(AppTokens.space8),
      child: Column(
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
          const Gap(AppTokens.space6),
          AppTabs<LedgerTypeFilter>(
            value: filter.typeFilter,
            scrollable: highScale,
            onChanged: filterNotifier.setTypeFilter,
            tabs: const [
              AppTab(
                value: LedgerTypeFilter.all,
                child: Text(AppText.filterAllTypes),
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
          const Gap(AppTokens.space6),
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
                    label: AppText.filterAllStatuses,
                    selected: filter.statusFilter == LedgerStatusFilter.all,
                    onPressed: () =>
                        filterNotifier.setStatusFilter(LedgerStatusFilter.all),
                  ),
                  _buildFilterChip(
                    label: AppText.statusActive,
                    selected: filter.statusFilter == LedgerStatusFilter.active,
                    onPressed: () => filterNotifier
                        .setStatusFilter(LedgerStatusFilter.active),
                  ),
                  _buildFilterChip(
                    label: AppText.statusSettled,
                    selected: filter.statusFilter == LedgerStatusFilter.settled,
                    onPressed: () => filterNotifier
                        .setStatusFilter(LedgerStatusFilter.settled),
                  ),
                  if (highScale) sortChip,
                ],
              ),
              AppBadge.secondary(
                child: Text(
                  AppText.formatRecordCountLoaded(
                    loadedCount,
                    hasMore: hasMore,
                  ),
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontFeatures: AppTokens.tabularFigures,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildListPane(BuildContext context) {
    final pageState = ref.watch(ledgerPageProvider);
    final filter = ref.watch(ledgerFilterProvider);
    final filterNotifier = ref.read(ledgerFilterProvider.notifier);

    return switch (pageState) {
      UiLoading<LedgerPageViewData>() => const Center(
          child: CircularProgressIndicator(),
        ),
      UiError<LedgerPageViewData>(:final message) => Center(
          child: Text(message),
        ),
      UiSuccess<LedgerPageViewData>(data: final pageData) => () {
        final rows = pageData.rows;
        final hasFooter = pageData.isLoadingMore || pageData.hasMore;
        return NotificationListener<ScrollNotification>(
          onNotification: (notification) {
            if (notification.metrics.pixels >=
                notification.metrics.maxScrollExtent -
                    AppTokens.space48 * 6) {
              ref.read(ledgerPageProvider.notifier).loadNextPage();
            }
            return false;
          },
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppTokens.space12,
                    AppTokens.space8,
                    AppTokens.space12,
                    AppTokens.space4,
                  ),
                  child: _buildFilterCard(
                    context,
                    filter: filter,
                    filterNotifier: filterNotifier,
                    loadedCount: rows.length,
                    hasMore: pageData.hasMore,
                  ),
                ),
              ),
              if (pageData.isRefreshing)
                const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: AppTokens.space12),
                    child: LinearProgressIndicator(),
                  ),
                ),
              if (rows.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: AppEmptyState(
                    icon: AppIcons.ledger,
                    title: AppText.emptyLedger,
                    subtitle: filter.hasActiveFilters
                        ? AppText.emptyLedgerSubtitle
                        : AppText.ledgerEmptyNoRecordsSubtitle,
                    action: filter.hasActiveFilters
                        ? AppButton.tonal(
                            key: const Key('ledger_clear_filters_btn'),
                            size: AppButtonSize.sm,
                            onPressed: () {
                              _searchController.clear();
                              filterNotifier.clearFilters();
                            },
                            child: const Text(AppText.actionClearFilters),
                          )
                        : null,
                  ),
                )
              else
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(
                    AppTokens.space12,
                    AppTokens.space4,
                    AppTokens.space12,
                    hasFooter
                        ? AppTokens.space8
                        : MediaQuery.paddingOf(context).bottom +
                            AppTokens.space16,
                  ),
                  sliver: SliverList.separated(
                    itemCount: rows.length,
                    separatorBuilder: (_, _) => const Gap(AppTokens.space4),
                    itemBuilder: (context, index) {
                      final row = rows[index];
                      return RepaintBoundary(
                        child: _LedgerRecordCard(
                          row: row,
                          isSelected: row.id == widget.selectedRecordId,
                          onTap: () => openDetail(
                            context,
                            AppRoute.recordDetail(row.id),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              if (hasFooter)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      AppTokens.space16,
                      AppTokens.space8,
                      AppTokens.space16,
                      MediaQuery.paddingOf(context).bottom + AppTokens.space24,
                    ),
                    child: Center(
                      child: pageData.isLoadingMore
                          ? const CircularProgressIndicator()
                          : AppButton.outline(
                              key: const Key('ledger_load_more_btn'),
                              onPressed: () => ref
                                  .read(ledgerPageProvider.notifier)
                                  .loadNextPage(),
                              child: const Text(AppText.actionLoadMore),
                            ),
                    ),
                  ),
                ),
            ],
          ),
        );
      }(),
    };
  }
}

class _LedgerRecordCard extends StatelessWidget {
  const _LedgerRecordCard({
    required this.row,
    required this.isSelected,
    required this.onTap,
  });

  final LedgerRowViewData row;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final rec = row.row;
    final fin = row.financials;
    final isBorrower = rec.type == RecordType.borrower;
    final isActive = rec.status == RecordStatus.active;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final semantic = context.appColors;
    final highScale =
        MediaQuery.textScalerOf(context).scale(AppTokens.space12) >
            AppTokens.space16 + AppTokens.space2;

    final String endSpanText;
    if (!isActive) {
      endSpanText = rec.settledDate != null && rec.settledDate != rec.startDate
          ? AppText.formatLedgerSpanDate(rec.settledDate!)
          : AppText.ledgerSpanSettled;
    } else if (rec.endDate != null) {
      endSpanText = AppText.formatLedgerSpanEnds(rec.endDate!);
    } else {
      endSpanText = AppText.ledgerSpanOngoing;
    }

    final String dueCaption;
    final Color amountColor;
    if (row.hasRefundDue) {
      dueCaption = AppText.ledgerDueRefundLabel;
      amountColor = semantic.amber;
    } else if (!isActive) {
      dueCaption = AppText.paidInFullLabel;
      amountColor = colors.onSurfaceVariant;
    } else if (isBorrower) {
      dueCaption = AppText.reportColToCollect;
      amountColor = semantic.partyAccent(isBorrower: true);
    } else {
      dueCaption = AppText.reportColToPay;
      amountColor = semantic.partyAccent(isBorrower: false);
    }

    final dueWidget = Column(
      crossAxisAlignment:
          highScale ? CrossAxisAlignment.start : CrossAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          dueCaption,
          style: theme.textTheme.labelSmall?.copyWith(
            color:
                row.hasRefundDue ? semantic.amber : colors.onSurfaceVariant,
          ),
        ),
        Text(
          formatCurrency(row.primaryHeadlineAmount),
          style: theme.textTheme.titleSmall?.copyWith(
            color: amountColor,
            fontFeatures: AppTokens.tabularFigures,
          ),
        ),
        const Gap(AppTokens.space2),
        AppStatusBadge(isActive: isActive),
        if (!isActive && isBorrower && rec.openLinkedLenderCount > 0) ...[
          const Gap(AppTokens.space2),
          AppBadge(
            key: ValueKey('ledger_row_lender_open_${rec.id}'),
            backgroundColor: semantic.amberContainer,
            foregroundColor: semantic.amber,
            child: const Text(AppText.badgeLenderOpen),
          ),
        ],
      ],
    );

    return AppGlassCard(
      padding: EdgeInsets.zero,
      borderColor: isSelected
          ? colors.primary
          : row.isPastEndDate
              ? colors.error.withValues(alpha: 0.4)
              : semantic.partyBorder(
                  isBorrower: isBorrower,
                  alpha: isActive ? 0.28 : 0.16,
                ),
      onTap: onTap,
      child: Padding(
        key: ValueKey('ledger_row_${rec.id}'),
        padding: const EdgeInsets.all(AppTokens.space8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppIconBadge(
                  icon: isBorrower ? AppIcons.borrowers : AppIcons.lenders,
                  backgroundColor: semantic.partyContainer(
                    isBorrower: isBorrower,
                  ),
                  foregroundColor: semantic.partyAccent(
                    isBorrower: isBorrower,
                  ),
                ),
                const Gap(AppTokens.space10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        row.partyName,
                        maxLines: highScale ? 2 : 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall,
                      ),
                      const Gap(AppTokens.space2),
                      Wrap(
                        spacing: AppTokens.space6,
                        runSpacing: AppTokens.space2,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          AppBadge(
                            backgroundColor: semantic.partyContainer(
                              isBorrower: isBorrower,
                            ),
                            foregroundColor: semantic.partyAccent(
                              isBorrower: isBorrower,
                            ),
                            child: Text(
                              isBorrower
                                  ? AppText.ledgerTagLent
                                  : AppText.ledgerTagBorrowed,
                            ),
                          ),
                          Text(
                            AppText.formatPartyAndTransactionId(
                              rec.transactionId,
                              row.partyDisplayId,
                            ),
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: colors.onSurfaceVariant,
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
            if (row.linkedBorrowerTransactionId != null) ...[
              const Gap(AppTokens.space6),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppTokens.space8,
                  vertical: AppTokens.space4,
                ),
                decoration: BoxDecoration(
                  color: colors.primaryContainer.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(AppTokens.radius8),
                ),
                child: Row(
                  children: [
                    Icon(
                      AppIcons.link,
                      size: AppTokens.iconSizeSmall,
                      color: colors.onPrimaryContainer,
                    ),
                    const Gap(AppTokens.space6),
                    Expanded(
                      child: Text(
                        AppText.formatLinkedBorrowerSummary(
                          row.linkedBorrowerName ?? AppText.emptyValueDash,
                          row.linkedBorrowerTransactionId!,
                        ),
                        key: ValueKey('ledger_row_linked_borrower_${rec.id}'),
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: colors.onPrimaryContainer,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const Gap(AppTokens.space4),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppTokens.space10,
                vertical: AppTokens.space6,
              ),
              decoration: BoxDecoration(
                color: colors.surfaceContainerLow,
                borderRadius: BorderRadius.circular(AppTokens.radius12),
                border: Border.all(
                  color: colors.outlineVariant.withValues(alpha: 0.45),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: AppTokens.space8,
                    runSpacing: AppTokens.space2,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            AppIcons.calendar,
                            size: AppTokens.iconSizeSmall,
                            color: colors.onSurfaceVariant,
                          ),
                          const Gap(AppTokens.space4),
                          Flexible(
                            child: Text(
                              formatDate(rec.startDate),
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                      Text(
                        endSpanText,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: row.isPastEndDate
                              ? colors.error
                              : colors.onSurfaceVariant,
                        ),
                      ),
                      if (row.isPastEndDate)
                        AppBadge(
                          key: ValueKey('ledger_row_overdue_${rec.id}'),
                          backgroundColor: colors.errorContainer,
                          foregroundColor: colors.error,
                          child: const Text(AppText.badgePastEndDateShort),
                        ),
                      if (row.period != null)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              AppIcons.schedule,
                              size: AppTokens.iconSizeSmall,
                              color: colors.primary,
                            ),
                            const Gap(AppTokens.space4),
                            Flexible(
                              child: Text(
                                AppText.formatLedgerPeriodSummary(row.period!),
                                key: ValueKey('ledger_row_period_${rec.id}'),
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: colors.primary,
                                  fontFeatures: AppTokens.tabularFigures,
                                ),
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                  const Gap(AppTokens.space2),
                  Wrap(
                    spacing: AppTokens.space12,
                    runSpacing: AppTokens.space2,
                    children: [
                      Text(
                        AppText.formatPrincipalSummary(row.totalPrincipal),
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: colors.onSurface,
                          fontFeatures: AppTokens.tabularFigures,
                        ),
                      ),
                      if (row.hasPaid)
                        Text(
                          AppText.formatPaidSummary(fin.totalPaid),
                          key: ValueKey('ledger_row_paid_${rec.id}'),
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: semantic.green,
                            fontFeatures: AppTokens.tabularFigures,
                          ),
                        ),
                    ],
                  ),
                  const Gap(AppTokens.space2),
                  Text(
                    AppText.formatLedgerInterestLine(
                      interestRateBp: rec.interestRate,
                      isBorrower: isBorrower,
                      totalInterest: fin.totalInterest,
                    ),
                    key: ValueKey('ledger_row_interest_${rec.id}'),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                      fontFeatures: AppTokens.tabularFigures,
                    ),
                  ),
                ],
              ),
            ),
            if (highScale) ...[
              const Gap(AppTokens.space6),
              dueWidget,
            ],
          ],
        ),
      ),
    );
  }
}

class _RecordDetailPlaceholder extends StatelessWidget {
  const _RecordDetailPlaceholder({required this.recordId});

  final String recordId;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Text(AppText.formatRecordPlaceholder(recordId)),
    );
  }
}
