import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/clock/today_provider.dart';
import '../../../core/domain/advance.dart';
import '../../../core/domain/custody.dart';
import '../../../core/domain/date_only.dart';
import '../../../core/domain/exceptions.dart';
import '../../../core/domain/ledger_record.dart';
import '../../../core/navigation/app_route.dart';
import '../../../core/ui/app_text.dart';
import '../../../core/ui/app_ui.dart';
import '../providers/record_detail_provider.dart';

/// Settle dialog/sheet (Step 7, D54, D70, D82).
class SettleDialog extends ConsumerStatefulWidget {
  const SettleDialog({
    super.key,
    required this.initialRecord,
    required this.initialToday,
  });

  final LedgerRecord initialRecord;
  final DateOnly initialToday;

  static Future<LedgerRecord?> show(
    BuildContext context, {
    required LedgerRecord record,
    required DateOnly today,
  }) {
    return showAdaptiveModal<LedgerRecord>(
      context: context,
      builder: (_) => SettleDialog(
        initialRecord: record,
        initialToday: today,
      ),
    );
  }

  @override
  ConsumerState<SettleDialog> createState() => _SettleDialogState();
}

class _SettleDialogState extends ConsumerState<SettleDialog> {
  late final int _loadedUpdatedAt;
  late DateOnly? _settledDate;
  String? _dateError;
  String? _errorText;
  bool _isSaving = false;

  final GlobalKey<DateInputFieldState> _dateKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _loadedUpdatedAt = widget.initialRecord.updatedAt;
    _settledDate = widget.initialToday;
  }

  Future<void> _confirmSettle(LedgerRecord record, DateOnly today) async {
    if (_isSaving) return;
    final dateValid = _dateKey.currentState?.validateNow() ?? true;
    final settledOn = _settledDate;
    if (!dateValid || settledOn == null || _dateError != null) return;

    final actions = ref.read(recordActionControllerProvider);
    final preview = actions.computeSettlePreview(record, settledOn);
    final fin = preview.financials;

    if (preview.hasRefundDue) {
      final labels = RecordLabels.forType(record.type);
      setState(() {
        _errorText = labels.formatSettleRefund(fin.overpaymentAmount);
      });
      return;
    }

    if (preview.hasUnpaidBalance) {
      final confirmed = await showAppDialog<bool>(
        context: context,
        builder: (dialogContext) => AppDialog.alert(
          title: const Text(AppText.dialogWriteOffTitle),
          description:
              Text(AppText.formatSettleWriteOffConfirmation(fin.totalDue)),
          actions: [
            AppButton.ghost(
              key: const Key('settle_writeoff_cancel_btn'),
              onPressed: () => closeAppModal<bool>(dialogContext, false),
              child: const Text(AppText.actionCancel),
            ),
            AppButton(
              key: const Key('settle_writeoff_confirm_btn'),
              onPressed: () => closeAppModal<bool>(dialogContext, true),
              child: const Text(AppText.actionSettle),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }

    setState(() {
      _isSaving = true;
      _errorText = null;
    });

    try {
      final settled = await actions.settleRecord(
        recordId: record.id,
        settledDate: settledOn,
        loadedUpdatedAt: _loadedUpdatedAt,
      );
      if (mounted) {
        await closeAppModal<LedgerRecord?>(context, settled);
      }
    } on StaleRecordException {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _errorText = AppText.errorRecordChangedConcurrently;
      });
    } on RecordStatusException catch (e) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _errorText = AppText.formatRecordAlreadyStatus(e.actualStatus);
      });
    } on ItemPledgedException catch (e) {
      if (mounted) {
        setState(() {
          _isSaving = false;
          _errorText = e.toString();
        });
      }
    } on RefundDueException catch (e) {
      final labels = RecordLabels.forType(record.type);
      if (mounted) {
        setState(() {
          _isSaving = false;
          _errorText = labels.formatSettleRefund(e.amount);
        });
      }
    } on Object catch (e) {
      if (mounted) {
        setState(() {
          _isSaving = false;
          _errorText = e.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final liveRecord =
        ref.watch(recordEntryLiveRecordProvider(widget.initialRecord.id)) ??
            widget.initialRecord;
    final today = ref.watch(todayProvider);
    final labels = RecordLabels.forType(liveRecord.type);
    final custody = liveRecord.type.isBorrower
        ? ref.watch(recordDetailCustodyProvider(liveRecord.id))
        : RecordCustodyInfo.empty;
    final linkedLenderState = liveRecord.type.isBorrower
        ? ref.watch(recordDetailLinkedLenderStateProvider(liveRecord.id))
        : LinkedLenderState.empty;
    final holdingLenders = <String, ActivePledgeHolding>{};
    for (final h in custody.activeHoldingsByItemId.values) {
      holdingLenders.putIfAbsent(h.holdingRecordId, () => h);
    }
    final hasPledgedBlock = holdingLenders.isNotEmpty;
    final effectiveDate = _settledDate ?? today;
    final preview = ref
        .read(recordActionControllerProvider)
        .computeSettlePreview(liveRecord, effectiveDate);
    final fin = preview.financials;
    final theme = Theme.of(context);
    final colors = context.appColors;
    final canConfirm = !(_isSaving ||
        hasPledgedBlock ||
        preview.hasRefundDue ||
        _settledDate == null ||
        _dateError != null);

    return AppFormScope(
      onSubmit: canConfirm ? () => _confirmSettle(liveRecord, today) : null,
      onCancel: _isSaving ? null : () => closeAppModal<LedgerRecord?>(context),
      enablePopScope: false,
      child: SingleChildScrollView(
        key: const Key('settle_dialog'),
        padding: EdgeInsets.fromLTRB(
          AppTokens.space24,
          AppTokens.space24,
          AppTokens.space24,
          MediaQuery.viewInsetsOf(context).bottom + AppTokens.space24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                AppIconBadge(
                  icon: AppIcons.check,
                  size: AppTokens.space40,
                  backgroundColor: theme.colorScheme.secondaryContainer,
                  foregroundColor: theme.colorScheme.secondary,
                ),
                const Gap(AppTokens.space12),
                Expanded(
                  child: Text(
                    AppText.formatSettleHeader(liveRecord.transactionId),
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                AppIconButton.ghost(
                  enabled: !_isSaving,
                  onPressed: () => closeAppModal<LedgerRecord?>(context),
                  icon: const Icon(AppIcons.close),
                ),
              ],
            ),
            const Gap(AppTokens.space12),
            if (hasPledgedBlock)
              AppGlassCard(
                key: const Key('settle_pledged_block_box'),
                tintColor: colors.redContainer,
                borderColor: colors.red,
                padding: const EdgeInsets.all(AppTokens.space12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      AppText.settleBlockedItemsPledgedTitle,
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: colors.red,
                      ),
                    ),
                    const Gap(AppTokens.space8),
                    for (final h in holdingLenders.values)
                      AppListTile(
                        key: ValueKey('settle_pledge_blocker_${h.holdingRecordId}'),
                        leading: Icon(
                          AppIcons.lock,
                          color: colors.red,
                          size: AppTokens.iconSizeSmall,
                        ),
                        title: Text(
                          AppText.formatPartyAndTransactionId(
                            h.holdingTransactionId,
                            h.holdingPartyName,
                          ),
                        ),
                        subtitle: const Text(
                          AppText.settleBlockedSettleLenderFirst,
                        ),
                        trailing: const Icon(
                          AppIcons.arrowForward,
                          size: AppTokens.iconSizeSmall,
                        ),
                        onTap: () async {
                          final router = GoRouter.of(context);
                          await closeAppModal<LedgerRecord?>(context);
                          unawaited(
                            router.push(
                              AppRoute.recordDetail(h.holdingRecordId).path,
                            ),
                          );
                        },
                      ),
                  ],
                ),
              )
            else ...[
              KeyedSubtree(
                key: const Key('settle_date_field'),
                child: DateInputField(
                  key: _dateKey,
                  value: _settledDate,
                  minDate: preview.minSettleDate,
                  maxDate: today,
                  todayForFutureCheck: today,
                  label: AppText.pdfSettledOnLabel,
                  enabled: !_isSaving,
                  isLastField: true,
                  onChanged: (d) {
                    setState(() {
                      _settledDate = d;
                      _errorText = null;
                    });
                  },
                  onValidationError: (err) => setState(() => _dateError = err),
                ),
              ),
              if (preview.recordPeriod case final rp?) ...[
                const Gap(AppTokens.space8),
                Text(
                  AppText.formatPeriodLine(
                    rp.opening,
                    hasAdvances: rp.hasAdvances,
                  ),
                  key: const Key('settle_period_line'),
                  style: theme.textTheme.bodySmall,
                ),
                Text(
                  AppText.formatInterestChargedFor(rp.openingHalfMonths),
                  key: const Key('settle_charged_months_line'),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
              const Gap(AppTokens.space12),
              AppGlassCard(
                tonal: true,
                padding: const EdgeInsets.all(AppTokens.space12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppText.formatLabelAmount(
                        labels.interestLabel,
                        fin.totalInterest,
                      ),
                    ),
                    Text(
                      AppText.formatLabelAmount(
                        labels.receivedLabel,
                        fin.totalPaid,
                      ),
                    ),
                    const Gap(AppTokens.space4),
                    if (preview.hasRefundDue)
                      Text(
                        labels.formatSettleRefund(fin.overpaymentAmount),
                        key: const Key('settle_refund_blocker_text'),
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: colors.red,
                        ),
                      )
                    else
                      Text(
                        preview.hasUnpaidBalance
                            ? AppText.formatUnpaidWriteOffPreview(fin.totalDue)
                            : AppText.formatBalanceDueZero(),
                        key: const Key('settle_balance_preview_text'),
                        style: theme.textTheme.titleSmall,
                      ),
                  ],
                ),
              ),
              if (liveRecord.type.isBorrower &&
                  linkedLenderState.openCount > 0) ...[
                const Gap(AppTokens.space12),
                AppGlassCard(
                  key: const Key('settle_open_lenders_notice'),
                  tintColor: colors.amberContainer,
                  borderColor: colors.amber,
                  padding: const EdgeInsets.all(AppTokens.space12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppText.settleNoticeLinkedLendersTitle,
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: colors.amber,
                        ),
                      ),
                      const Gap(AppTokens.space6),
                      for (final r in linkedLenderState.rows)
                        if (r.status.isActive)
                          Padding(
                            padding: const EdgeInsets.only(
                              bottom: AppTokens.space4,
                            ),
                            child: Text(
                              '${r.lenderDisplayId} · ${r.lenderName} · ${r.transactionId} · ${AppText.formatYouOweToday(r.dueToday)}',
                              style: theme.textTheme.bodySmall?.copyWith(
                                fontFeatures: AppTokens.tabularFigures,
                              ),
                            ),
                          ),
                      const Gap(AppTokens.space4),
                      Text(
                        AppText.formatSettleNoticeLinkedLendersBody(
                          linkedLenderState.openDueToday,
                        ),
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ],
            if (_errorText != null) ...[
              const Gap(AppTokens.space12),
              Text(
                _errorText!,
                key: const Key('settle_error_text'),
                style: theme.textTheme.bodySmall?.copyWith(color: colors.red),
              ),
            ],
            const Gap(AppTokens.space24),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: AppTokens.space8,
              runSpacing: AppTokens.space8,
              children: [
                AppButton.ghost(
                  enabled: !_isSaving,
                  onPressed: () => closeAppModal<LedgerRecord?>(context),
                  child: const Text(AppText.actionCancel),
                ),
                AppButton(
                  key: const Key('settle_confirm_btn'),
                  enabled: canConfirm,
                  onPressed: () => _confirmSettle(liveRecord, today),
                  child: _isSaving
                      ? const SizedBox(
                          width: AppTokens.iconSizeSmall,
                          height: AppTokens.iconSizeSmall,
                          child: CircularProgressIndicator(
                            strokeWidth: AppTokens.space2,
                          ),
                        )
                      : const Text(AppText.actionSettle),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
