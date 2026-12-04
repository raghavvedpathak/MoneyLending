import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/providers/repository_providers.dart';
import '../../../core/domain/caps.dart';
import '../../../core/domain/custody.dart';
import '../../../core/domain/date_only.dart';
import '../../../core/domain/ledger_item.dart';
import '../../../core/domain/ledger_record.dart';
import '../../../core/domain/party.dart';
import '../../../core/domain/party_option.dart';
import '../../../core/domain/record_type.dart';
import '../../../core/engine/ledger_engine.dart';
import '../../../core/format/format.dart';
import '../../../core/navigation/entry_callbacks.dart';
import '../../../core/ui/app_ui.dart';
import '../providers/add_edit_record_provider.dart';
import '../providers/item_entry_notifier.dart';
import 'full_screen_photo_viewer.dart';
import 'item_entry_subform.dart';

/// Add / Edit Ledger Record form shown as a scrollable bottom sheet in Compact
/// (< 600 dp) or centered 640 dp dialog from 600 dp (§Step 6).
class AddEditRecordBottomSheet extends ConsumerStatefulWidget {
  final String? recordId;
  final RecordType? initialType;
  final Future<PartyOption?> Function(BuildContext context)? onCreateBorrower;
  final Future<PartyOption?> Function(BuildContext context)? onCreateLender;

  const AddEditRecordBottomSheet({
    super.key,
    this.recordId,
    this.initialType,
    this.onCreateBorrower,
    this.onCreateLender,
  }) : assert(recordId != null || initialType != null);

  /// Launches via [showAdaptiveModal] so Compact shows a bottom sheet
  /// and >= 600 dp shows a centered max-640 dp dialog.
  static Future<LedgerRecord?> show(
    BuildContext context, {
    String? recordId,
    RecordType? initialType,
    Future<PartyOption?> Function(BuildContext context)? onCreateBorrower,
    Future<PartyOption?> Function(BuildContext context)? onCreateLender,
  }) {
    assert(recordId != null || initialType != null);
    return showAdaptiveModal<LedgerRecord>(
      context: context,
      builder: (_) => AddEditRecordBottomSheet(
        recordId: recordId,
        initialType: initialType,
        onCreateBorrower: onCreateBorrower,
        onCreateLender: onCreateLender,
      ),
    );
  }

  @override
  ConsumerState<AddEditRecordBottomSheet> createState() =>
      _AddEditRecordBottomSheetState();
}

class _AddEditRecordBottomSheetState
    extends ConsumerState<AddEditRecordBottomSheet> {
  late final AddEditRecordArgs _args;
  late final TextEditingController _rateController;
  late final FocusNode _subformFocusNode;
  final GlobalKey _formBodyKey = GlobalKey();
  final GlobalKey<DateInputFieldState> _startDateFieldKey = GlobalKey();
  final GlobalKey<DateInputFieldState> _endDateFieldKey = GlobalKey();
  bool _syncingRateController = false;

  @override
  void initState() {
    super.initState();
    _args = AddEditRecordArgs(
      recordId: widget.recordId,
      initialType: widget.initialType,
    );
    _rateController = TextEditingController();
    _subformFocusNode = FocusNode();
  }

  @override
  void dispose() {
    _rateController.dispose();
    _subformFocusNode.dispose();
    super.dispose();
  }

  Future<void> _handleCancel(AddEditRecordNotifier notifier) async {
    await notifier.discardTempPhotos();
    if (mounted) {
      await closeAppModal<LedgerRecord?>(context);
    }
  }

  Future<void> _handleCreateParty(
    AddEditRecordState state,
    AddEditRecordNotifier notifier,
  ) async {
    final creator = state.type.isBorrower
        ? (widget.onCreateBorrower ?? AppEntryCallbacks.createBorrower)
        : (widget.onCreateLender ?? AppEntryCallbacks.createLender);
    if (creator == null) return;
    final created = await creator(context);
    if (created != null && mounted) {
      notifier.selectParty(created.id);
    }
  }

  Future<void> _handleSave(AddEditRecordNotifier notifier) async {
    // Synchronously validate date text fields even if focus has not left them yet
    final startValid = _startDateFieldKey.currentState?.validateNow() ?? true;
    final endValid = _endDateFieldKey.currentState?.validateNow() ?? true;
    if (!startValid || !endValid) return;

    final current = ref.read(addEditRecordNotifierProvider(_args));
    if (!current.canSave) return;

    final preview = notifier.buildConfirmationPreview();
    if (preview != null) {
      final confirmed = await showAppDialog<bool>(
        context: context,
        builder: (dialogContext) {
          return AppDialog.alert(
            title: const Text('Recalculate payment splits?'),
            actions: [
              AppButton.ghost(
                key: const Key('split_confirm_cancel_btn'),
                onPressed: () => closeAppModal<bool>(dialogContext, false),
                child: const Text(AppText.actionCancel),
              ),
              AppButton(
                key: const Key('split_confirm_proceed_btn'),
                onPressed: () => closeAppModal<bool>(dialogContext, true),
                child: const Text('Update & Recalculate'),
              ),
            ],
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(AppText.formatRecalculatesSplits(preview.paymentCount)),
                const Gap(AppTokens.space12),
                Text('Previous Total due: ${formatCurrency(preview.oldTotalDue)}'),
                Text('New Total due: ${formatCurrency(preview.newTotalDue)}'),
              ],
            ),
          );
        },
      );
      if (confirmed != true || !mounted) return;
    }

    final saved = await notifier.save();
    if (saved != null && mounted) {
      await closeAppModal<LedgerRecord?>(context, saved);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(addEditRecordNotifierProvider(_args));
    final notifier = ref.read(addEditRecordNotifierProvider(_args).notifier);
    final theme = Theme.of(context);
    final colors = context.appColors;

    // Sync default / loaded interest rate controller cleanly
    if (!state.userEditedInterestRate ||
        (_rateController.text.isEmpty && state.interestRateText.isNotEmpty)) {
      if (_rateController.text != state.interestRateText) {
        _syncingRateController = true;
        try {
          _rateController.text = state.interestRateText;
        } finally {
          _syncingRateController = false;
        }
      }
    }

    final borrowersAsync = ref.watch(borrowersProvider);
    final lendersAsync = ref.watch(lendersProvider);
    final activeRecordsAsync = ref.watch(allActiveRecordsProvider);
    final allRecordsAsync = ref.watch(allRecordsProvider);

    final borrowers = borrowersAsync.asData?.value ?? const <Borrower>[];
    final lenders = lendersAsync.asData?.value ?? const <Lender>[];
    final activeRecords =
        activeRecordsAsync.asData?.value ?? const <LedgerRecord>[];
    final allRecords = allRecordsAsync.asData?.value ?? activeRecords;

    final borrowersById = {for (final b in borrowers) b.id: b};
    final lendersById = {for (final l in lenders) l.id: l};
    final activeCountByBorrower = <String, int>{};
    final activeCountByLender = <String, int>{};
    final activeBorrowerRecords = <LedgerRecord>[];
    final linkedLendersByBorrowerRecordId = <String, List<LedgerRecord>>{};
    for (final rec in activeRecords) {
      if (rec.type.isBorrower) {
        activeBorrowerRecords.add(rec);
        if (rec.borrowerId != null) {
          activeCountByBorrower[rec.borrowerId!] =
              (activeCountByBorrower[rec.borrowerId!] ?? 0) + 1;
        }
      } else if (rec.lenderId != null) {
        activeCountByLender[rec.lenderId!] =
            (activeCountByLender[rec.lenderId!] ?? 0) + 1;
      }
    }
    for (final rec in allRecords) {
      if (rec.type.isLender && rec.linkedRecordId != null) {
        linkedLendersByBorrowerRecordId
            .putIfAbsent(rec.linkedRecordId!, () => <LedgerRecord>[])
            .add(rec);
      }
    }
    activeBorrowerRecords.sort((a, b) => b.startDate.compareTo(a.startDate));

    final partyOptions = state.type.isBorrower
        ? [
            for (final b in borrowers)
              PartyOption(
                id: b.id,
                displayId: b.displayId,
                name: b.name,
                partyType: PartyType.borrower,
                subtitle: b.phone,
                activeRecordCount: activeCountByBorrower[b.id] ?? 0,
              ),
          ]
        : [
            for (final l in lenders)
              PartyOption(
                id: l.id,
                displayId: l.displayId,
                name: l.name,
                partyType: PartyType.lender,
                lenderType: l.lenderType,
                subtitle: l.phone,
                activeRecordCount: activeCountByLender[l.id] ?? 0,
              ),
          ];

    final labels = RecordLabels.forType(state.type);
    final media = MediaQuery.of(context);
    final screenHeight = media.size.height;

    final startMinDate = state.type.isLender &&
            state.linkedRecordStartDate != null &&
            state.linkedRecordStartDate! > AddEditRecordState.minStartDate
        ? state.linkedRecordStartDate!
        : AddEditRecordState.minStartDate;

    final startMaxDate = state.type.isBorrower &&
            state.earliestLinkedLenderStart != null &&
            state.earliestLinkedLenderStart! < state.today
        ? state.earliestLinkedLenderStart!
        : state.today;

    final headerWidget = AppGlassBar(
      padding: const EdgeInsets.fromLTRB(
        AppTokens.space16,
        AppTokens.space12,
        AppTokens.space8,
        AppTokens.space12,
      ),
      child: Row(
        children: [
          AppIconBadge(
            icon: state.type.isBorrower
                ? AppIcons.borrowers
                : AppIcons.lenders,
            size: 36,
            backgroundColor: state.type.isBorrower
                ? theme.colorScheme.primaryContainer
                : colors.amberContainer,
            foregroundColor: state.type.isBorrower
                ? theme.colorScheme.onPrimaryContainer
                : colors.amber,
          ),
          const Gap(AppTokens.space12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  state.isEditMode
                      ? 'Edit Record — ${labels.typeLabel}'
                      : 'New Record — ${labels.typeLabel}',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  state.type.isBorrower
                      ? 'Money you lend against collateral items'
                      : 'Money you borrow from a lender',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          AppIconButton.ghost(
            key: const Key('record_sheet_close_btn'),
            enabled: !state.isSaving,
            onPressed: () => _handleCancel(notifier),
            icon: const Icon(AppIcons.close),
          ),
        ],
      ),
    );

    final footerWidget = AppGlassBar(
      padding: const EdgeInsets.symmetric(
        horizontal: AppTokens.space16,
        vertical: AppTokens.space12,
      ),
      child: Wrap(
        alignment: WrapAlignment.end,
        spacing: AppTokens.space8,
        runSpacing: AppTokens.space8,
        children: [
          AppButton.ghost(
            key: const Key('record_cancel_btn'),
            enabled: !state.isSaving,
            onPressed: () => _handleCancel(notifier),
            child: const Text(AppText.actionCancel),
          ),
          AppButton(
            key: const Key('record_save_btn'),
            enabled: state.canSave,
            onPressed: () => _handleSave(notifier),
            child: state.isSaving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text(AppText.actionSave),
          ),
        ],
      ),
    );

    final Widget formBodyContent;
    if (state.isLoading) {
      formBodyContent = const Padding(
        padding: EdgeInsets.all(AppTokens.space24),
        child: Center(child: CircularProgressIndicator()),
      );
    } else if (state.loadError != null) {
      formBodyContent = Padding(
        padding: const EdgeInsets.all(AppTokens.space24),
        child: Text(
          state.loadError!,
          style: theme.textTheme.bodySmall?.copyWith(color: colors.red),
        ),
      );
    } else {
      final startDateField = DateInputField(
        key: _startDateFieldKey,
        value: state.startDate,
        enabled: !state.dateLocked && !state.isSaving,
        label: '${labels.dateLabel} *',
        minDate: startMinDate,
        maxDate: startMaxDate,
        todayForFutureCheck: state.today,
        beforeMinErrorBuilder: (min) {
          if (state.type.isLender &&
              state.linkedRecordStartDate != null &&
              min == state.linkedRecordStartDate) {
            return AppText.formatCannotBeBefore(min);
          }
          return AppText.errorDateBefore(formatDate(min));
        },
        afterMaxErrorBuilder: (max) {
          if (state.type.isBorrower &&
              state.earliestLinkedLenderStart != null &&
              max == state.earliestLinkedLenderStart) {
            return AppText.formatCannotBeAfter(max);
          }
          return AppText.errorDateAfter(formatDate(max));
        },
        helperText: state.dateLocked ? AppText.dateLockedHint : null,
        errorText: state.startDateError,
        textInputAction: TextInputAction.done,
        onSubmitted: (_) => FocusScope.of(context).unfocus(),
        onChanged: notifier.setStartDate,
        onValidationError: notifier.setStartDateValidationError,
      );

      final endDateField = DateInputField(
        key: _endDateFieldKey,
        value: state.noEndDate ? null : state.endDate,
        enabled: !state.noEndDate && !state.isSaving,
        label: 'End Date',
        minDate: state.startDate,
        beforeMinErrorBuilder: (_) => AppText.errorEndDateBeforeStart,
        errorText: state.endDateError,
        textInputAction: TextInputAction.done,
        onSubmitted: (_) => FocusScope.of(context).unfocus(),
        onChanged: notifier.setEndDate,
        onValidationError: notifier.setEndDateValidationError,
      );

      final principalField = MoneyInputField(
        key: const Key('record_principal_field'),
        value: state.principalMoney,
        rawValueText: state.principalText,
        enabled: !state.isSaving,
        allowUnformattedDecimalValidation: true,
        label: '${labels.amountLabel} *',
        errorText: state.principalError,
        textInputAction: TextInputAction.done,
        onSubmitted: (_) => FocusScope.of(context).unfocus(),
        onRawChanged: notifier.onPrincipalRawChanged,
      );

      final rateField = AppFormField(
        label: 'Interest rate (% per month) *',
        errorText: state.interestRateError,
        child: AppInput(
          key: const Key('record_interest_rate_field'),
          controller: _rateController,
          enabled: !state.isSaving,
          keyboardType:
              const TextInputType.numberWithOptions(decimal: true),
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => FocusScope.of(context).unfocus(),
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[\d.]')),
          ],
          trailing: Text(
            '%',
            style: theme.textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.w700,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          onChanged: (v) {
            if (_syncingRateController) return;
            notifier.onInterestRateChanged(v);
          },
        ),
      );

      formBodyContent = Padding(
        padding: const EdgeInsets.all(AppTokens.space16),
        child: FocusTraversalGroup(
          policy: OrderedTraversalPolicy(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Section 1: Party & Optional Borrower Link
              AppGlassSection(
                title: state.type.isBorrower ? 'Borrower' : 'Lender & Link',
                subtitle: state.type.isBorrower
                    ? 'Choose who is taking this loan'
                    : 'Choose lender and optionally link to a borrower record',
                icon: state.type.isBorrower
                    ? AppIcons.borrowers
                    : AppIcons.lenders,
                iconBackgroundColor: state.type.isBorrower
                    ? theme.colorScheme.primaryContainer
                    : colors.amberContainer,
                iconForegroundColor: state.type.isBorrower
                    ? theme.colorScheme.onPrimaryContainer
                    : colors.amber,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (state.partyLocked)
                      _ReadOnlyLockedPartyCard(
                        name: state.lockedPartyName ??
                            _findPartyName(
                              partyOptions,
                              state.selectedPartyId,
                            ),
                        displayId: state.lockedPartyDisplayId ??
                            _findPartyDisplayId(
                              partyOptions,
                              state.selectedPartyId,
                            ),
                      )
                    else if (state.type.isBorrower)
                      BorrowerPicker(
                        borrowers: partyOptions,
                        selectedBorrowerId: state.selectedPartyId,
                        searchQuery: state.partySearchQuery,
                        onSearchChanged: notifier.setPartySearchQuery,
                        onSelected: (opt) => notifier.selectParty(opt?.id),
                        onCreateNewBorrower: () =>
                            _handleCreateParty(state, notifier),
                      )
                    else
                      LenderPicker(
                        lenders: partyOptions,
                        selectedLenderId: state.selectedPartyId,
                        searchQuery: state.partySearchQuery,
                        onSearchChanged: notifier.setPartySearchQuery,
                        onSelected: (opt) => notifier.selectParty(opt?.id),
                        onCreateNewLender: () =>
                            _handleCreateParty(state, notifier),
                      ),
                    if (state.type.isLender) ...[
                      const Gap(AppTokens.space16),
                      _LinkedBorrowerRecordSection(
                        state: state,
                        activeBorrowerRecords: activeBorrowerRecords,
                        borrowersById: borrowersById,
                        lendersById: lendersById,
                        linkedLendersByBorrowerRecordId:
                            linkedLendersByBorrowerRecordId,
                        onSelectLinked: (rec) =>
                            notifier.selectLinkedBorrowerRecord(
                          rec,
                          borrowersById: borrowersById,
                        ),
                        onToggleLinkedItem: notifier.toggleLinkedItemCopy,
                      ),
                    ],
                  ],
                ),
              ),
              const Gap(AppTokens.space12),

              // Section 2: Loan Terms & Dates
              AppGlassSection(
                title: 'Loan Terms & Dates',
                subtitle: 'Set amount, monthly interest rate, and duration',
                icon: AppIcons.calendar,
                iconBackgroundColor: colors.amberContainer,
                iconForegroundColor: colors.amber,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final canPair = constraints.maxWidth >= 460;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (canPair)
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(child: startDateField),
                              const Gap(AppTokens.space12),
                              Expanded(child: endDateField),
                            ],
                          )
                        else ...[
                          startDateField,
                          const Gap(AppTokens.space12),
                        ],
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: AppTokens.space6,
                          ),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: AppCheckbox(
                              key: const Key('no_end_date_checkbox'),
                              value: state.noEndDate,
                              enabled: !state.isSaving,
                              onChanged: notifier.setNoEndDate,
                              label: const Text(AppText.noEndDateLabel),
                            ),
                          ),
                        ),
                        if (!canPair) ...[
                          endDateField,
                          const Gap(AppTokens.space12),
                        ] else
                          const Gap(AppTokens.space8),
                        if (canPair)
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(child: principalField),
                              const Gap(AppTokens.space12),
                              Expanded(child: rateField),
                            ],
                          )
                        else ...[
                          principalField,
                          const Gap(AppTokens.space12),
                          rateField,
                        ],
                        if (state.principalMoney != null &&
                            state.principalMoney! > Money.zero &&
                            state.interestRateBp != null &&
                            state.interestRateError == null) ...[
                          const Gap(AppTokens.space12),
                          _InterestCalculationPreviewCard(state: state),
                        ],
                      ],
                    );
                  },
                ),
              ),
              const Gap(AppTokens.space12),

              // Section 3: Collateral Items
              AppGlassSection(
                title: 'Collateral Items',
                subtitle: state.items.isEmpty
                    ? 'Add pledged gold, silver, or other collateral items'
                    : '${state.items.length} item(s) added to this record',
                icon: AppIcons.category,
                trailing: state.items.isNotEmpty
                    ? AppBadge(child: Text('${state.items.length}'))
                    : null,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (state.items.isNotEmpty) ...[
                      for (int i = 0; i < state.items.length; i++) ...[
                        _CommittedItemCard(
                          row: state.items[i],
                          index: i,
                          onEdit: () => notifier.beginEditItem(i),
                          onRemove: state.items[i].isPledgedOut
                              ? null
                              : () => notifier.removeItemAt(i),
                        ),
                        const Gap(AppTokens.space8),
                      ],
                      const Gap(AppTokens.space4),
                    ],
                    ItemEntrySubForm(
                      args: _args,
                      subformFocusNode: _subformFocusNode,
                    ),
                  ],
                ),
              ),

              if (state.submitError != null) ...[
                const Gap(AppTokens.space12),
                AppGlassCard(
                  tintColor: colors.redContainer,
                  borderColor: colors.red.withValues(alpha: 0.45),
                  padding: const EdgeInsets.all(AppTokens.space12),
                  child: Text(
                    state.submitError!,
                    key: const Key('record_submit_error'),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.red,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      );
    }

    final keyedFormBody = KeyedSubtree(
      key: _formBodyKey,
      child: formBodyContent,
    );

    // Base scrollable layout strictly on static screen size / text scale —
    // never on viewInsets.bottom — so opening the soft keyboard never swaps the
    // widget tree or unmounts the focused TextField.
    final useSingleScrollLayout =
        screenHeight < 700.0 || media.textScaler.scale(14.0) > 20.0;

    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.escape): () =>
            _handleCancel(notifier),
      },
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: screenHeight * 0.9),
        child: Padding(
          padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
          child: useSingleScrollLayout
              ? SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      headerWidget,
                      Divider(
                        height: 1,
                        thickness: 1,
                        color: colors.borderSubtle,
                      ),
                      keyedFormBody,
                      Divider(
                        height: 1,
                        thickness: 1,
                        color: colors.borderSubtle,
                      ),
                      footerWidget,
                    ],
                  ),
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    headerWidget,
                    Divider(
                      height: 1,
                      thickness: 1,
                      color: colors.borderSubtle,
                    ),
                    Flexible(
                      child: SingleChildScrollView(
                        child: keyedFormBody,
                      ),
                    ),
                    Divider(
                      height: 1,
                      thickness: 1,
                      color: colors.borderSubtle,
                    ),
                    footerWidget,
                  ],
                ),
        ),
      ),
    );
  }

  String _findPartyName(List<PartyOption> options, String? id) {
    if (id == null) return AppText.emptyValueDash;
    for (final o in options) {
      if (o.id == id) return o.name;
    }
    return AppText.emptyValueDash;
  }

  String _findPartyDisplayId(List<PartyOption> options, String? id) {
    if (id == null) return AppText.emptyValueDash;
    for (final o in options) {
      if (o.id == id) return o.displayId;
    }
    return AppText.emptyValueDash;
  }
}

class _ReadOnlyLockedPartyCard extends StatelessWidget {
  final String name;
  final String displayId;

  const _ReadOnlyLockedPartyCard({
    required this.name,
    required this.displayId,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppGlassCard(
      key: const Key('locked_party_card'),
      tonal: true,
      padding: const EdgeInsets.all(AppTokens.space12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(AppIcons.lock, size: AppTokens.iconSizeSmall),
              const Gap(AppTokens.space8),
              Expanded(
                child: Text(
                  '$name · $displayId',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const Gap(AppTokens.space4),
          Text(
            AppText.partyLockedHint,
            key: const Key('party_locked_hint_text'),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _LinkedBorrowerRecordSection extends ConsumerWidget {
  static const String _noneKey = '__none__';

  final AddEditRecordState state;
  final List<LedgerRecord> activeBorrowerRecords;
  final Map<String, Borrower> borrowersById;
  final Map<String, Lender> lendersById;
  final Map<String, List<LedgerRecord>> linkedLendersByBorrowerRecordId;
  final ValueChanged<LedgerRecord?> onSelectLinked;
  final void Function(LedgerItem item, bool checked) onToggleLinkedItem;

  const _LinkedBorrowerRecordSection({
    required this.state,
    required this.activeBorrowerRecords,
    required this.borrowersById,
    required this.lendersById,
    required this.linkedLendersByBorrowerRecordId,
    required this.onSelectLinked,
    required this.onToggleLinkedItem,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final semantic = context.appColors;
    final linkedCustody = state.linkedRecordId == null
        ? RecordCustodyInfo.empty
        : (ref
                .watch(recordCustodyProvider(state.linkedRecordId!))
                .asData
                ?.value ??
            RecordCustodyInfo.empty);

    if (state.linkedRecordIsReadOnlySettled) {
      return AppGlassCard(
        key: const Key('linked_record_readonly_card'),
        tonal: true,
        padding: const EdgeInsets.all(AppTokens.space12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Linked Borrower Record (read-only · Settled)',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
            const Gap(AppTokens.space4),
            Text(
              state.linkedRecordDisplayLabel ?? AppText.emptyValueDash,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      );
    }

    final validValue = activeBorrowerRecords.any(
      (r) => r.id == state.linkedRecordId,
    )
        ? (state.linkedRecordId ?? _noneKey)
        : _noneKey;

    final rec = validValue == _noneKey
        ? null
        : activeBorrowerRecords.firstWhere(
            (r) => r.id == validValue,
          );

    List<LedgerRecord> otherLinkedLendersFor(String borrowerRecordId) {
      final list =
          linkedLendersByBorrowerRecordId[borrowerRecordId] ?? const [];
      return list.where((lr) => lr.id != state.recordId).toList();
    }

    String linkedSummaryFor(List<LedgerRecord> lenderRecords) {
      return lenderRecords.map((lr) {
        final lenderName =
            lendersById[lr.lenderId]?.name ?? AppText.emptyValueDash;
        return '$lenderName (${lr.transactionId})';
      }).join(', ');
    }

    String displayForKey(String key) {
      if (key == _noneKey) return 'None';
      final matched = activeBorrowerRecords.firstWhere(
        (r) => r.id == key,
        orElse: () => activeBorrowerRecords.first,
      );
      final name =
          borrowersById[matched.borrowerId]?.name ?? AppText.emptyValueDash;
      return '$name · ${matched.transactionId} (${formatDate(matched.startDate)})';
    }

    final selectedOtherLinked =
        rec == null ? const <LedgerRecord>[] : otherLinkedLendersFor(rec.id);
    final String? helperText;
    if (activeBorrowerRecords.isEmpty) {
      helperText = AppText.emptyLinkedActiveBorrowerRecords;
    } else if (rec != null) {
      final base =
          'Borrower rate: ${formatRate(rec.interestRate)}%/month · Principal ${formatCurrency(rec.principalAmount)}';
      helperText = selectedOtherLinked.isEmpty
          ? base
          : '$base · Linked to ${linkedSummaryFor(selectedOtherLinked)}';
    } else {
      helperText = null;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppFormField(
          label: 'Linked Borrower Record (optional)',
          helperText: helperText,
          child: AppSelect<String>(
            key: const Key('linked_borrower_record_dropdown'),
            value: validValue,
            enabled: !state.isSaving,
            searchable: activeBorrowerRecords.length > 3,
            searchHint: 'Search borrower name, TRAN ID, or linked lender',
            options: [
              const AppSelectOption<String>(
                value: _noneKey,
                label: 'None',
              ),
              for (final bRec in activeBorrowerRecords)
                () {
                  final existingLinks = otherLinkedLendersFor(bRec.id);
                  final baseSub =
                      'Principal ${formatCurrency(bRec.principalAmount)} · ${formatRate(bRec.interestRate)}%/mo';
                  final linkedText = existingLinks.isEmpty
                      ? null
                      : 'Linked to ${linkedSummaryFor(existingLinks)}';
                  final borrower = borrowersById[bRec.borrowerId];
                  return AppSelectOption<String>(
                    value: bRec.id,
                    label: displayForKey(bRec.id),
                    subtitle: linkedText == null
                        ? baseSub
                        : '$baseSub\n$linkedText',
                    badgeLabel: existingLinks.isEmpty
                        ? null
                        : (existingLinks.length == 1
                            ? 'Linked'
                            : 'Linked (${existingLinks.length})'),
                    badgeBackgroundColor: existingLinks.isEmpty
                        ? null
                        : semantic.amberContainer,
                    badgeForegroundColor:
                        existingLinks.isEmpty ? null : semantic.amber,
                    searchTerms:
                        '${borrower?.name ?? ''} ${borrower?.displayId ?? ''} ${bRec.transactionId} ${linkedText ?? ''}',
                  );
                }(),
            ],
            onChanged: state.isSaving
                ? null
                : (selectedId) {
                    if (selectedId == null || selectedId == _noneKey) {
                      onSelectLinked(null);
                      return;
                    }
                    final matched = activeBorrowerRecords.firstWhere(
                      (r) => r.id == selectedId,
                    );
                    onSelectLinked(matched);
                  },
          ),
        ),
        if (state.linkedRecordItems.isNotEmpty) ...[
          const Gap(AppTokens.space8),
          AppGlassCard(
            tonal: true,
            padding: const EdgeInsets.all(AppTokens.space12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Collateral items from linked Borrower record:',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const Gap(AppTokens.space8),
                for (final item in state.linkedRecordItems) ...[
                  _buildCopyChecklistTile(
                    context,
                    item,
                    holding: linkedCustody.activeHoldingsByItemId[item.id],
                  ),
                  const Gap(AppTokens.space6),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildCopyChecklistTile(
    BuildContext context,
    LedgerItem item, {
    ActivePledgeHolding? holding,
  }) {
    final theme = Theme.of(context);
    final pledgedOut = state.linkedPledgedOutItemIds.contains(item.id);
    final checked =
        !pledgedOut && state.linkedCheckedSourceItemIds.contains(item.id);

    final tile = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppCheckbox(
          key: ValueKey('linked_copy_check_${item.id}'),
          value: checked,
          enabled: !pledgedOut && !state.isSaving,
          onChanged: pledgedOut || state.isSaving
              ? null
              : (v) => onToggleLinkedItem(item, v),
        ),
        const Gap(AppTokens.space8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${item.name} (${item.itemCategory})',
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w500,
                ),
              ),
              Text(
                '${formatWeight(item.weightMg)} g · ${formatRate(item.purityBp)}% · ${formatCurrency(item.itemValue)}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        if (pledgedOut) ...[
          const Gap(AppTokens.space8),
          const AppBadge.secondary(
            child: Text(AppText.chipCurrentlyPledgedOut),
          ),
        ],
      ],
    );

    if (pledgedOut) {
      final tooltipMessage = holding != null
          ? '${holding.holdingPartyName} (${holding.holdingTransactionId})'
          : AppText.chipCurrentlyPledgedOut;
      return AppTooltip(
        builder: (_) => Text(tooltipMessage),
        child: tile,
      );
    }
    return tile;
  }
}

class _CommittedItemCard extends ConsumerWidget {
  final EditableItemRow row;
  final int index;
  final VoidCallback onEdit;
  final VoidCallback? onRemove;

  const _CommittedItemCard({
    required this.row,
    required this.index,
    required this.onEdit,
    this.onRemove,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final photoStore = ref.watch(photoStoreProvider);
    final d = row.draft;
    final fineMg = calculateFineWeightMg(d.weightMg, d.purityBp);
    final theme = Theme.of(context);

    return AppGlassCard(
      key: ValueKey('committed_item_$index'),
      padding: const EdgeInsets.all(AppTokens.space12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${d.name} (${d.itemCategory})',
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (row.isPledgedOut)
                const Padding(
                  padding: EdgeInsets.only(right: AppTokens.space4),
                  child: AppBadge.secondary(
                    child: Text(AppText.chipCurrentlyPledgedOut),
                  ),
                ),
              AppTooltip(
                builder: (_) => const Text('Edit item'),
                child: AppIconButton.ghost(
                  key: ValueKey('edit_item_btn_$index'),
                  onPressed: onEdit,
                  icon: const Icon(AppIcons.edit, size: 18),
                ),
              ),
              if (onRemove != null)
                AppTooltip(
                  builder: (_) => const Text('Remove item'),
                  child: AppIconButton.ghost(
                    key: ValueKey('remove_item_btn_$index'),
                    onPressed: onRemove,
                    icon: const Icon(AppIcons.delete, size: 18),
                  ),
                ),
            ],
          ),
          if (d.description != null && d.description!.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: AppTokens.space4),
              child: Text(d.description!),
            ),
          Wrap(
            spacing: AppTokens.space6,
            runSpacing: AppTokens.space6,
            children: [
              AppBadge.secondary(
                child: Text('Weight: ${formatWeight(d.weightMg)} g'),
              ),
              AppBadge.secondary(
                child: Text('Purity: ${formatRate(d.purityBp)}%'),
              ),
              AppBadge.secondary(
                child: Text('Fine: ${formatWeight(fineMg)} g'),
              ),
              AppBadge.secondary(
                child: Text('Rate: ${formatCurrency(d.rate)}/g'),
              ),
              AppBadge.secondary(
                child: Text('Value: ${formatCurrency(d.itemValue)}'),
              ),
              AppBadge(
                child: Text(
                  'Lendable: ${formatCurrency(d.lendableAmount)} (${formatRate(d.lendPercentageBp)}%)',
                ),
              ),
            ],
          ),
          if (d.photos.isNotEmpty) ...[
            const Gap(AppTokens.space8),
            Wrap(
              spacing: AppTokens.space8,
              children: [
                for (int idx = 0; idx < d.photos.length; idx++)
                  InkWell(
                    borderRadius: BorderRadius.circular(AppTokens.radius8),
                    onTap: () => FullScreenPhotoViewer.show(
                      context,
                      relativePaths: [
                        for (final p in d.photos) p.relativePath,
                      ],
                      initialIndex: idx,
                      title: d.name,
                    ),
                    child: LazyPhotoThumbnail(
                      relativePath: d.photos[idx].relativePath,
                      photoStore: photoStore,
                      width: 48,
                      height: 48,
                      borderRadius: BorderRadius.circular(AppTokens.radius8),
                      placeholder: Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surfaceContainerHighest,
                          borderRadius:
                              BorderRadius.circular(AppTokens.radius8),
                        ),
                        child: const Icon(AppIcons.photo),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _InterestCalculationPreviewCard extends StatelessWidget {
  final AddEditRecordState state;

  const _InterestCalculationPreviewCard({required this.state});

  @override
  Widget build(BuildContext context) {
    final principal = state.principalMoney!;
    final rateBp = state.interestRateBp!;
    final monthlyInterest = calculateInterestForPeriod(principal, rateBp, 2);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    String? estimatedPeriodText;
    if (state.startDate != null &&
        state.startDateError == null &&
        state.endDateError == null) {
      final start = state.startDate!;
      final DateOnly rawTarget =
          state.noEndDate ? state.today : (state.endDate ?? state.today);
      if (rawTarget >= start) {
        final capDate = addMonths(start, LedgerCaps.maxLoanMonths);
        final effEnd = capDate < rawTarget ? capDate : rawTarget;
        final halfMonths = getHalfMonthsBetween(start, effEnd);
        final estimatedInterest = calculateInterestForPeriod(
          principal,
          rateBp,
          halfMonths,
        );
        final estimatedTotal = principal + estimatedInterest;
        final interestLabel =
            state.type.isBorrower ? 'interest accrued' : 'interest payable';
        estimatedPeriodText =
            'Estimated $interestLabel (${AppText.formatHalfMonthsDuration(halfMonths)}): ${formatCurrency(estimatedInterest)} · Total ${formatCurrency(estimatedTotal)}';
      }
    }

    return AppGlassCard(
      key: const Key('record_interest_preview_card'),
      tintColor: state.type.isBorrower
          ? colors.primaryContainer.withValues(alpha: 0.45)
          : context.appColors.amberContainer.withValues(alpha: 0.55),
      padding: const EdgeInsets.all(AppTokens.space12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Monthly interest: ${formatCurrency(monthlyInterest)}/month',
            style: theme.textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.w600,
              color: colors.onSurface,
              fontFeatures: AppTokens.tabularFigures,
            ),
          ),
          if (estimatedPeriodText != null) ...[
            const Gap(2),
            Text(
              estimatedPeriodText,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
                fontFeatures: AppTokens.tabularFigures,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
