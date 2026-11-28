import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart';

import '../../../core/clock/today_provider.dart';
import '../../../core/data/providers/repository_providers.dart';
import '../../../core/domain/enums.dart';
import '../../../core/domain/exceptions.dart';
import '../../../core/domain/party.dart';
import '../../../core/ui/app_text.dart';
import '../../../core/ui/app_ui.dart';

/// Modal dialog/sheet to create or edit a Lender (D63, G.6 Gate 13, §Step 6).
///
/// - Individual: requires name only; phone and notes optional.
/// - Institution: requires name + institutionDetails; phone and notes optional.
class AddEditLenderDialog extends ConsumerStatefulWidget {
  final Lender? lender;

  const AddEditLenderDialog({
    super.key,
    this.lender,
  });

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
  late final TextEditingController _notesController;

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
    _notesController = TextEditingController(text: widget.lender?.notes ?? '');
  }

  @override
  void dispose() {
    _nameController.dispose();
    _institutionController.dispose();
    _phoneController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final trimmedName = _nameController.text.trim();
    final trimmedInst = _institutionController.text.trim();
    final trimmedNotes = _notesController.text.trim();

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
      final repo = ref.read(lenderRepositoryProvider);
      final today = ref.read(todayProvider);
      final existing = widget.lender;

      final Lender saved;
      if (existing == null) {
        saved = await repo.insertLenderWithSequence(
          lenderType: _lenderType,
          name: trimmedName,
          phone: _phoneController.text.trim(),
          institutionDetails: _lenderType.isInstitution ? trimmedInst : null,
          notes: trimmedNotes.isEmpty ? null : trimmedNotes,
          createdDate: today,
        );
      } else {
        saved = await repo.updateLender(
          existing.copyWith(
            lenderType: _lenderType,
            name: trimmedName,
            phone: _phoneController.text.trim(),
            institutionDetails: _lenderType.isInstitution ? trimmedInst : null,
            notes: trimmedNotes.isEmpty ? null : trimmedNotes,
          ),
        );
      }

      if (mounted) {
        await closeAppModal<Lender?>(context, saved);
      }
    } on DomainValidationException catch (e) {
      if (mounted) {
        setState(() {
          _isSaving = false;
          if (e.field == 'institutionDetails') {
            _institutionError = e.message;
          } else {
            _nameError = e.message;
          }
        });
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
    final isEdit = widget.lender != null;
    final theme = Theme.of(context);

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
                  isEdit ? 'Edit Lender' : 'New Lender',
                  style: theme.typography.large.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              IconButton.ghost(
                onPressed: _isSaving
                    ? null
                    : () => closeAppModal<Lender?>(context),
                icon: const Icon(AppIcons.close),
              ),
            ],
          ),
          const Gap(AppTokens.space12),
          Tabs(
            index: _lenderType == LenderType.individual ? 0 : 1,
            expand: true,
            onChanged: _isSaving
                ? (_) {}
                : (idx) {
                    setState(() {
                      _lenderType = idx == 1
                          ? LenderType.institution
                          : LenderType.individual;
                      _institutionError = null;
                    });
                  },
            children: const [
              TabItem(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(AppIcons.person, size: 16),
                    Gap(6),
                    Flexible(
                      child: Text(
                        'Individual',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              TabItem(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(AppIcons.lenders, size: 16),
                    Gap(6),
                    Flexible(
                      child: Text(
                        'Institution',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const Gap(AppTokens.space16),
          AppFormField(
            label: 'Name *',
            errorText: _nameError,
            child: TextField(
              key: const Key('lender_name_field'),
              controller: _nameController,
              enabled: !_isSaving,
              onChanged: (_) {
                if (_nameError != null) {
                  setState(() => _nameError = null);
                }
              },
            ),
          ),
          if (_lenderType.isInstitution) ...[
            const Gap(AppTokens.space12),
            AppFormField(
              label: 'Institution details *',
              errorText: _institutionError,
              child: TextField(
                key: const Key('lender_institution_field'),
                controller: _institutionController,
                enabled: !_isSaving,
                onChanged: (_) {
                  if (_institutionError != null) {
                    setState(() => _institutionError = null);
                  }
                },
              ),
            ),
          ],
          const Gap(AppTokens.space12),
          AppFormField(
            label: 'Phone (optional)',
            child: TextField(
              key: const Key('lender_phone_field'),
              controller: _phoneController,
              enabled: !_isSaving,
              keyboardType: TextInputType.phone,
            ),
          ),
          const Gap(AppTokens.space12),
          AppFormField(
            label: 'Notes (optional)',
            child: TextField(
              key: const Key('lender_notes_field'),
              controller: _notesController,
              enabled: !_isSaving,
              maxLines: 2,
            ),
          ),
          const Gap(AppTokens.space24),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              GhostButton(
                onPressed: _isSaving
                    ? null
                    : () => closeAppModal<Lender?>(context),
                child: const Text(AppText.actionCancel),
              ),
              const Gap(AppTokens.space8),
              PrimaryButton(
                key: const Key('lender_save_btn'),
                onPressed: _isSaving ? null : _save,
                child: _isSaving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(),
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
