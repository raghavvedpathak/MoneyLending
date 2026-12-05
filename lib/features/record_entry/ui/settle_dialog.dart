import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/clock/today_provider.dart';
import '../../../core/data/providers/repository_providers.dart';
import '../../../core/domain/date_only.dart';
import '../../../core/domain/exceptions.dart';
import '../../../core/domain/ledger_record.dart';
import '../../../core/engine/ledger_engine.dart';
import '../../../core/format/format.dart';
import '../../../core/ui/app_ui.dart';

/// Settle dialog/sheet with `"Settled on"` DateInputField (`min = later of start/latest payment`,
/// `max = today`), refund blocker, unpaid write-off confirmation, and `StaleRecordException` guard (§Step 7).
class SettleDialog extends ConsumerStatefulWidget {
  final LedgerRecord initialRecord;
  final DateOnly initialToday;

  const SettleDialog({
    super.key,
    required this.initialRecord,
    required this.initialToday,
  });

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

  DateOnly _minSettleDate(LedgerRecord record) {
    DateOnly minDate = record.startDate;
    for (final p in record.payments) {
      if (p.date.isAfter(minDate)) {
        minDate = p.date;
      }
    }
    return minDate;
  }

  Future<void> _confirmSettle(LedgerRecord record, DateOnly today) async {
    final dateValid = _dateKey.currentState?.validateNow() ?? true;
    final settledOn = _settledDate;
    if (!dateValid || settledOn == null || _dateError != null) return;

    final fin = calculateRecordFinancials(record, settledOn);
    if (fin.overpaymentAmount > Money.zero) {
      final labels = RecordLabels.forType(record.type);
      setState(() {
        _errorText = labels.formatSettleRefund(fin.overpaymentAmount);
      });
      return;
    }

    if (fin.totalDue > Money.zero) {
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
      final settled = await ref.read(recordRepositoryProvider).settleRecord(
            record.id,
            writeOffAmount: fin.totalDue,
            settledDate: settledOn,
            loadedUpdatedAt: _loadedUpdatedAt,
          );
      if (mounted) {
        await closeAppModal<LedgerRecord?>(context, settled);
      }
    } on StaleRecordException {
      if (!mounted) return;
      ref.invalidate(recordByIdProvider(record.id));
      setState(() {
        _isSaving = false;
        _errorText = AppText.errorRecordChangedConcurrently;
      });
    } on RecordStatusException catch (e) {
      if (!mounted) return;
      ref.invalidate(recordByIdProvider(record.id));
      setState(() {
        _isSaving = false;
        _errorText = 'Record is already ${e.actualStatus}.';
      });
    } on ItemPledgedException catch (e) {
      if (mounted) {
        setState(() {
          _isSaving = false;
          _errorText = e.toString();
        });
      }
    } on RefundDueException {
      final labels = RecordLabels.forType(record.type);
      if (mounted) {
        setState(() {
          _isSaving = false;
          _errorText = labels.formatSettleRefund(fin.overpaymentAmount);
        });
      }
    } catch (e) {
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
        ref.watch(recordByIdProvider(widget.initialRecord.id)).asData?.value ??
            widget.initialRecord;
    final today = ref.watch(todayProvider);
    final labels = RecordLabels.forType(liveRecord.type);
    final minDate = _minSettleDate(liveRecord);
    final effectiveDate = _settledDate ?? today;
    final fin = calculateRecordFinancials(liveRecord, effectiveDate);
    final hasRefundDue = fin.overpaymentAmount > Money.zero;
    final theme = Theme.of(context);
    final colors = context.appColors;

    return SingleChildScrollView(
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
                size: 36,
                backgroundColor: theme.colorScheme.secondaryContainer,
                foregroundColor: theme.colorScheme.secondary,
              ),
              const Gap(AppTokens.space12),
              Expanded(
                child: Text(
                  '${AppText.actionSettle} ${liveRecord.transactionId}',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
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

          KeyedSubtree(
            key: const Key('settle_date_field'),
            child: DateInputField(
              key: _dateKey,
              value: _settledDate,
              minDate: minDate,
              maxDate: today,
              todayForFutureCheck: today,
              label: 'Settled on',
              enabled: !_isSaving,
              onChanged: (d) {
                setState(() {
                  _settledDate = d;
                  _errorText = null;
                });
              },
              onValidationError: (err) {
                setState(() => _dateError = err);
              },
            ),
          ),
          const Gap(AppTokens.space12),

          AppGlassCard(
            tonal: true,
            padding: const EdgeInsets.all(AppTokens.space12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${labels.interestLabel}: ${formatCurrency(fin.totalInterest)}'),
                Text('${labels.receivedLabel}: ${formatCurrency(fin.totalPaid)}'),
                const Gap(AppTokens.space4),
                if (hasRefundDue)
                  Text(
                    labels.formatSettleRefund(fin.overpaymentAmount),
                    key: const Key('settle_refund_blocker_text'),
                    style: TextStyle(
                      color: colors.red,
                      fontWeight: FontWeight.w600,
                    ),
                  )
                else
                  Text(
                    fin.totalDue > Money.zero
                        ? 'Unpaid balance (write-off): ${formatCurrency(fin.totalDue)}'
                        : 'Balance due: ${formatCurrency(Money.zero)}',
                    key: const Key('settle_balance_preview_text'),
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
              ],
            ),
          ),

          if (_errorText != null) ...[
            const Gap(AppTokens.space12),
            Text(
              _errorText!,
              key: const Key('settle_error_text'),
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.red,
              ),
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
                enabled: !(_isSaving ||
                    hasRefundDue ||
                    _settledDate == null ||
                    _dateError != null),
                onPressed: () => _confirmSettle(liveRecord, today),
                child: _isSaving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text(AppText.actionSettle),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
