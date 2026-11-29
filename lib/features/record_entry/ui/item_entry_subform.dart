import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../../../core/data/providers/repository_providers.dart';
import '../../../core/domain/caps.dart';
import '../../../core/domain/exceptions.dart';
import '../../../core/domain/photo_store.dart';
import '../../../core/domain/record_draft.dart';
import '../../../core/format/format.dart';
import '../../../core/navigation/entry_callbacks.dart';
import '../../../core/platform/platform_providers.dart';
import '../../../core/ui/app_text.dart';
import '../../../core/ui/app_ui.dart';
import '../../../core/ui/item_category_picker.dart';
import '../../../core/ui/lazy_photo_thumbnail.dart';
import '../../../core/ui/money_input_field.dart';
import '../providers/add_edit_record_provider.dart';
import '../providers/item_entry_notifier.dart';
import 'full_screen_photo_viewer.dart';

/// Collateral Item Entry Sub-Form implementing FIX-ITEM-FORM-1 & Step 6.2 photos.
///
/// Tab order: Name -> Category -> Weight -> Purity -> Rate -> Lend %.
/// Pressing Enter while focus is inside this sub-form commits (adds/updates) the item.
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
    final notifier = ref.read(addEditRecordNotifierProvider(widget.args).notifier);
    final currentCount =
        ref.read(addEditRecordNotifierProvider(widget.args)).subForm.photos.length;
    if (currentCount >= PhotoCaps.maxPhotosPerCollateralItem) {
      notifier.reportPhotoLimitReached();
      return;
    }

    final picker = ref.read(photoPickerServiceProvider);
    final photoStore = ref.read(photoStoreProvider);
    notifier.setSubFormPhotoError(null);

    try {
      final Uint8List? rawBytes =
          fromCamera ? await picker.takePhoto() : await picker.pickPhoto();
      if (rawBytes == null || !mounted) return;

      final saved = await photoStore.save(
        rawBytes,
        folder: PhotoFolder.ornaments,
        ownerDisplayId: 'ITEM',
      );
      if (!mounted) return;
      notifier.addSubFormTempPhoto(saved);
    } on DomainValidationException catch (e) {
      notifier.setSubFormPhotoError(e.message);
    } catch (e) {
      notifier.setSubFormPhotoError(e.toString());
    }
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
        builder: (dialogContext) => ShadDialog.alert(
          title: const Text(AppText.dialogRemovePaidItemPhotoTitle),
          description: const Text(AppText.dialogRemovePaidItemPhotoMessage),
          actions: [
            ShadButton.ghost(
              key: const Key('confirm_remove_photo_cancel_btn'),
              onPressed: () => closeAppModal<bool>(dialogContext, false),
              child: const Text(AppText.actionCancel),
            ),
            ShadButton.destructive(
              key: const Key('confirm_remove_photo_proceed_btn'),
              onPressed: () => closeAppModal<bool>(dialogContext, true),
              child: const Text('Remove'),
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
    final sub = recordState.subForm;
    final photoStore = ref.watch(photoStoreProvider);
    final photoPicker = ref.watch(photoPickerServiceProvider);
    final theme = ShadTheme.of(context);

    _syncControllersIfResetOrSwitched(sub);

    final isEditingItem = sub.editingDraftKey != null;
    final fineWeightLabel = sub.fineWeightMg != null
        ? '${formatWeight(sub.fineWeightMg!)} g'
        : AppText.emptyValueDash;
    final itemValueLabel = sub.itemValue != null
        ? formatCurrency(sub.itemValue!)
        : AppText.emptyValueDash;
    final lendableLabel = sub.lendableAmount != null
        ? formatCurrency(sub.lendableAmount!)
        : AppText.emptyValueDash;

    final canAddMorePhotos =
        sub.photos.length < PhotoCaps.maxPhotosPerCollateralItem;

    return Focus(
      focusNode: widget.subformFocusNode,
      child: CallbackShortcuts(
        bindings: <ShortcutActivator, VoidCallback>{
          const SingleActivator(LogicalKeyboardKey.enter): () =>
              notifier.commitSubFormItem(),
          const SingleActivator(LogicalKeyboardKey.numpadEnter): () =>
              notifier.commitSubFormItem(),
        },
        child: ShadCard(
          backgroundColor: theme.colorScheme.card,
          padding: const EdgeInsets.all(AppTokens.space16),
          child: FocusTraversalGroup(
            policy: OrderedTraversalPolicy(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  isEditingItem
                      ? 'Edit Collateral Item'
                      : 'Add Collateral Item',
                  style: theme.textTheme.p.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const Gap(AppTokens.space12),

                // 1. Name *
                FocusTraversalOrder(
                  order: const NumericFocusOrder(1),
                  child: AppFormField(
                    label: 'Item Name *',
                    errorText: sub.nameError,
                    child: ShadInput(
                      key: const Key('item_name_field'),
                      focusNode: _nameFocus,
                      controller: _nameController,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => notifier.commitSubFormItem(),
                      onChanged: (v) {
                        if (_syncingControllers) return;
                        notifier.updateSubFormName(v);
                      },
                    ),
                  ),
                ),
                const Gap(AppTokens.space12),

                // 2. Category *
                FocusTraversalOrder(
                  order: const NumericFocusOrder(2),
                  child: ItemCategoryPicker(
                    key: const Key('item_category_picker'),
                    focusNode: _categoryFocus,
                    selectedCategory: sub.category,
                    errorText: sub.categoryError,
                    emptyActionLabel: AppText.emptyRatesLinkLabel,
                    onOpenItemRates: AppEntryCallbacks.openItemRates != null
                        ? () => AppEntryCallbacks.openItemRates!(context)
                        : null,
                    onSelected: (rate) =>
                        notifier.updateSubFormCategory(rate?.itemCategory),
                  ),
                ),
                const Gap(AppTokens.space12),

                // 3. Weight (g) *
                FocusTraversalOrder(
                  order: const NumericFocusOrder(3),
                  child: AppFormField(
                    label: 'Weight (g) *',
                    errorText: sub.weightError,
                    child: ShadInput(
                      key: const Key('item_weight_field'),
                      focusNode: _weightFocus,
                      controller: _weightController,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => notifier.commitSubFormItem(),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'[\d.]')),
                      ],
                      onChanged: (v) {
                        if (_syncingControllers) return;
                        notifier.updateSubFormWeight(v);
                      },
                    ),
                  ),
                ),
                const Gap(AppTokens.space12),

                // 4. Purity (%) * + directly beneath: Fine weight
                FocusTraversalOrder(
                  order: const NumericFocusOrder(4),
                  child: AppFormField(
                    label: 'Purity (%) *',
                    errorText: sub.purityError,
                    child: ShadInput(
                      key: const Key('item_purity_field'),
                      focusNode: _purityFocus,
                      controller: _purityController,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => notifier.commitSubFormItem(),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'[\d.]')),
                      ],
                      onChanged: (v) {
                        if (_syncingControllers) return;
                        notifier.updateSubFormPurity(v);
                      },
                    ),
                  ),
                ),
                const Gap(AppTokens.space4),
                Text(
                  'Fine weight: $fineWeightLabel',
                  key: const Key('item_fine_weight_display'),
                  style: theme.textTheme.small.copyWith(
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const Gap(AppTokens.space12),

                // 5. Rate (₹/g) * + optional fallback hint (non-blocking)
                FocusTraversalOrder(
                  order: const NumericFocusOrder(5),
                  child: MoneyInputField(
                    key: const Key('item_rate_field'),
                    focusNode: _rateFocus,
                    value: sub.parsedRate,
                    rawValueText: sub.rateText,
                    label: 'Rate (₹/g) *',
                    errorText: sub.rateError,
                    allowUnformattedDecimalValidation: true,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => notifier.commitSubFormItem(),
                    onRawChanged: notifier.updateSubFormRate,
                  ),
                ),
                if (sub.usedTodayRateFallback &&
                    sub.fallbackAsOfDate != null) ...[
                  const Gap(AppTokens.space4),
                  Text(
                    AppText.formatNoRateRecordedFallback(sub.fallbackAsOfDate!),
                    key: const Key('item_rate_fallback_hint'),
                    style: theme.textTheme.muted.copyWith(
                      color: AppTokens.semanticYellow,
                    ),
                  ),
                ],
                const Gap(AppTokens.space12),

                // 6. Lend % * + directly beneath: Item value & Lendable amount
                FocusTraversalOrder(
                  order: const NumericFocusOrder(6),
                  child: AppFormField(
                    label: 'Lend % *',
                    errorText: sub.lendPercentError,
                    child: ShadInput(
                      key: const Key('item_lend_percent_field'),
                      focusNode: _lendFocus,
                      controller: _lendController,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => notifier.commitSubFormItem(),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'[\d.]')),
                      ],
                      onChanged: (v) {
                        if (_syncingControllers) return;
                        notifier.updateSubFormLendPercent(v);
                      },
                    ),
                  ),
                ),
                const Gap(AppTokens.space4),
                Text(
                  'Item value: $itemValueLabel',
                  key: const Key('item_value_display'),
                  style: theme.textTheme.small.copyWith(
                    fontWeight: FontWeight.w500,
                  ),
                ),
                Text(
                  'Lendable amount: $lendableLabel',
                  key: const Key('item_lendable_display'),
                  style: theme.textTheme.small.copyWith(
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const Gap(AppTokens.space12),

                // Description (optional, after Lend % to keep Name..Lend % Tab order clean)
                FocusTraversalOrder(
                  order: const NumericFocusOrder(7),
                  child: AppFormField(
                    label: 'Description (optional)',
                    errorText: sub.descriptionError,
                    child: ShadInput(
                      key: const Key('item_description_field'),
                      controller: _descController,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => notifier.commitSubFormItem(),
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
                  'Item photos (${sub.photos.length}/${PhotoCaps.maxPhotosPerCollateralItem})',
                  style: theme.textTheme.small.copyWith(
                    fontWeight: FontWeight.w500,
                  ),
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
                            relativePaths: [
                              for (final p in sub.photos) p.relativePath,
                            ],
                            initialIndex: i,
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
                    if (photoPicker.canTakePhoto)
                      ShadButton.outline(
                        key: const Key('item_photo_take_btn'),
                        size: ShadButtonSize.sm,
                        enabled: canAddMorePhotos,
                        onPressed: () => _pickOrCapturePhoto(fromCamera: true),
                        leading: const Icon(AppIcons.camera, size: 16),
                        child: const Flexible(
                          child: Text(
                            AppText.photoTake,
                            softWrap: true,
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                    ShadButton.outline(
                      key: const Key('item_photo_choose_btn'),
                      size: ShadButtonSize.sm,
                      enabled: canAddMorePhotos,
                      onPressed: () => _pickOrCapturePhoto(fromCamera: false),
                      leading: const Icon(AppIcons.photo, size: 16),
                      child: const Flexible(
                        child: Text(
                          AppText.photoChooseFromStorage,
                          softWrap: true,
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                  ],
                ),
                if (sub.photoError != null || !canAddMorePhotos) ...[
                  const Gap(AppTokens.space4),
                  Text(
                    sub.photoError ?? AppText.errorMaxItemPhotos,
                    key: const Key('item_photo_limit_message'),
                    style: theme.textTheme.muted.copyWith(
                      color: sub.photoError != null
                          ? AppTokens.semanticRed
                          : theme.colorScheme.mutedForeground,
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
                      ShadButton.ghost(
                        key: const Key('item_subform_clear_btn'),
                        size: ShadButtonSize.sm,
                        onPressed: notifier.clearOrCancelSubForm,
                        child: Text(
                          isEditingItem ? AppText.actionCancel : 'Clear',
                        ),
                      ),
                    ShadButton.secondary(
                      key: const Key('item_subform_commit_btn'),
                      size: ShadButtonSize.sm,
                      onPressed: notifier.commitSubFormItem,
                      leading: const Icon(AppIcons.add, size: 16),
                      child: Text(
                        isEditingItem ? 'Update item' : 'Add item',
                      ),
                    ),
                  ],
                ),
              ],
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
    final theme = ShadTheme.of(context);
    final placeholder = Container(
      width: 72,
      height: 72,
      color: theme.colorScheme.muted,
      child: const Icon(AppIcons.photo),
    );
    return SizedBox(
      width: 72,
      height: 72,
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
              width: 72,
              height: 72,
              borderRadius: BorderRadius.circular(AppTokens.radius8),
              placeholder: placeholder,
            ),
          ),
          Positioned(
            top: -8,
            right: -8,
            child: ShadIconButton.destructive(
              key: ValueKey('remove_photo_${photo.relativePath}'),
              width: 24,
              height: 24,
              padding: EdgeInsets.zero,
              onPressed: onRemove,
              icon: const Icon(AppIcons.close, size: 14),
            ),
          ),
        ],
      ),
    );
  }
}
