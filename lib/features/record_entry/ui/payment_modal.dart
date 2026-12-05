import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/clock/today_provider.dart';
import '../../../core/data/providers/repository_providers.dart';
import '../../../core/domain/caps.dart';
import '../../../core/domain/date_only.dart';
import '../../../core/domain/exceptions.dart';
import '../../../core/domain/ledger_record.dart';
import '../../../core/domain/payment.dart';
import '../../../core/engine/ledger_engine.dart';
import '../../../core/format/format.dart';
import '../../../core/ui/app_ui.dart';
import 'payment_delete_helper.dart';

/// Add Payment / Refund dialog/sheet (§Step 7, R614-6, R614-7, D58).
///
/// Captures `loadedUpdatedAt` on open for R63-11 concurrency protection, validates
/// live via `checkPaymentInsert`, passes `beforeStart` / `inFuture` messages
/// solely from `checkPaymentInsert` into [DateInputField.errorText], and updates
/// projected splits & Total Due live on any change.
class PaymentModal extends ConsumerStatefulWidget {
  final LedgerRecord initialRecord;
  final DateOnly initialToday;

  const PaymentModal({
    super.key,
    required this.initialRecord,
    required this.initialToday,
  });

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
  late final int _loadedUpdatedAt;
  late DateOnly? _paymentDate;
  String _rawAmountText = '';
  Money? _enteredAmount;
  bool _isRefund = false;
  bool _amountTouched = false;
  bool _isSaving = false;

  late final TextEditingController _notesController;
  final GlobalKey<DateInputFieldState> _dateKey = GlobalKey();

  String? _amountErrorText;
  String? _dateErrorText;
  String? _submitErrorText;

  @override
  void initState() {
    super.initState();
    _loadedUpdatedAt = widget.initialRecord.updatedAt;
    _paymentDate = widget.initialToday;
    _notesController = TextEditingController();
    _recomputeValidation();
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  bool _isDateCheck(PaymentCheck check) {
    return check == PaymentCheck.beforeStart ||
        check == PaymentCheck.inFuture ||
        check == PaymentCheck.refundBeforePayment;
  }

  void _recomputeValidation({LedgerRecord? liveRecord, DateOnly? today}) {
    final record = liveRecord ?? widget.initialRecord;
    final effectiveToday = today ?? widget.initialToday;
    final date = _paymentDate;

    _amountErrorText = null;
    _dateErrorText = null;

    if (date == null) {
      return;
    }

    final parsedStatus = parseMoneyInputWithStatus(
      _rawAmountText,
      maxPaise: LedgerCaps.maxPaymentPaise,
    );
    final hasExtraDecimals =
        parsedStatus.status == DecimalParseStatus.tooManyDecimals;
    final exceedsMax = parsedStatus.status == DecimalParseStatus.exceedsMax;
    final candidateAmount = exceedsMax
        ? Money(LedgerCaps.maxPaymentPaise + 1)
        : (_enteredAmount ?? parsedStatus.money);

    // Date check via checkPaymentInsert even before amount is typed
    final dateOnlyCheck = checkPaymentInsert(
      record: record,
      enteredAmount: candidateAmount != null && candidateAmount > Money.zero
          ? candidateAmount
          : const Money(1),
      isRefund: _isRefund,
      date: date,
      today: effectiveToday,
    );
    if (dateOnlyCheck.check == PaymentCheck.beforeStart ||
        dateOnlyCheck.check == PaymentCheck.inFuture) {
      _dateErrorText = AppText.paymentCheckMessage(
        dateOnlyCheck,
        startDate: record.startDate,
      );
      if (!_amountTouched && candidateAmount == null && !hasExtraDecimals) {
        return;
      }
    }

    if (!_amountTouched && candidateAmount == null && !hasExtraDecimals) {
      return;
    }

    final result = checkPaymentInsert(
      record: record,
      enteredAmount: candidateAmount,
      hasExtraDecimals: hasExtraDecimals,
      isRefund: _isRefund,
      date: date,
      today: effectiveToday,
    );

    if (!result.check.isOk) {
      final msg = AppText.paymentCheckMessage(
        result,
        startDate: record.startDate,
      );
      if (_isDateCheck(result.check)) {
        _dateErrorText = msg;
      } else {
        _amountErrorText = msg;
      }
    }
  }

  ({
    Money? newTotalDue,
    Money? interestPaid,
    Money? principalPaid,
  }) _computeLivePreview(LedgerRecord record, DateOnly today) {
    if (_paymentDate == null ||
        _dateErrorText != null ||
        _amountErrorText != null) {
      return (newTotalDue: null, interestPaid: null, principalPaid: null);
    }
    final amount = _enteredAmount;
    if (amount == null || amount <= Money.zero) {
      return (newTotalDue: null, interestPaid: null, principalPaid: null);
    }

    final result = checkPaymentInsert(
      record: record,
      enteredAmount: amount,
      isRefund: _isRefund,
      date: _paymentDate!,
      today: today,
    );
    if (!result.check.isOk) {
      return (newTotalDue: null, interestPaid: null, principalPaid: null);
    }

    final signedAmount = _isRefund ? -amount : amount;
    final draft = Payment.draft(
      recordId: record.id,
      amount: signedAmount,
      date: _paymentDate!,
      paymentId: 'PREVIEW',
    );
    final simulated = record.copyWith(
      payments: [...record.payments, draft],
    );
    final reallocated = reallocatePayments(simulated);
    final inserted = reallocated.firstWhere((p) => p.id == draft.id);
    final nextFin = calculateRecordFinancials(
      simulated.copyWith(payments: reallocated),
      today,
    );
    return (
      newTotalDue: nextFin.totalDue,
      interestPaid: inserted.interestPaid,
      principalPaid: inserted.principalPaid,
    );
  }

  Future<void> _submit(LedgerRecord record, DateOnly today) async {
    _dateKey.currentState?.validateNow();
    setState(() {
      _amountTouched = true;
      _submitErrorText = null;
      _recomputeValidation(liveRecord: record, today: today);
    });

    if (_paymentDate == null ||
        _dateErrorText != null ||
        _amountErrorText != null) {
      return;
    }

    final mag = _enteredAmount;
    if (mag == null || mag <= Money.zero) return;

    final signedAmount = _isRefund ? -mag : mag;
    setState(() => _isSaving = true);

    try {
      final created = await ref.read(recordRepositoryProvider).addPayment(
            recordId: record.id,
            amount: signedAmount,
            date: _paymentDate!,
            notes: _notesController.text.trim().isEmpty
                ? null
                : _notesController.text.trim(),
            loadedUpdatedAt: _loadedUpdatedAt,
            allowOverpay: false,
            today: today,
          );
      if (mounted) {
        await closeAppModal<Payment?>(context, created);
      }
    } on StaleRecordException {
      if (!mounted) return;
      ref.invalidate(recordByIdProvider(record.id));
      setState(() {
        _isSaving = false;
        _submitErrorText = AppText.errorRecordChangedConcurrently;
      });
    } on RecordStatusException catch (e) {
      if (!mounted) return;
      ref.invalidate(recordByIdProvider(record.id));
      setState(() {
        _isSaving = false;
        _submitErrorText =
            'Record is ${e.actualStatus} and cannot accept payments.';
      });
    } on PaymentValidationException catch (e) {
      if (mounted) {
        setState(() {
          _isSaving = false;
          _recomputeValidation(liveRecord: record, today: today);
          if (_amountErrorText == null && _dateErrorText == null) {
            _submitErrorText = e.message;
          }
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSaving = false;
          _submitErrorText = e.toString();
        });
      }
    }
  }

  void _toggleRefund(
    bool val, {
    required LedgerRecord liveRecord,
    required DateOnly today,
  }) {
    if (_isSaving) return;
    setState(() {
      _isRefund = val;
      _submitErrorText = null;
      _recomputeValidation(
        liveRecord: liveRecord,
        today: today,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final liveRecord =
        ref.watch(recordByIdProvider(widget.initialRecord.id)).asData?.value ??
            widget.initialRecord;
    final today = ref.watch(todayProvider);
    final labels = RecordLabels.forType(liveRecord.type);
    final fin = calculateRecordFinancials(liveRecord, today);
    final preview = _computeLivePreview(liveRecord, today);
    final theme = Theme.of(context);
    final colors = context.appColors;

    final canSubmit = !_isSaving &&
        _paymentDate != null &&
        _enteredAmount != null &&
        _enteredAmount! > Money.zero &&
        _dateErrorText == null &&
        _amountErrorText == null;

    return SingleChildScrollView(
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
                onPressed: () => closeAppModal<Payment?>(context),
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
                    style: TextStyle(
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
                : () => _toggleRefund(
                      !_isRefund,
                      liveRecord: liveRecord,
                      today: today,
                    ),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: AppTokens.space8),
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
                        : (val) => _toggleRefund(
                              val,
                              liveRecord: liveRecord,
                              today: today,
                            ),
                  ),
                ],
              ),
            ),
          ),
          const Gap(AppTokens.space8),

          MoneyInputField(
            key: const Key('payment_amount_field'),
            rawValueText: _rawAmountText,
            label: _isRefund ? '${labels.refundToggleLabel} Amount *' : 'Amount *',
            errorText: _amountErrorText,
            enabled: !_isSaving,
            allowUnformattedDecimalValidation: true,
            onRawChanged: (raw) {
              setState(() {
                _rawAmountText = raw;
                _amountTouched = true;
                _submitErrorText = null;
                final parsed = parseMoneyInputWithStatus(
                  raw,
                  maxPaise: LedgerCaps.maxPaymentPaise,
                );
                _enteredAmount = parsed.money;
                _recomputeValidation(liveRecord: liveRecord, today: today);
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
              errorText: _dateErrorText,
              onChanged: (d) {
                setState(() {
                  _paymentDate = d;
                  _submitErrorText = null;
                  _recomputeValidation(liveRecord: liveRecord, today: today);
                });
              },
            ),
          ),
          const Gap(AppTokens.space12),

          AppFormField(
            label: 'Notes (optional)',
            child: AppInput(
              key: const Key('payment_notes_field'),
              controller: _notesController,
              enabled: !_isSaving,
            ),
          ),

          if (preview.newTotalDue != null) ...[
            const Gap(AppTokens.space12),
            AppGlassCard(
              key: const Key('payment_live_preview_card'),
              tintColor: theme.colorScheme.primaryContainer.withValues(
                alpha: 0.55,
              ),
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
                    'Interest: ${formatCurrency(preview.interestPaid!)} · Principal: ${formatCurrency(preview.principalPaid!)}',
                  ),
                  Text(
                    '${labels.totalDueLabel} after: ${formatCurrency(preview.newTotalDue!)}',
                    style: const TextStyle(fontWeight: FontWeight.w600),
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
                children: [
                  Expanded(
                    child: Text(
                      '${p.paymentId} · ${formatDate(p.date)} · ${formatCurrency(p.amount)}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  AppTooltip(
                    builder: (_) => const Text('Delete payment'),
                    child: AppIconButton.ghost(
                      key: ValueKey('modal_delete_payment_btn_${p.id}'),
                      enabled: !_isSaving,
                      icon: const Icon(AppIcons.delete, size: 18),
                      onPressed: () => confirmAndDeletePayment(
                        context: context,
                        ref: ref,
                        record: liveRecord,
                        payment: p,
                        loadedUpdatedAt: _loadedUpdatedAt,
                      ),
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
                onPressed: () => closeAppModal<Payment?>(context),
                child: const Text(AppText.actionCancel),
              ),
              AppButton(
                key: const Key('payment_save_btn'),
                enabled: canSubmit,
                onPressed: () => _submit(liveRecord, today),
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
    );
  }
}
