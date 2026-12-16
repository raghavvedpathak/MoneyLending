import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/domain/party.dart';
import '../../../core/domain/photo_store.dart';
import '../../../core/navigation/app_route.dart';
import '../../../core/navigation/navigation_helpers.dart';
import '../../../core/ui/app_text.dart';
import '../../../core/ui/app_ui.dart';
import '../providers/borrower_list_provider.dart';
import 'add_edit_borrower_dialog.dart';

/// Borrowers list pane (or full screen in Compact/Medium) (Step 5, D30–D33, D56, D82).
class BorrowerListScreen extends ConsumerStatefulWidget {
  const BorrowerListScreen({
    super.key,
    this.selectedBorrowerId,
  });

  final String? selectedBorrowerId;

  @override
  ConsumerState<BorrowerListScreen> createState() => _BorrowerListScreenState();
}

class _BorrowerListScreenState extends ConsumerState<BorrowerListScreen> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _searchController.text = ref.read(borrowerListFilterProvider).searchQuery;
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final listState = ref.watch(borrowerListProvider);
    final filter = ref.watch(borrowerListFilterProvider);
    final filterNotifier = ref.read(borrowerListFilterProvider.notifier);
    final photoStore = ref.watch(borrowerPhotoStoreProvider);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final semantic = context.appColors;

    final totalCount = switch (listState) {
      UiSuccess<BorrowerListViewData>(:final data) => data.totalCount,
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
                        key: const Key('borrower_search_field'),
                        controller: _searchController,
                        hintText: AppText.borrowerSearchHint,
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
                      key: const Key('borrowers_new_btn'),
                      size: AppButtonSize.sm,
                      leading: const Icon(
                        AppIcons.add,
                        size: AppTokens.iconSizeSmall,
                      ),
                      onPressed: () => AddEditBorrowerDialog.show(context),
                      child: const Text(AppText.actionNew),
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
                      key: const Key('borrowers_sort_toggle_chip'),
                      avatar: const Icon(
                        AppIcons.history,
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
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppTokens.space6,
                        vertical: AppTokens.space2,
                      ),
                      labelPadding: const EdgeInsets.symmetric(
                        horizontal: AppTokens.space4,
                      ),
                    ),
                    Text(
                      AppText.formatBorrowerCount(totalCount),
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: colors.onSurfaceVariant,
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
            UiLoading<BorrowerListViewData>() => const Center(
                child: CircularProgressIndicator(),
              ),
            UiError<BorrowerListViewData>(:final message) => Center(
                child: Text(message),
              ),
            UiSuccess<BorrowerListViewData>(:final data) => data.rows.isEmpty
                ? AppEmptyState(
                    icon: AppIcons.borrowers,
                    title: AppText.emptyBorrowers,
                    subtitle: filter.searchQuery.trim().isEmpty
                        ? AppText.emptyBorrowersSubtitle
                        : AppText.formatNoBorrowersMatched(
                            filter.searchQuery.trim(),
                          ),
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
                      final b = row.borrower;
                      final isSelected = b.id == widget.selectedBorrowerId;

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

                      return RepaintBoundary(
                        child: AppGlassCard(
                          padding: EdgeInsets.zero,
                          borderColor: isSelected
                              ? colors.primary
                              : semantic.partyBorder(
                                  isBorrower: true,
                                  alpha: 0.22,
                                ),
                          child: AppListTile(
                            key: ValueKey('borrower_row_${b.id}'),
                            selected: isSelected,
                            leading: BorrowerThumbnailAvatar(
                              borrower: b,
                              photoStore: photoStore,
                            ),
                            title: Text(
                              b.name,
                              style: theme.textTheme.titleSmall,
                            ),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  AppText.formatPartyIdWithPhone(
                                    b.displayId,
                                    b.phone,
                                  ),
                                ),
                                Text(
                                  dateSpanLabel,
                                  key: ValueKey('borrower_row_dates_${b.id}'),
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: colors.onSurfaceVariant,
                                  ),
                                ),
                                if (row.activeCount > 0) ...[
                                  const Gap(AppTokens.space4),
                                  Wrap(
                                    spacing: AppTokens.space6,
                                    runSpacing: AppTokens.space4,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      AppBadge(
                                        backgroundColor:
                                            semantic.borrowerContainer,
                                        foregroundColor:
                                            semantic.borrowerAccent,
                                        child: Text(
                                          AppText.formatPartyActiveDue(
                                            row.activeCount,
                                            row.activeDue,
                                          ),
                                        ),
                                      ),
                                      Text(
                                        AppText.formatBorrowerActiveInterest(
                                          row.activeInterest,
                                        ),
                                        key: ValueKey(
                                          'borrower_row_interest_${b.id}',
                                        ),
                                        style:
                                            theme.textTheme.bodySmall?.copyWith(
                                          color: colors.onSurfaceVariant,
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
                              builder: (_) =>
                                  const Text(AppText.tooltipEditBorrower),
                              child: AppIconButton.ghost(
                                key: ValueKey('borrower_edit_${b.id}'),
                                icon: const Icon(
                                  AppIcons.edit,
                                  size: AppTokens.iconSizeSmall,
                                ),
                                onPressed: () => AddEditBorrowerDialog.show(
                                  context,
                                  borrower: b,
                                ),
                              ),
                            ),
                            onTap: () => openDetail(
                              context,
                              AppRoute.borrowerDetail(b.id),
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

/// Renders only the 256 px thumbnail from `images/thumbs/` (never the full image)
/// with an initials circle fallback (§4.3, D30–D33).
class BorrowerThumbnailAvatar extends StatelessWidget {
  const BorrowerThumbnailAvatar({
    super.key,
    required this.borrower,
    required this.photoStore,
    this.radius = AppTokens.space24,
  });

  final Borrower borrower;
  final PhotoStore photoStore;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final trimmed = borrower.name.trim();
    final initial = trimmed.isNotEmpty ? trimmed[0].toUpperCase() : 'B';
    final path = borrower.photoFile;

    final initialsFallback = AppCircleAvatar(
      key: ValueKey('borrower_initials_${borrower.id}'),
      radius: radius,
      child: Text(initial),
    );

    if (path != null && path.isNotEmpty) {
      final diameter = radius * 2;
      return LazyPhotoThumbnail(
        relativePath: path,
        photoStore: photoStore,
        width: diameter,
        height: diameter,
        isCircular: true,
        imageKey: ValueKey('borrower_thumb_${borrower.id}'),
        placeholder: initialsFallback,
      );
    }

    return initialsFallback;
  }
}
