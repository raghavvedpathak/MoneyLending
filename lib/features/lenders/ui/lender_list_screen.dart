import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/clock/today_provider.dart';
import '../../../core/data/providers/repository_providers.dart';
import '../../../core/domain/date_only.dart';
import '../../../core/domain/enums.dart';
import '../../../core/domain/ledger_record.dart';
import '../../../core/domain/party.dart';
import '../../../core/engine/ledger_engine.dart';
import '../../../core/format/format.dart';
import '../../../core/navigation/app_route.dart';
import '../../../core/navigation/navigation_helpers.dart';
import '../../../core/ui/app_ui.dart';
import 'add_edit_lender_dialog.dart';

/// Lenders list segment inside Borrowers & Lenders tab (§Step 5, v1-37 tab 2).
class LenderListScreen extends ConsumerStatefulWidget {
  final String? selectedLenderId;

  const LenderListScreen({
    super.key,
    this.selectedLenderId,
  });

  @override
  ConsumerState<LenderListScreen> createState() => _LenderListScreenState();
}

class _LenderListScreenState extends ConsumerState<LenderListScreen> {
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
    final lendersAsync = ref.watch(lendersProvider);
    final activeRecordsAsync = ref.watch(allActiveRecordsProvider);
    final allRecordsAsync = ref.watch(allRecordsProvider);
    final today = ref.watch(todayProvider);
    final theme = Theme.of(context);
    final semantic = context.appColors;

    final activeRecords =
        activeRecordsAsync.asData?.value ?? const <LedgerRecord>[];
    final allRecords = allRecordsAsync.asData?.value ?? activeRecords;

    final activeCountByLender = <String, int>{};
    final activeInterestByLender = <String, int>{};
    final activeDueByLender = <String, int>{};
    final firstDateByLender = <String, DateOnly>{};
    final latestDateByLender = <String, DateOnly>{};
    for (final rec in activeRecords) {
      if (rec.type.isLender && rec.lenderId != null) {
        final lid = rec.lenderId!;
        final fin = calculateRecordFinancials(rec, today);
        activeCountByLender[lid] = (activeCountByLender[lid] ?? 0) + 1;
        activeInterestByLender[lid] =
            (activeInterestByLender[lid] ?? 0) + fin.totalInterest.paise;
        activeDueByLender[lid] =
            (activeDueByLender[lid] ?? 0) + fin.totalDue.paise;
      }
    }
    for (final rec in allRecords) {
      if (rec.type.isLender && rec.lenderId != null) {
        final lid = rec.lenderId!;
        final existingFirst = firstDateByLender[lid];
        if (existingFirst == null || rec.startDate < existingFirst) {
          firstDateByLender[lid] = rec.startDate;
        }
        final recLatest = rec.settledDate != null && rec.settledDate! > rec.startDate
            ? rec.settledDate!
            : rec.startDate;
        final existingLatest = latestDateByLender[lid];
        if (existingLatest == null || recLatest > existingLatest) {
          latestDateByLender[lid] = recLatest;
        }
      }
    }

    final allLenders = lendersAsync.asData?.value ?? const <Lender>[];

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
                      '${allLenders.length} ${allLenders.length == 1 ? 'lender' : 'lenders'}',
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
          child: lendersAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (err, _) => Center(child: Text(err.toString())),
            data: (lenders) {
              final query = _searchQuery.trim().toLowerCase();
              final filtered = lenders.where((l) {
                if (query.isEmpty) return true;
                return l.name.toLowerCase().contains(query) ||
                    l.displayId.toLowerCase().contains(query) ||
                    l.phone.toLowerCase().contains(query) ||
                    (l.institutionDetails?.toLowerCase().contains(query) ??
                        false);
              }).toList();

              DateOnly activityDateFor(Lender l) =>
                  latestDateByLender[l.id] ??
                  DateOnly.fromDateTime(
                    DateTime.fromMillisecondsSinceEpoch(
                      l.createdAt,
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
                  icon: AppIcons.lenders,
                  title: AppText.emptyLenders,
                  subtitle: _searchQuery.trim().isEmpty
                      ? 'Add an individual or institution lender to track money borrowed.'
                      : 'No lenders matched "${_searchQuery.trim()}".',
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
                  final l = filtered[index];
                  final isSelected = l.id == widget.selectedLenderId;
                  final typeLabel = l.lenderType == LenderType.institution
                      ? 'Institution'
                      : 'Individual';
                  final activeCount = activeCountByLender[l.id] ?? 0;
                  final activeInterest = Money(activeInterestByLender[l.id] ?? 0);
                  final activeDue = Money(activeDueByLender[l.id] ?? 0);
                  final firstDate = firstDateByLender[l.id];
                  final latestDate = latestDateByLender[l.id];
                  final createdDate = DateOnly.fromDateTime(
                    DateTime.fromMillisecondsSinceEpoch(
                      l.createdAt,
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
                              l.phone.trim().isEmpty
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
                          if (activeCount > 0) ...[
                            const Gap(4),
                            Wrap(
                              spacing: AppTokens.space6,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                AppBadge(
                                  backgroundColor: semantic.lenderContainer,
                                  foregroundColor: semantic.lenderAccent,
                                  child: Text(
                                    '$activeCount active · ${formatCurrency(activeDue)}',
                                  ),
                                ),
                                Text(
                                  'Interest payable: ${formatCurrency(activeInterest)}',
                                  key: ValueKey('lender_row_interest_${l.id}'),
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                    fontFeatures: AppTokens.tabularFigures,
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
                          onPressed: () =>
                              AddEditLenderDialog.show(context, lender: l),
                        ),
                      ),
                      onTap: () =>
                          openDetail(context, AppRoute.lenderDetail(l.id)),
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
