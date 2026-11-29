import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../domain/app_settings.dart';
import '../domain/date_only.dart';
import '../pdf/pdf_export_service.dart';
import 'app_text.dart';
import 'app_ui.dart';

/// Shared progress-guarded PDF export runner (§Step 9).
///
/// - Prevents concurrent / double-tap export via [isMounted] & [onBusyChanged].
/// - Shows a blocking modal progress indicator (`Key('pdf_export_progress_dialog')`)
///   from tap until [exportTask] completes or throws (Share sheet / Save As ready).
/// - Guarantees progress dialog dismissal in `finally`, even on errors.
/// - When [exportTask] returns a local saved file path (Windows), shows a dialog
///   titled [AppText.pdfSavedTitle] with an [AppText.pdfOpenAction] button.
Future<void> runGuardedPdfExport({
  required BuildContext context,
  required WidgetRef ref,
  required bool Function() isExporting,
  required void Function(bool busy) setExporting,
  required Future<String?> Function(
    PdfExportService service,
    AppSettings businessInfo,
    DateOnly today,
  ) exportTask,
  required AppSettings businessInfo,
  required DateOnly today,
}) async {
  if (isExporting()) return;
  setExporting(true);

  final service = ref.read(pdfExportServiceProvider);

  final progressOverlay = openAppDialogOverlay<void>(
    context: context,
    barrierDismissible: false,
    useRootNavigator: true,
    builder: (_) => const PopScope(
      canPop: false,
      child: ShadDialog.alert(
        key: Key('pdf_export_progress_dialog'),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2.5),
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
    savedPath = await exportTask(service, businessInfo, today);
  } catch (e) {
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
      builder: (dialogCtx) => ShadDialog.alert(
        key: const Key('pdf_saved_dialog'),
        title: const Text(AppText.pdfSavedTitle),
        description: Text(AppText.formatPdfSavedMessage(path)),
        actions: [
          ShadButton.ghost(
            key: const Key('pdf_saved_close_btn'),
            onPressed: () => closeAppModal<void>(dialogCtx),
            child: const Text(AppText.pdfCloseAction),
          ),
          ShadButton(
            key: const Key('pdf_saved_open_btn'),
            leading: const Icon(AppIcons.openInNew, size: AppTokens.iconSizeSmall),
            onPressed: () async {
              await closeAppModal<void>(dialogCtx);
              final opened = await service.openSavedPdf(path);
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
