import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/domain/exceptions.dart';
import '../../core/platform/platform_interfaces.dart';
import '../../core/ui/app_text.dart';

/// Android Storage Access Framework (SAF) + Share sheet implementation of
/// [FileExchangeService] (B-SPIKE-1, D64, D78, D86, D87).
///
/// Never requests broad storage permissions; uses `com.moneylending/saf_backup`
/// MethodChannel for persisted `ACTION_OPEN_DOCUMENT_TREE` backup folders,
/// `file_picker` for single JSON import, and `share_plus` for data-only share.
class AndroidFileExchangeService implements FileExchangeService {
  static const MethodChannel _safChannel =
      MethodChannel('com.moneylending/saf_backup');

  const AndroidFileExchangeService();

  @override
  Future<BackupFolderRef?> resolveDefaultBackupFolder() async => null;

  @override
  Future<void> ensureLayout(BackupFolderRef ref) async {
    await _safChannel.invokeMethod<void>(
      'ensureLayout',
      {'treeUri': ref.uriOrPath},
    );
  }

  @override
  Future<BackupFolderRef?> pickBackupFolder() async {
    final res =
        await _safChannel.invokeMapMethod<String, dynamic>('pickBackupFolder');
    if (res == null) return null;
    final uri = res['uri'] as String?;
    if (uri == null || uri.isEmpty) return null;

    // D78 / B-SPIKE-1(e): reject any tree other than Documents or Documents/MoneyLending.
    final isValidDocuments = res['isValidDocumentsFolder'] as bool? ?? true;
    if (!isValidDocuments) {
      throw const BackupFolderException('not_documents_folder');
    }

    return BackupFolderRef(
      uriOrPath: uri,
      displayName: (res['displayName'] as String?) ?? AppText.backupFolderLabel,
    );
  }

  @override
  Future<bool> isInsideAppData(BackupFolderRef ref) async {
    final inside = await _safChannel.invokeMethod<bool>(
      'isInsideAppData',
      {'treeUri': ref.uriOrPath},
    );
    return inside ?? false;
  }

  @override
  Future<List<BackupFolderFileEntry>> listFiles(
    BackupFolderRef ref,
    String subfolder,
  ) async {
    final rawList = await _safChannel.invokeListMethod<dynamic>(
      'listFiles',
      {'treeUri': ref.uriOrPath, 'subfolder': subfolder},
    );
    if (rawList == null) return const [];
    return [
      for (final item in rawList)
        if (item is Map)
          BackupFolderFileEntry(
            name: item['name'] as String,
            sizeBytes: (item['sizeBytes'] as num?)?.toInt() ?? 0,
          ),
    ];
  }

  @override
  Future<List<String>> listSubfolders(
    BackupFolderRef ref,
    String subfolder,
  ) async {
    final rawList = await _safChannel.invokeListMethod<String>(
      'listSubfolders',
      {'treeUri': ref.uriOrPath, 'subfolder': subfolder},
    );
    return rawList ?? const [];
  }

  @override
  Future<void> copyToAppFile(
    BackupFolderRef ref,
    String subfolder,
    String name,
    String destPath,
  ) async {
    await _safChannel.invokeMethod<void>(
      'copyToAppFile',
      {
        'treeUri': ref.uriOrPath,
        'subfolder': subfolder,
        'name': name,
        'destPath': destPath,
      },
    );
  }

  @override
  Future<Uint8List> readBytes(
    BackupFolderRef ref,
    String subfolder,
    String name,
  ) async {
    final bytes = await _safChannel.invokeMethod<Uint8List>(
      'readBytes',
      {'treeUri': ref.uriOrPath, 'subfolder': subfolder, 'name': name},
    );
    if (bytes == null) {
      throw StateError('Failed to read $subfolder/$name from SAF tree');
    }
    return bytes;
  }

  @override
  Future<String> writeBytes(
    BackupFolderRef ref,
    String subfolder,
    String name,
    Uint8List bytes,
  ) async {
    final finalName = await _safChannel.invokeMethod<String>(
      'writeBytes',
      {
        'treeUri': ref.uriOrPath,
        'subfolder': subfolder,
        'name': name,
        'bytes': bytes,
      },
    );
    return finalName ?? name;
  }

  @override
  Future<void> copyFromAppFile(
    BackupFolderRef ref,
    String subfolder,
    String name,
    String sourcePath,
  ) async {
    await _safChannel.invokeMethod<void>(
      'copyFromAppFile',
      {
        'treeUri': ref.uriOrPath,
        'subfolder': subfolder,
        'name': name,
        'sourcePath': sourcePath,
      },
    );
  }

  @override
  Future<({String finalName, bool usedFallback})> rename(
    BackupFolderRef ref,
    String subfolder,
    String fromName,
    String toName,
  ) async {
    final res = await _safChannel.invokeMapMethod<String, dynamic>(
      'rename',
      {
        'treeUri': ref.uriOrPath,
        'subfolder': subfolder,
        'fromName': fromName,
        'toName': toName,
      },
    );
    return (
      finalName: (res?['finalName'] as String?) ?? toName,
      usedFallback: (res?['usedFallback'] as bool?) ?? false,
    );
  }

  @override
  Future<void> delete(
    BackupFolderRef ref,
    String subfolder,
    String name,
  ) async {
    await _safChannel.invokeMethod<void>(
      'delete',
      {'treeUri': ref.uriOrPath, 'subfolder': subfolder, 'name': name},
    );
  }

  @override
  Future<void> shareFile(String filePath, String subject) async {
    final file = File(filePath);
    try {
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'application/json')],
          subject: subject,
        ),
      );
    } finally {
      try {
        if (await file.exists()) {
          await file.delete();
        }
      } catch (_) {}
    }
  }

  @override
  Future<String?> saveAs({
    required Uint8List bytes,
    required String suggestedFileName,
    required String title,
  }) async =>
      null;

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
