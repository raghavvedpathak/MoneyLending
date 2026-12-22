import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/ui/app_text.dart';
import '../../../core/ui/app_ui.dart';
import '../providers/reports_provider.dart';
import 'reports_tables.dart';

/// Reports Screen hosting 6 sub-tabs: Overview, Profit, Monthly, Overdue,
/// Borrowers, Lenders (Step 8, D74, D80, D88).
///
/// - NO FloatingActionButton anywhere.
/// - Preserves sub-tab selection via [reportsNotifierProvider] (`int activeSubTab` only).
/// - Preserves per-tab scroll offsets across detail route pushes.
class ReportsScreen extends ConsumerStatefulWidget {
  const ReportsScreen({
    super.key,
    this.openOnOverdue = false,
    this.onBack,
  });

  final bool openOnOverdue;
  final VoidCallback? onBack;

  @override
  ConsumerState<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends ConsumerState<ReportsScreen> {
  static const int _tabCount = 6;
  late final List<ScrollController> _scrollControllers;
  bool _isExportingPdf = false;

  @override
  void initState() {
    super.initState();
    _scrollControllers = List<ScrollController>.generate(
      _tabCount,
      (_) => ScrollController(),
    );

    if (widget.openOnOverdue &&
        ref.read(reportsNotifierProvider) != ReportsNotifier.tabOverdue) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ref
            .read(reportsNotifierProvider.notifier)
            .setSubTab(ReportsNotifier.tabOverdue);
      });
    }
  }

  @override
  void didUpdateWidget(covariant ReportsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.openOnOverdue && !oldWidget.openOnOverdue) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ref
            .read(reportsNotifierProvider.notifier)
            .setSubTab(ReportsNotifier.tabOverdue);
      });
    }
  }

  @override
  void dispose() {
    for (final c in _scrollControllers) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _exportAllBorrowersPdf(ReportsViewData data) async {
    final actions = ref.read(reportsExportActionsProvider);
    await runGuardedPdfExport(
      context: context,
      isExporting: () => _isExportingPdf,
      setExporting: (busy) {
        if (mounted) setState(() => _isExportingPdf = busy);
      },
      exportTask: () => actions.exportAllBorrowersReport(
        borrowers: data.borrowers,
        records: data.activeRecords,
        overdueRecordIds: data.overdueRecordIds,
        businessInfo: data.businessInfo,
        generatedDate: data.today,
      ),
      onOpenSavedPdf: actions.openSavedPdf,
    );
  }

  Future<void> _exportAllLendersPdf(ReportsViewData data) async {
    final actions = ref.read(reportsExportActionsProvider);
    await runGuardedPdfExport(
      context: context,
      isExporting: () => _isExportingPdf,
      setExporting: (busy) {
        if (mounted) setState(() => _isExportingPdf = busy);
      },
      exportTask: () => actions.exportAllLendersReport(
        lenders: data.lenders,
        records: data.activeRecords,
        overdueRecordIds: data.overdueRecordIds,
        businessInfo: data.businessInfo,
        generatedDate: data.today,
      ),
      onOpenSavedPdf: actions.openSavedPdf,
    );
  }

  @override
  Widget build(BuildContext context) {
    final activeSubTab = ref.watch(reportsNotifierProvider);
    final uiState = ref.watch(reportsDataProvider);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final semantic = context.appColors;
    final overdueCount = switch (uiState) {
      UiSuccess<ReportsViewData>(:final data) => data.overdueRows.length,
      _ => 0,
    };

    return Scaffold(
      appBar: AppBar(
        leading: widget.onBack != null
            ? AppBackButton(onPressed: widget.onBack)
            : null,
        title: const Text(AppText.tabReports),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(
            AppTokens.space48 + AppTokens.space4,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppGlassBar(
                padding: const EdgeInsets.fromLTRB(
                  AppTokens.space16,
                  0,
                  AppTokens.space16,
                  AppTokens.space8,
                ),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: AppTabs<int>(
                    key: const Key('reports_subtab_bar'),
                    scrollable: true,
                    padding: const EdgeInsets.all(AppTokens.space4),
                    value: activeSubTab.clamp(
                      ReportsNotifier.tabOverview,
                      ReportsNotifier.tabLenders,
                    ),
                    onChanged: (index) {
                      ref
                          .read(reportsNotifierProvider.notifier)
                          .setSubTab(index);
                    },
                    tabs: [
                      const AppTab(
                        key: Key('reports_tab_overview'),
                        value: ReportsNotifier.tabOverview,
                        child: Text(AppText.reportTabOverview),
                      ),
                      const AppTab(
                        key: Key('reports_tab_profit'),
                        value: ReportsNotifier.tabProfit,
                        child: Text(AppText.reportTabProfit),
                      ),
                      const AppTab(
                        key: Key('reports_tab_monthly'),
                        value: ReportsNotifier.tabMonthly,
                        child: Text(AppText.reportTabMonthly),
                      ),
                      AppTab(
                        key: const Key('reports_tab_overdue'),
                        value: ReportsNotifier.tabOverdue,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text(AppText.reportTabOverdue),
                            if (overdueCount > 0) ...[
                              const Gap(AppTokens.space6),
                              AppBadge(
                                key: const Key('reports_tab_overdue_count'),
                                backgroundColor: semantic.redContainer,
                                foregroundColor: semantic.red,
                                child: Text(overdueCount.toString()),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const AppTab(
                        key: Key('reports_tab_borrowers'),
                        value: ReportsNotifier.tabBorrowers,
                        child: Text(AppText.reportTabBorrowers),
                      ),
                      const AppTab(
                        key: Key('reports_tab_lenders'),
                        value: ReportsNotifier.tabLenders,
                        child: Text(AppText.reportTabLenders),
                      ),
                    ],
                  ),
                ),
              ),
              Divider(
                height: AppTokens.elevation1,
                thickness: AppTokens.elevation1,
                color: colors.outlineVariant,
              ),
            ],
          ),
        ),
      ),
      body: AppCanvasBackdrop(
        child: SafeArea(
          top: false,
          bottom: false,
          child: activeSubTab == ReportsNotifier.tabProfit
              ? ReportsProfitTab(scrollController: _scrollControllers[1])
              : activeSubTab == ReportsNotifier.tabMonthly
                  ? ReportsMonthlyTab(scrollController: _scrollControllers[2])
                  : switch (uiState) {
                      UiLoading<ReportsViewData>() => const Center(
                          child: CircularProgressIndicator(),
                        ),
                      UiError<ReportsViewData>(:final message) => Center(
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.all(AppTokens.space24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  AppIcons.errorOutline,
                                  color: semantic.red,
                                  size: AppTokens.iconSizeLarge,
                                ),
                                const Gap(AppTokens.space12),
                                Text(message, textAlign: TextAlign.center),
                              ],
                            ),
                          ),
                        ),
                      UiSuccess<ReportsViewData>(:final data) =>
                        switch (activeSubTab) {
                          ReportsNotifier.tabOverview => ReportsOverviewTab(
                              stats: data.overview,
                              scrollController: _scrollControllers[0],
                            ),
                          ReportsNotifier.tabOverdue => ReportsOverdueTab(
                              rows: data.overdueRows,
                              borrowerTotals: data.overdueBorrowerTotals,
                              missingRateCategories: data.missingRateCategories,
                              scrollController: _scrollControllers[3],
                            ),
                          ReportsNotifier.tabBorrowers => ReportsBorrowersTab(
                              reports: data.borrowerReports,
                              totals: data.borrowersTotals,
                              scrollController: _scrollControllers[4],
                              onExportAllPdf: _isExportingPdf
                                  ? null
                                  : () => _exportAllBorrowersPdf(data),
                            ),
                          ReportsNotifier.tabLenders => ReportsLendersTab(
                              rows: data.lenderRows,
                              totals: data.lendersTotals,
                              scrollController: _scrollControllers[5],
                              onExportAllPdf: _isExportingPdf
                                  ? null
                                  : () => _exportAllLendersPdf(data),
                            ),
                          _ => ReportsOverviewTab(
                              stats: data.overview,
                              scrollController: _scrollControllers[0],
                            ),
                        },
                    },
        ),
      ),
    );
  }
}
