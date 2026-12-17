import 'package:flutter/material.dart';

import '../../../core/domain/backup_models.dart';
import '../../../core/ui/app_text.dart';
import '../../../core/ui/app_ui.dart';

/// Displays the D39 / D60 / D84 / D91 pre-restore confirmation summary before
/// running a replace-all restore from a folder backup or imported file.
Future<bool> showRestorePreviewDialog(
  BuildContext context,
  RestorePreview preview,
) async {
  final result = await showAppDialog<bool>(
    context: context,
    builder: (ctx) {
      final theme = Theme.of(ctx);
      final colors = ctx.appColors;
      final hasLost =
          preview.lostRecordCount > 0 || preview.lostPaymentCount > 0;
      final versionStr = preview.sourceVersion != null
          ? preview.sourceVersion.toString()
          : AppText.restorePreviewLegacyVersion;
      final exportedStr = (preview.exportedAt == null ||
              preview.exportedAt!.trim().isEmpty)
          ? AppText.emptyValueDash
          : preview.exportedAt!.trim();

      return AppDialog(
        key: const Key('restore_preview_dialog'),
        title: const Text(AppText.restorePreviewTitle),
        actions: [
          AppButton.ghost(
            key: const Key('restore_preview_cancel'),
            onPressed: () => closeAppModal<bool>(ctx, false),
            child: const Text(AppText.actionCancel),
          ),
          AppButton(
            key: const Key('restore_preview_confirm'),
            onPressed: () => closeAppModal<bool>(ctx, true),
            child: const Text(AppText.actionRestore),
          ),
        ],
        child: SingleChildScrollView(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: LayoutBreakpoints.maxDialogWidth,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(AppTokens.space12),
                  decoration: BoxDecoration(
                    color: colors.redContainer,
                    borderRadius: BorderRadius.circular(AppTokens.radius8),
                    border: Border.all(color: colors.red),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        AppIcons.warning,
                        color: colors.red,
                        size: AppTokens.iconSizeSmall,
                      ),
                      const Gap(AppTokens.space8),
                      Expanded(
                        child: Text(
                          AppText.importReplacesAllWarning,
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: colors.red,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const Gap(AppTokens.space12),
                _PreviewRow(
                  label: AppText.restorePreviewSourceLabel,
                  value: preview.sourceLabel,
                ),
                _PreviewRow(
                  label: AppText.restorePreviewFormatLabel,
                  value: versionStr,
                ),
                _PreviewRow(
                  label: AppText.restorePreviewExportedAtLabel,
                  value: exportedStr,
                ),
                if (!preview.hasManifest) ...[
                  const Gap(AppTokens.space8),
                  Container(
                    key: const Key('restore_preview_no_manifest_note'),
                    padding: const EdgeInsets.all(AppTokens.space8),
                    decoration: BoxDecoration(
                      color: colors.amberContainer,
                      borderRadius: BorderRadius.circular(AppTokens.radius8),
                    ),
                    child: Text(
                      AppText.backupNoIntegrityManifestNote,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: colors.amber,
                      ),
                    ),
                  ),
                ],
                if (preview.auditChainIssueCount > 0) ...[
                  const Gap(AppTokens.space8),
                  Container(
                    key: const Key('restore_preview_audit_chain_note'),
                    padding: const EdgeInsets.all(AppTokens.space8),
                    decoration: BoxDecoration(
                      color: colors.amberContainer,
                      borderRadius: BorderRadius.circular(AppTokens.radius8),
                    ),
                    child: Text(
                      AppText.formatRestoreAuditChainIssues(
                        preview.auditChainModifiedCount,
                        preview.auditChainBrokenLinkCount,
                      ),
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: colors.amber,
                      ),
                    ),
                  ),
                ] else if (preview.auditChainUnhashedLegacy) ...[
                  const Gap(AppTokens.space8),
                  Container(
                    key: const Key('restore_preview_audit_chain_note'),
                    padding: const EdgeInsets.all(AppTokens.space8),
                    decoration: BoxDecoration(
                      color: colors.amberContainer,
                      borderRadius: BorderRadius.circular(AppTokens.radius8),
                    ),
                    child: Text(
                      AppText.restorePreviewAuditUnhashedNote,
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                ],
                Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: AppTokens.space8,
                  ),
                  child: Divider(
                    height: AppTokens.elevation1,
                    thickness: AppTokens.elevation1,
                    color: colors.borderSubtle,
                  ),
                ),
                Text(
                  AppText.restorePreviewComparisonHeading,
                  style: theme.textTheme.labelLarge,
                ),
                const Gap(AppTokens.space8),
                _PreviewRow(
                  label: AppText.reportTabBorrowers,
                  value: AppText.formatIncomingVsCurrent(
                    preview.incomingBorrowerCount,
                    preview.existingBorrowerCount,
                  ),
                ),
                _PreviewRow(
                  label: AppText.reportTabLenders,
                  value: AppText.formatIncomingVsCurrent(
                    preview.incomingLenderCount,
                    preview.existingLenderCount,
                  ),
                ),
                _PreviewRow(
                  label: AppText.restorePreviewRecordsLabel,
                  value: AppText.formatIncomingVsCurrent(
                    preview.incomingRecordCount,
                    preview.existingRecordCount,
                  ),
                ),
                _PreviewRow(
                  label: AppText.pdfPaymentsLabel,
                  value: AppText.formatIncomingVsCurrent(
                    preview.incomingPaymentCount,
                    preview.existingPaymentCount,
                  ),
                ),
                _PreviewRow(
                  label: AppText.restorePreviewPhotosReferencedLabel,
                  value: preview.incomingPhotoCount.toString(),
                ),
                if (hasLost) ...[
                  const Gap(AppTokens.space12),
                  Container(
                    key: const Key('restore_preview_lost_warning'),
                    padding: const EdgeInsets.all(AppTokens.space12),
                    decoration: BoxDecoration(
                      color: colors.redContainer,
                      borderRadius: BorderRadius.circular(AppTokens.radius8),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          AppText.restorePreviewLostHeading,
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: colors.red,
                          ),
                        ),
                        const Gap(AppTokens.space4),
                        Text(
                          AppText.formatRestoreLostSummary(
                            preview.lostRecordCount,
                            preview.lostPaymentCount,
                          ),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.red,
                          ),
                        ),
                        if (preview.isLostCountApproximate) ...[
                          const Gap(AppTokens.space4),
                          Text(
                            AppText.restorePreviewApproximateLostNote,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colors.red,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
                if (preview.roundedValueCount > 0) ...[
                  const Gap(AppTokens.space8),
                  Text(
                    AppText.formatRestoreRoundedNote(preview.roundedValueCount),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
                if (preview.resplitActiveRecordCount > 0 ||
                    preview.beforeTotalDue != preview.afterTotalDue) ...[
                  const Gap(AppTokens.space12),
                  Container(
                    key: const Key('restore_preview_resplit_info'),
                    padding: const EdgeInsets.all(AppTokens.space12),
                    decoration: BoxDecoration(
                      color: colors.amberContainer,
                      borderRadius: BorderRadius.circular(AppTokens.radius8),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          AppText.formatRestoreResplitHeading(
                            preview.resplitActiveRecordCount,
                          ),
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: theme.colorScheme.onSurface,
                          ),
                        ),
                        const Gap(AppTokens.space4),
                        Text(
                          AppText.formatRestoreBeforeTotalDue(
                            preview.beforeTotalDue,
                          ),
                        ),
                        Text(
                          AppText.formatRestoreAfterTotalDue(
                            preview.afterTotalDue,
                          ),
                        ),
                        Text(
                          AppText.formatRestoreDeltaTotalDue(
                            preview.deltaTotalDue,
                          ),
                          style: theme.textTheme.labelLarge,
                        ),
                      ],
                    ),
                  ),
                ],
                if (preview.settledSplitMismatchCount > 0) ...[
                  const Gap(AppTokens.space8),
                  Text(
                    AppText.formatRestoreSettledMismatchNote(
                      preview.settledSplitMismatchCount,
                    ),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
                const Gap(AppTokens.space12),
                Text(
                  AppText.formatRestoreSafetyFolder(
                    preview.safetyDirectoryPath,
                  ),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
  return result == true;
}

class _PreviewRow extends StatelessWidget {
  const _PreviewRow({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const labelWidth =
        AppTokens.space48 + AppTokens.space48 + AppTokens.space32;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppTokens.space2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(width: AppTokens.space2),
          SizedBox(
            width: labelWidth,
            child: Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: theme.textTheme.labelMedium,
            ),
          ),
        ],
      ),
    );
  }
}
