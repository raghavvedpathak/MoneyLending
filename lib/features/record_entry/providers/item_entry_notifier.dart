import 'package:flutter/foundation.dart';

import '../../../core/domain/caps.dart';
import '../../../core/domain/date_only.dart';
import '../../../core/domain/ledger_item.dart';
import '../../../core/domain/party.dart';
import '../../../core/domain/record_draft.dart';
import '../../../core/domain/risk.dart';
import '../../../core/engine/ledger_engine.dart';
import '../../../core/format/format.dart';
import '../../../core/ui/app_text.dart';

/// Immutable state for the Item Entry Sub-Form (FIX-ITEM-FORM-1, D81).
///
/// Computed engine figures ([fineWeightMg], [itemValue], [lendableAmount]) and inline
/// field errors are produced purely with integer arithmetic on every keystroke by
/// [ItemEntryLogic] / [AddEditRecordNotifier] — never via `double` or model getters.
@immutable
class ItemSubFormState {
  final String? editingDraftKey;
  final String? existingItemId;
  final String? sourceItemId;
  final String name;
  final String? category;
  final bool userPickedCategory;
  final bool categoryHasNoRate;
  final String description;
  final String weightText;
  final String purityText;
  final String rateText;
  final String lendPercentText;

  final bool userEditedRate;
  final bool usedTodayRateFallback;
  final DateOnly? fallbackAsOfDate;
  final bool showRequiredErrors;
  final List<ItemPhotoInput> photos;
  final String? photoError;

  // Derived engine figures (null -> display dash '—')
  final int? fineWeightMg;
  final Money? itemValue;
  final Money? lendableAmount;

  // Derived parsed values for building ItemDraft
  final int? parsedWeightMg;
  final int? parsedPurityBp;
  final Money? parsedRate;
  final int? parsedLendPercentBp;

  // Derived inline error strings
  final String? nameError;
  final String? categoryError;
  final String? descriptionError;
  final String? weightError;
  final String? purityError;
  final String? rateError;
  final String? lendPercentError;

  const ItemSubFormState({
    this.editingDraftKey,
    this.existingItemId,
    this.sourceItemId,
    this.name = '',
    this.category,
    this.userPickedCategory = false,
    this.categoryHasNoRate = false,
    this.description = '',
    this.weightText = '',
    this.purityText = '',
    this.rateText = '',
    this.lendPercentText = '',
    this.userEditedRate = false,
    this.usedTodayRateFallback = false,
    this.fallbackAsOfDate,
    this.showRequiredErrors = false,
    this.photos = const [],
    this.photoError,
    this.fineWeightMg,
    this.itemValue,
    this.lendableAmount,
    this.parsedWeightMg,
    this.parsedPurityBp,
    this.parsedRate,
    this.parsedLendPercentBp,
    this.nameError,
    this.categoryError,
    this.descriptionError,
    this.weightError,
    this.purityError,
    this.rateError,
    this.lendPercentError,
  });

  /// True when the user has not entered any item fields (so a pre-selected D81
  /// default category and its auto-filled rate never block saving a 0-item record
  /// or trigger a spurious "Discard changes?" dialog).
  bool get isUntouched =>
      editingDraftKey == null &&
      name.trim().isEmpty &&
      description.trim().isEmpty &&
      weightText.trim().isEmpty &&
      purityText.trim().isEmpty &&
      !userEditedRate &&
      lendPercentText.trim().isEmpty &&
      photos.isEmpty;

  bool get isValid =>
      nameError == null &&
      categoryError == null &&
      descriptionError == null &&
      weightError == null &&
      purityError == null &&
      rateError == null &&
      lendPercentError == null &&
      name.trim().isNotEmpty &&
      (category != null && category!.trim().isNotEmpty) &&
      parsedWeightMg != null &&
      parsedPurityBp != null &&
      parsedRate != null &&
      parsedLendPercentBp != null &&
      fineWeightMg != null &&
      itemValue != null &&
      lendableAmount != null;

  ItemSubFormState copyWith({
    String? editingDraftKey,
    bool clearEditingDraftKey = false,
    String? existingItemId,
    bool clearExistingItemId = false,
    String? sourceItemId,
    bool clearSourceItemId = false,
    String? name,
    String? category,
    bool clearCategory = false,
    bool? userPickedCategory,
    bool? categoryHasNoRate,
    String? description,
    String? weightText,
    String? purityText,
    String? rateText,
    String? lendPercentText,
    bool? userEditedRate,
    bool? usedTodayRateFallback,
    DateOnly? fallbackAsOfDate,
    bool clearFallbackDate = false,
    bool? showRequiredErrors,
    List<ItemPhotoInput>? photos,
    String? photoError,
    bool clearPhotoError = false,
  }) {
    return ItemEntryLogic.evaluate(
      ItemSubFormState(
        editingDraftKey: clearEditingDraftKey
            ? null
            : (editingDraftKey ?? this.editingDraftKey),
        existingItemId: clearExistingItemId
            ? null
            : (existingItemId ?? this.existingItemId),
        sourceItemId:
            clearSourceItemId ? null : (sourceItemId ?? this.sourceItemId),
        name: name ?? this.name,
        category: clearCategory ? null : (category ?? this.category),
        userPickedCategory: userPickedCategory ?? this.userPickedCategory,
        categoryHasNoRate: categoryHasNoRate ?? this.categoryHasNoRate,
        description: description ?? this.description,
        weightText: weightText ?? this.weightText,
        purityText: purityText ?? this.purityText,
        rateText: rateText ?? this.rateText,
        lendPercentText: lendPercentText ?? this.lendPercentText,
        userEditedRate: userEditedRate ?? this.userEditedRate,
        usedTodayRateFallback:
            usedTodayRateFallback ?? this.usedTodayRateFallback,
        fallbackAsOfDate: clearFallbackDate
            ? null
            : (fallbackAsOfDate ?? this.fallbackAsOfDate),
        showRequiredErrors: showRequiredErrors ?? this.showRequiredErrors,
        photos: photos ?? this.photos,
        photoError:
            clearPhotoError ? null : (photoError ?? this.photoError),
      ),
    );
  }
}

/// Editable collateral item card stored inside [AddEditRecordState.items].
@immutable
class EditableItemRow {
  final String draftKey;
  final ItemDraft draft;
  final int fineWeightMg;
  final bool isPledgedOut;
  final bool userEditedRate;
  final bool usedTodayRateFallback;
  final DateOnly? fallbackAsOfDate;

  EditableItemRow({
    required this.draftKey,
    required this.draft,
    int? fineWeightMg,
    this.isPledgedOut = false,
    this.userEditedRate = false,
    this.usedTodayRateFallback = false,
    this.fallbackAsOfDate,
  }) : fineWeightMg = fineWeightMg ??
            calculateFineWeightMg(draft.weightMg, draft.purityBp);

  factory EditableItemRow.fromDomain(
    LedgerItem item, {
    required String draftKey,
    bool isPledgedOut = false,
  }) {
    return EditableItemRow(
      draftKey: draftKey,
      draft: ItemDraft(
        id: item.id,
        name: item.name,
        itemCategory: item.itemCategory,
        description: item.description,
        weightMg: item.weightMg,
        purityBp: item.purityBp,
        rate: item.rate,
        itemValue: item.itemValue,
        lendPercentageBp: item.lendPercentageBp,
        lendableAmount: item.lendableAmount,
        sourceItemId: item.sourceItemId,
        photos: [for (final img in item.images) ItemPhotoInput.existing(img)],
      ),
      isPledgedOut: isPledgedOut,
      userEditedRate: true, // keep saved snapshot rate in edit mode
    );
  }

  /// Copies an active Borrower item for a linked Lender loan (new UUID assigned on save).
  factory EditableItemRow.copyFromSourceItem(
    LedgerItem sourceItem, {
    required String draftKey,
  }) {
    return EditableItemRow(
      draftKey: draftKey,
      draft: ItemDraft(
        name: sourceItem.name,
        itemCategory: sourceItem.itemCategory,
        description: sourceItem.description,
        weightMg: sourceItem.weightMg,
        purityBp: sourceItem.purityBp,
        rate: sourceItem.rate,
        itemValue: sourceItem.itemValue,
        lendPercentageBp: sourceItem.lendPercentageBp,
        lendableAmount: sourceItem.lendableAmount,
        sourceItemId: sourceItem.id,
        photos: [
          for (final ItemImage img in sourceItem.images)
            ItemPhotoInput.copyFrom(img.file),
        ],
      ),
      isPledgedOut: false,
      userEditedRate: true,
    );
  }

  EditableItemRow copyWith({
    ItemDraft? draft,
    int? fineWeightMg,
    bool? isPledgedOut,
    bool? userEditedRate,
    bool? usedTodayRateFallback,
    DateOnly? fallbackAsOfDate,
    bool clearFallbackDate = false,
  }) {
    final nextDraft = draft ?? this.draft;
    return EditableItemRow(
      draftKey: draftKey,
      draft: nextDraft,
      fineWeightMg: fineWeightMg ??
          (draft != null
              ? calculateFineWeightMg(nextDraft.weightMg, nextDraft.purityBp)
              : this.fineWeightMg),
      isPledgedOut: isPledgedOut ?? this.isPledgedOut,
      userEditedRate: userEditedRate ?? this.userEditedRate,
      usedTodayRateFallback:
          usedTodayRateFallback ?? this.usedTodayRateFallback,
      fallbackAsOfDate: clearFallbackDate
          ? null
          : (fallbackAsOfDate ?? this.fallbackAsOfDate),
    );
  }
}

/// Pure-integer evaluator & builder for [ItemSubFormState] (FIX-ITEM-FORM-1, D56).
abstract final class ItemEntryLogic {
  static ItemSubFormState evaluate(ItemSubFormState input) {
    final trimmedName = input.name.trim();
    String? nameErr;
    if (trimmedName.length > 60) {
      nameErr = AppText.errorMax60Chars;
    } else if (input.showRequiredErrors && trimmedName.isEmpty) {
      nameErr = AppText.errorRequiredField;
    }

    final cat = input.category?.trim() ?? '';
    String? catErr;
    if (input.showRequiredErrors && cat.isEmpty) {
      catErr = AppText.errorRequiredField;
    }

    final trimmedDesc = input.description.trim();
    String? descErr;
    if (trimmedDesc.length > 200) {
      descErr = AppText.errorMax200Chars;
    }

    final weightRes = parseWeightMgInput(input.weightText);
    String? weightErr;
    switch (weightRes.status) {
      case DecimalParseStatus.ok:
        weightErr = null;
      case DecimalParseStatus.empty:
        weightErr = input.showRequiredErrors
            ? AppText.errorWeightMustBePositive
            : null;
      case DecimalParseStatus.notPositive:
      case DecimalParseStatus.invalid:
        weightErr = AppText.errorWeightMustBePositive;
      case DecimalParseStatus.tooManyDecimals:
        weightErr = AppText.errorUseAtMost3Decimals;
      case DecimalParseStatus.exceedsMax:
        weightErr = AppText.errorWeightExceedsCap;
    }

    final purityRes =
        parseBasisPointsInput(input.purityText, allowZero: false);
    String? purityErr;
    switch (purityRes.status) {
      case DecimalParseStatus.ok:
        purityErr = null;
      case DecimalParseStatus.empty:
        purityErr =
            input.showRequiredErrors ? AppText.errorPurityRange : null;
      case DecimalParseStatus.notPositive:
      case DecimalParseStatus.invalid:
      case DecimalParseStatus.exceedsMax:
        purityErr = AppText.errorPurityRange;
      case DecimalParseStatus.tooManyDecimals:
        purityErr = AppText.errorUseAtMost2Decimals;
    }

    final rateRes = parseMoneyInputWithStatus(
      input.rateText,
      maxPaise: LedgerCaps.maxItemRatePerGramPaise,
    );
    String? rateErr;
    switch (rateRes.status) {
      case DecimalParseStatus.ok:
        rateErr = null;
      case DecimalParseStatus.empty:
        rateErr =
            input.showRequiredErrors ? AppText.errorRateMustBePositive : null;
      case DecimalParseStatus.notPositive:
      case DecimalParseStatus.invalid:
        rateErr = AppText.errorRateMustBePositive;
      case DecimalParseStatus.tooManyDecimals:
        rateErr = AppText.errorUseAtMost2Decimals;
      case DecimalParseStatus.exceedsMax:
        rateErr = AppText.errorItemRateExceedsCap;
    }

    final lendRes =
        parseBasisPointsInput(input.lendPercentText, allowZero: false);
    String? lendErr;
    switch (lendRes.status) {
      case DecimalParseStatus.ok:
        lendErr = null;
      case DecimalParseStatus.empty:
        lendErr = input.showRequiredErrors
            ? AppText.errorLendPercentRange
            : null;
      case DecimalParseStatus.notPositive:
      case DecimalParseStatus.invalid:
      case DecimalParseStatus.exceedsMax:
        lendErr = AppText.errorLendPercentRange;
      case DecimalParseStatus.tooManyDecimals:
        lendErr = AppText.errorUseAtMost2Decimals;
    }

    final mg = weightRes.mg;
    final pBp = purityRes.bp;
    final rMoney = rateRes.money;
    final lBp = lendRes.bp;

    int? fineWeightMg;
    Money? itemValue;
    Money? lendableAmount;

    if (mg != null && pBp != null) {
      fineWeightMg = calculateFineWeightMg(mg, pBp);
      if (rMoney != null) {
        final subFigs = computeItemSubFormFigures(
          weightMg: mg,
          purityBp: pBp,
          ratePerGram: rMoney,
          lendPercentageBp: lBp ?? 10000,
        );
        itemValue = subFigs.itemValue;
        if (lBp != null) {
          lendableAmount = subFigs.lendableAmount;
        }
      }
    }

    return ItemSubFormState(
      editingDraftKey: input.editingDraftKey,
      existingItemId: input.existingItemId,
      sourceItemId: input.sourceItemId,
      name: input.name,
      category: input.category,
      userPickedCategory: input.userPickedCategory,
      categoryHasNoRate: input.categoryHasNoRate,
      description: input.description,
      weightText: input.weightText,
      purityText: input.purityText,
      rateText: input.rateText,
      lendPercentText: input.lendPercentText,
      userEditedRate: input.userEditedRate,
      usedTodayRateFallback: input.usedTodayRateFallback,
      fallbackAsOfDate: input.fallbackAsOfDate,
      showRequiredErrors: input.showRequiredErrors,
      photos: input.photos,
      photoError: input.photoError,
      fineWeightMg: fineWeightMg,
      itemValue: itemValue,
      lendableAmount: lendableAmount,
      parsedWeightMg: mg,
      parsedPurityBp: pBp,
      parsedRate: rMoney,
      parsedLendPercentBp: lBp,
      nameError: nameErr,
      categoryError: catErr,
      descriptionError: descErr,
      weightError: weightErr,
      purityError: purityErr,
      rateError: rateErr,
      lendPercentError: lendErr,
    );
  }

  /// Creates an evaluated [ItemSubFormState] prefilled from an existing [EditableItemRow].
  /// Keeps the existing item's category unchanged (D81).
  static ItemSubFormState fromEditableRow(EditableItemRow row) {
    return evaluate(
      ItemSubFormState(
        editingDraftKey: row.draftKey,
        existingItemId: row.draft.id,
        sourceItemId: row.draft.sourceItemId,
        name: row.draft.name,
        category: row.draft.itemCategory,
        userPickedCategory: true,
        description: row.draft.description ?? '',
        weightText: formatWeight(row.draft.weightMg),
        purityText: formatRate(row.draft.purityBp),
        rateText: formatMoneyForInput(row.draft.rate),
        lendPercentText: formatRate(row.draft.lendPercentageBp),
        userEditedRate: row.userEditedRate,
        usedTodayRateFallback: row.usedTodayRateFallback,
        fallbackAsOfDate: row.fallbackAsOfDate,
        photos: row.draft.photos,
      ),
    );
  }

  /// Builds an [ItemDraft] from a validated [ItemSubFormState].
  static ItemDraft toItemDraft(ItemSubFormState state) {
    final trimmedDesc = state.description.trim();
    return ItemDraft(
      id: state.existingItemId,
      name: state.name.trim(),
      itemCategory: state.category!.trim(),
      description: trimmedDesc.isEmpty ? null : trimmedDesc,
      weightMg: state.parsedWeightMg!,
      purityBp: state.parsedPurityBp!,
      rate: state.parsedRate!,
      itemValue: state.itemValue!,
      lendPercentageBp: state.parsedLendPercentBp!,
      lendableAmount: state.lendableAmount!,
      sourceItemId: state.sourceItemId,
      photos: List<ItemPhotoInput>.unmodifiable(state.photos),
    );
  }
}

/// Utility helper returning today's rate fallback result when as-of lookup misses (FIX-RATE-ASOF-1).
({Money? rate, bool usedTodayFallback}) resolveRateAutoFill({
  required ItemRate? asOfRate,
  required List<ItemRate> currentRates,
  required String category,
}) {
  if (asOfRate != null && asOfRate.ratePerUnit > Money.zero) {
    return (rate: asOfRate.ratePerUnit, usedTodayFallback: false);
  }
  final normalized = category.trim().toLowerCase();
  for (final current in currentRates) {
    if (current.itemCategory.trim().toLowerCase() == normalized &&
        current.ratePerUnit > Money.zero) {
      return (rate: current.ratePerUnit, usedTodayFallback: true);
    }
  }
  return (rate: null, usedTodayFallback: false);
}
