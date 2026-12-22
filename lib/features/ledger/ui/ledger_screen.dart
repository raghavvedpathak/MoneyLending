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

  Widget _buildListPane(BuildContext context) {
    final pageState = ref.watch(ledgerPageProvider);
    final filter = ref.watch(ledgerFilterProvider);
    final filterNotifier = ref.read(ledgerFilterProvider.notifier);
    final theme = Theme.of(context);
    final semantic = context.appColors;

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
                notification.metrics.maxScrollExtent - 300) {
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
                        label: Text(
                          filter.newestFirst
                              ? AppText.sortNewest
                              : AppText.sortOldest,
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
                                    label: AppText.filterAllStatuses,
                                    selected: filter.statusFilter ==
                                        LedgerStatusFilter.all,
                                    onPressed: () => filterNotifier
                                        .setStatusFilter(LedgerStatusFilter.all),
                                  ),
                                  _buildFilterChip(
                                    label: AppText.statusActive,
                                    selected: filter.statusFilter ==
                                        LedgerStatusFilter.active,
                                    onPressed: () =>
                                        filterNotifier.setStatusFilter(
                                      LedgerStatusFilter.active,
                                    ),
                                  ),
                                  _buildFilterChip(
                                    label: AppText.statusSettled,
                                    selected: filter.statusFilter ==
                                        LedgerStatusFilter.settled,
                                    onPressed: () =>
                                        filterNotifier.setStatusFilter(
                                      LedgerStatusFilter.settled,
                                    ),
                                  ),
                                  if (highScale) sortChip,
                                ],
                              ),
                              Text(
                                AppText.formatRecordCount(rows.length),
                                style: theme.textTheme.labelMedium?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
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
            if (pageData.isRefreshing)
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: AppTokens.space12),
                  child: LinearProgressIndicator(),
                ),
              ),
            if (rows.isEmpty)
              const SliverFillRemaining(
                hasScrollBody: false,
                child: AppEmptyState(
                  icon: AppIcons.ledger,
                  title: AppText.emptyLedger,
                  subtitle: AppText.emptyLedgerSubtitle,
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
                      : MediaQuery.paddingOf(context).bottom + AppTokens.space16,
                ),
                sliver: SliverList.separated(
                  itemCount: rows.length,
                  separatorBuilder: (_, _) => const Gap(AppTokens.space6),
                  itemBuilder: (context, index) {
                    final row = rows[index];
                    final rec = row.row;
                    final fin = row.financials;
                    final isSelected = rec.id == widget.selectedRecordId;
                    final isBorrower = rec.type == RecordType.borrower;
                    final isActive = rec.status == RecordStatus.active;
                    final highScale =
                        MediaQuery.textScalerOf(context).scale(14) > 20;

                    final String endSpanText;
                    if (!isActive) {
                      endSpanText = rec.settledDate != null &&
                              rec.settledDate != rec.startDate
                          ? AppText.formatLedgerSpanDate(rec.settledDate!)
                          : AppText.ledgerSpanSettled;
                    } else if (rec.endDate != null) {
                      endSpanText = AppText.formatLedgerSpanEnds(rec.endDate!);
                    } else {
                      endSpanText = AppText.ledgerSpanOngoing;
                    }

                    final dueWidget = Column(
                      crossAxisAlignment: highScale
                          ? CrossAxisAlignment.start
                          : CrossAxisAlignment.end,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          formatCurrency(fin.totalDue),
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: semantic.partyAccent(isBorrower: isBorrower),
                            fontFeatures: AppTokens.tabularFigures,
                          ),
                        ),
                        const Gap(AppTokens.space4),
                        AppStatusBadge(isActive: isActive),
                        if (!isActive &&
                            isBorrower &&
                            rec.openLinkedLenderCount > 0) ...[
                          const Gap(AppTokens.space4),
                          AppBadge(
                            key: ValueKey('ledger_row_lender_open_${rec.id}'),
                            backgroundColor: semantic.amberContainer,
                            foregroundColor: semantic.amber,
                            child: const Text(AppText.badgeLenderOpen),
                          ),
                        ],
                        const Gap(AppTokens.space2),
                        Text(
                          endSpanText,
                          textAlign:
                              highScale ? TextAlign.start : TextAlign.end,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    );

                    return RepaintBoundary(
                      child: AppGlassCard(
                        padding: EdgeInsets.zero,
                        borderColor: isSelected
                            ? theme.colorScheme.primary
                            : semantic.partyBorder(
                                isBorrower: isBorrower,
                                alpha: 0.25,
                              ),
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
                                    backgroundColor: semantic.partyContainer(
                                      isBorrower: isBorrower,
                                    ),
                                    foregroundColor: semantic.partyAccent(
                                      isBorrower: isBorrower,
                                    ),
                                  ),
                                  const Gap(AppTokens.space12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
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
                                          children: [
                                            Text(
                                              isBorrower
                                                  ? AppText.ledgerTagLent
                                                  : AppText.ledgerTagBorrowed,
                                              style: theme.textTheme.labelMedium
                                                  ?.copyWith(
                                                color: semantic.partyAccent(
                                                  isBorrower: isBorrower,
                                                ),
                                              ),
                                            ),
                                            Text(
                                              AppText.formatPartyAndTransactionId(
                                                rec.transactionId,
                                                row.partyDisplayId,
                                              ),
                                              style: theme.textTheme.labelMedium
                                                  ?.copyWith(
                                                color: theme.colorScheme
                                                    .onSurfaceVariant,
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
                                const Gap(AppTokens.space8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: AppTokens.space8,
                                    vertical: AppTokens.space4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: theme.colorScheme.primaryContainer
                                        .withValues(alpha: 0.45),
                                    borderRadius: BorderRadius.circular(
                                      AppTokens.radius8,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        AppIcons.link,
                                        size: AppTokens.iconSizeSmall,
                                        color: theme
                                            .colorScheme.onPrimaryContainer,
                                      ),
                                      const Gap(AppTokens.space6),
                                      Expanded(
                                        child: Text(
                                          AppText.formatLinkedBorrowerSummary(
                                            row.linkedBorrowerName ??
                                                AppText.emptyValueDash,
                                            row.linkedBorrowerTransactionId!,
                                          ),
                                          key: ValueKey(
                                            'ledger_row_linked_borrower_${rec.id}',
                                          ),
                                          style: theme.textTheme.labelMedium
                                              ?.copyWith(
                                            color: theme
                                                .colorScheme.onPrimaryContainer,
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
                                  borderRadius: BorderRadius.circular(
                                    AppTokens.radius12,
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Wrap(
                                      spacing: AppTokens.space12,
                                      runSpacing: AppTokens.space2,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      children: [
                                        Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              AppIcons.calendar,
                                              size: AppTokens.iconSizeSmall,
                                              color: theme
                                                  .colorScheme.onSurfaceVariant,
                                            ),
                                            const Gap(AppTokens.space4),
                                            Flexible(
                                              child: Text(
                                                formatDate(rec.startDate),
                                                style: theme.textTheme.bodySmall
                                                    ?.copyWith(
                                                  color: theme.colorScheme
                                                      .onSurfaceVariant,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        Text(
                                          AppText.formatPrincipalSummary(
                                            row.totalPrincipal,
                                          ),
                                          style: theme.textTheme.labelMedium
                                              ?.copyWith(
                                            color: theme.colorScheme.onSurface,
                                            fontFeatures:
                                                AppTokens.tabularFigures,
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
                                      key: ValueKey(
                                        'ledger_row_interest_${rec.id}',
                                      ),
                                      style:
                                          theme.textTheme.bodySmall?.copyWith(
                                        color:
                                            theme.colorScheme.onSurfaceVariant,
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
