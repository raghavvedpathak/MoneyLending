import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/clock/today_provider.dart';
import '../../../core/data/providers/repository_providers.dart';
import '../../../core/domain/enums.dart';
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
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();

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
      body: SafeArea(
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

        final matchesTx = rec.transactionId.toLowerCase().contains(query);
        final matchesName = partyName.toLowerCase().contains(query);
        final matchesPartyId = partyId.toLowerCase().contains(query);
        if (!matchesTx && !matchesName && !matchesPartyId) {
          continue;
        }
      }

      filtered.add(rec);
    }

    // Sorted by startDate descending, tie-break on numeric sequence descending (newest first)
    filtered.sort((a, b) {
      final dateCmp = b.startDate.compareTo(a.startDate);
      if (dateCmp != 0) return dateCmp;
      return parseNumericSequenceFromId(b.transactionId)
          .compareTo(parseNumericSequenceFromId(a.transactionId));
    });

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppTokens.space12,
              AppTokens.space12,
              AppTokens.space12,
              AppTokens.space8,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppInput(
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
                ),
                const Gap(AppTokens.space8),
                Wrap(
                  spacing: AppTokens.space6,
                  runSpacing: AppTokens.space6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _buildFilterChip(
                      label: 'All types',
                      selected: _typeFilter == LedgerTypeFilter.all,
                      onPressed: () =>
                          setState(() => _typeFilter = LedgerTypeFilter.all),
                    ),
                    _buildFilterChip(
                      label: AppText.tabBorrowers,
                      selected: _typeFilter == LedgerTypeFilter.borrower,
                      onPressed: () => setState(
                          () => _typeFilter = LedgerTypeFilter.borrower),
                    ),
                    _buildFilterChip(
                      label: AppText.tabLenders,
                      selected: _typeFilter == LedgerTypeFilter.lender,
                      onPressed: () => setState(
                          () => _typeFilter = LedgerTypeFilter.lender),
                    ),
                    const SizedBox(width: AppTokens.space6),
                    _buildFilterChip(
                      label: 'All statuses',
                      selected: _statusFilter == LedgerStatusFilter.all,
                      onPressed: () => setState(
                          () => _statusFilter = LedgerStatusFilter.all),
                    ),
                    _buildFilterChip(
                      label: 'Active',
                      selected: _statusFilter == LedgerStatusFilter.active,
                      onPressed: () => setState(
                          () => _statusFilter = LedgerStatusFilter.active),
                    ),
                    _buildFilterChip(
                      label: 'Settled',
                      selected: _statusFilter == LedgerStatusFilter.settled,
                      onPressed: () => setState(
                          () => _statusFilter = LedgerStatusFilter.settled),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        if (filtered.isEmpty)
          const SliverFillRemaining(
            hasScrollBody: false,
            child: Center(
              child: Padding(
                padding: EdgeInsets.all(AppTokens.space16),
                child: Text(AppText.emptyLedger),
              ),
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
              separatorBuilder: (_, _) => const Gap(AppTokens.space8),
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
                final fin = calculateRecordFinancials(rec, today);
                final isActive = rec.status == RecordStatus.active;

                return AppCard(
                  padding: EdgeInsets.zero,
                  borderColor: isSelected ? theme.colorScheme.primary : null,
                  child: AppListTile(
                    key: ValueKey('ledger_row_${rec.id}'),
                    selected: isSelected,
                    leading: AppIconBadge(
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
                    title: Wrap(
                      spacing: AppTokens.space6,
                      runSpacing: AppTokens.space4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(partyName),
                        Text(
                          rec.transactionId,
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Gap(2),
                        Wrap(
                          spacing: AppTokens.space6,
                          runSpacing: 2,
                          children: [
                            Text(partyDisplayId),
                            const Text('·'),
                            Text(formatDate(rec.startDate)),
                          ],
                        ),
                        const Gap(4),
                        Wrap(
                          spacing: AppTokens.space8,
                          runSpacing: 2,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              'Due: ${formatCurrency(fin.totalDue)}',
                              style: theme.textTheme.labelMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: theme.colorScheme.onSurface,
                              ),
                            ),
                            Text(
                              '(Principal: ${formatCurrency(rec.principalAmount)})',
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ],
                    ),
                    trailing: AppStatusBadge(isActive: isActive),
                    onTap: () =>
                        openDetail(context, AppRoute.recordDetail(rec.id)),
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
