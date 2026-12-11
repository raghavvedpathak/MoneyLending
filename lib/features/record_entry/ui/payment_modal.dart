import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/clock/today_provider.dart';
import '../../../core/domain/date_only.dart';
import '../../../core/domain/exceptions.dart';
import '../../../core/domain/ledger_record.dart';
import '../../../core/domain/money.dart';
import '../../../core/domain/payment.dart';
import '../../../core/format/format.dart';
import '../../../core/ui/app_ui.dart';
import '../providers/record_detail_provider.dart';
import 'payment_delete_helper.dart';

/// Add Payment / Refund dialog/sheet (Step 1, Step 7, D55, D58, D67, J.3).
class PaymentModal extends ConsumerStatefulWidget {
  const PaymentModal({
    super.key,
    required this.initialRecord,
    required this.initialToday,
  });

  final LedgerRecord initialRecord;
  final DateOnly initialToday;

  static Future<Payment?> show(
    BuildContext context, {
    required LedgerRecord record,
    required DateOnly today,
  }) {
    return showAdaptiveModal<Payment>(
      context: context,
      builder: (_) => PaymentModal(
        initialRecord: record,
        initialToday: today,
      ),
    );
  }

  @override
  ConsumerState<PaymentModal> createState() => _PaymentModalState();
}

class _PaymentModalState extends ConsumerState<PaymentModal> {
  late int _loadedUpdatedAt;
  late DateOnly? _paymentDate;
  String _rawAmountText = '';
  bool _isRefund = false;
  bool _amountTouched = false;
  bool _isSaving = false;
  String? _submitErrorText;

  late final TextEditingController _notesController;
  final GlobalKey<DateInputFieldState> _dateKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _loadedUpdatedAt = widget.initialRecord.updatedAt;
    _paymentDate = widget.initialToday;
    _notesController = TextEditingController();
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  bool get _hasUnsavedChanges =>
      _rawAmountText.trim().isNotEmpty ||
      _notesController.text.trim().isNotEmpty ||
      _isRefund ||
      _paymentDate != widget.initialToday;

  Future<void> _requestClose() async {
    if (_isSaving) return;
    if (!_hasUnsavedChanges) {
      Navigator.of(context).pop<Payment?>(null);
      return;
    }
    final discard = await showDiscardChangesDialog(context);
    if (discard && mounted) {
      Navigator.of(context).pop<Payment?>(null);
    }
  }

  Future<void> _submit(
    LedgerRecord record,
    DateOnly today,
    PaymentDraftEvaluation eval,
  ) async {
    _dateKey.currentState?.validateNow();
    setState(() {
      _amountTouched = true;
      _submitErrorText = null;
    });

    final freshEval =
        ref.read(recordActionControllerProvider).evaluatePaymentDraft(
              record: record,
              today: today,
              rawAmountText: _rawAmountText,
              isRefund: _isRefund,
              amountTouched: true,
              paymentDate: _paymentDate,
              notesText: _notesController.text,
            );
    if (!freshEval.canSubmit ||
        _paymentDate == null ||
        freshEval.parsedAmount == null) {
      return;
    }

    setState(() => _isSaving = true);
    try {
      final trimmedNote = _notesController.text.trim();
      final created = await ref.read(recordActionControllerProvider).addPayment(
            recordId: record.id,
            amount: freshEval.parsedAmount!,
            isRefund: _isRefund,
            date: _paymentDate!,
            notes: trimmedNote.isEmpty ? null : trimmedNote,
            loadedUpdatedAt: _loadedUpdatedAt,
            today: today,
          );
      if (mounted) {
        Navigator.of(context).pop<Payment?>(created);
      }
    } on StaleRecordException {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _submitErrorText = AppText.errorRecordChangedConcurrently;
      });
    } on RecordStatusException catch (e) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _submitErrorText =
            'Record is ${e.actualStatus} and cannot accept payments.';
      });
    } on PaymentValidationException catch (e) {
      if (mounted) {
        setState(() {
          _isSaving = false;
          _submitErrorText = e.message;
        });
      }
    } on DomainValidationException catch (e) {
      if (mounted) {
        setState(() {
          _isSaving = false;
          _submitErrorText = e.field == 'notes'
              ? AppText.errorPaymentNoteTooLong
              : e.message;
        });
      }
    } on Object catch (e) {
      if (mounted) {
        setState(() {
          _isSaving = false;
          _submitErrorText = e.toString();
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
    final eval = ref.read(recordActionControllerProvider).evaluatePaymentDraft(
          record: liveRecord,
          today: today,
          rawAmountText: _rawAmountText,
          isRefund: _isRefund,
          amountTouched: _amountTouched,
          paymentDate: _paymentDate,
          notesText: _notesController.text,
        );
    final fin = eval.currentFinancials;
    final theme = Theme.of(context);
    final colors = context.appColors;

    return UnsavedChangesPopScope(
      hasUnsavedChanges: _hasUnsavedChanges && !_isSaving,
      child: AppShortcuts(
        onClose: _requestClose,
        child: SingleChildScrollView(
          key: const Key('payment_modal'),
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
                    icon: AppIcons.ledger,
                    size: 36,
                    backgroundColor: theme.colorScheme.secondaryContainer,
                    foregroundColor: theme.colorScheme.secondary,
                  ),
                  const Gap(AppTokens.space12),
                  Expanded(
                    child: Text(
                      AppText.actionAddPayment,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  AppIconButton.ghost(
                    enabled: !_isSaving,
                    onPressed: _requestClose,
                    icon: const Icon(AppIcons.close),
                  ),
                ],
              ),
              const Gap(AppTokens.space8),
              AppGlassCard(
                tonal: true,
                padding: const EdgeInsets.all(AppTokens.space12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${liveRecord.transactionId} · ${labels.totalDueLabel}: ${formatCurrency(fin.totalDue)}',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const Gap(AppTokens.space4),
                    Text(
                      'Outstanding Interest: ${formatCurrency(fin.outstandingInterest)} · Principal: ${formatCurrency(fin.outstandingPrincipal)}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    if (fin.overpaymentAmount > Money.zero) ...[
                      const Gap(AppTokens.space4),
                      Text(
                        '${labels.refundBannerLabel}: ${formatCurrency(fin.overpaymentAmount)}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.red,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const Gap(AppTokens.space12),
              InkWell(
                key: const Key('payment_refund_toggle'),
                borderRadius: BorderRadius.circular(AppTokens.radius8),
                onTap: _isSaving
                    ? null
                    : () => setState(() {
                          _isRefund = !_isRefund;
                          _submitErrorText = null;
                        }),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(vertical: AppTokens.space8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          labels.refundToggleLabel,
                          style: theme.textTheme.bodyMedium,
                        ),
                      ),
                      AppSwitch(
                        value: _isRefund,
                        enabled: !_isSaving,
                        onChanged: _isSaving
                            ? null
                            : (val) => setState(() {
                                  _isRefund = val;
                                  _submitErrorText = null;
                                }),
                      ),
                    ],
                  ),
                ),
              ),
              const Gap(AppTokens.space8),
              MoneyInputField(
                key: const Key('payment_amount_field'),
                rawValueText: _rawAmountText,
                label: _isRefund
                    ? '${labels.refundToggleLabel} Amount *'
                    : 'Amount *',
                errorText: eval.amountError,
                enabled: !_isSaving,
                allowUnformattedDecimalValidation: true,
                onRawChanged: (raw) {
                  setState(() {
                    _rawAmountText = raw;
                    _amountTouched = true;
                    _submitErrorText = null;
                  });
                },
              ),
              const Gap(AppTokens.space12),
              KeyedSubtree(
                key: const Key('payment_date_field'),
                child: DateInputField(
                  key: _dateKey,
                  value: _paymentDate,
                  minDate: liveRecord.startDate,
                  maxDate: today,
                  enforceRangeErrors: false,
                  label: 'Payment date',
                  enabled: !_isSaving,
                  errorText: eval.dateError,
                  onChanged: (d) {
                    setState(() {
                      _paymentDate = d;
                      _submitErrorText = null;
                    });
                  },
                ),
              ),
              const Gap(AppTokens.space12),
              AppFormField(
                label: AppText.paymentNoteLabel,
                errorText: eval.noteError,
                child: AppInput(
                  key: const Key('payment_notes_field'),
                  controller: _notesController,
                  enabled: !_isSaving,
                  placeholder: const Text(AppText.paymentNoteHint),
                  inputFormatters: [
                    LengthLimitingTextInputFormatter(200),
                  ],
                  onChanged: (_) => setState(() => _submitErrorText = null),
                ),
              ),
              if (eval.previewNewTotalDue != null) ...[
                const Gap(AppTokens.space12),
                AppGlassCard(
                  key: const Key('payment_live_preview_card'),
                  tintColor: theme.colorScheme.primaryContainer
                      .withValues(alpha: 0.55),
                  padding: const EdgeInsets.all(AppTokens.space12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Projected allocation',
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: theme.colorScheme.onPrimaryContainer,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const Gap(AppTokens.space4),
                      Text(
                        'Interest: ${formatCurrency(eval.previewInterestPaid!)} · Principal: ${formatCurrency(eval.previewPrincipalPaid!)}',
                      ),
                      Text(
                        '${labels.totalDueLabel} after: ${formatCurrency(eval.previewNewTotalDue!)}',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              if (liveRecord.payments.isNotEmpty) ...[
                const Gap(AppTokens.space12),
                Text(
                  'Payment history (${liveRecord.payments.length})',
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const Gap(AppTokens.space4),
                for (final p in liveRecord.payments)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: AppTokens.space4,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${p.paymentId} · ${formatDate(p.date)} · ${formatCurrency(p.amount)}',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                              if (p.notes != null && p.notes!.isNotEmpty)
                                Text(
                                  p.notes!,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                      AppTooltip(
                        builder: (_) => const Text('Delete payment'),
                        child: AppIconButton.ghost(
                          key: ValueKey('modal_delete_payment_btn_${p.id}'),
                          enabled: !_isSaving,
                          icon: const Icon(AppIcons.delete, size: 18),
                          onPressed: () async {
                            final deleted = await confirmAndDeletePayment(
                              context: context,
                              ref: ref,
                              record: liveRecord,
                              payment: p,
                              loadedUpdatedAt: _loadedUpdatedAt,
                            );
                            if (deleted && mounted) {
                              final latestUpdatedAt = await ref
                                  .read(recordActionControllerProvider)
                                  .fetchLatestUpdatedAt(liveRecord.id);
                              if (latestUpdatedAt != null && mounted) {
                                setState(() {
                                  _loadedUpdatedAt = latestUpdatedAt;
                                });
                              }
                            }
                          },
                        ),
                      ),
                    ],
                  ),
              ],
              if (_submitErrorText != null) ...[
                const Gap(AppTokens.space12),
                Text(
                  _submitErrorText!,
                  key: const Key('payment_submit_error_text'),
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
                    onPressed: _requestClose,
                    child: const Text(AppText.actionCancel),
                  ),
                  AppButton(
                    key: const Key('payment_save_btn'),
                    enabled: !_isSaving && eval.canSubmit,
                    onPressed: () => _submit(liveRecord, today, eval),
                    child: _isSaving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text(AppText.actionSave),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
