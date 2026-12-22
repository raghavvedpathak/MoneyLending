import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/domain/app_settings.dart';
import '../../../core/domain/exceptions.dart';
import '../../../core/format/format.dart';
import '../../../core/navigation/app_route.dart';
import '../../../core/navigation/navigation_helpers.dart';
import '../../../core/security/app_lock_controller.dart';
import '../../../core/security/pin_hasher.dart';
import '../../../core/ui/app_text.dart';
import '../../../core/ui/app_ui.dart';
import '../providers/settings_provider.dart';
import 'backup_encryption_dialogs.dart';
import 'restore_preview_dialog.dart';

/// Settings tab root screen (Step 10, D63–D66, D78, D81–D83, D87, D90, D91).
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _rateCtrl = TextEditingController();

  bool _businessDirty = false;
  bool _initializedControllers = false;
  bool _isBusy = false;
  String? _rateErrorText;

  String _syncedSignature = '';
  bool _syncingControllers = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _addressCtrl.dispose();
    _rateCtrl.dispose();
    super.dispose();
  }

  void _syncControllersFromSettings(AppSettings settings) {
    final sig =
        '${settings.name}|${settings.phone}|${settings.address}|${settings.defaultInterestRate}';
    if (!_initializedControllers ||
        (!_businessDirty && sig != _syncedSignature)) {
      _initializedControllers = true;
      _syncedSignature = sig;
      _syncingControllers = true;
      try {
        _nameCtrl.text = settings.name;
        _phoneCtrl.text = settings.phone ?? '';
        _addressCtrl.text = settings.address;
        _rateCtrl.text = formatRate(settings.defaultInterestRate);
      } finally {
        _syncingControllers = false;
      }
    }
  }

  void _showSnack(String message, {bool isError = false}) {
    if (!mounted) return;
    showAppToast(context, message: message, isError: isError);
  }

  String? _validateRate(String raw) =>
      ref.read(settingsActionsProvider).validateDefaultRate(raw);

  Future<void> _saveBusinessInfo() async {
    if (_isBusy) return;
    final rateErr = _validateRate(_rateCtrl.text);
    if (rateErr != null) {
      setState(() => _rateErrorText = rateErr);
      return;
    }

    setState(() {
      _rateErrorText = null;
      _isBusy = true;
    });
    try {
      final saveErr = await ref.read(settingsActionsProvider).saveBusinessInfo(
            name: _nameCtrl.text,
            phone: _phoneCtrl.text,
            address: _addressCtrl.text,
            defaultInterestRateText: _rateCtrl.text,
          );
      if (saveErr != null) {
        if (mounted) setState(() => _rateErrorText = saveErr);
        return;
      }
      _businessDirty = false;
      _showSnack(AppText.settingsBusinessSaved);
    } on Object catch (e) {
      _showSnack(e.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _chooseBackupFolder(
    bool hasExisting, {
    required bool backupModeChosen,
  }) async {
    if (_isBusy) return;
    if (!hasExisting) {
      final ack = await showAppDialog<bool>(
        context: context,
        builder: (ctx) => AppDialog.alert(
          title: const Text(AppText.settingsChooseFolderTitle),
          description: const Text(AppText.settingsFolderFirstNoticeEncrypted),
          actions: [
            AppButton.ghost(
              onPressed: () => closeAppModal<bool>(ctx, false),
              child: const Text(AppText.actionCancel),
            ),
            AppButton(
              key: const Key('backup_folder_first_notice_continue'),
              onPressed: () => closeAppModal<bool>(ctx, true),
              child: const Text(AppText.actionContinue),
            ),
          ],
        ),
      );
      if (ack != true || !mounted) return;
    }

    final actions = ref.read(settingsActionsProvider);
    BackupFolderRef? picked;
    setState(() => _isBusy = true);
    try {
      picked = await actions.pickAndSaveBackupFolder();
      if (picked != null) {
        _showSnack(AppText.formatBackupFolderSet(picked.displayName));
      }
    } on BackupFolderException catch (e) {
      _showSnack(_backupFolderErrorMessage(e), isError: true);
    } on Object catch (e) {
      _showSnack(AppText.formatBackupFolderFailed(e), isError: true);
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }

    if (picked != null && !backupModeChosen && mounted) {
      await showBackupModeSetupDialog(
        context,
        actions: actions,
        folder: picked,
      );
    }
  }

  Future<void> _runBackupNow(
    BackupFolderRef? folder, {
    required bool backupModeChosen,
  }) async {
    if (_isBusy) return;
    if (folder == null) {
      _showSnack(AppText.noBackupFolderSet, isError: true);
      return;
    }
    final actions = ref.read(settingsActionsProvider);
    if (!backupModeChosen) {
      final ready = await showBackupModeSetupDialog(
        context,
        actions: actions,
        folder: folder,
      );
      if (!ready || !mounted) return;
    }

    setState(() => _isBusy = true);
    try {
      final result = await actions.runBackupNow();
      _showSnack(
        AppText.formatBackupSavedToast(result.fileName, result.copiedPhotos),
      );
    } on BackupKeyRequiredException catch (e) {
      if (!mounted) return;
      setState(() => _isBusy = false);
      final ready = e.keyIdHex.isEmpty
          ? await showBackupEncryptionSetupDialog(
              context,
              actions: actions,
              folder: folder,
            )
          : (await showUnlockBackupFolderDialog(
                context,
                actions: actions,
                folder: folder,
                keyIdHex: e.keyIdHex,
                hasPassword: e.hasPassword,
                allowResetBackupKey: true,
              )) !=
              null;
      if (ready && mounted) {
        setState(() => _isBusy = true);
        try {
          final retryRes = await actions.runBackupNow();
          _showSnack(
            AppText.formatBackupSavedToast(
              retryRes.fileName,
              retryRes.copiedPhotos,
            ),
          );
        } on Object catch (err) {
          _showSnack(AppText.formatBackupFailedToast(err), isError: true);
        }
      }
    } on InsufficientDiskSpaceException {
      _showSnack(AppText.errorNotEnoughFreeSpace, isError: true);
    } on BackupFolderException catch (e) {
      _showSnack(_backupFolderErrorMessage(e), isError: true);
    } on Object catch (e) {
      _showSnack(AppText.formatBackupFailedToast(e), isError: true);
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _switchBackupMode(
    bool currentlySecure,
    BackupFolderRef? folder,
  ) async {
    if (_isBusy) return;
    final actions = ref.read(settingsActionsProvider);
    if (currentlySecure) {
      final confirmed = await showSwitchToSimpleConfirmationDialog(context);
      if (!confirmed || !mounted) return;
      await actions.chooseSimpleBackupMode();
      _showSnack(AppText.backupEncryptionOffSaved);
      return;
    }

    if (folder == null) {
      await actions.setBackupEncryptionEnabled(true);
      _showSnack(AppText.backupEncryptionOnSaved);
      return;
    }

    final keyInfo = await actions.readFolderKeyInfo(folder);
    final hasKey = await actions.hasStoredMasterKey();
    if (!mounted) return;
    if (keyInfo?.newestKey == null) {
      final created = await showBackupEncryptionSetupDialog(
        context,
        actions: actions,
        folder: folder,
      );
      if (created) _showSnack(AppText.backupKeyCreated);
    } else if (!hasKey) {
      final unlocked = await showUnlockBackupFolderDialog(
        context,
        actions: actions,
        folder: folder,
        keyIdHex: keyInfo!.newestKey!.keyIdHex,
        hasPassword: keyInfo.newestKey!.hasPassword,
        allowResetBackupKey: true,
      );
      if (unlocked != null) {
        await actions.setBackupEncryptionEnabled(true);
        _showSnack(AppText.backupEncryptionOnSaved);
      }
    } else {
      await actions.setBackupEncryptionEnabled(true);
      _showSnack(AppText.backupEncryptionOnSaved);
    }
  }

  Future<void> _openPasswordManager(BackupFolderRef? folder) async {
    if (folder == null) {
      _showSnack(AppText.backupKeyMissingNoFolder, isError: true);
      return;
    }
    final actions = ref.read(settingsActionsProvider);
    final keyInfo = await actions.readFolderKeyInfo(folder);
    if (!mounted) return;
    if (keyInfo?.newestKey == null) {
      final created = await showBackupEncryptionSetupDialog(
        context,
        actions: actions,
        folder: folder,
      );
      if (created) _showSnack(AppText.backupKeyCreated);
      return;
    }
    await showManageBackupPasswordDialog(
      context,
      actions: actions,
      folder: folder,
      hasPassword: keyInfo!.newestKey!.hasPassword,
    );
  }

  Future<void> _openRotateRecoveryCode(BackupFolderRef? folder) async {
    if (folder == null) {
      _showSnack(AppText.backupKeyMissingNoFolder, isError: true);
      return;
    }
    final actions = ref.read(settingsActionsProvider);
    final keyInfo = await actions.readFolderKeyInfo(folder);
    if (!mounted) return;
    if (keyInfo?.newestKey == null) {
      final created = await showBackupEncryptionSetupDialog(
        context,
        actions: actions,
        folder: folder,
      );
      if (created) _showSnack(AppText.backupKeyCreated);
      return;
    }
    await showRotateRecoveryCodeDialog(
      context,
      actions: actions,
      folder: folder,
      hasPassword: keyInfo!.newestKey!.hasPassword,
    );
  }

  Future<void> _openResetBackupKey(BackupFolderRef? folder) async {
    if (folder == null) {
      _showSnack(AppText.backupKeyMissingNoFolder, isError: true);
      return;
    }
    final actions = ref.read(settingsActionsProvider);
    final created = await showBackupEncryptionSetupDialog(
      context,
      actions: actions,
      folder: folder,
    );
    if (created) _showSnack(AppText.backupKeyCreated);
  }

  Future<void> _checkBackupPhotos(BackupFolderRef? folder) async {
    if (_isBusy) return;
    if (folder == null) {
      _showSnack(AppText.noBackupFolderSet, isError: true);
      return;
    }
    setState(() => _isBusy = true);
    try {
      final res =
          await ref.read(settingsActionsProvider).verifyBackupPhotos();
      _showSnack(
        AppText.formatBackupPhotoVerificationResult(
          res.checkedPhotos,
          res.missingRepaired,
        ),
      );
    } on Object catch (e) {
      _showSnack(AppText.formatBackupFailedToast(e), isError: true);
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _exportDataOnlyJson() async {
    if (_isBusy) return;
    final proceed = await showAppDialog<bool>(
      context: context,
      builder: (ctx) => AppDialog.alert(
        title: const Text(AppText.actionExportDataOnly),
        description: const Text(AppText.backupUnencryptedJsonNotice),
        actions: [
          AppButton.ghost(
            onPressed: () => closeAppModal<bool>(ctx, false),
            child: const Text(AppText.actionCancel),
          ),
          AppButton(
            key: const Key('export_data_only_confirm'),
            onPressed: () => closeAppModal<bool>(ctx, true),
            child: const Text(AppText.actionExport),
          ),
        ],
      ),
    );
    if (proceed != true || !mounted) return;

    setState(() => _isBusy = true);
    try {
      final isWindows = defaultTargetPlatform == TargetPlatform.windows;
      final savedPath = await ref
          .read(settingsActionsProvider)
          .exportDataOnlyJson(isWindowsPlatform: isWindows);
      if (!mounted) return;
      if (isWindows && savedPath != null) {
        _showSnack(AppText.formatDataOnlySavedPath(savedPath));
      } else if (!isWindows) {
        _showSnack(AppText.settingsDataOnlySavedReady);
      }
    } on Object catch (e) {
      _showSnack(AppText.formatExportFailed(e), isError: true);
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _restoreFromFolder(BackupFolderRef? folder) async {
    if (_isBusy) return;
    if (folder == null) {
      _showSnack(AppText.noBackupFolderSet, isError: true);
      return;
    }

    final actions = ref.read(settingsActionsProvider);
    setState(() => _isBusy = true);
    List<BackupFileListItem> files;
    try {
      files = await actions.listBackupFiles(folder);
    } on Object catch (e) {
      if (mounted) setState(() => _isBusy = false);
      _showSnack(AppText.formatListBackupsFailed(e), isError: true);
      return;
    }
    if (mounted) setState(() => _isBusy = false);
    if (!mounted) return;

    if (files.isEmpty) {
      _showSnack(AppText.formatNoBackupsInFolder(folder.displayName));
      return;
    }

    var selectedName = files.first.fileName;
    const dialogListWidth =
        LayoutBreakpoints.listPaneWidth + AppTokens.space40;
    const dialogListMaxHeight =
        AppTokens.space48 * 6 + AppTokens.space32;

    final chosen = await showAppDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) {
          final theme = Theme.of(dialogCtx);
          return AppDialog(
            title: const Text(AppText.actionRestoreFromFolder),
            actions: [
              AppButton.ghost(
                onPressed: () => closeAppModal<String?>(dialogCtx),
                child: const Text(AppText.actionCancel),
              ),
              AppButton(
                key: const Key('folder_restore_next_button'),
                onPressed: () => closeAppModal<String>(dialogCtx, selectedName),
                child: const Text(AppText.settingsPreviewRestoreBtn),
              ),
            ],
            child: SizedBox(
              width: dialogListWidth,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxHeight: dialogListMaxHeight,
                ),
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: files.length,
                  itemBuilder: (_, idx) {
                    final item = files[idx];
                    final isSelected = item.fileName == selectedName;
                    return InkWell(
                      borderRadius: BorderRadius.circular(AppTokens.radius8),
                      onTap: () =>
                          setDialogState(() => selectedName = item.fileName),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: AppTokens.space6,
                        ),
                        child: Row(
                          children: [
                            _RadioDot(selected: isSelected),
                            const Gap(AppTokens.space12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    item.fileName,
                                    style: theme.textTheme.labelMedium,
                                  ),
                                  Text(
                                    AppText.formatByteSize(item.sizeBytes),
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: theme.colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          );
        },
      ),
    );

    if (chosen == null || !mounted) return;

    UnlockedBackupMasterKey? decryptionKey;
    while (mounted) {
      setState(() => _isBusy = true);
      try {
        final prepared = await actions.prepareFolderRestore(
          folder: folder,
          fileName: chosen,
          decryptionKey: decryptionKey,
        );
        if (!mounted) return;
        setState(() => _isBusy = false);

        final confirmed =
            await showRestorePreviewDialog(context, prepared.preview);
        if (!confirmed || !mounted) {
          await prepared.dispose();
          return;
        }

        setState(() => _isBusy = true);
        final outcome = await actions.executeRestore(prepared);
        _businessDirty = false;
        _showRestoreOutcome(outcome);
        return;
      } on BackupKeyRequiredException catch (e) {
        if (!mounted) return;
        setState(() => _isBusy = false);
        decryptionKey = await showUnlockBackupFolderDialog(
          context,
          actions: actions,
          folder: folder,
          keyIdHex: e.keyIdHex,
          hasPassword: e.hasPassword,
        );
        if (decryptionKey == null) return;
      } on BackupFileTooLargeException {
        await _showErrorDialog(
          AppText.settingsInvalidBackupTitle,
          AppText.backupLegacyTooLargeError,
        );
        return;
      } on BackupVersionUnsupportedException {
        await _showErrorDialog(
          AppText.settingsUnsupportedVersionTitle,
          AppText.futureBackupVersionError,
        );
        return;
      } on BackupEnvelopeVersionException {
        await _showErrorDialog(
          AppText.settingsUnsupportedVersionTitle,
          AppText.futureBackupVersionError,
        );
        return;
      } on BackupDamagedException {
        await _showErrorDialog(
          AppText.settingsInvalidBackupTitle,
          AppText.backupDamagedError,
        );
        return;
      } on BackupValidationException catch (e) {
        await _showErrorDialog(AppText.settingsInvalidBackupTitle, e.message);
        return;
      } on InsufficientDiskSpaceException {
        _showSnack(AppText.errorNotEnoughFreeSpace, isError: true);
        return;
      } on Object catch (e) {
        _showSnack(AppText.formatRestoreFailed(e), isError: true);
        return;
      } finally {
        if (mounted) setState(() => _isBusy = false);
      }
    }
  }

  Future<void> _importJsonBackupFile() async {
    if (_isBusy) return;
    final actions = ref.read(settingsActionsProvider);
    setState(() => _isBusy = true);
    try {
      final prepared = await actions.pickAndPrepareJsonFileRestore();
      if (prepared == null || !mounted) {
        if (mounted) setState(() => _isBusy = false);
        return;
      }
      setState(() => _isBusy = false);

      final confirmed =
          await showRestorePreviewDialog(context, prepared.preview);
      if (!confirmed || !mounted) {
        await prepared.dispose();
        return;
      }

      setState(() => _isBusy = true);
      final outcome = await actions.executeRestore(prepared);
      _businessDirty = false;
      _showRestoreOutcome(outcome);
    } on BackupFileTooLargeException {
      await _showErrorDialog(
        AppText.settingsInvalidBackupTitle,
        AppText.backupLegacyTooLargeError,
      );
    } on BackupVersionUnsupportedException {
      await _showErrorDialog(
        AppText.settingsUnsupportedVersionTitle,
        AppText.futureBackupVersionError,
      );
    } on BackupDamagedException {
      await _showErrorDialog(
        AppText.settingsInvalidBackupTitle,
        AppText.backupDamagedError,
      );
    } on BackupValidationException catch (e) {
      await _showErrorDialog(AppText.settingsInvalidBackupTitle, e.message);
    } on InsufficientDiskSpaceException {
      _showSnack(AppText.errorNotEnoughFreeSpace, isError: true);
    } on Object catch (e) {
      _showSnack(AppText.formatImportFailed(e), isError: true);
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  String _backupFolderErrorMessage(BackupFolderException e) {
    if (e.detail == 'folder_inside_app_data') {
      return AppText.backupFolderInsideAppError;
    }
    if (e.detail == 'no_backup_folder_set') {
      return AppText.noBackupFolderSet;
    }
    if (e.detail == 'not_documents_folder') {
      return AppText.errorChooseDocumentsFolder;
    }
    return e.detail;
  }

  Future<void> _undoLastRestore() async {
    if (_isBusy) return;
    final actions = ref.read(settingsActionsProvider);
    final copies = await actions.listSafetyCopies();
    if (!mounted) return;
    if (copies.isEmpty) {
      _showSnack(AppText.settingsNoSafetyCopies);
      return;
    }

    var selectedSafety = copies.first.fileName;
    const dialogListWidth =
        LayoutBreakpoints.listPaneWidth + AppTokens.space40;
    const dialogListMaxHeight =
        AppTokens.space48 * 5 + AppTokens.space24;

    final chosen = await showAppDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) {
          final theme = Theme.of(dialogCtx);
          return AppDialog(
            title: const Text(AppText.actionUndoLastRestore),
            actions: [
              AppButton.ghost(
                onPressed: () => closeAppModal<String?>(dialogCtx),
                child: const Text(AppText.actionCancel),
              ),
              AppButton(
                key: const Key('undo_restore_confirm_button'),
                onPressed: () =>
                    closeAppModal<String>(dialogCtx, selectedSafety),
                child: const Text(AppText.actionRestore),
              ),
            ],
            child: SizedBox(
              width: dialogListWidth,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(AppText.settingsUndoChoosePrompt),
                  const Gap(AppTokens.space8),
                  ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxHeight: dialogListMaxHeight,
                    ),
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: copies.length,
                      itemBuilder: (_, idx) {
                        final copy = copies[idx];
                        final isLatest = idx == 0;
                        final isSelected = copy.fileName == selectedSafety;
                        return InkWell(
                          borderRadius:
                              BorderRadius.circular(AppTokens.radius8),
                          onTap: () => setDialogState(
                            () => selectedSafety = copy.fileName,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: AppTokens.space6,
                            ),
                            child: Row(
                              children: [
                                _RadioDot(selected: isSelected),
                                const Gap(AppTokens.space12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        copy.fileName,
                                        style: theme.textTheme.labelMedium,
                                      ),
                                      Text(
                                        isLatest
                                            ? AppText.settingsUndoNewestNote
                                            : AppText.settingsUndoOlderNote,
                                        style:
                                            theme.textTheme.bodySmall?.copyWith(
                                          color: theme
                                              .colorScheme.onSurfaceVariant,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    if (chosen == null || !mounted) return;

    setState(() => _isBusy = true);
    try {
      final outcome = await actions.undoRestoreFromSafety(chosen);
      _businessDirty = false;
      _showRestoreOutcome(outcome);
    } on InsufficientDiskSpaceException {
      _showSnack(AppText.errorNotEnoughFreeSpace, isError: true);
    } on Object catch (e) {
      _showSnack(AppText.formatUndoRestoreFailed(e), isError: true);
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  void _showRestoreOutcome(RestoreOutcome outcome) {
    _showSnack(
      AppText.formatRestoreOutcomeToast(
        borrowers: outcome.restoredBorrowers,
        lenders: outcome.restoredLenders,
        records: outcome.restoredRecords,
        missingPhotos: outcome.missingPhotos,
      ),
    );
  }

  Future<void> _showErrorDialog(String title, String message) async {
    if (!mounted) return;
    await showAppDialog<void>(
      context: context,
      builder: (ctx) => AppDialog.alert(
        title: Text(title),
        description: Text(message),
        actions: [
          AppButton(
            onPressed: () => closeAppModal<void>(ctx),
            child: const Text(AppText.actionOk),
          ),
        ],
      ),
    );
  }

  Future<void> _setOrChangePinDialog({required bool requireCurrentPin}) async {
    final saved = await showAppDialog<bool>(
      context: context,
      builder: (_) =>
          _SetOrChangePinDialog(requireCurrentPin: requireCurrentPin),
    );
    if (saved == true) {
      _showSnack(
        requireCurrentPin
            ? AppText.settingsPinUpdated
            : AppText.settingsAppLockEnabled,
      );
    }
  }

  Future<void> _disableAppLockWithPin() async {
    final disabled = await showAppDialog<bool>(
      context: context,
      builder: (_) => const _DisablePinDialog(),
    );
    if (disabled == true) {
      _showSnack(AppText.settingsAppLockDisabled);
    }
  }

  Future<void> _clearAllData() async {
    final confirmed = await showTypedConfirmDialog(
      context,
      title: AppText.clearAllDataTitle,
      message: AppText.clearAllDataConfirmMessage,
      requiredWord: 'DELETE',
      confirmLabel: AppText.clearAllDataTitle,
      inputFieldKey: const Key('clear_data_confirm_input'),
      confirmButtonKey: const Key('clear_data_confirm_button'),
    );
    if (!confirmed || !mounted) return;

    setState(() => _isBusy = true);
    try {
      await ref.read(settingsActionsProvider).clearAllData();
      _showSnack(AppText.settingsClearDataDone);
    } on Object catch (e) {
      _showSnack(AppText.formatClearDataFailed(e), isError: true);
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _resetApp() async {
    final confirmed = await showTypedConfirmDialog(
      context,
      title: AppText.resetAppTitle,
      message: AppText.resetAppConfirmMessage,
      requiredWord: 'RESET',
      confirmLabel: AppText.resetAppTitle,
      inputFieldKey: const Key('reset_app_confirm_input'),
      confirmButtonKey: const Key('reset_app_confirm_button'),
    );
    if (!confirmed || !mounted) return;

    setState(() => _isBusy = true);
    try {
      await ref.read(settingsActionsProvider).resetApp();
      _businessDirty = false;
      _showSnack(AppText.settingsResetAppDone);
    } on Object catch (e) {
      _showSnack(AppText.formatResetFailed(e), isError: true);
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final viewState = ref.watch(settingsViewProvider);
    final lockState = ref.watch(appLockControllerProvider);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final colors = context.appColors;
    final isWindows = defaultTargetPlatform == TargetPlatform.windows;

    return Scaffold(
      appBar: AppBar(
        title: const Text(AppText.tabSettings),
      ),
      body: AppCanvasBackdrop(
        child: SafeArea(
          top: false,
          bottom: false,
          child: ContentFrame(
            child: switch (viewState) {
              UiLoading() => const Center(child: CircularProgressIndicator()),
              UiError(:final message) => Center(child: Text(message)),
              UiSuccess(:final data) => Builder(
                  builder: (_) {
                    final settings = data.settings;
                    final decodedFolder = data.decodedFolder;
                    final rateCount = data.rateCount;
                    final hasFolderError = settings.lastBackupError != null &&
                        settings.lastBackupError!.trim().isNotEmpty;
                    // D78: No "Change folder" action; offer "Choose folder again" only
                    // when no folder is set or (on Android) when permission/folder errored.
                    final showChooseFolderAgain =
                        decodedFolder == null || (!isWindows && hasFolderError);

                    _syncControllersFromSettings(settings);
                    const timeoutChoices = [1, 5, 15];
                    final selectedTimeout = timeoutChoices.contains(
                      lockState.timeoutMinutes,
                    )
                        ? lockState.timeoutMinutes
                        : 5;

                    return ListView(
                      padding: EdgeInsets.fromLTRB(
                        AppTokens.space16,
                        AppTokens.space12,
                        AppTokens.space16,
                        MediaQuery.paddingOf(context).bottom +
                            AppTokens.space24,
                      ),
                      children: [
                        BackupReminderBanner(
                          shouldShow: data.backupReminder.shouldShow,
                          hasFolder: data.backupReminder.hasFolder,
                          hasError: data.backupReminder.hasError,
                          backupModeChosen:
                              data.backupReminder.backupModeChosen,
                          lastBackupError: data.backupReminder.lastBackupError,
                          onOpenBackupSettings: decodedFolder != null
                              ? () => _runBackupNow(
                                    decodedFolder,
                                    backupModeChosen: settings.backupModeChosen,
                                  )
                              : () => _chooseBackupFolder(
                                    false,
                                    backupModeChosen: settings.backupModeChosen,
                                  ),
                        ),

                        // Status Summary Card
                        AppGlassCard(
                          padding: const EdgeInsets.all(AppTokens.space16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  AppIconBadge(
                                    icon: AppIcons.lenders,
                                    size: AppTokens.space40,
                                    backgroundColor: colors.amberContainer,
                                    foregroundColor: colors.amber,
                                  ),
                                  const Gap(AppTokens.space12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          settings.name.trim().isEmpty
                                              ? AppText.settingsYourBusiness
                                              : settings.name.trim(),
                                          style: theme.textTheme.titleMedium,
                                        ),
                                        const Gap(AppTokens.space2),
                                        Text(
                                          AppText.formatSettingsDefaultRateLine(
                                            settings.defaultInterestRate,
                                            settings.phone,
                                          ),
                                          style: theme.textTheme.bodySmall
                                              ?.copyWith(
                                            color: colorScheme.onSurfaceVariant,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const Gap(AppTokens.space12),
                              Wrap(
                                spacing: AppTokens.space8,
                                runSpacing: AppTokens.space6,
                                children: [
                                  AppFlowPill(
                                    icon: AppIcons.backup,
                                    label: decodedFolder == null
                                        ? AppText.settingsNoBackupFolderChip
                                        : (settings.lastBackupAt != null
                                            ? AppText.settingsBackupReadyChip
                                            : AppText
                                                .settingsFolderSelectedChip),
                                    backgroundColor: decodedFolder != null &&
                                            settings.lastBackupAt != null
                                        ? colors.greenContainer
                                        : (decodedFolder != null
                                            ? colors.amberContainer
                                            : colorScheme.surfaceContainer),
                                    foregroundColor: decodedFolder != null &&
                                            settings.lastBackupAt != null
                                        ? colors.green
                                        : (decodedFolder != null
                                            ? colors.amber
                                            : colorScheme.onSurfaceVariant),
                                  ),
                                  AppFlowPill(
                                    icon: AppIcons.lock,
                                    label: lockState.enabled
                                        ? AppText.settingsPinLockActiveChip
                                        : AppText.settingsPinLockOffChip,
                                    backgroundColor: lockState.enabled
                                        ? colors.greenContainer
                                        : colorScheme.surfaceContainer,
                                    foregroundColor: lockState.enabled
                                        ? colors.green
                                        : colorScheme.onSurfaceVariant,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const Gap(AppTokens.space16),

                        // Quick Navigation: Item Market Rates, Audit Log, Check data (D90)
                        const AppSectionHeader(
                          title: AppText.settingsSectionRatesHistory,
                        ),
                        AppGlassCard(
                          padding: EdgeInsets.zero,
                          child: Column(
                            children: [
                              AppListTile(
                                key: const Key('settings_item_rates_tile'),
                                leading: AppIconBadge(
                                  icon: AppIcons.category,
                                  backgroundColor: colors.amberContainer,
                                  foregroundColor: colors.amber,
                                ),
                                title: const Text(AppText.itemRatesScreenTitle),
                                subtitle: const Text(
                                  AppText.settingsItemRatesSubtitle,
                                ),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (rateCount != null) ...[
                                      AppBadge(
                                        child: Text(rateCount.toString()),
                                      ),
                                      const Gap(AppTokens.space6),
                                    ],
                                    const Icon(
                                      AppIcons.arrowForward,
                                      size: AppTokens.iconSizeSmall,
                                    ),
                                  ],
                                ),
                                onTap: () => openPush(
                                  context,
                                  AppRoute.settingsItemRates,
                                ),
                              ),
                              Divider(
                                height: AppTokens.elevation1,
                                thickness: AppTokens.elevation1,
                                color: colors.borderSubtle,
                              ),
                              AppListTile(
                                key: const Key('settings_audit_log_tile'),
                                leading: const AppIconBadge(
                                  icon: AppIcons.history,
                                ),
                                title: const Text(AppText.auditLogScreenTitle),
                                subtitle: const Text(
                                  AppText.settingsAuditLogSubtitle,
                                ),
                                trailing: const Icon(
                                  AppIcons.arrowForward,
                                  size: AppTokens.iconSizeSmall,
                                ),
                                onTap: () => openPush(
                                  context,
                                  AppRoute.settingsAuditLog,
                                ),
                              ),
                              Divider(
                                height: AppTokens.elevation1,
                                thickness: AppTokens.elevation1,
                                color: colors.borderSubtle,
                              ),
                              AppListTile(
                                key: const Key('settings_data_check_tile'),
                                leading: const AppIconBadge(
                                  icon: AppIcons.security,
                                ),
                                title: const Text(AppText.dataCheckRowTitle),
                                subtitle: const Text(
                                  AppText.settingsDataCheckSubtitle,
                                ),
                                trailing: const Icon(
                                  AppIcons.arrowForward,
                                  size: AppTokens.iconSizeSmall,
                                ),
                                onTap: () => openPush(
                                  context,
                                  AppRoute.settingsDataCheck,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Gap(AppTokens.space16),

                        // Business Info & Default Interest Rate (D82)
                        const AppSectionHeader(
                          title: AppText.settingsSectionBusiness,
                        ),
                        AppFormScope(
                          onSubmit: _saveBusinessInfo,
                          enablePopScope: false,
                          child: AppGlassCard(
                            padding: const EdgeInsets.all(AppTokens.space16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  children: [
                                    AppIconBadge(
                                      icon: AppIcons.lenders,
                                      backgroundColor: colors.amberContainer,
                                      foregroundColor: colors.amber,
                                    ),
                                    const Gap(AppTokens.space12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            AppText.settingsBusinessCardTitle,
                                            style: theme.textTheme.titleSmall,
                                          ),
                                          Text(
                                            AppText
                                                .settingsBusinessCardSubtitle,
                                            style: theme.textTheme.bodySmall
                                                ?.copyWith(
                                              color:
                                                  colorScheme.onSurfaceVariant,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const Gap(AppTokens.space16),
                                LayoutBuilder(
                                  builder: (context, constraints) {
                                    final nameField = AppFormField(
                                      label: AppText.settingsBusinessNameLabel,
                                      child: AppTextField(
                                        key: const Key(
                                          'settings_business_name_field',
                                        ),
                                        controller: _nameCtrl,
                                        onChanged: (_) {
                                          if (_syncingControllers) return;
                                          _businessDirty = true;
                                        },
                                      ),
                                    );
                                    final phoneField = AppFormField(
                                      label: AppText.settingsBusinessPhoneLabel,
                                      child: AppTextField(
                                        key: const Key(
                                          'settings_business_phone_field',
                                        ),
                                        controller: _phoneCtrl,
                                        keyboardType: TextInputType.phone,
                                        onChanged: (_) {
                                          if (_syncingControllers) return;
                                          _businessDirty = true;
                                        },
                                      ),
                                    );
                                    const pairWidth =
                                        LayoutBreakpoints.listPaneWidth +
                                            AppTokens.space48 +
                                            AppTokens.space48;
                                    if (constraints.maxWidth >= pairWidth) {
                                      return Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Expanded(child: nameField),
                                          const Gap(AppTokens.space12),
                                          Expanded(child: phoneField),
                                        ],
                                      );
                                    }
                                    return Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        nameField,
                                        const Gap(AppTokens.space12),
                                        phoneField,
                                      ],
                                    );
                                  },
                                ),
                                const Gap(AppTokens.space12),
                                AppFormField(
                                  label: AppText.pdfAddressLabel,
                                  child: AppTextField(
                                    key: const Key(
                                      'settings_business_address_field',
                                    ),
                                    controller: _addressCtrl,
                                    multiline: true,
                                    maxLines: 2,
                                    onChanged: (_) {
                                      if (_syncingControllers) return;
                                      _businessDirty = true;
                                    },
                                  ),
                                ),
                                const Gap(AppTokens.space12),
                                AppFormField(
                                  label: AppText.settingsDefaultRateLabel,
                                  helperText: AppText.settingsDefaultRateHelper,
                                  errorText: _rateErrorText,
                                  child: AppTextField(
                                    key: const Key(
                                      'settings_default_rate_field',
                                    ),
                                    controller: _rateCtrl,
                                    isLastField: true,
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                    trailing: Text(
                                      AppText.percentSymbol,
                                      style:
                                          theme.textTheme.labelMedium?.copyWith(
                                        color: colorScheme.onSurfaceVariant,
                                      ),
                                    ),
                                    onChanged: (v) {
                                      if (_syncingControllers) return;
                                      _businessDirty = true;
                                      if (_rateErrorText != null) {
                                        setState(() {
                                          _rateErrorText = _validateRate(v);
                                        });
                                      }
                                    },
                                  ),
                                ),
                                const Gap(AppTokens.space16),
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: AppButton(
                                    key: const Key(
                                      'settings_save_business_button',
                                    ),
                                    enabled: !_isBusy,
                                    onPressed: _saveBusinessInfo,
                                    leading: const Icon(
                                      AppIcons.check,
                                      size: AppTokens.iconSizeSmall,
                                    ),
                                    child: const Text(
                                      AppText.settingsSaveBusinessBtn,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const Gap(AppTokens.space16),

                        // Backup & Restore (D64, D78, D83, D87)
                        const AppSectionHeader(
                          title: AppText.settingsSectionBackup,
                        ),
                        AppGlassCard(
                          padding: const EdgeInsets.all(AppTokens.space16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  const AppIconBadge(icon: AppIcons.backup),
                                  const Gap(AppTokens.space12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          AppText.settingsBackupCardTitle,
                                          style: theme.textTheme.titleSmall,
                                        ),
                                        Text(
                                          AppText.crossDeviceTransferNote,
                                          style: theme.textTheme.bodySmall
                                              ?.copyWith(
                                            color: colorScheme.onSurfaceVariant,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const Gap(AppTokens.space12),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppTokens.space12,
                                  vertical: AppTokens.space4,
                                ),
                                decoration: BoxDecoration(
                                  color: colorScheme.surfaceContainerLow,
                                  borderRadius: BorderRadius.circular(
                                    AppTokens.radius12,
                                  ),
                                  border: Border.all(
                                    color: colorScheme.outlineVariant
                                        .withValues(alpha: 0.75),
                                  ),
                                ),
                                child: Column(
                                  children: [
                                    AppListTile(
                                      key: const Key(
                                        'settings_backup_folder_tile',
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        vertical: AppTokens.space8,
                                      ),
                                      leading: const Icon(
                                        AppIcons.folder,
                                        size: AppTokens.iconSizeSmall,
                                      ),
                                      title: const Text(
                                        AppText.backupFolderLabel,
                                      ),
                                      subtitle: Text(
                                        decodedFolder?.displayName ??
                                            AppText.noBackupFolderSet,
                                      ),
                                      trailing: showChooseFolderAgain
                                          ? AppButton.outline(
                                              key: const Key(
                                                'settings_choose_folder_button',
                                              ),
                                              size: AppButtonSize.sm,
                                              enabled: !_isBusy,
                                              onPressed: () =>
                                                  _chooseBackupFolder(
                                                decodedFolder != null,
                                                backupModeChosen:
                                                    settings.backupModeChosen,
                                              ),
                                              child: const Text(
                                                AppText.actionChooseFolderAgain,
                                              ),
                                            )
                                          : null,
                                    ),
                                    Divider(
                                      height: AppTokens.elevation1,
                                      thickness: AppTokens.elevation1,
                                      color: colors.borderSubtle,
                                    ),
                                    InkWell(
                                      key: const Key(
                                        'settings_auto_backup_switch',
                                      ),
                                      borderRadius: BorderRadius.circular(
                                        AppTokens.radius8,
                                      ),
                                      onTap: _isBusy
                                          ? null
                                          : () => ref
                                              .read(settingsActionsProvider)
                                              .setAutoBackupEnabled(
                                                !settings.autoBackupEnabled,
                                              ),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: AppTokens.space8,
                                        ),
                                        child: Row(
                                          children: [
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    AppText
                                                        .settingsAutoBackupTitle,
                                                    style: theme
                                                        .textTheme.labelLarge,
                                                  ),
                                                  Text(
                                                    AppText
                                                        .settingsAutoBackupSubtitle,
                                                    style: theme
                                                        .textTheme.bodySmall
                                                        ?.copyWith(
                                                      color: colorScheme
                                                          .onSurfaceVariant,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            const Gap(AppTokens.space8),
                                            AppSwitch(
                                              value: settings.autoBackupEnabled,
                                              enabled: !_isBusy,
                                              onChanged: _isBusy
                                                  ? null
                                                  : (val) => ref
                                                      .read(
                                                        settingsActionsProvider,
                                                      )
                                                      .setAutoBackupEnabled(
                                                        val,
                                                      ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    Divider(
                                      height: AppTokens.elevation1,
                                      thickness: AppTokens.elevation1,
                                      color: colors.borderSubtle,
                                    ),
                                    // D106 Backup mode (Simple / Secure)
                                    AppListTile(
                                      key: const Key('settings_backup_mode_tile'),
                                      padding: const EdgeInsets.symmetric(
                                        vertical: AppTokens.space8,
                                      ),
                                      leading: Icon(
                                        settings.backupEncryptionEnabled
                                            ? AppIcons.lock
                                            : AppIcons.backup,
                                        size: AppTokens.iconSizeSmall,
                                      ),
                                      title: const Text(
                                        AppText.backupModeRowTitle,
                                      ),
                                      subtitle: Text(
                                        settings.backupEncryptionEnabled
                                            ? AppText.backupModeSecureName
                                            : AppText.backupModeSimpleName,
                                      ),
                                      trailing: AppButton.outline(
                                        key: const Key(
                                          'settings_backup_mode_switch_btn',
                                        ),
                                        size: AppButtonSize.sm,
                                        enabled: !_isBusy,
                                        onPressed: () => _switchBackupMode(
                                          settings.backupEncryptionEnabled,
                                          decodedFolder,
                                        ),
                                        child: Text(
                                          settings.backupEncryptionEnabled
                                              ? AppText.actionSwitchToSimple
                                              : AppText.actionSwitchToSecure,
                                        ),
                                      ),
                                    ),
                                    if (settings.backupEncryptionEnabled) ...[
                                      Divider(
                                        height: AppTokens.elevation1,
                                        thickness: AppTokens.elevation1,
                                        color: colors.borderSubtle,
                                      ),
                                      AppListTile(
                                        key: const Key(
                                          'settings_backup_password_tile',
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          vertical: AppTokens.space8,
                                        ),
                                        leading: const Icon(
                                          AppIcons.lock,
                                          size: AppTokens.iconSizeSmall,
                                        ),
                                        title: const Text(
                                          AppText.backupPasswordManageTitle,
                                        ),
                                        trailing: const Icon(
                                          AppIcons.arrowForward,
                                          size: AppTokens.iconSizeSmall,
                                        ),
                                        onTap: _isBusy
                                            ? null
                                            : () => _openPasswordManager(
                                                  decodedFolder,
                                                ),
                                      ),
                                      Divider(
                                        height: AppTokens.elevation1,
                                        thickness: AppTokens.elevation1,
                                        color: colors.borderSubtle,
                                      ),
                                      AppListTile(
                                        key: const Key(
                                          'settings_rotate_recovery_code_tile',
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          vertical: AppTokens.space8,
                                        ),
                                        leading: const Icon(
                                          AppIcons.security,
                                          size: AppTokens.iconSizeSmall,
                                        ),
                                        title: const Text(
                                          AppText.backupNewRecoveryCodeTitle,
                                        ),
                                        trailing: const Icon(
                                          AppIcons.arrowForward,
                                          size: AppTokens.iconSizeSmall,
                                        ),
                                        onTap: _isBusy
                                            ? null
                                            : () => _openRotateRecoveryCode(
                                                  decodedFolder,
                                                ),
                                      ),
                                      Divider(
                                        height: AppTokens.elevation1,
                                        thickness: AppTokens.elevation1,
                                        color: colors.borderSubtle,
                                      ),
                                      AppListTile(
                                        key: const Key(
                                          'settings_reset_backup_key_tile',
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          vertical: AppTokens.space8,
                                        ),
                                        leading: const Icon(
                                          AppIcons.restore,
                                          size: AppTokens.iconSizeSmall,
                                        ),
                                        title: const Text(
                                          AppText.backupResetKeyTitle,
                                        ),
                                        trailing: const Icon(
                                          AppIcons.arrowForward,
                                          size: AppTokens.iconSizeSmall,
                                        ),
                                        onTap: _isBusy
                                            ? null
                                            : () => _openResetBackupKey(
                                                  decodedFolder,
                                                ),
                                      ),
                                    ],
                                    Divider(
                                      height: AppTokens.elevation1,
                                      thickness: AppTokens.elevation1,
                                      color: colors.borderSubtle,
                                    ),
                                    AppListTile(
                                      key: const Key(
                                        'settings_check_backup_photos_tile',
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        vertical: AppTokens.space8,
                                      ),
                                      leading: const Icon(
                                        AppIcons.photo,
                                        size: AppTokens.iconSizeSmall,
                                      ),
                                      title: const Text(
                                        AppText.backupCheckPhotosTitle,
                                      ),
                                      subtitle: const Text(
                                        AppText.settingsCheckPhotosSubtitle,
                                      ),
                                      trailing: const Icon(
                                        AppIcons.arrowForward,
                                        size: AppTokens.iconSizeSmall,
                                      ),
                                      onTap: _isBusy
                                          ? null
                                          : () => _checkBackupPhotos(
                                                decodedFolder,
                                              ),
                                    ),
                                    Divider(
                                      height: AppTokens.elevation1,
                                      thickness: AppTokens.elevation1,
                                      color: colors.borderSubtle,
                                    ),
                                    AppListTile(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: AppTokens.space8,
                                      ),
                                      leading: const Icon(
                                        AppIcons.backup,
                                        size: AppTokens.iconSizeSmall,
                                      ),
                                      title: const Text(
                                        AppText.settingsLastBackupTitle,
                                      ),
                                      subtitle: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            AppText.formatSettingsEpochLocal(
                                              settings.lastBackupAt,
                                            ),
                                          ),
                                          if (hasFolderError)
                                            Text(
                                              settings.lastBackupError!,
                                              key: const Key(
                                                'settings_last_backup_error',
                                              ),
                                              style: theme.textTheme.bodySmall
                                                  ?.copyWith(color: colors.red),
                                            ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const Gap(AppTokens.space12),
                              Wrap(
                                spacing: AppTokens.space8,
                                runSpacing: AppTokens.space8,
                                children: [
                                  AppButton(
                                    key: const Key(
                                      'settings_backup_now_button',
                                    ),
                                    size: AppButtonSize.sm,
                                    enabled: !_isBusy,
                                    onPressed: () => _runBackupNow(
                                      decodedFolder,
                                      backupModeChosen:
                                          settings.backupModeChosen,
                                    ),
                                    leading: const Icon(
                                      AppIcons.backup,
                                      size: AppTokens.iconSizeSmall,
                                    ),
                                    child: const Text(
                                      AppText.actionBackUpNow,
                                      softWrap: true,
                                      textAlign: TextAlign.center,
                                    ),
                                  ),
                                  AppButton.outline(
                                    key: const Key(
                                      'settings_export_data_only_button',
                                    ),
                                    size: AppButtonSize.sm,
                                    enabled: !_isBusy,
                                    onPressed: _exportDataOnlyJson,
                                    leading: const Icon(
                                      AppIcons.share,
                                      size: AppTokens.iconSizeSmall,
                                    ),
                                    child: const Text(
                                      AppText.actionExportDataOnly,
                                      softWrap: true,
                                      textAlign: TextAlign.center,
                                    ),
                                  ),
                                  AppButton.outline(
                                    key: const Key(
                                      'settings_restore_from_folder_button',
                                    ),
                                    size: AppButtonSize.sm,
                                    enabled: !_isBusy,
                                    onPressed: () =>
                                        _restoreFromFolder(decodedFolder),
                                    leading: const Icon(
                                      AppIcons.restore,
                                      size: AppTokens.iconSizeSmall,
                                    ),
                                    child: const Text(
                                      AppText.actionRestoreFromFolder,
                                      softWrap: true,
                                      textAlign: TextAlign.center,
                                    ),
                                  ),
                                  AppButton.outline(
                                    key: const Key(
                                      'settings_import_json_button',
                                    ),
                                    size: AppButtonSize.sm,
                                    enabled: !_isBusy,
                                    onPressed: _importJsonBackupFile,
                                    leading: const Icon(
                                      AppIcons.fileUpload,
                                      size: AppTokens.iconSizeSmall,
                                    ),
                                    child: const Text(
                                      AppText.actionImportBackupFile,
                                      softWrap: true,
                                      textAlign: TextAlign.center,
                                    ),
                                  ),
                                  AppButton.outline(
                                    key: const Key(
                                      'settings_undo_restore_button',
                                    ),
                                    size: AppButtonSize.sm,
                                    enabled: !_isBusy,
                                    onPressed: _undoLastRestore,
                                    leading: const Icon(
                                      AppIcons.history,
                                      size: AppTokens.iconSizeSmall,
                                    ),
                                    child: const Text(
                                      AppText.actionUndoLastRestore,
                                      softWrap: true,
                                      textAlign: TextAlign.center,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const Gap(AppTokens.space16),

                        // App Lock & Security (D91)
                        const AppSectionHeader(
                          title: AppText.settingsSectionSecurity,
                        ),
                        AppGlassCard(
                          key: const Key('settings_app_lock_card'),
                          padding: const EdgeInsets.all(AppTokens.space16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  const AppIconBadge(icon: AppIcons.security),
                                  const Gap(AppTokens.space12),
                                  Expanded(
                                    child: Text(
                                      AppText.settingsAppLockTitle,
                                      style: theme.textTheme.titleSmall,
                                    ),
                                  ),
                                  AppBadge(
                                    backgroundColor: lockState.enabled
                                        ? colors.greenContainer
                                        : colorScheme.surfaceContainer,
                                    foregroundColor: lockState.enabled
                                        ? colors.green
                                        : colorScheme.onSurfaceVariant,
                                    child: Text(
                                      lockState.enabled
                                          ? AppText.statusActive
                                          : AppText.settingsStatusOff,
                                    ),
                                  ),
                                ],
                              ),
                              const Gap(AppTokens.space8),
                              InkWell(
                                key: const Key('settings_app_lock_switch'),
                                borderRadius:
                                    BorderRadius.circular(AppTokens.radius8),
                                onTap: _isBusy
                                    ? null
                                    : () {
                                        if (!lockState.enabled) {
                                          _setOrChangePinDialog(
                                            requireCurrentPin: false,
                                          );
                                        } else {
                                          _disableAppLockWithPin();
                                        }
                                      },
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: AppTokens.space8,
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(
                                        AppIcons.lock,
                                        size: AppTokens.iconSizeSmall,
                                      ),
                                      const Gap(AppTokens.space12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              AppText
                                                  .settingsProtectWithPinTitle,
                                              style: theme.textTheme.labelLarge,
                                            ),
                                            Text(
                                              lockState.enabled
                                                  ? AppText
                                                      .formatAppLockActiveTimeout(
                                                      lockState.timeoutMinutes,
                                                    )
                                                  : AppText.settingsDisabled,
                                              style: theme.textTheme.bodySmall
                                                  ?.copyWith(
                                                color: colorScheme
                                                    .onSurfaceVariant,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const Gap(AppTokens.space8),
                                      AppSwitch(
                                        value: lockState.enabled,
                                        enabled: !_isBusy,
                                        onChanged: _isBusy
                                            ? null
                                            : (wantEnable) {
                                                if (wantEnable) {
                                                  _setOrChangePinDialog(
                                                    requireCurrentPin: false,
                                                  );
                                                } else {
                                                  _disableAppLockWithPin();
                                                }
                                              },
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              if (lockState.enabled) ...[
                                const Gap(AppTokens.space8),
                                Align(
                                  alignment: Alignment.centerLeft,
                                  child: AppButton.outline(
                                    key: const Key(
                                      'settings_change_pin_button',
                                    ),
                                    size: AppButtonSize.sm,
                                    enabled: !_isBusy,
                                    onPressed: () => _setOrChangePinDialog(
                                      requireCurrentPin: true,
                                    ),
                                    leading: const Icon(
                                      AppIcons.security,
                                      size: AppTokens.iconSizeSmall,
                                    ),
                                    child: const Text(
                                      AppText.settingsChangePin,
                                    ),
                                  ),
                                ),
                                const Gap(AppTokens.space12),
                                Text(
                                  AppText.settingsAutoLockTimeout,
                                  style: theme.textTheme.labelMedium,
                                ),
                                const Gap(AppTokens.space8),
                                AppTabs<int>(
                                  key: const Key(
                                    'settings_lock_timeout_control',
                                  ),
                                  value: selectedTimeout,
                                  onChanged: (minutes) {
                                    ref
                                        .read(appLockControllerProvider.notifier)
                                        .setTimeoutMinutes(minutes);
                                  },
                                  tabs: const [
                                    AppTab(
                                      value: 1,
                                      child: Text(AppText.settingsTimeout1Min),
                                    ),
                                    AppTab(
                                      value: 5,
                                      child: Text(AppText.settingsTimeout5Min),
                                    ),
                                    AppTab(
                                      value: 15,
                                      child: Text(AppText.settingsTimeout15Min),
                                    ),
                                  ],
                                ),
                                const Gap(AppTokens.space8),
                                Row(
                                  children: [
                                    const Icon(
                                      AppIcons.fingerprint,
                                      size: AppTokens.iconSizeSmall,
                                    ),
                                    const Gap(AppTokens.space8),
                                    Expanded(
                                      child: Text(
                                        lockState.biometricAvailable
                                            ? AppText.settingsBiometricReady
                                            : AppText.settingsBiometricMissing,
                                        style: theme.textTheme.bodySmall
                                            ?.copyWith(
                                          color: colorScheme.onSurfaceVariant,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                              if (isWindows) ...[
                                const Gap(AppTokens.space12),
                                Text(
                                  AppText.windowsDbKeyNote,
                                  key: const Key('settings_windows_db_key_note'),
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const Gap(AppTokens.space12),

                        // Notifications Privacy Detail
                        AppGlassCard(
                          key: const Key('settings_notifications_card'),
                          padding: const EdgeInsets.all(AppTokens.space16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  const AppIconBadge(
                                    icon: AppIcons.notifications,
                                  ),
                                  const Gap(AppTokens.space12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          AppText.settingsNotificationsTitle,
                                          style: theme.textTheme.titleSmall,
                                        ),
                                        Text(
                                          AppText.settingsNotificationsSubtitle,
                                          style: theme.textTheme.bodySmall
                                              ?.copyWith(
                                            color: colorScheme.onSurfaceVariant,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const Gap(AppTokens.space12),
                              _NotifRadioOption(
                                key: const Key('settings_notif_counts_only'),
                                selected: !settings.notificationDetail,
                                title: AppText.notificationDetailCountsOnly,
                                subtitle: AppText.settingsNotifCountsSubtitle,
                                onTap: () => ref
                                    .read(settingsActionsProvider)
                                    .setNotificationDetail(false),
                              ),
                              const Gap(AppTokens.space8),
                              _NotifRadioOption(
                                key: const Key('settings_notif_names_amounts'),
                                selected: settings.notificationDetail,
                                title: AppText.notificationDetailNamesAmounts,
                                subtitle: AppText.settingsNotifNamesSubtitle,
                                onTap: () => ref
                                    .read(settingsActionsProvider)
                                    .setNotificationDetail(true),
                              ),
                            ],
                          ),
                        ),
                        const Gap(AppTokens.space12),

                        // Open-source licences (Step 10, D71)
                        AppGlassCard(
                          padding: EdgeInsets.zero,
                          child: AppListTile(
                            key: const Key('settings_licences_tile'),
                            leading: const AppIconBadge(icon: AppIcons.ledger),
                            title: const Text(AppText.openSourceLicencesTitle),
                            subtitle: const Text(
                              AppText.settingsLicencesSubtitle,
                            ),
                            trailing: const Icon(
                              AppIcons.arrowForward,
                              size: AppTokens.iconSizeSmall,
                            ),
                            onTap: () => showLicensePage(
                              context: context,
                              applicationName: AppText.appName,
                            ),
                          ),
                        ),
                        const Gap(AppTokens.space16),

                        // Danger Zone
                        AppGlassCard(
                          tintColor: colors.redContainer.withValues(alpha: 0.35),
                          borderColor: colors.red.withValues(alpha: 0.4),
                          padding: const EdgeInsets.all(AppTokens.space16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  AppIconBadge(
                                    icon: AppIcons.warning,
                                    backgroundColor: colors.redContainer,
                                    foregroundColor: colors.red,
                                  ),
                                  const Gap(AppTokens.space12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          AppText.settingsDangerZoneTitle,
                                          style: theme.textTheme.titleSmall
                                              ?.copyWith(color: colors.red),
                                        ),
                                        Text(
                                          AppText.settingsDangerZoneSubtitle,
                                          style: theme.textTheme.bodySmall
                                              ?.copyWith(
                                            color: colorScheme.onSurfaceVariant,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const Gap(AppTokens.space12),
                              Wrap(
                                spacing: AppTokens.space8,
                                runSpacing: AppTokens.space8,
                                children: [
                                  AppButton.outline(
                                    key: const Key(
                                      'settings_clear_all_data_button',
                                    ),
                                    enabled: !_isBusy,
                                    onPressed: _clearAllData,
                                    foregroundColor: colors.red,
                                    leading: Icon(
                                      AppIcons.delete,
                                      size: AppTokens.iconSizeSmall,
                                      color: colors.red,
                                    ),
                                    child: const Text(AppText.clearAllDataTitle),
                                  ),
                                  AppButton.destructive(
                                    key: const Key('settings_reset_app_button'),
                                    enabled: !_isBusy,
                                    onPressed: _resetApp,
                                    leading: const Icon(
                                      AppIcons.warning,
                                      size: AppTokens.iconSizeSmall,
                                    ),
                                    child: const Text(AppText.resetAppTitle),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    );
                  },
                ),
            },
          ),
        ),
      ),
    );
  }
}

class _RadioDot extends StatelessWidget {
  final bool selected;

  const _RadioDot({required this.selected});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: AppTokens.iconSizeSmall,
      height: AppTokens.iconSizeSmall,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: selected
              ? theme.colorScheme.primary
              : theme.colorScheme.outline,
          width: AppTokens.elevation1,
        ),
      ),
      alignment: Alignment.center,
      child: selected
          ? Container(
              width: AppTokens.space10,
              height: AppTokens.space10,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: theme.colorScheme.primary,
              ),
            )
          : null,
    );
  }
}

class _NotifRadioOption extends StatelessWidget {
  final bool selected;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _NotifRadioOption({
    super.key,
    required this.selected,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: selected
            ? colors.primaryContainer.withValues(alpha: 0.45)
            : colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppTokens.radius12),
        border: Border.all(
          color: selected
              ? colors.secondary.withValues(alpha: 0.45)
              : colors.outlineVariant.withValues(alpha: 0.7),
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppTokens.radius12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppTokens.space12,
            vertical: AppTokens.space8,
          ),
          child: Row(
            children: [
              _RadioDot(selected: selected),
              const Gap(AppTokens.space12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: colors.onSurface,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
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

class _SetOrChangePinDialog extends ConsumerStatefulWidget {
  final bool requireCurrentPin;

  const _SetOrChangePinDialog({required this.requireCurrentPin});

  @override
  ConsumerState<_SetOrChangePinDialog> createState() =>
      _SetOrChangePinDialogState();
}

class _SetOrChangePinDialogState extends ConsumerState<_SetOrChangePinDialog> {
  final _currentCtrl = TextEditingController();
  final _pinCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  bool _busy = false;
  String? _errorMsg;

  @override
  void dispose() {
    _currentCtrl.dispose();
    _pinCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy) return;
    final newPin = _pinCtrl.text.trim();
    if (!PinHasher.isValidPinFormat(newPin)) {
      setState(() => _errorMsg = AppText.appLockPinLengthError);
      return;
    }
    if (newPin != _confirmCtrl.text.trim()) {
      setState(() => _errorMsg = AppText.settingsPinsDoNotMatch);
      return;
    }

    setState(() {
      _busy = true;
      _errorMsg = null;
    });
    try {
      final controller = ref.read(appLockControllerProvider.notifier);
      if (widget.requireCurrentPin) {
        final check =
            await controller.verifyCurrentPin(_currentCtrl.text.trim());
        if (!check.success) {
          if (mounted) {
            setState(() {
              _busy = false;
              _errorMsg = check.errorMessage ?? AppText.errorIncorrectPin;
            });
          }
          return;
        }
      }
      await controller.enableWithPin(pin: newPin);
      if (mounted) await closeAppModal<bool>(context, true);
    } on Object catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _errorMsg = e.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppFormScope(
      onSubmit: _save,
      onCancel: _busy ? null : () => closeAppModal<bool>(context, false),
      enablePopScope: false,
      child: AppDialog(
        title: Text(
          widget.requireCurrentPin
              ? AppText.settingsChangePin
              : AppText.settingsSetPinTitle,
        ),
        actions: [
          AppButton.ghost(
            enabled: !_busy,
            onPressed: () => closeAppModal<bool>(context, false),
            child: const Text(AppText.actionCancel),
          ),
          AppButton(
            key: const Key('set_pin_save_button'),
            enabled: !_busy,
            onPressed: _save,
            child: const Text(AppText.actionSave),
          ),
        ],
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.requireCurrentPin) ...[
                AppFormField(
                  label: AppText.settingsCurrentPinLabel,
                  child: AppTextField(
                    key: const Key('change_pin_current_field'),
                    controller: _currentCtrl,
                    enabled: !_busy,
                    obscureText: true,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(8),
                    ],
                  ),
                ),
                const Gap(AppTokens.space12),
              ],
              AppFormField(
                label: AppText.settingsNewPinLabel,
                child: AppTextField(
                  key: const Key('set_pin_field'),
                  controller: _pinCtrl,
                  enabled: !_busy,
                  obscureText: true,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(8),
                  ],
                ),
              ),
              const Gap(AppTokens.space12),
              AppFormField(
                label: AppText.settingsConfirmPinLabel,
                errorText: _errorMsg,
                child: AppTextField(
                  key: const Key('set_pin_confirm_field'),
                  controller: _confirmCtrl,
                  enabled: !_busy,
                  obscureText: true,
                  isLastField: true,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(8),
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

class _DisablePinDialog extends ConsumerStatefulWidget {
  const _DisablePinDialog();

  @override
  ConsumerState<_DisablePinDialog> createState() => _DisablePinDialogState();
}

class _DisablePinDialogState extends ConsumerState<_DisablePinDialog> {
  final _pinCtrl = TextEditingController();
  bool _busy = false;
  String? _errorMsg;

  @override
  void dispose() {
    _pinCtrl.dispose();
    super.dispose();
  }

  Future<void> _disable() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _errorMsg = null;
    });
    try {
      final res = await ref
          .read(appLockControllerProvider.notifier)
          .disableWithPin(_pinCtrl.text.trim());
      if (!mounted) return;
      if (res.success) {
        await closeAppModal<bool>(context, true);
      } else {
        setState(() {
          _busy = false;
          _errorMsg = res.errorMessage ?? AppText.errorIncorrectPin;
        });
      }
    } on Object catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _errorMsg = e.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final theme = Theme.of(context);
    return AppFormScope(
      onSubmit: _disable,
      onCancel: _busy ? null : () => closeAppModal<bool>(context, false),
      enablePopScope: false,
      child: AppDialog(
        title: const Text(AppText.settingsTurnOffLockTitle),
        actions: [
          AppButton.ghost(
            enabled: !_busy,
            onPressed: () => closeAppModal<bool>(context, false),
            child: const Text(AppText.actionCancel),
          ),
          AppButton.destructive(
            key: const Key('disable_pin_confirm_button'),
            enabled: !_busy,
            onPressed: _disable,
            child: const Text(AppText.settingsTurnOffBtn),
          ),
        ],
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(AppText.appLockEnterPinToTurnOff),
            const Gap(AppTokens.space12),
            AppFormField(
              label: AppText.settingsCurrentPinLabel,
              child: AppTextField(
                key: const Key('disable_pin_field'),
                controller: _pinCtrl,
                enabled: !_busy,
                autofocus: true,
                obscureText: true,
                isLastField: true,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(8),
                ],
              ),
            ),
            if (_errorMsg != null) ...[
              const Gap(AppTokens.space6),
              Text(
                _errorMsg!,
                key: const Key('disable_pin_error'),
                style: theme.textTheme.labelMedium?.copyWith(color: colors.red),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
