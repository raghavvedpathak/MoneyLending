import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import '../clock/clock.dart';
import '../domain/exceptions.dart';
import '../domain/photo_store.dart';
import '../platform/platform_interfaces.dart';
import 'photo_pipeline.dart';

/// `dart:io` implementation of [PhotoStore] operating over `<appDataDir>/images/`
/// (D30, D37, D87, D89, §4).
///
/// Sharded folders under [imagesRootPath]:
/// - `borrowers/yyyy-MM/` for borrower photos
/// - `ornaments/yyyy-MM/` for collateral item photos
/// - `thumbs/yyyy-MM/` for 256 px thumbnails (derived; legacy flat `thumbs/<name>` also supported)
class IoPhotoStore implements PhotoStore {
  @override
  final String imagesRootPath;

  final Future<Set<String>> Function()? loadReferencedPaths;
  final DiskSpaceService? diskSpaceService;
  final Random _random;
  final Map<String, Future<Uint8List?>> _pendingThumbs = {};

  static const int _photoFreeSpaceMarginBytes = 50 * 1024 * 1024; // 50 MB (D89)

  IoPhotoStore({
    required this.imagesRootPath,
    this.loadReferencedPaths,
    this.diskSpaceService,
    Random? random,
  }) : _random = random ?? Random.secure();

  static const _alphabet = 'abcdefghijklmnopqrstuvwxyz0123456789';

  String _random8Chars() {
    final buf = StringBuffer();
    for (int i = 0; i < 8; i++) {
      buf.write(_alphabet[_random.nextInt(_alphabet.length)]);
    }
    return buf.toString();
  }

  String _sanitizeOwnerId(String ownerDisplayId) {
    final cleaned =
        ownerDisplayId.trim().replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
    return cleaned.isEmpty ? 'IMG' : cleaned;
  }

  /// Generates a D37 file name: `<ownerDisplayId>_<8 random chars>.jpg`.
  String _generateFileName(String ownerDisplayId) {
    return '${_sanitizeOwnerId(ownerDisplayId)}_${_random8Chars()}.jpg';
  }

  /// Current local calendar month shard `yyyy-MM` from `Clock.today()` (D87).
  String _currentShardMonth() {
    final today = Clock.today();
    final y = today.year.toString().padLeft(4, '0');
    final m = today.month.toString().padLeft(2, '0');
    return '$y-$m';
  }

  String _normalizeRelative(String storedPath) {
    var norm = storedPath.trim().replaceAll('\\', '/');
    while (norm.startsWith('/')) {
      norm = norm.substring(1);
    }
    if (norm.startsWith('images/')) {
      norm = norm.substring('images/'.length);
    }
    if (norm.isEmpty || norm.contains('..') || p.isAbsolute(storedPath)) {
      throw ImageValidationException(
        'invalid_photo_path',
        'Invalid photo relative path: $storedPath',
      );
    }
    return norm;
  }

  Future<void> _ensureFreeSpaceForPhoto(int photoBytes) async {
    final service = diskSpaceService;
    if (service == null) return;
    await Directory(imagesRootPath).create(recursive: true);
    final available = await service.getFreeSpaceBytes(imagesRootPath);
    if (available == null) return;
    final required = photoBytes + _photoFreeSpaceMarginBytes;
    if (available < required) {
      throw InsufficientDiskSpaceException(
        requiredBytes: required,
        availableBytes: available,
      );
    }
  }

  Future<void> _ensureShardDirectories(PhotoFolder folder, String shard) async {
    await Directory(p.join(imagesRootPath, folder.dirName, shard))
        .create(recursive: true);
    await Directory(p.join(imagesRootPath, 'thumbs', shard))
        .create(recursive: true);
  }

  @override
  Future<SavedPhoto> save(
    Uint8List rawBytes, {
    required PhotoFolder folder,
    required String ownerDisplayId,
  }) async {
    // D89: Check free space BEFORE processing or writing anything.
    await _ensureFreeSpaceForPhoto(rawBytes.length);

    // Process (validate size/header <= 40 MP, EXIF bake, resize <= 1600/256, strip EXIF)
    // in a worker isolate via compute().
    final processed = await compute(processPhoto, rawBytes);

    final shard = _currentShardMonth();
    await _ensureShardDirectories(folder, shard);

    final fileName = _generateFileName(ownerDisplayId);
    final relativePath = '${folder.dirName}/$shard/$fileName';

    final fullFile = File(resolveFullPath(relativePath));
    final thumbFile = File(resolveThumbPath(relativePath));

    await fullFile.writeAsBytes(processed.fullJpeg, flush: true);
    await thumbFile.writeAsBytes(processed.thumbJpeg, flush: true);

    return SavedPhoto(relativePath);
  }

  @override
  Future<SavedPhoto> copy(
    String sourceRelativePath, {
    required PhotoFolder folder,
    required String ownerDisplayId,
  }) async {
    final normSource = _normalizeRelative(sourceRelativePath);
    final sourceFullFile = File(resolveFullPath(normSource));
    if (!await sourceFullFile.exists()) {
      throw ImageValidationException(
        'source_not_found',
        'Source photo not found: $sourceRelativePath',
      );
    }

    final sourceLen = await sourceFullFile.length();
    await _ensureFreeSpaceForPhoto(sourceLen);

    final shard = _currentShardMonth();
    await _ensureShardDirectories(folder, shard);

    final newFileName = _generateFileName(ownerDisplayId);
    final newRelativePath = '${folder.dirName}/$shard/$newFileName';

    final destFullFile = File(resolveFullPath(newRelativePath));
    final destThumbFile = File(resolveThumbPath(newRelativePath));

    await sourceFullFile.copy(destFullFile.path);

    final sourceThumbFile = File(resolveThumbPath(normSource));
    if (await sourceThumbFile.exists()) {
      await sourceThumbFile.copy(destThumbFile.path);
    } else {
      // Regenerate thumbnail from full JPEG if thumb was missing
      final fullBytes = await sourceFullFile.readAsBytes();
      final thumbBytes = await compute(generateThumbnailJpeg, fullBytes);
      await destThumbFile.writeAsBytes(thumbBytes, flush: true);
    }

    return SavedPhoto(newRelativePath);
  }

  @override
  String resolveFullPath(String relativePath) {
    final norm = _normalizeRelative(relativePath);
    final parts = norm.split('/');
    return p.joinAll([imagesRootPath, ...parts]);
  }

  @override
  String resolveThumbPath(String relativePath) {
    final norm = _normalizeRelative(relativePath);
    final thumbRel = SavedPhoto.thumbPathFor(norm);
    return p.joinAll([imagesRootPath, ...thumbRel.split('/')]);
  }

  @override
  Future<Uint8List?> readFullBytes(String relativePath) async {
    final file = File(resolveFullPath(relativePath));
    if (!await file.exists()) return null;
    return file.readAsBytes();
  }

  @override
  Future<Uint8List?> readThumbBytes(String relativePath) async {
    final file = File(resolveThumbPath(relativePath));
    if (!await file.exists()) return null;
    return file.readAsBytes();
  }

  @override
  Future<Uint8List?> ensureThumbnail(String relativePath) {
    final norm = _normalizeSafe(relativePath);
    if (norm == null) return Future.value(null);

    return _pendingThumbs.putIfAbsent(norm, () async {
      try {
        final thumbFile = File(resolveThumbPath(norm));
        if (await thumbFile.exists()) {
          final existing = await thumbFile.readAsBytes();
          if (existing.isNotEmpty) return existing;
        }

        final fullFile = File(resolveFullPath(norm));
        if (!await fullFile.exists()) return null;
        final fullBytes = await fullFile.readAsBytes();
        if (fullBytes.isEmpty) return null;

        final thumbBytes = await compute(generateThumbnailJpeg, fullBytes);
        await thumbFile.parent.create(recursive: true);

        final tempFile = File('${thumbFile.path}.tmp');
        await tempFile.writeAsBytes(thumbBytes, flush: true);
        if (await thumbFile.exists()) {
          await _deleteFileIfExists(thumbFile);
        }
        await tempFile.rename(thumbFile.path);
        return thumbBytes;
      } catch (_) {
        return null;
      } finally {
        unawaited(_pendingThumbs.remove(norm));
      }
    });
  }

  @override
  Future<void> clearAllFiles() async {
    for (final subDirName in [
      PhotoFolder.borrowers.dirName,
      PhotoFolder.ornaments.dirName,
      'thumbs',
    ]) {
      final dir = Directory(p.join(imagesRootPath, subDirName));
      if (!await dir.exists()) continue;
      await for (final entity
          in dir.list(recursive: true, followLinks: false)) {
        if (entity is File) {
          await _deleteFileIfExists(entity);
        }
      }
      // Clean empty yyyy-MM shard folders.
      await for (final entity in dir.list(followLinks: false)) {
        if (entity is Directory) {
          try {
            await entity.delete(recursive: true);
          } catch (_) {}
        }
      }
    }

    final rootDir = Directory(imagesRootPath);
    if (await rootDir.exists()) {
      await for (final entity in rootDir.list(followLinks: false)) {
        if (entity is File) {
          await _deleteFileIfExists(entity);
        }
      }
    }

    // Clear-all-data & Reset app also delete staging/safety artifacts beside images/ (Step 10)
    final appDataParent = rootDir.parent;
    for (final sideDirName in const ['images.prev', 'images.new', 'safety']) {
      final sideDir = Directory(p.join(appDataParent.path, sideDirName));
      if (await sideDir.exists()) {
        try {
          await sideDir.delete(recursive: true);
        } catch (_) {}
      }
    }
    final pendingMarker = File(p.join(appDataParent.path, 'restore.pending'));
    await _deleteFileIfExists(pendingMarker);
  }

  Future<void> _deleteFileIfExists(File file) async {
    for (int attempt = 0; attempt < 4; attempt++) {
      try {
        if (await file.exists()) {
          await file.delete();
        }
        return;
      } catch (_) {
        if (attempt < 3) {
          await Future<void>.delayed(const Duration(milliseconds: 50));
        }
        // Best-effort cleanup after retries; startup sweepOrphans catches any leftover files
      }
    }
  }

  @override
  Future<void> delete(String relativePath) async {
    if (relativePath.trim().isEmpty) return;
    final fullFile = File(resolveFullPath(relativePath));
    final thumbFile = File(resolveThumbPath(relativePath));
    await _deleteFileIfExists(fullFile);
    await _deleteFileIfExists(thumbFile);
  }

  @override
  Future<void> deleteMany(Iterable<String> relativePaths) async {
    for (final path in relativePaths) {
      await delete(path);
    }
  }

  @override
  Future<int> sweepOrphans({
    Set<String>? referencedRelativePaths,
    Duration minAge = const Duration(minutes: 10),
  }) async {
    // D43: sweepOrphans() NEVER runs while restore.pending exists.
    final appDataParent = Directory(imagesRootPath).parent;
    final pendingMarker = File(p.join(appDataParent.path, 'restore.pending'));
    if (await pendingMarker.exists()) {
      return 0;
    }

    final rawRefs = referencedRelativePaths ??
        (loadReferencedPaths != null
            ? await loadReferencedPaths!()
            : const <String>{});

    final liveRelativePaths = <String>{};
    final liveThumbFileNames = <String>{};

    for (final ref in rawRefs) {
      final norm = _normalizeSafe(ref);
      if (norm != null) {
        liveRelativePaths.add(norm);
        liveThumbFileNames.add(SavedPhoto.fileNameOf(norm));
      }
    }

    final nowMs = Clock.nowUtcEpoch();
    final cutoffAgeMs = minAge.inMilliseconds;
    int deletedCount = 0;

    // 1. Recurse into images/borrowers and images/ornaments (including yyyy-MM shards, D87)
    for (final folder in PhotoFolder.values) {
      final dir = Directory(p.join(imagesRootPath, folder.dirName));
      if (!await dir.exists()) continue;

      await for (final entity
          in dir.list(recursive: true, followLinks: false)) {
        if (entity is! File) continue;
        final relPath = p
            .relative(entity.path, from: imagesRootPath)
            .replaceAll('\\', '/');
        if (liveRelativePaths.contains(relPath)) continue;

        final stat = await entity.stat();
        final mtimeMs = stat.modified.toUtc().millisecondsSinceEpoch;
        if ((nowMs - mtimeMs) > cutoffAgeMs) {
          await _deleteFileIfExists(entity);
          deletedCount++;
        }
      }
    }

    // 2. Recurse into images/thumbs (matched by file name after last '/', D87)
    final thumbsDir = Directory(p.join(imagesRootPath, 'thumbs'));
    if (await thumbsDir.exists()) {
      await for (final entity
          in thumbsDir.list(recursive: true, followLinks: false)) {
        if (entity is! File) continue;
        final thumbName = p.basename(entity.path);
        if (liveThumbFileNames.contains(thumbName)) continue;

        final stat = await entity.stat();
        final mtimeMs = stat.modified.toUtc().millisecondsSinceEpoch;
        if ((nowMs - mtimeMs) > cutoffAgeMs) {
          await _deleteFileIfExists(entity);
          deletedCount++;
        }
      }
    }

    return deletedCount;
  }

  String? _normalizeSafe(String path) {
    try {
      return _normalizeRelative(path);
    } catch (_) {
      return null;
    }
  }
}
