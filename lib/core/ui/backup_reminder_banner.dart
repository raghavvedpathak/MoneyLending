import 'package:flutter/material.dart';

import 'app_text.dart';
import 'app_ui.dart';

/// Pure presentational in-app warning banner when backups need attention (Step 10, D66).
///
/// Data is supplied by the owning screen's state/app wiring so `core/ui` never
/// imports `core/data` (Step 1 UI boundary).
class BackupReminderBanner extends StatelessWidget {
  const BackupReminderBanner({
    super.key,
    required this.shouldShow,
    required this.hasFolder,
    required this.hasError,
    this.backupModeChosen = true,
    this.lastBackupError,
    this.onOpenBackupSettings,
  });

  final bool shouldShow;
  final bool hasFolder;
  final bool hasError;
  final bool backupModeChosen;
  final String? lastBackupError;
  final VoidCallback? onOpenBackupSettings;

  @override
  Widget build(BuildContext context) {
    if (!shouldShow) {
      return const SizedBox.shrink();
    }

    final String message;
    if (!hasFolder) {
      message = AppText.backupReminderNoFolderMessage;
    } else if (!backupModeChosen) {
      message = AppText.backupReminderChooseMode;
    } else if (hasError) {
      message = AppText.formatBackupReminderFailed(lastBackupError ?? '');
    } else {
      message = AppText.bannerBackupReminder;
    }

    final theme = Theme.of(context);
    final semantic = context.appColors;
    final bgColor =
        hasError ? semantic.redContainer : semantic.amberContainer;
    final fgColor = hasError ? semantic.red : semantic.amber;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppTokens.space12),
      child: AppCard(
        key: const Key('backup_reminder_banner'),
        backgroundColor: bgColor,
        borderColor: fgColor.withValues(alpha: 0.45),
        padding: const EdgeInsets.all(AppTokens.space12),
        child: Row(
          children: [
            Icon(AppIcons.warning, color: fgColor, size: AppTokens.iconSizeSmall),
            const Gap(AppTokens.space12),
            Expanded(
              child: Text(
                message,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: theme.colorScheme.onSurface,
                ),
              ),
            ),
            if (onOpenBackupSettings != null) ...[
              const Gap(AppTokens.space8),
              AppButton.outline(
                key: const Key('backup_reminder_action_button'),
                size: AppButtonSize.sm,
                onPressed: onOpenBackupSettings,
                child: Text(
                  !hasFolder
                      ? AppText.actionSetUp
                      : (!backupModeChosen
                          ? AppText.backupReminderChooseMode
                          : AppText.actionBackUpNow),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
