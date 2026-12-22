import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/domain/exceptions.dart';
import '../../../core/ui/app_text.dart';
import '../../../core/ui/app_ui.dart';
import '../providers/settings_provider.dart';

enum _BackupModeDialogResult {
  simpleDone,
  proceedSecure,
}

/// D106 first-time Backup Mode chooser (Simple preselected vs Secure).
Future<bool> showBackupModeSetupDialog(
  BuildContext context, {
  required SettingsActions actions,
  required BackupFolderRef folder,
}) async {
  final result = await showAppDialog<_BackupModeDialogResult>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _BackupModeSetupDialog(actions: actions),
  );
  if (result == null) return false;
  if (result == _BackupModeDialogResult.simpleDone) return true;
  if (!context.mounted) return false;
  final ok = await showBackupEncryptionSetupDialog(
    context,
    actions: actions,
    folder: folder,
  );
  if (ok && context.mounted) {
    showAppToast(context, message: AppText.backupKeyCreated);
  }
  return ok;
}

class _BackupModeSetupDialog extends StatefulWidget {
  const _BackupModeSetupDialog({
    required this.actions,
  });

  final SettingsActions actions;

  @override
  State<_BackupModeSetupDialog> createState() => _BackupModeSetupDialogState();
}

class _BackupModeSetupDialogState extends State<_BackupModeSetupDialog> {
  bool _chooseSecure = false; // Simple is preselected by default (D106)
  bool _busy = false;

  Future<void> _confirmSimple() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await widget.actions.chooseSimpleBackupMode();
      if (mounted) {
        Navigator.of(context).pop<_BackupModeDialogResult>(
          _BackupModeDialogResult.simpleDone,
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.appColors;

    return PopScope(
      canPop: false,
      child: AppDialog(
        key: const Key('backup_mode_setup_dialog'),
        title: const Text(AppText.backupModeSetupTitle),
        actions: [
          if (_chooseSecure)
            AppButton(
              key: const Key('backup_mode_continue_secure_btn'),
              enabled: !_busy,
              onPressed: () =>
                  Navigator.of(context).pop<_BackupModeDialogResult>(
                _BackupModeDialogResult.proceedSecure,
              ),
              child: const Text(AppText.actionContinue),
            )
          else
            AppButton(
              key: const Key('backup_mode_use_simple_btn'),
              enabled: !_busy,
              onPressed: _confirmSimple,
              child: const Text(AppText.actionUseSimpleMode),
            ),
        ],
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppGlassCard(
                key: const Key('backup_mode_choice_simple'),
                padding: const EdgeInsets.all(AppTokens.space12),
                borderColor: !_chooseSecure
                    ? theme.colorScheme.primary
                    : colors.borderSubtle,
                tintColor: !_chooseSecure
                    ? theme.colorScheme.primaryContainer.withValues(alpha: 0.35)
                    : null,
                onTap: _busy ? null : () => setState(() => _chooseSecure = false),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppText.backupModeSimpleChoice,
                      style: theme.textTheme.titleSmall,
                    ),
                    const Gap(AppTokens.space4),
                    Text(
                      AppText.backupModeSimpleChoiceDesc,
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const Gap(AppTokens.space8),
              AppGlassCard(
                key: const Key('backup_mode_choice_secure'),
                padding: const EdgeInsets.all(AppTokens.space12),
                borderColor: _chooseSecure
                    ? theme.colorScheme.primary
                    : colors.borderSubtle,
                tintColor: _chooseSecure
                    ? theme.colorScheme.primaryContainer.withValues(alpha: 0.35)
                    : null,
                onTap: _busy ? null : () => setState(() => _chooseSecure = true),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppText.backupModeSecureChoice,
                      style: theme.textTheme.titleSmall,
                    ),
                    const Gap(AppTokens.space4),
                    Text(
                      AppText.backupModeSecureChoiceDesc,
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              if (!_chooseSecure) ...[
                const Gap(AppTokens.space12),
                AppGlassCard(
                  tintColor: colors.amberContainer,
                  borderColor: colors.amber,
                  padding: const EdgeInsets.all(AppTokens.space12),
                  child: Text(
                    AppText.backupModeSimpleWarning,
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// D106(4) one-step confirmation dialog to switch from Secure to Simple mode.
Future<bool> showSwitchToSimpleConfirmationDialog(BuildContext context) {
  return showAppDialog<bool>(
    context: context,
    builder: (ctx) => AppDialog.alert(
      title: const Text(AppText.actionSwitchToSimple),
      description: const Text(AppText.backupModeSimpleWarning),
      actions: [
        AppButton.ghost(
          onPressed: () => closeAppModal<bool>(ctx, false),
          child: const Text(AppText.actionCancel),
        ),
        AppButton.destructive(
          key: const Key('switch_to_simple_confirm_btn'),
          onPressed: () => closeAppModal<bool>(ctx, true),
          child: const Text(AppText.actionUseSimpleMode),
        ),
      ],
    ),
  ).then((v) => v == true);
}

/// D83 first-time setup / reset-backup-key dialog:
/// Step 1: optional backup password (`Add a password` or `Skip`)
/// Step 2: show 25-symbol recovery code once with `Copy` and warning
/// Step 3: user types the entire code back (validated by check symbol) before commit.
Future<bool> showBackupEncryptionSetupDialog(
  BuildContext context, {
  required SettingsActions actions,
  required BackupFolderRef folder,
}) {
  return showAppDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _BackupEncryptionSetupDialog(
      actions: actions,
      folder: folder,
    ),
  ).then((v) => v == true);
}

class _BackupEncryptionSetupDialog extends StatefulWidget {
  const _BackupEncryptionSetupDialog({
    required this.actions,
    required this.folder,
  });

  final SettingsActions actions;
  final BackupFolderRef folder;

  @override
  State<_BackupEncryptionSetupDialog> createState() =>
      _BackupEncryptionSetupDialogState();
}

class _BackupEncryptionSetupDialogState
    extends State<_BackupEncryptionSetupDialog> {
  final _pwdCtrl = TextEditingController();
  final _pwdConfirmCtrl = TextEditingController();
  final _codeConfirmCtrl = TextEditingController();

  int _step = 0; // 0 = optional password, 1 = show & confirm recovery code
  bool _busy = false;
  String? _error;
  BackupKeyInfoEntry? _pendingEntry;
  UnlockedBackupMasterKey? _pendingUnlocked;
  String? _recoveryCodeGrouped;

  @override
  void dispose() {
    _pwdCtrl.dispose();
    _pwdConfirmCtrl.dispose();
    _codeConfirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _generateKey({required bool withPassword}) async {
    if (_busy) return;
    String? password;
    if (withPassword) {
      final p1 = _pwdCtrl.text;
      final p2 = _pwdConfirmCtrl.text;
      if (p1.isEmpty) {
        setState(() => _error = AppText.backupPasswordEmptyError);
        return;
      }
      if (p1 != p2) {
        setState(() => _error = AppText.backupPasswordsMismatchError);
        return;
      }
      password = p1;
    }

    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final generated = await widget.actions.generatePendingKeyEntry(
        password: password,
      );
      if (!mounted) return;
      setState(() {
        _pendingEntry = generated.entry;
        _pendingUnlocked = generated.unlockedKey;
        _recoveryCodeGrouped = generated.recoveryCodeGrouped;
        _step = 1;
        _busy = false;
      });
    } on Object catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e.toString();
        });
      }
    }
  }

  Future<void> _confirmRecoveryCode() async {
    if (_busy || _pendingEntry == null || _pendingUnlocked == null) return;
    final typedNormalized =
        RecoveryCodeCodec.normalizeAndValidate(_codeConfirmCtrl.text);
    final expectedNormalized =
        RecoveryCodeCodec.normalizeAndValidate(_recoveryCodeGrouped ?? '');

    if (typedNormalized == null || typedNormalized != expectedNormalized) {
      setState(() => _error = AppText.backupRecoveryCodeInvalidError);
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.actions.commitBackupEncryptionSetup(
        folder: widget.folder,
        entry: _pendingEntry!,
        unlockedKey: _pendingUnlocked!,
        confirmedRecoveryCode: _codeConfirmCtrl.text,
      );
      if (mounted) {
        await closeAppModal<bool>(context, true);
      }
    } on Object catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.appColors;

    return AppFormScope(
      onSubmit: _step == 0
          ? () => _generateKey(withPassword: _pwdCtrl.text.isNotEmpty)
          : _confirmRecoveryCode,
      onCancel: _busy ? null : () => closeAppModal<bool>(context, false),
      enablePopScope: false,
      child: AppDialog(
        key: const Key('backup_encryption_setup_dialog'),
        title: const Text(AppText.backupEncryptionSetupTitle),
        actions: _step == 0
            ? [
                AppButton.ghost(
                  enabled: !_busy,
                  onPressed: () => closeAppModal<bool>(context, false),
                  child: const Text(AppText.actionCancel),
                ),
                AppButton.outline(
                  key: const Key('backup_setup_skip_password_btn'),
                  enabled: !_busy,
                  onPressed: () => _generateKey(withPassword: false),
                  child: const Text(AppText.actionSkip),
                ),
                AppButton(
                  key: const Key('backup_setup_add_password_btn'),
                  enabled: !_busy,
                  onPressed: () => _generateKey(withPassword: true),
                  child: const Text(AppText.actionAddPassword),
                ),
              ]
            : [
                AppButton.ghost(
                  enabled: !_busy,
                  onPressed: () => closeAppModal<bool>(context, false),
                  child: const Text(AppText.actionCancel),
                ),
                AppButton(
                  key: const Key('backup_setup_confirm_code_btn'),
                  enabled: !_busy,
                  onPressed: _confirmRecoveryCode,
                  child: const Text(AppText.actionConfirm),
                ),
              ],
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: _step == 0
                ? [
                    const Text(AppText.backupEncryptionSetupPasswordPrompt),
                    const Gap(AppTokens.space12),
                    AppFormField(
                      label: AppText.backupPasswordLabel,
                      child: AppTextField(
                        key: const Key('backup_setup_password_field'),
                        controller: _pwdCtrl,
                        enabled: !_busy,
                        obscureText: true,
                      ),
                    ),
                    const Gap(AppTokens.space12),
                    AppFormField(
                      label: AppText.backupPasswordConfirmLabel,
                      errorText: _error,
                      child: AppTextField(
                        key: const Key('backup_setup_password_confirm_field'),
                        controller: _pwdConfirmCtrl,
                        enabled: !_busy,
                        obscureText: true,
                        isLastField: true,
                      ),
                    ),
                  ]
                : [
                    Container(
                      padding: const EdgeInsets.all(AppTokens.space12),
                      decoration: BoxDecoration(
                        color: colors.amberContainer,
                        borderRadius: BorderRadius.circular(AppTokens.radius8),
                      ),
                      child: Text(
                        AppText.backupRecoveryCodeWarning,
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                    const Gap(AppTokens.space12),
                    AppGlassCard(
                      tonal: true,
                      padding: const EdgeInsets.all(AppTokens.space12),
                      child: Row(
                        children: [
                          Expanded(
                            child: SelectableText(
                              _recoveryCodeGrouped ?? AppText.emptyValueDash,
                              key: const Key('backup_recovery_code_display'),
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontFeatures: AppTokens.tabularFigures,
                              ),
                            ),
                          ),
                          const Gap(AppTokens.space8),
                          AppButton.outline(
                            key: const Key('backup_recovery_code_copy_btn'),
                            size: AppButtonSize.sm,
                            onPressed: () {
                              final code = _recoveryCodeGrouped;
                              if (code == null) return;
                              Clipboard.setData(ClipboardData(text: code));
                              showAppToast(
                                context,
                                message: AppText.backupRecoveryCodeCopied,
                              );
                            },
                            child: const Text(AppText.actionCopy),
                          ),
                        ],
                      ),
                    ),
                    const Gap(AppTokens.space12),
                    AppFormField(
                      label: AppText.backupRecoveryCodeConfirmPrompt,
                      errorText: _error,
                      child: AppTextField(
                        key: const Key('backup_setup_confirm_code_field'),
                        controller: _codeConfirmCtrl,
                        enabled: !_busy,
                        textCapitalization: TextCapitalization.characters,
                        isLastField: true,
                      ),
                    ),
                  ],
          ),
        ),
      ),
    );
  }
}

/// D83 unlock dialog for an existing `keyinfo.mlkey` (after Reset app or on a new device).
Future<UnlockedBackupMasterKey?> showUnlockBackupFolderDialog(
  BuildContext context, {
  required SettingsActions actions,
  required BackupFolderRef folder,
  required String keyIdHex,
  required bool hasPassword,
  bool allowResetBackupKey = false,
}) {
  return showAppDialog<UnlockedBackupMasterKey>(
    context: context,
    builder: (_) => _UnlockBackupFolderDialog(
      actions: actions,
      folder: folder,
      keyIdHex: keyIdHex,
      hasPassword: hasPassword,
      allowResetBackupKey: allowResetBackupKey,
    ),
  );
}

class _UnlockBackupFolderDialog extends StatefulWidget {
  const _UnlockBackupFolderDialog({
    required this.actions,
    required this.folder,
    required this.keyIdHex,
    required this.hasPassword,
    required this.allowResetBackupKey,
  });

  final SettingsActions actions;
  final BackupFolderRef folder;
  final String keyIdHex;
  final bool hasPassword;
  final bool allowResetBackupKey;

  @override
  State<_UnlockBackupFolderDialog> createState() =>
      _UnlockBackupFolderDialogState();
}

class _UnlockBackupFolderDialogState extends State<_UnlockBackupFolderDialog> {
  final _secretCtrl = TextEditingController();
  late bool _usePassword;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _usePassword = widget.hasPassword;
  }

  @override
  void dispose() {
    _secretCtrl.dispose();
    super.dispose();
  }

  Future<void> _unlock() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final unlocked = _usePassword
          ? await widget.actions.unlockFolderWithPassword(
              folder: widget.folder,
              password: _secretCtrl.text,
              targetKeyIdHex: widget.keyIdHex,
            )
          : await widget.actions.unlockFolderWithRecoveryCode(
              folder: widget.folder,
              recoveryCode: _secretCtrl.text,
              targetKeyIdHex: widget.keyIdHex,
            );
      if (mounted) {
        await closeAppModal<UnlockedBackupMasterKey>(context, unlocked);
      }
    } on BackupEncryptionException {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = AppText.backupWrongSecretError;
        });
      }
    } on BackupDamagedException {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = AppText.backupDamagedError;
        });
      }
    } on Object catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppFormScope(
      onSubmit: _unlock,
      onCancel: _busy ? null : () => closeAppModal<UnlockedBackupMasterKey>(context),
      enablePopScope: false,
      child: AppDialog(
        key: const Key('backup_unlock_folder_dialog'),
        title: const Text(AppText.backupUnlockFolderTitle),
        actions: [
          if (widget.allowResetBackupKey)
            AppButton.ghost(
              key: const Key('backup_unlock_reset_key_btn'),
              enabled: !_busy,
              onPressed: () async {
                final created = await showBackupEncryptionSetupDialog(
                  context,
                  actions: widget.actions,
                  folder: widget.folder,
                );
                if (created && context.mounted) {
                  await closeAppModal<UnlockedBackupMasterKey>(context);
                }
              },
              child: const Text(AppText.backupResetKeyTitle),
            ),
          AppButton.ghost(
            enabled: !_busy,
            onPressed: () => closeAppModal<UnlockedBackupMasterKey>(context),
            child: const Text(AppText.actionCancel),
          ),
          AppButton(
            key: const Key('backup_unlock_submit_btn'),
            enabled: !_busy,
            onPressed: _unlock,
            child: const Text(AppText.actionUnlock),
          ),
        ],
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.hasPassword) ...[
                AppTabs<bool>(
                  value: _usePassword,
                  onChanged: (v) {
                    setState(() {
                      _usePassword = v;
                      _secretCtrl.clear();
                      _error = null;
                    });
                  },
                  tabs: const [
                    AppTab(
                      value: true,
                      child: Text(AppText.backupUnlockUsePasswordTab),
                    ),
                    AppTab(
                      value: false,
                      child: Text(AppText.backupUnlockUseCodeTab),
                    ),
                  ],
                ),
                const Gap(AppTokens.space12),
              ],
              AppFormField(
                label: _usePassword
                    ? AppText.backupPasswordLabel
                    : AppText.backupRecoveryCodeLabel,
                errorText: _error,
                child: AppTextField(
                  key: const Key('backup_unlock_secret_field'),
                  controller: _secretCtrl,
                  enabled: !_busy,
                  obscureText: _usePassword,
                  textCapitalization: _usePassword
                      ? TextCapitalization.none
                      : TextCapitalization.characters,
                  isLastField: true,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// D83 dialog to add, change, or remove the optional backup password on the newest key.
Future<void> showManageBackupPasswordDialog(
  BuildContext context, {
  required SettingsActions actions,
  required BackupFolderRef folder,
  required bool hasPassword,
}) {
  return showAppDialog<void>(
    context: context,
    builder: (_) => _ManageBackupPasswordDialog(
      actions: actions,
      folder: folder,
      hasPassword: hasPassword,
    ),
  );
}

class _ManageBackupPasswordDialog extends StatefulWidget {
  const _ManageBackupPasswordDialog({
    required this.actions,
    required this.folder,
    required this.hasPassword,
  });

  final SettingsActions actions;
  final BackupFolderRef folder;
  final bool hasPassword;

  @override
  State<_ManageBackupPasswordDialog> createState() =>
      _ManageBackupPasswordDialogState();
}

class _ManageBackupPasswordDialogState
    extends State<_ManageBackupPasswordDialog> {
  final _currentCtrl = TextEditingController();
  final _newPwdCtrl = TextEditingController();
  final _confirmPwdCtrl = TextEditingController();
  bool _useCodeToVerify = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _currentCtrl.dispose();
    _newPwdCtrl.dispose();
    _confirmPwdCtrl.dispose();
    super.dispose();
  }

  Future<void> _savePassword() async {
    if (_busy) return;
    final p1 = _newPwdCtrl.text;
    final p2 = _confirmPwdCtrl.text;
    if (p1.isEmpty) {
      setState(() => _error = AppText.backupPasswordEmptyError);
      return;
    }
    if (p1 != p2) {
      setState(() => _error = AppText.backupPasswordsMismatchError);
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.actions.updateBackupPassword(
        folder: widget.folder,
        newPassword: p1,
        currentPassword:
            widget.hasPassword && !_useCodeToVerify ? _currentCtrl.text : null,
        currentRecoveryCode:
            widget.hasPassword && _useCodeToVerify ? _currentCtrl.text : null,
      );
      if (mounted) {
        showAppToast(context, message: AppText.backupPasswordUpdated);
        await closeAppModal<void>(context);
      }
    } on BackupEncryptionException {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = AppText.backupWrongSecretError;
        });
      }
    } on Object catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e.toString();
        });
      }
    }
  }

  Future<void> _removePassword() async {
    if (_busy) return;
    final confirmed = await showAppDialog<bool>(
      context: context,
      builder: (ctx) => AppDialog.alert(
        title: const Text(AppText.backupPasswordRemoveBtn),
        description: const Text(AppText.backupPasswordRemovalWarning),
        actions: [
          AppButton.ghost(
            onPressed: () => closeAppModal<bool>(ctx, false),
            child: const Text(AppText.actionCancel),
          ),
          AppButton.destructive(
            onPressed: () => closeAppModal<bool>(ctx, true),
            child: const Text(AppText.backupPasswordRemoveBtn),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.actions.updateBackupPassword(
        folder: widget.folder,
        newPassword: null,
        currentPassword: !_useCodeToVerify ? _currentCtrl.text : null,
        currentRecoveryCode: _useCodeToVerify ? _currentCtrl.text : null,
      );
      if (mounted) {
        showAppToast(context, message: AppText.backupPasswordRemoved);
        await closeAppModal<void>(context);
      }
    } on BackupEncryptionException {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = AppText.backupWrongSecretError;
        });
      }
    } on Object catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppFormScope(
      onSubmit: _savePassword,
      onCancel: _busy ? null : () => closeAppModal<void>(context),
      enablePopScope: false,
      child: AppDialog(
        title: const Text(AppText.backupPasswordManageTitle),
        actions: [
          if (widget.hasPassword)
            AppButton.ghost(
              enabled: !_busy,
              onPressed: _removePassword,
              child: const Text(AppText.backupPasswordRemoveBtn),
            ),
          AppButton.ghost(
            enabled: !_busy,
            onPressed: () => closeAppModal<void>(context),
            child: const Text(AppText.actionCancel),
          ),
          AppButton(
            enabled: !_busy,
            onPressed: _savePassword,
            child: const Text(AppText.actionSave),
          ),
        ],
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.hasPassword) ...[
                AppTabs<bool>(
                  value: _useCodeToVerify,
                  onChanged: (v) {
                    setState(() {
                      _useCodeToVerify = v;
                      _currentCtrl.clear();
                      _error = null;
                    });
                  },
                  tabs: const [
                    AppTab(
                      value: false,
                      child: Text(AppText.backupUnlockUsePasswordTab),
                    ),
                    AppTab(
                      value: true,
                      child: Text(AppText.backupUnlockUseCodeTab),
                    ),
                  ],
                ),
                const Gap(AppTokens.space12),
                AppFormField(
                  label: _useCodeToVerify
                      ? AppText.backupRecoveryCodeLabel
                      : AppText.backupPasswordLabel,
                  child: AppTextField(
                    controller: _currentCtrl,
                    enabled: !_busy,
                    obscureText: !_useCodeToVerify,
                  ),
                ),
                const Gap(AppTokens.space12),
              ],
              AppFormField(
                label: AppText.backupPasswordLabel,
                child: AppTextField(
                  controller: _newPwdCtrl,
                  enabled: !_busy,
                  obscureText: true,
                ),
              ),
              const Gap(AppTokens.space12),
              AppFormField(
                label: AppText.backupPasswordConfirmLabel,
                errorText: _error,
                child: AppTextField(
                  controller: _confirmPwdCtrl,
                  enabled: !_busy,
                  obscureText: true,
                  isLastField: true,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// D83 dialog to rotate the recovery code on the newest key entry.
Future<void> showRotateRecoveryCodeDialog(
  BuildContext context, {
  required SettingsActions actions,
  required BackupFolderRef folder,
  required bool hasPassword,
}) {
  return showAppDialog<void>(
    context: context,
    builder: (_) => _RotateRecoveryCodeDialog(
      actions: actions,
      folder: folder,
      hasPassword: hasPassword,
    ),
  );
}

class _RotateRecoveryCodeDialog extends StatefulWidget {
  const _RotateRecoveryCodeDialog({
    required this.actions,
    required this.folder,
    required this.hasPassword,
  });

  final SettingsActions actions;
  final BackupFolderRef folder;
  final bool hasPassword;

  @override
  State<_RotateRecoveryCodeDialog> createState() =>
      _RotateRecoveryCodeDialogState();
}

class _RotateRecoveryCodeDialogState extends State<_RotateRecoveryCodeDialog> {
  final _verifyCtrl = TextEditingController();
  bool _busy = false;
  String? _error;
  String? _newCode;

  @override
  void dispose() {
    _verifyCtrl.dispose();
    super.dispose();
  }

  Future<void> _rotate() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final code = await widget.actions.rotateRecoveryCode(
        folder: widget.folder,
        currentPassword: widget.hasPassword ? _verifyCtrl.text : null,
        currentRecoveryCode: widget.hasPassword ? null : _verifyCtrl.text,
      );
      if (mounted) {
        setState(() {
          _busy = false;
          _newCode = code;
        });
      }
    } on BackupEncryptionException {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = AppText.backupWrongSecretError;
        });
      }
    } on Object catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.appColors;

    return AppFormScope(
      onSubmit: _newCode == null ? _rotate : () => closeAppModal<void>(context),
      onCancel: _busy ? null : () => closeAppModal<void>(context),
      enablePopScope: false,
      child: AppDialog(
        title: const Text(AppText.backupNewRecoveryCodeTitle),
        actions: _newCode == null
            ? [
                AppButton.ghost(
                  enabled: !_busy,
                  onPressed: () => closeAppModal<void>(context),
                  child: const Text(AppText.actionCancel),
                ),
                AppButton(
                  enabled: !_busy,
                  onPressed: _rotate,
                  child: const Text(AppText.actionConfirm),
                ),
              ]
            : [
                AppButton(
                  onPressed: () {
                    showAppToast(
                      context,
                      message: AppText.backupRecoveryCodeRotated,
                    );
                    closeAppModal<void>(context);
                  },
                  child: const Text(AppText.actionOk),
                ),
              ],
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: _newCode == null
                ? [
                    AppFormField(
                      label: widget.hasPassword
                          ? AppText.backupPasswordLabel
                          : AppText.backupRecoveryCodeLabel,
                      errorText: _error,
                      child: AppTextField(
                        controller: _verifyCtrl,
                        enabled: !_busy,
                        obscureText: widget.hasPassword,
                        isLastField: true,
                      ),
                    ),
                  ]
                : [
                    Container(
                      padding: const EdgeInsets.all(AppTokens.space12),
                      decoration: BoxDecoration(
                        color: colors.amberContainer,
                        borderRadius: BorderRadius.circular(AppTokens.radius8),
                      ),
                      child: Text(
                        AppText.backupRecoveryCodeWarning,
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                    const Gap(AppTokens.space12),
                    AppGlassCard(
                      tonal: true,
                      padding: const EdgeInsets.all(AppTokens.space12),
                      child: Row(
                        children: [
                          Expanded(
                            child: SelectableText(
                              _newCode!,
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontFeatures: AppTokens.tabularFigures,
                              ),
                            ),
                          ),
                          const Gap(AppTokens.space8),
                          AppButton.outline(
                            size: AppButtonSize.sm,
                            onPressed: () {
                              Clipboard.setData(ClipboardData(text: _newCode!));
                              showAppToast(
                                context,
                                message: AppText.backupRecoveryCodeCopied,
                              );
                            },
                            child: const Text(AppText.actionCopy),
                          ),
                        ],
                      ),
                    ),
                  ],
          ),
        ),
      ),
    );
  }
}
