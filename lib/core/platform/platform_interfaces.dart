import 'dart:typed_data';

import '../domain/repositories.dart';

/// §1.4 Platform capability interfaces.
///
/// Features import ONLY these core interfaces.
/// Platform-specific implementations reside under `lib/platform/android`
/// and `lib/platform/windows`.

/// Alert delivery: exact 10:00 alarm (Android) vs launch/resume/timer checks + toast (Windows).
abstract interface class AlertService {
  Future<void> initializeAlarmManager();
  Future<void> scheduleDailyTenAmAlert();
  Future<void> cancelDailyAlert();
  Future<void> checkAndShowPendingAlerts();
  Future<void> onAppResumed();
  Future<bool> shouldPromptExactAlarmSettings();
  Future<void> openExactAlarmSettings();
}

/// Core dependencies injected into [PlatformServiceRegistry.alertServiceFactory]
/// inside `lib/core/data/providers/` so platform alert implementations run daily
/// checks without circular imports.
class AlertDependencies {
  const AlertDependencies({
    required this.recordRepository,
    required this.itemRateRepository,
    required this.settingsRepository,
    required this.borrowerRepository,
    required this.lenderRepository,
    required this.notificationService,
  });

  final RecordRepository recordRepository;
  final ItemRateRepository itemRateRepository;
  final SettingsRepository settingsRepository;
  final BorrowerRepository borrowerRepository;
  final LenderRepository lenderRepository;
  final NotificationService notificationService;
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
  /// Returns the platform default backup folder (`Documents\MoneyLending` on Windows;
  /// `null` on Android, where the user grants Documents once via SAF) (D64).
  Future<BackupFolderRef?> resolveDefaultBackupFolder();

  /// Ensures `MoneyLending`, `Backups/`, `Photos/borrowers/`, and `Photos/ornaments/`
  /// exist inside [ref], creating any missing/deleted sub-folders (D64).
  Future<void> ensureLayout(BackupFolderRef ref);

  Future<BackupFolderRef?> pickBackupFolder();
  Future<bool> isInsideAppData(BackupFolderRef ref);
  Future<List<BackupFolderFileEntry>> listFiles(
    BackupFolderRef ref,
    String subfolder,
  );

  /// Lists immediate child directory names inside [subfolder] (e.g., `yyyy-MM` shards, D87).
  Future<List<String>> listSubfolders(
    BackupFolderRef ref,
    String subfolder,
  );

  /// Streams one file from [subfolder]/[name] to a local app-private [destPath] (D86).
  Future<void> copyToAppFile(
    BackupFolderRef ref,
    String subfolder,
    String name,
    String destPath,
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

/// Window screenshot & Recents preview protection (Android `FLAG_SECURE`: always on in release builds per D91; respects app lock otherwise).
abstract interface class ScreenSecurityService {
  Future<void> setSecureScreenEnabled(bool enabled);
}

/// Canonical notification channel IDs (D65, D69, Step 11).
abstract final class AppNotificationChannels {
  static const String alerts = 'moneylending_alerts';
  @Deprecated('Removed in Rev 6.30 D80 — delete after Phase 10 cleanup')
  static const String overshoot = 'moneylending_overshoot';
  static const String backup = 'moneylending_backup';
  static const String backupFailed = 'moneylending_backup_failed';
}

/// Canonical notification IDs (D65, D69, Step 11).
abstract final class AppNotificationIds {
  static const int backupSuccess = 2001;
  static const int backupFailed = 2002;
  static const int overdueGroupSummary = 3000;
  static const int overdueBase = 3001;
  @Deprecated('Removed in Rev 6.30 D80 — delete after Phase 10 cleanup')
  static const int overshootGroupSummary = 4000;
  @Deprecated('Removed in Rev 6.30 D80 — delete after Phase 10 cleanup')
  static const int overshootBase = 4001;
}

/// Platform notification interface declared in core (D65, D69, Step 11).
/// Implemented under `lib/platform/android` and `lib/platform/windows`.
/// Both `BackupCoordinator` and Step 11 daily checks post ONLY through this interface.
abstract interface class NotificationService {
  Future<void> ensureChannels();
  Future<bool> requestPermissionIfNeeded();
  Future<void> post(
    String channelId,
    int notificationId,
    String title,
    String body,
    String routePayload,
  );
  Future<void> cancel(int notificationId);
  Future<String?> getInitialRoutePayload();
  void setRoutePayloadHandler(void Function(String payload)? handler);
}

/// Platform free-space check service (D89, Step 10 Free-space guard).
/// Android implements via `StatFs` MethodChannel; Windows via `win32` `GetDiskFreeSpaceEx`.
/// Returns `null` only if the platform cannot report free space.
abstract interface class DiskSpaceService {
  Future<int?> getFreeSpaceBytes(String directoryPath);
  Future<int?> getBackupFolderFreeSpaceBytes(BackupFolderRef ref);
}
