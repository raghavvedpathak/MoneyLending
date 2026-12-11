import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/domain/enums.dart';
import '../../../core/format/format.dart';
import '../../../core/navigation/app_route.dart';
import '../../../core/navigation/navigation_helpers.dart';
import '../../../core/ui/app_ui.dart';
import '../providers/lender_list_provider.dart';
import 'add_edit_lender_dialog.dart';

/// Lenders list segment inside Borrowers & Lenders tab (Step 5, D56, D63).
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
                      child: AppInput(
                        key: const Key('lender_search_field'),
                        controller: _searchController,
                        placeholder:
                            const Text('Search lenders or LEND ID'),
                        leading: const Icon(
                          AppIcons.search,
                          size: AppTokens.iconSizeSmall,
                        ),
                        trailing: filter.searchQuery.isNotEmpty
                            ? ExcludeFocus(
                                child: AppIconButton.ghost(
                                  width: 28,
                                  height: 28,
                                  padding: EdgeInsets.zero,
                                  icon: const Icon(AppIcons.close, size: 16),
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
                      leading: const Icon(AppIcons.add, size: 16),
                      onPressed: () => AddEditLenderDialog.show(context),
                      child: const Text('New'),
                    ),
                  ],
                ),
                const Gap(AppTokens.space8),
                Wrap(
                  spacing: AppTokens.space8,
                  runSpacing: AppTokens.space4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  alignment: WrapAlignment.spaceBetween,
                  children: [
                    FilterChip(
                      key: const Key('lenders_sort_toggle_chip'),
                      avatar: const Icon(AppIcons.history, size: 14),
                      label: Text(
                        filter.newestFirst
                            ? 'Newest → Oldest'
                            : 'Oldest → Newest',
                      ),
                      selected: false,
                      onSelected: (_) => filterNotifier.toggleSortOrder(),
                      showCheckmark: false,
                      visualDensity: VisualDensity.compact,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      labelPadding: const EdgeInsets.symmetric(horizontal: 4),
                    ),
                    Text(
                      '$totalCount ${totalCount == 1 ? 'lender' : 'lenders'}',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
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
                        ? 'Add an individual or institution lender to track money borrowed.'
                        : 'No lenders matched "${filter.searchQuery.trim()}".',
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
                      final typeLabel = l.lenderType == LenderType.institution
                          ? AppText.lenderTypeInstitution
                          : AppText.lenderTypeIndividual;

                      final String dateSpanLabel;
                      if (row.latestDate != null && row.firstDate != null) {
                        dateSpanLabel = row.latestDate == row.firstDate
                            ? 'Date: ${formatDate(row.latestDate!)}'
                            : 'Newest: ${formatDate(row.latestDate!)} · First: ${formatDate(row.firstDate!)}';
                      } else {
                        dateSpanLabel = 'Added: ${formatDate(row.createdDate)}';
                      }

                      return RepaintBoundary(
                        child: AppGlassCard(
                          padding: EdgeInsets.zero,
                          borderColor: isSelected
                              ? theme.colorScheme.primary
                              : semantic.partyBorder(
                                  isBorrower: false,
                                  alpha: 0.22,
                                ),
                          child: AppListTile(
                            key: ValueKey('lender_row_${l.id}'),
                            selected: isSelected,
                            leading: AppCircleAvatar(
                              child: Icon(
                                l.lenderType == LenderType.institution
                                    ? AppIcons.lenders
                                    : AppIcons.person,
                              ),
                            ),
                            title: Wrap(
                              spacing: AppTokens.space8,
                              runSpacing: AppTokens.space4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  l.name,
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                AppBadge.secondary(
                                  key: ValueKey('lender_type_badge_${l.id}'),
                                  child: Text(typeLabel),
                                ),
                              ],
                            ),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  l.phone == null || l.phone!.trim().isEmpty
                                      ? l.displayId
                                      : '${l.displayId} · ${l.phone}',
                                ),
                                Text(
                                  dateSpanLabel,
                                  key: ValueKey('lender_row_dates_${l.id}'),
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                                if (row.activeCount > 0) ...[
                                  const Gap(4),
                                  Wrap(
                                    spacing: AppTokens.space6,
                                    runSpacing: 4,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      AppBadge(
                                        backgroundColor:
                                            semantic.lenderContainer,
                                        foregroundColor: semantic.lenderAccent,
                                        child: Text(
                                          '${row.activeCount} active · ${formatCurrency(row.activeDue)}',
                                        ),
                                      ),
                                      Text(
                                        'Interest payable: ${formatCurrency(row.activeInterest)}',
                                        key: ValueKey(
                                          'lender_row_interest_${l.id}',
                                        ),
                                        style:
                                            theme.textTheme.bodySmall?.copyWith(
                                          color: theme
                                              .colorScheme.onSurfaceVariant,
                                          fontFeatures:
                                              AppTokens.tabularFigures,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ],
                            ),
                            trailing: AppTooltip(
                              builder: (_) => const Text('Edit Lender'),
                              child: AppIconButton.ghost(
                                key: ValueKey('lender_edit_${l.id}'),
                                icon: const Icon(AppIcons.edit, size: 18),
                                onPressed: () => AddEditLenderDialog.show(
                                  context,
                                  lender: l,
                                ),
                              ),
                            ),
                            onTap: () => openDetail(
                              context,
                              AppRoute.lenderDetail(l.id),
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
