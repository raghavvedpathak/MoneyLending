import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/domain/enums.dart';
import '../../../core/domain/exceptions.dart';
import '../../../core/domain/party.dart';
import '../../../core/ui/app_ui.dart';
import '../providers/lender_list_provider.dart';

/// Modal dialog/sheet to create or edit a Lender (Step 1, D63, D67, G.6 Gate 13).
class AddEditLenderDialog extends ConsumerStatefulWidget {
  const AddEditLenderDialog({
    super.key,
    this.lender,
  });

  final Lender? lender;

  static Future<Lender?> show(
    BuildContext context, {
    Lender? lender,
  }) {
    return showAdaptiveModal<Lender>(
      context: context,
      builder: (_) => AddEditLenderDialog(lender: lender),
    );
  }

  @override
  ConsumerState<AddEditLenderDialog> createState() =>
      _AddEditLenderDialogState();
}

class _AddEditLenderDialogState extends ConsumerState<AddEditLenderDialog> {
  late LenderType _lenderType;
  late final TextEditingController _nameController;
  late final TextEditingController _institutionController;
  late final TextEditingController _phoneController;

  bool _isSaving = false;
  String? _nameError;
  String? _institutionError;

  @override
  void initState() {
    super.initState();
    _lenderType = widget.lender?.lenderType ?? LenderType.individual;
    _nameController = TextEditingController(text: widget.lender?.name ?? '');
    _institutionController = TextEditingController(
      text: widget.lender?.institutionDetails ?? '',
    );
    _phoneController = TextEditingController(text: widget.lender?.phone ?? '');
  }

  @override
  void dispose() {
    _nameController.dispose();
    _institutionController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  bool get _hasUnsavedChanges {
    final existing = widget.lender;
    final initType = existing?.lenderType ?? LenderType.individual;
    final initName = existing?.name ?? '';
    final initInst = existing?.institutionDetails ?? '';
    final initPhone = existing?.phone ?? '';
    return _lenderType != initType ||
        _nameController.text != initName ||
        _institutionController.text != initInst ||
        _phoneController.text != initPhone;
  }

  Future<void> _requestClose() async {
    if (_isSaving) return;
    if (!_hasUnsavedChanges) {
      Navigator.of(context).pop<Lender?>(null);
      return;
    }
    final discard = await showDiscardChangesDialog(context);
    if (discard && mounted) {
      Navigator.of(context).pop<Lender?>(null);
    }
  }

  Future<void> _save() async {
    final trimmedName = _nameController.text.trim();
    final trimmedInst = _institutionController.text.trim();

    String? nameErr;
    String? instErr;
    if (trimmedName.isEmpty) {
      nameErr = 'Name cannot be blank';
    }
    if (_lenderType.isInstitution && trimmedInst.isEmpty) {
      instErr = 'Institution details are required';
    }

    if (nameErr != null || instErr != null) {
      setState(() {
        _nameError = nameErr;
        _institutionError = instErr;
      });
      return;
    }

    setState(() {
      _isSaving = true;
      _nameError = null;
      _institutionError = null;
    });

    try {
      final saved = await ref.read(lenderFormActionsProvider).saveLender(
            lenderType: _lenderType,
            name: trimmedName,
            phone: _phoneController.text,
            institutionDetails: trimmedInst,
            existing: widget.lender,
          );
      if (mounted) {
        Navigator.of(context).pop<Lender?>(saved);
      }
    } on DomainValidationException catch (e) {
      if (mounted) {
        setState(() {
          _isSaving = false;
          if (e.field == 'institutionDetails') {
            _institutionError = 'Institution details are required';
          } else {
            _nameError = 'Name cannot be blank';
          }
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
    final isEdit = widget.lender != null;
    final theme = Theme.of(context);

    return UnsavedChangesPopScope(
      hasUnsavedChanges: _hasUnsavedChanges && !_isSaving,
      child: AppShortcuts(
        onClose: _requestClose,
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
                      isEdit ? 'Edit Lender' : 'New Lender',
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
              const Gap(AppTokens.space12),
              AppTabs<LenderType>(
                value: _lenderType,
                onChanged: (next) {
                  if (_isSaving) return;
                  setState(() {
                    _lenderType = next;
                    _institutionError = null;
                  });
                },
                tabs: const [
                  AppTab(
                    value: LenderType.individual,
                    leading: Icon(AppIcons.person, size: 16),
                    child: Text(
                      AppText.lenderTypeIndividual,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  AppTab(
                    value: LenderType.institution,
                    leading: Icon(AppIcons.lenders, size: 16),
                    child: Text(
                      AppText.lenderTypeInstitution,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const Gap(AppTokens.space16),
              AppFormField(
                label: 'Name *',
                errorText: _nameError,
                child: AppInput(
                  key: const Key('lender_name_field'),
                  controller: _nameController,
                  enabled: !_isSaving,
                  textInputAction: TextInputAction.next,
                  onChanged: (_) => setState(() => _nameError = null),
                ),
              ),
              if (_lenderType.isInstitution) ...[
                const Gap(AppTokens.space12),
                AppFormField(
                  label: 'Institution details *',
                  errorText: _institutionError,
                  child: AppInput(
                    key: const Key('lender_institution_field'),
                    controller: _institutionController,
                    enabled: !_isSaving,
                    textInputAction: TextInputAction.next,
                    onChanged: (_) => setState(() => _institutionError = null),
                  ),
                ),
              ],
              const Gap(AppTokens.space12),
              AppFormField(
                label: 'Phone (optional)',
                child: AppInput(
                  key: const Key('lender_phone_field'),
                  controller: _phoneController,
                  enabled: !_isSaving,
                  keyboardType: TextInputType.phone,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _save(),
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
                    key: const Key('lender_save_btn'),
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
        ),
      ),
    );
  }
}
