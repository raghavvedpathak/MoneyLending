import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/domain/dashboard_stats.dart';
import '../../../core/domain/enums.dart';
import '../../../core/domain/money.dart';
import '../../../core/domain/overdue.dart';
import '../../../core/domain/reports.dart';
import '../../../core/format/format.dart';
import '../../../core/navigation/app_route.dart';
import '../../../core/ui/app_text.dart';
import '../../../core/ui/app_ui.dart';
import '../providers/reports_provider.dart';

class _TableColumn {
  const _TableColumn({
    required this.title,
    this.flex = 1,
    this.align = TextAlign.start,
  });

  final String title;
  final int flex;
  final TextAlign align;
}

class _HorizontalReportTableCard extends StatefulWidget {
  const _HorizontalReportTableCard({
    this.tableKey,
    required this.minTableWidth,
    required this.columns,
    required this.rows,
  });

  final Key? tableKey;
  final double minTableWidth;
  final List<_TableColumn> columns;
  final List<Widget> rows;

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
      color: colors.onSurfaceVariant,
    );

    return AppGlassCard(
      key: widget.tableKey,
      padding: EdgeInsets.zero,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isHorizontallyScrollable =
              widget.minTableWidth > constraints.maxWidth;
          final tableWidth = math.max(constraints.maxWidth, widget.minTableWidth);
          return MediaQuery.removePadding(
            context: context,
            removeTop: true,
            removeBottom: true,
            child: Scrollbar(
              controller: _horizontalController,
              thumbVisibility: isHorizontallyScrollable,
              scrollbarOrientation: ScrollbarOrientation.bottom,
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
                        height: AppTokens.elevation1,
                        thickness: AppTokens.elevation1,
                        color: colors.outlineVariant,
                      ),
                      for (var i = 0; i < widget.rows.length; i++) ...[
                        if (i > 0)
                          Divider(
                            height: AppTokens.elevation1,
                            thickness: AppTokens.elevation1,
                            color: colors.outlineVariant,
                          ),
                        if (i.isOdd)
                          ColoredBox(
                            color: colors.surfaceContainerLow
                                .withValues(alpha: 0.45),
                            child: widget.rows[i],
                          )
                        else
                          widget.rows[i],
                      ],
                      if (isHorizontallyScrollable && widget.rows.isNotEmpty)
                        const Gap(AppTokens.space12),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _ClickableTableRow extends StatelessWidget {
  const _ClickableTableRow({
    this.rowKey,
    this.onTap,
    required this.columns,
    required this.cells,
  });

  final Key? rowKey;
  final VoidCallback? onTap;
  final List<_TableColumn> columns;
  final List<Widget> cells;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final content = Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppTokens.space16,
        vertical: AppTokens.space12,
      ),
      child: Row(
        children: [
          for (var i = 0; i < columns.length; i++)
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
    );

    if (onTap == null) {
      return KeyedSubtree(key: rowKey, child: content);
    }

    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        key: rowKey,
        hoverColor: colors.surfaceContainer.withValues(alpha: 0.65),
        focusColor: colors.surfaceContainer.withValues(alpha: 0.55),
        onTap: onTap,
        child: content,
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
    child: ContentFrame(child: child),
  );
}

Color? _signedMoneyColor(Money value, AppSemanticColors semantic) {
  if (value.isNegative) return semantic.red;
  if (value.isPositive) return semantic.green;
  return null;
}

// ============================================================================
// SUB-TAB 1: OVERVIEW (matches Dashboard exact figures & D22 label)
// ============================================================================

class ReportsOverviewTab extends StatelessWidget {
  const ReportsOverviewTab({
    super.key,
    required this.stats,
    required this.scrollController,
  });

  final DashboardStats stats;
  final ScrollController scrollController;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final semantic = context.appColors;
    final isNeg = stats.netInterest.isNegative;
    final isPos = stats.netInterest.isPositive;
    final netColor =
        isNeg ? semantic.red : (isPos ? semantic.green : colors.onSurface);

    return _wrapSubTabScroll(
      context,
      controller: scrollController,
      storageKey: const PageStorageKey<String>('reports_tab_scroll_0'),
      child: ResponsiveCardGrid(
        children: [
          AppGlassCard(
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
                        AppText.formatOverviewCardTitle(
                          AppText.dashboardBorrowersTitle,
                          AppText.dashboardBorrowersSubtitle,
                        ),
                        style: theme.textTheme.titleSmall,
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
                        color: colors.primary,
                        fontFeatures: AppTokens.tabularFigures,
                      ),
                    ),
                    AppBadge.secondary(
                      child: Text(
                        AppText.formatActiveRecordsPair(
                          AppText.pdfFooterActiveRecordsLabel,
                          stats.activeBorrowerCount,
                        ),
                      ),
                    ),
                  ],
                ),
                const Gap(AppTokens.space12),
                AppKpiGrid(
                  items: [
                    AppKpiTileData(
                      label: AppText.dashboardPrincipalLentLabel,
                      value: formatCurrency(stats.totalPrincipalLent),
                    ),
                    AppKpiTileData(
                      label: AppText.dashboardInterestAccruedLabel,
                      value: formatCurrency(
                        stats.totalInterestAccruedBorrowers,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          AppGlassCard(
            key: const Key('reports_overview_lenders_card'),
            padding: const EdgeInsets.all(AppTokens.space16),
            borderColor: semantic.amber.withValues(alpha: 0.30),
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
                        AppText.formatOverviewCardTitle(
                          AppText.dashboardLendersTitle,
                          AppText.dashboardLendersSubtitle,
                        ),
                        style: theme.textTheme.titleSmall,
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
                        color: semantic.amber,
                        fontFeatures: AppTokens.tabularFigures,
                      ),
                    ),
                    AppBadge.secondary(
                      child: Text(
                        AppText.formatActiveRecordsPair(
                          AppText.pdfFooterActiveRecordsLabel,
                          stats.activeLenderCount,
                        ),
                      ),
                    ),
                  ],
                ),
                const Gap(AppTokens.space12),
                AppKpiGrid(
                  items: [
                    AppKpiTileData(
                      label: AppText.dashboardPrincipalBorrowedLabel,
                      value: formatCurrency(stats.totalPrincipalBorrowed),
                    ),
                    AppKpiTileData(
                      label: AppText.dashboardInterestPayableLabel,
                      value: formatCurrency(stats.totalInterestPayableLenders),
                    ),
                  ],
                ),
              ],
            ),
          ),
          AppGlassCard(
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
                    color: _signedMoneyColor(stats.netInterest, semantic),
                    fontFeatures: AppTokens.tabularFigures,
                  ),
                ),
                const Gap(AppTokens.space12),
                AppKpiGrid(
                  items: [
                    AppKpiTileData(
                      label: AppText.dashboardEarnedBorrowersLabel,
                      value: formatCurrency(
                        stats.totalInterestAccruedBorrowers,
                      ),
                      valueColor: semantic.green,
                    ),
                    AppKpiTileData(
                      label: AppText.dashboardOwedLendersLabel,
                      value: formatCurrency(stats.totalInterestPayableLenders),
                      valueColor: semantic.amber,
                    ),
                  ],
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
// SUB-TAB 2: PROFIT (D74, §3.4 — all records active and settled)
// ============================================================================

class ReportsProfitTab extends ConsumerWidget {
  const ReportsProfitTab({
    super.key,
    required this.scrollController,
  });

  final ScrollController scrollController;

  static const _columns = <_TableColumn>[
    _TableColumn(title: AppText.reportColDeal, flex: 3),
    _TableColumn(
      title: AppText.profitColInterestEarned,
      flex: 2,
      align: TextAlign.end,
    ),
    _TableColumn(
      title: AppText.profitColInterestCost,
      flex: 2,
      align: TextAlign.end,
    ),
    _TableColumn(
      title: AppText.profitWrittenOffLabel,
      flex: 2,
      align: TextAlign.end,
    ),
    _TableColumn(
      title: AppText.profitAccruedLabel,
      flex: 2,
      align: TextAlign.end,
    ),
    _TableColumn(
      title: AppText.profitCashLabel,
      flex: 2,
      align: TextAlign.end,
    ),
    _TableColumn(
      title: AppText.reportColStatus,
      flex: 1,
      align: TextAlign.end,
    ),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uiState = ref.watch(profitReportViewProvider);
    final theme = Theme.of(context);
    final semantic = context.appColors;

    return switch (uiState) {
      UiLoading<ProfitReportViewData>() => const Center(
          child: CircularProgressIndicator(),
        ),
      UiError<ProfitReportViewData>(:final message) => Center(
          child: Padding(
            padding: const EdgeInsets.all(AppTokens.space24),
            child: Text(message, textAlign: TextAlign.center),
          ),
        ),
      UiSuccess<ProfitReportViewData>(:final data) => _wrapSubTabScroll(
          context,
          controller: scrollController,
          storageKey: const PageStorageKey<String>('reports_tab_scroll_1'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                AppText.profitReportHeader,
                style: theme.textTheme.titleSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const Gap(AppTokens.space12),
              AppGlassCard(
                key: const Key('reports_profit_total_card'),
                padding: const EdgeInsets.all(AppTokens.space16),
                child: AppKpiGrid(
                  items: [
                    AppKpiTileData(
                      tileKey: const Key('profit_total_accrued'),
                      label: AppText.profitAccruedLabel,
                      value: formatCurrency(
                        data.report.grandTotals.accruedProfit,
                      ),
                      valueColor: _signedMoneyColor(
                        data.report.grandTotals.accruedProfit,
                        semantic,
                      ),
                    ),
                    AppKpiTileData(
                      tileKey: const Key('profit_total_cash'),
                      label: AppText.profitCashLabel,
                      value: formatCurrency(data.report.grandTotals.cashProfit),
                      valueColor: _signedMoneyColor(
                        data.report.grandTotals.cashProfit,
                        semantic,
                      ),
                    ),
                    AppKpiTileData(
                      tileKey: const Key('profit_total_written_off'),
                      label: AppText.profitWrittenOffLabel,
                      value: formatCurrency(data.report.grandTotals.writtenOff),
                      valueColor: data.report.grandTotals.writtenOff.isPositive
                          ? semantic.red
                          : null,
                    ),
                  ],
                ),
              ),
              const Gap(AppTokens.space16),
              _buildSection(
                context,
                sectionKey: const Key('reports_profit_section_own'),
                title: AppText.profitSectionOwnMoney,
                rows: data.ownMoneyRows,
                totals: data.report.ownMoneyTotals,
              ),
              const Gap(AppTokens.space16),
              _buildSection(
                context,
                sectionKey: const Key('reports_profit_section_linked'),
                title: AppText.profitSectionLinked,
                rows: data.linkedRows,
                totals: data.report.linkedTotals,
              ),
              const Gap(AppTokens.space16),
              _buildSection(
                context,
                sectionKey: const Key('reports_profit_section_unlinked'),
                title: AppText.profitSectionUnlinked,
                rows: data.unlinkedRows,
                totals: data.report.unlinkedTotals,
              ),
            ],
          ),
        ),
    };
  }

  Widget _buildSection(
    BuildContext context, {
    required Key sectionKey,
    required String title,
    required List<ProfitDealViewRow> rows,
    required ProfitTotals totals,
  }) {
    final theme = Theme.of(context);
    final semantic = context.appColors;
    final tabularBody = theme.textTheme.bodyMedium?.copyWith(
      fontFeatures: AppTokens.tabularFigures,
    );
    final tabularLabel = theme.textTheme.labelLarge?.copyWith(
      fontFeatures: AppTokens.tabularFigures,
    );
    const tableMinWidth =
        LayoutBreakpoints.maxDialogWidth + AppTokens.space48 * 4;

    return Column(
      key: sectionKey,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppSectionHeader(
          title: AppText.formatPartyHeadingCount(title, rows.length),
        ),
        if (rows.isEmpty)
          AppGlassCard(
            padding: const EdgeInsets.all(AppTokens.space16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppText.profitSectionEmptyNote,
                  style: theme.textTheme.bodySmall,
                ),
                const Gap(AppTokens.space8),
                AppKpiGrid(
                  items: [
                    AppKpiTileData(
                      label: AppText.profitAccruedLabel,
                      value: formatCurrency(totals.accruedProfit),
                    ),
                    AppKpiTileData(
                      label: AppText.profitCashLabel,
                      value: formatCurrency(totals.cashProfit),
                    ),
                  ],
                ),
              ],
            ),
          )
        else if (windowClassOf(context).isCompact) ...[
          for (final row in rows) ...[
            RepaintBoundary(
              child: AppGlassCard(
                key: ValueKey('profit_deal_row_${row.deal.primaryRecord.id}'),
              padding: const EdgeInsets.all(AppTokens.space16),
              onTap: () => context.push(
                AppRoute.recordDetail(row.deal.primaryRecord.id).path,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              AppText.formatPartyAndTransactionId(
                                row.deal.primaryRecord.transactionId,
                                row.primaryPartyName,
                              ),
                              style: theme.textTheme.titleSmall,
                            ),
                            if (row.linkedLenderNames.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(
                                  top: AppTokens.space2,
                                ),
                                child: Text(
                                  AppText.formatProfitLinkedLenders(
                                    row.linkedLenderNames,
                                  ),
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const Gap(AppTokens.space8),
                      AppBadge.secondary(
                        child: Text(
                          row.deal.isFinal
                              ? AppText.profitStatusFinal
                              : AppText.profitStatusInterim,
                        ),
                      ),
                    ],
                  ),
                  const Gap(AppTokens.space12),
                  AppKpiGrid(
                    items: [
                      AppKpiTileData(
                        label: AppText.profitAccruedLabel,
                        value: formatCurrency(row.deal.accruedProfit),
                        valueColor: _signedMoneyColor(
                          row.deal.accruedProfit,
                          semantic,
                        ),
                      ),
                      AppKpiTileData(
                        label: AppText.profitCashLabel,
                        value: formatCurrency(row.deal.cashProfit),
                        valueColor: _signedMoneyColor(
                          row.deal.cashProfit,
                          semantic,
                        ),
                      ),
                      AppKpiTileData(
                        label: AppText.profitColInterestEarned,
                        value: formatCurrency(row.deal.interestEarned),
                      ),
                      AppKpiTileData(
                        label: AppText.profitColInterestCost,
                        value: formatCurrency(row.deal.interestCost),
                      ),
                      if (row.deal.writtenOff.isPositive)
                        AppKpiTileData(
                          label: AppText.profitWrittenOffLabel,
                          value: formatCurrency(row.deal.writtenOff),
                          valueColor: semantic.red,
                        ),
                    ],
                  ),
                ],
              ),
            ),
            ),
            const Gap(AppTokens.space8),
          ],
          AppGlassCard(
            tonal: true,
            padding: const EdgeInsets.all(AppTokens.space16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  AppText.profitSubtotalLabel,
                  style: theme.textTheme.titleSmall,
                ),
                const Gap(AppTokens.space8),
                AppKpiGrid(
                  items: [
                    AppKpiTileData(
                      label: AppText.profitAccruedLabel,
                      value: formatCurrency(totals.accruedProfit),
                      valueColor: _signedMoneyColor(
                        totals.accruedProfit,
                        semantic,
                      ),
                    ),
                    AppKpiTileData(
                      label: AppText.profitCashLabel,
                      value: formatCurrency(totals.cashProfit),
                      valueColor: _signedMoneyColor(
                        totals.cashProfit,
                        semantic,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ] else
          _HorizontalReportTableCard(
            minTableWidth: tableMinWidth,
            columns: _columns,
            rows: [
              for (final row in rows)
                _ClickableTableRow(
                  rowKey: ValueKey('profit_deal_row_${row.deal.primaryRecord.id}'),
                  onTap: () => context.push(
                    AppRoute.recordDetail(row.deal.primaryRecord.id).path,
                  ),
                  columns: _columns,
                  cells: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          AppText.formatPartyAndTransactionId(
                            row.deal.primaryRecord.transactionId,
                            row.primaryPartyName,
                          ),
                          style: theme.textTheme.titleSmall,
                        ),
                        if (row.linkedLenderNames.isNotEmpty)
                          Text(
                            AppText.formatProfitLinkedLenders(
                              row.linkedLenderNames,
                            ),
                            style: theme.textTheme.bodySmall,
                          ),
                      ],
                    ),
                    Text(
                      formatCurrency(row.deal.interestEarned),
                      textAlign: TextAlign.end,
                      style: tabularBody,
                    ),
                    Text(
                      formatCurrency(row.deal.interestCost),
                      textAlign: TextAlign.end,
                      style: tabularBody,
                    ),
                    Text(
                      formatCurrency(row.deal.writtenOff),
                      textAlign: TextAlign.end,
                      style: tabularBody?.copyWith(
                        color: row.deal.writtenOff.isPositive
                            ? semantic.red
                            : null,
                      ),
                    ),
                    Text(
                      formatCurrency(row.deal.accruedProfit),
                      textAlign: TextAlign.end,
                      style: tabularLabel?.copyWith(
                        color: _signedMoneyColor(
                          row.deal.accruedProfit,
                          semantic,
                        ),
                      ),
                    ),
                    Text(
                      formatCurrency(row.deal.cashProfit),
                      textAlign: TextAlign.end,
                      style: tabularLabel?.copyWith(
                        color: _signedMoneyColor(row.deal.cashProfit, semantic),
                      ),
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: AppBadge.secondary(
                        child: Text(
                          row.deal.isFinal
                              ? AppText.profitStatusFinal
                              : AppText.profitStatusInterim,
                        ),
                      ),
                    ),
                  ],
                ),
              _ClickableTableRow(
                columns: _columns,
                cells: [
                  Text(
                    AppText.profitSubtotalLabel,
                    style: theme.textTheme.labelLarge,
                  ),
                  Text(
                    formatCurrency(totals.interestEarned),
                    textAlign: TextAlign.end,
                    style: tabularLabel,
                  ),
                  Text(
                    formatCurrency(totals.interestCost),
                    textAlign: TextAlign.end,
                    style: tabularLabel,
                  ),
                  Text(
                    formatCurrency(totals.writtenOff),
                    textAlign: TextAlign.end,
                    style: tabularLabel?.copyWith(
                      color: totals.writtenOff.isPositive ? semantic.red : null,
                    ),
                  ),
                  Text(
                    formatCurrency(totals.accruedProfit),
                    textAlign: TextAlign.end,
                    style: tabularLabel?.copyWith(
                      color: _signedMoneyColor(totals.accruedProfit, semantic),
                    ),
                  ),
                  Text(
                    formatCurrency(totals.cashProfit),
                    textAlign: TextAlign.end,
                    style: tabularLabel?.copyWith(
                      color: _signedMoneyColor(totals.cashProfit, semantic),
                    ),
                  ),
                  const SizedBox.shrink(),
                ],
              ),
            ],
          ),
      ],
    );
  }
}

// ============================================================================
// SUB-TAB 3: MONTHLY (D103 / D104 Live Accrual P&L + Cash Memo + 12-Month Strip)
// ============================================================================

class ReportsMonthlyTab extends ConsumerWidget {
  const ReportsMonthlyTab({
    super.key,
    required this.scrollController,
  });

  final ScrollController scrollController;

  static const _stripColumns = <_TableColumn>[
    _TableColumn(title: AppText.reportColMonth, flex: 2),
    _TableColumn(
      title: AppText.profitColInterestEarned,
      flex: 2,
      align: TextAlign.end,
    ),
    _TableColumn(
      title: AppText.profitColInterestCost,
      flex: 2,
      align: TextAlign.end,
    ),
    _TableColumn(
      title: AppText.profitWrittenOffLabel,
      flex: 2,
      align: TextAlign.end,
    ),
    _TableColumn(
      title: AppText.profitAccruedLabel,
      flex: 2,
      align: TextAlign.end,
    ),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = ref.watch(monthlyProfitSelectionProvider);
    final selNotifier = ref.read(monthlyProfitSelectionProvider.notifier);
    final reportAsync = ref.watch(monthlyProfitReportProvider);
    final theme = Theme.of(context);
    final semantic = context.appColors;
    final tabularBody = theme.textTheme.bodyMedium?.copyWith(
      fontFeatures: AppTokens.tabularFigures,
    );
    final tabularLabel = theme.textTheme.labelLarge?.copyWith(
      fontFeatures: AppTokens.tabularFigures,
    );

    return reportAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (err, _) => Center(
        child: Padding(
          padding: const EdgeInsets.all(AppTokens.space24),
          child: Text(err.toString(), textAlign: TextAlign.center),
        ),
      ),
      data: (report) {
        final m = report.selectedMonth;
        final cash = report.cashMemo;
        final canGoNext = !m.isPartialMonth;

        return _wrapSubTabScroll(
          context,
          controller: scrollController,
          storageKey: const PageStorageKey<String>('reports_tab_scroll_2'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                AppText.monthlyProfitHeader,
                key: const Key('reports_monthly_header'),
                style: theme.textTheme.titleSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const Gap(AppTokens.space12),

              // Month picker bar
              AppGlassCard(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppTokens.space12,
                  vertical: AppTokens.space8,
                ),
                child: Row(
                  children: [
                    AppTooltip(
                      builder: (_) => const Text(AppText.tooltipPreviousMonth),
                      child: AppIconButton.ghost(
                        key: const Key('monthly_prev_btn'),
                        onPressed: selNotifier.previousMonth,
                        icon: const Icon(AppIcons.arrowBack),
                      ),
                    ),
                    Expanded(
                      child: Wrap(
                        alignment: WrapAlignment.center,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: AppTokens.space8,
                        children: [
                          Text(
                            formatMonthYear(
                              DateTime(selected.year, selected.month),
                            ),
                            key: const Key('monthly_selected_label'),
                            style: theme.textTheme.titleMedium,
                          ),
                          if (m.isPartialMonth)
                            const AppBadge.secondary(
                              child: Text(AppText.monthlyMonthToDateTag),
                            ),
                        ],
                      ),
                    ),
                    AppTooltip(
                      builder: (_) => const Text(AppText.tooltipNextMonth),
                      child: AppIconButton.ghost(
                        key: const Key('monthly_next_btn'),
                        enabled: canGoNext,
                        onPressed: canGoNext ? selNotifier.nextMonth : null,
                        icon: const Icon(AppIcons.arrowForward),
                      ),
                    ),
                  ],
                ),
              ),
              const Gap(AppTokens.space12),

              // Accrual Profit & Loss card
              AppGlassCard(
                key: const Key('reports_monthly_pnl_card'),
                padding: const EdgeInsets.all(AppTokens.space16),
                child: AppKpiGrid(
                  items: [
                    AppKpiTileData(
                      label: AppText.profitColInterestEarned,
                      value: formatCurrency(m.interestEarned),
                      valueColor: semantic.green,
                    ),
                    AppKpiTileData(
                      label: AppText.profitColInterestCost,
                      value: formatCurrency(m.interestCost),
                      valueColor: semantic.amber,
                    ),
                    AppKpiTileData(
                      label: AppText.monthlyInterestMarginLabel,
                      value: formatCurrency(m.interestMargin),
                      valueColor: _signedMoneyColor(m.interestMargin, semantic),
                    ),
                    AppKpiTileData(
                      label: AppText.profitWrittenOffLabel,
                      value: formatCurrency(m.writtenOff),
                      valueColor: m.writtenOff.isPositive ? semantic.red : null,
                    ),
                    AppKpiTileData(
                      label: AppText.monthlyLenderWaivedLabel,
                      value: formatCurrency(m.lenderWaived),
                      valueColor:
                          m.lenderWaived.isPositive ? semantic.green : null,
                    ),
                    AppKpiTileData(
                      tileKey: const Key('monthly_accrued_profit_value'),
                      label: AppText.monthlyProfitAccruedLabel,
                      value: formatCurrency(m.profit),
                      valueColor: _signedMoneyColor(m.profit, semantic),
                    ),
                  ],
                ),
              ),
              const Gap(AppTokens.space12),

              // Cash view memo card (D88 / D103)
              AppGlassCard(
                key: const Key('reports_monthly_cash_card'),
                tonal: true,
                padding: const EdgeInsets.all(AppTokens.space16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppText.monthlyCashViewHeading,
                      style: theme.textTheme.titleSmall,
                    ),
                    const Gap(AppTokens.space8),
                    AppKpiGrid(
                      items: [
                        AppKpiTileData(
                          label: AppText.reportMonthlyInterestReceived,
                          value: formatCurrency(cash.interestReceived),
                        ),
                        AppKpiTileData(
                          label: AppText.reportMonthlyInterestPaid,
                          value: formatCurrency(cash.interestPaid),
                        ),
                        AppKpiTileData(
                          tileKey: const Key('monthly_net_cash_value'),
                          label: AppText.reportMonthlyNetInterestCash,
                          value: formatCurrency(cash.net),
                          valueColor: _signedMoneyColor(cash.net, semantic),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // Money still to collect (current month ONLY, D102 / D103 / D104)
              if (report.uncollectedInterestToday != null) ...[
                const Gap(AppTokens.space12),
                AppGlassCard(
                  key: const Key('reports_monthly_collect_card'),
                  tonal: true,
                  padding: const EdgeInsets.all(AppTokens.space16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppText.monthlyMoneyStillToCollectHeading,
                        style: theme.textTheme.titleSmall,
                      ),
                      const Gap(AppTokens.space8),
                      AppKpiGrid(
                        items: [
                          AppKpiTileData(
                            label: AppText.monthlyUncollectedInterestLabel,
                            value: formatCurrency(
                              report.uncollectedInterestToday!,
                            ),
                          ),
                          AppKpiTileData(
                            label: AppText.monthlyOverdueInterestLabel,
                            value: formatCurrency(
                              report.overdueInterestOwed ?? Money.zero,
                            ),
                          ),
                          AppKpiTileData(
                            label: AppText.monthlyCollateralShortfallLabel,
                            value: formatCurrency(
                              report.totalShortfall ?? Money.zero,
                            ),
                            valueColor:
                                (report.totalShortfall ?? Money.zero).isPositive
                                    ? semantic.red
                                    : null,
                          ),
                        ],
                      ),
                      const Gap(AppTokens.space8),
                      Text(
                        AppText.monthlyShortfallExposureNote,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              const Gap(AppTokens.space16),
              const AppSectionHeader(title: AppText.monthlyStrip12MonthsHeading),
              _HorizontalReportTableCard(
                tableKey: const Key('reports_monthly_strip_table'),
                minTableWidth: LayoutBreakpoints.maxDialogWidth,
                columns: _stripColumns,
                rows: [
                  for (final row in report.strip12Months.reversed)
                    _ClickableTableRow(
                      rowKey: ValueKey('monthly_strip_${row.year}_${row.month}'),
                      onTap: () => selNotifier.selectMonth(row.year, row.month),
                      columns: _stripColumns,
                      cells: [
                        Text(
                          formatMonthYear(DateTime(row.year, row.month)),
                          style: theme.textTheme.titleSmall,
                        ),
                        Text(
                          formatCurrency(row.interestEarned),
                          textAlign: TextAlign.end,
                          style: tabularBody,
                        ),
                        Text(
                          formatCurrency(row.interestCost),
                          textAlign: TextAlign.end,
                          style: tabularBody,
                        ),
                        Text(
                          formatCurrency(row.writtenOff),
                          textAlign: TextAlign.end,
                          style: tabularBody?.copyWith(
                            color:
                                row.writtenOff.isPositive ? semantic.red : null,
                          ),
                        ),
                        Text(
                          formatCurrency(row.profit),
                          textAlign: TextAlign.end,
                          style: tabularLabel?.copyWith(
                            color: _signedMoneyColor(row.profit, semantic),
                          ),
                        ),
                      ],
                    ),
                ],
              ),

              const Gap(AppTokens.space12),
              Text(
                AppText.monthlyPastMonthsRecalcNote,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              if (report.unplacedSettledCount > 0) ...[
                const Gap(AppTokens.space4),
                Text(
                  AppText.formatMonthlyUnplacedSettledNote(
                    report.unplacedSettledCount,
                  ),
                  key: const Key('monthly_unplaced_settled_note'),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: semantic.amber,
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

// ============================================================================
// SUB-TAB 4: OVERDUE (D99, D101, D102 — pastEndDate + collateral + totals)
// ============================================================================

class ReportsOverdueTab extends StatelessWidget {
  const ReportsOverdueTab({
    super.key,
    required this.rows,
    this.borrowerTotals = const OverdueBorrowerTotals(),
    required this.missingRateCategories,
    required this.scrollController,
  });

  final List<OverdueReportRow> rows;
  final OverdueBorrowerTotals borrowerTotals;
  final List<String> missingRateCategories;
  final ScrollController scrollController;

  String _reasonLabel(OverdueReason reason) => switch (reason) {
        OverdueReason.pastEndDate => AppText.overdueBadgePastEndDate,
        OverdueReason.collateralBreachedNow =>
          AppText.overdueBadgeCollateralBreached,
        OverdueReason.collateralProjected2Months =>
          AppText.overdueBadgeCollateralProjected,
      };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = context.appColors;

    return _wrapSubTabScroll(
      context,
      controller: scrollController,
      storageKey: const PageStorageKey<String>('reports_tab_scroll_3'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (missingRateCategories.isNotEmpty) ...[
            Material(
              key: const Key('reports_overdue_missing_rates_banner'),
              color: semantic.amberContainer,
              borderRadius: BorderRadius.circular(AppTokens.radius12),
              child: InkWell(
                borderRadius: BorderRadius.circular(AppTokens.radius12),
                onTap: () => context.push(AppRoute.settingsItemRates.path),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppTokens.space16,
                    vertical: AppTokens.space12,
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
                          AppText.formatCollateralNotChecked(
                            missingRateCategories,
                          ),
                          style: theme.textTheme.labelLarge,
                        ),
                      ),
                      const Icon(
                        AppIcons.arrowForward,
                        size: AppTokens.iconSizeSmall,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const Gap(AppTokens.space12),
          ],
          if (rows.isEmpty)
            const AppGlassCard(
              padding: EdgeInsets.all(AppTokens.space24),
              child: AppEmptyState(
                icon: AppIcons.check,
                title: AppText.emptyOverdue,
              ),
            )
          else
            for (final row in rows) ...[
              Builder(
                builder: (context) {
                  final highScale =
                      MediaQuery.textScalerOf(context).scale(14.0) >= 18.0;
                  final stackDue =
                      windowClassOf(context).isCompact || highScale;
                  final isBreached = row.reasons.contains(
                    OverdueReason.collateralBreachedNow,
                  );
                  final dueColor = isBreached ? semantic.red : semantic.amber;
                  final dueCell = AppMetricCell(
                    alignment: stackDue
                        ? CrossAxisAlignment.start
                        : CrossAxisAlignment.end,
                    label: RecordLabels.forType(row.record.type).totalDueLabel,
                    value: formatCurrency(row.totalDue),
                    valueColor: dueColor,
                  );

                  return AppGlassCard(
                    key: ValueKey('overdue_row_${row.record.id}'),
                    padding: EdgeInsets.zero,
                    borderColor: dueColor.withValues(alpha: 0.45),
                    onTap: () => context.push(
                      AppRoute.recordDetail(row.record.id).path,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(AppTokens.space16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Wrap(
                                      spacing: AppTokens.space8,
                                      runSpacing: AppTokens.space4,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      children: [
                                        Text(
                                          AppText.formatPartyNameOrId(
                                            row.partyName,
                                            row.partyDisplayId,
                                          ),
                                          style: theme.textTheme.titleSmall,
                                        ),
                                        AppBadge.secondary(
                                          child: Text(
                                            RecordLabels.forType(
                                              row.record.type,
                                            ).typeLabel,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const Gap(AppTokens.space4),
                                    Text(
                                      row.record.transactionId,
                                      style:
                                          theme.textTheme.labelMedium?.copyWith(
                                        color:
                                            theme.colorScheme.onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (!stackDue) ...[
                                const Gap(AppTokens.space12),
                                Flexible(child: dueCell),
                              ],
                            ],
                          ),
                          if (stackDue) ...[
                            const Gap(AppTokens.space8),
                            dueCell,
                          ],
                          if (row.hasCollateralReason &&
                              row.collateralValueToday != null &&
                              row.totalDueIn2Months != null) ...[
                            const Gap(AppTokens.space4),
                            Text(
                              AppText.formatOverdueCollateralFigures(
                                totalDueToday: row.totalDue,
                                collateralValueToday: row.collateralValueToday!,
                                dateIn2Months: row.dateIn2Months,
                                totalDueIn2Months: row.totalDueIn2Months!,
                              ),
                              key: ValueKey('overdue_figures_${row.record.id}'),
                              style: theme.textTheme.bodySmall?.copyWith(
                                fontFeatures: AppTokens.tabularFigures,
                              ),
                            ),
                          ],
                          if (row.hasPastEndDateReason && row.endDate != null) ...[
                            const Gap(AppTokens.space4),
                            Text(
                              AppText.formatOverduePastEndDateLine(
                                row.endDate!,
                                row.totalDue,
                              ),
                              key: ValueKey('overdue_past_end_${row.record.id}'),
                              style: theme.textTheme.bodySmall?.copyWith(
                                fontFeatures: AppTokens.tabularFigures,
                              ),
                            ),
                          ],
                          const Gap(AppTokens.space4),
                          Wrap(
                            spacing: AppTokens.space12,
                            runSpacing: AppTokens.space4,
                            children: [
                              Text(
                                AppText.formatOverdueInterestOwed(
                                  row.interestOwedToday,
                                ),
                                key: ValueKey(
                                  'overdue_interest_owed_${row.record.id}',
                                ),
                                style: theme.textTheme.bodySmall?.copyWith(
                                  fontFeatures: AppTokens.tabularFigures,
                                ),
                              ),
                              if (row.shortfallToday != null)
                                Text(
                                  AppText.formatOverdueShortfall(
                                    row.shortfallToday!,
                                  ),
                                  key: ValueKey(
                                    'overdue_shortfall_${row.record.id}',
                                  ),
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    color: row.shortfallToday!.isPositive
                                        ? semantic.red
                                        : null,
                                    fontFeatures: AppTokens.tabularFigures,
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
                  );
                },
              ),
              const Gap(AppTokens.space8),
            ],
          if (borrowerTotals.recordCount > 0) ...[
            const Gap(AppTokens.space4),
            AppGlassCard(
              key: const Key('reports_overdue_totals_summary'),
              tonal: true,
              padding: const EdgeInsets.all(AppTokens.space12),
              child: Text(
                AppText.formatOverdueTotalsSummary(
                  count: borrowerTotals.recordCount,
                  totalOwed: borrowerTotals.totalOwed,
                  interestOwed: borrowerTotals.interestOwed,
                  totalShortfall: borrowerTotals.totalShortfall,
                ),
                style: theme.textTheme.labelMedium?.copyWith(
                  fontFeatures: AppTokens.tabularFigures,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _OverdueReasonBadge extends StatelessWidget {
  const _OverdueReasonBadge({
    required this.label,
    required this.isSevere,
  });

  final String label;
  final bool isSevere;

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
// SUB-TAB 5: BORROWERS
// ============================================================================

class ReportsBorrowersTab extends StatelessWidget {
  const ReportsBorrowersTab({
    super.key,
    required this.reports,
    required this.totals,
    required this.scrollController,
    required this.onExportAllPdf,
  });

  final List<BorrowerReport> reports;
  final PartyReportTotals totals;
  final ScrollController scrollController;
  final VoidCallback? onExportAllPdf;

  static const _columns = <_TableColumn>[
    _TableColumn(title: AppText.reportColBorrower, flex: 3),
    _TableColumn(
      title: AppText.reportColToCollect,
      flex: 2,
      align: TextAlign.end,
    ),
    _TableColumn(title: AppText.statusActive, flex: 1, align: TextAlign.end),
    _TableColumn(
      title: AppText.dashboardPrincipalLentLabel,
      flex: 2,
      align: TextAlign.end,
    ),
    _TableColumn(
      title: AppText.dashboardInterestAccruedLabel,
      flex: 2,
      align: TextAlign.end,
    ),
    _TableColumn(title: AppText.reportColPaid, flex: 2, align: TextAlign.end),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final semantic = context.appColors;
    final tabularBody = theme.textTheme.bodyMedium?.copyWith(
      fontFeatures: AppTokens.tabularFigures,
    );
    final tabularLabel = theme.textTheme.labelLarge?.copyWith(
      fontFeatures: AppTokens.tabularFigures,
    );
    const tableMinWidth =
        LayoutBreakpoints.maxDialogWidth + AppTokens.space48 * 2;

    return _wrapSubTabScroll(
      context,
      controller: scrollController,
      storageKey: const PageStorageKey<String>('reports_tab_scroll_4'),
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
                  AppText.formatPartyHeadingCount(
                    AppText.tabBorrowers,
                    reports.length,
                  ),
                  style: theme.textTheme.titleMedium,
                ),
                AppButton.tonal(
                  key: const Key('reports_export_all_borrowers_btn'),
                  size: AppButtonSize.sm,
                  onPressed: onExportAllPdf,
                  leading: const Icon(
                    AppIcons.download,
                    size: AppTokens.iconSizeSmall,
                  ),
                  child: const Text(
                    AppText.reportExportAllBorrowersPdf,
                    softWrap: true,
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
            ),
            const Gap(AppTokens.space12),
            AppGlassCard(
              key: const Key('reports_borrowers_summary_card'),
              padding: const EdgeInsets.all(AppTokens.space16),
              borderColor: semantic.partyBorder(isBorrower: true),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: AppFlowPill(
                      label: AppText.flowMoneyLent,
                      icon: AppIcons.trendingUp,
                      backgroundColor: semantic.borrowerContainer,
                      foregroundColor: semantic.borrowerAccent,
                    ),
                  ),
                  const Gap(AppTokens.space12),
                  Text(
                    AppText.reportTotalDueFromBorrowers,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  const Gap(AppTokens.space2),
                  Text(
                    formatCurrency(totals.due),
                    style: theme.textTheme.headlineSmall?.copyWith(
                      color: semantic.borrowerAccent,
                      fontFeatures: AppTokens.tabularFigures,
                    ),
                  ),
                  const Gap(AppTokens.space12),
                  AppKpiGrid(
                    items: [
                      AppKpiTileData(
                        label: AppText.reportBorrowersActiveLabel,
                        value: AppText.formatPartiesActiveCount(
                          reports.length,
                          totals.activeRecords,
                        ),
                      ),
                      AppKpiTileData(
                        label: AppText.dashboardPrincipalLentLabel,
                        value: formatCurrency(totals.principal),
                      ),
                      AppKpiTileData(
                        label: AppText.dashboardInterestAccruedLabel,
                        value: formatCurrency(totals.interest),
                        valueColor: semantic.green,
                      ),
                      AppKpiTileData(
                        label: AppText.reportPaidSoFarLabel,
                        value: formatCurrency(totals.paid),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const Gap(AppTokens.space12),
          ],
          if (reports.isEmpty)
            const AppGlassCard(
              padding: EdgeInsets.all(AppTokens.space24),
              child: AppEmptyState(
                icon: AppIcons.borrowers,
                title: AppText.emptyBorrowers,
              ),
            )
          else
            _HorizontalReportTableCard(
              tableKey: const Key('reports_borrowers_table'),
              minTableWidth: tableMinWidth,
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
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            AppText.formatPartyNameOrId(r.name, r.displayId),
                            style: theme.textTheme.titleSmall,
                          ),
                          if (r.isOverdue) ...[
                            const Gap(AppTokens.space2),
                            AppBadge(
                              backgroundColor: semantic.redContainer,
                              foregroundColor: semantic.red,
                              child: const Text(AppText.reportTabOverdue),
                            ),
                          ],
                        ],
                      ),
                      Text(
                        formatCurrency(r.totalDue),
                        textAlign: TextAlign.end,
                        style: tabularLabel?.copyWith(color: colors.primary),
                      ),
                      Text(
                        r.activeRecordCount.toString(),
                        textAlign: TextAlign.end,
                        style: tabularBody,
                      ),
                      Text(
                        formatCurrency(r.totalPrincipalLent),
                        textAlign: TextAlign.end,
                        style: tabularBody,
                      ),
                      Text(
                        formatCurrency(r.totalInterestAccrued),
                        textAlign: TextAlign.end,
                        style: tabularLabel?.copyWith(color: semantic.green),
                      ),
                      Text(
                        formatCurrency(r.totalPaid),
                        textAlign: TextAlign.end,
                        style: tabularBody,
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
// SUB-TAB 6: LENDERS
// ============================================================================

class ReportsLendersTab extends StatelessWidget {
  const ReportsLendersTab({
    super.key,
    required this.rows,
    required this.totals,
    required this.scrollController,
    required this.onExportAllPdf,
  });

  final List<LenderReportRow> rows;
  final PartyReportTotals totals;
  final ScrollController scrollController;
  final VoidCallback? onExportAllPdf;

  static const _columns = <_TableColumn>[
    _TableColumn(title: AppText.reportColLender, flex: 3),
    _TableColumn(title: AppText.reportColToPay, flex: 2, align: TextAlign.end),
    _TableColumn(title: AppText.statusActive, flex: 1, align: TextAlign.end),
    _TableColumn(
      title: AppText.dashboardPrincipalBorrowedLabel,
      flex: 2,
      align: TextAlign.end,
    ),
    _TableColumn(
      title: AppText.dashboardInterestPayableLabel,
      flex: 2,
      align: TextAlign.end,
    ),
    _TableColumn(title: AppText.reportColPaid, flex: 2, align: TextAlign.end),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final semantic = context.appColors;
    final tabularBody = theme.textTheme.bodyMedium?.copyWith(
      fontFeatures: AppTokens.tabularFigures,
    );
    final tabularLabel = theme.textTheme.labelLarge?.copyWith(
      fontFeatures: AppTokens.tabularFigures,
    );
    const tableMinWidth =
        LayoutBreakpoints.maxDialogWidth + AppTokens.space48 * 3;

    return _wrapSubTabScroll(
      context,
      controller: scrollController,
      storageKey: const PageStorageKey<String>('reports_tab_scroll_5'),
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
                  AppText.formatPartyHeadingCount(
                    AppText.tabLenders,
                    rows.length,
                  ),
                  style: theme.textTheme.titleMedium,
                ),
                AppButton.tonal(
                  key: const Key('reports_export_all_lenders_btn'),
                  size: AppButtonSize.sm,
                  onPressed: onExportAllPdf,
                  leading: const Icon(
                    AppIcons.download,
                    size: AppTokens.iconSizeSmall,
                  ),
                  child: const Text(
                    AppText.reportExportAllLendersPdf,
                    softWrap: true,
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
            ),
            const Gap(AppTokens.space12),
            AppGlassCard(
              key: const Key('reports_lenders_summary_card'),
              padding: const EdgeInsets.all(AppTokens.space16),
              borderColor: semantic.partyBorder(isBorrower: false),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: AppFlowPill(
                      label: AppText.flowMoneyBorrowed,
                      icon: AppIcons.trendingDown,
                      backgroundColor: semantic.lenderContainer,
                      foregroundColor: semantic.lenderAccent,
                    ),
                  ),
                  const Gap(AppTokens.space12),
                  Text(
                    AppText.dashboardTotalDueLendersLabel,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  const Gap(AppTokens.space2),
                  Text(
                    formatCurrency(totals.due),
                    style: theme.textTheme.headlineSmall?.copyWith(
                      color: semantic.lenderAccent,
                      fontFeatures: AppTokens.tabularFigures,
                    ),
                  ),
                  const Gap(AppTokens.space12),
                  AppKpiGrid(
                    items: [
                      AppKpiTileData(
                        label: AppText.reportLendersActiveLabel,
                        value: AppText.formatPartiesActiveCount(
                          rows.length,
                          totals.activeRecords,
                        ),
                      ),
                      AppKpiTileData(
                        label: AppText.dashboardPrincipalBorrowedLabel,
                        value: formatCurrency(totals.principal),
                      ),
                      AppKpiTileData(
                        label: AppText.dashboardInterestPayableLabel,
                        value: formatCurrency(totals.interest),
                        valueColor: semantic.amber,
                      ),
                      AppKpiTileData(
                        label: AppText.reportPaidSoFarLabel,
                        value: formatCurrency(totals.paid),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const Gap(AppTokens.space12),
          ],
          if (rows.isEmpty)
            const AppGlassCard(
              padding: EdgeInsets.all(AppTokens.space24),
              child: AppEmptyState(
                icon: AppIcons.lenders,
                title: AppText.emptyLenders,
              ),
            )
          else
            _HorizontalReportTableCard(
              tableKey: const Key('reports_lenders_table'),
              minTableWidth: tableMinWidth,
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
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            AppText.formatPartyNameOrId(
                              row.report.name,
                              row.report.displayId,
                            ),
                            style: theme.textTheme.titleSmall,
                          ),
                          const Gap(AppTokens.space2),
                          Wrap(
                            spacing: AppTokens.space6,
                            runSpacing: AppTokens.space2,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              AppBadge.secondary(
                                child: Text(
                                  row.lenderType == LenderType.institution
                                      ? AppText.lenderTypeInstitution
                                      : AppText.lenderTypeIndividual,
                                ),
                              ),
                              if (row.report.isOverdue)
                                AppBadge(
                                  backgroundColor: semantic.redContainer,
                                  foregroundColor: semantic.red,
                                  child: const Text(AppText.reportTabOverdue),
                                ),
                            ],
                          ),
                        ],
                      ),
                      Text(
                        formatCurrency(row.report.totalDueToLender),
                        textAlign: TextAlign.end,
                        style: tabularLabel?.copyWith(color: semantic.amber),
                      ),
                      Text(
                        row.report.activeRecordCount.toString(),
                        textAlign: TextAlign.end,
                        style: tabularBody,
                      ),
                      Text(
                        formatCurrency(row.report.totalPrincipalBorrowed),
                        textAlign: TextAlign.end,
                        style: tabularBody,
                      ),
                      Text(
                        formatCurrency(row.report.totalInterestPayable),
                        textAlign: TextAlign.end,
                        style: tabularLabel?.copyWith(color: semantic.amber),
                      ),
                      Text(
                        formatCurrency(row.report.totalPaid),
                        textAlign: TextAlign.end,
                        style: tabularBody,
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
