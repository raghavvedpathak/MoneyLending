import 'package:flutter/material.dart';

import '../domain/record_type.dart';
import '../navigation/entry_callbacks.dart';
import 'app_text.dart';
import 'app_ui.dart';

/// Opens the centered / bottom-sheet chooser menu ("Lend to a Borrower" /
/// "Borrow from a Lender") and launches the type-fixed New Record sheet (Step 5).
Future<void> showNewRecordTypeMenuAndSheet(
  BuildContext context, {
  Future<void> Function(BuildContext context, RecordType fixedType)? onTypeChosen,
}) async {
  final chosen = await showAdaptiveModal<RecordType>(
    context: context,
    builder: (modalContext) {
      final theme = Theme.of(modalContext);
      final colors = theme.colorScheme;
      final semantic = modalContext.appColors;
      final showSubtitles =
          MediaQuery.textScalerOf(modalContext).scale(AppTokens.space12) <=
              AppTokens.space16 + AppTokens.space2;
      final outerPad = showSubtitles ? AppTokens.space16 : AppTokens.space12;
      final cardPad = showSubtitles ? AppTokens.space16 : AppTokens.space12;
      final badgeSize = showSubtitles ? AppTokens.space48 : AppTokens.space40;
      return SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.all(outerPad),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          AppText.actionNewRecord,
                          style: theme.textTheme.titleMedium,
                        ),
                        if (showSubtitles) ...[
                          const Gap(AppTokens.space2),
                          Text(
                            AppText.newRecordTypeChooserSubtitle,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  AppIconButton.ghost(
                    onPressed: () => closeAppModal<RecordType?>(modalContext),
                    icon: const Icon(AppIcons.close),
                  ),
                ],
              ),
              Gap(showSubtitles ? AppTokens.space16 : AppTokens.space8),
              AppGlassCard(
                tintColor: semantic.borrowerContainer.withValues(alpha: 0.45),
                borderColor: semantic.borrowerAccent.withValues(alpha: 0.25),
                padding: EdgeInsets.zero,
                onTap: () => closeAppModal<RecordType>(
                  modalContext,
                  RecordType.borrower,
                ),
                child: Padding(
                  padding: EdgeInsets.all(cardPad),
                  child: Row(
                    children: [
                      AppIconBadge(
                        icon: AppIcons.borrowers,
                        size: badgeSize,
                        backgroundColor: semantic.borrowerContainer,
                        foregroundColor: semantic.borrowerAccent,
                      ),
                      const Gap(AppTokens.space12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              AppText.lendToBorrower,
                              style: theme.textTheme.titleSmall,
                            ),
                            if (showSubtitles) ...[
                              const Gap(AppTokens.space2),
                              Text(
                                AppText.lendToBorrowerSubtitle,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: colors.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const Gap(AppTokens.space8),
                      Icon(
                        AppIcons.arrowForward,
                        size: AppTokens.iconSizeSmall,
                        color: semantic.borrowerAccent,
                      ),
                    ],
                  ),
                ),
              ),
              Gap(showSubtitles ? AppTokens.space12 : AppTokens.space8),
              AppGlassCard(
                tintColor: semantic.lenderContainer.withValues(alpha: 0.45),
                borderColor: semantic.lenderAccent.withValues(alpha: 0.25),
                padding: EdgeInsets.zero,
                onTap: () => closeAppModal<RecordType>(
                  modalContext,
                  RecordType.lender,
                ),
                child: Padding(
                  padding: EdgeInsets.all(cardPad),
                  child: Row(
                    children: [
                      AppIconBadge(
                        icon: AppIcons.lenders,
                        size: badgeSize,
                        backgroundColor: semantic.lenderContainer,
                        foregroundColor: semantic.lenderAccent,
                      ),
                      const Gap(AppTokens.space12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              AppText.borrowFromLender,
                              style: theme.textTheme.titleSmall,
                            ),
                            if (showSubtitles) ...[
                              const Gap(AppTokens.space2),
                              Text(
                                AppText.borrowFromLenderSubtitle,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: colors.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const Gap(AppTokens.space8),
                      Icon(
                        AppIcons.arrowForward,
                        size: AppTokens.iconSizeSmall,
                        color: semantic.lenderAccent,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );

  if (chosen == null || !context.mounted) return;
  if (onTypeChosen != null) {
    await onTypeChosen(context, chosen);
  } else {
    await showNewRecordFixedTypeSheet(context, fixedType: chosen);
  }
}

/// Type-fixed New Record modal sheet container (Step 5, Step 6).
Future<void> showNewRecordFixedTypeSheet(
  BuildContext context, {
  required RecordType fixedType,
  String? initialPartyId,
}) {
  final registered = AppEntryCallbacks.openRecordSheet;
  if (registered != null) {
    return registered(
      context,
      initialType: fixedType,
      initialPartyId: initialPartyId,
    );
  }
  final labels = RecordLabels.forType(fixedType);
  return showAdaptiveModal<void>(
    context: context,
    builder: (modalContext) {
      final theme = Theme.of(modalContext);
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppTokens.space24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      AppText.formatNewRecordHeader(labels.typeLabel),
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                  AppIconButton.ghost(
                    onPressed: () => closeAppModal<void>(modalContext),
                    icon: const Icon(AppIcons.close),
                  ),
                ],
              ),
              const Gap(AppTokens.space12),
              Align(
                alignment: Alignment.centerLeft,
                child: AppBadge.secondary(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        fixedType == RecordType.borrower
                            ? AppIcons.borrowers
                            : AppIcons.lenders,
                        size: AppTokens.iconSizeSmall,
                      ),
                      const Gap(AppTokens.space6),
                      Flexible(child: Text(labels.typeLabel)),
                    ],
                  ),
                ),
              ),
              const Gap(AppTokens.space16),
              Text(
                AppText.formatPartyAndTransactionId(
                  labels.dateLabel,
                  labels.amountLabel,
                ),
                style: theme.textTheme.bodyMedium,
              ),
              const Gap(AppTokens.space24),
              Align(
                alignment: Alignment.centerRight,
                child: AppButton.ghost(
                  onPressed: () => closeAppModal<void>(modalContext),
                  child: const Text(AppText.actionCancel),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}
