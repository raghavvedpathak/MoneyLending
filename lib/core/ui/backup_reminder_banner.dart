import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/providers/repository_providers.dart';
import 'app_ui.dart';

/// Shows an in-app warning banner when backups need attention (§Step 10, D39, D66):
/// - no backup folder configured
/// - last automatic or manual backup failed (`lastBackupError`)
/// - non-empty DB with unbacked-up edits (`dataRevision > backedUpRevision`)
///   for > 3 days or never backed up
class BackupReminderBanner extends ConsumerWidget {
  final VoidCallback? onOpenBackupSettings;

  const BackupReminderBanner({
    super.key,
    this.onOpenBackupSettings,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(backupReminderStatusProvider);
    if (!status.shouldShow) {
      return const SizedBox.shrink();
    }

    final hasFolder = status.hasFolder;
    final hasError = status.hasError;

    final String message;
    if (!hasFolder) {
      message =
          '${AppText.noBackupFolderSet}. Choose a backup folder in Settings to keep your ledger and photos safe.';
    } else if (hasError) {
      message = 'Last backup failed: ${status.lastBackupError}';
    } else {
      message = AppText.bannerBackupReminder;
    }

    final theme = Theme.of(context);
    final semantic = context.appColors;
    final isError = hasError;
    final bgColor =
        isError ? semantic.redContainer : semantic.amberContainer;
    final fgColor = isError ? semantic.red : semantic.amber;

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
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurface,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            if (onOpenBackupSettings != null) ...[
              const Gap(AppTokens.space8),
              AppButton.outline(
                key: const Key('backup_reminder_action_button'),
                size: AppButtonSize.sm,
                onPressed: onOpenBackupSettings,
                child: Text(hasFolder ? AppText.actionBackUpNow : 'Set up'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
