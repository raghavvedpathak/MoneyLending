import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/domain/app_settings.dart';
import '../../../core/domain/date_only.dart';
import '../../../core/domain/enums.dart';
import '../../../core/domain/exceptions.dart';
import '../../../core/domain/ledger_record.dart';
import '../../../core/domain/money.dart';
import '../../../core/domain/party.dart';
import '../../../core/domain/risk.dart';
import '../../../core/format/format.dart';
import '../../../core/navigation/app_route.dart';
import '../../../core/navigation/navigation_helpers.dart';
import '../../../core/ui/app_ui.dart';
import '../providers/lender_detail_provider.dart';
import 'add_edit_lender_dialog.dart';

/// Lender Detail screen displaying Lender-record-only history, `ProfitState`
/// label (`Interim Profit` / `Net Profit` / none), overflow "Export statement (PDF)"
/// and "Delete lender" (Step 7, Step 9, D56, D63, D67).
class LenderDetailScreen extends ConsumerStatefulWidget {
  const LenderDetailScreen({
    super.key,
    required this.lenderId,
    this.showAppBar = true,
  });

  final String lenderId;
  final bool showAppBar;

  @override
  ConsumerState<LenderDetailScreen> createState() => _LenderDetailScreenState();
}

class _LenderDetailScreenState extends ConsumerState<LenderDetailScreen> {
  bool _isExportingPdf = false;
  bool _newestFirst = true;

  Future<void> _exportStatementPdf(
    BuildContext context, {
    required Lender lender,
    required List<LedgerRecord> records,
    required AppSettings businessInfo,
    required DateOnly today,
  }) async {
    await runGuardedPdfExport(
      context: context,
      ref: ref,
      isExporting: () => _isExportingPdf,
      setExporting: (busy) {
        if (mounted) setState(() => _isExportingPdf = busy);
      },
      businessInfo: businessInfo,
      today: today,
      exportTask: (service, bizInfo, date) {
        return service.exportLenderStatement(
          lender: lender,
          records: records,
          businessInfo: bizInfo,
          generatedDate: date,
        );
      },
    );
  }

  Future<void> _handleDeleteLender(
    BuildContext context,
    WidgetRef ref,
    Lender lender,
  ) async {
    final confirmed = await showAppDialog<bool>(
      context: context,
      builder: (dialogCtx) => AppDialog.alert(
        title: const Text(AppText.actionDeleteLender),
        description: Text(
          AppText.formatConfirmDeleteParty(lender.name, lender.displayId),
        ),
        actions: [
          AppButton.ghost(
            key: const Key('delete_party_cancel_btn'),
            onPressed: () => closeAppModal<bool>(dialogCtx, false),
            child: const Text(AppText.actionCancel),
          ),
          AppButton.destructive(
            key: const Key('delete_party_confirm_btn'),
            onPressed: () => closeAppModal<bool>(dialogCtx, true),
            child: const Text(AppText.actionDelete),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    try {
      await ref.read(lenderDetailActionsProvider).deleteLender(lender.id);
      if (!context.mounted) return;
      if (widget.showAppBar && Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      } else {
        GoRouter.of(context).go(AppRoute.borrowersLendersSegment.path);
      }
    } on LenderHasRecordsException catch (e) {
      if (!context.mounted) return;
      await showAppDialog<void>(
        context: context,
        builder: (dialogCtx) => AppDialog.alert(
          title: const Text('Cannot delete lender'),
          description: Text(AppText.formatLenderHasRecords(e.recordCount)),
          actions: [
            AppButton(
              onPressed: () => closeAppModal<void>(dialogCtx),
              child: const Text('OK'),
            ),
          ],
        ),
      );
    } on Object catch (e) {
      if (!context.mounted) return;
      await showAppDialog<void>(
        context: context,
        builder: (dialogCtx) => AppDialog.alert(
          title: const Text('Error'),
          description: Text(e.toString()),
          actions: [
            AppButton(
              onPressed: () => closeAppModal<void>(dialogCtx),
              child: const Text('OK'),
            ),
          ],
        ),
      );
    }
  }

  Widget _buildOverflow(
    BuildContext context,
    WidgetRef ref,
    LenderDetailData data,
    Lender lender,
  ) {
    return AppOverflowMenu(
      buttonKey: const Key('lender_detail_overflow_btn'),
      items: [
        AppOverflowItem(
          key: const Key('lender_detail_export_pdf_menu_item'),
          label: AppText.exportStatementPdf,
          icon: AppIcons.pdf,
          onPressed: () {
            if (!_isExportingPdf) {
              _exportStatementPdf(
                context,
                lender: lender,
                records: data.records,
                businessInfo: data.businessInfo,
                today: data.today,
              );
            }
          },
        ),
        AppOverflowItem(
          key: const Key('lender_detail_delete_menu_item'),
          label: AppText.actionDeleteLender,
          icon: AppIcons.delete,
          destructive: true,
          onPressed: () => _handleDeleteLender(context, ref, lender),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final detailAsync = ref.watch(lenderDetailDataProvider(widget.lenderId));
    final theme = Theme.of(context);
    final semantic = context.appColors;

    final loadedData = detailAsync.asData?.value;
    final lender = loadedData?.lender;

    Widget buildBody() {
      if (detailAsync.isLoading) {
        return const Center(child: CircularProgressIndicator());
      }
      if (detailAsync.hasError) {
        return Center(child: Text(detailAsync.error.toString()));
      }
      final data = detailAsync.asData?.value;
      if (data == null || data.lender == null) {
        return Center(child: Text('Lender: ${widget.lenderId}'));
      }

      final l = data.lender!;
      final typeLabel = l.lenderType == LenderType.institution
          ? AppText.lenderTypeInstitution
          : AppText.lenderTypeIndividual;
      final orderedRows =
          _newestFirst ? data.rows : data.rows.reversed.toList();

      return SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          AppTokens.space16,
          AppTokens.space12,
          AppTokens.space16,
          MediaQuery.paddingOf(context).bottom + AppTokens.space24,
        ),
        child: ContentFrame(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppGlassCard(
                padding: const EdgeInsets.all(AppTokens.space16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppCircleAvatar(
                      radius: 28,
                      child: Icon(
                        l.lenderType == LenderType.institution
                            ? AppIcons.lenders
                            : AppIcons.person,
                      ),
                    ),
                    const Gap(AppTokens.space16),
                    Expanded(
                      child: Wrap(
                        spacing: AppTokens.space12,
                        runSpacing: AppTokens.space8,
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Wrap(
                                spacing: AppTokens.space8,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                    l.name,
                                    style: theme.textTheme.headlineSmall,
                                  ),
                                  AppBadge.secondary(child: Text(typeLabel)),
                                ],
                              ),
                              Text(
                                l.displayId,
                                style: theme.textTheme.bodySmall,
                              ),
                              if (l.institutionDetails != null &&
                                  l.institutionDetails!.trim().isNotEmpty)
                                Text(l.institutionDetails!),
                              if (l.phone != null && l.phone!.trim().isNotEmpty)
                                Text(l.phone!),
                            ],
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              AppButton.tonal(
                                key: ValueKey('lender_detail_edit_${l.id}'),
                                size: AppButtonSize.sm,
                                leading: const Icon(AppIcons.edit, size: 16),
                                onPressed: () =>
                                    AddEditLenderDialog.show(context, lender: l),
                                child: const Text('Edit'),
                              ),
                              if (!widget.showAppBar)
                                _buildOverflow(context, ref, data, l),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const Gap(AppTokens.space16),
              AppGlassCard(
                padding: const EdgeInsets.all(AppTokens.space16),
                borderColor: semantic.partyBorder(isBorrower: false),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: AppFlowPill(
                        label: 'MONEY BORROWED · TO PAY',
                        icon: AppIcons.trendingDown,
                        backgroundColor: semantic.lenderContainer,
                        foregroundColor: semantic.lenderAccent,
                      ),
                    ),
                    const Gap(AppTokens.space12),
                    Text(
                      'Total due to lender today',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const Gap(2),
                    Text(
                      formatCurrency(data.activeTotalDue),
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: semantic.lenderAccent,
                        fontFeatures: AppTokens.tabularFigures,
                      ),
                    ),
                    const Gap(AppTokens.space12),
                    AppKpiGrid(
                      items: [
                        AppKpiTileData(
                          label: AppText.pdfFooterActiveRecordsLabel,
                          value: '${data.activeCount}',
                        ),
                        AppKpiTileData(
                          label: 'Principal borrowed',
                          value: formatCurrency(data.activePrincipal),
                        ),
                        AppKpiTileData(
                          tileKey: const Key('lender_detail_total_interest'),
                          label: 'Interest payable',
                          value: formatCurrency(data.activeInterest),
                          valueColor: semantic.amber,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const Gap(AppTokens.space16),
              Wrap(
                spacing: AppTokens.space8,
                runSpacing: AppTokens.space4,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    'Records (${data.rows.length})',
                    style: theme.textTheme.titleMedium,
                  ),
                  if (data.rows.length > 1)
                    FilterChip(
                      key: const Key('lender_detail_sort_chip'),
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
                ],
              ),
              const Gap(AppTokens.space8),
              if (orderedRows.isEmpty)
                const Text(AppText.emptyLedger)
              else
                for (final row in orderedRows) ...[
                  _buildRecordRowCard(
                    context,
                    lender: l,
                    row: row,
                    theme: theme,
                    semantic: semantic,
                  ),
                  const Gap(AppTokens.space8),
                ],
            ],
          ),
        ),
      );
    }

    if (!widget.showAppBar) {
      return buildBody();
    }

    return Scaffold(
      appBar: AppBar(
        leading: const AppBackButton(),
        title: const Text('Lender Detail'),
        actions: [
          if (loadedData != null && lender != null)
            _buildOverflow(context, ref, loadedData, lender),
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
      body: AppCanvasBackdrop(
        child: SafeArea(
          top: false,
          bottom: false,
          child: buildBody(),
        ),
      ),
    );
  }

  Widget _buildRecordRowCard(
    BuildContext context, {
    required Lender lender,
    required LenderRecordRowData row,
    required ThemeData theme,
    required AppSemanticColors semantic,
  }) {
    final rec = row.record;
    final fin = row.financials;
    final labels = RecordLabels.forType(rec.type);
    final isActive = rec.status == RecordStatus.active;
    final String dateSpanSuffix;
    if (!isActive) {
      dateSpanSuffix = rec.settledDate != null
          ? ' → ${AppText.statusSettled} ${formatDate(rec.settledDate!)}'
          : ' → ${AppText.statusSettled}';
    } else if (rec.endDate != null) {
      dateSpanSuffix = ' → Ends ${formatDate(rec.endDate!)}';
    } else {
      dateSpanSuffix = ' → Ongoing';
    }

    return RepaintBoundary(
      child: AppGlassCard(
        padding: EdgeInsets.zero,
        borderColor: semantic.amber.withValues(alpha: 0.22),
        child: AppListTile(
          key: ValueKey('lender_record_row_${rec.id}'),
          title: Wrap(
            spacing: AppTokens.space8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                '${lender.name} · ${rec.transactionId}',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              AppStatusBadge(isActive: isActive),
            ],
          ),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (row.linkedBorrowerLabel != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: Text(
                    'Linked borrower: ${row.linkedBorrowerLabel}',
                    key: ValueKey('lender_record_linked_borrower_${rec.id}'),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              Text(
                '${formatDate(rec.startDate)}$dateSpanSuffix · Principal ${formatCurrency(rec.principalAmount)}',
              ),
              Text(
                AppText.formatRecordInterestSummary(
                  interestRateBp: rec.interestRate,
                  monthlyInterest: row.monthlyInterest,
                  interestLabel: labels.interestLabel,
                  totalInterest: fin.totalInterest,
                ),
                key: ValueKey('lender_record_interest_${rec.id}'),
              ),
              Text('${labels.totalDueLabel}: ${formatCurrency(fin.totalDue)}'),
              if (fin.overpaymentAmount > Money.zero)
                Text(
                  '${labels.refundBannerLabel}: ${formatCurrency(fin.overpaymentAmount)}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: semantic.red,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              // Profit label rendered solely from ProfitState (FIX-PROFIT-SCOPE-1)
              switch (row.profitState) {
                InterimProfit(:final amount) => Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: AppBadge(
                      backgroundColor: semantic.greenContainer,
                      foregroundColor: semantic.green,
                      child: Text(
                        '${AppText.profitInterim}: ${formatCurrency(amount)}',
                        key: ValueKey('lender_profit_${rec.id}'),
                      ),
                    ),
                  ),
                NetProfit(:final amount) => Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: AppBadge(
                      backgroundColor: semantic.greenContainer,
                      foregroundColor: semantic.green,
                      child: Text(
                        '${AppText.profitNet}: ${formatCurrency(amount)}',
                        key: ValueKey('lender_profit_${rec.id}'),
                      ),
                    ),
                  ),
                NoProfit() => const SizedBox.shrink(),
              },
            ],
          ),
          trailing: const Icon(AppIcons.arrowForward, size: 18),
          onTap: () => openPush(context, AppRoute.recordDetail(rec.id)),
        ),
      ),
    );
  }
}
