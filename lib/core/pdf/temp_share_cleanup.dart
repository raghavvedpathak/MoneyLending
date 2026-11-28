import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Temporary share folder names under `getTemporaryDirectory()` (R63-9, Step 9 & Step 10).
abstract final class TempShareFolders {
  static const String pdfs = 'pdfs';
  static const String exports = 'exports';
}

/// Deletes every temporary plaintext share/export file under `<temp>/pdfs/`
/// and `<temp>/exports/` at app startup (R63-9, bootstrap Step 3).
Future<void> cleanupTempShareDirectories({Directory? tempDirectory}) async {
  Directory root;
  if (tempDirectory != null) {
    root = tempDirectory;
  } else {
    root = await getTemporaryDirectory();
  }

  for (final folderName in const [
    TempShareFolders.pdfs,
    TempShareFolders.exports,
  ]) {
    final dir = Directory(p.join(root.path, folderName));
    if (!await dir.exists()) continue;
    await for (final entity in dir.list(followLinks: false)) {
      try {
        if (entity is File) {
          await entity.delete();
        } else if (entity is Directory) {
          await entity.delete(recursive: true);
        }
      } catch (_) {
        // Ignore locked temp file during startup sweep cleanly.
      }
    }
  }
}
