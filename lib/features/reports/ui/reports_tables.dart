import 'dart:math' as math;

import 'package:go_router/go_router.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart';

import '../../../core/domain/dashboard_stats.dart';
import '../../../core/domain/enums.dart';
import '../../../core/domain/overdue.dart';
import '../../../core/domain/reports.dart';
import '../../../core/engine/ledger_engine.dart';
import '../../../core/format/format.dart';
import '../../../core/navigation/app_route.dart';
import '../../../core/ui/adaptive_card_grid.dart';
import '../../../core/ui/app_text.dart';
import '../../../core/ui/app_ui.dart';
import '../providers/reports_provider.dart';

/// Column descriptor for horizontally scrollable report tables (§Step 8).
class _TableColumn {
  final String title;
  final int flex;
  final TextAlign align;

  const _TableColumn({
    required this.title,
    this.flex = 1,
    this.align = TextAlign.start,
  });
}

/// Renders a wide report table centered up to 1,200 dp on desktop and
/// horizontally scrollable inside its own card container on compact screens.
class _HorizontalReportTableCard extends StatefulWidget {
  final Key? tableKey;
  final double minTableWidth;
  final List<_TableColumn> columns;
  final List<Widget> rows;

  const _HorizontalReportTableCard({
    this.tableKey,
    required this.minTableWidth,
    required this.columns,
    required this.rows,
  });

  @override
  State<_HorizontalReportTableCard> createState() =>
      _HorizontalReportTableCardState();
}

class _HorizontalReportTableCardState extends State<_HorizontalReportTableCard> {
  final ScrollController _horizontalController = ScrollController();

  @override
  void dispose() {
    _horizontalController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final headerBg = theme.colorScheme.muted;
    final headerStyle = theme.typography.xSmall.copyWith(
      fontWeight: FontWeight.w700,
      color: theme.colorScheme.mutedForeground,
    );

    return Card(
      key: widget.tableKey,
      filled: true,
      fillColor: theme.colorScheme.card,
      borderColor: theme.colorScheme.border,
      padding: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final tableWidth = math.max(constraints.maxWidth, widget.minTableWidth);
          return Scrollbar(
            controller: _horizontalController,
            thumbVisibility: tableWidth > constraints.maxWidth,
            child: SingleChildScrollView(
              controller: _horizontalController,
              scrollDirection: Axis.horizontal,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minWidth: tableWidth,
                  maxWidth: tableWidth,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      color: headerBg,
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppTokens.space16,
                        vertical: AppTokens.space12,
                      ),
                      child: Row(
                        children: [
                          for (final col in widget.columns)
                            Expanded(
                              flex: col.flex,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppTokens.space4,
                                ),
                                child: Text(
                                  col.title,
                                  textAlign: col.align,
                                  style: headerStyle,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    Divider(
                      height: 1,
                      thickness: 1,
                      color: theme.colorScheme.border,
                    ),
                    for (int i = 0; i < widget.rows.length; i++) ...[
                      if (i > 0)
                        Divider(
                          height: 1,
                          thickness: 1,
                          color: theme.colorScheme.border,
                        ),
                      widget.rows[i],
                    ],
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Clickable, keyboard-focusable, hover-highlighted table row for Borrowers & Lenders.
class _ClickableTableRow extends StatelessWidget {
  final Key? rowKey;
  final VoidCallback onTap;
  final List<_TableColumn> columns;
  final List<Widget> cells;

  const _ClickableTableRow({
    this.rowKey,
    required this.onTap,
    required this.columns,
    required this.cells,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Clickable(
      key: rowKey,
      mouseCursor: const WidgetStatePropertyAll(SystemMouseCursors.click),
      decoration: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.hovered) ||
            states.contains(WidgetState.focused)) {
          return BoxDecoration(
            color: theme.colorScheme.muted.withValues(alpha: 0.65),
          );
        }
        return const BoxDecoration(color: Colors.transparent);
      }),
      onPressed: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppTokens.space16,
          vertical: AppTokens.space12,
        ),
        child: Row(
          children: [
            for (int i = 0; i < columns.length; i++)
              Expanded(
                flex: columns[i].flex,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppTokens.space4,
                  ),
                  child: cells[i],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

Widget _wrapSubTabScroll(
  BuildContext context, {
  required ScrollController controller,
  required PageStorageKey<String> storageKey,
  required Widget child,
}) {
  return SingleChildScrollView(
    key: storageKey,
    controller: controller,
    padding: EdgeInsets.fromLTRB(
      AppTokens.space16,
      AppTokens.space16,
      AppTokens.space16,
      MediaQuery.paddingOf(context).bottom + AppTokens.space24,
    ),
    child: ContentFrame(
      child: child,
    ),
  );
}

// ============================================================================
// SUB-TAB 1: OVERVIEW (matches Dashboard exact figures & D22 label)
// ============================================================================

class ReportsOverviewTab extends StatelessWidget {
  final DashboardStats stats;
  final ScrollController scrollController;

  const ReportsOverviewTab({
    super.key,
    required this.stats,
    required this.scrollController,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isNeg = stats.netInterest.isNegative;
    final isPos = stats.netInterest > Money.zero;
    final netColor = isNeg
        ? AppTokens.semanticRed
        : (isPos ? AppTokens.semanticGreen : null);

    return _wrapSubTabScroll(
      context,
      controller: scrollController,
      storageKey: const PageStorageKey<String>('reports_tab_scroll_0'),
      child: ResponsiveCardGrid(
        children: [
          Card(
            key: const Key('reports_overview_borrowers_card'),
            filled: true,
            fillColor: theme.colorScheme.card,
            borderColor: theme.colorScheme.border,
            padding: const EdgeInsets.all(AppTokens.space16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const AppIconBadge(icon: AppIcons.borrowers),
                    const Gap(AppTokens.space12),
                    Expanded(
                      child: Text(
                        '${AppText.dashboardBorrowersTitle} (${AppText.dashboardBorrowersSubtitle})',
                        style: theme.typography.base.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const Gap(AppTokens.space12),
                Text('Active records: ${stats.activeBorrowerCount}'),
                const Gap(AppTokens.space4),
                Text(
                  'Principal lent: ${formatCurrency(stats.totalPrincipalLent)}',
                ),
                Text(
                  'Interest accrued: ${formatCurrency(stats.totalInterestAccruedBorrowers)}',
                ),
                const Gap(AppTokens.space4),
                Text(
                  'Total due: ${formatCurrency(stats.totalDueBorrowers)}',
                  style: theme.typography.small.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          Card(
            key: const Key('reports_overview_lenders_card'),
            filled: true,
            fillColor: theme.colorScheme.card,
            borderColor: theme.colorScheme.border,
            padding: const EdgeInsets.all(AppTokens.space16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const AppIconBadge(
                      icon: AppIcons.lenders,
                      backgroundColor: AppTokens.accentGoldLight,
                      foregroundColor: AppTokens.accentGold,
                    ),
                    const Gap(AppTokens.space12),
                    Expanded(
                      child: Text(
                        '${AppText.dashboardLendersTitle} (${AppText.dashboardLendersSubtitle})',
                        style: theme.typography.base.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const Gap(AppTokens.space12),
                Text('Active records: ${stats.activeLenderCount}'),
                const Gap(AppTokens.space4),
                Text(
                  'Principal borrowed: ${formatCurrency(stats.totalPrincipalBorrowed)}',
                ),
                Text(
                  'Interest payable: ${formatCurrency(stats.totalInterestPayableLenders)}',
                ),
                const Gap(AppTokens.space4),
                Text(
                  'Total due to lenders: ${formatCurrency(stats.totalDueLenders)}',
                  style: theme.typography.small.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          Card(
            key: const Key('reports_overview_net_interest_card'),
            filled: true,
            fillColor: theme.colorScheme.card,
            borderColor: theme.colorScheme.border,
            padding: const EdgeInsets.all(AppTokens.space16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    AppIconBadge(
                      icon: isNeg ? AppIcons.trendingDown : AppIcons.trendingUp,
                      backgroundColor: isNeg
                          ? AppTokens.semanticRedContainer
                          : (isPos
                              ? AppTokens.semanticGreenContainer
                              : AppTokens.primaryTint),
                      foregroundColor: netColor,
                    ),
                    const Gap(AppTokens.space12),
                    Expanded(
                      child: Text(
                        AppText.dashboardNetInterestLabel,
                        style: theme.typography.base.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const Gap(AppTokens.space12),
                Text(
                  formatCurrency(stats.netInterest),
                  key: const Key('reports_overview_net_interest_value'),
                  style: theme.typography.x2Large.copyWith(
                    fontWeight: FontWeight.bold,
                    color: netColor,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// SUB-TAB 2: MONTHLY (cash-basis, all statuses, negative red with minus)
// ============================================================================

class ReportsMonthlyTab extends StatelessWidget {
  final List<MonthlyEarning> earnings;
  final ScrollController scrollController;

  const ReportsMonthlyTab({
    super.key,
    required this.earnings,
    required this.scrollController,
  });

  static const _columns = <_TableColumn>[
    _TableColumn(title: 'Month', flex: 2),
    _TableColumn(
      title: AppText.reportMonthlyInterestReceived,
      flex: 2,
      align: TextAlign.end,
    ),
    _TableColumn(
      title: AppText.reportMonthlyInterestPaid,
      flex: 2,
      align: TextAlign.end,
    ),
    _TableColumn(
      title: AppText.reportMonthlyNetInterestCash,
      flex: 2,
      align: TextAlign.end,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return _wrapSubTabScroll(
      context,
      controller: scrollController,
      storageKey: const PageStorageKey<String>('reports_tab_scroll_1'),
      child: earnings.isEmpty
          ? Card(
              filled: true,
              fillColor: theme.colorScheme.card,
              borderColor: theme.colorScheme.border,
              padding: const EdgeInsets.all(AppTokens.space24),
              child: const Center(child: Text(AppText.emptyReports)),
            )
          : _HorizontalReportTableCard(
              tableKey: const Key('reports_monthly_table'),
              minTableWidth: 640,
              columns: _columns,
              rows: [
                for (final item in earnings)
                  _buildMonthlyRow(context, item),
              ],
            ),
    );
  }

  Widget _buildMonthlyRow(BuildContext context, MonthlyEarning item) {
    final monthLabel = formatMonthYear(DateTime(item.year, item.month, 1));
    final isNeg = item.net.isNegative;
    final isPos = item.net > Money.zero;
    final netColor = isNeg
        ? AppTokens.semanticRed
        : (isPos ? AppTokens.semanticGreen : null);

    return Padding(
      key: ValueKey('monthly_row_${item.year}_${item.month}'),
      padding: const EdgeInsets.symmetric(
        horizontal: AppTokens.space16,
        vertical: AppTokens.space12,
      ),
      child: Row(
        children: [
          Expanded(
            flex: _columns[0].flex,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppTokens.space4),
              child: Text(
                monthLabel,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ),
          Expanded(
            flex: _columns[1].flex,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppTokens.space4),
              child: Text(
                formatCurrency(item.interestReceived),
                textAlign: TextAlign.end,
              ),
            ),
          ),
          Expanded(
            flex: _columns[2].flex,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppTokens.space4),
              child: Text(
                formatCurrency(item.interestPaid),
                textAlign: TextAlign.end,
              ),
            ),
          ),
          Expanded(
            flex: _columns[3].flex,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppTokens.space4),
              child: Text(
                formatCurrency(item.net),
                key: ValueKey('monthly_net_${item.year}_${item.month}'),
                textAlign: TextAlign.end,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: netColor,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// SUB-TAB 3: OVERDUE (merged rows with 1 badge per reason + missing-rates banner)
// ============================================================================

class ReportsOverdueTab extends StatelessWidget {
  final List<OverdueReportRow> rows;
  final List<String> missingRateCategories;
  final ScrollController scrollController;

  const ReportsOverdueTab({
    super.key,
    required this.rows,
    required this.missingRateCategories,
    required this.scrollController,
  });

  String _reasonLabel(OverdueReason reason) {
    switch (reason) {
      case OverdueReason.noActivity:
        return AppText.overdueBadgeNoActivity;
      case OverdueReason.collateralBreachedNow:
        return AppText.overdueBadgeCollateralBreached;
      case OverdueReason.collateralProjected2Months:
        return AppText.overdueBadgeCollateralProjected;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return _wrapSubTabScroll(
      context,
      controller: scrollController,
      storageKey: const PageStorageKey<String>('reports_tab_scroll_2'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (missingRateCategories.isNotEmpty) ...[
            Container(
              key: const Key('reports_overdue_missing_rates_banner'),
              padding: const EdgeInsets.symmetric(
                horizontal: AppTokens.space16,
                vertical: AppTokens.space12,
              ),
              decoration: BoxDecoration(
                color: AppTokens.semanticYellowContainer,
                border: Border.all(color: AppTokens.semanticYellow),
                borderRadius: BorderRadius.circular(AppTokens.radius12),
              ),
              child: Row(
                children: [
                  const Icon(
                    AppIcons.warning,
                    color: AppTokens.semanticYellow,
                    size: AppTokens.iconSizeSmall,
                  ),
                  const Gap(AppTokens.space12),
                  Expanded(
                    child: Text(
                      AppText.formatCollateralNotChecked(missingRateCategories),
                      style: theme.typography.small.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const Gap(AppTokens.space12),
          ],
          if (rows.isEmpty)
            Card(
              filled: true,
              fillColor: theme.colorScheme.card,
              borderColor: theme.colorScheme.border,
              padding: const EdgeInsets.all(AppTokens.space24),
              child: const Center(child: Text(AppText.emptyOverdue)),
            )
          else
            for (final row in rows) ...[
              Card(
                key: ValueKey('overdue_row_${row.record.id}'),
                filled: true,
                fillColor: theme.colorScheme.card,
                borderColor: theme.colorScheme.border,
                padding: EdgeInsets.zero,
                clipBehavior: Clip.antiAlias,
                child: Clickable(
                  mouseCursor:
                      const WidgetStatePropertyAll(SystemMouseCursors.click),
                  decoration: WidgetStateProperty.resolveWith((states) {
                    if (states.contains(WidgetState.hovered) ||
                        states.contains(WidgetState.focused)) {
                      return BoxDecoration(
                        color: theme.colorScheme.muted.withValues(alpha: 0.65),
                      );
                    }
                    return const BoxDecoration(color: Colors.transparent);
                  }),
                  onPressed: () =>
                      context.push(AppRoute.recordDetail(row.record.id).path),
                  child: Padding(
                    padding: const EdgeInsets.all(AppTokens.space16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: AppTokens.space8,
                          runSpacing: AppTokens.space4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              row.partyName.isNotEmpty
                                  ? '${row.partyName} (${row.partyDisplayId})'
                                  : row.partyDisplayId,
                              style: theme.typography.base.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            SecondaryBadge(
                              child: Text(
                                RecordLabels.forType(row.record.type).typeLabel,
                              ),
                            ),
                          ],
                        ),
                        const Gap(AppTokens.space4),
                        Wrap(
                          spacing: AppTokens.space12,
                          runSpacing: AppTokens.space4,
                          children: [
                            Text(row.record.transactionId),
                            Text(
                              '${RecordLabels.forType(row.record.type).totalDueLabel}: ${formatCurrency(row.totalDue)}',
                              style: const TextStyle(fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                        const Gap(AppTokens.space8),
                        Wrap(
                          spacing: AppTokens.space8,
                          runSpacing: AppTokens.space4,
                          children: [
                            for (final reason in row.reasons)
                              _OverdueReasonBadge(
                                label: _reasonLabel(reason),
                                isSevere:
                                    reason == OverdueReason.collateralBreachedNow,
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const Gap(AppTokens.space8),
            ],
        ],
      ),
    );
  }
}

class _OverdueReasonBadge extends StatelessWidget {
  final String label;
  final bool isSevere;

  const _OverdueReasonBadge({
    required this.label,
    required this.isSevere,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bg = isSevere
        ? AppTokens.semanticRedContainer
        : AppTokens.semanticYellowContainer;
    final fg = isSevere ? AppTokens.semanticRed : AppTokens.primaryNavy;
    final border = isSevere ? AppTokens.semanticRed : AppTokens.semanticYellow;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppTokens.space8,
        vertical: AppTokens.space4,
      ),
      decoration: BoxDecoration(
        color: bg,
        border: Border.all(color: border),
        borderRadius: BorderRadius.circular(AppTokens.radius8),
      ),
      child: Text(
        label,
        style: theme.typography.xSmall.copyWith(
          color: fg,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

// ============================================================================
// SUB-TAB 4: BORROWERS (5 §3.5 fields + "Export all Borrowers (PDF)")
// ============================================================================

class ReportsBorrowersTab extends StatelessWidget {
  final List<BorrowerReport> reports;
  final ScrollController scrollController;
  final VoidCallback? onExportAllPdf;

  const ReportsBorrowersTab({
    super.key,
    required this.reports,
    required this.scrollController,
    required this.onExportAllPdf,
  });

  static const _columns = <_TableColumn>[
    _TableColumn(title: 'Borrower', flex: 3),
    _TableColumn(title: 'Active records', flex: 2, align: TextAlign.end),
    _TableColumn(title: 'Principal lent', flex: 2, align: TextAlign.end),
    _TableColumn(title: 'Interest accrued', flex: 2, align: TextAlign.end),
    _TableColumn(title: 'Total due', flex: 2, align: TextAlign.end),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return _wrapSubTabScroll(
      context,
      controller: scrollController,
      storageKey: const PageStorageKey<String>('reports_tab_scroll_3'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (reports.isNotEmpty) ...[
            Wrap(
              spacing: AppTokens.space12,
              runSpacing: AppTokens.space8,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  '${AppText.tabBorrowers} (${reports.length})',
                  style: theme.typography.base.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                OutlineButton(
                  key: const Key('reports_export_all_borrowers_btn'),
                  size: ButtonSize.small,
                  onPressed: onExportAllPdf,
                  leading: const Icon(AppIcons.download, size: 16),
                  child: const Text(AppText.reportExportAllBorrowersPdf),
                ),
              ],
            ),
            const Gap(AppTokens.space12),
          ],
          if (reports.isEmpty)
            Card(
              filled: true,
              fillColor: theme.colorScheme.card,
              borderColor: theme.colorScheme.border,
              padding: const EdgeInsets.all(AppTokens.space24),
              child: const Center(child: Text(AppText.emptyBorrowers)),
            )
          else
            _HorizontalReportTableCard(
              tableKey: const Key('reports_borrowers_table'),
              minTableWidth: 760,
              columns: _columns,
              rows: [
                for (final r in reports)
                  _ClickableTableRow(
                    rowKey: ValueKey('borrower_report_row_${r.borrowerId}'),
                    onTap: () => context.push(
                      AppRoute.borrowerDetail(r.borrowerId).path,
                    ),
                    columns: _columns,
                    cells: [
                      Text(
                        r.name.isNotEmpty
                            ? '${r.name} (${r.displayId})'
                            : r.displayId,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      Text(
                        '${r.activeRecordCount}',
                        textAlign: TextAlign.end,
                      ),
                      Text(
                        formatCurrency(r.totalPrincipalLent),
                        textAlign: TextAlign.end,
                      ),
                      Text(
                        formatCurrency(r.totalInterestAccrued),
                        textAlign: TextAlign.end,
                      ),
                      Text(
                        formatCurrency(r.totalDue),
                        textAlign: TextAlign.end,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

// ============================================================================
// SUB-TAB 5: LENDERS (5 §3.5 fields + Lender Type [R66-13] + Export all)
// ============================================================================

class ReportsLendersTab extends StatelessWidget {
  final List<LenderReportRow> rows;
  final ScrollController scrollController;
  final VoidCallback? onExportAllPdf;

  const ReportsLendersTab({
    super.key,
    required this.rows,
    required this.scrollController,
    required this.onExportAllPdf,
  });

  static const _columns = <_TableColumn>[
    _TableColumn(title: 'Lender', flex: 3),
    _TableColumn(title: 'Type', flex: 2),
    _TableColumn(title: 'Active records', flex: 2, align: TextAlign.end),
    _TableColumn(title: 'Principal borrowed', flex: 2, align: TextAlign.end),
    _TableColumn(title: 'Interest payable', flex: 2, align: TextAlign.end),
    _TableColumn(title: 'Total due to lender', flex: 2, align: TextAlign.end),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return _wrapSubTabScroll(
      context,
      controller: scrollController,
      storageKey: const PageStorageKey<String>('reports_tab_scroll_4'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (rows.isNotEmpty) ...[
            Wrap(
              spacing: AppTokens.space12,
              runSpacing: AppTokens.space8,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  '${AppText.tabLenders} (${rows.length})',
                  style: theme.typography.base.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                OutlineButton(
                  key: const Key('reports_export_all_lenders_btn'),
                  size: ButtonSize.small,
                  onPressed: onExportAllPdf,
                  leading: const Icon(AppIcons.download, size: 16),
                  child: const Text(AppText.reportExportAllLendersPdf),
                ),
              ],
            ),
            const Gap(AppTokens.space12),
          ],
          if (rows.isEmpty)
            Card(
              filled: true,
              fillColor: theme.colorScheme.card,
              borderColor: theme.colorScheme.border,
              padding: const EdgeInsets.all(AppTokens.space24),
              child: const Center(child: Text(AppText.emptyLenders)),
            )
          else
            _HorizontalReportTableCard(
              tableKey: const Key('reports_lenders_table'),
              minTableWidth: 920,
              columns: _columns,
              rows: [
                for (final row in rows)
                  _ClickableTableRow(
                    rowKey: ValueKey('lender_report_row_${row.report.lenderId}'),
                    onTap: () => context.push(
                      AppRoute.lenderDetail(row.report.lenderId).path,
                    ),
                    columns: _columns,
                    cells: [
                      Text(
                        row.report.name.isNotEmpty
                            ? '${row.report.name} (${row.report.displayId})'
                            : row.report.displayId,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      Text(
                        row.lenderType == LenderType.institution
                            ? AppText.lenderTypeInstitution
                            : AppText.lenderTypeIndividual,
                      ),
                      Text(
                        '${row.report.activeRecordCount}',
                        textAlign: TextAlign.end,
                      ),
                      Text(
                        formatCurrency(row.report.totalPrincipalBorrowed),
                        textAlign: TextAlign.end,
                      ),
                      Text(
                        formatCurrency(row.report.totalInterestPayable),
                        textAlign: TextAlign.end,
                      ),
                      Text(
                        formatCurrency(row.report.totalDueToLender),
                        textAlign: TextAlign.end,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
              ],
            ),
        ],
      ),
    );
  }
}
