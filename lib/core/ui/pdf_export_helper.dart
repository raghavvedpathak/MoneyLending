import 'package:flutter/material.dart';

import 'app_text.dart';
import 'app_ui.dart';

/// Shared progress-guarded PDF export runner in `core/ui` (Step 1, Step 9).
///
/// Pure UI orchestration (imports zero `core/pdf/` or `core/data/` code):
/// - Prevents concurrent / double-tap exports via [isExporting] & [setExporting].
/// - Displays a blocking modal progress indicator (`Key('pdf_export_progress_dialog')`)
///   until [exportTask] completes or throws, always closing it in `finally`.
/// - When [exportTask] returns a saved local path (Windows), shows [AppText.pdfSavedTitle]
///   with an [AppText.pdfOpenAction] button delegating to [onOpenSavedPdf].
Future<void> runGuardedPdfExport({
  required BuildContext context,
  required bool Function() isExporting,
  required void Function(bool busy) setExporting,
  required Future<String?> Function() exportTask,
  required Future<bool> Function(String filePath) onOpenSavedPdf,
}) async {
  if (isExporting()) return;
  setExporting(true);

  final progressOverlay = openAppDialogOverlay<void>(
    context: context,
    barrierDismissible: false,
    useRootNavigator: true,
    builder: (_) => const PopScope(
      canPop: false,
      child: AppDialog.alert(
        key: Key('pdf_export_progress_dialog'),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: AppTokens.iconSizeMedium,
              height: AppTokens.iconSizeMedium,
              child: CircularProgressIndicator(
                strokeWidth: AppTokens.space2,
              ),
            ),
            Gap(AppTokens.space16),
            Flexible(child: Text(AppText.pdfGeneratingLabel)),
          ],
        ),
      ),
    ),
  );

  String? savedPath;
  Object? caughtError;
  try {
    savedPath = await exportTask();
  } on Object catch (e) {
    caughtError = e;
  } finally {
    if (!progressOverlay.isCompleted) {
      await progressOverlay.close();
    }
    if (context.mounted) {
      setExporting(false);
    }
  }

  if (!context.mounted) return;

  if (caughtError != null) {
    showAppToast(
      context,
      key: const Key('pdf_export_error_snackbar'),
      message: caughtError.toString(),
      isError: true,
    );
    return;
  }

  if (savedPath != null && savedPath.isNotEmpty) {
    final path = savedPath;
    await showAppDialog<void>(
      context: context,
      builder: (dialogCtx) => AppDialog.alert(
        key: const Key('pdf_saved_dialog'),
        title: const Text(AppText.pdfSavedTitle),
        description: Text(AppText.formatPdfSavedMessage(path)),
        actions: [
          AppButton.ghost(
            key: const Key('pdf_saved_close_btn'),
            onPressed: () => closeAppModal<void>(dialogCtx),
            child: const Text(AppText.pdfCloseAction),
          ),
          AppButton(
            key: const Key('pdf_saved_open_btn'),
            leading: const Icon(
              AppIcons.openInNew,
              size: AppTokens.iconSizeSmall,
            ),
            onPressed: () async {
              await closeAppModal<void>(dialogCtx);
              final opened = await onOpenSavedPdf(path);
              if (!opened && context.mounted) {
                showAppToast(
                  context,
                  message: AppText.pdfShareUnsupportedError,
                  isError: true,
                );
              }
            },
            child: const Text(AppText.pdfOpenAction),
          ),
        ],
      ),
    );
  }
}
