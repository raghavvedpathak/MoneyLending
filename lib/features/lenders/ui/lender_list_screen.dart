import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/domain/enums.dart';
import '../../../core/format/format.dart';
import '../../../core/navigation/app_route.dart';
import '../../../core/navigation/navigation_helpers.dart';
import '../../../core/ui/app_text.dart';
import '../../../core/ui/app_ui.dart';
import '../providers/lender_list_provider.dart';
import 'add_edit_lender_dialog.dart';

/// Lenders list segment inside Borrowers & Lenders tab (Step 5, D56, D63, D82).
class LenderListScreen extends ConsumerStatefulWidget {
  const LenderListScreen({
    super.key,
    this.selectedLenderId,
  });

  final String? selectedLenderId;

  @override
  ConsumerState<LenderListScreen> createState() => _LenderListScreenState();
}

class _LenderListScreenState extends ConsumerState<LenderListScreen> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _searchController.text = ref.read(lenderListFilterProvider).searchQuery;
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final listState = ref.watch(lenderListProvider);
    final filter = ref.watch(lenderListFilterProvider);
    final filterNotifier = ref.read(lenderListFilterProvider.notifier);
    final theme = Theme.of(context);
    final semantic = context.appColors;

    final totalCount = switch (listState) {
      UiSuccess<LenderListViewData>(:final data) => data.totalCount,
      _ => 0,
    };

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppTokens.space12,
            AppTokens.space8,
            AppTokens.space12,
            AppTokens.space6,
          ),
          child: AppGlassCard(
            padding: const EdgeInsets.all(AppTokens.space12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: AppTextField(
                        key: const Key('lender_search_field'),
                        controller: _searchController,
                        hintText: AppText.lenderSearchHint,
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
                      ),
                    ),
                    const Gap(AppTokens.space8),
                    AppButton.tonal(
                      key: const Key('lenders_new_btn'),
                      size: AppButtonSize.sm,
                      leading: const Icon(
                        AppIcons.add,
                        size: AppTokens.iconSizeSmall,
                      ),
                      onPressed: () => AddEditLenderDialog.show(context),
                      child: const Text(AppText.reportColLender),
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
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        FilterChip(
                          key: const Key('lenders_sort_toggle_chip'),
                          avatar: const Icon(
                            AppIcons.sort,
                            size: AppTokens.iconSizeSmall,
                          ),
                          label: Text(
                            filter.newestFirst
                                ? AppText.sortNewestToOldest
                                : AppText.sortOldestToNewest,
                          ),
                          selected: false,
                          onSelected: (_) => filterNotifier.toggleSortOrder(),
                          showCheckmark: false,
                          visualDensity: VisualDensity.compact,
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppTokens.space6,
                            vertical: AppTokens.space2,
                          ),
                          labelPadding: const EdgeInsets.symmetric(
                            horizontal: AppTokens.space4,
                          ),
                        ),
                        FilterChip(
                          key: const Key('lenders_active_only_chip'),
                          label: const Text(AppText.filterActiveOnly),
                          selected: filter.activeOnly,
                          onSelected: (_) => filterNotifier.toggleActiveOnly(),
                          showCheckmark: false,
                          visualDensity: VisualDensity.compact,
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppTokens.space6,
                            vertical: AppTokens.space2,
                          ),
                          labelPadding: const EdgeInsets.symmetric(
                            horizontal: AppTokens.space4,
                          ),
                        ),
                      ],
                    ),
                    AppBadge.secondary(
                      child: Text(
                        AppText.formatLenderCount(totalCount),
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          fontFeatures: AppTokens.tabularFigures,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: switch (listState) {
            UiLoading<LenderListViewData>() => const Center(
                child: CircularProgressIndicator(),
              ),
            UiError<LenderListViewData>(:final message) => Center(
                child: Text(message),
              ),
            UiSuccess<LenderListViewData>(:final data) => data.rows.isEmpty
                ? AppEmptyState(
                    icon: AppIcons.lenders,
                    title: AppText.emptyLenders,
                    subtitle: filter.searchQuery.trim().isEmpty
                        ? AppText.emptyLendersSubtitle
                        : AppText.formatNoLendersMatched(
                            filter.searchQuery.trim(),
                          ),
                    action: filter.hasActiveFilters
                        ? AppButton.tonal(
                            key: const Key('lenders_clear_filters_btn'),
                            size: AppButtonSize.sm,
                            onPressed: () {
                              _searchController.clear();
                              filterNotifier.clearFilters();
                            },
                            child: const Text(AppText.actionClearFilters),
                          )
                        : null,
                  )
                : ListView.separated(
                    padding: EdgeInsets.fromLTRB(
                      AppTokens.space12,
                      AppTokens.space4,
                      AppTokens.space12,
                      MediaQuery.paddingOf(context).bottom + AppTokens.space16,
                    ),
                    itemCount: data.rows.length,
                    separatorBuilder: (_, _) => const Gap(AppTokens.space8),
                    itemBuilder: (context, index) {
                      final row = data.rows[index];
                      final l = row.lender;
                      final isSelected = l.id == widget.selectedLenderId;
                      final hasActive = row.activeCount > 0;
                      final highScale = MediaQuery.textScalerOf(context)
                              .scale(AppTokens.space12) >
                          AppTokens.space16 + AppTokens.space2;
                      final typeLabel = l.lenderType == LenderType.institution
                          ? AppText.lenderTypeInstitution
                          : AppText.lenderTypeIndividual;

                      final String dateSpanLabel;
                      if (row.latestDate != null && row.firstDate != null) {
                        dateSpanLabel = row.latestDate == row.firstDate
                            ? AppText.formatPartyDateSingle(row.latestDate!)
                            : AppText.formatPartyDateRange(
                                row.latestDate!,
                                row.firstDate!,
                              );
                      } else {
                        dateSpanLabel =
                            AppText.formatPartyAddedDate(row.createdDate);
                      }

                      final dueWidget = hasActive
                          ? Column(
                              crossAxisAlignment: highScale
                                  ? CrossAxisAlignment.start
                                  : CrossAxisAlignment.end,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  AppText.partyActiveDueLabel,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                                Text(
                                  formatCurrency(row.activeDue),
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    color: semantic.lenderAccent,
                                    fontFeatures: AppTokens.tabularFigures,
                                  ),
                                ),
                              ],
                            )
                          : null;

                      return RepaintBoundary(
                        child: AppGlassCard(
                          padding: EdgeInsets.zero,
                          borderColor: isSelected
                              ? theme.colorScheme.primary
                              : semantic.partyBorder(
                                  isBorrower: false,
                                  alpha: hasActive ? 0.28 : 0.16,
                                ),
                          onTap: () => openDetail(
                            context,
                            AppRoute.lenderDetail(l.id),
                          ),
                          child: Padding(
                            key: ValueKey('lender_row_${l.id}'),
                            padding: const EdgeInsets.all(AppTokens.space12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    AppCircleAvatar(
                                      child: Icon(
                                        l.lenderType == LenderType.institution
                                            ? AppIcons.lenders
                                            : AppIcons.person,
                                      ),
                                    ),
                                    const Gap(AppTokens.space12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Wrap(
                                            spacing: AppTokens.space6,
                                            runSpacing: AppTokens.space4,
                                            crossAxisAlignment:
                                                WrapCrossAlignment.center,
                                            children: [
                                              Text(
                                                l.name,
                                                style:
                                                    theme.textTheme.titleSmall,
                                              ),
                                              AppBadge.secondary(
                                                key: ValueKey(
                                                  'lender_type_badge_${l.id}',
                                                ),
                                                child: Text(typeLabel),
                                              ),
                                            ],
                                          ),
                                          const Gap(AppTokens.space2),
                                          Text(
                                            AppText.formatPartyIdWithPhone(
                                              l.displayId,
                                              l.phone,
                                            ),
                                            style: theme.textTheme.bodySmall
                                                ?.copyWith(
                                              color: theme
                                                  .colorScheme.onSurfaceVariant,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (!highScale && dueWidget != null) ...[
                                      const Gap(AppTokens.space8),
                                      dueWidget,
                                    ],
                                    const Gap(AppTokens.space4),
                                    AppTooltip(
                                      builder: (_) =>
                                          const Text(AppText.tooltipEditLender),
                                      child: AppIconButton.ghost(
                                        key: ValueKey('lender_edit_${l.id}'),
                                        icon: const Icon(
                                          AppIcons.edit,
                                          size: AppTokens.iconSizeSmall,
                                        ),
                                        onPressed: () =>
                                            AddEditLenderDialog.show(
                                          context,
                                          lender: l,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                if (highScale && dueWidget != null) ...[
                                  const Gap(AppTokens.space6),
                                  dueWidget,
                                ],
                                const Gap(AppTokens.space8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: AppTokens.space10,
                                    vertical: AppTokens.space8,
                                  ),
                                  decoration: BoxDecoration(
                                    color:
                                        theme.colorScheme.surfaceContainerLow,
                                    borderRadius: BorderRadius.circular(
                                      AppTokens.radius12,
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        dateSpanLabel,
                                        key: ValueKey(
                                          'lender_row_dates_${l.id}',
                                        ),
                                        style:
                                            theme.textTheme.bodySmall?.copyWith(
                                          color: theme
                                              .colorScheme.onSurfaceVariant,
                                        ),
                                      ),
                                      if (hasActive) ...[
                                        const Gap(AppTokens.space4),
                                        Wrap(
                                          spacing: AppTokens.space8,
                                          runSpacing: AppTokens.space4,
                                          crossAxisAlignment:
                                              WrapCrossAlignment.center,
                                          children: [
                                            AppBadge(
                                              backgroundColor:
                                                  semantic.lenderContainer,
                                              foregroundColor:
                                                  semantic.lenderAccent,
                                              child: Text(
                                                AppText.formatPartyActiveDue(
                                                  row.activeCount,
                                                  row.activeDue,
                                                ),
                                              ),
                                            ),
                                            Text(
                                              AppText
                                                  .formatLenderActiveInterest(
                                                row.activeInterest,
                                              ),
                                              key: ValueKey(
                                                'lender_row_interest_${l.id}',
                                              ),
                                              style: theme.textTheme.bodySmall
                                                  ?.copyWith(
                                                color: theme.colorScheme
                                                    .onSurfaceVariant,
                                                fontFeatures:
                                                    AppTokens.tabularFigures,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          },
        ),
      ],
    );
  }
}
