import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../../core/domain/dashboard_stats.dart';
import '../../../core/domain/enums.dart';
import '../../../core/domain/overdue.dart';
import '../../../core/domain/reports.dart';
import '../../../core/engine/ledger_engine.dart';
import '../../../core/format/format.dart';
import '../../../core/navigation/app_route.dart';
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
    final colors = theme.colorScheme;
    final headerBg = colors.surfaceContainer;
    final headerStyle = theme.textTheme.labelMedium?.copyWith(
      fontWeight: FontWeight.w700,
      color: colors.onSurfaceVariant,
    );

    return AppCard(
      key: widget.tableKey,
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
                      color: colors.outlineVariant,
                    ),
                    for (int i = 0; i < widget.rows.length; i++) ...[
                      if (i > 0)
                        Divider(
                          height: 1,
                          thickness: 1,
                          color: colors.outlineVariant,
                        ),
                      ColoredBox(
                        color: i.isOdd
                            ? colors.surfaceContainerLow.withValues(alpha: 0.45)
                            : Colors.transparent,
                        child: widget.rows[i],
                      ),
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
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: rowKey,
        hoverColor: colors.surfaceContainer.withValues(alpha: 0.65),
        focusColor: colors.surfaceContainer.withValues(alpha: 0.55),
        onTap: onTap,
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
    final colors = theme.colorScheme;
    final semantic = context.appColors;
    final isNeg = stats.netInterest.isNegative;
    final isPos = stats.netInterest > Money.zero;
    final netColor = isNeg
        ? semantic.red
        : (isPos ? semantic.green : colors.onSurface);

    return _wrapSubTabScroll(
      context,
      controller: scrollController,
      storageKey: const PageStorageKey<String>('reports_tab_scroll_0'),
      child: ResponsiveCardGrid(
        children: [
          AppCard(
            key: const Key('reports_overview_borrowers_card'),
            padding: const EdgeInsets.all(AppTokens.space16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const AppIconBadge(icon: AppIcons.borrowers),
                    const Gap(AppTokens.space12),
                    Expanded(
                      child: Text(
                        '${AppText.dashboardBorrowersTitle} (${AppText.dashboardBorrowersSubtitle})',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const Gap(AppTokens.space12),
                Wrap(
                  spacing: AppTokens.space8,
                  runSpacing: AppTokens.space6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      formatCurrency(stats.totalDueBorrowers),
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: colors.primary,
                        fontFeatures: AppTokens.tabularFigures,
                      ),
                    ),
                    AppBadge.secondary(
                      child:
                          Text('Active records: ${stats.activeBorrowerCount}'),
                    ),
                  ],
                ),
                const Gap(AppTokens.space12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(AppTokens.space12),
                  decoration: BoxDecoration(
                    color: colors.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(AppTokens.radius12),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: AppMetricCell(
                          label: 'Principal lent',
                          value: formatCurrency(stats.totalPrincipalLent),
                        ),
                      ),
                      const Gap(AppTokens.space12),
                      Expanded(
                        child: AppMetricCell(
                          label: 'Interest accrued',
                          value: formatCurrency(
                            stats.totalInterestAccruedBorrowers,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          AppCard(
            key: const Key('reports_overview_lenders_card'),
            padding: const EdgeInsets.all(AppTokens.space16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    AppIconBadge(
                      icon: AppIcons.lenders,
                      backgroundColor: semantic.amberContainer,
                      foregroundColor: semantic.amber,
                    ),
                    const Gap(AppTokens.space12),
                    Expanded(
                      child: Text(
                        '${AppText.dashboardLendersTitle} (${AppText.dashboardLendersSubtitle})',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const Gap(AppTokens.space12),
                Wrap(
                  spacing: AppTokens.space8,
                  runSpacing: AppTokens.space6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      formatCurrency(stats.totalDueLenders),
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: semantic.amber,
                        fontFeatures: AppTokens.tabularFigures,
                      ),
                    ),
                    AppBadge.secondary(
                      child: Text('Active records: ${stats.activeLenderCount}'),
                    ),
                  ],
                ),
                const Gap(AppTokens.space12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(AppTokens.space12),
                  decoration: BoxDecoration(
                    color: colors.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(AppTokens.radius12),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: AppMetricCell(
                          label: 'Principal borrowed',
                          value: formatCurrency(stats.totalPrincipalBorrowed),
                        ),
                      ),
                      const Gap(AppTokens.space12),
                      Expanded(
                        child: AppMetricCell(
                          label: 'Interest payable',
                          value: formatCurrency(
                            stats.totalInterestPayableLenders,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          AppCard(
            key: const Key('reports_overview_net_interest_card'),
            padding: const EdgeInsets.all(AppTokens.space16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    AppIconBadge(
                      icon: isNeg ? AppIcons.trendingDown : AppIcons.trendingUp,
                      backgroundColor: isNeg
                          ? semantic.redContainer
                          : (isPos
                              ? semantic.greenContainer
                              : colors.primaryContainer),
                      foregroundColor: netColor,
                    ),
                    const Gap(AppTokens.space12),
                    Expanded(
                      child: Text(
                        AppText.dashboardNetInterestLabel,
                        style: theme.textTheme.titleSmall,
                      ),
                    ),
                  ],
                ),
                const Gap(AppTokens.space12),
                Text(
                  formatCurrency(stats.netInterest),
                  key: const Key('reports_overview_net_interest_value'),
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: isNeg
                        ? semantic.red
                        : (isPos ? semantic.green : null),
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
    return _wrapSubTabScroll(
      context,
      controller: scrollController,
      storageKey: const PageStorageKey<String>('reports_tab_scroll_1'),
      child: earnings.isEmpty
          ? const AppCard(
              padding: EdgeInsets.all(AppTokens.space24),
              child: AppEmptyState(
                icon: AppIcons.reports,
                title: AppText.emptyReports,
              ),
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
    final semantic = context.appColors;
    final monthLabel = formatMonthYear(DateTime(item.year, item.month, 1));
    final isNeg = item.net.isNegative;
    final isPos = item.net > Money.zero;
    final netColor = isNeg
        ? semantic.red
        : (isPos ? semantic.green : null);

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
    final semantic = context.appColors;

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
                color: semantic.amberContainer,
                borderRadius: BorderRadius.circular(AppTokens.radius12),
              ),
              child: Row(
                children: [
                  Icon(
                    AppIcons.warning,
                    color: semantic.amber,
                    size: AppTokens.iconSizeSmall,
                  ),
                  const Gap(AppTokens.space12),
                  Expanded(
                    child: Text(
                      AppText.formatCollateralNotChecked(missingRateCategories),
                      style: theme.textTheme.bodyMedium?.copyWith(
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
            const AppCard(
              padding: EdgeInsets.all(AppTokens.space24),
              child: AppEmptyState(
                icon: AppIcons.check,
                title: AppText.emptyOverdue,
              ),
            )
          else
            for (final row in rows) ...[
              AppCard(
                key: ValueKey('overdue_row_${row.record.id}'),
                padding: EdgeInsets.zero,
                onTap: () => context.push(
                  AppRoute.recordDetail(row.record.id).path,
                ),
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
                            style: theme.textTheme.titleSmall,
                          ),
                          AppBadge.secondary(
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
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                            ),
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
                              isSevere: reason ==
                                  OverdueReason.collateralBreachedNow,
                            ),
                        ],
                      ),
                    ],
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
    final semantic = context.appColors;
    final bg = isSevere ? semantic.redContainer : semantic.amberContainer;
    final fg = isSevere ? semantic.red : semantic.amber;

    return AppBadge(
      backgroundColor: bg,
      foregroundColor: fg,
      child: Text(label),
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
                  style: theme.textTheme.titleMedium,
                ),
                AppButton.tonal(
                  key: const Key('reports_export_all_borrowers_btn'),
                  size: AppButtonSize.sm,
                  onPressed: onExportAllPdf,
                  leading: const Icon(AppIcons.download, size: 16),
                  child: const Text(
                    AppText.reportExportAllBorrowersPdf,
                    softWrap: true,
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
            ),
            const Gap(AppTokens.space12),
          ],
          if (reports.isEmpty)
            const AppCard(
              padding: EdgeInsets.all(AppTokens.space24),
              child: AppEmptyState(
                icon: AppIcons.borrowers,
                title: AppText.emptyBorrowers,
              ),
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
                  style: theme.textTheme.titleMedium,
                ),
                AppButton.tonal(
                  key: const Key('reports_export_all_lenders_btn'),
                  size: AppButtonSize.sm,
                  onPressed: onExportAllPdf,
                  leading: const Icon(AppIcons.download, size: 16),
                  child: const Text(
                    AppText.reportExportAllLendersPdf,
                    softWrap: true,
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
            ),
            const Gap(AppTokens.space12),
          ],
          if (rows.isEmpty)
            const AppCard(
              padding: EdgeInsets.all(AppTokens.space24),
              child: AppEmptyState(
                icon: AppIcons.lenders,
                title: AppText.emptyLenders,
              ),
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
