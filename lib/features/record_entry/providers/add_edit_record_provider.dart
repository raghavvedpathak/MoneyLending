import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/clock/today_provider.dart';
import '../../../core/data/providers/repository_providers.dart';
import '../../../core/domain/caps.dart';
import '../../../core/domain/custody.dart';
import '../../../core/domain/date_only.dart';
import '../../../core/domain/exceptions.dart';
import '../../../core/domain/ledger_item.dart';
import '../../../core/domain/ledger_record.dart';
import '../../../core/domain/party.dart';
import '../../../core/domain/party_option.dart';
import '../../../core/domain/photo_store.dart';
import '../../../core/domain/record_draft.dart';
import '../../../core/domain/record_type.dart';
import '../../../core/domain/risk.dart';
import '../../../core/engine/ledger_engine.dart';
import '../../../core/format/format.dart';
import '../../../core/platform/platform_providers.dart';
import '../../../core/ui/app_text.dart';
import 'item_entry_notifier.dart';

export '../../../core/security/app_lock_controller.dart'
    show enforcePhotoViewerSecureProvider, photoViewerLockedProvider;

/// Family parameter identifying NEW vs EDIT entry mode (§Step 6).
@immutable
class AddEditRecordArgs {
  final String? recordId;
  final RecordType? initialType;
  final String? initialPartyId;

  const AddEditRecordArgs({
    this.recordId,
    this.initialType,
    this.initialPartyId,
  }) : assert(recordId != null || initialType != null);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AddEditRecordArgs &&
          other.recordId == recordId &&
          other.initialType == initialType &&
          other.initialPartyId == initialPartyId;

  @override
  int get hashCode => Object.hash(recordId, initialType, initialPartyId);
}

/// Summary shown in confirmation dialog when an edit changes principal, rate, or end date
/// on a record that already has payments (§Step 6).
@immutable
class EditSplitConfirmationPreview {
  final int paymentCount;
  final Money oldTotalDue;
  final Money newTotalDue;

  const EditSplitConfirmationPreview({
    required this.paymentCount,
    required this.oldTotalDue,
    required this.newTotalDue,
  });
}

@immutable
class RecordInterestPreview {
  final Money monthlyInterest;
  final int? halfMonths;
  final Money? estimatedInterest;
  final Money? estimatedTotal;

  const RecordInterestPreview({
    required this.monthlyInterest,
    this.halfMonths,
    this.estimatedInterest,
    this.estimatedTotal,
  });
}

@immutable
class AddEditRecordState {
  final bool isLoading;
  final String? loadError;
  final bool isSaving;
  final String? submitError;

  final String? recordId;
  final RecordType type; // stored once; AddEditRecordNotifier exposes NO setter
  final LedgerRecord? loadedRecord;

  // Party
  final bool partyLocked;
  final String? lockedPartyName;
  final String? lockedPartyDisplayId;
  final int paymentCount;
  final String? initialPartyId;
  final String? selectedPartyId;
  final String partySearchQuery;

  // Linked Borrower record (when type == RecordType.lender)
  final String? linkedRecordId;
  final DateOnly? linkedRecordStartDate;
  final String? linkedRecordDisplayLabel;
  final String? linkedRecordTransactionId;
  final bool linkedRecordIsReadOnlySettled;
  final List<LedgerItem> linkedRecordItems;
  final Set<String> linkedPledgedOutItemIds;
  final Set<String> linkedCheckedSourceItemIds;

  bool get hasCopiedItemsFromCurrentLink {
    if (linkedRecordId == null) return false;
    final currentLinkSourceIds = {
      ...linkedCheckedSourceItemIds,
      for (final item in linkedRecordItems) item.id,
    };
    if (currentLinkSourceIds.isEmpty) return false;
    return items.any(
      (r) =>
          r.draft.sourceItemId != null &&
          currentLinkSourceIds.contains(r.draft.sourceItemId),
    );
  }

  // Borrower-edit constraints (when editing an active Borrower record)
  final Set<String> borrowerPledgedOutItemIds;
  final DateOnly? earliestLinkedLenderStart;

  // Dates
  final DateOnly today;
  final DateOnly? startDate;
  final String? startDateInputError;
  final bool dateLocked;
  final int advanceCount;
  final Money advancesTotal;
  final DateOnly? latestAdvanceDate;

  final bool noEndDate;
  final DateOnly? endDate;
  final String? endDateInputError;

  // Amounts & rates
  final String principalText;
  final Money? principalMoney;
  final String? principalError;

  final String interestRateText;
  final int? interestRateBp;
  final String? interestRateError;
  final bool userEditedInterestRate;

  // Collateral items + active item sub-form
  final String defaultItemCategory;
  final List<EditableItemRow> items;
  final ItemSubFormState subForm;
  final int nextDraftSeq;

  // Newly saved temp photos on disk (to clean up if dismissed/cancelled)
  final List<String> unsavedTempPhotoPaths;

  const AddEditRecordState({
    this.isLoading = true,
    this.loadError,
    this.isSaving = false,
    this.submitError,
    this.recordId,
    required this.type,
    this.loadedRecord,
    this.partyLocked = false,
    this.lockedPartyName,
    this.lockedPartyDisplayId,
    this.paymentCount = 0,
    this.initialPartyId,
    this.selectedPartyId,
    this.partySearchQuery = '',
    this.linkedRecordId,
    this.linkedRecordStartDate,
    this.linkedRecordDisplayLabel,
    this.linkedRecordTransactionId,
    this.linkedRecordIsReadOnlySettled = false,
    this.linkedRecordItems = const [],
    this.linkedPledgedOutItemIds = const {},
    this.linkedCheckedSourceItemIds = const {},
    this.borrowerPledgedOutItemIds = const {},
    this.earliestLinkedLenderStart,
    required this.today,
    this.startDate,
    this.startDateInputError,
    this.dateLocked = false,
    this.advanceCount = 0,
    this.advancesTotal = Money.zero,
    this.latestAdvanceDate,
    this.noEndDate = true,
    this.endDate,
    this.endDateInputError,
    this.principalText = '',
    this.principalMoney,
    this.principalError,
    this.interestRateText = '',
    this.interestRateBp,
    this.interestRateError,
    this.userEditedInterestRate = false,
    this.defaultItemCategory = 'Gold',
    this.items = const [],
    this.subForm = const ItemSubFormState(),
    this.nextDraftSeq = 1,
    this.unsavedTempPhotoPaths = const [],
  });

  bool get isEditMode => recordId != null;

  Money get openingPrincipalRoom => Money(
        (LedgerCaps.maxPrincipalPaise - advancesTotal.paise)
            .clamp(0, LedgerCaps.maxPrincipalPaise),
      );

  Money get totalPrincipalToday =>
      principalMoney == null ? advancesTotal : (principalMoney! + advancesTotal);

  static const DateOnly minStartDate = DateOnly(2000, 1, 1);

  String? get startDateError {
    if (dateLocked) return null;
    if (startDateInputError != null) return startDateInputError;
    final d = startDate;
    if (d == null) return AppText.errorInvalidDate;
    if (d > today) return AppText.errorFutureDate;
    if (d < minStartDate) {
      return AppText.errorDateBefore(formatDate(minStartDate));
    }
    if (type.isLender &&
        linkedRecordStartDate != null &&
        d < linkedRecordStartDate!) {
      return AppText.formatCannotBeBefore(linkedRecordStartDate!);
    }
    if (type.isBorrower &&
        earliestLinkedLenderStart != null &&
        d > earliestLinkedLenderStart!) {
      return AppText.formatCannotBeAfter(earliestLinkedLenderStart!);
    }
    return null;
  }

  String? get endDateError {
    if (noEndDate) return null;
    if (endDateInputError != null) return endDateInputError;
    final end = endDate;
    if (end == null) return null;
    final start = startDate;
    if (start != null) {
      if (end < start) return AppText.errorEndDateBeforeStart;
      if (latestAdvanceDate != null && end < latestAdvanceDate!) {
        return AppText.formatEndDateBeforeAdvanceError(latestAdvanceDate!);
      }
      if (getMonthsBetween(start, end) > LedgerCaps.maxLoanMonths) {
        return AppText.errorSpanExceeds600Months;
      }
    }
    return null;
  }

  bool get canSave {
    if (isLoading || isSaving || loadError != null) return false;
    if (selectedPartyId == null || selectedPartyId!.isEmpty) return false;
    if (startDate == null || startDateError != null) return false;
    if (!noEndDate && (endDate == null || endDateError != null)) return false;
    if (principalMoney == null || principalError != null) return false;
    if (interestRateBp == null || interestRateError != null) return false;
    if (!subForm.isUntouched) return false;
    return true;
  }

  RecordInterestPreview? get interestPreview {
    final principal = principalMoney;
    final rateBp = interestRateBp;
    if (principal == null ||
        principal <= Money.zero ||
        rateBp == null ||
        interestRateError != null) {
      return null;
    }
    final monthly = calculateMonthlyInterestAmount(principal, rateBp);
    if (startDate != null &&
        startDateError == null &&
        endDateError == null) {
      final start = startDate!;
      final DateOnly rawTarget = noEndDate ? today : (endDate ?? today);
      if (rawTarget >= start) {
        final capDate = addMonths(start, LedgerCaps.maxLoanMonths);
        final effEnd = capDate < rawTarget ? capDate : rawTarget;
        final halfMonths = getHalfMonthsBetween(start, effEnd);
        final estimatedInterest = calculateInterestForPeriod(
          principal,
          rateBp,
          halfMonths,
        );
        return RecordInterestPreview(
          monthlyInterest: monthly,
          halfMonths: halfMonths,
          estimatedInterest: estimatedInterest,
          estimatedTotal: principal + estimatedInterest,
        );
      }
    }
    return RecordInterestPreview(monthlyInterest: monthly);
  }

  bool get hasUnsavedChanges {
    if (isLoading) return false;
    if (!subForm.isUntouched || unsavedTempPhotoPaths.isNotEmpty) {
      return true;
    }
    final loaded = loadedRecord;
    if (!isEditMode || loaded == null) {
      return selectedPartyId != initialPartyId ||
          linkedRecordId != null ||
          principalText.trim().isNotEmpty ||
          userEditedInterestRate ||
          !noEndDate ||
          (startDate != null && startDate != today) ||
          items.isNotEmpty;
    }
    final origPartyId = type.isBorrower ? loaded.borrowerId : loaded.lenderId;
    if (selectedPartyId != origPartyId) return true;
    if ((linkedRecordId ?? '') != (loaded.linkedRecordId ?? '')) return true;
    if (startDate != loaded.startDate) return true;
    final currentEnd = noEndDate ? null : endDate;
    if (currentEnd != loaded.endDate) return true;
    if (principalMoney != loaded.principalAmount) return true;
    if (interestRateBp != loaded.interestRate) return true;
    if (items.length != loaded.items.length) return true;
    for (var i = 0; i < items.length; i++) {
      final draft = items[i].draft;
      final orig = loaded.items[i];
      if (draft.id != orig.id ||
          draft.name != orig.name ||
          draft.itemCategory != orig.itemCategory ||
          (draft.description ?? '') != (orig.description ?? '') ||
          draft.weightMg != orig.weightMg ||
          draft.purityBp != orig.purityBp ||
          draft.rate != orig.rate ||
          draft.lendPercentageBp != orig.lendPercentageBp ||
          draft.sourceItemId != orig.sourceItemId ||
          draft.photos.length != orig.images.length) {
        return true;
      }
      for (var j = 0; j < draft.photos.length; j++) {
        if (draft.photos[j].relativePath != orig.images[j].file) {
          return true;
        }
      }
    }
    return false;
  }

  AddEditRecordState copyWith({
    bool? isLoading,
    String? loadError,
    bool clearLoadError = false,
    bool? isSaving,
    String? submitError,
    bool clearSubmitError = false,
    RecordType? type,
    LedgerRecord? loadedRecord,
    bool? partyLocked,
    String? lockedPartyName,
    String? lockedPartyDisplayId,
    int? paymentCount,
    String? selectedPartyId,
    bool clearSelectedPartyId = false,
    String? partySearchQuery,
    String? linkedRecordId,
    bool clearLinkedRecord = false,
    DateOnly? linkedRecordStartDate,
    String? linkedRecordDisplayLabel,
    String? linkedRecordTransactionId,
    bool? linkedRecordIsReadOnlySettled,
    List<LedgerItem>? linkedRecordItems,
    Set<String>? linkedPledgedOutItemIds,
    Set<String>? linkedCheckedSourceItemIds,
    Set<String>? borrowerPledgedOutItemIds,
    DateOnly? earliestLinkedLenderStart,
    DateOnly? today,
    DateOnly? startDate,
    String? startDateInputError,
    bool clearStartDateInputError = false,
    bool? dateLocked,
    int? advanceCount,
    Money? advancesTotal,
    DateOnly? latestAdvanceDate,
    bool? noEndDate,
    DateOnly? endDate,
    bool clearEndDate = false,
    String? endDateInputError,
    bool clearEndDateInputError = false,
    String? principalText,
    Money? principalMoney,
    bool clearPrincipalMoney = false,
    String? principalError,
    bool clearPrincipalError = false,
    String? interestRateText,
    int? interestRateBp,
    bool clearInterestRateBp = false,
    String? interestRateError,
    bool clearInterestRateError = false,
    bool? userEditedInterestRate,
    String? defaultItemCategory,
    List<EditableItemRow>? items,
    ItemSubFormState? subForm,
    int? nextDraftSeq,
    List<String>? unsavedTempPhotoPaths,
  }) {
    return AddEditRecordState(
      isLoading: isLoading ?? this.isLoading,
      loadError: clearLoadError ? null : (loadError ?? this.loadError),
      isSaving: isSaving ?? this.isSaving,
      submitError: clearSubmitError ? null : (submitError ?? this.submitError),
      recordId: recordId,
      type: type ?? this.type,
      loadedRecord: loadedRecord ?? this.loadedRecord,
      partyLocked: partyLocked ?? this.partyLocked,
      lockedPartyName: lockedPartyName ?? this.lockedPartyName,
      lockedPartyDisplayId: lockedPartyDisplayId ?? this.lockedPartyDisplayId,
      paymentCount: paymentCount ?? this.paymentCount,
      initialPartyId: initialPartyId,
      selectedPartyId: clearSelectedPartyId
          ? null
          : (selectedPartyId ?? this.selectedPartyId),
      partySearchQuery: partySearchQuery ?? this.partySearchQuery,
      linkedRecordId:
          clearLinkedRecord ? null : (linkedRecordId ?? this.linkedRecordId),
      linkedRecordStartDate: clearLinkedRecord
          ? null
          : (linkedRecordStartDate ?? this.linkedRecordStartDate),
      linkedRecordDisplayLabel: clearLinkedRecord
          ? null
          : (linkedRecordDisplayLabel ?? this.linkedRecordDisplayLabel),
      linkedRecordTransactionId: clearLinkedRecord
          ? null
          : (linkedRecordTransactionId ?? this.linkedRecordTransactionId),
      linkedRecordIsReadOnlySettled: clearLinkedRecord
          ? false
          : (linkedRecordIsReadOnlySettled ??
              this.linkedRecordIsReadOnlySettled),
      linkedRecordItems: clearLinkedRecord
          ? const []
          : (linkedRecordItems ?? this.linkedRecordItems),
      linkedPledgedOutItemIds: clearLinkedRecord
          ? const {}
          : (linkedPledgedOutItemIds ?? this.linkedPledgedOutItemIds),
      linkedCheckedSourceItemIds: clearLinkedRecord
          ? const {}
          : (linkedCheckedSourceItemIds ?? this.linkedCheckedSourceItemIds),
      borrowerPledgedOutItemIds:
          borrowerPledgedOutItemIds ?? this.borrowerPledgedOutItemIds,
      earliestLinkedLenderStart:
          earliestLinkedLenderStart ?? this.earliestLinkedLenderStart,
      today: today ?? this.today,
      startDate: startDate ?? this.startDate,
      startDateInputError: clearStartDateInputError
          ? null
          : (startDateInputError ?? this.startDateInputError),
      dateLocked: dateLocked ?? this.dateLocked,
      advanceCount: advanceCount ?? this.advanceCount,
      advancesTotal: advancesTotal ?? this.advancesTotal,
      latestAdvanceDate: latestAdvanceDate ?? this.latestAdvanceDate,
      noEndDate: noEndDate ?? this.noEndDate,
      endDate: clearEndDate ? null : (endDate ?? this.endDate),
      endDateInputError: clearEndDateInputError
          ? null
          : (endDateInputError ?? this.endDateInputError),
      principalText: principalText ?? this.principalText,
      principalMoney:
          clearPrincipalMoney ? null : (principalMoney ?? this.principalMoney),
      principalError:
          clearPrincipalError ? null : (principalError ?? this.principalError),
      interestRateText: interestRateText ?? this.interestRateText,
      interestRateBp:
          clearInterestRateBp ? null : (interestRateBp ?? this.interestRateBp),
      interestRateError: clearInterestRateError
          ? null
          : (interestRateError ?? this.interestRateError),
      userEditedInterestRate:
          userEditedInterestRate ?? this.userEditedInterestRate,
      defaultItemCategory: defaultItemCategory ?? this.defaultItemCategory,
      items: items ?? this.items,
      subForm: subForm ?? this.subForm,
      nextDraftSeq: nextDraftSeq ?? this.nextDraftSeq,
      unsavedTempPhotoPaths:
          unsavedTempPhotoPaths ?? this.unsavedTempPhotoPaths,
    );
  }
}

/// State & business logic controller for [AddEditRecordBottomSheet] (§Step 6).
///
/// Notice: [recordType] is stored once at initialization and has NO public setter.
class AddEditRecordNotifier extends Notifier<AddEditRecordState> {
  final AddEditRecordArgs arg;
  int _loadGeneration = 0;

  AddEditRecordNotifier(this.arg);

  /// Read-only access to the immutable record type.
  RecordType get recordType => state.type;

  @override
  AddEditRecordState build() {
    final today = ref.watch(todayProvider);
    final initialType = arg.initialType ?? RecordType.borrower;

    Future.microtask(_initialize);

    return AddEditRecordState(
      isLoading: true,
      recordId: arg.recordId,
      type: initialType,
      initialPartyId: arg.initialPartyId,
      selectedPartyId: arg.recordId == null ? arg.initialPartyId : null,
      today: today,
      startDate: today,
      noEndDate: true,
    );
  }

  Future<void> _initialize() async {
    final gen = ++_loadGeneration;
    try {
      final today = ref.read(todayProvider);
      final recordRepo = ref.read(recordRepositoryProvider);
      final borrowerRepo = ref.read(borrowerRepositoryProvider);
      final lenderRepo = ref.read(lenderRepositoryProvider);
      final settingsRepo = ref.read(settingsRepositoryProvider);

      if (arg.recordId == null) {
        // NEW mode: pre-fill interestRate from settings.defaultInterestRate (R6-4)
        // and pre-select settings.defaultItemCategory in the fresh item sub-form (D81).
        final settings = await settingsRepo.getSettingsOnce();
        if (!ref.mounted || gen != _loadGeneration) return;

        final defaultCat = settings.defaultItemCategory.trim().isEmpty
            ? defaultBuiltInItemCategory
            : settings.defaultItemCategory.trim();
        final initialDate = state.startDate ?? today;

        var rateText = state.interestRateText;
        var rateBp = state.interestRateBp;
        if (!state.userEditedInterestRate &&
            settings.defaultInterestRate > 0) {
          rateText = formatRate(settings.defaultInterestRate);
          rateBp = settings.defaultInterestRate;
        }

        state = state.copyWith(
          isLoading: false,
          today: today,
          startDate: initialDate,
          interestRateText: rateText,
          interestRateBp: rateBp,
          defaultItemCategory: defaultCat,
          subForm: state.subForm.category == null
              ? ItemSubFormState(category: defaultCat)
              : state.subForm,
        );
        if (state.subForm.editingDraftKey == null && !state.subForm.userEditedRate) {
          final activeCat = state.subForm.category ?? defaultCat;
          await _autoFillSubFormRate(activeCat, initialDate);
        }
        return;
      }

      // EDIT mode: load record via getRecordById BEFORE rendering form
      final loaded = await recordRepo.getRecordById(arg.recordId!);
      if (!ref.mounted || gen != _loadGeneration) return;

      if (loaded == null) {
        state = state.copyWith(
          isLoading: false,
          loadError: AppText.errorRecordNotFound,
        );
        return;
      }

      final settings = await settingsRepo.getSettingsOnce();
      if (!ref.mounted || gen != _loadGeneration) return;
      final defaultCat = settings.defaultItemCategory.trim().isEmpty
          ? defaultBuiltInItemCategory
          : settings.defaultItemCategory.trim();

      final hasPayments = loaded.payments.isNotEmpty;
      final hasAdvances = loaded.advances.isNotEmpty;
      var advTotalPaise = 0;
      DateOnly? latestAdvDate;
      for (final adv in loaded.advances) {
        advTotalPaise += adv.amount.paise;
        if (latestAdvDate == null || adv.date > latestAdvDate) {
          latestAdvDate = adv.date;
        }
      }
      String? lockedName;
      String? lockedDisplayId;
      if (loaded.type.isBorrower && loaded.borrowerId != null) {
        final b = await borrowerRepo.getBorrowerById(loaded.borrowerId!);
        lockedName = b?.name;
        lockedDisplayId = b?.displayId;
      } else if (loaded.type.isLender && loaded.lenderId != null) {
        final l = await lenderRepo.getLenderById(loaded.lenderId!);
        lockedName = l?.name;
        lockedDisplayId = l?.displayId;
      }
      if (!ref.mounted || gen != _loadGeneration) return;

      // Linked record details (for Lender records)
      DateOnly? linkedStart;
      String? linkedLabel;
      String? linkedTxId;
      bool linkedReadOnlySettled = false;
      List<LedgerItem> linkedItems = const [];
      Set<String> linkedPledgedIds = const {};
      final checkedSourceIds = <String>{
        for (final item in loaded.items)
          if (item.sourceItemId != null && item.sourceItemId!.isNotEmpty)
            item.sourceItemId!,
      };

      if (loaded.type.isLender &&
          loaded.linkedRecordId != null &&
          loaded.linkedRecordId!.isNotEmpty) {
        final linkedRec = await recordRepo.getRecordById(loaded.linkedRecordId!);
        if (!ref.mounted || gen != _loadGeneration) return;
        if (linkedRec != null) {
          linkedStart = linkedRec.startDate;
          linkedTxId = linkedRec.transactionId;
          final linkedBorrower = linkedRec.borrowerId != null
              ? await borrowerRepo.getBorrowerById(linkedRec.borrowerId!)
              : null;
          if (!ref.mounted || gen != _loadGeneration) return;
          final bName = linkedBorrower?.name ?? AppText.emptyValueDash;
          linkedLabel = '$bName · ${linkedRec.transactionId}';
          linkedReadOnlySettled = !linkedRec.status.isActive;
          if (linkedRec.status.isActive) {
            linkedItems = linkedRec.items;
            linkedPledgedIds = await recordRepo.getActivePledgedSourceItemIds(
              excludingLenderRecordId: loaded.id,
            );
            if (!ref.mounted || gen != _loadGeneration) return;
          }
        }
      }

      // Borrower constraints: pledged items + earliest linked Lender start date
      Set<String> borrowerPledgedIds = const {};
      DateOnly? earliestLenderStart;
      if (loaded.type.isBorrower) {
        final allPledged = await recordRepo.getActivePledgedSourceItemIds();
        if (!ref.mounted || gen != _loadGeneration) return;
        borrowerPledgedIds = {
          for (final item in loaded.items)
            if (allPledged.contains(item.id)) item.id,
        };
        final linkedLenders =
            await recordRepo.getLinkedLenderRecords(loaded.id);
        for (final lr in linkedLenders) {
          if (earliestLenderStart == null ||
              lr.startDate < earliestLenderStart) {
            earliestLenderStart = lr.startDate;
          }
        }
        if (!ref.mounted || gen != _loadGeneration) return;
      }

      int seq = 1;
      final editableItems = [
        for (final item in loaded.items)
          EditableItemRow.fromDomain(
            item,
            draftKey: 'edit_${seq++}',
            isPledgedOut: borrowerPledgedIds.contains(item.id),
          ),
      ];

      state = state.copyWith(
        isLoading: false,
        type: loaded.type,
        loadedRecord: loaded,
        today: today,
        partyLocked: hasPayments,
        lockedPartyName: lockedName,
        lockedPartyDisplayId: lockedDisplayId,
        paymentCount: loaded.payments.length,
        selectedPartyId:
            loaded.type.isBorrower ? loaded.borrowerId : loaded.lenderId,
        linkedRecordId: loaded.linkedRecordId,
        linkedRecordStartDate: linkedStart,
        linkedRecordDisplayLabel: linkedLabel,
        linkedRecordTransactionId: linkedTxId,
        linkedRecordIsReadOnlySettled: linkedReadOnlySettled,
        linkedRecordItems: linkedItems,
        linkedPledgedOutItemIds: linkedPledgedIds,
        linkedCheckedSourceItemIds: checkedSourceIds,
        borrowerPledgedOutItemIds: borrowerPledgedIds,
        earliestLinkedLenderStart: earliestLenderStart,
        startDate: loaded.startDate,
        dateLocked: hasPayments || hasAdvances,
        advanceCount: loaded.advances.length,
        advancesTotal: Money(advTotalPaise),
        latestAdvanceDate: latestAdvDate,
        noEndDate: loaded.endDate == null,
        endDate: loaded.endDate,
        principalText: formatMoneyForInput(loaded.principalAmount),
        principalMoney: loaded.principalAmount,
        interestRateText: formatRate(loaded.interestRate),
        interestRateBp: loaded.interestRate,
        userEditedInterestRate: true,
        defaultItemCategory: defaultCat,
        items: editableItems,
        subForm: ItemSubFormState(category: defaultCat),
        nextDraftSeq: seq,
      );
      await _autoFillSubFormRate(defaultCat, loaded.startDate);
    } catch (e) {
      if (!ref.mounted || gen != _loadGeneration) return;
      state = state.copyWith(
        isLoading: false,
        loadError: e.toString(),
      );
    }
  }

  // --------------------------------------------------------------------------
  // Party & Link Selection
  // --------------------------------------------------------------------------

  void setPartySearchQuery(String query) {
    state = state.copyWith(partySearchQuery: query);
  }

  void selectParty(String? partyId) {
    if (state.partyLocked) return;
    state = state.copyWith(
      selectedPartyId: partyId,
      clearSelectedPartyId: partyId == null,
      clearSubmitError: true,
    );
  }

  List<EditableItemRow> _detachSourceItems(
    List<EditableItemRow> rows,
    Set<String> sourceIdsToDetach,
  ) {
    return [
      for (final row in rows)
        if (row.draft.sourceItemId != null &&
            sourceIdsToDetach.contains(row.draft.sourceItemId))
          row.copyWith(
            draft: ItemDraft(
              id: row.draft.id,
              name: row.draft.name,
              itemCategory: row.draft.itemCategory,
              description: row.draft.description,
              weightMg: row.draft.weightMg,
              purityBp: row.draft.purityBp,
              rate: row.draft.rate,
              itemValue: row.draft.itemValue,
              lendPercentageBp: row.draft.lendPercentageBp,
              lendableAmount: row.draft.lendableAmount,
              sourceItemId: null,
              photos: row.draft.photos,
            ),
          )
        else
          row,
    ];
  }

  Future<void> selectLinkedBorrowerRecord(
    LedgerRecord? borrowerRecord, {
    required Map<String, Borrower> borrowersById,
    bool keepCopiedItems = false,
  }) async {
    if (state.type.isBorrower || state.linkedRecordIsReadOnlySettled) return;

    final prevLinkedSourceIds = <String>{
      ...state.linkedCheckedSourceItemIds,
      for (final i in state.linkedRecordItems) i.id,
    };

    if (borrowerRecord == null) {
      final remaining = keepCopiedItems
          ? _detachSourceItems(state.items, prevLinkedSourceIds)
          : state.items
              .where(
                (row) =>
                    row.draft.sourceItemId == null ||
                    !prevLinkedSourceIds.contains(row.draft.sourceItemId),
              )
              .toList();
      state = state.copyWith(
        clearLinkedRecord: true,
        items: remaining,
        clearSubmitError: true,
      );
      return;
    }

    final recordRepo = ref.read(recordRepositoryProvider);
    final pledgedIds = await recordRepo.getActivePledgedSourceItemIds(
      excludingLenderRecordId: state.recordId,
    );
    if (!ref.mounted) return;

    final bName =
        borrowersById[borrowerRecord.borrowerId]?.name ?? AppText.emptyValueDash;
    final label = '$bName · ${borrowerRecord.transactionId}';

    final nonLinkedItems = keepCopiedItems
        ? _detachSourceItems(state.items, prevLinkedSourceIds)
        : state.items
            .where(
              (row) =>
                  row.draft.sourceItemId == null ||
                  !prevLinkedSourceIds.contains(row.draft.sourceItemId),
            )
            .toList();

    final alreadyLinkedSourceIds = {
      for (final row in nonLinkedItems)
        if (row.draft.sourceItemId != null) row.draft.sourceItemId!,
    };

    int seq = state.nextDraftSeq;
    final copiedRows = <EditableItemRow>[];
    final checkedIds = <String>{...alreadyLinkedSourceIds};

    for (final srcItem in borrowerRecord.items) {
      if (pledgedIds.contains(srcItem.id)) continue; // pledged-out shown disabled
      if (alreadyLinkedSourceIds.contains(srcItem.id)) continue;
      checkedIds.add(srcItem.id);
      copiedRows.add(
        EditableItemRow.copyFromSourceItem(
          srcItem,
          draftKey: 'copy_${seq++}',
        ),
      );
    }

    state = state.copyWith(
      linkedRecordId: borrowerRecord.id,
      linkedRecordStartDate: borrowerRecord.startDate,
      linkedRecordDisplayLabel: label,
      linkedRecordTransactionId: borrowerRecord.transactionId,
      linkedRecordIsReadOnlySettled: false,
      linkedRecordItems: borrowerRecord.items,
      linkedPledgedOutItemIds: pledgedIds,
      linkedCheckedSourceItemIds: checkedIds,
      items: [...nonLinkedItems, ...copiedRows],
      nextDraftSeq: seq,
      clearSubmitError: true,
    );
  }

  void toggleLinkedItemCopy(LedgerItem sourceItem, bool checked) {
    if (state.linkedPledgedOutItemIds.contains(sourceItem.id)) return;
    final updatedChecked = Set<String>.from(state.linkedCheckedSourceItemIds);
    final updatedItems = List<EditableItemRow>.from(state.items);
    int seq = state.nextDraftSeq;

    if (checked) {
      updatedChecked.add(sourceItem.id);
      final alreadyPresent =
          updatedItems.any((r) => r.draft.sourceItemId == sourceItem.id);
      if (!alreadyPresent) {
        updatedItems.add(
          EditableItemRow.copyFromSourceItem(
            sourceItem,
            draftKey: 'copy_${seq++}',
          ),
        );
      }
    } else {
      updatedChecked.remove(sourceItem.id);
      updatedItems.removeWhere((r) => r.draft.sourceItemId == sourceItem.id);
    }

    state = state.copyWith(
      linkedCheckedSourceItemIds: updatedChecked,
      items: updatedItems,
      nextDraftSeq: seq,
    );
  }

  // --------------------------------------------------------------------------
  // Dates, Principal & Interest Rate
  // --------------------------------------------------------------------------

  Future<void> setStartDate(DateOnly? date) async {
    if (state.dateLocked) return;
    state = state.copyWith(
      startDate: date,
      clearStartDateInputError: true,
      clearSubmitError: true,
    );
    // FIX-RATE-ASOF-1: re-fill active item sub-form rate when date changes if user didn't override
    if (date != null &&
        state.subForm.category != null &&
        state.subForm.category!.isNotEmpty &&
        !state.subForm.userEditedRate) {
      await _autoFillSubFormRate(state.subForm.category!, date);
    }
  }

  void setStartDateValidationError(String? error) {
    state = state.copyWith(
      startDateInputError: error,
      clearStartDateInputError: error == null,
    );
  }

  void setNoEndDate(bool noEndDate) {
    if (noEndDate) {
      state = state.copyWith(
        noEndDate: true,
        clearEndDate: true,
        clearEndDateInputError: true,
      );
    } else {
      state = state.copyWith(
        noEndDate: false,
        endDate: state.endDate ?? state.startDate ?? state.today,
        clearEndDateInputError: true,
      );
    }
  }

  void setEndDate(DateOnly? date) {
    state = state.copyWith(
      endDate: date,
      clearEndDate: date == null,
      clearEndDateInputError: true,
      clearSubmitError: true,
    );
  }

  void setEndDateValidationError(String? error) {
    state = state.copyWith(
      endDateInputError: error,
      clearEndDateInputError: error == null,
    );
  }

  void onPrincipalRawChanged(String raw) {
    final res = parseMoneyInputWithStatus(
      raw,
      maxPaise: LedgerCaps.maxPrincipalPaise,
    );
    String? err;
    Money? parsed;
    switch (res.status) {
      case DecimalParseStatus.ok:
        parsed = res.money;
      case DecimalParseStatus.empty:
        err = null;
      case DecimalParseStatus.notPositive:
      case DecimalParseStatus.invalid:
        err = AppText.errorAmountMustBePositive;
      case DecimalParseStatus.tooManyDecimals:
        err = AppText.errorUseAtMost2Decimals;
      case DecimalParseStatus.exceedsMax:
        err = AppText.errorPrincipalExceedsCap;
    }

    if (err == null &&
        parsed != null &&
        state.isEditMode &&
        state.advanceCount > 0 &&
        parsed.paise > state.openingPrincipalRoom.paise) {
      err = AppText.formatOpeningPrincipalCapError(state.openingPrincipalRoom);
    }

    state = state.copyWith(
      principalText: raw,
      principalMoney: parsed,
      clearPrincipalMoney: parsed == null,
      principalError: err,
      clearPrincipalError: err == null,
      clearSubmitError: true,
    );
  }

  void onInterestRateChanged(String raw) {
    final res = parseBasisPointsInput(
      raw,
      allowZero: true,
      maxBp: LedgerCaps.maxInterestRateBp,
    );
    String? err;
    int? parsedBp;
    switch (res.status) {
      case DecimalParseStatus.ok:
        parsedBp = res.bp;
      case DecimalParseStatus.empty:
        err = null;
      case DecimalParseStatus.tooManyDecimals:
        err = AppText.errorUseAtMost2Decimals;
      case DecimalParseStatus.notPositive:
      case DecimalParseStatus.invalid:
      case DecimalParseStatus.exceedsMax:
        err = AppText.errorInterestRateRange;
    }

    state = state.copyWith(
      interestRateText: raw,
      interestRateBp: parsedBp,
      clearInterestRateBp: parsedBp == null,
      interestRateError: err,
      clearInterestRateError: err == null,
      userEditedInterestRate: true,
      clearSubmitError: true,
    );
  }

  // --------------------------------------------------------------------------
  // Item Entry Sub-Form (FIX-ITEM-FORM-1) & Photos (Step 6.2)
  // --------------------------------------------------------------------------

  void updateSubFormName(String value) {
    state = state.copyWith(subForm: state.subForm.copyWith(name: value));
  }

  Future<void> updateSubFormCategory(
    String? category, {
    bool userPicked = true,
  }) async {
    final trimmed = category?.trim();
    final hasCategory = trimmed != null && trimmed.isNotEmpty;
    state = state.copyWith(
      subForm: state.subForm.copyWith(
        category: hasCategory ? trimmed : null,
        clearCategory: !hasCategory,
        userPickedCategory: userPicked,
        categoryHasNoRate: false,
        userEditedRate: false,
        rateText: hasCategory ? state.subForm.rateText : '',
        usedTodayRateFallback: false,
        clearFallbackDate: true,
      ),
    );
    final refDate = state.startDate ?? state.today;
    if (hasCategory) {
      await _autoFillSubFormRate(trimmed, refDate);
    }
  }

  Future<void> _autoFillSubFormRate(String category, DateOnly date) async {
    final rateRepo = ref.read(itemRateRepositoryProvider);
    final asOf = await rateRepo.getRateAsOf(category, date);
    if (!ref.mounted) return;
    final currentRates = await rateRepo.getCurrentRatesOnce();
    if (!ref.mounted) return;
    if (state.subForm.userEditedRate) return;
    if (state.subForm.category?.trim().toLowerCase() !=
        category.trim().toLowerCase()) {
      return;
    }

    final resolved = resolveRateAutoFill(
      asOfRate: asOf,
      currentRates: currentRates,
      category: category,
    );
    if (resolved.rate == null) {
      state = state.copyWith(
        subForm: state.subForm.copyWith(
          rateText: '',
          categoryHasNoRate: true,
          userEditedRate: false,
          usedTodayRateFallback: false,
          clearFallbackDate: true,
        ),
      );
      return;
    }

    state = state.copyWith(
      subForm: state.subForm.copyWith(
        rateText: formatMoneyForInput(resolved.rate!),
        categoryHasNoRate: false,
        userEditedRate: false,
        usedTodayRateFallback: resolved.usedTodayFallback,
        fallbackAsOfDate: resolved.usedTodayFallback ? date : null,
        clearFallbackDate: !resolved.usedTodayFallback,
      ),
    );
  }

  void updateSubFormDescription(String value) {
    state = state.copyWith(subForm: state.subForm.copyWith(description: value));
  }

  void updateSubFormWeight(String value) {
    state = state.copyWith(subForm: state.subForm.copyWith(weightText: value));
  }

  void updateSubFormPurity(String value) {
    state = state.copyWith(subForm: state.subForm.copyWith(purityText: value));
  }

  void updateSubFormRate(String value) {
    state = state.copyWith(
      subForm: state.subForm.copyWith(
        rateText: value,
        userEditedRate: true,
        usedTodayRateFallback: false,
        clearFallbackDate: true,
      ),
    );
  }

  void updateSubFormLendPercent(String value) {
    state =
        state.copyWith(subForm: state.subForm.copyWith(lendPercentText: value));
  }

  Future<void> acquireSubFormPhoto({
    required bool fromCamera,
    required String? ownerDisplayId,
  }) async {
    if (state.subForm.photos.length >= PhotoCaps.maxPhotosPerCollateralItem) {
      reportPhotoLimitReached();
      return;
    }
    final picker = ref.read(photoPickerServiceProvider);
    final photoStore = ref.read(photoStoreProvider);
    setSubFormPhotoError(null);

    try {
      final rawBytes =
          fromCamera ? await picker.takePhoto() : await picker.pickPhoto();
      if (rawBytes == null || !ref.mounted) return;

      // D37 label: <ownerDisplayId>_<recordDisplayId>_i<itemNo>
      final owner = (ownerDisplayId != null && ownerDisplayId.isNotEmpty)
          ? ownerDisplayId
          : (state.type.isBorrower ? 'CUST' : 'LEND');
      final recPart = state.loadedRecord?.transactionId ??
          transactionIdPrefix((state.startDate ?? state.today).toLocalMidnight());
      final itemNo = state.subForm.editingDraftKey != null
          ? (state.items.indexWhere(
                  (r) => r.draftKey == state.subForm.editingDraftKey,
                ) +
              1)
          : (state.items.length + 1);

      final saved = await photoStore.save(
        rawBytes,
        folder: PhotoFolder.ornaments,
        ownerDisplayId: '${owner}_${recPart}_i${itemNo > 0 ? itemNo : 1}',
      );
      if (!ref.mounted) return;
      addSubFormTempPhoto(saved);
    } on ImageValidationException catch (e) {
      if (ref.mounted) setSubFormPhotoError(e.toString());
    } on DomainValidationException catch (e) {
      if (ref.mounted) setSubFormPhotoError(e.message);
    } on Object catch (e) {
      if (ref.mounted) setSubFormPhotoError(e.toString());
    }
  }

  void addSubFormTempPhoto(SavedPhoto saved) {
    if (state.subForm.photos.length >= PhotoCaps.maxPhotosPerCollateralItem) {
      state = state.copyWith(
        subForm: state.subForm.copyWith(
          photoError: AppText.errorMaxItemPhotos,
        ),
      );
      return;
    }
    state = state.copyWith(
      subForm: state.subForm.copyWith(
        photos: [...state.subForm.photos, ItemPhotoInput.saved(saved)],
        clearPhotoError: true,
      ),
      unsavedTempPhotoPaths: [
        ...state.unsavedTempPhotoPaths,
        saved.relativePath,
      ],
    );
  }

  void reportPhotoLimitReached() {
    setSubFormPhotoError(AppText.errorMaxItemPhotos);
  }

  void setSubFormPhotoError(String? message) {
    state = state.copyWith(
      subForm: state.subForm.copyWith(
        photoError: message,
        clearPhotoError: message == null,
      ),
    );
  }

  void removeSubFormPhotoAt(int index) {
    if (index < 0 || index >= state.subForm.photos.length) return;
    final list = List<ItemPhotoInput>.from(state.subForm.photos);
    list.removeAt(index);
    state = state.copyWith(
      subForm: state.subForm.copyWith(photos: list, clearPhotoError: true),
    );
  }

  void beginEditItem(int index) {
    if (index < 0 || index >= state.items.length) return;
    final row = state.items[index];
    state = state.copyWith(
      subForm: ItemEntryLogic.fromEditableRow(row),
    );
  }

  void clearOrCancelSubForm() {
    final defaultCat = state.defaultItemCategory;
    state = state.copyWith(subForm: ItemSubFormState(category: defaultCat));
    unawaited(_autoFillSubFormRate(defaultCat, state.startDate ?? state.today));
  }

  void removeItemAt(int index) {
    if (index < 0 || index >= state.items.length) return;
    final row = state.items[index];
    if (row.isPledgedOut) return;

    final updated = List<EditableItemRow>.from(state.items)..removeAt(index);
    final updatedChecked = Set<String>.from(state.linkedCheckedSourceItemIds);
    if (row.draft.sourceItemId != null) {
      updatedChecked.remove(row.draft.sourceItemId);
    }

    var nextSubForm = state.subForm;
    final resetSubForm = nextSubForm.editingDraftKey == row.draftKey;
    if (resetSubForm) {
      nextSubForm = ItemSubFormState(category: state.defaultItemCategory);
    }

    state = state.copyWith(
      items: updated,
      linkedCheckedSourceItemIds: updatedChecked,
      subForm: nextSubForm,
    );
    if (resetSubForm) {
      unawaited(
        _autoFillSubFormRate(
          state.defaultItemCategory,
          state.startDate ?? state.today,
        ),
      );
    }
  }

  /// Validates and commits the active [subForm] into [state.items]. Returns `true` if added.
  bool commitSubFormItem() {
    final evaluated = ItemEntryLogic.evaluate(
      state.subForm.copyWith(showRequiredErrors: true),
    );
    if (!evaluated.isValid) {
      state = state.copyWith(subForm: evaluated);
      return false;
    }

    final draft = ItemEntryLogic.toItemDraft(evaluated);
    final updatedItems = List<EditableItemRow>.from(state.items);
    int seq = state.nextDraftSeq;

    if (evaluated.editingDraftKey != null) {
      final idx = updatedItems
          .indexWhere((r) => r.draftKey == evaluated.editingDraftKey);
      if (idx != -1) {
        final existingRow = updatedItems[idx];
        updatedItems[idx] = existingRow.copyWith(
          draft: draft,
          userEditedRate: evaluated.userEditedRate,
          usedTodayRateFallback: evaluated.usedTodayRateFallback,
          fallbackAsOfDate: evaluated.fallbackAsOfDate,
          clearFallbackDate: !evaluated.usedTodayRateFallback,
        );
      }
    } else {
      updatedItems.add(
        EditableItemRow(
          draftKey: 'item_${seq++}',
          draft: draft,
          isPledgedOut: false,
          userEditedRate: evaluated.userEditedRate,
          usedTodayRateFallback: evaluated.usedTodayRateFallback,
          fallbackAsOfDate: evaluated.fallbackAsOfDate,
        ),
      );
    }

    final defaultCat = state.defaultItemCategory;
    state = state.copyWith(
      items: updatedItems,
      subForm: ItemSubFormState(category: defaultCat),
      nextDraftSeq: seq,
      clearSubmitError: true,
    );
    unawaited(_autoFillSubFormRate(defaultCat, state.startDate ?? state.today));
    return true;
  }

  // --------------------------------------------------------------------------
  // Save & Edit Confirmation
  // --------------------------------------------------------------------------

  RecordDraft? _buildRecordDraft() {
    final partyId = state.selectedPartyId;
    final start = state.startDate;
    final principal = state.principalMoney;
    final rateBp = state.interestRateBp;
    if (partyId == null ||
        partyId.isEmpty ||
        start == null ||
        principal == null ||
        rateBp == null) {
      return null;
    }

    return RecordDraft(
      type: state.type,
      borrowerId: state.type.isBorrower ? partyId : null,
      lenderId: state.type.isLender ? partyId : null,
      startDate: start,
      principalAmount: principal,
      interestRate: rateBp,
      endDate: state.noEndDate ? null : state.endDate,
      linkedRecordId: state.type.isLender ? state.linkedRecordId : null,
    );
  }

  EditSplitConfirmationPreview? buildConfirmationPreview() {
    if (!state.isEditMode) return null;
    final oldRec = state.loadedRecord;
    final draft = _buildRecordDraft();
    if (oldRec == null || draft == null || oldRec.payments.isEmpty) {
      return null;
    }

    final changesFinancials = draft.principalAmount != oldRec.principalAmount ||
        draft.interestRate != oldRec.interestRate ||
        draft.endDate != oldRec.endDate;
    if (!changesFinancials) return null;

    final oldTotalDue = calculateRecordFinancials(oldRec, state.today).totalDue;
    final simulated = oldRec.copyWith(
      startDate: draft.startDate,
      principalAmount: draft.principalAmount,
      interestRate: draft.interestRate,
      endDate: draft.endDate,
      clearEndDate: draft.endDate == null,
    );
    final reallocated = reallocatePayments(simulated);
    final newTotalDue = calculateRecordFinancials(
      simulated.copyWith(payments: reallocated),
      state.today,
    ).totalDue;

    return EditSplitConfirmationPreview(
      paymentCount: oldRec.payments.length,
      oldTotalDue: oldTotalDue,
      newTotalDue: newTotalDue,
    );
  }

  Money computeTotalLendableAmount() {
    return [for (final row in state.items) row.draft.lendableAmount].sum();
  }

  Money computeNewRecordOverLendable() {
    final principal = state.principalMoney;
    if (state.isEditMode || principal == null || state.items.isEmpty) {
      return Money.zero;
    }
    return overLendableForAmounts(
      principal,
      [for (final row in state.items) row.draft.lendableAmount],
    );
  }

  Future<LedgerRecord?> save({Money overLendableBy = Money.zero}) async {
    if (!state.canSave) return null;
    final draft = _buildRecordDraft();
    if (draft == null) return null;

    final itemDrafts = [for (final row in state.items) row.draft];
    state = state.copyWith(isSaving: true, clearSubmitError: true);

    try {
      final repo = ref.read(recordRepositoryProvider);
      final LedgerRecord saved;
      if (state.isEditMode && state.loadedRecord != null) {
        saved = await repo.updateRecord(
          state.loadedRecord!.id,
          draft,
          itemDrafts,
          loadedUpdatedAt: state.loadedRecord!.updatedAt,
        );
      } else {
        saved = await repo.insertRecordWithSequence(
          draft,
          itemDrafts,
          overLendableBy: overLendableBy,
        );
      }

      // Clean up any temp photos that were added earlier in the session and later removed before saving
      final keptPaths = <String>{
        for (final row in state.items)
          for (final p in row.draft.photos) p.relativePath,
      };
      final abandonedTemp = state.unsavedTempPhotoPaths
          .where((path) => !keptPaths.contains(path))
          .toList();
      if (abandonedTemp.isNotEmpty) {
        await ref.read(photoStoreProvider).deleteMany(abandonedTemp);
      }

      if (!ref.mounted) return saved;
      state = state.copyWith(
        isSaving: false,
        unsavedTempPhotoPaths: const [],
      );
      return saved;
    } on PartyLockedException catch (e) {
      if (!ref.mounted) return null;
      final oldPartyId = state.type.isBorrower
          ? state.loadedRecord?.borrowerId
          : state.loadedRecord?.lenderId;
      state = state.copyWith(
        isSaving: false,
        partyLocked: true,
        dateLocked: true,
        paymentCount: e.paymentCount,
        selectedPartyId: oldPartyId,
        clearSubmitError: true,
      );
      return null;
    } on RecordDateLockedException catch (e) {
      if (!ref.mounted) return null;
      state = state.copyWith(
        isSaving: false,
        dateLocked: true,
        paymentCount: e.paymentCount,
        advanceCount: e.advanceCount,
        startDate: state.loadedRecord?.startDate,
        submitError: AppText.dateLockedWithAdvancesHint,
      );
      return null;
    } on EndDateBeforeAdvanceException catch (e) {
      if (!ref.mounted) return null;
      state = state.copyWith(
        isSaving: false,
        latestAdvanceDate: e.latestAdvanceDate,
        submitError: AppText.formatEndDateBeforeAdvanceError(e.latestAdvanceDate),
      );
      return null;
    } on PrincipalCapException catch (e) {
      if (!ref.mounted) return null;
      state = state.copyWith(
        isSaving: false,
        principalError: AppText.formatOpeningPrincipalCapError(e.room),
      );
      return null;
    } on StaleRecordException {
      if (state.recordId != null) {
        ref.invalidate(recordByIdProvider(state.recordId!));
      }
      if (!ref.mounted) return null;
      state = state.copyWith(
        isSaving: false,
        submitError: AppText.errorRecordChangedConcurrently,
      );
      return null;
    } on RecordStatusException catch (e) {
      if (state.recordId != null) {
        ref.invalidate(recordByIdProvider(state.recordId!));
      }
      if (!ref.mounted) return null;
      state = state.copyWith(
        isSaving: false,
        submitError: e.recordId != state.recordId
            ? AppText.formatLinkedRecordStatusError(
                e.recordId,
                e.actualStatus,
              )
            : AppText.formatRecordStatusMismatchError(e.actualStatus),
      );
      return null;
    } on ItemPledgedException catch (e) {
      if (!ref.mounted) return null;
      state = state.copyWith(
        isSaving: false,
        submitError: e.toString(),
      );
      return null;
    } on DomainValidationException catch (e) {
      if (!ref.mounted) return null;
      state = state.copyWith(
        isSaving: false,
        submitError: e.message,
      );
      return null;
    } catch (e) {
      if (!ref.mounted) return null;
      state = state.copyWith(
        isSaving: false,
        submitError: e.toString(),
      );
      return null;
    }
  }

  Future<void> discardTempPhotos() async {
    if (state.unsavedTempPhotoPaths.isEmpty) return;
    final toDelete = List<String>.from(state.unsavedTempPhotoPaths);
    state = state.copyWith(unsavedTempPhotoPaths: const []);
    await ref.read(photoStoreProvider).deleteMany(toDelete);
  }
}

final addEditRecordNotifierProvider = NotifierProvider.autoDispose
    .family<AddEditRecordNotifier, AddEditRecordState, AddEditRecordArgs>(
  AddEditRecordNotifier.new,
);

/// Categories with optional current market rates (D81) exposed to `ItemEntrySubForm`
/// so `core/ui` never imports `core/data/`.
final recordEntryCategoriesProvider =
    Provider<AsyncValue<List<ItemCategoryRate>>>((ref) {
  return ref.watch(itemCategoriesProvider);
});

/// Current item market rates exposed to `ItemEntrySubForm` so `core/ui` never
/// imports `core/data/`.
@Deprecated('Use recordEntryCategoriesProvider (D81)')
final recordEntryRatesProvider = Provider<AsyncValue<List<ItemRate>>>((ref) {
  return ref.watch(currentRatesProvider);
});

@immutable
class RecordEntryContextData {
  final List<PartyOption> borrowerPartyOptions;
  final List<PartyOption> lenderPartyOptions;
  final Map<String, Borrower> borrowersById;
  final Map<String, Lender> lendersById;
  final List<LedgerRecord> activeBorrowerRecords;
  final Map<String, List<LedgerRecord>> linkedLendersByBorrowerRecordId;

  const RecordEntryContextData({
    required this.borrowerPartyOptions,
    required this.lenderPartyOptions,
    required this.borrowersById,
    required this.lendersById,
    required this.activeBorrowerRecords,
    required this.linkedLendersByBorrowerRecordId,
  });
}

final recordEntryContextProvider = Provider<RecordEntryContextData>((ref) {
  final borrowers =
      ref.watch(borrowersProvider).asData?.value ?? const <Borrower>[];
  final lenders =
      ref.watch(lendersProvider).asData?.value ?? const <Lender>[];
  final activeRecords =
      ref.watch(allActiveRecordsProvider).asData?.value ??
          const <LedgerRecord>[];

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
      if (rec.linkedRecordId != null) {
        linkedLendersByBorrowerRecordId
            .putIfAbsent(rec.linkedRecordId!, () => <LedgerRecord>[])
            .add(rec);
      }
    }
  }

  activeBorrowerRecords.sort((a, b) {
    final dateCmp = b.startDate.compareTo(a.startDate);
    if (dateCmp != 0) return dateCmp;
    return parseNumericSequenceFromId(b.transactionId)
        .compareTo(parseNumericSequenceFromId(a.transactionId));
  });

  final borrowerPartyOptions = [
    for (final b in borrowers)
      PartyOption(
        id: b.id,
        displayId: b.displayId,
        name: b.name,
        partyType: PartyType.borrower,
        subtitle: b.phone ?? '',
        activeRecordCount: activeCountByBorrower[b.id] ?? 0,
      ),
  ];

  final lenderPartyOptions = [
    for (final l in lenders)
      PartyOption(
        id: l.id,
        displayId: l.displayId,
        name: l.name,
        partyType: PartyType.lender,
        lenderType: l.lenderType,
        subtitle: l.lenderType.isInstitution
            ? (l.institutionDetails ?? l.phone ?? '')
            : (l.phone ?? ''),
        activeRecordCount: activeCountByLender[l.id] ?? 0,
      ),
  ];

  return RecordEntryContextData(
    borrowerPartyOptions: borrowerPartyOptions,
    lenderPartyOptions: lenderPartyOptions,
    borrowersById: borrowersById,
    lendersById: lendersById,
    activeBorrowerRecords: activeBorrowerRecords,
    linkedLendersByBorrowerRecordId: linkedLendersByBorrowerRecordId,
  );
});

final recordEntryPhotoStoreProvider = Provider<PhotoStore>((ref) {
  return ref.watch(photoStoreProvider);
});

final recordEntryCanTakePhotoProvider = Provider<bool>((ref) {
  return ref.watch(photoPickerServiceProvider).canTakePhoto;
});

final recordEntryLinkedCustodyProvider =
    Provider.family<RecordCustodyInfo, String>((ref, id) {
  return ref.watch(recordCustodyProvider(id)).asData?.value ??
      RecordCustodyInfo.empty;
});
