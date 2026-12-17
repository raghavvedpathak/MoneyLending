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
import '../../../core/ui/app_text.dart';
import '../../../core/ui/app_ui.dart';
import '../providers/lender_detail_provider.dart';
import 'add_edit_lender_dialog.dart';

/// Lender Detail screen displaying Lender-record-only history, deal-level `ProfitState`
/// (`Interim Profit` / `Net Profit` with multi-lender deal count / none), overflow
/// "Export statement (PDF)" and "Delete lender" (Step 7, Step 9, D56, D63, D67, D74).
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
    final actions = ref.read(lenderDetailActionsProvider);
    await runGuardedPdfExport(
      context: context,
      isExporting: () => _isExportingPdf,
      setExporting: (busy) {
        if (mounted) setState(() => _isExportingPdf = busy);
      },
      exportTask: () => actions.exportStatement(
        lender: lender,
        records: records,
        businessInfo: businessInfo,
        generatedDate: today,
      ),
      onOpenSavedPdf: actions.openSavedPdf,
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
          title: const Text(AppText.cannotDeleteLenderTitle),
          description: Text(AppText.formatLenderHasRecords(e.recordCount)),
          actions: [
            AppButton(
              onPressed: () => closeAppModal<void>(dialogCtx),
              child: const Text(AppText.actionOk),
            ),
          ],
        ),
      );
    } on Object catch (e) {
      if (!context.mounted) return;
      await showAppDialog<void>(
        context: context,
        builder: (dialogCtx) => AppDialog.alert(
          title: const Text(AppText.errorGenericTitle),
          description: Text(e.toString()),
          actions: [
            AppButton(
              onPressed: () => closeAppModal<void>(dialogCtx),
              child: const Text(AppText.actionOk),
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
        return Center(
          child: Text(AppText.formatLenderPlaceholder(widget.lenderId)),
        );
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
                      radius: AppTokens.radius24,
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
                                leading: const Icon(
                                  AppIcons.edit,
                                  size: AppTokens.iconSizeSmall,
                                ),
                                onPressed: () =>
                                    AddEditLenderDialog.show(context, lender: l),
                                child: const Text(AppText.actionEdit),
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
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const Gap(AppTokens.space2),
                    Text(
                      formatCurrency(data.activeTotalDue),
                      style: theme.textTheme.headlineSmall?.copyWith(
                        color: semantic.lenderAccent,
                        fontFeatures: AppTokens.tabularFigures,
                      ),
                    ),
                    const Gap(AppTokens.space12),
                    AppKpiGrid(
                      items: [
                        AppKpiTileData(
                          label: AppText.pdfFooterActiveRecordsLabel,
                          value: data.activeCount.toString(),
                        ),
                        AppKpiTileData(
                          label: AppText.dashboardPrincipalBorrowedLabel,
                          value: formatCurrency(data.activePrincipal),
                        ),
                        AppKpiTileData(
                          tileKey: const Key('lender_detail_total_interest'),
                          label: AppText.dashboardInterestPayableLabel,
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
                    AppText.formatRecordsHeading(data.rows.length),
                    style: theme.textTheme.titleMedium,
                  ),
                  if (data.rows.length > 1)
                    FilterChip(
                      key: const Key('lender_detail_sort_chip'),
                      avatar: const Icon(
                        AppIcons.history,
                        size: AppTokens.iconSizeSmall,
                      ),
                      label: Text(
                        _newestFirst
                            ? AppText.sortNewestToOldest
                            : AppText.sortOldestToNewest,
                      ),
                      selected: false,
                      onSelected: (_) =>
                          setState(() => _newestFirst = !_newestFirst),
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
        title: const Text(AppText.lenderDetailTitle),
        actions: [
          if (loadedData != null && lender != null)
            _buildOverflow(context, ref, loadedData, lender),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(AppTokens.elevation1),
          child: Divider(
            height: AppTokens.elevation1,
            thickness: AppTokens.elevation1,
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
    final highScale = MediaQuery.textScalerOf(context).scale(14.0) >= 18.0;

    final dueColumn = Column(
      crossAxisAlignment:
          highScale ? CrossAxisAlignment.start : CrossAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: [
        AppMetricCell(
          alignment:
              highScale ? CrossAxisAlignment.start : CrossAxisAlignment.end,
          label: labels.totalDueLabel,
          value: formatCurrency(fin.totalDue),
          valueColor: semantic.lenderAccent,
        ),
        const Gap(AppTokens.space4),
        AppStatusBadge(isActive: isActive),
      ],
    );

    Widget buildProfitFooter(
      String label,
      Money amount,
      int lenderRecordCount,
    ) {
      final isNeg = amount.isNegative;
      final bg = isNeg ? semantic.redContainer : semantic.greenContainer;
      final fg = isNeg ? semantic.red : semantic.green;
      return Padding(
        padding: const EdgeInsets.only(top: AppTokens.space8),
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppTokens.space12,
            vertical: AppTokens.space8,
          ),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(AppTokens.radius8),
            border: Border.all(color: fg.withValues(alpha: 0.25)),
          ),
          child: Row(
            children: [
              Icon(
                isNeg ? AppIcons.trendingDown : AppIcons.trendingUp,
                size: AppTokens.iconSizeSmall,
                color: fg,
              ),
              const Gap(AppTokens.space8),
              Expanded(
                child: Text(
                  AppText.formatLenderDealProfit(
                    label: label,
                    amount: amount,
                    lenderRecordCount: lenderRecordCount,
                  ),
                  key: ValueKey('lender_profit_${rec.id}'),
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: fg,
                    fontFeatures: AppTokens.tabularFigures,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return RepaintBoundary(
      child: AppGlassCard(
        padding: EdgeInsets.zero,
        borderColor: semantic.amber.withValues(alpha: 0.22),
        onTap: () => openPush(context, AppRoute.recordDetail(rec.id)),
        child: Padding(
          key: ValueKey('lender_record_row_${rec.id}'),
          padding: const EdgeInsets.all(AppTokens.space12),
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
                            lender.name,
                            rec.transactionId,
                          ),
                          style: theme.textTheme.titleSmall,
                        ),
                        const Gap(AppTokens.space2),
                        Text(
                          AppText.formatRecordDateSpanPrincipal(
                            startDate: rec.startDate,
                            isActive: isActive,
                            settledDate: rec.settledDate,
                            endDate: rec.endDate,
                            principal: rec.principalAmount,
                          ),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                            fontFeatures: AppTokens.tabularFigures,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (!highScale) ...[
                    const Gap(AppTokens.space12),
                    dueColumn,
                  ],
                ],
              ),
              if (highScale) ...[
                const Gap(AppTokens.space8),
                dueColumn,
              ],
              if (row.linkedBorrowerLabel != null) ...[
                const Gap(AppTokens.space8),
                Material(
                  color: theme.colorScheme.primaryContainer
                      .withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(AppTokens.radius8),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(AppTokens.radius8),
                    onTap: rec.linkedRecordId == null
                        ? null
                        : () => openPush(
                              context,
                              AppRoute.recordDetail(rec.linkedRecordId!),
                            ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppTokens.space8,
                        vertical: AppTokens.space6,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            AppIcons.link,
                            size: AppTokens.iconSizeSmall,
                            color: theme.colorScheme.onPrimaryContainer,
                          ),
                          const Gap(AppTokens.space6),
                          Expanded(
                            child: Text(
                              AppText.formatLinkedBorrowerLine(
                                row.linkedBorrowerLabel!,
                              ),
                              key: ValueKey(
                                'lender_record_linked_borrower_${rec.id}',
                              ),
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: theme.colorScheme.onPrimaryContainer,
                              ),
                            ),
                          ),
                          if (rec.linkedRecordId != null) ...[
                            const Gap(AppTokens.space4),
                            Icon(
                              AppIcons.openInNew,
                              size: AppTokens.iconSizeSmall,
                              color: theme.colorScheme.onPrimaryContainer,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ],
              const Gap(AppTokens.space8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppTokens.space12,
                  vertical: AppTokens.space8,
                ),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(AppTokens.radius12),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        AppText.formatRecordInterestSummary(
                          interestRateBp: rec.interestRate,
                          monthlyInterest: row.monthlyInterest,
                          interestLabel: labels.interestLabel,
                          totalInterest: fin.totalInterest,
                        ),
                        key: ValueKey('lender_record_interest_${rec.id}'),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          fontFeatures: AppTokens.tabularFigures,
                        ),
                      ),
                    ),
                    const Gap(AppTokens.space8),
                    Icon(
                      AppIcons.arrowForward,
                      size: AppTokens.iconSizeSmall,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ],
                ),
              ),
              if (row.showRefundBanner) ...[
                const Gap(AppTokens.space8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppTokens.space12,
                    vertical: AppTokens.space6,
                  ),
                  decoration: BoxDecoration(
                    color: semantic.redContainer,
                    borderRadius: BorderRadius.circular(AppTokens.radius8),
                  ),
                  child: Text(
                    AppText.formatLabelAmount(
                      labels.refundBannerLabel,
                      fin.overpaymentAmount,
                    ),
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: semantic.red,
                    ),
                  ),
                ),
              ] else if (row.showFullySettledBanner) ...[
                const Gap(AppTokens.space8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppTokens.space12,
                    vertical: AppTokens.space6,
                  ),
                  decoration: BoxDecoration(
                    color: semantic.greenContainer,
                    borderRadius: BorderRadius.circular(AppTokens.radius8),
                  ),
                  child: Text(
                    AppText.bannerFullySettled,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: semantic.green,
                    ),
                  ),
                ),
              ],
              // Deal-level profit rendered solely from ProfitState (§3.4, D74)
              switch (row.profitState) {
                InterimProfit(:final amount, :final lenderRecordCount) =>
                  buildProfitFooter(
                    AppText.profitInterim,
                    amount,
                    lenderRecordCount,
                  ),
                NetProfit(:final amount, :final lenderRecordCount) =>
                  buildProfitFooter(
                    AppText.profitNet,
                    amount,
                    lenderRecordCount,
                  ),
                NoProfit() => const SizedBox.shrink(),
              },
            ],
          ),
        ),
      ),
    );
  }
}
