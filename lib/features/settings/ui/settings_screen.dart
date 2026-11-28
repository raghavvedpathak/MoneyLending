import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart';

import '../../../core/data/backup/backup_coordinator.dart';
import '../../../core/data/backup/backup_restore_service.dart';
import '../../../core/data/providers/repository_providers.dart';
import '../../../core/domain/app_settings.dart';
import '../../../core/domain/caps.dart';
import '../../../core/domain/date_only.dart';
import '../../../core/domain/exceptions.dart';
import '../../../core/format/format.dart';
import '../../../core/navigation/app_route.dart';
import '../../../core/navigation/navigation_helpers.dart';
import '../../../core/platform/platform_providers.dart';
import '../../../core/security/app_lock_controller.dart';
import '../../../core/security/pin_hasher.dart';
import '../../../core/ui/app_text.dart';
import '../../../core/ui/app_ui.dart';
import '../../../core/ui/backup_reminder_banner.dart';
import 'danger_confirm_dialog.dart';
import 'restore_preview_dialog.dart';

/// Settings tab root screen (§Step 10: Business Info, Backup/Restore, App Lock,
/// Notifications Privacy, Clear All Data & Reset App, plus Item Market Rates & Audit Log).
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
        _phoneCtrl.text = settings.phone;
        _addressCtrl.text = settings.address;
        _rateCtrl.text = formatRate(settings.defaultInterestRate);
      } finally {
        _syncingControllers = false;
      }
    }
  }

  String _formatEpochLocal(int? epochMs) {
    if (epochMs == null) return 'Never';
    final dt = DateTime.fromMillisecondsSinceEpoch(epochMs).toLocal();
    final date = formatDate(DateOnly.fromDateTime(dt));
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '$date at $hh:$mm';
  }

  void _showSnack(String message, {bool isError = false}) {
    if (!mounted) return;
    showAppToast(context, message: message, isError: isError);
  }

  String? _validateRate(String raw) {
    final res = parseBasisPointsInput(
      raw,
      allowZero: true,
      maxBp: LedgerCaps.maxInterestRateBp,
    );
    switch (res.status) {
      case DecimalParseStatus.ok:
        return null;
      case DecimalParseStatus.tooManyDecimals:
        return AppText.errorUseAtMost2Decimals;
      case DecimalParseStatus.empty:
      case DecimalParseStatus.invalid:
      case DecimalParseStatus.notPositive:
      case DecimalParseStatus.exceedsMax:
        return AppText.errorInterestRateRange;
    }
  }

  Future<void> _saveBusinessInfo() async {
    final rateErr = _validateRate(_rateCtrl.text);
    if (rateErr != null) {
      setState(() => _rateErrorText = rateErr);
      return;
    }
    final parsedRate = parseBasisPointsInput(
      _rateCtrl.text,
      allowZero: true,
      maxBp: LedgerCaps.maxInterestRateBp,
    );
    if (parsedRate.bp == null) return;

    setState(() {
      _rateErrorText = null;
      _isBusy = true;
    });
    try {
      await ref.read(settingsRepositoryProvider).updateBusinessSettings(
            name: _nameCtrl.text.trim(),
            phone: _phoneCtrl.text.trim(),
            address: _addressCtrl.text.trim(),
            defaultInterestRate: parsedRate.bp!,
          );
      _businessDirty = false;
      _showSnack('Business info and default rate saved.');
    } catch (e) {
      _showSnack(e.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _chooseBackupFolder(AppSettings settings) async {
    if (_isBusy) return;
    final hasExisting =
        settings.backupFolder != null && settings.backupFolder!.trim().isNotEmpty;
    if (!hasExisting) {
      final ack = await showAppDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Choose Backup Folder'),
          content: const Text(AppText.backupFolderFirstTimeNotice),
          actions: [
            GhostButton(
              onPressed: () => closeAppModal<bool>(ctx, false),
              child: const Text(AppText.actionCancel),
            ),
            PrimaryButton(
              key: const Key('backup_folder_first_notice_continue'),
              onPressed: () => closeAppModal<bool>(ctx, true),
              child: const Text('Continue'),
            ),
          ],
        ),
      );
      if (ack != true || !mounted) return;
    }

    setState(() => _isBusy = true);
    try {
      final picked = await ref
          .read(backupCoordinatorProvider)
          .pickAndSaveBackupFolder();
      if (picked != null) {
        _showSnack('Backup folder set to ${picked.displayName}');
      }
    } on BackupFolderException catch (e) {
      _showSnack(e.message, isError: true);
    } catch (e) {
      _showSnack('Could not set backup folder: $e', isError: true);
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _runBackupNow() async {
    if (_isBusy) return;
    setState(() => _isBusy = true);
    try {
      final result =
          await ref.read(backupCoordinatorProvider).runFolderBackup();
      _showSnack(
        'Backup saved: ${result.fileName} (${result.copiedPhotos} new photo(s) copied)',
      );
    } on BackupFolderException catch (e) {
      _showSnack(e.message, isError: true);
    } catch (e) {
      _showSnack('Backup failed: $e', isError: true);
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _exportDataOnlyJson() async {
    if (_isBusy) return;
    final proceed = await showAppDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(AppText.actionExportDataOnly),
        content: const Text(AppText.backupUnencryptedJsonNotice),
        actions: [
          GhostButton(
            onPressed: () => closeAppModal<bool>(ctx, false),
            child: const Text(AppText.actionCancel),
          ),
          PrimaryButton(
            key: const Key('export_data_only_confirm'),
            onPressed: () => closeAppModal<bool>(ctx, true),
            child: const Text('Export'),
          ),
        ],
      ),
    );
    if (proceed != true || !mounted) return;

    setState(() => _isBusy = true);
    try {
      final isWindows = defaultTargetPlatform == TargetPlatform.windows;
      final savedPath = await ref
          .read(backupCoordinatorProvider)
          .exportDataOnlyJson(isWindowsPlatform: isWindows);
      if (!mounted) return;
      if (isWindows && savedPath != null) {
        _showSnack('Data-only backup saved to $savedPath');
      } else if (!isWindows) {
        _showSnack('Data-only JSON ready to share.');
      }
    } catch (e) {
      _showSnack('Export failed: $e', isError: true);
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _restoreFromFolder(AppSettings settings) async {
    if (_isBusy) return;
    final folder = decodeBackupFolderRef(settings.backupFolder);
    if (folder == null) {
      _showSnack(AppText.noBackupFolderSet, isError: true);
      return;
    }

    setState(() => _isBusy = true);
    List<BackupFileListItem> files;
    try {
      files = await ref.read(backupRestoreServiceProvider).listBackupFiles(folder);
    } catch (e) {
      if (mounted) setState(() => _isBusy = false);
      _showSnack('Failed to list backups: $e', isError: true);
      return;
    }
    if (mounted) setState(() => _isBusy = false);
    if (!mounted) return;

    if (files.isEmpty) {
      _showSnack('No backup files found in ${folder.displayName}.');
      return;
    }

    var selectedName = files.first.fileName;
    final chosen = await showAppDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) {
          final theme = Theme.of(dialogCtx);
          return AlertDialog(
            title: const Text(AppText.actionRestoreFromFolder),
            content: SizedBox(
              width: 420,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 320),
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: files.length,
                  itemBuilder: (_, idx) {
                    final item = files[idx];
                    final isSelected = item.fileName == selectedName;
                    return Clickable(
                      mouseCursor: const WidgetStatePropertyAll(
                        SystemMouseCursors.click,
                      ),
                      onPressed: () =>
                          setDialogState(() => selectedName = item.fileName),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: AppTokens.space6,
                        ),
                        child: Row(
                          children: [
                            Radio(value: isSelected),
                            const Gap(AppTokens.space12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    item.fileName,
                                    style: theme.typography.small.copyWith(
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  Text(
                                    '${item.sizeBytes} bytes',
                                    style: theme.typography.xSmall.copyWith(
                                      color: theme.colorScheme.mutedForeground,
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
            actions: [
              GhostButton(
                onPressed: () => closeAppModal<String?>(dialogCtx),
                child: const Text(AppText.actionCancel),
              ),
              PrimaryButton(
                key: const Key('folder_restore_next_button'),
                onPressed: () => closeAppModal<String>(dialogCtx, selectedName),
                child: const Text('Preview restore'),
              ),
            ],
          );
        },
      ),
    );

    if (chosen == null || !mounted) return;

    setState(() => _isBusy = true);
    try {
      final bytes = await ref
          .read(fileExchangeServiceProvider)
          .readBytes(folder, '', chosen);
      final jsonText = utf8.decode(bytes);
      final restoreSvc = ref.read(backupRestoreServiceProvider);
      final prepared = await restoreSvc.preparePreviewFromJson(
        jsonText,
        sourceLabel: chosen,
      );
      if (!mounted) return;
      setState(() => _isBusy = false);

      final confirmed = await showRestorePreviewDialog(context, prepared.preview);
      if (!confirmed || !mounted) return;

      setState(() => _isBusy = true);
      final outcome = await ref.read(backupCoordinatorProvider).runExclusive(
            () => restoreSvc.executeRestore(
              validated: prepared.validated,
              folder: folder,
            ),
          );
      _businessDirty = false;
      _showRestoreOutcome(outcome);
    } on BackupVersionUnsupportedException catch (e) {
      await _showErrorDialog('Unsupported Backup Version', e.message);
    } on BackupValidationException catch (e) {
      await _showErrorDialog('Invalid Backup File', e.message);
    } catch (e) {
      _showSnack('Restore failed: $e', isError: true);
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _importJsonBackupFile() async {
    if (_isBusy) return;
    setState(() => _isBusy = true);
    try {
      final jsonText =
          await ref.read(fileExchangeServiceProvider).pickJsonFileContent();
      if (jsonText == null || !mounted) {
        if (mounted) setState(() => _isBusy = false);
        return;
      }

      final restoreSvc = ref.read(backupRestoreServiceProvider);
      final prepared = await restoreSvc.preparePreviewFromJson(
        jsonText,
        sourceLabel: 'Imported JSON file',
      );
      if (!mounted) return;
      setState(() => _isBusy = false);

      final confirmed = await showRestorePreviewDialog(context, prepared.preview);
      if (!confirmed || !mounted) return;

      setState(() => _isBusy = true);
      final outcome = await ref.read(backupCoordinatorProvider).runExclusive(
            () => restoreSvc.executeRestore(validated: prepared.validated),
          );
      _businessDirty = false;
      _showRestoreOutcome(outcome);
    } on BackupVersionUnsupportedException catch (e) {
      await _showErrorDialog('Unsupported Backup Version', e.message);
    } on BackupValidationException catch (e) {
      await _showErrorDialog('Invalid Backup File', e.message);
    } catch (e) {
      _showSnack('Import failed: $e', isError: true);
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _undoLastRestore() async {
    if (_isBusy) return;
    final restoreSvc = ref.read(backupRestoreServiceProvider);
    final copies = await restoreSvc.listSafetyCopies();
    if (!mounted) return;
    if (copies.isEmpty) {
      _showSnack('No safety copy found to undo.');
      return;
    }

    var selectedSafety = copies.first.fileName;
    final chosen = await showAppDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) {
          final theme = Theme.of(dialogCtx);
          return AlertDialog(
            title: const Text(AppText.actionUndoLastRestore),
            content: SizedBox(
              width: 420,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Choose a pre-restore safety snapshot to restore:',
                  ),
                  const Gap(AppTokens.space8),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 260),
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: copies.length,
                      itemBuilder: (_, idx) {
                        final copy = copies[idx];
                        final isLatest = idx == 0;
                        final isSelected = copy.fileName == selectedSafety;
                        return Clickable(
                          mouseCursor: const WidgetStatePropertyAll(
                            SystemMouseCursors.click,
                          ),
                          onPressed: () => setDialogState(
                            () => selectedSafety = copy.fileName,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: AppTokens.space6,
                            ),
                            child: Row(
                              children: [
                                Radio(value: isSelected),
                                const Gap(AppTokens.space12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        copy.fileName,
                                        style: theme.typography.small.copyWith(
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                      Text(
                                        isLatest
                                            ? 'Newest snapshot (restores data + previous photos)'
                                            : 'Older snapshot (restores data only)',
                                        style: theme.typography.xSmall.copyWith(
                                          color:
                                              theme.colorScheme.mutedForeground,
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
            actions: [
              GhostButton(
                onPressed: () => closeAppModal<String?>(dialogCtx),
                child: const Text(AppText.actionCancel),
              ),
              PrimaryButton(
                key: const Key('undo_restore_confirm_button'),
                onPressed: () =>
                    closeAppModal<String>(dialogCtx, selectedSafety),
                child: const Text(AppText.actionRestore),
              ),
            ],
          );
        },
      ),
    );
    if (chosen == null || !mounted) return;

    setState(() => _isBusy = true);
    try {
      final outcome = await ref.read(backupCoordinatorProvider).runExclusive(
            () => restoreSvc.undoRestoreFromSafety(chosen),
          );
      _businessDirty = false;
      _showRestoreOutcome(outcome);
    } catch (e) {
      _showSnack('Undo restore failed: $e', isError: true);
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  void _showRestoreOutcome(RestoreOutcome outcome) {
    final extra = outcome.missingPhotos > 0
        ? ' (${outcome.missingPhotos} photo(s) unavailable)'
        : '';
    _showSnack(
      'Restored ${outcome.restoredBorrowers} borrower(s), ${outcome.restoredLenders} lender(s), ${outcome.restoredRecords} record(s)$extra.',
    );
  }

  Future<void> _showErrorDialog(String title, String message) async {
    if (!mounted) return;
    await showAppDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          PrimaryButton(
            onPressed: () => closeAppModal<void>(ctx),
            child: const Text('OK'),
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
      _showSnack(requireCurrentPin ? 'PIN updated.' : 'App lock enabled.');
    }
  }

  Future<void> _disableAppLockWithPin() async {
    final disabled = await showAppDialog<bool>(
      context: context,
      builder: (_) => const _DisablePinDialog(),
    );
    if (disabled == true) {
      _showSnack('App lock turned off.');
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
      await ref.read(backupCoordinatorProvider).runExclusive(
            () => ref.read(settingsRepositoryProvider).clearAllData(),
          );
      _showSnack('All ledger data and photos deleted.');
    } catch (e) {
      _showSnack('Clear all data failed: $e', isError: true);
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
      await ref.read(backupCoordinatorProvider).runExclusive(
            () => ref.read(settingsRepositoryProvider).resetApp(),
          );
      await ref.read(appLockControllerProvider.notifier).initializeOnStartup();
      _businessDirty = false;
      _showSnack('App reset to first run.');
    } catch (e) {
      _showSnack('Reset app failed: $e', isError: true);
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final settingsAsync = ref.watch(appSettingsProvider);
    final lockState = ref.watch(appLockControllerProvider);
    final theme = Theme.of(context);

    return Scaffold(
      headers: [
        const AppBar(
          title: Text(AppText.tabSettings),
        ),
        Divider(height: 1, thickness: 1, color: theme.colorScheme.border),
      ],
      child: SafeArea(
        top: false,
        bottom: false,
        child: ContentFrame(
          child: settingsAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (err, _) => Center(child: Text(err.toString())),
            data: (settings) {
              _syncControllersFromSettings(settings);
              final decodedFolder = decodeBackupFolderRef(settings.backupFolder);
              final timeoutChoices = const [1, 5, 15];
              final selectedTimeoutIdx = timeoutChoices.contains(
                lockState.timeoutMinutes,
              )
                  ? timeoutChoices.indexOf(lockState.timeoutMinutes)
                  : 1;

              return ListView(
                padding: EdgeInsets.fromLTRB(
                  AppTokens.space16,
                  AppTokens.space12,
                  AppTokens.space16,
                  MediaQuery.paddingOf(context).bottom + AppTokens.space24,
                ),
                children: [
                  BackupReminderBanner(
                    onOpenBackupSettings: decodedFolder != null
                        ? _runBackupNow
                        : () => _chooseBackupFolder(settings),
                  ),

                  // Business Info & Default Interest Rate
                  const AppSectionHeader(
                    title: 'Business & Interest Defaults',
                  ),
                  Card(
                    filled: true,
                    fillColor: theme.colorScheme.card,
                    borderColor: theme.colorScheme.border,
                    padding: const EdgeInsets.all(AppTokens.space16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            const AppIconBadge(icon: AppIcons.lenders),
                            const Gap(AppTokens.space12),
                            Expanded(
                              child: Text(
                                'Business Info & Default Rate',
                                style: theme.typography.base.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const Gap(AppTokens.space12),
                        AppFormField(
                          label: 'Business / Lender Name',
                          child: TextField(
                            key: const Key('settings_business_name_field'),
                            controller: _nameCtrl,
                            onChanged: (_) {
                              if (_syncingControllers) return;
                              _businessDirty = true;
                            },
                          ),
                        ),
                        const Gap(AppTokens.space12),
                        AppFormField(
                          label: 'Phone Number',
                          child: TextField(
                            key: const Key('settings_business_phone_field'),
                            controller: _phoneCtrl,
                            keyboardType: TextInputType.phone,
                            onChanged: (_) {
                              if (_syncingControllers) return;
                              _businessDirty = true;
                            },
                          ),
                        ),
                        const Gap(AppTokens.space12),
                        AppFormField(
                          label: 'Address',
                          child: TextField(
                            key: const Key('settings_business_address_field'),
                            controller: _addressCtrl,
                            maxLines: 2,
                            onChanged: (_) {
                              if (_syncingControllers) return;
                              _businessDirty = true;
                            },
                          ),
                        ),
                        const Gap(AppTokens.space12),
                        AppFormField(
                          label: 'Default monthly interest rate (%)',
                          helperText:
                              '0 to 100% per month (max 2 decimals). Pre-fills new records.',
                          errorText: _rateErrorText,
                          child: TextField(
                            key: const Key('settings_default_rate_field'),
                            controller: _rateCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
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
                          child: PrimaryButton(
                            key: const Key('settings_save_business_button'),
                            onPressed: _isBusy ? null : _saveBusinessInfo,
                            child: const Text('Save business info'),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Gap(AppTokens.space16),

                  // Existing Item Market Rates + Audit Log
                  const AppSectionHeader(
                    title: 'Rates & History',
                  ),
                  Card(
                    filled: true,
                    fillColor: theme.colorScheme.card,
                    borderColor: theme.colorScheme.border,
                    padding: EdgeInsets.zero,
                    child: Column(
                      children: [
                        AppListTile(
                          key: const Key('settings_item_rates_tile'),
                          leading: const AppIconBadge(
                            icon: AppIcons.category,
                            backgroundColor: AppTokens.accentGoldLight,
                            foregroundColor: AppTokens.accentGold,
                          ),
                          title: const Text('Item Market Rates'),
                          subtitle: const Text(
                            'Manage categories, live rates per gram, and effective dates',
                          ),
                          trailing:
                              const Icon(AppIcons.arrowForward, size: 18),
                          onTap: () =>
                              openPush(context, AppRoute.settingsItemRates),
                        ),
                        Divider(
                          height: 1,
                          thickness: 1,
                          color: theme.colorScheme.border,
                        ),
                        AppListTile(
                          key: const Key('settings_audit_log_tile'),
                          leading: const AppIconBadge(icon: AppIcons.history),
                          title: const Text('Audit Log'),
                          subtitle: const Text(
                            'View record, party, and restore history',
                          ),
                          trailing:
                              const Icon(AppIcons.arrowForward, size: 18),
                          onTap: () =>
                              openPush(context, AppRoute.settingsAuditLog),
                        ),
                      ],
                    ),
                  ),
                  const Gap(AppTokens.space16),

                  // Backup & Restore
                  const AppSectionHeader(
                    title: 'Backup & Data Portability',
                  ),
                  Card(
                    filled: true,
                    fillColor: theme.colorScheme.card,
                    borderColor: theme.colorScheme.border,
                    padding: const EdgeInsets.all(AppTokens.space16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            const AppIconBadge(icon: AppIcons.backup),
                            const Gap(AppTokens.space12),
                            Expanded(
                              child: Text(
                                'Backup & Restore',
                                style: theme.typography.base.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const Gap(AppTokens.space8),
                        Text(
                          AppText.crossDeviceTransferNote,
                          style: theme.typography.xSmall.copyWith(
                            color: theme.colorScheme.mutedForeground,
                          ),
                        ),
                        const Gap(AppTokens.space12),
                        AppListTile(
                          key: const Key('settings_backup_folder_tile'),
                          padding: const EdgeInsets.symmetric(
                            vertical: AppTokens.space8,
                          ),
                          leading: const Icon(AppIcons.folder, size: 18),
                          title: const Text('Backup folder'),
                          subtitle: Text(
                            decodedFolder?.displayName ??
                                AppText.noBackupFolderSet,
                          ),
                          trailing: OutlineButton(
                            key: const Key('settings_choose_folder_button'),
                            size: ButtonSize.small,
                            onPressed: _isBusy
                                ? null
                                : () => _chooseBackupFolder(settings),
                            child: const Text('Choose'),
                          ),
                        ),
                        Clickable(
                          key: const Key('settings_auto_backup_switch'),
                          enabled: !_isBusy,
                          mouseCursor: const WidgetStatePropertyAll(
                            SystemMouseCursors.click,
                          ),
                          onPressed: _isBusy
                              ? null
                              : () async {
                                  await ref
                                      .read(settingsRepositoryProvider)
                                      .updateDeviceLocalSettings(
                                        autoBackupEnabled:
                                            !settings.autoBackupEnabled,
                                      );
                                },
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
                                        'Automatic backups',
                                        style: theme.typography.base.copyWith(
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                      Text(
                                        'Automatically save to your backup folder on launch and when leaving the app',
                                        style: theme.typography.xSmall.copyWith(
                                          color:
                                              theme.colorScheme.mutedForeground,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const Gap(AppTokens.space8),
                                Switch(
                                  value: settings.autoBackupEnabled,
                                  enabled: !_isBusy,
                                  onChanged: _isBusy
                                      ? null
                                      : (val) async {
                                          await ref
                                              .read(settingsRepositoryProvider)
                                              .updateDeviceLocalSettings(
                                                autoBackupEnabled: val,
                                              );
                                        },
                                ),
                              ],
                            ),
                          ),
                        ),
                        AppListTile(
                          padding: const EdgeInsets.symmetric(
                            vertical: AppTokens.space8,
                          ),
                          leading: const Icon(AppIcons.backup, size: 18),
                          title: const Text('Last backup'),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(_formatEpochLocal(settings.lastBackupAt)),
                              if (settings.lastBackupError != null &&
                                  settings.lastBackupError!.trim().isNotEmpty)
                                Text(
                                  settings.lastBackupError!,
                                  key: const Key('settings_last_backup_error'),
                                  style: const TextStyle(
                                    color: AppTokens.semanticRed,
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
                            PrimaryButton(
                              key: const Key('settings_backup_now_button'),
                              size: ButtonSize.small,
                              onPressed: _isBusy ? null : _runBackupNow,
                              leading: const Icon(AppIcons.backup, size: 16),
                              child: const Text(AppText.actionBackUpNow),
                            ),
                            OutlineButton(
                              key: const Key('settings_export_data_only_button'),
                              size: ButtonSize.small,
                              onPressed: _isBusy ? null : _exportDataOnlyJson,
                              leading: const Icon(AppIcons.share, size: 16),
                              child: const Text(AppText.actionExportDataOnly),
                            ),
                            OutlineButton(
                              key: const Key(
                                'settings_restore_from_folder_button',
                              ),
                              size: ButtonSize.small,
                              onPressed: _isBusy
                                  ? null
                                  : () => _restoreFromFolder(settings),
                              leading: const Icon(AppIcons.restore, size: 16),
                              child: const Text(
                                AppText.actionRestoreFromFolder,
                              ),
                            ),
                            OutlineButton(
                              key: const Key('settings_import_json_button'),
                              size: ButtonSize.small,
                              onPressed:
                                  _isBusy ? null : _importJsonBackupFile,
                              leading: const Icon(AppIcons.fileUpload, size: 16),
                              child: const Text(
                                AppText.actionImportBackupFile,
                              ),
                            ),
                            OutlineButton(
                              key: const Key('settings_undo_restore_button'),
                              size: ButtonSize.small,
                              onPressed: _isBusy ? null : _undoLastRestore,
                              leading: const Icon(AppIcons.history, size: 16),
                              child: const Text(
                                AppText.actionUndoLastRestore,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const Gap(AppTokens.space12),

                  // App Lock & Security
                  const AppSectionHeader(
                    title: 'Security & Privacy',
                  ),
                  Card(
                    key: const Key('settings_app_lock_card'),
                    filled: true,
                    fillColor: theme.colorScheme.card,
                    borderColor: theme.colorScheme.border,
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
                                'App Lock',
                                style: theme.typography.base.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const Gap(AppTokens.space8),
                        Clickable(
                          key: const Key('settings_app_lock_switch'),
                          enabled: !_isBusy,
                          mouseCursor: const WidgetStatePropertyAll(
                            SystemMouseCursors.click,
                          ),
                          onPressed: _isBusy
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
                                const Icon(AppIcons.lock, size: 18),
                                const Gap(AppTokens.space12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Protect app with PIN',
                                        style: theme.typography.base.copyWith(
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                      Text(
                                        lockState.enabled
                                            ? 'Active (${lockState.timeoutMinutes} min timeout)'
                                            : 'Disabled',
                                        style: theme.typography.xSmall.copyWith(
                                          color:
                                              theme.colorScheme.mutedForeground,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const Gap(AppTokens.space8),
                                Switch(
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
                            child: OutlineButton(
                              key: const Key('settings_change_pin_button'),
                              size: ButtonSize.small,
                              onPressed: _isBusy
                                  ? null
                                  : () => _setOrChangePinDialog(
                                        requireCurrentPin: true,
                                      ),
                              leading: const Icon(AppIcons.security, size: 16),
                              child: const Text('Change PIN'),
                            ),
                          ),
                          const Gap(AppTokens.space12),
                          Text(
                            'Auto-lock timeout',
                            style: theme.typography.small.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const Gap(AppTokens.space8),
                          Tabs(
                            key: const Key('settings_lock_timeout_control'),
                            index: selectedTimeoutIdx,
                            expand: true,
                            onChanged: (idx) {
                              ref
                                  .read(appLockControllerProvider.notifier)
                                  .setTimeoutMinutes(timeoutChoices[idx]);
                            },
                            children: const [
                              TabItem(child: Text('1 min')),
                              TabItem(child: Text('5 min')),
                              TabItem(child: Text('15 min')),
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
                                      ? 'Biometrics / Windows Hello ready on unlock screen'
                                      : 'Biometrics / Windows Hello not configured on this device (PIN required)',
                                  style: theme.typography.xSmall.copyWith(
                                    color: theme.colorScheme.mutedForeground,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  const Gap(AppTokens.space12),

                  // Notifications Privacy Detail
                  Card(
                    key: const Key('settings_notifications_card'),
                    filled: true,
                    fillColor: theme.colorScheme.card,
                    borderColor: theme.colorScheme.border,
                    padding: const EdgeInsets.all(AppTokens.space16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            const AppIconBadge(icon: AppIcons.notifications),
                            const Gap(AppTokens.space12),
                            Text(
                              'Notifications',
                              style: theme.typography.base.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                        const Gap(AppTokens.space8),
                        _NotifRadioOption(
                          key: const Key('settings_notif_counts_only'),
                          selected: !settings.notificationDetail,
                          title: AppText.notificationDetailCountsOnly,
                          subtitle:
                              'Hide borrower names and rupee amounts from reminders',
                          onTap: () => ref
                              .read(settingsRepositoryProvider)
                              .updateDeviceLocalSettings(
                                notificationDetail: false,
                              ),
                        ),
                        const Gap(AppTokens.space6),
                        _NotifRadioOption(
                          key: const Key('settings_notif_names_amounts'),
                          selected: settings.notificationDetail,
                          title: AppText.notificationDetailNamesAmounts,
                          subtitle:
                              'Include borrower names and amounts in notifications',
                          onTap: () => ref
                              .read(settingsRepositoryProvider)
                              .updateDeviceLocalSettings(
                                notificationDetail: true,
                              ),
                        ),
                      ],
                    ),
                  ),
                  const Gap(AppTokens.space12),

                  // Danger Zone
                  Card(
                    filled: true,
                    fillColor: theme.colorScheme.card,
                    borderColor: AppTokens.semanticRed.withValues(alpha: 0.35),
                    padding: const EdgeInsets.all(AppTokens.space16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Danger Zone',
                          style: theme.typography.base.copyWith(
                            fontWeight: FontWeight.w700,
                            color: AppTokens.semanticRed,
                          ),
                        ),
                        const Gap(AppTokens.space12),
                        Wrap(
                          spacing: AppTokens.space8,
                          runSpacing: AppTokens.space8,
                          children: [
                            OutlineButton(
                              key: const Key('settings_clear_all_data_button'),
                              onPressed: _isBusy ? null : _clearAllData,
                              leading: const Icon(
                                AppIcons.delete,
                                size: 16,
                                color: AppTokens.semanticRed,
                              ),
                              child: const Text(
                                AppText.clearAllDataTitle,
                                style: TextStyle(color: AppTokens.semanticRed),
                              ),
                            ),
                            DestructiveButton(
                              key: const Key('settings_reset_app_button'),
                              onPressed: _isBusy ? null : _resetApp,
                              leading: const Icon(AppIcons.warning, size: 16),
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
        ),
      ),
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
    return Clickable(
      mouseCursor: const WidgetStatePropertyAll(SystemMouseCursors.click),
      onPressed: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppTokens.space6),
        child: Row(
          children: [
            Radio(value: selected),
            const Gap(AppTokens.space12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    style: theme.typography.small.copyWith(
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: theme.typography.xSmall.copyWith(
                      color: theme.colorScheme.mutedForeground,
                    ),
                  ),
                ],
              ),
            ),
          ],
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
  String? _errorMsg;

  @override
  void dispose() {
    _currentCtrl.dispose();
    _pinCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.requireCurrentPin ? 'Change PIN' : 'Set App Lock PIN'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.requireCurrentPin) ...[
              AppFormField(
                label: 'Current PIN',
                child: TextField(
                  key: const Key('change_pin_current_field'),
                  controller: _currentCtrl,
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
              label: 'New PIN (4–8 digits)',
              child: TextField(
                key: const Key('set_pin_field'),
                controller: _pinCtrl,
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
              label: 'Confirm PIN',
              errorText: _errorMsg,
              child: TextField(
                key: const Key('set_pin_confirm_field'),
                controller: _confirmCtrl,
                obscureText: true,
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
      actions: [
        GhostButton(
          onPressed: () => closeAppModal<bool>(context, false),
          child: const Text(AppText.actionCancel),
        ),
        PrimaryButton(
          key: const Key('set_pin_save_button'),
          onPressed: () async {
            final newPin = _pinCtrl.text.trim();
            if (!PinHasher.isValidPinFormat(newPin)) {
              setState(() => _errorMsg = AppText.appLockPinLengthError);
              return;
            }
            if (newPin != _confirmCtrl.text.trim()) {
              setState(() => _errorMsg = 'PINs do not match.');
              return;
            }
            final controller = ref.read(appLockControllerProvider.notifier);
            if (widget.requireCurrentPin) {
              final check =
                  await controller.verifyAndUnlock(_currentCtrl.text.trim());
              if (!check.success) {
                setState(
                  () => _errorMsg = check.errorMessage ?? 'Incorrect PIN.',
                );
                return;
              }
            }
            await controller.enableWithPin(pin: newPin);
            if (context.mounted) await closeAppModal<bool>(context, true);
          },
          child: const Text(AppText.actionSave),
        ),
      ],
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
  String? _errorMsg;

  @override
  void dispose() {
    _pinCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Turn off App Lock'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(AppText.appLockEnterPinToTurnOff),
          const Gap(AppTokens.space12),
          AppFormField(
            label: 'Current PIN',
            child: TextField(
              key: const Key('disable_pin_field'),
              controller: _pinCtrl,
              autofocus: true,
              obscureText: true,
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
              style: Theme.of(context).typography.xSmall.copyWith(
                    color: AppTokens.semanticRed,
                    fontWeight: FontWeight.w500,
                  ),
            ),
          ],
        ],
      ),
      actions: [
        GhostButton(
          onPressed: () => closeAppModal<bool>(context, false),
          child: const Text(AppText.actionCancel),
        ),
        DestructiveButton(
          key: const Key('disable_pin_confirm_button'),
          onPressed: () async {
            final res = await ref
                .read(appLockControllerProvider.notifier)
                .disableWithPin(_pinCtrl.text.trim());
            if (res.success) {
              if (context.mounted) await closeAppModal<bool>(context, true);
            } else {
              setState(
                () => _errorMsg = res.errorMessage ?? 'Incorrect PIN.',
              );
            }
          },
          child: const Text('Turn off'),
        ),
      ],
    );
  }
}
