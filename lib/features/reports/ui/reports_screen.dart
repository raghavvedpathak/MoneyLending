import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../../../core/data/providers/repository_providers.dart';
import '../../../core/domain/app_settings.dart';
import '../../../core/ui/app_text.dart';
import '../../../core/ui/app_ui.dart';
import '../../../core/ui/pdf_export_helper.dart';
import '../../../core/ui/ui_state.dart';
import '../providers/reports_provider.dart';
import 'reports_tables.dart';

/// Reports Screen hosting 5 sub-tabs: Overview, Monthly, Overdue, Borrowers, Lenders (§Step 8).
///
/// - NO FloatingActionButton anywhere.
/// - Preserves sub-tab selection via [reportsNotifierProvider] (`int activeSubTab` only).
/// - Preserves per-tab scroll offsets across detail route pushes.
class ReportsScreen extends ConsumerStatefulWidget {
  final bool openOnOverdue;
  final VoidCallback? onBack;

  const ReportsScreen({
    super.key,
    this.openOnOverdue = false,
    this.onBack,
  });

  @override
  ConsumerState<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends ConsumerState<ReportsScreen> {
  late final List<ScrollController> _scrollControllers;
  bool _isExportingPdf = false;

  @override
  void initState() {
    super.initState();
    _scrollControllers = List<ScrollController>.generate(
      5,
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
    final settings =
        ref.read(appSettingsProvider).asData?.value ??
        const AppSettings.defaults();
    await runGuardedPdfExport(
      context: context,
      ref: ref,
      isExporting: () => _isExportingPdf,
      setExporting: (busy) {
        if (mounted) setState(() => _isExportingPdf = busy);
      },
      businessInfo: settings,
      today: data.today,
      exportTask: (service, businessInfo, today) {
        return service.exportAllBorrowersReport(
          borrowers: data.borrowers,
          records: data.activeRecords,
          overdueRecordIds: data.overdueRecordIds,
          businessInfo: businessInfo,
          generatedDate: today,
        );
      },
    );
  }

  Future<void> _exportAllLendersPdf(ReportsViewData data) async {
    final settings =
        ref.read(appSettingsProvider).asData?.value ??
        const AppSettings.defaults();
    await runGuardedPdfExport(
      context: context,
      ref: ref,
      isExporting: () => _isExportingPdf,
      setExporting: (busy) {
        if (mounted) setState(() => _isExportingPdf = busy);
      },
      businessInfo: settings,
      today: data.today,
      exportTask: (service, businessInfo, today) {
        return service.exportAllLendersReport(
          lenders: data.lenders,
          records: data.activeRecords,
          overdueRecordIds: data.overdueRecordIds,
          businessInfo: businessInfo,
          generatedDate: today,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final activeSubTab = ref.watch(reportsNotifierProvider);
    final uiState = ref.watch(reportsDataProvider);
    final theme = ShadTheme.of(context);

    return Scaffold(
      appBar: AppBar(
        leading: widget.onBack != null
            ? AppBackButton(onPressed: widget.onBack)
            : null,
        title: const Text(AppText.tabReports),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(52),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                color: theme.colorScheme.card,
                padding: const EdgeInsets.fromLTRB(
                  AppTokens.space16,
                  0,
                  AppTokens.space16,
                  AppTokens.space8,
                ),
                alignment: Alignment.centerLeft,
                child: ShadTabs<int>(
                  key: const Key('reports_subtab_bar'),
                  scrollable: true,
                  padding: const EdgeInsets.all(AppTokens.space4),
                  value: activeSubTab.clamp(0, 4),
                  onChanged: (index) {
                    ref.read(reportsNotifierProvider.notifier).setSubTab(index);
                  },
                  tabs: const [
                    ShadTab(
                      key: Key('reports_tab_overview'),
                      value: 0,
                      child: Text(AppText.reportTabOverview),
                    ),
                    ShadTab(
                      key: Key('reports_tab_monthly'),
                      value: 1,
                      child: Text(AppText.reportTabMonthly),
                    ),
                    ShadTab(
                      key: Key('reports_tab_overdue'),
                      value: 2,
                      child: Text(AppText.reportTabOverdue),
                    ),
                    ShadTab(
                      key: Key('reports_tab_borrowers'),
                      value: 3,
                      child: Text(AppText.reportTabBorrowers),
                    ),
                    ShadTab(
                      key: Key('reports_tab_lenders'),
                      value: 4,
                      child: Text(AppText.reportTabLenders),
                    ),
                  ],
                ),
              ),
              Divider(height: 1, thickness: 1, color: theme.colorScheme.border),
            ],
          ),
        ),
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: switch (uiState) {
          UiLoading<ReportsViewData>() => const Center(
              child: CircularProgressIndicator(),
            ),
          UiError<ReportsViewData>(:final message) => Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(AppTokens.space24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      AppIcons.errorOutline,
                      color: AppTokens.semanticRed,
                      size: AppTokens.iconSizeLarge,
                    ),
                    const Gap(AppTokens.space12),
                    Text(message, textAlign: TextAlign.center),
                  ],
                ),
              ),
            ),
          UiSuccess<ReportsViewData>(:final data) => switch (activeSubTab) {
              ReportsNotifier.tabOverview => ReportsOverviewTab(
                  stats: data.overview,
                  scrollController: _scrollControllers[0],
                ),
              ReportsNotifier.tabMonthly => ReportsMonthlyTab(
                  earnings: data.monthlyEarnings,
                  scrollController: _scrollControllers[1],
                ),
              ReportsNotifier.tabOverdue => ReportsOverdueTab(
                  rows: data.overdueRows,
                  missingRateCategories: data.missingRateCategories,
                  scrollController: _scrollControllers[2],
                ),
              ReportsNotifier.tabBorrowers => ReportsBorrowersTab(
                  reports: data.borrowerReports,
                  scrollController: _scrollControllers[3],
                  onExportAllPdf: _isExportingPdf
                      ? null
                      : () => _exportAllBorrowersPdf(data),
                ),
              ReportsNotifier.tabLenders => ReportsLendersTab(
                  rows: data.lenderRows,
                  scrollController: _scrollControllers[4],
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
    );
  }
}
