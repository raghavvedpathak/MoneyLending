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
import '../../../core/domain/record_type.dart';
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
  bool _activeOnly = false;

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
      final baseRows =
          _newestFirst ? data.rows : data.rows.reversed.toList();
      final visibleRows = _activeOnly
          ? [for (final r in baseRows) if (r.record.status.isActive) r]
          : baseRows;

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
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                              if (l.institutionDetails != null &&
                                  l.institutionDetails!.trim().isNotEmpty) ...[
                                const Gap(AppTokens.space4),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      AppIcons.business,
                                      size: AppTokens.iconSizeSmall,
                                      color: theme.colorScheme.onSurfaceVariant,
                                    ),
                                    const Gap(AppTokens.space6),
                                    Flexible(
                                      child: Text(l.institutionDetails!),
                                    ),
                                  ],
                                ),
                              ],
                              if (l.phone != null &&
                                  l.phone!.trim().isNotEmpty) ...[
                                const Gap(AppTokens.space2),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      AppIcons.phone,
                                      size: AppTokens.iconSizeSmall,
                                      color: theme.colorScheme.onSurfaceVariant,
                                    ),
                                    const Gap(AppTokens.space6),
                                    Flexible(child: Text(l.phone!)),
                                  ],
                                ),
                              ],
                            ],
                          ),
                          Wrap(
                            spacing: AppTokens.space8,
                            runSpacing: AppTokens.space8,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              AppButton(
                                key: const Key('lender_detail_new_record_btn'),
                                size: AppButtonSize.sm,
                                leading: const Icon(
                                  AppIcons.add,
                                  size: AppTokens.iconSizeSmall,
                                ),
                                onPressed: () => showNewRecordFixedTypeSheet(
                                  context,
                                  fixedType: RecordType.lender,
                                  initialPartyId: l.id,
                                ),
                                child: const Text(AppText.actionBorrowMoney),
                              ),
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
                    AppText.formatRecordsHeading(visibleRows.length),
                    style: theme.textTheme.titleMedium,
                  ),
                  Wrap(
                    spacing: AppTokens.space6,
                    runSpacing: AppTokens.space4,
                    children: [
                      if (data.rows.length > 1)
                        FilterChip(
                          key: const Key('lender_detail_sort_chip'),
                          avatar: const Icon(
                            AppIcons.sort,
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
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppTokens.space6,
                            vertical: AppTokens.space2,
                          ),
                          labelPadding: const EdgeInsets.symmetric(
                            horizontal: AppTokens.space4,
                          ),
                        ),
                      if (data.rows.isNotEmpty)
                        FilterChip(
                          key: const Key('lender_detail_active_only_chip'),
                          label: const Text(AppText.filterActiveOnly),
                          selected: _activeOnly,
                          onSelected: (_) =>
                              setState(() => _activeOnly = !_activeOnly),
                          showCheckmark: false,
                          visualDensity: VisualDensity.compact,
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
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
                ],
              ),
              const Gap(AppTokens.space8),
              if (visibleRows.isEmpty)
                AppGlassCard(
                  tonal: true,
                  padding: const EdgeInsets.all(AppTokens.space16),
                  child: Column(
                    children: [
                      Text(
                        _activeOnly
                            ? AppText.emptyDashboard
                            : AppText.emptyLedger,
                      ),
                      if (_activeOnly) ...[
                        const Gap(AppTokens.space8),
                        AppButton.tonal(
                          size: AppButtonSize.sm,
                          onPressed: () => setState(() => _activeOnly = false),
                          child: const Text(AppText.actionClearFilters),
                        ),
                      ],
                    ],
                  ),
                )
              else
                for (final row in visibleRows) ...[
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
    final colors = theme.colorScheme;
    final highScale =
        MediaQuery.textScalerOf(context).scale(AppTokens.space12) >
            AppTokens.space16 + AppTokens.space2;

    final String endSpanText;
    if (!isActive) {
      endSpanText = rec.settledDate != null && rec.settledDate != rec.startDate
          ? AppText.formatLedgerSpanDate(rec.settledDate!)
          : AppText.ledgerSpanSettled;
    } else if (rec.endDate != null) {
      endSpanText = AppText.formatLedgerSpanEnds(rec.endDate!);
    } else {
      endSpanText = AppText.ledgerSpanOngoing;
    }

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
        borderColor: row.isPastEndDate
            ? colors.error.withValues(alpha: 0.4)
            : semantic.partyBorder(
                isBorrower: false,
                alpha: isActive ? 0.28 : 0.16,
              ),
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
                        const Gap(AppTokens.space4),
                        Wrap(
                          spacing: AppTokens.space6,
                          runSpacing: AppTokens.space4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            AppStatusBadge(isActive: isActive),
                            if (row.isPastEndDate)
                              AppBadge(
                                key: ValueKey(
                                  'lender_record_overdue_${rec.id}',
                                ),
                                backgroundColor: colors.errorContainer,
                                foregroundColor: colors.error,
                                child: const Text(
                                  AppText.badgePastEndDateShort,
                                ),
                              ),
                          ],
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
                  color: colors.primaryContainer.withValues(alpha: 0.45),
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
                        horizontal: AppTokens.space10,
                        vertical: AppTokens.space6,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            AppIcons.link,
                            size: AppTokens.iconSizeSmall,
                            color: colors.onPrimaryContainer,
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
                                color: colors.onPrimaryContainer,
                              ),
                            ),
                          ),
                          if (rec.linkedRecordId != null) ...[
                            const Gap(AppTokens.space4),
                            Icon(
                              AppIcons.openInNew,
                              size: AppTokens.iconSizeSmall,
                              color: colors.onPrimaryContainer,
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
                  vertical: AppTokens.space10,
                ),
                decoration: BoxDecoration(
                  color: colors.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(AppTokens.radius12),
                  border: Border.all(
                    color: colors.outlineVariant.withValues(alpha: 0.45),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: AppTokens.space12,
                      runSpacing: AppTokens.space4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              AppIcons.calendar,
                              size: AppTokens.iconSizeSmall,
                              color: colors.onSurfaceVariant,
                            ),
                            const Gap(AppTokens.space4),
                            Flexible(
                              child: Text(
                                formatDate(rec.startDate),
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: colors.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ],
                        ),
                        Text(
                          endSpanText,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: row.isPastEndDate
                                ? colors.error
                                : colors.onSurfaceVariant,
                          ),
                        ),
                        if (row.period != null)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                AppIcons.schedule,
                                size: AppTokens.iconSizeSmall,
                                color: colors.primary,
                              ),
                              const Gap(AppTokens.space4),
                              Flexible(
                                child: Text(
                                  AppText.formatLedgerPeriodSummary(
                                    row.period!,
                                  ),
                                  key: ValueKey(
                                    'lender_record_period_${rec.id}',
                                  ),
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    color: colors.primary,
                                    fontFeatures: AppTokens.tabularFigures,
                                  ),
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                    const Gap(AppTokens.space6),
                    Wrap(
                      spacing: AppTokens.space16,
                      runSpacing: AppTokens.space4,
                      children: [
                        Text(
                          AppText.formatPrincipalSummary(row.totalPrincipal),
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: colors.onSurface,
                            fontFeatures: AppTokens.tabularFigures,
                          ),
                        ),
                        if (row.hasPaid)
                          Text(
                            AppText.formatPaidSummary(row.totalPaid),
                            key: ValueKey('lender_record_paid_${rec.id}'),
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: semantic.green,
                              fontFeatures: AppTokens.tabularFigures,
                            ),
                          ),
                      ],
                    ),
                    const Gap(AppTokens.space4),
                    Row(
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
                              color: colors.onSurfaceVariant,
                              fontFeatures: AppTokens.tabularFigures,
                            ),
                          ),
                        ),
                        const Gap(AppTokens.space8),
                        Icon(
                          AppIcons.arrowForward,
                          size: AppTokens.iconSizeSmall,
                          color: colors.onSurfaceVariant,
                        ),
                      ],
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
