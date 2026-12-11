import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/domain/enums.dart';
import '../../../core/domain/ledger_record.dart';
import '../../../core/domain/money.dart';
import '../../../core/format/format.dart';
import '../../../core/navigation/app_route.dart';
import '../../../core/navigation/navigation_helpers.dart';
import '../../../core/ui/app_ui.dart';
import '../providers/record_detail_provider.dart';
import 'add_edit_record_sheet.dart';
import 'payment_delete_helper.dart';
import 'payment_modal.dart';
import 'settle_dialog.dart';

/// Full Record Detail screen (§Step 7, Step 9, D70, R67-2, R68-1, R67-1, R66-1, R617-1).
class RecordDetailScreen extends ConsumerStatefulWidget {
  final String recordId;
  final bool showAppBar;

  const RecordDetailScreen({
    super.key,
    required this.recordId,
    this.showAppBar = true,
  });

  @override
  ConsumerState<RecordDetailScreen> createState() => _RecordDetailScreenState();
}

class _RecordDetailScreenState extends ConsumerState<RecordDetailScreen> {
  bool _isExportingPdf = false;

  Future<void> _showMessageDialog(
    BuildContext context, {
    required String title,
    required String message,
  }) {
    return showAppDialog<void>(
      context: context,
      builder: (dialogCtx) => AppDialog.alert(
        title: Text(title),
        description: Text(message),
        actions: [
          AppButton(
            onPressed: () => closeAppModal<void>(dialogCtx),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  Future<void> _handleReopen(
    BuildContext context,
    LedgerRecord record,
  ) async {
    final confirmed = await showAppDialog<bool>(
      context: context,
      builder: (dialogCtx) => AppDialog.alert(
        title: const Text(AppText.actionReopen),
        description:
            Text(AppText.formatReopenRecordDialog(record.transactionId)),
        actions: [
          AppButton.ghost(
            key: const Key('reopen_cancel_btn'),
            onPressed: () => closeAppModal<bool>(dialogCtx, false),
            child: const Text(AppText.actionCancel),
          ),
          AppButton(
            key: const Key('reopen_confirm_btn'),
            onPressed: () => closeAppModal<bool>(dialogCtx, true),
            child: const Text(AppText.actionReopen),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    final err = await ref
        .read(recordDetailNotifierProvider(record.id).notifier)
        .reopen(record);
    if (err != null && context.mounted) {
      await _showMessageDialog(
        context,
        title: 'Cannot reopen record',
        message: err,
      );
    }
  }

  Future<void> _handleDeleteRecord(
    BuildContext context,
    LedgerRecord record,
  ) async {
    final notifier =
        ref.read(recordDetailNotifierProvider(record.id).notifier);
    final attempt = await notifier.requestDelete(record);
    if (!context.mounted) return;

    switch (attempt) {
      case RecordDeleteSuccess():
        _navigateAfterDelete(context);
      case RecordDeleteFailure(:final message):
        await _showMessageDialog(
          context,
          title: 'Cannot delete record',
          message: message,
        );
      case RecordDeleteNeedsConfirmation(:final confirmation):
        final confirmed = await showAppDialog<bool>(
          context: context,
          builder: (dialogCtx) => AppDialog.alert(
            title: const Text(AppText.dialogDeleteRecordTitle),
            description: Text(
              AppText.formatDeleteRecordConfirmation(
                confirmation.paymentCount,
                confirmation.linkedCount,
              ),
            ),
            actions: [
              AppButton.ghost(
                key: const Key('force_delete_record_cancel_btn'),
                onPressed: () => closeAppModal<bool>(dialogCtx, false),
                child: const Text(AppText.actionCancel),
              ),
              AppButton.destructive(
                key: const Key('force_delete_record_confirm_btn'),
                onPressed: () => closeAppModal<bool>(dialogCtx, true),
                child: const Text(AppText.actionDelete),
              ),
            ],
          ),
        );
        if (confirmed != true || !context.mounted) {
          notifier.clearDeleteConfirmation();
          return;
        }
        final forceRes = await notifier.confirmForceDelete(record);
        if (!context.mounted) return;
        switch (forceRes) {
          case RecordDeleteSuccess():
            _navigateAfterDelete(context);
          case RecordDeleteFailure(:final message):
            await _showMessageDialog(
              context,
              title: 'Cannot delete record',
              message: message,
            );
          case RecordDeleteNeedsConfirmation():
            break;
        }
    }
  }

  void _navigateAfterDelete(BuildContext context) {
    if (widget.showAppBar && Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    } else {
      GoRouter.of(context).go(AppRoute.ledger.path);
    }
  }

  Future<void> _handleSettle(
    BuildContext context,
    RecordDetailViewData viewData,
  ) async {
    final settledRecord = await SettleDialog.show(
      context,
      record: viewData.record,
      today: viewData.today,
    );
    if (settledRecord == null || !context.mounted) return;
    showAppToast(
      context,
      message: AppText.recordSettledMessage,
      actionLabel: AppText.actionPrintReceipt,
      actionKey: const Key('post_settle_print_receipt_btn'),
      onAction: () => _handlePrintSettlementReceipt(
        context,
        settledRecord,
        viewData: viewData,
      ),
    );
  }

  Future<void> _handlePrintSettlementReceipt(
    BuildContext context,
    LedgerRecord settledRecord, {
    required RecordDetailViewData viewData,
  }) async {
    await runGuardedPdfExport(
      context: context,
      ref: ref,
      isExporting: () => _isExportingPdf,
      setExporting: (busy) {
        if (mounted) setState(() => _isExportingPdf = busy);
      },
      businessInfo: viewData.businessInfo,
      today: viewData.today,
      exportTask: (service, bizInfo, date) {
        return service.exportSettlementReceipt(
          record: settledRecord,
          borrower: viewData.borrower,
          lender: viewData.lender,
          businessInfo: bizInfo,
          generatedDate: date,
        );
      },
    );
  }

  Widget _buildOverflowMenu(
    BuildContext context,
    RecordDetailViewData viewData,
  ) {
    final record = viewData.record;
    final today = viewData.today;
    final isActive = record.status == RecordStatus.active;
    return AppOverflowMenu(
      buttonKey: const Key('record_detail_overflow_btn'),
      items: [
        if (isActive) ...[
          AppOverflowItem(
            key: const Key('record_detail_payment_menu_item'),
            label: AppText.actionAddPayment,
            icon: AppIcons.add,
            onPressed: () =>
                PaymentModal.show(context, record: record, today: today),
          ),
          AppOverflowItem(
            key: const Key('record_detail_settle_menu_item'),
            label: AppText.actionSettle,
            icon: AppIcons.check,
            onPressed: () => _handleSettle(context, viewData),
          ),
        ] else ...[
          AppOverflowItem(
            key: const Key('record_detail_reopen_menu_item'),
            label: AppText.actionReopen,
            icon: AppIcons.history,
            onPressed: () => _handleReopen(context, record),
          ),
          AppOverflowItem(
            key: const Key('record_detail_settlement_receipt_menu_item'),
            label: AppText.actionSettlementReceiptPdf,
            icon: AppIcons.pdf,
            onPressed: () {
              if (!_isExportingPdf) {
                _handlePrintSettlementReceipt(
                  context,
                  record,
                  viewData: viewData,
                );
              }
            },
          ),
        ],
        AppOverflowItem(
          key: const Key('record_detail_delete_menu_item'),
          label: AppText.actionDelete,
          icon: AppIcons.delete,
          destructive: true,
          onPressed: () => _handleDeleteRecord(context, record),
        ),
      ],
    );
  }

  Widget _buildInlineActionBar(
    BuildContext context,
    RecordDetailViewData viewData,
  ) {
    final record = viewData.record;
    final today = viewData.today;
    return Wrap(
      spacing: AppTokens.space8,
      runSpacing: AppTokens.space8,
      children: [
        if (record.status.isActive) ...[
          AppButton(
            key: const Key('record_detail_add_payment_btn'),
            size: AppButtonSize.sm,
            onPressed: () => PaymentModal.show(
              context,
              record: record,
              today: today,
            ),
            leading: const Icon(AppIcons.add, size: 16),
            child: const Text(
              AppText.actionAddPayment,
              softWrap: true,
              textAlign: TextAlign.center,
            ),
          ),
          AppButton.outline(
            key: const Key('record_detail_settle_btn'),
            size: AppButtonSize.sm,
            onPressed: () => _handleSettle(context, viewData),
            leading: const Icon(AppIcons.check, size: 16),
            child: const Text(
              AppText.actionSettle,
              softWrap: true,
              textAlign: TextAlign.center,
            ),
          ),
        ] else ...[
          AppButton.outline(
            key: const Key('record_detail_reopen_btn'),
            size: AppButtonSize.sm,
            onPressed: () => _handleReopen(context, record),
            leading: const Icon(AppIcons.history, size: 16),
            child: const Text(
              AppText.actionReopen,
              softWrap: true,
              textAlign: TextAlign.center,
            ),
          ),
          AppButton(
            key: const Key('record_detail_settlement_receipt_btn'),
            size: AppButtonSize.sm,
            onPressed: _isExportingPdf
                ? null
                : () => _handlePrintSettlementReceipt(
                      context,
                      record,
                      viewData: viewData,
                    ),
            leading: const Icon(AppIcons.pdf, size: 16),
            child: const Text(
              AppText.actionSettlementReceiptPdf,
              softWrap: true,
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    // Keep autoDispose action notifier mounted for the lifetime of this screen.
    ref.watch(recordDetailNotifierProvider(widget.recordId));
    final viewState = ref.watch(recordDetailViewProvider(widget.recordId));
    final photoStore = ref.watch(recordDetailPhotoStoreProvider);
    final theme = Theme.of(context);
    final colors = context.appColors;

    final viewData = switch (viewState) {
      UiSuccess(:final data) => data,
      _ => null,
    };
    final record = viewData?.record;
    final canEdit = record != null && record.status == RecordStatus.active;
    final useStickyBottomActions =
        widget.showAppBar && record != null && record.status.isActive;

    Widget buildBody() {
      switch (viewState) {
        case UiLoading():
          return const Center(child: CircularProgressIndicator());
        case UiError(:final message):
          return Center(child: Text(message));
        case UiSuccess(:final data):
          if (data == null) {
            return Center(child: Text('Record: ${widget.recordId}'));
          }

          final record = data.record;
          final labels = RecordLabels.forType(record.type);
          final fin = data.financials;
          final summary = data.summary;
          final monthlyInterest = summary.monthlyInterest;
          final interestPeriodLabel = data.interestPeriodLabel;
          final lifetimeTotal = summary.totalObligation;
          final lenders = data.lendersById;
          final linkedBorrowerRec = data.linkedBorrowerRecord;
          final linkedBorrower = data.linkedBorrower;
          final linkedLenderRecords = data.linkedLenderRecords;
          final partyLabel = data.partyLabel;
          final partyTargetRoute = data.partyTargetRoute;
          final custody = data.custody;
          final liveItemValues = data.liveItemValues;
          final totalCollateralToday = data.totalCollateralToday;
          final auditRows = data.auditRows;
          final isActive = record.status == RecordStatus.active;

      return SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          AppTokens.space16,
          AppTokens.space12,
          AppTokens.space16,
          (useStickyBottomActions ? 0 : MediaQuery.paddingOf(context).bottom) +
              AppTokens.space24,
        ),
        child: ContentFrame(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Inline header for two-pane right pane (when showAppBar is false)
              if (!widget.showAppBar)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppTokens.space12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${record.transactionId} · $partyLabel',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      if (canEdit)
                        AppButton.outline(
                          key: const Key('record_detail_edit_btn'),
                          size: AppButtonSize.sm,
                          onPressed: () => AddEditRecordBottomSheet.show(
                            context,
                            recordId: record.id,
                          ),
                          leading: const Icon(AppIcons.edit, size: 16),
                          child: const Text('Edit'),
                        ),
                      _buildOverflowMenu(context, data),
                    ],
                  ),
                ),

              // Hero Summary Header Card
              AppGlassCard(
                padding: const EdgeInsets.all(AppTokens.space16),
                borderColor: colors.partyBorder(
                  isBorrower: record.type.isBorrower,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: AppTokens.space8,
                      runSpacing: AppTokens.space4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        AppFlowPill(
                          label: record.type.isBorrower
                              ? 'COLLECT FROM BORROWER'
                              : 'PAY TO LENDER',
                          icon: record.type.isBorrower
                              ? AppIcons.trendingUp
                              : AppIcons.trendingDown,
                          backgroundColor: colors.partyContainer(
                            isBorrower: record.type.isBorrower,
                          ),
                          foregroundColor: colors.partyAccent(
                            isBorrower: record.type.isBorrower,
                          ),
                        ),
                        Text(
                          record.transactionId,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        AppStatusBadge(isActive: isActive),
                      ],
                    ),
                    const Gap(AppTokens.space8),
                    if (partyTargetRoute != null)
                      InkWell(
                        borderRadius: BorderRadius.circular(AppTokens.radius8),
                        onTap: () => openPush(context, partyTargetRoute),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              record.type.isBorrower
                                  ? AppIcons.borrowers
                                  : AppIcons.lenders,
                              size: 16,
                              color: colors.partyAccent(
                                isBorrower: record.type.isBorrower,
                              ),
                            ),
                            const Gap(AppTokens.space6),
                            Flexible(
                              child: Text(
                                partyLabel,
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const Gap(4),
                            Icon(
                              AppIcons.arrowForward,
                              size: 16,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ],
                        ),
                      )
                    else
                      Text(
                        partyLabel,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    const Gap(AppTokens.space12),
                    Text(
                      record.status.isSettled
                          ? 'Balance at Settlement'
                          : 'Current Balance',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const Gap(2),
                    Text(
                      formatCurrency(fin.totalDue),
                      style: theme.textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        fontFeatures: AppTokens.tabularFigures,
                        color: colors.partyAccent(
                          isBorrower: record.type.isBorrower,
                        ),
                      ),
                    ),
                    const Gap(AppTokens.space12),
                    Wrap(
                      spacing: AppTokens.space8,
                      runSpacing: AppTokens.space6,
                      children: [
                        AppBadge.secondary(
                          child: Text(
                            '${labels.dateLabel}: ${formatDate(record.startDate)}',
                          ),
                        ),
                        if (summary.interestStopsOn case final stopsOn?)
                          AppBadge.secondary(
                            child: Text(
                              AppText.formatInterestStopsOn(stopsOn),
                              key: const Key('record_detail_end_date_text'),
                            ),
                          ),
                        if (record.status.isSettled &&
                            record.settledDate != null)
                          AppBadge(
                            backgroundColor: colors.greenContainer,
                            foregroundColor: colors.green,
                            child: Text(
                              'Settled on ${formatDate(record.settledDate!)}',
                              key: const Key('record_detail_settled_date_text'),
                            ),
                          ),
                      ],
                    ),
                    if (linkedBorrowerRec != null) ...[
                      const Gap(AppTokens.space8),
                      AppButton.outline(
                        key: const Key('record_detail_linked_borrower_btn'),
                        size: AppButtonSize.sm,
                        leading: const Icon(AppIcons.link, size: 16),
                          onPressed: () {
                            final target = AppRoute.recordDetail(linkedBorrowerRec.id);
                            if (widget.showAppBar) {
                              openPush(context, target);
                            } else {
                              openDetail(context, target);
                            }
                          },
                        child: Text(
                          'Linked borrower: ${linkedBorrower?.name ?? AppText.emptyValueDash} · ${linkedBorrowerRec.transactionId}',
                          softWrap: true,
                        ),
                      ),
                    ],
                    if (linkedLenderRecords.isNotEmpty) ...[
                      const Gap(AppTokens.space8),
                      Wrap(
                        spacing: AppTokens.space8,
                        runSpacing: AppTokens.space6,
                        children: [
                          for (final lRec in linkedLenderRecords)
                            AppButton.outline(
                              key: ValueKey('record_detail_linked_lender_${lRec.id}'),
                              size: AppButtonSize.sm,
                              leading: const Icon(AppIcons.link, size: 16),
                              onPressed: () {
                                final target = AppRoute.recordDetail(lRec.id);
                                if (widget.showAppBar) {
                                  openPush(context, target);
                                } else {
                                  openDetail(context, target);
                                }
                              },
                              child: Text(
                                'Linked lender: ${lenders[lRec.lenderId]?.name ?? AppText.emptyValueDash} · ${lRec.transactionId}',
                                softWrap: true,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),

              if (fin.overpaymentAmount > Money.zero) ...[
                const Gap(AppTokens.space8),
                AppGlassCard(
                  key: const Key('record_detail_refund_banner'),
                  tintColor: colors.redContainer,
                  borderColor: colors.red,
                  padding: const EdgeInsets.all(AppTokens.space12),
                  child: Row(
                    children: [
                      Icon(
                        AppIcons.warning,
                        color: colors.red,
                        size: AppTokens.iconSizeSmall,
                      ),
                      const Gap(AppTokens.space8),
                      Expanded(
                        child: Text(
                          '${labels.refundBannerLabel}: ${formatCurrency(fin.overpaymentAmount)}',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: colors.red,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ] else if (record.status.isActive &&
                  fin.totalDue == Money.zero) ...[
                const Gap(AppTokens.space8),
                AppGlassCard(
                  key: const Key('record_detail_fully_settled_banner'),
                  tintColor: colors.greenContainer,
                  borderColor: colors.green,
                  padding: const EdgeInsets.all(AppTokens.space12),
                  child: Text(
                    AppText.bannerFullySettled,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colors.green,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],

              const Gap(AppTokens.space12),

              // Financials Summary Block (above collateral items; R67-2, R68-1, FIX-FINANCIALS-BREAKDOWN-1)
              AppGlassSection(
                key: const Key('record_detail_financials_summary'),
                title: 'Financials Summary',
                icon: AppIcons.ledger,
                iconBackgroundColor: colors.amberContainer,
                iconForegroundColor: colors.amber,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _RepaymentProgressStrip(
                      pct: data.repaymentProgressPct,
                      isSettled: record.status.isSettled,
                    ),
                    const Gap(AppTokens.space12),
                    _SummaryRow(
                      label: labels.amountLabel,
                      value: formatCurrency(record.principalAmount),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Text(
                        AppText.formatInterestPerMonth(
                          record.interestRate,
                          monthlyInterest,
                        ),
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                    _SummaryRow(
                      label: labels.interestLabel,
                      value: formatCurrency(fin.totalInterest),
                      subtitle: interestPeriodLabel,
                    ),
                    _SummaryRow(
                      label: labels.receivedLabel,
                      value: formatCurrency(fin.totalPaid),
                      subtitle:
                          'Interest ${formatCurrency(fin.interestPaid)} · Principal ${formatCurrency(fin.principalPaid)}',
                    ),
                    _SummaryRow(
                      label: labels.totalDueLabel,
                      value: formatCurrency(fin.totalDue),
                      subtitle:
                          'Interest ${formatCurrency(fin.outstandingInterest)} · Principal ${formatCurrency(fin.outstandingPrincipal)}',
                      emphasize: true,
                    ),
                    _SummaryRow(
                      label: AppText.financialsTotalLifetime,
                      value: formatCurrency(lifetimeTotal),
                    ),
                    if (record.status == RecordStatus.settled &&
                        fin.totalDue > Money.zero)
                      _SummaryRow(
                        label: AppText.badgeWrittenOffAtSettlement,
                        value: formatCurrency(fin.totalDue),
                      ),
                  ],
                ),
              ),

              if (!useStickyBottomActions) ...[
                const Gap(AppTokens.space12),
                _buildInlineActionBar(context, data),
              ],
              const Gap(AppTokens.space16),

              // Collateral Items (with live Value today & Total collateral value today)
              if (record.items.isNotEmpty) ...[
                Text(
                  'Collateral Items (${record.items.length})',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Gap(AppTokens.space8),
                for (final item in record.items) ...[
                  AppGlassCard(
                    padding: const EdgeInsets.all(AppTokens.space12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                item.name,
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const Gap(AppTokens.space8),
                            AppBadge(child: Text(item.itemCategory)),
                          ],
                        ),
                        if (item.description != null &&
                            item.description!.isNotEmpty) ...[
                          const Gap(4),
                          Text(
                            item.description!,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                        const Gap(AppTokens.space8),
                        Wrap(
                          spacing: AppTokens.space6,
                          runSpacing: AppTokens.space6,
                          children: [
                            AppBadge.secondary(
                              child: Text('${formatWeight(item.weightMg)} g'),
                            ),
                            AppBadge.secondary(
                              child: Text('${formatRate(item.purityBp)}%'),
                            ),
                            AppBadge.secondary(
                              child: Text(
                                'At lending: ${formatCurrency(item.itemValue)}',
                              ),
                            ),
                            AppBadge.secondary(
                              child: Text(
                                'Lendable: ${formatCurrency(item.lendableAmount)}',
                              ),
                            ),
                          ],
                        ),
                        const Gap(AppTokens.space8),
                        Text(
                          'Value today: ${liveItemValues[item.id] != null ? formatCurrency(liveItemValues[item.id]!) : AppText.emptyValueDash}',
                          key: ValueKey('item_live_value_${item.id}'),
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            fontFeatures: AppTokens.tabularFigures,
                          ),
                        ),
                        if (liveItemValues[item.id] == null)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              AppText.formatRateMissingChip(item.itemCategory),
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colors.red,
                              ),
                            ),
                          ),
                        if (custody.activeHoldingsByItemId[item.id]
                            case final holding?) ...[
                          const Gap(AppTokens.space8),
                          AppButton.outline(
                            key: ValueKey('out_on_pledge_${item.id}'),
                            size: AppButtonSize.sm,
                            leading: const Icon(AppIcons.lock, size: 16),
                            onPressed: () {
                              final target = AppRoute.recordDetail(
                                holding.holdingRecordId,
                              );
                              if (widget.showAppBar) {
                                openPush(context, target);
                              } else {
                                openDetail(context, target);
                              }
                            },
                            child: const Text(
                              AppText.chipOutOnPledge,
                              softWrap: true,
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ],
                        if (custody.repledgedSourcesByItemId[item.id]
                            case final source?) ...[
                          const Gap(AppTokens.space8),
                          AppButton.outline(
                            key: ValueKey('repledged_from_${item.id}'),
                            size: AppButtonSize.sm,
                            leading: const Icon(AppIcons.link, size: 16),
                            onPressed: () {
                              final target = AppRoute.recordDetail(
                                source.sourceRecordId,
                              );
                              if (widget.showAppBar) {
                                openPush(context, target);
                              } else {
                                openDetail(context, target);
                              }
                            },
                            child: Text(
                              AppText.formatRepledgedFrom(
                                source.sourceTransactionId,
                                source.borrowerName,
                              ),
                              softWrap: true,
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ],
                        if (item.images.isNotEmpty) ...[
                          const Gap(AppTokens.space8),
                          Wrap(
                            spacing: AppTokens.space8,
                            children: [
                              for (int idx = 0; idx < item.images.length; idx++)
                                InkWell(
                                  key: ValueKey(
                                    'record_detail_item_thumb_${item.id}_$idx',
                                  ),
                                  borderRadius: BorderRadius.circular(
                                    AppTokens.radius8,
                                  ),
                                  onTap: () => FullScreenPhotoViewer.show(
                                    context,
                                    photoStore: photoStore,
                                    relativePaths: [
                                      for (final img in item.images) img.file,
                                    ],
                                    initialIndex: idx,
                                    title: item.name,
                                    lockedProvider: photoViewerLockedProvider,
                                    onEnforceSecure: ref.read(
                                      enforcePhotoViewerSecureProvider,
                                    ),
                                  ),
                                  child: LazyPhotoThumbnail(
                                    relativePath: item.images[idx].file,
                                    photoStore: photoStore,
                                    width: 48,
                                    height: 48,
                                    borderRadius: BorderRadius.circular(
                                      AppTokens.radius8,
                                    ),
                                    placeholder: Container(
                                      width: 48,
                                      height: 48,
                                      color: theme
                                          .colorScheme.surfaceContainerHighest,
                                      child: const Icon(AppIcons.photo),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  const Gap(AppTokens.space8),
                ],
                AppGlassCard(
                  tonal: true,
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppTokens.space12,
                    vertical: AppTokens.space8,
                  ),
                  child: Text(
                    '${AppText.financialsTotalCollateralToday}: ${totalCollateralToday != null ? formatCurrency(totalCollateralToday) : AppText.emptyValueDash}',
                    key: const Key('record_detail_total_collateral_today'),
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      fontFeatures: AppTokens.tabularFigures,
                    ),
                  ),
                ),
                const Gap(AppTokens.space16),
              ],

              // Payments List
              Text(
                'Payments (${record.payments.length})',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Gap(AppTokens.space8),
              if (record.payments.isEmpty)
                const AppGlassCard(
                  tonal: true,
                  padding: EdgeInsets.all(AppTokens.space12),
                  child: Text('No payments recorded yet'),
                )
              else
                for (final p in record.payments) ...[
                  AppGlassCard(
                    key: ValueKey('payment_row_${p.id}'),
                    padding: EdgeInsets.zero,
                    child: AppListTile(
                      leading: AppIconBadge(
                        icon: p.amount.isNegative
                            ? AppIcons.trendingDown
                            : AppIcons.check,
                        size: 36,
                        backgroundColor: p.amount.isNegative
                            ? colors.amberContainer
                            : colors.greenContainer,
                        foregroundColor: p.amount.isNegative
                            ? colors.amber
                            : colors.green,
                      ),
                      title: Text(
                        '${p.paymentId} · ${formatDate(p.date)} · ${formatCurrency(p.amount)}',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          fontFeatures: AppTokens.tabularFigures,
                        ),
                      ),
                      subtitle: Text(
                        [
                          'Interest ${formatCurrency(p.interestPaid)} · Principal ${formatCurrency(p.principalPaid)}',
                          if (p.notes != null && p.notes!.isNotEmpty) p.notes!,
                        ].join('\n'),
                      ),
                      trailing: record.status.isActive
                          ? AppTooltip(
                              builder: (_) => const Text('Delete payment'),
                              child: AppIconButton.ghost(
                                key: ValueKey('delete_payment_btn_${p.id}'),
                                icon: const Icon(AppIcons.delete, size: 18),
                                onPressed: () => confirmAndDeletePayment(
                                  context: context,
                                  ref: ref,
                                  record: record,
                                  payment: p,
                                  loadedUpdatedAt: record.updatedAt,
                                ),
                              ),
                            )
                          : null,
                    ),
                  ),
                  const Gap(AppTokens.space6),
                ],
              const Gap(AppTokens.space16),

              // Audit History (newest first)
              Text(
                'History (${auditRows.length})',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Gap(AppTokens.space8),
              if (auditRows.isEmpty)
                const AppGlassCard(
                  tonal: true,
                  padding: EdgeInsets.all(AppTokens.space12),
                  child: Text('No history entries yet'),
                )
              else
                for (final row in auditRows) ...[
                  AppGlassCard(
                    padding: EdgeInsets.zero,
                    child: AppListTile(
                      leading: const AppIconBadge(
                        icon: AppIcons.history,
                        size: 36,
                      ),
                      title: Text(
                        row.title,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(row.subtitle),
                    ),
                  ),
                  const Gap(AppTokens.space6),
                ],
              const Gap(AppTokens.space12),
              Text(
                'Record: ${record.id}',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.75),
                ),
              ),
            ],
          ),
        ),
      );
      }
    }

    if (!widget.showAppBar) {
      return buildBody();
    }

    return Scaffold(
      appBar: AppBar(
        leading: const AppBackButton(),
        title: const Text('Record Detail'),
        actions: [
          if (canEdit)
            AppTooltip(
              builder: (_) => const Text('Edit'),
              child: AppIconButton.ghost(
                key: const Key('record_detail_edit_btn'),
                onPressed: () => AddEditRecordBottomSheet.show(
                  context,
                  recordId: record.id,
                ),
                icon: const Icon(AppIcons.edit),
              ),
            ),
          if (viewData != null) _buildOverflowMenu(context, viewData),
        ],
      ),
      body: AppCanvasBackdrop(
        child: SafeArea(
          top: false,
          bottom: false,
          child: buildBody(),
        ),
      ),
      bottomNavigationBar: useStickyBottomActions
          ? AppGlassBar(
              border: Border(top: BorderSide(color: colors.borderSubtle)),
              boxShadow: AppTokens.navDockShadows,
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppTokens.space16,
                    vertical: AppTokens.space12,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: AppButton(
                          key: const Key('record_detail_add_payment_btn'),
                          onPressed: () => PaymentModal.show(
                            context,
                            record: viewData!.record,
                            today: viewData.today,
                          ),
                          leading: const Icon(AppIcons.add, size: 18),
                          child: const Text(
                            AppText.actionAddPayment,
                            softWrap: true,
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                      const Gap(AppTokens.space12),
                      Expanded(
                        child: AppButton.outline(
                          key: const Key('record_detail_settle_btn'),
                          onPressed: () => _handleSettle(context, viewData!),
                          leading: const Icon(AppIcons.check, size: 18),
                          child: const Text(
                            AppText.actionSettle,
                            softWrap: true,
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            )
          : null,
    );
  }
}

class _RepaymentProgressStrip extends StatelessWidget {
  final int pct;
  final bool isSettled;

  const _RepaymentProgressStrip({
    required this.pct,
    required this.isSettled,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final semantic = context.appColors;

    final clampedPct = pct.clamp(0, 100);
    final remainingFlex = (100 - clampedPct).clamp(0, 100);
    final barColor =
        isSettled || clampedPct >= 100 ? semantic.green : colors.primary;

    return Container(
      padding: const EdgeInsets.all(AppTokens.space12),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppTokens.radius12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  isSettled ? AppText.statusSettled : 'Repayment Progress',
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ),
              Text(
                '$clampedPct%',
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: barColor,
                  fontFeatures: AppTokens.tabularFigures,
                ),
              ),
            ],
          ),
          const Gap(AppTokens.space6),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: SizedBox(
              height: 8,
              child: Row(
                children: [
                  if (clampedPct > 0)
                    Expanded(
                      flex: clampedPct,
                      child: Container(color: barColor),
                    ),
                  if (remainingFlex > 0)
                    Expanded(
                      flex: remainingFlex,
                      child: Container(color: colors.surfaceContainerHighest),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  final String label;
  final String value;
  final String? subtitle;
  final bool emphasize;

  const _SummaryRow({
    required this.label,
    required this.value,
    this.subtitle,
    this.emphasize = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final valueStyle = emphasize
        ? theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700)
        : theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(label)),
              Text(value, style: valueStyle),
            ],
          ),
          if (subtitle != null)
            Text(
              subtitle!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
        ],
      ),
    );
  }
}
