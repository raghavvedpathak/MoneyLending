import 'dart:typed_data';

/// §1.4 Platform capability interfaces.
///
/// Features import ONLY these core interfaces.
/// Platform-specific implementations reside under `lib/platform/android`
/// and `lib/platform/windows`.

/// Storage location service: documents directory (Android) vs app support directory (Windows).
abstract interface class StoragePathsService {
  Future<String> getDatabaseDirectory();
  Future<String> getMediaDirectory();
  Future<String> getBackupDirectory();
}

/// Alert delivery: exact 10:00 alarm (Android) vs launch/resume/timer checks + toast (Windows).
abstract interface class AlertService {
  Future<void> scheduleDailyTenAmAlert();
  Future<void> cancelDailyAlert();
  Future<void> checkAndShowPendingAlerts();
}

/// PDF delivery: Share sheet (Android) vs Save As dialog + Open (Windows).
abstract interface class PdfDeliveryService {
  /// Delivers a PDF via Share sheet (Android, returns `null`) or Save As dialog
  /// (Windows, returns saved local path or `null` if cancelled).
  Future<String?> deliverPdf({
    required Uint8List pdfBytes,
    required String suggestedFileName,
    required String title,
  });

  /// Opens a saved local PDF file using the OS viewer (Windows).
  Future<bool> openPdfFile(String filePath);
}

/// Backup file export/import: Share + picker (Android) vs Save As + picker (Windows).
abstract interface class BackupFileService {
  Future<String?> pickBackupFile();
  Future<bool> saveOrShareBackup({
    required Uint8List backupBytes,
    required String suggestedFileName,
  });
}

/// Opaque persisted reference to a user-chosen backup folder (D38, R615-4).
/// On Windows this holds a directory path; on Android a persisted SAF tree URI.
class BackupFolderRef {
  final String uriOrPath;
  final String displayName;

  const BackupFolderRef({
    required this.uriOrPath,
    required this.displayName,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BackupFolderRef && other.uriOrPath == uriOrPath;

  @override
  int get hashCode => uriOrPath.hashCode;
}

/// Metadata for a file inside a backup folder (name + size in bytes).
class BackupFolderFileEntry {
  final String name;
  final int sizeBytes;

  const BackupFolderFileEntry({
    required this.name,
    required this.sizeBytes,
  });
}

/// Platform interface for all operations inside the user-chosen backup folder
/// plus single-file data-only sharing / Save As / JSON picking (R615-4, B-SPIKE-1).
///
/// BackupCoordinator, restore, and photo copy call ONLY this interface for
/// backup-folder paths and never touch `dart:io` directly for them.
abstract interface class FileExchangeService {
  Future<BackupFolderRef?> pickBackupFolder();
  Future<bool> isInsideAppData(BackupFolderRef ref);
  Future<List<BackupFolderFileEntry>> listFiles(
    BackupFolderRef ref,
    String subfolder,
  );
  Future<Uint8List> readBytes(
    BackupFolderRef ref,
    String subfolder,
    String name,
  );

  /// Writes [bytes] into [subfolder]/[name] without overwriting an existing file;
  /// returns the actual file name written.
  Future<String> writeBytes(
    BackupFolderRef ref,
    String subfolder,
    String name,
    Uint8List bytes,
  );

  /// Copies one local app file at [sourcePath] into [subfolder]/[name].
  Future<void> copyFromAppFile(
    BackupFolderRef ref,
    String subfolder,
    String name,
    String sourcePath,
  );

  /// Renames [fromName] -> [toName] inside [subfolder], reporting whether
  /// direct-write + read-back fallback was used (R63-7(b)).
  Future<({String finalName, bool usedFallback})> rename(
    BackupFolderRef ref,
    String subfolder,
    String fromName,
    String toName,
  );

  Future<void> delete(BackupFolderRef ref, String subfolder, String name);

  /// Shares a local temporary export JSON via OS share sheet (Android) and deletes temp.
  Future<void> shareFile(String filePath, String subject);

  /// Saves data-only JSON via Save As dialog (Windows); returns saved path or null if cancelled.
  Future<String?> saveAs({
    required Uint8List bytes,
    required String suggestedFileName,
    required String title,
  });

  /// Prompts the user to pick a JSON backup file to import and returns its raw text.
  Future<String?> pickJsonFileContent();
}

/// App lock: PIN or Biometric (Android) vs PIN or Windows Hello (Windows).
abstract interface class AppLockService {
  Future<bool> isBiometricAvailable();
  Future<bool> authenticateBiometric({required String reason});
  Future<bool> verifyPin(String enteredPin, String storedPinHash);
}

/// Device secure key-value store holding salted PIN hash and lockout state (§Step 10, D21).
abstract interface class PinSecureStorage {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
  Future<void> deleteAll();
}

/// Single-instance process guard (Windows: second launch focuses existing window).
abstract interface class SingleInstanceService {
  Future<bool> ensureSingleInstance();
}

/// Photo acquisition: Camera / photo picker (Android) vs file picker (Windows).
abstract interface class PhotoPickerService {
  bool get canTakePhoto;
  Future<Uint8List?> takePhoto();
  Future<Uint8List?> pickPhoto();

  /// Recovers a captured photo when Android terminated the app during camera capture (§Step 6.2).
  Future<Uint8List?> retrieveLostPhoto() async => null;
}

/// Alias matching Step 6.2 documentation wording.
typedef ImagePickerService = PhotoPickerService;

/// Window screenshot & Recents preview protection (Android FLAG_SECURE when app lock is enabled).
abstract interface class ScreenSecurityService {
  Future<void> setSecureScreenEnabled(bool enabled);
}
