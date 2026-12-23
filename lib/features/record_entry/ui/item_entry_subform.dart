import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/domain/caps.dart';
import '../../../core/domain/photo_store.dart';
import '../../../core/domain/record_draft.dart';
import '../../../core/navigation/entry_callbacks.dart';
import '../../../core/ui/app_text.dart';
import '../../../core/ui/app_ui.dart';
import '../providers/add_edit_record_provider.dart';
import '../providers/item_entry_notifier.dart';

/// Collateral Item Entry Sub-Form implementing FIX-ITEM-FORM-1, Step 6.2 photos,
/// D81 built-in/default categories, and D82 keyboard handling.
///
/// Tab order: Name -> Category -> Weight -> Purity -> Rate -> Lend %.
/// On Windows, Enter while focused here commits the item via the nested [AppFormScope];
/// on Android, soft-keyboard Next/Done only advances focus or closes the keyboard.
class ItemEntrySubForm extends ConsumerStatefulWidget {
  final AddEditRecordArgs args;
  final FocusNode subformFocusNode;

  const ItemEntrySubForm({
    super.key,
    required this.args,
    required this.subformFocusNode,
  });

  @override
  ConsumerState<ItemEntrySubForm> createState() => _ItemEntrySubFormState();
}

class _ItemEntrySubFormState extends ConsumerState<ItemEntrySubForm> {
  late final TextEditingController _nameController;
  late final TextEditingController _descController;
  late final TextEditingController _weightController;
  late final TextEditingController _purityController;
  late final TextEditingController _lendController;

  late final FocusNode _nameFocus;
  late final FocusNode _categoryFocus;
  late final FocusNode _weightFocus;
  late final FocusNode _purityFocus;
  late final FocusNode _rateFocus;
  late final FocusNode _lendFocus;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController();
    _descController = TextEditingController();
    _weightController = TextEditingController();
    _purityController = TextEditingController();
    _lendController = TextEditingController();

    _nameFocus = FocusNode();
    _categoryFocus = FocusNode();
    _weightFocus = FocusNode();
    _purityFocus = FocusNode();
    _rateFocus = FocusNode();
    _lendFocus = FocusNode();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descController.dispose();
    _weightController.dispose();
    _purityController.dispose();
    _lendController.dispose();
    _nameFocus.dispose();
    _categoryFocus.dispose();
    _weightFocus.dispose();
    _purityFocus.dispose();
    _rateFocus.dispose();
    _lendFocus.dispose();
    super.dispose();
  }

  bool _syncingControllers = false;

  void _syncControllersIfResetOrSwitched(ItemSubFormState subForm) {
    _syncingControllers = true;
    try {
      if (_nameController.text != subForm.name) {
        _nameController.text = subForm.name;
      }
      if (_descController.text != subForm.description) {
        _descController.text = subForm.description;
      }
      if (_weightController.text != subForm.weightText) {
        _weightController.text = subForm.weightText;
      }
      if (_purityController.text != subForm.purityText) {
        _purityController.text = subForm.purityText;
      }
      if (_lendController.text != subForm.lendPercentText) {
        _lendController.text = subForm.lendPercentText;
      }
    } finally {
      _syncingControllers = false;
    }
  }

  Future<void> _pickOrCapturePhoto({required bool fromCamera}) async {
    final recordState = ref.read(addEditRecordNotifierProvider(widget.args));
    final ctxData = ref.read(recordEntryContextProvider);
    final partyId = recordState.selectedPartyId;
    final selectedDisplayId = partyId == null
        ? null
        : (recordState.type.isBorrower
            ? ctxData.borrowersById[partyId]?.displayId
            : ctxData.lendersById[partyId]?.displayId);
    await ref
        .read(addEditRecordNotifierProvider(widget.args).notifier)
        .acquireSubFormPhoto(
          fromCamera: fromCamera,
          ownerDisplayId: selectedDisplayId ?? recordState.lockedPartyDisplayId,
        );
  }

  Future<void> _confirmAndRemovePhoto(
    int index, {
    required AddEditRecordState recordState,
    required AddEditRecordNotifier notifier,
    required ItemPhotoInput photo,
  }) async {
    if (recordState.paymentCount > 0 && !photo.isNewlyCreated) {
      final confirmed = await showAppDialog<bool>(
        context: context,
        builder: (dialogContext) => AppDialog.alert(
          title: const Text(AppText.dialogRemovePaidItemPhotoTitle),
          description: const Text(AppText.dialogRemovePaidItemPhotoMessage),
          actions: [
            AppButton.ghost(
              key: const Key('confirm_remove_photo_cancel_btn'),
              onPressed: () => closeAppModal<bool>(dialogContext, false),
              child: const Text(AppText.actionCancel),
            ),
            AppButton.destructive(
              key: const Key('confirm_remove_photo_proceed_btn'),
              onPressed: () => closeAppModal<bool>(dialogContext, true),
              child: const Text(AppText.actionRemove),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }
    notifier.removeSubFormPhotoAt(index);
  }

  @override
  Widget build(BuildContext context) {
    final recordState = ref.watch(addEditRecordNotifierProvider(widget.args));
    final notifier =
        ref.read(addEditRecordNotifierProvider(widget.args).notifier);
    final categoriesAsync = ref.watch(recordEntryCategoriesProvider);
    final sub = recordState.subForm;
    final photoStore = ref.watch(recordEntryPhotoStoreProvider);
    final canTakePhoto = ref.watch(recordEntryCanTakePhotoProvider);
    final theme = Theme.of(context);
    final colors = context.appColors;

    _syncControllersIfResetOrSwitched(sub);

    final isEditingItem = sub.editingDraftKey != null;
    final canAddMorePhotos =
        sub.photos.length < PhotoCaps.maxPhotosPerCollateralItem;
    final textScaleAllowsPair =
        MediaQuery.textScalerOf(context).scale(AppTokens.space12) <=
            AppTokens.space16 + AppTokens.space2;

    return Focus(
      focusNode: widget.subformFocusNode,
      child: AppFormScope(
        onSubmit: notifier.commitSubFormItem,
        enablePopScope: false,
        child: AppGlassCard(
          tonal: true,
          padding: const EdgeInsets.all(AppTokens.space16),
          child: FocusTraversalGroup(
            policy: OrderedTraversalPolicy(),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final canPair = textScaleAllowsPair &&
                    constraints.maxWidth >= AppTokens.space48 * 5;

                final weightField = FocusTraversalOrder(
                  order: const NumericFocusOrder(3),
                  child: AppFormField(
                    label: AppText.fieldWeightGramsRequired,
                    errorText: sub.weightError,
                    child: AppTextField(
                      key: const Key('item_weight_field'),
                      focusNode: _weightFocus,
                      controller: _weightController,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'[\d.]')),
                      ],
                      onChanged: (v) {
                        if (_syncingControllers) return;
                        notifier.updateSubFormWeight(v);
                      },
                    ),
                  ),
                );

                final purityField = FocusTraversalOrder(
                  order: const NumericFocusOrder(4),
                  child: AppFormField(
                    label: AppText.fieldPurityPercentRequired,
                    errorText: sub.purityError,
                    child: AppTextField(
                      key: const Key('item_purity_field'),
                      focusNode: _purityFocus,
                      controller: _purityController,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'[\d.]')),
                      ],
                      onChanged: (v) {
                        if (_syncingControllers) return;
                        notifier.updateSubFormPurity(v);
                      },
                    ),
                  ),
                );

                final rateField = FocusTraversalOrder(
                  order: const NumericFocusOrder(5),
                  child: MoneyInputField(
                    key: const Key('item_rate_field'),
                    focusNode: _rateFocus,
                    value: sub.parsedRate,
                    rawValueText: sub.rateText,
                    label: AppText.fieldRatePerGramRequired,
                    errorText: sub.rateError,
                    allowUnformattedDecimalValidation: true,
                    onRawChanged: notifier.updateSubFormRate,
                  ),
                );

                final lendField = FocusTraversalOrder(
                  order: const NumericFocusOrder(6),
                  child: AppFormField(
                    label: AppText.fieldLendPercentRequired,
                    errorText: sub.lendPercentError,
                    child: AppTextField(
                      key: const Key('item_lend_percent_field'),
                      focusNode: _lendFocus,
                      controller: _lendController,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'[\d.]')),
                      ],
                      onChanged: (v) {
                        if (_syncingControllers) return;
                        notifier.updateSubFormLendPercent(v);
                      },
                    ),
                  ),
                );

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        AppIconBadge(
                          icon: isEditingItem ? AppIcons.edit : AppIcons.add,
                          size: AppTokens.space32,
                          backgroundColor: colors.amberContainer,
                          foregroundColor: colors.amber,
                        ),
                        const Gap(AppTokens.space8),
                        Expanded(
                          child: Text(
                            isEditingItem
                                ? AppText.editCollateralItemTitle
                                : AppText.addCollateralItemTitle,
                            style: theme.textTheme.titleSmall,
                          ),
                        ),
                      ],
                    ),
                    const Gap(AppTokens.space12),

                    // 1. Name *
                    FocusTraversalOrder(
                      order: const NumericFocusOrder(1),
                      child: AppFormField(
                        label: AppText.fieldItemNameRequired,
                        errorText: sub.nameError,
                        child: AppTextField(
                          key: const Key('item_name_field'),
                          focusNode: _nameFocus,
                          controller: _nameController,
                          onChanged: (v) {
                            if (_syncingControllers) return;
                            notifier.updateSubFormName(v);
                          },
                        ),
                      ),
                    ),
                    const Gap(AppTokens.space12),

                    // 2. Category * (D81: Gold & Silver first, defaultItemCategory on NEW)
                    FocusTraversalOrder(
                      order: const NumericFocusOrder(2),
                      child: ItemCategoryPicker(
                        key: const Key('item_category_picker'),
                        categories: categoriesAsync.asData?.value,
                        isLoading: categoriesAsync.isLoading &&
                            !categoriesAsync.hasValue,
                        loadError: categoriesAsync.hasError
                            ? categoriesAsync.error.toString()
                            : null,
                        focusNode: _categoryFocus,
                        selectedCategory: sub.category,
                        errorText: sub.categoryError,
                        emptyActionLabel: AppText.emptyRatesLinkLabel,
                        onOpenItemRates: AppEntryCallbacks.openItemRates != null
                            ? () => AppEntryCallbacks.openItemRates!(context)
                            : null,
                        onCategorySelected: (cat) =>
                            notifier.updateSubFormCategory(cat?.category),
                      ),
                    ),
                    const Gap(AppTokens.space12),

                    // 3 & 4. Weight + Purity
                    if (canPair)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: weightField),
                          const Gap(AppTokens.space12),
                          Expanded(child: purityField),
                        ],
                      )
                    else ...[
                      weightField,
                      const Gap(AppTokens.space12),
                      purityField,
                    ],
                    const Gap(AppTokens.space6),
                    Text(
                      AppText.formatFineWeightDisplay(sub.fineWeightMg),
                      key: const Key('item_fine_weight_display'),
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const Gap(AppTokens.space12),

                    // 5 & 6. Rate + Lend %
                    if (canPair)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: rateField),
                          const Gap(AppTokens.space12),
                          Expanded(child: lendField),
                        ],
                      )
                    else ...[
                      rateField,
                      const Gap(AppTokens.space12),
                      lendField,
                    ],
                    if (sub.usedTodayRateFallback &&
                        sub.fallbackAsOfDate != null) ...[
                      const Gap(AppTokens.space4),
                      Text(
                        AppText.formatNoRateRecordedFallback(
                          sub.fallbackAsOfDate!,
                        ),
                        key: const Key('item_rate_fallback_hint'),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.amber,
                        ),
                      ),
                    ],
                    const Gap(AppTokens.space12),
                    AppGlassCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppTokens.space12,
                        vertical: AppTokens.space8,
                      ),
                      tintColor: colors.amberContainer.withValues(alpha: 0.45),
                      child: canPair
                          ? Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    AppText.formatItemValueDisplay(
                                      sub.itemValue,
                                    ),
                                    key: const Key('item_value_display'),
                                    style:
                                        theme.textTheme.labelMedium?.copyWith(
                                      fontFeatures: AppTokens.tabularFigures,
                                    ),
                                  ),
                                ),
                                const Gap(AppTokens.space12),
                                Expanded(
                                  child: Text(
                                    AppText.formatLendableDisplay(
                                      sub.lendableAmount,
                                    ),
                                    key: const Key('item_lendable_display'),
                                    textAlign: TextAlign.end,
                                    style:
                                        theme.textTheme.labelLarge?.copyWith(
                                      color: colors.amber,
                                      fontFeatures: AppTokens.tabularFigures,
                                    ),
                                  ),
                                ),
                              ],
                            )
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  AppText.formatItemValueDisplay(
                                    sub.itemValue,
                                  ),
                                  key: const Key('item_value_display'),
                                  style:
                                      theme.textTheme.labelMedium?.copyWith(
                                    fontFeatures: AppTokens.tabularFigures,
                                  ),
                                ),
                                const Gap(AppTokens.space2),
                                Text(
                                  AppText.formatLendableDisplay(
                                    sub.lendableAmount,
                                  ),
                                  key: const Key('item_lendable_display'),
                                  style: theme.textTheme.labelLarge?.copyWith(
                                    color: colors.amber,
                                    fontFeatures: AppTokens.tabularFigures,
                                  ),
                                ),
                              ],
                            ),
                    ),
                    const Gap(AppTokens.space12),

                    // Description (optional, after Lend % to preserve Name..Lend % Tab order)
                    FocusTraversalOrder(
                      order: const NumericFocusOrder(7),
                      child: AppFormField(
                        label: AppText.fieldDescriptionOptional,
                        errorText: sub.descriptionError,
                        child: AppTextField(
                          key: const Key('item_description_field'),
                          controller: _descController,
                          isLastField: true,
                          onChanged: (v) {
                            if (_syncingControllers) return;
                            notifier.updateSubFormDescription(v);
                          },
                        ),
                      ),
                    ),
                    const Gap(AppTokens.space12),

                    // Photos strip (up to 5 photos, Step 6.2)
                    Text(
                      AppText.formatItemPhotosHeading(
                        sub.photos.length,
                        PhotoCaps.maxPhotosPerCollateralItem,
                      ),
                      style: theme.textTheme.labelMedium,
                    ),
                    const Gap(AppTokens.space8),
                    if (sub.photos.isNotEmpty) ...[
                      Wrap(
                        spacing: AppTokens.space8,
                        runSpacing: AppTokens.space8,
                        children: [
                          for (int i = 0; i < sub.photos.length; i++)
                            _ItemPhotoThumbTile(
                              thumbKey: Key('item_photo_thumb_$i'),
                              photo: sub.photos[i],
                              photoStore: photoStore,
                              onTap: () => FullScreenPhotoViewer.show(
                                context,
                                photoStore: photoStore,
                                relativePaths: [
                                  for (final p in sub.photos) p.relativePath,
                                ],
                                initialIndex: i,
                                lockedProvider: photoViewerLockedProvider,
                                onEnforceSecure: ref
                                    .read(enforcePhotoViewerSecureProvider),
                              ),
                              onRemove: () => _confirmAndRemovePhoto(
                                i,
                                recordState: recordState,
                                notifier: notifier,
                                photo: sub.photos[i],
                              ),
                            ),
                        ],
                      ),
                      const Gap(AppTokens.space8),
                    ],
                    Wrap(
                      spacing: AppTokens.space8,
                      runSpacing: AppTokens.space8,
                      children: [
                        if (canTakePhoto)
                          AppButton.outline(
                            key: const Key('item_photo_take_btn'),
                            size: AppButtonSize.sm,
                            enabled: canAddMorePhotos,
                            onPressed: () =>
                                _pickOrCapturePhoto(fromCamera: true),
                            leading: const Icon(
                              AppIcons.camera,
                              size: AppTokens.iconSizeSmall,
                            ),
                            child: const Text(
                              AppText.photoTake,
                              softWrap: true,
                              textAlign: TextAlign.center,
                            ),
                          ),
                        AppButton.outline(
                          key: const Key('item_photo_choose_btn'),
                          size: AppButtonSize.sm,
                          enabled: canAddMorePhotos,
                          onPressed: () =>
                              _pickOrCapturePhoto(fromCamera: false),
                          leading: const Icon(
                            AppIcons.photo,
                            size: AppTokens.iconSizeSmall,
                          ),
                          child: const Text(
                            AppText.photoChooseFromStorage,
                            softWrap: true,
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ],
                    ),
                    if (sub.photoError != null || !canAddMorePhotos) ...[
                      const Gap(AppTokens.space4),
                      Text(
                        sub.photoError ?? AppText.errorMaxItemPhotos,
                        key: const Key('item_photo_limit_message'),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: sub.photoError != null
                              ? colors.red
                              : theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                    const Gap(AppTokens.space12),

                    Wrap(
                      alignment: WrapAlignment.end,
                      spacing: AppTokens.space8,
                      runSpacing: AppTokens.space8,
                      children: [
                        if (!sub.isUntouched)
                          AppButton.ghost(
                            key: const Key('item_subform_clear_btn'),
                            size: AppButtonSize.sm,
                            onPressed: notifier.clearOrCancelSubForm,
                            child: Text(
                              isEditingItem
                                  ? AppText.actionCancel
                                  : AppText.actionClear,
                            ),
                          ),
                        if (sub.isValid)
                          AppButton(
                            key: const Key('item_subform_commit_btn'),
                            size: AppButtonSize.sm,
                            onPressed: notifier.commitSubFormItem,
                            leading: Icon(
                              isEditingItem ? AppIcons.check : AppIcons.add,
                              size: AppTokens.iconSizeSmall,
                            ),
                            child: Text(
                              isEditingItem
                                  ? AppText.actionUpdateItem
                                  : AppText.actionAddItem,
                            ),
                          )
                        else
                          AppButton.tonal(
                            key: const Key('item_subform_commit_btn'),
                            size: AppButtonSize.sm,
                            onPressed: notifier.commitSubFormItem,
                            leading: const Icon(
                              AppIcons.add,
                              size: AppTokens.iconSizeSmall,
                            ),
                            child: Text(
                              isEditingItem
                                  ? AppText.actionUpdateItem
                                  : AppText.actionAddItem,
                            ),
                          ),
                      ],
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _ItemPhotoThumbTile extends StatelessWidget {
  final Key thumbKey;
  final ItemPhotoInput photo;
  final PhotoStore photoStore;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  const _ItemPhotoThumbTile({
    required this.thumbKey,
    required this.photo,
    required this.photoStore,
    required this.onTap,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.appColors;
    final thumbSize = AppTokens.space48 + AppTokens.space24;
    final placeholder = Container(
      width: thumbSize,
      height: thumbSize,
      color: theme.colorScheme.surfaceContainerHighest,
      child: const Icon(AppIcons.photo),
    );
    return SizedBox(
      width: thumbSize,
      height: thumbSize,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          InkWell(
            key: thumbKey,
            borderRadius: BorderRadius.circular(AppTokens.radius8),
            onTap: onTap,
            child: LazyPhotoThumbnail(
              relativePath: photo.relativePath,
              photoStore: photoStore,
              width: thumbSize,
              height: thumbSize,
              borderRadius: BorderRadius.circular(AppTokens.radius8),
              placeholder: placeholder,
            ),
          ),
          Positioned(
            top: -AppTokens.space8,
            right: -AppTokens.space8,
            child: Material(
              color: colors.red,
              shape: const CircleBorder(),
              child: InkWell(
                key: ValueKey('remove_photo_${photo.relativePath}'),
                customBorder: const CircleBorder(),
                onTap: onRemove,
                child: SizedBox(
                  width: AppTokens.space24,
                  height: AppTokens.space24,
                  child: Icon(
                    AppIcons.close,
                    size: AppTokens.iconSizeSmall,
                    color: theme.colorScheme.onError,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
