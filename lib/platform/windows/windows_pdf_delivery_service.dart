import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/platform/platform_interfaces.dart';

typedef WindowsSavePdfDialog = Future<Uri?> Function({
  required String fileName,
  required Uint8List bytes,
  required String title,
});

typedef WindowsOpenPdfLauncher = Future<bool> Function(Uri uri);

/// Windows PDF delivery: native Save As dialog (`file_picker`) returning saved path,
/// plus OS PDF viewer launch via `url_launcher` (§Step 9, D33).
///
/// Imports NO Android-only plugins.
class WindowsPdfDeliveryService implements PdfDeliveryService {
  final WindowsSavePdfDialog _saveDialog;
  final WindowsOpenPdfLauncher _launchPdf;

  const WindowsPdfDeliveryService({
    WindowsSavePdfDialog? saveDialog,
    WindowsOpenPdfLauncher? launchPdf,
  })  : _saveDialog = saveDialog ?? _defaultSaveDialog,
        _launchPdf = launchPdf ?? _defaultLaunchPdf;

  static Future<Uri?> _defaultSaveDialog({
    required String fileName,
    required Uint8List bytes,
    required String title,
  }) {
    return FilePicker.saveFile(
      fileName: fileName,
      bytes: bytes,
      mimeType: 'application/pdf',
      dialogTitle: title,
    );
  }

  static Future<bool> _defaultLaunchPdf(Uri uri) {
    return launchUrl(uri);
  }

  @override
  Future<String?> deliverPdf({
    required Uint8List pdfBytes,
    required String suggestedFileName,
    required String title,
  }) async {
    final uri = await _saveDialog(
      fileName: suggestedFileName,
      bytes: pdfBytes,
      title: title,
    );
    if (uri == null) return null;

    final filePath = uri.scheme == 'file' || uri.scheme.isEmpty
        ? uri.toFilePath(windows: Platform.isWindows)
        : uri.path;

    final outFile = File(filePath);
    if (!outFile.existsSync()) {
      await outFile.parent.create(recursive: true);
      await outFile.writeAsBytes(pdfBytes, flush: true);
    }
    return filePath;
  }

  @override
  Future<bool> openPdfFile(String filePath) {
    if (filePath.trim().isEmpty) return Future<bool>.value(false);
    return _launchPdf(Uri.file(filePath, windows: Platform.isWindows));
  }
}
