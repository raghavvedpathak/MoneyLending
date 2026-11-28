import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/pdf/temp_share_cleanup.dart';
import '../../core/platform/platform_interfaces.dart';

typedef AndroidPdfShareInvoker = Future<void> Function(
  String filePath,
  String title,
);

/// Android PDF delivery via OS Share sheet (`share_plus`), writing temporarily to
/// `<temp>/pdfs/<suggestedFileName>` and deleting in `finally` (§Step 9, R63-9).
class AndroidPdfDeliveryService implements PdfDeliveryService {
  final Future<Directory> Function() _getTempDirectory;
  final AndroidPdfShareInvoker _shareFile;

  AndroidPdfDeliveryService({
    Future<Directory> Function()? getTempDirectory,
    AndroidPdfShareInvoker? shareFile,
  })  : _getTempDirectory = getTempDirectory ?? getTemporaryDirectory,
        _shareFile = shareFile ?? _defaultShareFile;

  static Future<void> _defaultShareFile(String filePath, String title) async {
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(filePath, mimeType: 'application/pdf')],
        subject: title,
      ),
    );
  }

  @override
  Future<String?> deliverPdf({
    required Uint8List pdfBytes,
    required String suggestedFileName,
    required String title,
  }) async {
    final tempRoot = await _getTempDirectory();
    final pdfsDir = Directory(p.join(tempRoot.path, TempShareFolders.pdfs));
    if (!pdfsDir.existsSync()) {
      await pdfsDir.create(recursive: true);
    }

    final safeName = p.basename(suggestedFileName);
    final tempFile = File(p.join(pdfsDir.path, safeName));
    await tempFile.writeAsBytes(pdfBytes, flush: true);

    try {
      await _shareFile(tempFile.path, title);
    } finally {
      try {
        if (tempFile.existsSync()) {
          await tempFile.delete();
        }
      } catch (_) {
        // Best-effort cleanup; startup sweep also clears TempShareFolders.pdfs.
      }
    }

    return null;
  }

  @override
  Future<bool> openPdfFile(String filePath) async => false;
}
