import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/clock/today_provider.dart';
import '../../../core/data/providers/repository_providers.dart';
import '../../../core/domain/date_only.dart';
import '../../../core/domain/ledger_record.dart';
import '../../../core/domain/party.dart';
import '../../../core/domain/photo_store.dart';
import '../../../core/engine/ledger_engine.dart';
import '../../../core/format/format.dart';
import '../../../core/navigation/app_route.dart';
import '../../../core/navigation/navigation_helpers.dart';
import '../../../core/ui/app_ui.dart';
import 'add_edit_borrower_dialog.dart';

/// Borrowers list pane (or full screen in Compact/Medium) (§Step 5, D30–D33).
class BorrowerListScreen extends ConsumerStatefulWidget {
  final String? selectedBorrowerId;

  const BorrowerListScreen({
    super.key,
    this.selectedBorrowerId,
  });

  @override
  ConsumerState<BorrowerListScreen> createState() => _BorrowerListScreenState();
}

class _BorrowerListScreenState extends ConsumerState<BorrowerListScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  bool _newestFirst = true;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final borrowersAsync = ref.watch(borrowersProvider);
    final activeRecordsAsync = ref.watch(allActiveRecordsProvider);
    final allRecordsAsync = ref.watch(allRecordsProvider);
    final today = ref.watch(todayProvider);
    final photoStore = ref.watch(photoStoreProvider);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final semantic = context.appColors;

    final activeRecords =
        activeRecordsAsync.asData?.value ?? const <LedgerRecord>[];
    final allRecords = allRecordsAsync.asData?.value ?? activeRecords;

    final activeCountByBorrower = <String, int>{};
    final activeInterestByBorrower = <String, int>{};
    final activeDueByBorrower = <String, int>{};
    final firstDateByBorrower = <String, DateOnly>{};
    final latestDateByBorrower = <String, DateOnly>{};
    for (final rec in activeRecords) {
      if (rec.type.isBorrower && rec.borrowerId != null) {
        final bid = rec.borrowerId!;
        final fin = calculateRecordFinancials(rec, today);
        activeCountByBorrower[bid] = (activeCountByBorrower[bid] ?? 0) + 1;
        activeInterestByBorrower[bid] =
            (activeInterestByBorrower[bid] ?? 0) + fin.totalInterest.paise;
        activeDueByBorrower[bid] =
            (activeDueByBorrower[bid] ?? 0) + fin.totalDue.paise;
      }
    }
    for (final rec in allRecords) {
      if (rec.type.isBorrower && rec.borrowerId != null) {
        final bid = rec.borrowerId!;
        final existingFirst = firstDateByBorrower[bid];
        if (existingFirst == null || rec.startDate < existingFirst) {
          firstDateByBorrower[bid] = rec.startDate;
        }
        final recLatest = rec.settledDate != null && rec.settledDate! > rec.startDate
            ? rec.settledDate!
            : rec.startDate;
        final existingLatest = latestDateByBorrower[bid];
        if (existingLatest == null || recLatest > existingLatest) {
          latestDateByBorrower[bid] = recLatest;
        }
      }
    }

    final allBorrowers = borrowersAsync.asData?.value ?? const <Borrower>[];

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
                        key: const Key('borrower_search_field'),
                        controller: _searchController,
                        placeholder:
                            const Text('Search borrowers or CUST ID'),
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
                        onChanged: (value) =>
                            setState(() => _searchQuery = value),
                      ),
                    ),
                    const Gap(AppTokens.space8),
                    AppButton.tonal(
                      key: const Key('borrowers_new_btn'),
                      size: AppButtonSize.sm,
                      leading: const Icon(AppIcons.add, size: 16),
                      onPressed: () => AddEditBorrowerDialog.show(context),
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
                      key: const Key('borrowers_sort_toggle_chip'),
                      avatar: const Icon(AppIcons.history, size: 14),
                      label: Text(
                        _newestFirst ? 'Newest → Oldest' : 'Oldest → Newest',
                      ),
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
                    ),
                    Text(
                      '${allBorrowers.length} ${allBorrowers.length == 1 ? 'borrower' : 'borrowers'}',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colors.onSurfaceVariant,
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
          child: borrowersAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (err, _) => Center(child: Text(err.toString())),
            data: (borrowers) {
              final query = _searchQuery.trim().toLowerCase();
              final filtered = borrowers.where((b) {
                if (query.isEmpty) return true;
                return b.name.toLowerCase().contains(query) ||
                    b.displayId.toLowerCase().contains(query) ||
                    b.phone.toLowerCase().contains(query);
              }).toList();

              DateOnly activityDateFor(Borrower b) =>
                  latestDateByBorrower[b.id] ??
                  DateOnly.fromDateTime(
                    DateTime.fromMillisecondsSinceEpoch(
                      b.createdAt,
                      isUtc: true,
                    ).toLocal(),
                  );

              filtered.sort((a, b) {
                final dateCmp = _newestFirst
                    ? activityDateFor(b).compareTo(activityDateFor(a))
                    : activityDateFor(a).compareTo(activityDateFor(b));
                if (dateCmp != 0) return dateCmp;
                return _newestFirst
                    ? b.createdAt.compareTo(a.createdAt)
                    : a.createdAt.compareTo(b.createdAt);
              });

              if (filtered.isEmpty) {
                return AppEmptyState(
                  icon: AppIcons.borrowers,
                  title: AppText.emptyBorrowers,
                  subtitle: _searchQuery.trim().isEmpty
                      ? 'Add a borrower to start tracking money lent and collateral.'
                      : 'No borrowers matched "${_searchQuery.trim()}".',
                );
              }

              return ListView.separated(
                padding: EdgeInsets.fromLTRB(
                  AppTokens.space12,
                  AppTokens.space4,
                  AppTokens.space12,
                  MediaQuery.paddingOf(context).bottom + AppTokens.space16,
                ),
                itemCount: filtered.length,
                separatorBuilder: (_, _) => const Gap(AppTokens.space8),
                itemBuilder: (context, index) {
                  final b = filtered[index];
                  final isSelected = b.id == widget.selectedBorrowerId;
                  final activeCount = activeCountByBorrower[b.id] ?? 0;
                  final activeInterest = Money(activeInterestByBorrower[b.id] ?? 0);
                  final activeDue = Money(activeDueByBorrower[b.id] ?? 0);
                  final firstDate = firstDateByBorrower[b.id];
                  final latestDate = latestDateByBorrower[b.id];
                  final createdDate = DateOnly.fromDateTime(
                    DateTime.fromMillisecondsSinceEpoch(
                      b.createdAt,
                      isUtc: true,
                    ).toLocal(),
                  );
                  final String dateSpanLabel;
                  if (latestDate != null && firstDate != null) {
                    dateSpanLabel = latestDate == firstDate
                        ? 'Date: ${formatDate(latestDate)}'
                        : 'Newest: ${formatDate(latestDate)} · First: ${formatDate(firstDate)}';
                  } else {
                    dateSpanLabel = 'Added: ${formatDate(createdDate)}';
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
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              b.phone.trim().isEmpty
                                  ? b.displayId
                                  : '${b.displayId} · ${b.phone}',
                            ),
                            Text(
                              dateSpanLabel,
                              key: ValueKey('borrower_row_dates_${b.id}'),
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                          if (activeCount > 0) ...[
                            const Gap(4),
                            Wrap(
                              spacing: AppTokens.space6,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                AppBadge(
                                  backgroundColor: semantic.borrowerContainer,
                                  foregroundColor: semantic.borrowerAccent,
                                  child: Text(
                                    '$activeCount active · ${formatCurrency(activeDue)}',
                                  ),
                                ),
                                Text(
                                  'Interest: ${formatCurrency(activeInterest)}',
                                  key: ValueKey('borrower_row_interest_${b.id}'),
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: colors.onSurfaceVariant,
                                    fontFeatures: AppTokens.tabularFigures,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                      trailing: AppTooltip(
                        builder: (_) => const Text('Edit Borrower'),
                        child: AppIconButton.ghost(
                          key: ValueKey('borrower_edit_${b.id}'),
                          icon: const Icon(AppIcons.edit, size: 18),
                          onPressed: () =>
                              AddEditBorrowerDialog.show(context, borrower: b),
                        ),
                      ),
                      onTap: () =>
                          openDetail(context, AppRoute.borrowerDetail(b.id)),
                    ),
                  ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}

/// Renders only the 256 px thumbnail from `images/thumbs/` (never the full image)
/// with an initials circle fallback (§4.3, D30–D33).
class BorrowerThumbnailAvatar extends StatelessWidget {
  final Borrower borrower;
  final PhotoStore photoStore;
  final double radius;

  const BorrowerThumbnailAvatar({
    super.key,
    required this.borrower,
    required this.photoStore,
    this.radius = 22,
  });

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
