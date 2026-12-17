import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../../platform/platform_interfaces.dart';

/// In-memory [FileExchangeService] implementation for deterministic Step 10 unit,
/// crash-recovery, `.part` fallback, retention, and UI gates (R615-4).
///
/// Uses zero `double` keywords and zero `dart:io` assumptions for backup folders
/// (`copyFromAppFile` reads the app-private photo path only as source bytes).
class InMemoryFileExchangeService implements FileExchangeService {
  final Map<String, Map<String, Map<String, Uint8List>>> _folders = {};
  final Set<String> insideAppDataUris = {};
  final Set<String> unwritableFolders = {};
  bool simulateRenameRefusalFallback = false;

  BackupFolderRef? nextPickedFolder;
  String? nextPickedJsonContent;
  final List<({String filePath, String subject})> sharedFiles = [];
  final List<({String suggestedFileName, Uint8List bytes})> savedAsCalls = [];

  BackupFolderRef? defaultBackupFolder;
  int ensureLayoutCallCount = 0;
  int copyCallCount = 0;

  @override
  Future<BackupFolderRef?> resolveDefaultBackupFolder() async =>
      defaultBackupFolder;

  @override
  Future<void> ensureLayout(BackupFolderRef ref) async {
    _checkWritable(ref);
    ensureLayoutCallCount++;
    final tree = _folders.putIfAbsent(ref.uriOrPath, () => {});
    tree.putIfAbsent('Backups', () => {});
    tree.putIfAbsent('Photos/borrowers', () => {});
    tree.putIfAbsent('Photos/ornaments', () => {});
  }

  @override
  Future<BackupFolderRef?> pickBackupFolder() async => nextPickedFolder;

  @override
  Future<bool> isInsideAppData(BackupFolderRef ref) async =>
      insideAppDataUris.contains(ref.uriOrPath);

  void seedFolder(BackupFolderRef ref) {
    _folders.putIfAbsent(ref.uriOrPath, () => {});
  }

  void seedFile(
    BackupFolderRef ref,
    String subfolder,
    String name,
    Uint8List bytes,
  ) {
    _folders
        .putIfAbsent(ref.uriOrPath, () => {})
        .putIfAbsent(subfolder, () => {})[name] = Uint8List.fromList(bytes);
  }

  void _checkWritable(BackupFolderRef ref) {
    if (unwritableFolders.contains(ref.uriOrPath)) {
      throw FileSystemException(
        'Backup folder is unwritable (permission removed)',
        ref.uriOrPath,
      );
    }
  }

  String _findNonCollidingName(Map<String, Uint8List> dir, String baseName) {
    if (!dir.containsKey(baseName)) return baseName;
    final dotIdx = baseName.lastIndexOf('.');
    final stem = dotIdx > 0 ? baseName.substring(0, dotIdx) : baseName;
    final ext = dotIdx > 0 ? baseName.substring(dotIdx) : '';
    int counter = 2;
    while (true) {
      final candidate = '$stem-$counter$ext';
      if (!dir.containsKey(candidate)) return candidate;
      counter++;
    }
  }

  @override
  Future<List<BackupFolderFileEntry>> listFiles(
    BackupFolderRef ref,
    String subfolder,
  ) async {
    _checkWritable(ref);
    final dir = _folders[ref.uriOrPath]?[subfolder];
    if (dir == null) return const [];
    return [
      for (final entry in dir.entries)
        BackupFolderFileEntry(
          name: entry.key,
          sizeBytes: entry.value.length,
        ),
    ];
  }

  @override
  Future<List<String>> listSubfolders(
    BackupFolderRef ref,
    String subfolder,
  ) async {
    _checkWritable(ref);
    final tree = _folders[ref.uriOrPath];
    if (tree == null) return const [];
    final prefix = subfolder.isEmpty ? '' : '$subfolder/';
    final dirs = <String>{};
    for (final key in tree.keys) {
      if (prefix.isEmpty) {
        if (key.isNotEmpty) dirs.add(key.split('/').first);
      } else if (key.startsWith(prefix)) {
        final rest = key.substring(prefix.length);
        if (rest.isNotEmpty) dirs.add(rest.split('/').first);
      }
    }
    return dirs.toList()..sort();
  }

  @override
  Future<void> copyToAppFile(
    BackupFolderRef ref,
    String subfolder,
    String name,
    String destPath,
  ) async {
    final bytes = await readBytes(ref, subfolder, name);
    final out = File(destPath);
    await out.parent.create(recursive: true);
    await out.writeAsBytes(bytes, flush: true);
  }

  @override
  Future<Uint8List> readBytes(
    BackupFolderRef ref,
    String subfolder,
    String name,
  ) async {
    final bytes = _folders[ref.uriOrPath]?[subfolder]?[name];
    if (bytes == null) {
      throw FileSystemException('File not found in fake backup folder', name);
    }
    return Uint8List.fromList(bytes);
  }

  @override
  Future<String> writeBytes(
    BackupFolderRef ref,
    String subfolder,
    String name,
    Uint8List bytes,
  ) async {
    _checkWritable(ref);
    final dir = _folders
        .putIfAbsent(ref.uriOrPath, () => {})
        .putIfAbsent(subfolder, () => {});
    final targetName = _findNonCollidingName(dir, name);
    dir[targetName] = Uint8List.fromList(bytes);
    return targetName;
  }

  @override
  Future<void> copyFromAppFile(
    BackupFolderRef ref,
    String subfolder,
    String name,
    String sourcePath,
  ) async {
    _checkWritable(ref);
    final dir = _folders
        .putIfAbsent(ref.uriOrPath, () => {})
        .putIfAbsent(subfolder, () => {});
    if (dir.containsKey(name)) return;
    copyCallCount++;
    final bytes = await File(sourcePath).readAsBytes();
    dir[name] = Uint8List.fromList(bytes);
  }

  @override
  Future<({String finalName, bool usedFallback})> rename(
    BackupFolderRef ref,
    String subfolder,
    String fromName,
    String toName,
  ) async {
    _checkWritable(ref);
    final dir = _folders
        .putIfAbsent(ref.uriOrPath, () => {})
        .putIfAbsent(subfolder, () => {});
    final bytes = dir[fromName];
    if (bytes == null) {
      throw FileSystemException('Source missing for rename', fromName);
    }
    final finalName = _findNonCollidingName(dir, toName);
    if (simulateRenameRefusalFallback) {
      // R63-7(b): write directly to finalName, read back & verify, delete .part
      dir[finalName] = Uint8List.fromList(bytes);
      final readBack = dir[finalName]!;
      if (readBack.length != bytes.length) {
        throw StateError('Fallback read-back mismatch');
      }
      dir.remove(fromName);
      return (finalName: finalName, usedFallback: true);
    }
    dir.remove(fromName);
    dir[finalName] = bytes;
    return (finalName: finalName, usedFallback: false);
  }

  @override
  Future<void> delete(
    BackupFolderRef ref,
    String subfolder,
    String name,
  ) async {
    _checkWritable(ref);
    _folders[ref.uriOrPath]?[subfolder]?.remove(name);
  }

  @override
  Future<void> shareFile(String filePath, String subject) async {
    sharedFiles.add((filePath: filePath, subject: subject));
  }

  @override
  Future<String?> saveAs({
    required Uint8List bytes,
    required String suggestedFileName,
    required String title,
  }) async {
    savedAsCalls.add((
      suggestedFileName: suggestedFileName,
      bytes: Uint8List.fromList(bytes),
    ));
    return 'C:\\FakeExports\\$suggestedFileName';
  }

  @override
  Future<String?> pickJsonFileContent() async => nextPickedJsonContent;

  String readJsonString(BackupFolderRef ref, String name) {
    final bytes = _folders[ref.uriOrPath]?['Backups']?[name] ??
        _folders[ref.uriOrPath]?['']?[name];
    if (bytes == null) throw StateError('Missing $name');
    return utf8.decode(bytes);
  }
}
