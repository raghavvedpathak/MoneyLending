import 'package:material_ui/material_ui.dart';

import '../../../core/data/backup/backup_restore_service.dart';
import '../../../core/engine/ledger_engine.dart';
import '../../../core/format/format.dart';
import '../../../core/ui/app_ui.dart';

/// Displays the full D39 / D60 pre-restore confirmation summary before
/// running a replace-all restore from a folder backup or imported JSON file.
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
          ? '${preview.sourceVersion!.major}.${preview.sourceVersion!.minor}'
          : 'Legacy (< 1.2)';
      final exportedStr = (preview.exportedAt == null ||
              preview.exportedAt!.trim().isEmpty)
          ? AppText.emptyValueDash
          : preview.exportedAt!.trim();

      return AppDialog(
        key: const Key('restore_preview_dialog'),
        title: const Text('Confirm Restore'),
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
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.red,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const Gap(AppTokens.space12),
                _PreviewRow(label: 'Source', value: preview.sourceLabel),
                _PreviewRow(label: 'Format version', value: versionStr),
                _PreviewRow(label: 'Exported at', value: exportedStr),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: AppTokens.space8,
                  ),
                  child: Divider(
                    height: 1,
                    thickness: 1,
                    color: colors.borderSubtle,
                  ),
                ),
                Text(
                  'Incoming vs Current Data',
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Gap(AppTokens.space8),
                _PreviewRow(
                  label: 'Borrowers',
                  value:
                      '${preview.incomingBorrowerCount} incoming (currently ${preview.existingBorrowerCount})',
                ),
                _PreviewRow(
                  label: 'Lenders',
                  value:
                      '${preview.incomingLenderCount} incoming (currently ${preview.existingLenderCount})',
                ),
                _PreviewRow(
                  label: 'Records',
                  value:
                      '${preview.incomingRecordCount} incoming (currently ${preview.existingRecordCount})',
                ),
                _PreviewRow(
                  label: 'Payments',
                  value:
                      '${preview.incomingPaymentCount} incoming (currently ${preview.existingPaymentCount})',
                ),
                _PreviewRow(
                  label: 'Photos referenced',
                  value: '${preview.incomingPhotoCount}',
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
                          'Data on this device not in backup will be removed:',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.red,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const Gap(AppTokens.space4),
                        Text(
                          '${preview.lostRecordCount} record(s) and ${preview.lostPaymentCount} payment(s) will be lost.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.red,
                          ),
                        ),
                        if (preview.isLostCountApproximate) ...[
                          const Gap(AppTokens.space4),
                          Text(
                            'Count is approximate because this pre-1.6 backup lacks internal UUIDs.',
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
                    'Rounded ${preview.roundedValueCount} value(s) from decimal legacy figures.',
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
                          '${preview.resplitActiveRecordCount} active record(s) have payment splits updated to chronological oldest-first rules:',
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.w600,
                            color: theme.colorScheme.onSurface,
                          ),
                        ),
                        const Gap(AppTokens.space4),
                        Text(
                          'Before total due: ${formatCurrency(preview.beforeTotalDue)}',
                        ),
                        Text(
                          'After total due: ${formatCurrency(preview.afterTotalDue)}',
                        ),
                        Text(
                          'Change: ${_formatSignedDelta(preview.deltaTotalDue)}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (preview.settledSplitMismatchCount > 0) ...[
                  const Gap(AppTokens.space8),
                  Text(
                    '${preview.settledSplitMismatchCount} settled record(s) keep their original payment splits untouched.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
                const Gap(AppTokens.space12),
                Text(
                  'Safety copy folder: ${preview.safetyDirectoryPath}',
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

String _formatSignedDelta(Money delta) {
  if (delta.paise < 0) {
    return '-${formatCurrency(Money(-delta.paise))}';
  }
  if (delta.paise > 0) {
    return '+${formatCurrency(delta)}';
  }
  return formatCurrency(Money.zero);
}

class _PreviewRow extends StatelessWidget {
  final String label;
  final String value;

  const _PreviewRow({
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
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
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
