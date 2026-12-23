import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/domain/advance.dart';
import '../../../core/domain/enums.dart';
import '../../../core/domain/exceptions.dart';
import '../../../core/domain/ledger_record.dart';
import '../../../core/domain/money.dart';
import '../../../core/format/format.dart';
import '../../../core/navigation/app_route.dart';
import '../../../core/navigation/navigation_helpers.dart';
import '../../../core/ui/app_text.dart';
import '../../../core/ui/app_ui.dart';
import '../providers/record_detail_provider.dart';
import 'add_advance_dialog.dart';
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
  final GlobalKey _linkedLendersSectionKey = GlobalKey();
  bool _isExportingPdf = false;
  bool _showHistory = false;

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
            child: const Text(AppText.actionOk),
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
        title: AppText.cannotReopenRecordTitle,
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
          title: AppText.cannotDeleteRecordTitle,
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
                advanceCount: confirmation.advanceCount,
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
              title: AppText.cannotDeleteRecordTitle,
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

    if (viewData.record.type.isBorrower &&
        viewData.linkedLenderState.openCount > 0) {
      ScaffoldMessenger.maybeOf(context)?.hideCurrentSnackBar();
      final openCount = viewData.linkedLenderState.openCount;
      final openDue = viewData.linkedLenderState.openDueToday;
      await showAppDialog<void>(
        context: context,
        builder: (dialogCtx) => AppDialog.alert(
          title: const Text(AppText.recordSettledMessage),
          description: Text(
            AppText.formatPostSettleOpenLendersNote(openCount, openDue),
          ),
          actions: [
            AppButton.ghost(
              key: const Key('post_settle_view_lenders_btn'),
              onPressed: () {
                closeAppModal<void>(dialogCtx);
                final sectionCtx = _linkedLendersSectionKey.currentContext;
                if (sectionCtx != null) {
                  Scrollable.ensureVisible(
                    sectionCtx,
                    duration: AppTokens.durationMedium,
                  );
                }
              },
              child: const Text(AppText.actionViewLenderRecords),
            ),
            AppButton(
              key: const Key('post_settle_print_receipt_btn'),
              onPressed: () {
                closeAppModal<void>(dialogCtx);
                _handlePrintSettlementReceipt(
                  context,
                  settledRecord,
                  viewData: viewData,
                );
              },
              child: const Text(AppText.actionPrintReceipt),
            ),
          ],
        ),
      );
      return;
    }

    String settledToastMessage = AppText.recordSettledMessage;
    if (viewData.record.type.isLender &&
        (viewData.linkedBorrowerIsActive ||
            viewData.otherOpenLendersInDeal > 0)) {
      final dealNote = viewData.linkedBorrowerIsActive
          ? AppText.dealStillOpenBorrowerActive
          : AppText.formatDealStillOpenOtherLenders(
              viewData.otherOpenLendersInDeal,
            );
      settledToastMessage = '${AppText.recordSettledMessage} $dealNote';
    }

    showAppToast(
      context,
      message: settledToastMessage,
      actionLabel: AppText.actionPrintReceipt,
      actionKey: const Key('post_settle_print_receipt_btn'),
      onAction: () => _handlePrintSettlementReceipt(
        context,
        settledRecord,
        viewData: viewData,
      ),
    );
  }

  Future<void> _handleDeleteAdvance(
    BuildContext context,
    RecordDetailViewData viewData,
    Advance adv,
  ) async {
    final record = viewData.record;
    final actions = ref.read(recordActionControllerProvider);
    final preview = record.payments.isNotEmpty
        ? actions.previewDeleteAdvance(record, adv.id, viewData.today)
        : null;
    final confirmed = await showAppDialog<bool>(
      context: context,
      builder: (dialogCtx) => AppDialog.alert(
        title: Text(AppText.formatDeleteAdvanceConfirmTitle(adv.advanceId)),
        description: Text(
          AppText.formatDeleteAdvanceConfirmMessage(
            amount: adv.amount,
            date: adv.date,
            paymentCount: record.payments.length,
            oldTotalDue: preview?.oldTotalDue,
            newTotalDue: preview?.newTotalDue,
          ),
        ),
        actions: [
          AppButton.ghost(
            key: const Key('delete_advance_cancel_btn'),
            onPressed: () => closeAppModal<bool>(dialogCtx, false),
            child: const Text(AppText.actionCancel),
          ),
          AppButton.destructive(
            key: const Key('delete_advance_confirm_btn'),
            onPressed: () => closeAppModal<bool>(dialogCtx, true),
            child: const Text(AppText.actionDelete),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    try {
      await actions.deleteAdvance(
        recordId: record.id,
        advanceId: adv.id,
        loadedUpdatedAt: record.updatedAt,
      );
    } on StaleRecordException {
      if (context.mounted) {
        await _showMessageDialog(
          context,
          title: AppText.errorGenericTitle,
          message: AppText.errorRecordChangedConcurrently,
        );
      }
    } on RecordStatusException catch (e) {
      if (context.mounted) {
        await _showMessageDialog(
          context,
          title: AppText.errorGenericTitle,
          message: AppText.formatRecordAlreadyStatus(e.actualStatus),
        );
      }
    } on Object catch (e) {
      if (context.mounted) {
        await _showMessageDialog(
          context,
          title: AppText.errorGenericTitle,
          message: e.toString(),
        );
      }
    }
  }

  Future<void> _handlePrintSettlementReceipt(
    BuildContext context,
    LedgerRecord settledRecord, {
    required RecordDetailViewData viewData,
  }) async {
    final actions = ref.read(recordActionControllerProvider);
    await runGuardedPdfExport(
      context: context,
      isExporting: () => _isExportingPdf,
      setExporting: (busy) {
        if (mounted) setState(() => _isExportingPdf = busy);
      },
      exportTask: () => actions.exportSettlementReceipt(
        record: settledRecord,
        borrower: viewData.borrower,
        lender: viewData.lender,
        businessInfo: viewData.businessInfo,
        generatedDate: viewData.today,
      ),
      onOpenSavedPdf: actions.openSavedPdf,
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
            key: const Key('record_detail_add_advance_menu_item'),
            label: RecordLabels.forType(record.type).advanceActionLabel,
            icon: AppIcons.add,
            onPressed: () =>
                AddAdvanceDialog.show(context, record: record, today: today),
          ),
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
            leading: const Icon(AppIcons.add, size: AppTokens.iconSizeSmall),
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
            leading: const Icon(AppIcons.check, size: AppTokens.iconSizeSmall),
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
            leading: const Icon(AppIcons.history, size: AppTokens.iconSizeSmall),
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
            leading: const Icon(AppIcons.pdf, size: AppTokens.iconSizeSmall),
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
    final useStickyBottomActions = widget.showAppBar && record != null;
    final highScale =
        MediaQuery.textScalerOf(context).scale(AppTokens.space12) >
            AppTokens.space16 + AppTokens.space2;

    Widget buildBody() {
      switch (viewState) {
        case UiLoading():
          return const Center(child: CircularProgressIndicator());
        case UiError(:final message):
          return Center(child: Text(message));
        case UiSuccess(:final data):
          if (data == null) {
            return Center(
              child: Text(AppText.formatRecordPlaceholder(widget.recordId)),
            );
          }

          final record = data.record;
          final labels = RecordLabels.forType(record.type);
          final fin = data.financials;
          final summary = data.summary;
          final monthlyInterest = summary.monthlyInterest;
          final lifetimeTotal = summary.totalObligation;
          final linkedLenderState = data.linkedLenderState;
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
                          AppText.formatPartyAndTransactionId(
                            record.transactionId,
                            partyLabel,
                          ),
                          style: theme.textTheme.titleMedium,
                        ),
                      ),
                      if (canEdit) ...[
                        AppButton.tonal(
                          key: const Key('record_detail_add_advance_btn'),
                          size: AppButtonSize.sm,
                          onPressed: () => AddAdvanceDialog.show(
                            context,
                            record: record,
                            today: data.today,
                          ),
                          leading: const Icon(
                            AppIcons.add,
                            size: AppTokens.iconSizeSmall,
                          ),
                          child: Text(labels.advanceActionLabel),
                        ),
                        const Gap(AppTokens.space8),
                        AppButton.outline(
                          key: const Key('record_detail_edit_btn'),
                          size: AppButtonSize.sm,
                          onPressed: () => AddEditRecordBottomSheet.show(
                            context,
                            recordId: record.id,
                          ),
                          leading: const Icon(
                            AppIcons.edit,
                            size: AppTokens.iconSizeSmall,
                          ),
                          child: const Text(AppText.actionEdit),
                        ),
                      ],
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
                              ? AppText.flowCollectFromBorrower
                              : AppText.flowPayToLender,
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
                          style: theme.textTheme.titleMedium,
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
                              size: AppTokens.iconSizeSmall,
                              color: colors.partyAccent(
                                isBorrower: record.type.isBorrower,
                              ),
                            ),
                            const Gap(AppTokens.space6),
                            Flexible(
                              child: Text(
                                partyLabel,
                                style: theme.textTheme.titleSmall,
                              ),
                            ),
                            const Gap(AppTokens.space4),
                            Icon(
                              AppIcons.arrowForward,
                              size: AppTokens.iconSizeSmall,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ],
                        ),
                      )
                    else
                      Text(
                        partyLabel,
                        style: theme.textTheme.titleSmall,
                      ),
                    const Gap(AppTokens.space12),
                    Text(
                      record.status.isSettled
                          ? AppText.balanceAtSettlementLabel
                          : AppText.currentBalanceLabel,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const Gap(AppTokens.space2),
                    Text(
                      formatCurrency(fin.totalDue),
                      style: theme.textTheme.headlineMedium?.copyWith(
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
                            AppText.formatLabelDate(
                              labels.dateLabel,
                              record.startDate,
                            ),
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
                              AppText.formatSettledOnDate(record.settledDate!),
                              key: const Key('record_detail_settled_date_text'),
                            ),
                          ),
                      ],
                    ),
                    if (data.linkedBorrowerInfo case final bInfo?) ...[
                      const Gap(AppTokens.space8),
                      AppButton.outline(
                        key: const Key('record_detail_linked_borrower_btn'),
                        size: AppButtonSize.sm,
                        leading: const Icon(
                          AppIcons.link,
                          size: AppTokens.iconSizeSmall,
                        ),
                        onPressed: () {
                          final target = AppRoute.recordDetail(bInfo.recordId);
                          if (widget.showAppBar) {
                            openPush(context, target);
                          } else {
                            openDetail(context, target);
                          }
                        },
                        child: Text(
                          AppText.formatLinkedToBorrowerLine(
                            bInfo.transactionId,
                            bInfo.status.isActive,
                            bInfo.settledDate,
                          ),
                          softWrap: true,
                        ),
                      ),
                    ],
                  ],
                ),
              ),

              if (data.showRefundBanner) ...[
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
                          AppText.formatLabelAmount(
                            labels.refundBannerLabel,
                            fin.overpaymentAmount,
                          ),
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: colors.red,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ] else if (data.showFullySettledBanner) ...[
                const Gap(AppTokens.space8),
                AppGlassCard(
                  key: const Key('record_detail_fully_settled_banner'),
                  tintColor: colors.greenContainer,
                  borderColor: colors.green,
                  padding: const EdgeInsets.all(AppTokens.space12),
                  child: Text(
                    AppText.bannerFullySettled,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: colors.green,
                    ),
                  ),
                ),
              ],

              const Gap(AppTokens.space12),

              // Financials Summary Block (above collateral items; R67-2, R68-1, FIX-FINANCIALS-BREAKDOWN-1)
              AppGlassSection(
                key: const Key('record_detail_financials_summary'),
                title: AppText.financialsSummaryTitle,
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
                    if (record.advances.isNotEmpty) ...[
                      const Gap(AppTokens.space4),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppTokens.space10,
                          vertical: AppTokens.space8,
                        ),
                        decoration: BoxDecoration(
                          color: colors.partyContainer(
                            isBorrower: record.type.isBorrower,
                          ).withValues(alpha: 0.35),
                          borderRadius:
                              BorderRadius.circular(AppTokens.radius8),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              AppText.formatAdvancesSummaryLine(
                                summary.advancesTotal,
                                record.advances.length,
                              ),
                              key: const Key('record_detail_advances_summary'),
                              style: theme.textTheme.bodySmall,
                            ),
                            const Gap(AppTokens.space2),
                            Text(
                              AppText.formatTotalPrincipalLine(
                                summary.totalPrincipal,
                              ),
                              key: const Key('record_detail_total_principal'),
                              style: theme.textTheme.labelMedium?.copyWith(
                                fontFeatures: AppTokens.tabularFigures,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const Gap(AppTokens.space6),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppTokens.space10,
                        vertical: AppTokens.space8,
                      ),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(AppTokens.radius8),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (data.recordPeriod case final rp?) ...[
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  AppIcons.schedule,
                                  size: AppTokens.iconSizeSmall,
                                  color: theme.colorScheme.primary,
                                ),
                                const Gap(AppTokens.space6),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        AppText.formatPeriodLine(
                                          rp.opening,
                                          hasAdvances: rp.hasAdvances,
                                        ),
                                        key: const Key(
                                          'record_detail_period_line',
                                        ),
                                        style:
                                            theme.textTheme.labelMedium?.copyWith(
                                          color: theme.colorScheme.primary,
                                          fontFeatures:
                                              AppTokens.tabularFigures,
                                        ),
                                      ),
                                      const Gap(AppTokens.space2),
                                      Text(
                                        AppText.formatInterestChargedFor(
                                          rp.openingHalfMonths,
                                        ),
                                        key: const Key(
                                          'record_detail_charged_months_line',
                                        ),
                                        style: theme.textTheme.bodySmall
                                            ?.copyWith(
                                          color: theme
                                              .colorScheme.onSurfaceVariant,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const Gap(AppTokens.space4),
                          ],
                          Text(
                            AppText.formatInterestPerMonth(
                              record.interestRate,
                              monthlyInterest,
                            ),
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    const Gap(AppTokens.space4),
                    _SummaryRow(
                      label: labels.interestLabel,
                      value: formatCurrency(fin.totalInterest),
                    ),
                    Divider(
                      height: AppTokens.space16,
                      thickness: AppTokens.elevation1,
                      color: colors.borderSubtle,
                    ),
                    _SummaryRow(
                      label: labels.receivedLabel,
                      value: formatCurrency(fin.totalPaid),
                      subtitle: AppText.formatInterestPrincipalSplit(
                        fin.interestPaid,
                        fin.principalPaid,
                      ),
                    ),
                    _SummaryRow(
                      label: labels.totalDueLabel,
                      value: formatCurrency(fin.totalDue),
                      subtitle: AppText.formatInterestPrincipalSplit(
                        fin.outstandingInterest,
                        fin.outstandingPrincipal,
                      ),
                      emphasize: true,
                    ),
                    _SummaryRow(
                      label: AppText.financialsTotalLifetime,
                      value: formatCurrency(lifetimeTotal),
                    ),
                    if (data.showWrittenOffRow)
                      _SummaryRow(
                        label: AppText.badgeWrittenOffAtSettlement,
                        value: formatCurrency(summary.writtenOffAmount!),
                      ),
                  ],
                ),
              ),

              if (!useStickyBottomActions) ...[
                const Gap(AppTokens.space12),
                _buildInlineActionBar(context, data),
              ],

              // Linked Lender Records Section on Borrower Record (D96)
              if (record.type.isBorrower &&
                  linkedLenderState.linkedCount > 0) ...[
                const Gap(AppTokens.space16),
                KeyedSubtree(
                  key: _linkedLendersSectionKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (linkedLenderState.openCount > 0) ...[
                        AppGlassCard(
                          key: const Key('record_detail_open_lenders_banner'),
                          tintColor: colors.amberContainer,
                          borderColor: colors.amber,
                          padding: const EdgeInsets.all(AppTokens.space12),
                          child: Row(
                            children: [
                              Icon(
                                AppIcons.warning,
                                color: colors.amber,
                                size: AppTokens.iconSizeSmall,
                              ),
                              const Gap(AppTokens.space8),
                              Expanded(
                                child: Text(
                                  isActive
                                      ? AppText.formatActiveBorrowerOpenLendersBanner(
                                          linkedLenderState.openCount,
                                          linkedLenderState.openDueToday,
                                        )
                                      : AppText.formatSettledBorrowerOpenLendersBanner(
                                          linkedLenderState.openCount,
                                          linkedLenderState.openDueToday,
                                        ),
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    color: theme.colorScheme.onSurface,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Gap(AppTokens.space12),
                      ] else if (!isActive) ...[
                        Text(
                          AppText.dealClosedAllLendersSettled,
                          key: const Key('record_detail_deal_closed_line'),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.green,
                          ),
                        ),
                        const Gap(AppTokens.space8),
                      ],
                      Text(
                        AppText.linkedLenderRecordsSectionTitle,
                        style: theme.textTheme.titleSmall,
                      ),
                      const Gap(AppTokens.space8),
                      for (final lr in linkedLenderState.rows) ...[
                        AppGlassCard(
                          key: ValueKey('linked_lender_row_${lr.recordId}'),
                          padding: EdgeInsets.zero,
                          child: AppListTile(
                            leading: AppIconBadge(
                              icon: AppIcons.link,
                              size: AppTokens.space40,
                              backgroundColor: lr.status.isActive
                                  ? colors.amberContainer
                                  : theme.colorScheme.surfaceContainerHighest,
                              foregroundColor: lr.status.isActive
                                  ? colors.amber
                                  : theme.colorScheme.onSurfaceVariant,
                            ),
                            title: Wrap(
                              spacing: AppTokens.space8,
                              runSpacing: AppTokens.space4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  AppText.formatPartyAndTransactionId(
                                    lr.transactionId,
                                    AppText.formatPartyWithIdInParens(
                                      lr.lenderName.isEmpty
                                          ? AppText.emptyValueDash
                                          : lr.lenderName,
                                      lr.lenderDisplayId,
                                    ),
                                  ),
                                  style: theme.textTheme.titleSmall,
                                ),
                                AppBadge(
                                  backgroundColor: lr.status.isActive
                                      ? colors.amberContainer
                                      : colors.greenContainer,
                                  foregroundColor: lr.status.isActive
                                      ? colors.amber
                                      : colors.green,
                                  child: Text(
                                    lr.status.isActive
                                        ? AppText.statusActive
                                        : (lr.settledDate != null
                                            ? AppText.formatSettledOnDate(
                                                lr.settledDate!,
                                              )
                                            : AppText.statusSettled),
                                  ),
                                ),
                              ],
                            ),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  lr.status.isActive
                                      ? AppText.formatYouOweToday(lr.dueToday)
                                      : (lr.writtenOff > Money.zero
                                          ? AppText.formatWrittenOffAmount(
                                              lr.writtenOff,
                                            )
                                          : AppText.paidInFullLabel),
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    fontFeatures: AppTokens.tabularFigures,
                                  ),
                                ),
                                if (lr.pledgedItemCount > 0)
                                  Text(
                                    AppText.formatItemsPledgedCount(
                                      lr.pledgedItemCount,
                                    ),
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: theme.colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                              ],
                            ),
                            trailing: const Icon(
                              AppIcons.arrowForward,
                              size: AppTokens.iconSizeSmall,
                            ),
                            onTap: () {
                              final target = AppRoute.recordDetail(lr.recordId);
                              if (widget.showAppBar) {
                                openPush(context, target);
                              } else {
                                openDetail(context, target);
                              }
                            },
                          ),
                        ),
                        const Gap(AppTokens.space6),
                      ],
                    ],
                  ),
                ),
              ],
              const Gap(AppTokens.space16),

              // Collateral Items (with live Value today & Total collateral value today)
              if (record.items.isNotEmpty) ...[
                Text(
                  AppText.formatCollateralItemsHeading(record.items.length),
                  style: theme.textTheme.titleSmall,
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
                                style: theme.textTheme.titleSmall,
                              ),
                            ),
                            const Gap(AppTokens.space8),
                            AppBadge(child: Text(item.itemCategory)),
                          ],
                        ),
                        if (item.description != null &&
                            item.description!.isNotEmpty) ...[
                          const Gap(AppTokens.space4),
                          Text(
                            item.description!,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                        const Gap(AppTokens.space8),
                        AppKpiGrid(
                          items: [
                            AppKpiTileData(
                              label: AppText.pdfColWeight,
                              value: AppText.formatWeightWithUnit(item.weightMg),
                            ),
                            AppKpiTileData(
                              label: AppText.pdfColPurity,
                              value:
                                  AppText.formatPercentWithSymbol(item.purityBp),
                            ),
                            AppKpiTileData(
                              label: AppText.itemSpecAtLendingLabel,
                              value: formatCurrency(item.itemValue),
                            ),
                            AppKpiTileData(
                              label: AppText.itemSpecLendableLabel,
                              value: formatCurrency(item.lendableAmount),
                            ),
                          ],
                        ),
                        const Gap(AppTokens.space8),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppTokens.space12,
                            vertical: AppTokens.space8,
                          ),
                          decoration: BoxDecoration(
                            color: liveItemValues[item.id] == null
                                ? colors.redContainer
                                : theme.colorScheme.surfaceContainerLow,
                            borderRadius: BorderRadius.circular(
                              AppTokens.radius12,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                AppText.formatValueToday(
                                  liveItemValues[item.id],
                                ),
                                key: ValueKey('item_live_value_${item.id}'),
                                style: theme.textTheme.labelMedium?.copyWith(
                                  color: liveItemValues[item.id] == null
                                      ? colors.red
                                      : theme.colorScheme.onSurface,
                                  fontFeatures: AppTokens.tabularFigures,
                                ),
                              ),
                              if (liveItemValues[item.id] == null)
                                Padding(
                                  padding: const EdgeInsets.only(
                                    top: AppTokens.space2,
                                  ),
                                  child: Text(
                                    AppText.formatItemLiveRateMissing(
                                      item.itemCategory,
                                    ),
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: colors.red,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        if (custody.activeHoldingsByItemId[item.id]
                            case final holding?) ...[
                          const Gap(AppTokens.space8),
                          AppButton.outline(
                            key: ValueKey('out_on_pledge_${item.id}'),
                            size: AppButtonSize.sm,
                            leading: const Icon(
                              AppIcons.lock,
                              size: AppTokens.iconSizeSmall,
                            ),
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
                            leading: const Icon(
                              AppIcons.link,
                              size: AppTokens.iconSizeSmall,
                            ),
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
                                    width: AppTokens.space48,
                                    height: AppTokens.space48,
                                    borderRadius: BorderRadius.circular(
                                      AppTokens.radius8,
                                    ),
                                    placeholder: Container(
                                      width: AppTokens.space48,
                                      height: AppTokens.space48,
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
                    AppText.formatTotalCollateralToday(totalCollateralToday),
                    key: const Key('record_detail_total_collateral_today'),
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontFeatures: AppTokens.tabularFigures,
                    ),
                  ),
                ),
                const Gap(AppTokens.space16),
              ],

              // Advances List (D92, D100)
              if (isActive || data.sortedAdvancesDesc.isNotEmpty) ...[
                Wrap(
                  spacing: AppTokens.space8,
                  runSpacing: AppTokens.space4,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      AppText.formatAdvancesHeading(
                        data.sortedAdvancesDesc.length,
                      ),
                      style: theme.textTheme.titleSmall,
                    ),
                    if (isActive)
                      AppButton.tonal(
                        key: const Key('record_detail_inline_add_advance_btn'),
                        size: AppButtonSize.sm,
                        leading: const Icon(
                          AppIcons.add,
                          size: AppTokens.iconSizeSmall,
                        ),
                        onPressed: () => AddAdvanceDialog.show(
                          context,
                          record: record,
                          today: data.today,
                        ),
                        child: Text(labels.advanceActionLabel),
                      ),
                  ],
                ),
                const Gap(AppTokens.space8),
                if (data.sortedAdvancesDesc.isEmpty)
                  AppGlassCard(
                    tonal: true,
                    padding: const EdgeInsets.all(AppTokens.space12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          AppText.noAdvancesYet,
                          style: theme.textTheme.labelMedium,
                        ),
                        const Gap(AppTokens.space2),
                        Text(
                          record.type.isBorrower
                              ? AppText.advancesEmptyHintBorrower
                              : AppText.advancesEmptyHintLender,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  for (final adv in data.sortedAdvancesDesc) ...[
                    AppGlassCard(
                      key: ValueKey('advance_row_${adv.id}'),
                      padding: EdgeInsets.zero,
                      child: AppListTile(
                        leading: AppIconBadge(
                          icon: AppIcons.add,
                          size: AppTokens.space40,
                          backgroundColor: colors.partyContainer(
                            isBorrower: record.type.isBorrower,
                          ),
                          foregroundColor: colors.partyAccent(
                            isBorrower: record.type.isBorrower,
                          ),
                        ),
                        title: Text(
                          AppText.formatAdvanceRowHeader(
                            adv.advanceId,
                            adv.date,
                            adv.amount,
                          ),
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontFeatures: AppTokens.tabularFigures,
                          ),
                        ),
                        subtitle: Text(
                          [
                            if (data.advancePeriodById[adv.advanceId]
                                case final ap?)
                              AppText.formatAdvancePeriodLine(
                                ap.period,
                                ap.halfMonths,
                              ),
                            if (adv.notes != null && adv.notes!.isNotEmpty)
                              adv.notes!,
                          ].join('\n'),
                        ),
                        trailing: isActive
                            ? AppTooltip(
                                builder: (_) =>
                                    const Text(AppText.tooltipDeleteAdvance),
                                child: AppIconButton.ghost(
                                  key: ValueKey('delete_advance_btn_${adv.id}'),
                                  icon: const Icon(
                                    AppIcons.delete,
                                    size: AppTokens.iconSizeSmall,
                                  ),
                                  onPressed: () =>
                                      _handleDeleteAdvance(context, data, adv),
                                ),
                              )
                            : null,
                      ),
                    ),
                    const Gap(AppTokens.space6),
                  ],
                const Gap(AppTokens.space16),
              ],

              // Payments List
              Text(
                AppText.formatPaymentsHeading(record.payments.length),
                style: theme.textTheme.titleSmall,
              ),
              const Gap(AppTokens.space8),
              if (record.payments.isEmpty)
                const AppGlassCard(
                  tonal: true,
                  padding: EdgeInsets.all(AppTokens.space12),
                  child: Text(AppText.noPaymentsYet),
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
                        size: AppTokens.space40,
                        backgroundColor: p.amount.isNegative
                            ? colors.amberContainer
                            : colors.greenContainer,
                        foregroundColor: p.amount.isNegative
                            ? colors.amber
                            : colors.green,
                      ),
                      title: Text(
                        AppText.formatPaymentRowHeader(
                          p.paymentId,
                          p.date,
                          p.amount,
                        ),
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontFeatures: AppTokens.tabularFigures,
                        ),
                      ),
                      subtitle: Text(
                        [
                          AppText.formatInterestPrincipalSplit(
                            p.interestPaid,
                            p.principalPaid,
                          ),
                          if (p.notes != null && p.notes!.isNotEmpty) p.notes!,
                        ].join('\n'),
                      ),
                      trailing: record.status.isActive
                          ? AppTooltip(
                              builder: (_) =>
                                  const Text(AppText.tooltipDeletePayment),
                              child: AppIconButton.ghost(
                                key: ValueKey('delete_payment_btn_${p.id}'),
                                icon: const Icon(
                                  AppIcons.delete,
                                  size: AppTokens.iconSizeSmall,
                                ),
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

              // Audit History (collapsible timeline, newest first)
              AppGlassCard(
                padding: EdgeInsets.zero,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AppListTile(
                      key: const Key('record_detail_history_toggle'),
                      leading: const AppIconBadge(
                        icon: AppIcons.history,
                        size: AppTokens.space40,
                      ),
                      title: Text(
                        AppText.formatHistoryHeading(auditRows.length),
                        style: theme.textTheme.titleSmall,
                      ),
                      trailing: AppTooltip(
                        builder: (_) => Text(
                          _showHistory
                              ? AppText.tooltipHideHistory
                              : AppText.tooltipShowHistory,
                        ),
                        child: AnimatedRotation(
                          turns: _showHistory ? 0.5 : 0.0,
                          duration: AppTokens.durationFast,
                          child: Icon(
                            AppIcons.chevronDown,
                            size: AppTokens.iconSizeMedium,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                      onTap: () =>
                          setState(() => _showHistory = !_showHistory),
                    ),
                    if (_showHistory) ...[
                      Divider(
                        height: AppTokens.elevation1,
                        thickness: AppTokens.elevation1,
                        color: colors.borderSubtle,
                      ),
                      if (auditRows.isEmpty)
                        const Padding(
                          padding: EdgeInsets.all(AppTokens.space12),
                          child: Text(AppText.noHistoryYet),
                        )
                      else
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppTokens.space12,
                            vertical: AppTokens.space8,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              for (var i = 0; i < auditRows.length; i++) ...[
                                if (i > 0)
                                  Divider(
                                    height: AppTokens.space12,
                                    thickness: AppTokens.elevation1,
                                    color: colors.borderSubtle,
                                  ),
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Padding(
                                      padding: const EdgeInsets.only(
                                        top: AppTokens.space6,
                                      ),
                                      child: Container(
                                        width: AppTokens.space8,
                                        height: AppTokens.space8,
                                        decoration: BoxDecoration(
                                          color: theme.colorScheme.primary,
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                    ),
                                    const Gap(AppTokens.space12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            auditRows[i].title,
                                            style: theme.textTheme.labelLarge,
                                          ),
                                          const Gap(AppTokens.space2),
                                          Text(
                                            auditRows[i].subtitle,
                                            style: theme.textTheme.bodySmall
                                                ?.copyWith(
                                              color: theme.colorScheme
                                                  .onSurfaceVariant,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                    ],
                  ],
                ),
              ),
              const Gap(AppTokens.space12),
              Text(
                AppText.formatRecordPlaceholder(record.id),
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant
                      .withValues(alpha: 0.55),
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
        title: const Text(AppText.recordDetailTitle),
        actions: [
          if (canEdit) ...[
            AppTooltip(
              builder: (_) => Text(
                RecordLabels.forType(record.type).advanceActionLabel,
              ),
              child: AppIconButton.ghost(
                key: const Key('record_detail_add_advance_btn'),
                onPressed: () => AddAdvanceDialog.show(
                  context,
                  record: record,
                  today: viewData!.today,
                ),
                icon: const Icon(AppIcons.add),
              ),
            ),
            AppTooltip(
              builder: (_) => const Text(AppText.actionEdit),
              child: AppIconButton.ghost(
                key: const Key('record_detail_edit_btn'),
                onPressed: () => AddEditRecordBottomSheet.show(
                  context,
                  recordId: record.id,
                ),
                icon: const Icon(AppIcons.edit),
              ),
            ),
          ],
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
                  child: () {
                    final firstAction = viewData!.record.status.isActive
                        ? AppButton(
                            key: const Key('record_detail_add_payment_btn'),
                            onPressed: () => PaymentModal.show(
                              context,
                              record: viewData.record,
                              today: viewData.today,
                            ),
                            leading: const Icon(
                              AppIcons.add,
                              size: AppTokens.iconSizeSmall,
                            ),
                            child: const Text(
                              AppText.actionAddPayment,
                              softWrap: true,
                              textAlign: TextAlign.center,
                            ),
                          )
                        : AppButton.outline(
                            key: const Key('record_detail_reopen_btn'),
                            onPressed: () =>
                                _handleReopen(context, viewData.record),
                            leading: const Icon(
                              AppIcons.history,
                              size: AppTokens.iconSizeSmall,
                            ),
                            child: const Text(
                              AppText.actionReopen,
                              softWrap: true,
                              textAlign: TextAlign.center,
                            ),
                          );
                    final secondAction = viewData.record.status.isActive
                        ? AppButton.outline(
                            key: const Key('record_detail_settle_btn'),
                            onPressed: () => _handleSettle(context, viewData),
                            leading: const Icon(
                              AppIcons.check,
                              size: AppTokens.iconSizeSmall,
                            ),
                            child: const Text(
                              AppText.actionSettle,
                              softWrap: true,
                              textAlign: TextAlign.center,
                            ),
                          )
                        : AppButton(
                            key: const Key(
                              'record_detail_settlement_receipt_btn',
                            ),
                            onPressed: _isExportingPdf
                                ? null
                                : () => _handlePrintSettlementReceipt(
                                      context,
                                      viewData.record,
                                      viewData: viewData,
                                    ),
                            leading: const Icon(
                              AppIcons.pdf,
                              size: AppTokens.iconSizeSmall,
                            ),
                            child: const Text(
                              AppText.actionSettlementReceiptPdf,
                              softWrap: true,
                              textAlign: TextAlign.center,
                            ),
                          );
                    if (highScale) {
                      return Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          firstAction,
                          const Gap(AppTokens.space8),
                          secondAction,
                        ],
                      );
                    }
                    return Row(
                      children: [
                        Expanded(child: firstAction),
                        const Gap(AppTokens.space12),
                        Expanded(child: secondAction),
                      ],
                    );
                  }(),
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
                  isSettled
                      ? AppText.statusSettled
                      : AppText.repaymentProgressLabel,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ),
              Text(
                AppText.formatPercentInt(clampedPct),
                style: theme.textTheme.labelLarge?.copyWith(
                  color: barColor,
                  fontFeatures: AppTokens.tabularFigures,
                ),
              ),
            ],
          ),
          const Gap(AppTokens.space6),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppTokens.radiusFull),
            child: SizedBox(
              height: AppTokens.space8,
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
    final valueStyle =
        emphasize ? theme.textTheme.labelLarge : theme.textTheme.labelMedium;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppTokens.space4),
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
