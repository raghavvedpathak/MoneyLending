import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../../../core/clock/today_provider.dart';
import '../../../core/data/providers/repository_providers.dart';
import '../../../core/domain/exceptions.dart';
import '../../../core/domain/party.dart';
import '../../../core/domain/photo_store.dart';
import '../../../core/platform/platform_providers.dart';
import '../../../core/ui/app_text.dart';
import '../../../core/ui/app_ui.dart';
import '../../../core/ui/lazy_photo_thumbnail.dart';

/// Modal dialog/sheet to create or edit a Borrower (D30–D33, §Step 5).
///
/// Name is required; phone, address and photo are optional.
/// On Android offers Take photo, Choose from storage and Remove photo;
/// on Windows offers Choose from storage (and Remove photo when a photo exists).
class AddEditBorrowerDialog extends ConsumerStatefulWidget {
  final Borrower? borrower;

  const AddEditBorrowerDialog({
    super.key,
    this.borrower,
  });

  /// Launches the modal centered over the window (or bottom sheet in Compact).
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

  String? get _activeRelativePath {
    if (_newlyPickedPhoto != null) return _newlyPickedPhoto!.relativePath;
    if (_removedExistingPhoto) return null;
    return widget.borrower?.photoFile;
  }

  Future<void> _acquirePhoto({required bool fromCamera}) async {
    final picker = ref.read(photoPickerServiceProvider);
    final photoStore = ref.read(photoStoreProvider);
    setState(() => _photoError = null);

    try {
      final Uint8List? rawBytes =
          fromCamera ? await picker.takePhoto() : await picker.pickPhoto();
      if (rawBytes == null || !mounted) return;

      final previousUnsaved = _newlyPickedPhoto;
      final saved = await photoStore.save(
        rawBytes,
        folder: PhotoFolder.borrowers,
        ownerDisplayId: widget.borrower?.displayId ?? 'CUSTNEW',
      );

      if (previousUnsaved != null && previousUnsaved != saved) {
        await photoStore.delete(previousUnsaved.relativePath);
      }

      if (!mounted) return;
      setState(() {
        _newlyPickedPhoto = saved;
        _removedExistingPhoto = false;
      });
    } on DomainValidationException catch (e) {
      if (mounted) {
        setState(() => _photoError = e.message);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _photoError = e.toString());
      }
    }
  }

  Future<void> _removePhoto() async {
    final photoStore = ref.read(photoStoreProvider);
    final unsaved = _newlyPickedPhoto;
    setState(() {
      _newlyPickedPhoto = null;
      _removedExistingPhoto = true;
      _photoError = null;
    });
    if (unsaved != null) {
      await photoStore.delete(unsaved.relativePath);
    }
  }

  Future<void> _cancel() async {
    final unsaved = _newlyPickedPhoto;
    if (unsaved != null) {
      await ref.read(photoStoreProvider).delete(unsaved.relativePath);
    }
    if (mounted) {
      await closeAppModal<Borrower?>(context);
    }
  }

  Future<void> _save() async {
    final trimmedName = _nameController.text.trim();
    if (trimmedName.isEmpty) {
      setState(() {
        _nameError = 'Name cannot be blank';
      });
      return;
    }

    setState(() {
      _isSaving = true;
      _nameError = null;
    });

    try {
      final repo = ref.read(borrowerRepositoryProvider);
      final today = ref.read(todayProvider);
      final existing = widget.borrower;

      final Borrower saved;
      if (existing == null) {
        saved = await repo.insertBorrowerWithSequence(
          name: trimmedName,
          phone: _phoneController.text.trim(),
          address: _addressController.text.trim(),
          photo: _newlyPickedPhoto,
          createdDate: today,
        );
      } else {
        final photoStore = ref.read(photoStoreProvider);
        final replacingOrRemoving =
            _newlyPickedPhoto != null || _removedExistingPhoto;
        final oldPath = existing.photoFile;
        saved = await repo.updateBorrower(
          existing.copyWith(
            name: trimmedName,
            phone: _phoneController.text.trim(),
            address: _addressController.text.trim(),
          ),
          photo: _newlyPickedPhoto,
          removePhoto: _removedExistingPhoto && _newlyPickedPhoto == null,
        );
        if (replacingOrRemoving && oldPath != null && oldPath.isNotEmpty) {
          PaintingBinding.instance.imageCache
              .evict(FileImage(File(photoStore.resolveFullPath(oldPath))));
          PaintingBinding.instance.imageCache.evict(
            ResizeImage(
              FileImage(File(photoStore.resolveThumbPath(oldPath))),
              width: 256,
              height: 256,
            ),
          );
        }
      }

      if (mounted) {
        await closeAppModal<Borrower?>(context, saved);
      }
    } catch (e) {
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
    final photoStore = ref.watch(photoStoreProvider);
    final photoPicker = ref.watch(photoPickerServiceProvider);
    final activePath = _activeRelativePath;
    final hasPhoto = activePath != null && activePath.isNotEmpty;
    final theme = ShadTheme.of(context);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppTokens.space24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  isEdit ? 'Edit Borrower' : 'New Borrower',
                  style: theme.textTheme.large.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              ShadIconButton.ghost(
                enabled: !_isSaving,
                onPressed: _cancel,
                icon: const Icon(AppIcons.close),
              ),
            ],
          ),
          const Gap(AppTokens.space16),

          // Photo circle + actions
          Center(
            child: _BorrowerAvatarPreview(
              key: ValueKey('dialog_avatar_${activePath ?? 'none'}'),
              relativePath: activePath,
              photoStore: photoStore,
              initialsSource: _nameController.text.trim().isNotEmpty
                  ? _nameController.text.trim()
                  : (widget.borrower?.name ?? 'B'),
              radius: 44,
            ),
          ),
          const Gap(AppTokens.space12),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: AppTokens.space8,
            runSpacing: AppTokens.space8,
            children: [
              if (photoPicker.canTakePhoto)
                ShadButton.outline(
                  key: const Key('borrower_photo_take_btn'),
                  size: ShadButtonSize.sm,
                  enabled: !_isSaving,
                  onPressed: () => _acquirePhoto(fromCamera: true),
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
                key: const Key('borrower_photo_choose_btn'),
                size: ShadButtonSize.sm,
                enabled: !_isSaving,
                onPressed: () => _acquirePhoto(fromCamera: false),
                leading: const Icon(AppIcons.photo, size: 16),
                child: const Flexible(
                  child: Text(
                    AppText.photoChooseFromStorage,
                    softWrap: true,
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
              if (hasPhoto)
                ShadButton.ghost(
                  key: const Key('borrower_photo_remove_btn'),
                  size: ShadButtonSize.sm,
                  enabled: !_isSaving,
                  onPressed: _removePhoto,
                  leading: const Icon(AppIcons.delete, size: 16),
                  child: const Text(AppText.photoRemove),
                ),
            ],
          ),
          const Gap(AppTokens.space8),
          Text(
            AppText.borrowerPhotoConsentNotice,
            key: const Key('borrower_photo_consent_text'),
            style: theme.textTheme.muted,
            textAlign: TextAlign.center,
          ),
          if (_photoError != null) ...[
            const Gap(AppTokens.space8),
            Text(
              _photoError!,
              style: theme.textTheme.small.copyWith(
                color: AppTokens.semanticRed,
              ),
              textAlign: TextAlign.center,
            ),
          ],
          const Gap(AppTokens.space16),

          AppFormField(
            label: 'Name *',
            errorText: _nameError,
            child: ShadInput(
              key: const Key('borrower_name_field'),
              controller: _nameController,
              enabled: !_isSaving,
              onChanged: (_) {
                if (_nameError != null) {
                  setState(() => _nameError = null);
                } else {
                  setState(() {});
                }
              },
            ),
          ),
          const Gap(AppTokens.space12),

          AppFormField(
            label: 'Phone (optional)',
            child: ShadInput(
              key: const Key('borrower_phone_field'),
              controller: _phoneController,
              enabled: !_isSaving,
              keyboardType: TextInputType.phone,
            ),
          ),
          const Gap(AppTokens.space12),

          AppFormField(
            label: 'Address (optional)',
            child: ShadInput(
              key: const Key('borrower_address_field'),
              controller: _addressController,
              enabled: !_isSaving,
              maxLines: 2,
            ),
          ),
          const Gap(AppTokens.space24),

          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              ShadButton.ghost(
                enabled: !_isSaving,
                onPressed: _cancel,
                child: const Text(AppText.actionCancel),
              ),
              const Gap(AppTokens.space8),
              ShadButton(
                key: const Key('borrower_save_btn'),
                enabled: !_isSaving,
                onPressed: _save,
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

class _BorrowerAvatarPreview extends StatelessWidget {
  final String? relativePath;
  final PhotoStore photoStore;
  final String initialsSource;
  final double radius;

  const _BorrowerAvatarPreview({
    super.key,
    required this.relativePath,
    required this.photoStore,
    required this.initialsSource,
    required this.radius,
  });

  @override
  Widget build(BuildContext context) {
    final trimmed = initialsSource.trim();
    final initial = trimmed.isNotEmpty ? trimmed[0].toUpperCase() : 'B';
    final path = relativePath;

    final initialsFallback = AppCircleAvatar(
      radius: radius,
      child: Text(initial),
    );

    if (path != null && path.isNotEmpty) {
      final diameter = radius * 2;
      return LazyPhotoThumbnail(
        relativePath: path,
        photoStore: photoStore,
        width: diameter,
        height: diameter,
        isCircular: true,
        placeholder: initialsFallback,
      );
    }

    return initialsFallback;
  }
}
