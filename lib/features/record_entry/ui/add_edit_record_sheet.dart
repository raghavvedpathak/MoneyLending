import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart';

import '../../../core/data/providers/repository_providers.dart';
import '../../../core/domain/custody.dart';
import '../../../core/domain/ledger_item.dart';
import '../../../core/domain/ledger_record.dart';
import '../../../core/domain/party.dart';
import '../../../core/domain/party_option.dart';
import '../../../core/domain/record_type.dart';
import '../../../core/engine/ledger_engine.dart';
import '../../../core/format/format.dart';
import '../../../core/navigation/entry_callbacks.dart';
import '../../../core/ui/app_text.dart';
import '../../../core/ui/app_ui.dart';
import '../../../core/ui/date_input_field.dart';
import '../../../core/ui/lazy_photo_thumbnail.dart';
import '../../../core/ui/money_input_field.dart';
import '../../../core/ui/party/borrower_picker.dart';
import '../../../core/ui/party/lender_picker.dart';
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
          return AlertDialog(
            title: const Text('Recalculate payment splits?'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(AppText.formatRecalculatesSplits(preview.paymentCount)),
                const Gap(AppTokens.space12),
                Text('Previous Total due: ${formatCurrency(preview.oldTotalDue)}'),
                Text('New Total due: ${formatCurrency(preview.newTotalDue)}'),
              ],
            ),
            actions: [
              GhostButton(
                key: const Key('split_confirm_cancel_btn'),
                onPressed: () => closeAppModal<bool>(dialogContext, false),
                child: const Text(AppText.actionCancel),
              ),
              PrimaryButton(
                key: const Key('split_confirm_proceed_btn'),
                onPressed: () => closeAppModal<bool>(dialogContext, true),
                child: const Text('Update & Recalculate'),
              ),
            ],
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

    final borrowers = borrowersAsync.asData?.value ?? const <Borrower>[];
    final lenders = lendersAsync.asData?.value ?? const <Lender>[];
    final activeRecords =
        activeRecordsAsync.asData?.value ?? const <LedgerRecord>[];

    final borrowersById = {for (final b in borrowers) b.id: b};
    final activeCountByBorrower = <String, int>{};
    final activeCountByLender = <String, int>{};
    final activeBorrowerRecords = <LedgerRecord>[];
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
    final availableHeight =
        (screenHeight - media.viewInsets.bottom).clamp(160.0, screenHeight);
    final isCrampedViewport = availableHeight < 480.0;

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

    final headerWidget = Padding(
      padding: const EdgeInsets.fromLTRB(
        AppTokens.space16,
        AppTokens.space12,
        AppTokens.space8,
        AppTokens.space8,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              state.isEditMode
                  ? 'Edit Record — ${labels.typeLabel}'
                  : 'New Record — ${labels.typeLabel}',
              style: theme.typography.base.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          IconButton.ghost(
            key: const Key('record_sheet_close_btn'),
            onPressed:
                state.isSaving ? null : () => _handleCancel(notifier),
            icon: const Icon(AppIcons.close),
          ),
        ],
      ),
    );

    final footerWidget = Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppTokens.space16,
        vertical: AppTokens.space12,
      ),
      child: Wrap(
        alignment: WrapAlignment.end,
        spacing: AppTokens.space8,
        runSpacing: AppTokens.space8,
        children: [
          GhostButton(
            key: const Key('record_cancel_btn'),
            onPressed: state.isSaving ? null : () => _handleCancel(notifier),
            child: const Text(AppText.actionCancel),
          ),
          PrimaryButton(
            key: const Key('record_save_btn'),
            onPressed: state.canSave ? () => _handleSave(notifier) : null,
            child: state.isSaving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(),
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
          style: theme.typography.small.copyWith(color: AppTokens.semanticRed),
        ),
      );
    } else {
      formBodyContent = Padding(
        padding: const EdgeInsets.all(AppTokens.space24),
        child: FocusTraversalGroup(
          policy: OrderedTraversalPolicy(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Type chip (fixed, never switchable after opening)
              Align(
                alignment: Alignment.centerLeft,
                child: SecondaryBadge(
                  leading: Icon(
                    state.type.isBorrower
                        ? AppIcons.borrowers
                        : AppIcons.lenders,
                    size: AppTokens.iconSizeSmall,
                  ),
                  child: Text(labels.typeLabel),
                ),
              ),
              const Gap(AppTokens.space16),

              // Party section (picker if 0 payments, read-only + hint if locked)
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
                  onCreateNewLender: () => _handleCreateParty(state, notifier),
                ),
              const Gap(AppTokens.space16),

              // Linked Borrower record (Lender records only)
              if (state.type.isLender) ...[
                _LinkedBorrowerRecordSection(
                  state: state,
                  activeBorrowerRecords: activeBorrowerRecords,
                  borrowersById: borrowersById,
                  onSelectLinked: (rec) =>
                      notifier.selectLinkedBorrowerRecord(
                    rec,
                    borrowersById: borrowersById,
                  ),
                  onToggleLinkedItem: notifier.toggleLinkedItemCopy,
                ),
                const Gap(AppTokens.space16),
              ],

              // Start date ("Date lent" / "Date borrowed")
              DateInputField(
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
                onSubmitted: (_) => _handleSave(notifier),
                onChanged: notifier.setStartDate,
                onValidationError: notifier.setStartDateValidationError,
              ),
              const Gap(AppTokens.space12),

              // Optional End Date + "No end date" checkbox
              Padding(
                padding: const EdgeInsets.only(bottom: AppTokens.space8),
                child: Checkbox(
                  key: const Key('no_end_date_checkbox'),
                  state: state.noEndDate
                      ? CheckboxState.checked
                      : CheckboxState.unchecked,
                  enabled: !state.isSaving,
                  onChanged: (s) =>
                      notifier.setNoEndDate(s == CheckboxState.checked),
                  trailing: const Text(AppText.noEndDateLabel),
                ),
              ),
              DateInputField(
                key: _endDateFieldKey,
                value: state.noEndDate ? null : state.endDate,
                enabled: !state.noEndDate && !state.isSaving,
                label: 'End Date',
                minDate: state.startDate,
                beforeMinErrorBuilder: (_) => AppText.errorEndDateBeforeStart,
                errorText: state.endDateError,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _handleSave(notifier),
                onChanged: notifier.setEndDate,
                onValidationError: notifier.setEndDateValidationError,
              ),
              const Gap(AppTokens.space16),

              // Principal
              MoneyInputField(
                key: const Key('record_principal_field'),
                value: state.principalMoney,
                rawValueText: state.principalText,
                enabled: !state.isSaving,
                allowUnformattedDecimalValidation: true,
                label: '${labels.amountLabel} *',
                errorText: state.principalError,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _handleSave(notifier),
                onRawChanged: notifier.onPrincipalRawChanged,
              ),
              const Gap(AppTokens.space12),

              // Interest rate (% per month)
              AppFormField(
                label: 'Interest rate (% per month) *',
                errorText: state.interestRateError,
                child: TextField(
                  key: const Key('record_interest_rate_field'),
                  controller: _rateController,
                  enabled: !state.isSaving,
                  skipInputFeatureFocusTraversal: true,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _handleSave(notifier),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[\d.]')),
                  ],
                  features: [
                    InputFeature.trailing(
                      skipFocusTraversal: true,
                      Text(
                        '%',
                        style: theme.typography.small.copyWith(
                          fontWeight: FontWeight.w600,
                          color: theme.colorScheme.mutedForeground,
                        ),
                      ),
                    ),
                  ],
                  onChanged: (v) {
                    if (_syncingRateController) return;
                    notifier.onInterestRateChanged(v);
                  },
                ),
              ),
              const Gap(AppTokens.space16),

              // Existing/Added Collateral Items list
              if (state.items.isNotEmpty) ...[
                Text(
                  'Collateral Items (${state.items.length})',
                  style: theme.typography.base.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const Gap(AppTokens.space8),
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
                const Gap(AppTokens.space8),
              ],

              // Item Entry Sub-Form (FIX-ITEM-FORM-1)
              ItemEntrySubForm(
                args: _args,
                subformFocusNode: _subformFocusNode,
              ),

              if (state.submitError != null) ...[
                const Gap(AppTokens.space12),
                Text(
                  state.submitError!,
                  key: const Key('record_submit_error'),
                  style: theme.typography.small.copyWith(
                    color: AppTokens.semanticRed,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ],
          ),
        ),
      );
    }

    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.escape): () =>
            _handleCancel(notifier),
        const SingleActivator(LogicalKeyboardKey.enter): () {
          if (!_subformFocusNode.hasFocus) {
            _handleSave(notifier);
          }
        },
        const SingleActivator(LogicalKeyboardKey.numpadEnter): () {
          if (!_subformFocusNode.hasFocus) {
            _handleSave(notifier);
          }
        },
      },
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: screenHeight * 0.9),
        child: isCrampedViewport
            ? SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    headerWidget,
                    Divider(
                      height: 1,
                      thickness: 1,
                      color: theme.colorScheme.border,
                    ),
                    formBodyContent,
                    Divider(
                      height: 1,
                      thickness: 1,
                      color: theme.colorScheme.border,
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
                    color: theme.colorScheme.border,
                  ),
                  Flexible(
                    child: SingleChildScrollView(
                      child: formBodyContent,
                    ),
                  ),
                  Divider(
                    height: 1,
                    thickness: 1,
                    color: theme.colorScheme.border,
                  ),
                  footerWidget,
                ],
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
    return Card(
      key: const Key('locked_party_card'),
      filled: true,
      fillColor: theme.colorScheme.muted,
      borderColor: theme.colorScheme.border,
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
                  style: theme.typography.small.copyWith(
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
            style: theme.typography.xSmall.copyWith(
              color: theme.colorScheme.mutedForeground,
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
  final ValueChanged<LedgerRecord?> onSelectLinked;
  final void Function(LedgerItem item, bool checked) onToggleLinkedItem;

  const _LinkedBorrowerRecordSection({
    required this.state,
    required this.activeBorrowerRecords,
    required this.borrowersById,
    required this.onSelectLinked,
    required this.onToggleLinkedItem,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final linkedCustody = state.linkedRecordId == null
        ? RecordCustodyInfo.empty
        : (ref
                .watch(recordCustodyProvider(state.linkedRecordId!))
                .asData
                ?.value ??
            RecordCustodyInfo.empty);

    if (state.linkedRecordIsReadOnlySettled) {
      return Card(
        key: const Key('linked_record_readonly_card'),
        filled: true,
        fillColor: theme.colorScheme.muted,
        borderColor: theme.colorScheme.border,
        padding: const EdgeInsets.all(AppTokens.space12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Linked Borrower Record (read-only · Settled)',
              style: theme.typography.xSmall.copyWith(
                color: theme.colorScheme.mutedForeground,
                fontWeight: FontWeight.w600,
              ),
            ),
            const Gap(AppTokens.space4),
            Text(
              state.linkedRecordDisplayLabel ?? AppText.emptyValueDash,
              style: theme.typography.base.copyWith(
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

    String displayForKey(String key) {
      if (key == _noneKey) return 'None';
      final rec = activeBorrowerRecords.firstWhere(
        (r) => r.id == key,
        orElse: () => activeBorrowerRecords.first,
      );
      final name =
          borrowersById[rec.borrowerId]?.name ?? AppText.emptyValueDash;
      return '$name · ${rec.transactionId} (${formatDate(rec.startDate)})';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppFormField(
          label: 'Linked Borrower Record (optional)',
          helperText: activeBorrowerRecords.isEmpty
              ? AppText.emptyLinkedActiveBorrowerRecords
              : null,
          child: AppSelect<String>(
            key: const Key('linked_borrower_record_dropdown'),
            value: validValue,
            enabled: !state.isSaving,
            options: [
              const AppSelectOption<String>(
                value: _noneKey,
                label: 'None',
              ),
              for (final rec in activeBorrowerRecords)
                AppSelectOption<String>(
                  value: rec.id,
                  label: displayForKey(rec.id),
                ),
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
          Card(
            filled: true,
            fillColor: theme.colorScheme.card,
            borderColor: theme.colorScheme.border,
            padding: const EdgeInsets.all(AppTokens.space12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Collateral items from linked Borrower record:',
                  style: theme.typography.xSmall.copyWith(
                    color: theme.colorScheme.mutedForeground,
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
        Checkbox(
          key: ValueKey('linked_copy_check_${item.id}'),
          state: checked ? CheckboxState.checked : CheckboxState.unchecked,
          enabled: !pledgedOut && !state.isSaving,
          onChanged: pledgedOut || state.isSaving
              ? null
              : (s) => onToggleLinkedItem(item, s == CheckboxState.checked),
        ),
        const Gap(AppTokens.space8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${item.name} (${item.itemCategory})',
                style: theme.typography.small.copyWith(
                  fontWeight: FontWeight.w500,
                ),
              ),
              Text(
                '${formatWeight(item.weightMg)} g · ${formatRate(item.purityBp)}% · ${formatCurrency(item.itemValue)}',
                style: theme.typography.xSmall.copyWith(
                  color: theme.colorScheme.mutedForeground,
                ),
              ),
            ],
          ),
        ),
        if (pledgedOut) ...[
          const Gap(AppTokens.space8),
          const SecondaryBadge(
            child: Text(AppText.chipCurrentlyPledgedOut),
          ),
        ],
      ],
    );

    if (pledgedOut) {
      final tooltipMessage = holding != null
          ? '${holding.holdingPartyName} (${holding.holdingTransactionId})'
          : AppText.chipCurrentlyPledgedOut;
      return Tooltip(
        tooltip: TooltipContainer(child: Text(tooltipMessage)).call,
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

    return Card(
      key: ValueKey('committed_item_$index'),
      filled: true,
      fillColor: theme.colorScheme.card,
      borderColor: theme.colorScheme.border,
      padding: const EdgeInsets.all(AppTokens.space12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${d.name} (${d.itemCategory})',
                  style: theme.typography.small.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (row.isPledgedOut)
                const Padding(
                  padding: EdgeInsets.only(right: AppTokens.space4),
                  child: SecondaryBadge(
                    child: Text(AppText.chipCurrentlyPledgedOut),
                  ),
                ),
              Tooltip(
                tooltip: const TooltipContainer(child: Text('Edit item')).call,
                child: IconButton.ghost(
                  key: ValueKey('edit_item_btn_$index'),
                  onPressed: onEdit,
                  icon: const Icon(AppIcons.edit, size: 18),
                ),
              ),
              if (onRemove != null)
                Tooltip(
                  tooltip:
                      const TooltipContainer(child: Text('Remove item')).call,
                  child: IconButton.ghost(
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
            spacing: AppTokens.space12,
            runSpacing: AppTokens.space4,
            children: [
              Text('Weight: ${formatWeight(d.weightMg)} g'),
              Text('Purity: ${formatRate(d.purityBp)}%'),
              Text('Fine: ${formatWeight(fineMg)} g'),
              Text('Rate: ${formatCurrency(d.rate)}/g'),
              Text('Value: ${formatCurrency(d.itemValue)}'),
              Text(
                'Lendable: ${formatCurrency(d.lendableAmount)} (${formatRate(d.lendPercentageBp)}%)',
              ),
            ],
          ),
          if (d.photos.isNotEmpty) ...[
            const Gap(AppTokens.space8),
            Wrap(
              spacing: AppTokens.space8,
              children: [
                for (int idx = 0; idx < d.photos.length; idx++)
                  Clickable(
                    mouseCursor:
                        const WidgetStatePropertyAll(SystemMouseCursors.click),
                    onPressed: () => FullScreenPhotoViewer.show(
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
                          color: theme.colorScheme.muted,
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
