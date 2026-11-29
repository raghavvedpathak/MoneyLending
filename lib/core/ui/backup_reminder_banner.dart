import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../clock/clock.dart';
import '../data/backup/backup_coordinator.dart';
import '../data/providers/repository_providers.dart';
import 'app_text.dart';
import 'app_ui.dart';

/// Shows an in-app warning banner when backups need attention (§Step 10, D39):
/// - no backup folder configured
/// - last automatic or manual backup failed (`lastBackupError`)
/// - unbacked-up edits (`dataRevision > backedUpRevision`) for > 3 days or never backed up
class BackupReminderBanner extends ConsumerWidget {
  final VoidCallback? onOpenBackupSettings;

  const BackupReminderBanner({
    super.key,
    this.onOpenBackupSettings,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(appSettingsProvider).asData?.value;
    if (settings == null) {
      return const SizedBox.shrink();
    }

    final shouldShow = shouldShowBackupReminder(
      settings,
      nowUtcEpochMs: Clock.nowUtcEpoch(),
    );
    if (!shouldShow) {
      return const SizedBox.shrink();
    }

    final hasFolder =
        settings.backupFolder != null && settings.backupFolder!.trim().isNotEmpty;
    final hasError = settings.lastBackupError != null &&
        settings.lastBackupError!.trim().isNotEmpty;

    final String message;
    if (!hasFolder) {
      message =
          '${AppText.noBackupFolderSet}. Choose a backup folder in Settings to keep your ledger and photos safe.';
    } else if (hasError) {
      message = 'Last backup failed: ${settings.lastBackupError}';
    } else {
      message = AppText.bannerBackupReminder;
    }

    final theme = ShadTheme.of(context);
    final isError = hasError;
    final bgColor =
        isError ? AppTokens.semanticRedContainer : AppTokens.semanticYellowContainer;
    final fgColor = isError ? AppTokens.semanticRed : AppTokens.semanticYellow;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppTokens.space12),
      child: ShadCard(
        key: const Key('backup_reminder_banner'),
        backgroundColor: bgColor,
        border: ShadBorder.all(color: fgColor, width: 1),
        padding: const EdgeInsets.all(AppTokens.space12),
        child: Row(
          children: [
            Icon(AppIcons.warning, color: fgColor, size: AppTokens.iconSizeSmall),
            const Gap(AppTokens.space12),
            Expanded(
              child: Text(
                message,
                style: theme.textTheme.small.copyWith(
                  color: theme.colorScheme.foreground,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            if (onOpenBackupSettings != null) ...[
              const Gap(AppTokens.space8),
              ShadButton.outline(
                key: const Key('backup_reminder_action_button'),
                size: ShadButtonSize.sm,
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
