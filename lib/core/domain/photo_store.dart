import 'dart:typed_data';

/// Folders under the app-private `images/` directory (§4, D37).
enum PhotoFolder {
  borrowers('borrowers'),
  ornaments('ornaments');

  final String dirName;
  const PhotoFolder(this.dirName);
}

/// A persisted photo reference produced by [PhotoStore.save] or [PhotoStore.copy].
///
/// Repositories accept only saved references, never raw image bytes.
/// [relativePath] is always relative to `images/` (e.g. `borrowers/CUST26-27-01_a1b2c3d4.jpg`).
/// Thumbnails have no database column; their path is always `thumbs/<fileName>`.
class SavedPhoto {
  final String relativePath;

  const SavedPhoto(this.relativePath);

  /// The file name (the part after the last `/`, R614-10).
  String get fileName => fileNameOf(relativePath);

  /// Derived thumbnail path relative to `images/` (`thumbs/<fileName>`).
  String get thumbRelativePath => thumbPathFor(relativePath);

  /// Extracts the file name after the last `/` (or full string if no `/`).
  static String fileNameOf(String storedPath) {
    final normalized = storedPath.replaceAll('\\', '/');
    final idx = normalized.lastIndexOf('/');
    return idx == -1 ? normalized : normalized.substring(idx + 1);
  }

  /// Derives the thumbnail path relative to `images/` for any stored path (R614-10).
  static String thumbPathFor(String storedPath) {
    return 'thumbs/${fileNameOf(storedPath)}';
  }

  static final RegExp _d37FileNameRegex = RegExp(r'^[A-Za-z0-9_-]+\.jpg$');

  /// Validates a bare file name against D37 / R61-1:
  /// letters, digits, dash and underscore, one dot, `.jpg`, no separators, no `..`.
  static bool isValidD37FileName(String fileName) {
    if (fileName.contains('/') ||
        fileName.contains('\\') ||
        fileName.contains('..')) {
      return false;
    }
    return _d37FileNameRegex.hasMatch(fileName);
  }

  /// Normalizes a relative backup photo reference (`borrowers/<name>.jpg` or
  /// `ornaments/<name>.jpg` or bare `<name>.jpg` with [defaultFolder]) after
  /// strict D37 / R61-1 checks. Returns `null` if invalid.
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
      final folder = segments[0];
      final name = segments[1];
      if ((folder == PhotoFolder.borrowers.dirName ||
              folder == PhotoFolder.ornaments.dirName) &&
          isValidD37FileName(name)) {
        return '$folder/$name';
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

/// Core PhotoStore interface (D30, D37, §4).
///
/// Concrete implementation in `core/media/io_photo_store.dart` operates strictly
/// over one app-private `images/` folder in app data (never gallery or Downloads).
abstract interface class PhotoStore {
  /// Root directory path of `images/`.
  String get imagesRootPath;

  /// Validates, decodes/strips EXIF, resizes, encodes full + thumb JPEGs,
  /// and writes them under D37 names BEFORE the database transaction.
  Future<SavedPhoto> save(
    Uint8List rawBytes, {
    required PhotoFolder folder,
    required String ownerDisplayId,
  });

  /// Copies an existing stored photo (both full and thumbnail) to a new D37 file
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

  /// Ensures a 256 px cached thumbnail exists under `images/thumbs/<fileName>`,
  /// generating it from the full photo inside `compute()` if missing (e.g. after restore).
  /// Writes no database row and never changes `dataRevision` (§Step 6.2).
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

  /// Startup sweep of unreferenced files older than [minAge] (default 10 minutes).
  ///
  /// Matches thumbnails by the part after the last `/` of any live photo path (R614-10).
  /// Returns the count of deleted files.
  Future<int> sweepOrphans({
    Set<String>? referencedRelativePaths,
    Duration minAge = const Duration(minutes: 10),
  });
}
