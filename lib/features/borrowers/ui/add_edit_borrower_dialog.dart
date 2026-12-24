import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/domain/exceptions.dart';
import '../../../core/domain/party.dart';
import '../../../core/domain/photo_store.dart';
import '../../../core/ui/app_text.dart';
import '../../../core/ui/app_ui.dart';
import '../providers/borrower_list_provider.dart';

/// Modal dialog/sheet to create or edit a Borrower (Step 1, Step 5, D30–D33, D63, D82).
class AddEditBorrowerDialog extends ConsumerStatefulWidget {
  const AddEditBorrowerDialog({
    super.key,
    this.borrower,
  });

  final Borrower? borrower;

  static Future<Borrower?> show(
    BuildContext context, {
    Borrower? borrower,
  }) {
    return showAdaptiveModal<Borrower>(
      context: context,
      builder: (_) => AddEditBorrowerDialog(borrower: borrower),
    );
  }

  @override
  ConsumerState<AddEditBorrowerDialog> createState() =>
      _AddEditBorrowerDialogState();
}

class _AddEditBorrowerDialogState extends ConsumerState<AddEditBorrowerDialog> {
  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  late final TextEditingController _addressController;

  SavedPhoto? _newlyPickedPhoto;
  bool _removedExistingPhoto = false;
  bool _isSaving = false;
  String? _nameError;
  String? _photoError;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.borrower?.name ?? '');
    _phoneController = TextEditingController(text: widget.borrower?.phone ?? '');
    _addressController =
        TextEditingController(text: widget.borrower?.address ?? '');
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  bool get _hasUnsavedChanges {
    final existing = widget.borrower;
    final initName = existing?.name ?? '';
    final initPhone = existing?.phone ?? '';
    final initAddress = existing?.address ?? '';
    return _nameController.text != initName ||
        _phoneController.text != initPhone ||
        _addressController.text != initAddress ||
        _newlyPickedPhoto != null ||
        _removedExistingPhoto;
  }

  String? get _activeRelativePath {
    if (_newlyPickedPhoto != null) return _newlyPickedPhoto!.relativePath;
    if (_removedExistingPhoto) return null;
    return widget.borrower?.photoFile;
  }

  Future<void> _acquirePhoto({required bool fromCamera}) async {
    final actions = ref.read(borrowerFormActionsProvider);
    setState(() => _photoError = null);

    try {
      final saved = await actions.acquirePhoto(
        fromCamera: fromCamera,
        ownerDisplayId: widget.borrower?.displayId ?? 'CUSTNEW',
      );
      if (saved == null || !mounted) return;

      final previousUnsaved = _newlyPickedPhoto;
      if (previousUnsaved != null && previousUnsaved != saved) {
        await actions.deleteUnsavedPhoto(previousUnsaved.relativePath);
      }

      if (!mounted) return;
      setState(() {
        _newlyPickedPhoto = saved;
        _removedExistingPhoto = false;
      });
    } on ImageValidationException catch (e) {
      if (mounted) setState(() => _photoError = e.toString());
    } on Object catch (e) {
      if (mounted) setState(() => _photoError = e.toString());
    }
  }

  Future<void> _removePhoto() async {
    final unsaved = _newlyPickedPhoto;
    setState(() {
      _newlyPickedPhoto = null;
      _removedExistingPhoto = true;
      _photoError = null;
    });
    if (unsaved != null) {
      await ref
          .read(borrowerFormActionsProvider)
          .deleteUnsavedPhoto(unsaved.relativePath);
    }
  }

  Future<void> _discardAndClose() async {
    final unsaved = _newlyPickedPhoto;
    _newlyPickedPhoto = null;
    if (unsaved != null) {
      await ref
          .read(borrowerFormActionsProvider)
          .deleteUnsavedPhoto(unsaved.relativePath);
    }
    if (mounted) {
      Navigator.of(context).pop<Borrower?>(null);
    }
  }

  Future<void> _requestClose() async {
    if (_isSaving) return;
    if (!_hasUnsavedChanges) {
      await _discardAndClose();
      return;
    }
    final discard = await showDiscardChangesDialog(context);
    if (discard && mounted) {
      await _discardAndClose();
    }
  }

  Future<void> _save() async {
    if (_isSaving) return;
    final trimmedName = _nameController.text.trim();
    if (trimmedName.isEmpty) {
      setState(() => _nameError = AppText.errorNameBlank);
      return;
    }

    setState(() {
      _isSaving = true;
      _nameError = null;
    });

    try {
      final saved =
          await ref.read(borrowerFormActionsProvider).saveBorrower(
                name: trimmedName,
                phone: _phoneController.text,
                address: _addressController.text,
                existing: widget.borrower,
                newlyPickedPhoto: _newlyPickedPhoto,
                removedExistingPhoto: _removedExistingPhoto,
              );
      _newlyPickedPhoto = null;
      if (mounted) {
        Navigator.of(context).pop<Borrower?>(saved);
      }
    } on DomainValidationException {
      if (mounted) {
        setState(() {
          _isSaving = false;
          _nameError = AppText.errorNameBlank;
        });
      }
    } on Object catch (e) {
      if (mounted) {
        setState(() {
          _isSaving = false;
          _nameError = e.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.borrower != null;
    final photoStore = ref.watch(borrowerPhotoStoreProvider);
    final canTakePhoto = ref.watch(borrowerCanTakePhotoProvider);
    final activePath = _activeRelativePath;
    final hasPhoto = activePath != null && activePath.isNotEmpty;
    final theme = Theme.of(context);
    final initialsSource = _nameController.text.trim().isNotEmpty
        ? _nameController.text.trim()
        : (widget.borrower?.name ?? 'B');
    final initial =
        initialsSource.isNotEmpty ? initialsSource[0].toUpperCase() : 'B';
    const avatarDiameter = AppTokens.space48 + AppTokens.space40;
    const avatarRadius = avatarDiameter / 2;

    return AppFormScope(
      hasUnsavedChanges: _hasUnsavedChanges && !_isSaving,
      onSubmit: _save,
      onCancel: _discardAndClose,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          AppTokens.space24,
          AppTokens.space24,
          AppTokens.space24,
          AppTokens.space24 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    isEdit
                        ? AppText.editBorrowerTitle
                        : AppText.newBorrowerTitle,
                    style: theme.textTheme.titleLarge,
                  ),
                ),
                AppIconButton.ghost(
                  enabled: !_isSaving,
                  onPressed: _requestClose,
                  icon: const Icon(AppIcons.close),
                ),
              ],
            ),
            const Gap(AppTokens.space16),
            Center(
              child: KeyedSubtree(
                key: ValueKey('dialog_avatar_${activePath ?? 'none'}'),
                child: hasPhoto
                    ? LazyPhotoThumbnail(
                        relativePath: activePath,
                        photoStore: photoStore,
                        width: avatarDiameter,
                        height: avatarDiameter,
                        isCircular: true,
                        placeholder: AppCircleAvatar(
                          radius: avatarRadius,
                          child: Text(initial),
                        ),
                      )
                    : AppCircleAvatar(
                        radius: avatarRadius,
                        child: Text(initial),
                      ),
              ),
            ),
            const Gap(AppTokens.space12),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: AppTokens.space8,
              runSpacing: AppTokens.space8,
              children: [
                if (canTakePhoto)
                  AppButton.outline(
                    key: const Key('borrower_photo_take_btn'),
                    size: AppButtonSize.sm,
                    enabled: !_isSaving,
                    onPressed: () => _acquirePhoto(fromCamera: true),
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
                  key: const Key('borrower_photo_choose_btn'),
                  size: AppButtonSize.sm,
                  enabled: !_isSaving,
                  onPressed: () => _acquirePhoto(fromCamera: false),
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
                if (hasPhoto)
                  AppButton.ghost(
                    key: const Key('borrower_photo_remove_btn'),
                    size: AppButtonSize.sm,
                    enabled: !_isSaving,
                    onPressed: _removePhoto,
                    leading: const Icon(
                      AppIcons.delete,
                      size: AppTokens.iconSizeSmall,
                    ),
                    child: const Text(AppText.photoRemove),
                  ),
              ],
            ),
            const Gap(AppTokens.space8),
            Text(
              AppText.borrowerPhotoConsentNotice,
              key: const Key('borrower_photo_consent_text'),
              style: theme.textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
            if (_photoError != null) ...[
              const Gap(AppTokens.space8),
              Text(
                _photoError!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.error,
                ),
                textAlign: TextAlign.center,
              ),
            ],
            const Gap(AppTokens.space16),
            AppFormField(
              label: AppText.fieldNameRequired,
              errorText: _nameError,
              child: AppTextField(
                key: const Key('borrower_name_field'),
                controller: _nameController,
                enabled: !_isSaving,
                onChanged: (_) => setState(() => _nameError = null),
              ),
            ),
            const Gap(AppTokens.space12),
            AppFormField(
              label: AppText.fieldPhoneOptional,
              child: AppTextField(
                key: const Key('borrower_phone_field'),
                controller: _phoneController,
                enabled: !_isSaving,
                keyboardType: TextInputType.phone,
                onChanged: (_) => setState(() {}),
              ),
            ),
            const Gap(AppTokens.space12),
            AppFormField(
              label: AppText.fieldAddressOptional,
              child: AppTextField(
                key: const Key('borrower_address_field'),
                controller: _addressController,
                enabled: !_isSaving,
                multiline: true,
                maxLines: 2,
                onChanged: (_) => setState(() {}),
              ),
            ),
            const Gap(AppTokens.space24),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                AppButton.ghost(
                  enabled: !_isSaving,
                  onPressed: _requestClose,
                  child: const Text(AppText.actionCancel),
                ),
                const Gap(AppTokens.space8),
                AppButton(
                  key: const Key('borrower_save_btn'),
                  enabled: !_isSaving,
                  onPressed: _save,
                  child: _isSaving
                      ? const SizedBox(
                          width: AppTokens.iconSizeSmall,
                          height: AppTokens.iconSizeSmall,
                          child: CircularProgressIndicator(
                            strokeWidth: AppTokens.space2,
                          ),
                        )
                      : const Text(AppText.actionSave),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
