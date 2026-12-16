import 'dart:typed_data';

/// Folders under the app-private `images/` directory (§4, D37, D87).
enum PhotoFolder {
  borrowers('borrowers'),
  ornaments('ornaments');

  final String dirName;
  const PhotoFolder(this.dirName);
}

/// A persisted photo reference produced by [PhotoStore.save] or [PhotoStore.copy].
///
/// Repositories accept only saved references, never raw image bytes.
/// [relativePath] is always relative to `images/` with a monthly `yyyy-MM` shard
/// (e.g. `borrowers/2026-12/CUST26-27-01_a1b2c3d4.jpg`, D87).
/// Thumbnails have no database column; their path is always `thumbs/` plus the
/// part after `borrowers/` or `ornaments/`.
class SavedPhoto {
  final String relativePath;

  const SavedPhoto(this.relativePath);

  /// The file name (the part after the last `/`).
  String get fileName => fileNameOf(relativePath);

  /// The `yyyy-MM` shard folder if present, else `null` (legacy flat path).
  String? get shardMonth => shardOf(relativePath);

  /// Derived thumbnail path relative to `images/` (`thumbs/<yyyy-MM>/<fileName>` or `thumbs/<fileName>`).
  String get thumbRelativePath => thumbPathFor(relativePath);

  static final RegExp _shardMonthRegex = RegExp(r'^\d{4}-(0[1-9]|1[0-2])$');
  static final RegExp _d37FileNameRegex = RegExp(r'^[A-Za-z0-9_-]+\.jpg$');

  /// Returns true when [segment] is a valid `yyyy-MM` shard folder name (D87).
  static bool isValidShardMonth(String segment) =>
      _shardMonthRegex.hasMatch(segment);

  /// Extracts the file name after the last `/` (or full string if no `/`).
  static String fileNameOf(String storedPath) {
    final normalized = storedPath.replaceAll('\\', '/');
    final idx = normalized.lastIndexOf('/');
    return idx == -1 ? normalized : normalized.substring(idx + 1);
  }

  /// Extracts the path segment(s) after `borrowers/` or `ornaments/` (D87).
  /// Example: `borrowers/2026-12/abc.jpg` -> `2026-12/abc.jpg`;
  /// legacy `borrowers/abc.jpg` -> `abc.jpg`.
  static String subPathAfterFolder(String storedPath) {
    var norm = storedPath.trim().replaceAll('\\', '/');
    while (norm.startsWith('/')) {
      norm = norm.substring(1);
    }
    if (norm.startsWith('images/')) {
      norm = norm.substring('images/'.length);
    }
    for (final folder in PhotoFolder.values) {
      final prefix = '${folder.dirName}/';
      if (norm.startsWith(prefix)) {
        return norm.substring(prefix.length);
      }
    }
    return fileNameOf(norm);
  }

  /// Extracts the `yyyy-MM` shard from [storedPath] if present, else `null`.
  static String? shardOf(String storedPath) {
    final sub = subPathAfterFolder(storedPath);
    final idx = sub.indexOf('/');
    if (idx == -1) return null;
    final candidate = sub.substring(0, idx);
    return isValidShardMonth(candidate) ? candidate : null;
  }

  /// Derives the thumbnail path relative to `images/` for any stored path (D87, Step 6.2).
  static String thumbPathFor(String storedPath) {
    return 'thumbs/${subPathAfterFolder(storedPath)}';
  }

  /// Validates a bare file name against D37:
  /// letters, digits, dash and underscore, one dot, `.jpg`, no separators, no `..`.
  static bool isValidD37FileName(String fileName) {
    if (fileName.contains('/') ||
        fileName.contains('\\') ||
        fileName.contains('..')) {
      return false;
    }
    return _d37FileNameRegex.hasMatch(fileName);
  }

  /// Normalizes a relative backup photo reference against the D37 + D87 rules:
  /// - `borrowers/<yyyy-MM>/<name>.jpg` or `ornaments/<yyyy-MM>/<name>.jpg` (sharded, D87)
  /// - `borrowers/<name>.jpg` or `ornaments/<name>.jpg` (legacy flat)
  /// - `<yyyy-MM>/<name>.jpg` or `<name>.jpg` when [defaultFolder] is provided
  ///
  /// Rejects invalid shard names (anything other than `yyyy-MM`), `..`, backslashes,
  /// leading `/`, or extra path separators. Returns `null` if invalid.
  static String? parseD37BackupPath(
    String rawPath, {
    PhotoFolder? defaultFolder,
  }) {
    final trimmed = rawPath.trim();
    if (trimmed.isEmpty ||
        trimmed.contains('..') ||
        trimmed.contains('\\') ||
        trimmed.startsWith('/')) {
      return null;
    }
    final segments = trimmed.split('/');
    if (segments.length == 1) {
      if (defaultFolder == null || !isValidD37FileName(segments[0])) {
        return null;
      }
      return '${defaultFolder.dirName}/${segments[0]}';
    }
    if (segments.length == 2) {
      final first = segments[0];
      final second = segments[1];
      if (!isValidD37FileName(second)) return null;
      if (first == PhotoFolder.borrowers.dirName ||
          first == PhotoFolder.ornaments.dirName) {
        return '$first/$second';
      }
      if (defaultFolder != null && isValidShardMonth(first)) {
        return '${defaultFolder.dirName}/$first/$second';
      }
      return null;
    }
    if (segments.length == 3) {
      final folder = segments[0];
      final shard = segments[1];
      final name = segments[2];
      if ((folder == PhotoFolder.borrowers.dirName ||
              folder == PhotoFolder.ornaments.dirName) &&
          isValidShardMonth(shard) &&
          isValidD37FileName(name)) {
        return '$folder/$shard/$name';
      }
    }
    return null;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SavedPhoto && other.relativePath == relativePath;

  @override
  int get hashCode => relativePath.hashCode;

  @override
  String toString() => 'SavedPhoto($relativePath)';
}

/// Core PhotoStore interface (D30, D37, D87, D89, §4).
///
/// Concrete implementation in `core/media/io_photo_store.dart` operates strictly
/// over one app-private `images/` folder in app data (never gallery or Downloads).
abstract interface class PhotoStore {
  /// Root directory path of `images/`.
  String get imagesRootPath;

  /// Validates, checks free space (D89), decodes/strips EXIF, resizes, encodes
  /// full + thumb JPEGs, and writes them under D37/D87 sharded names BEFORE the DB tx.
  Future<SavedPhoto> save(
    Uint8List rawBytes, {
    required PhotoFolder folder,
    required String ownerDisplayId,
  });

  /// Copies an existing stored photo (both full and thumbnail) to a new D37/D87 file
  /// so deleting either item never affects the other.
  Future<SavedPhoto> copy(
    String sourceRelativePath, {
    required PhotoFolder folder,
    required String ownerDisplayId,
  });

  /// Reads full photo bytes for [relativePath], or null if missing.
  Future<Uint8List?> readFullBytes(String relativePath);

  /// Reads thumbnail bytes for [relativePath], or null if missing.
  Future<Uint8List?> readThumbBytes(String relativePath);

  /// Ensures a 256 px cached thumbnail exists under `images/thumbs/<shard>/<fileName>`,
  /// generating it from the full photo inside `compute()` if missing (e.g. after restore).
  /// Writes no database row and never changes `dataRevision` (Step 6.2, D87).
  Future<Uint8List?> ensureThumbnail(String relativePath);

  /// Deletes all files under `images/` (`borrowers/`, `ornaments/`, `thumbs/`).
  /// Used strictly after database commit on Clear-all-data and Reset app.
  Future<void> clearAllFiles();

  /// Resolves absolute path for a stored full photo path (relative to `images/`).
  String resolveFullPath(String relativePath);

  /// Resolves absolute path for the derived thumbnail in `images/thumbs/`.
  String resolveThumbPath(String relativePath);

  /// Deletes the full photo and its derived thumbnail. Missing files are ignored.
  Future<void> delete(String relativePath);

  /// Deletes multiple photos and their derived thumbnails.
  Future<void> deleteMany(Iterable<String> relativePaths);

  /// Startup sweep of unreferenced files older than [minAge] (default 10 minutes),
  /// recursing into `yyyy-MM` monthly shards (D87).
  /// Matches thumbnails by the file name after the last `/` of any live photo path.
  /// Returns the count of deleted files.
  Future<int> sweepOrphans({
    Set<String>? referencedRelativePaths,
    Duration minAge = const Duration(minutes: 10),
  });
}
