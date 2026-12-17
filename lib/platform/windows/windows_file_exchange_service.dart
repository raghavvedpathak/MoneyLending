import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../core/platform/platform_interfaces.dart';

/// Windows filesystem + native Save As / Picker implementation of [FileExchangeService]
/// (D38, R615-4). Imports NO Android-only plugins.
class WindowsFileExchangeService implements FileExchangeService {
  const WindowsFileExchangeService();

  Directory _resolveSubdir(BackupFolderRef ref, String subfolder) {
    final cleanSub = subfolder.trim().replaceAll('/', p.separator);
    if (cleanSub.isEmpty) {
      return Directory(ref.uriOrPath);
    }
    return Directory(p.join(ref.uriOrPath, cleanSub));
  }

  String _findNonCollidingName(Directory dir, String baseName) {
    if (!File(p.join(dir.path, baseName)).existsSync()) {
      return baseName;
    }
    final dotIdx = baseName.lastIndexOf('.');
    final stem = dotIdx > 0 ? baseName.substring(0, dotIdx) : baseName;
    final ext = dotIdx > 0 ? baseName.substring(dotIdx) : '';
    int counter = 2;
    while (true) {
      final candidate = '$stem-$counter$ext';
      if (!File(p.join(dir.path, candidate)).existsSync()) {
        return candidate;
      }
      counter++;
    }
  }

  @override
  Future<BackupFolderRef?> resolveDefaultBackupFolder() async {
    try {
      final docsDir = await getApplicationDocumentsDirectory();
      final mlPath = p.join(docsDir.path, 'MoneyLending');
      return BackupFolderRef(
        uriOrPath: mlPath,
        displayName: r'Documents\MoneyLending',
      );
    } on MissingPluginException {
      return null;
    }
  }

  @override
  Future<void> ensureLayout(BackupFolderRef ref) async {
    for (final sub
        in const ['', 'Backups', 'Photos/borrowers', 'Photos/ornaments']) {
      final dir = _resolveSubdir(ref, sub);
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
    }
  }

  @override
  Future<BackupFolderRef?> pickBackupFolder() async {
    final pickedUri = await FilePicker.pickDirectory(
      dialogTitle: 'Choose backup folder',
    );
    if (pickedUri == null) return null;
    final picked = pickedUri.scheme == 'file'
        ? pickedUri.toFilePath(windows: Platform.isWindows)
        : pickedUri.toString();
    if (picked.trim().isEmpty) return null;
    return BackupFolderRef(
      uriOrPath: picked,
      displayName: p.basename(picked).isEmpty ? picked : p.basename(picked),
    );
  }

  @override
  Future<bool> isInsideAppData(BackupFolderRef ref) async {
    final candidate = p.normalize(p.canonicalize(ref.uriOrPath)).toLowerCase();
    final restrictedRoots = <Directory>[];
    // D64 / D69: On Windows, Documents is the USER's Documents folder (where
    // Documents\MoneyLending lives). Only ApplicationSupport & Temp are app-private.
    for (final getter in <Future<Directory> Function()>[
      getApplicationSupportDirectory,
      getTemporaryDirectory,
    ]) {
      try {
        restrictedRoots.add(await getter());
      } on MissingPluginException {
        // Headless test environment without path_provider channel.
      }
    }
    for (final root in restrictedRoots) {
      final rootNorm = p.normalize(p.canonicalize(root.path)).toLowerCase();
      if (candidate == rootNorm || p.isWithin(rootNorm, candidate)) {
        return true;
      }
    }
    return false;
  }

  @override
  Future<List<BackupFolderFileEntry>> listFiles(
    BackupFolderRef ref,
    String subfolder,
  ) async {
    final dir = _resolveSubdir(ref, subfolder);
    if (!await dir.exists()) return const [];
    final entries = <BackupFolderFileEntry>[];
    await for (final entity in dir.list(followLinks: false)) {
      if (entity is File) {
        final stat = await entity.stat();
        entries.add(
          BackupFolderFileEntry(
            name: p.basename(entity.path),
            sizeBytes: stat.size,
          ),
        );
      }
    }
    return entries;
  }

  @override
  Future<List<String>> listSubfolders(
    BackupFolderRef ref,
    String subfolder,
  ) async {
    final dir = _resolveSubdir(ref, subfolder);
    if (!await dir.exists()) return const [];
    final dirs = <String>[];
    await for (final entity in dir.list(followLinks: false)) {
      if (entity is Directory) {
        dirs.add(p.basename(entity.path));
      }
    }
    dirs.sort();
    return dirs;
  }

  @override
  Future<void> copyToAppFile(
    BackupFolderRef ref,
    String subfolder,
    String name,
    String destPath,
  ) async {
    final dir = _resolveSubdir(ref, subfolder);
    final src = File(p.join(dir.path, p.basename(name)));
    final outFile = File(destPath);
    await outFile.parent.create(recursive: true);
    final out = outFile.openWrite();
    try {
      await src.openRead().pipe(out);
    } finally {
      await out.close();
    }
  }

  @override
  Future<Uint8List> readBytes(
    BackupFolderRef ref,
    String subfolder,
    String name,
  ) async {
    final dir = _resolveSubdir(ref, subfolder);
    final file = File(p.join(dir.path, p.basename(name)));
    return file.readAsBytes();
  }

  @override
  Future<String> writeBytes(
    BackupFolderRef ref,
    String subfolder,
    String name,
    Uint8List bytes,
  ) async {
    final dir = _resolveSubdir(ref, subfolder);
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    final targetName = _findNonCollidingName(dir, p.basename(name));
    final file = File(p.join(dir.path, targetName));
    await file.writeAsBytes(bytes, flush: true);
    return targetName;
  }

  @override
  Future<void> copyFromAppFile(
    BackupFolderRef ref,
    String subfolder,
    String name,
    String sourcePath,
  ) async {
    final dir = _resolveSubdir(ref, subfolder);
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    final target = File(p.join(dir.path, p.basename(name)));
    if (await target.exists()) return; // Existing photo files never rewritten

    final src = File(sourcePath);
    final out = target.openWrite();
    try {
      await src.openRead().pipe(out);
    } finally {
      await out.close();
    }
  }

  @override
  Future<({String finalName, bool usedFallback})> rename(
    BackupFolderRef ref,
    String subfolder,
    String fromName,
    String toName,
  ) async {
    final dir = _resolveSubdir(ref, subfolder);
    final src = File(p.join(dir.path, p.basename(fromName)));
    final finalTarget = _findNonCollidingName(dir, p.basename(toName));
    final dstPath = p.join(dir.path, finalTarget);
    await src.rename(dstPath);
    return (finalName: finalTarget, usedFallback: false);
  }

  @override
  Future<void> delete(
    BackupFolderRef ref,
    String subfolder,
    String name,
  ) async {
    final dir = _resolveSubdir(ref, subfolder);
    final file = File(p.join(dir.path, p.basename(name)));
    if (await file.exists()) {
      await file.delete();
    }
  }

  @override
  Future<void> shareFile(String filePath, String subject) async {}

  @override
  Future<String?> saveAs({
    required Uint8List bytes,
    required String suggestedFileName,
    required String title,
  }) async {
    final uri = await FilePicker.saveFile(
      fileName: suggestedFileName,
      bytes: bytes,
      mimeType: 'application/json',
      dialogTitle: title,
    );
    if (uri == null) return null;
    final path = uri.scheme == 'file' || uri.scheme.isEmpty
        ? uri.toFilePath(windows: Platform.isWindows)
        : uri.path;
    final outFile = File(path);
    if (!outFile.existsSync()) {
      await outFile.parent.create(recursive: true);
      await outFile.writeAsBytes(bytes, flush: true);
    }
    return path;
  }

  @override
  Future<String?> pickJsonFileContent() async {
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['json'],
    );
    if (files.isEmpty) return null;
    final bytes = await files.first.readAsBytes();
    return utf8.decode(bytes);
  }
}
