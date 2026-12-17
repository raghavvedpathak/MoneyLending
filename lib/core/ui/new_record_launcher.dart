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
      final semantic = modalContext.appColors;
      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppTokens.space16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                AppText.actionNewRecord,
                style: theme.textTheme.titleMedium,
              ),
              const Gap(AppTokens.space12),
              AppListTile(
                leading: AppIconBadge(
                  icon: AppIcons.borrowers,
                  size: AppTokens.space40,
                  backgroundColor: semantic.borrowerContainer,
                  foregroundColor: semantic.borrowerAccent,
                ),
                title: const Text(AppText.lendToBorrower),
                trailing: const Icon(
                  AppIcons.arrowForward,
                  size: AppTokens.iconSizeSmall,
                ),
                onTap: () => closeAppModal<RecordType>(
                  modalContext,
                  RecordType.borrower,
                ),
              ),
              const Gap(AppTokens.space4),
              AppListTile(
                leading: AppIconBadge(
                  icon: AppIcons.lenders,
                  size: AppTokens.space40,
                  backgroundColor: semantic.lenderContainer,
                  foregroundColor: semantic.lenderAccent,
                ),
                title: const Text(AppText.borrowFromLender),
                trailing: const Icon(
                  AppIcons.arrowForward,
                  size: AppTokens.iconSizeSmall,
                ),
                onTap: () => closeAppModal<RecordType>(
                  modalContext,
                  RecordType.lender,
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
}) {
  final registered = AppEntryCallbacks.openRecordSheet;
  if (registered != null) {
    return registered(context, initialType: fixedType);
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
