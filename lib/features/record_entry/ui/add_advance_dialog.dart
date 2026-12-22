import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/clock/today_provider.dart';
import '../../../core/domain/advance.dart';
import '../../../core/domain/date_only.dart';
import '../../../core/domain/exceptions.dart';
import '../../../core/domain/ledger_record.dart';
import '../../../core/domain/money.dart';
import '../../../core/ui/app_text.dart';
import '../../../core/ui/app_ui.dart';
import '../providers/record_detail_provider.dart';

/// Adaptive modal for adding an additional advance on an ACTIVE record (D92, D94, D98, D82).
class AddAdvanceDialog extends ConsumerStatefulWidget {
  const AddAdvanceDialog({
    super.key,
    required this.initialRecord,
    required this.initialToday,
  });

  final LedgerRecord initialRecord;
  final DateOnly initialToday;

  static Future<Advance?> show(
    BuildContext context, {
    required LedgerRecord record,
    required DateOnly today,
  }) {
    return showAdaptiveModal<Advance>(
      context: context,
      builder: (_) => AddAdvanceDialog(
        initialRecord: record,
        initialToday: today,
      ),
    );
  }

  @override
  ConsumerState<AddAdvanceDialog> createState() => _AddAdvanceDialogState();
}

class _AddAdvanceDialogState extends ConsumerState<AddAdvanceDialog> {
  late final int _loadedUpdatedAt;
  late DateOnly? _advanceDate;
  String _rawAmountText = '';
  bool _amountTouched = false;
  final TextEditingController _noteCtrl = TextEditingController();
  bool _isSaving = false;
  String? _submitError;

  final GlobalKey<DateInputFieldState> _dateKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _loadedUpdatedAt = widget.initialRecord.updatedAt;
    final end = widget.initialRecord.endDate;
    _advanceDate = (end != null && end < widget.initialToday)
        ? end
        : widget.initialToday;
  }

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit(
    LedgerRecord record,
    DateOnly today,
    AdvanceDraftEvaluation eval,
  ) async {
    if (_isSaving) return;
    setState(() {
      _amountTouched = true;
      _submitError = null;
    });
    final dateValid = _dateKey.currentState?.validateNow() ?? true;
    final date = _advanceDate;
    if (!dateValid || date == null || !eval.canSubmit || eval.parsedAmount == null) {
      return;
    }

    if (eval.recalculatesPaymentsCount > 0 &&
        eval.currentTotalDue != null &&
        eval.previewNewTotalDue != null) {
      final confirmed = await showAppDialog<bool>(
        context: context,
        builder: (dialogCtx) => AppDialog.alert(
          title: const Text(AppText.recalculateSplitsTitle),
          actions: [
            AppButton.ghost(
              key: const Key('advance_resplit_cancel_btn'),
              onPressed: () => closeAppModal<bool>(dialogCtx, false),
              child: const Text(AppText.actionCancel),
            ),
            AppButton(
              key: const Key('advance_resplit_confirm_btn'),
              onPressed: () => closeAppModal<bool>(dialogCtx, true),
              child: const Text(AppText.actionConfirm),
            ),
          ],
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(AppText.formatRecalculatesSplits(eval.recalculatesPaymentsCount)),
              const Gap(AppTokens.space12),
              Text(AppText.formatPreviousTotalDue(eval.currentTotalDue!)),
              Text(AppText.formatNewTotalDue(eval.previewNewTotalDue!)),
            ],
          ),
        ),
      );
      if (confirmed != true || !mounted) return;
    }

    setState(() => _isSaving = true);
    try {
      final created = await ref.read(recordActionControllerProvider).addAdvance(
            recordId: record.id,
            draft: AdvanceDraft(
              amount: eval.parsedAmount!,
              date: date,
              notes: _noteCtrl.text.trim().isEmpty ? null : _noteCtrl.text.trim(),
              overLendableBy: eval.overLendableBy,
            ),
            loadedUpdatedAt: _loadedUpdatedAt,
            today: today,
          );
      if (mounted) {
        await closeAppModal<Advance?>(context, created);
      }
    } on StaleRecordException {
      if (mounted) {
        setState(() {
          _isSaving = false;
          _submitError = AppText.errorRecordChangedConcurrently;
        });
      }
    } on RecordStatusException catch (e) {
      if (mounted) {
        setState(() {
          _isSaving = false;
          _submitError = AppText.formatRecordAlreadyStatus(e.actualStatus);
        });
      }
    } on InvalidAdvanceException catch (e) {
      if (mounted) {
        setState(() {
          _isSaving = false;
          _submitError = AppText.advanceCheckMessage(
            e.result,
            startDate: record.startDate,
            endDate: record.endDate,
          );
        });
      }
    } on Object catch (e) {
      if (mounted) {
        setState(() {
          _isSaving = false;
          _submitError = e.toString();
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
    final currentRates = ref.watch(recordDetailCurrentRatesProvider);
    final labels = RecordLabels.forType(liveRecord.type);
    final theme = Theme.of(context);
    final colors = context.appColors;

    final maxDate = (liveRecord.endDate != null && liveRecord.endDate! < today)
        ? liveRecord.endDate!
        : today;

    final eval = ref.read(recordActionControllerProvider).evaluateAdvanceDraft(
          record: liveRecord,
          rates: currentRates,
          today: today,
          rawAmountText: _rawAmountText,
          amountTouched: _amountTouched,
          advanceDate: _advanceDate,
          notesText: _noteCtrl.text,
        );

    final isOverLendable = eval.overLendableBy > Money.zero;
    final primaryLabel =
        isOverLendable ? AppText.actionAddAnyway : labels.advanceActionLabel;

    return AppFormScope(
      onSubmit: eval.canSubmit && !_isSaving
          ? () => _submit(liveRecord, today, eval)
          : null,
      onCancel: _isSaving ? null : () => closeAppModal<Advance?>(context),
      enablePopScope: false,
      child: SingleChildScrollView(
        key: const Key('add_advance_dialog'),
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
                  icon: AppIcons.add,
                  size: AppTokens.space40,
                  backgroundColor: colors.partyContainer(
                    isBorrower: liveRecord.type.isBorrower,
                  ),
                  foregroundColor: colors.partyAccent(
                    isBorrower: liveRecord.type.isBorrower,
                  ),
                ),
                const Gap(AppTokens.space12),
                Expanded(
                  child: Text(
                    labels.advanceActionLabel,
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                AppIconButton.ghost(
                  enabled: !_isSaving,
                  onPressed: () => closeAppModal<Advance?>(context),
                  icon: const Icon(AppIcons.close),
                ),
              ],
            ),
            const Gap(AppTokens.space12),
            KeyedSubtree(
              key: const Key('advance_date_field'),
              child: DateInputField(
                key: _dateKey,
                value: _advanceDate,
                minDate: liveRecord.startDate,
                maxDate: maxDate,
                todayForFutureCheck: today,
                label: AppText.fieldAdvanceDate,
                enabled: !_isSaving,
                errorText: eval.dateError,
                onChanged: (d) => setState(() {
                  _advanceDate = d;
                  _submitError = null;
                }),
              ),
            ),
            if (eval.headroom != null) ...[
              const Gap(AppTokens.space12),
              AppGlassCard(
                tonal: true,
                padding: const EdgeInsets.all(AppTokens.space12),
                child: Text(
                  AppText.formatAdvanceHeadroomLine(eval.headroom!),
                  key: const Key('advance_headroom_text'),
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: eval.headroom!.headroom.isNegative
                        ? colors.red
                        : theme.colorScheme.onSurface,
                    fontFeatures: AppTokens.tabularFigures,
                  ),
                ),
              ),
            ],
            const Gap(AppTokens.space12),
            MoneyInputField(
              key: const Key('advance_amount_field'),
              value: eval.parsedAmount,
              rawValueText: _rawAmountText,
              allowUnformattedDecimalValidation: true,
              enabled: !_isSaving,
              label: AppText.pdfColAmount,
              errorText: eval.amountError,
              onRawChanged: (raw) => setState(() {
                _rawAmountText = raw;
                _amountTouched = true;
                _submitError = null;
              }),
            ),
            const Gap(AppTokens.space12),
            AppFormField(
              label: AppText.fieldAdvanceNoteOptional,
              errorText: eval.noteError,
              child: AppTextField(
                key: const Key('advance_note_field'),
                controller: _noteCtrl,
                enabled: !_isSaving,
                isLastField: true,
                onChanged: (_) => setState(() => _submitError = null),
              ),
            ),
            if (eval.canSubmit &&
                _advanceDate != null &&
                eval.previewNewTotalDue != null) ...[
              const Gap(AppTokens.space12),
              AppGlassCard(
                tonal: true,
                padding: const EdgeInsets.all(AppTokens.space12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppText.formatAdvanceInterestRunsFrom(
                        _advanceDate!,
                        liveRecord.interestRate,
                      ),
                      style: theme.textTheme.bodySmall,
                    ),
                    const Gap(AppTokens.space4),
                    Text(
                      AppText.formatNewTotalDue(eval.previewNewTotalDue!),
                      key: const Key('advance_new_total_due_text'),
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontFeatures: AppTokens.tabularFigures,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (isOverLendable &&
                eval.headroom != null &&
                eval.previewNewTotalDue != null) ...[
              const Gap(AppTokens.space12),
              AppGlassCard(
                key: const Key('advance_over_lendable_warning'),
                tintColor: colors.amberContainer,
                borderColor: colors.amber,
                padding: const EdgeInsets.all(AppTokens.space12),
                child: Text(
                  AppText.formatAdvanceOverLendableWarning(
                    newTotalDue: eval.previewNewTotalDue!,
                    overBy: eval.overLendableBy,
                    lendableToday: eval.headroom!.lendableToday,
                  ),
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: theme.colorScheme.onSurface,
                  ),
                ),
              ),
            ],
            if (eval.recalculatesPaymentsCount > 0) ...[
              const Gap(AppTokens.space8),
              Text(
                AppText.formatRecalculatesSplits(eval.recalculatesPaymentsCount),
                style: theme.textTheme.bodySmall?.copyWith(color: colors.amber),
              ),
            ],
            if (_submitError != null) ...[
              const Gap(AppTokens.space12),
              Text(
                _submitError!,
                key: const Key('advance_submit_error'),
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
                  onPressed: () => closeAppModal<Advance?>(context),
                  child: const Text(AppText.actionCancel),
                ),
                AppButton(
                  key: const Key('advance_save_btn'),
                  enabled: eval.canSubmit && !_isSaving,
                  onPressed: () => _submit(liveRecord, today, eval),
                  child: _isSaving
                      ? const SizedBox(
                          width: AppTokens.iconSizeSmall,
                          height: AppTokens.iconSizeSmall,
                          child: CircularProgressIndicator(
                            strokeWidth: AppTokens.space2,
                          ),
                        )
                      : Text(primaryLabel),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
