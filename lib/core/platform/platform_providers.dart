import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'platform_interfaces.dart';

/// Registry allowing `lib/app/` to bind Android vs Windows platform implementations
/// at startup without `core/` or `features/` importing `lib/platform/` directly.
abstract final class PlatformServiceRegistry {
  static PhotoPickerService Function()? photoPickerFactory;
  static ScreenSecurityService Function()? screenSecurityFactory;
  static PdfDeliveryService Function()? pdfDeliveryFactory;
  static FileExchangeService Function()? fileExchangeFactory;
  static AppLockService Function()? appLockFactory;
  static PinSecureStorage Function()? pinSecureStorageFactory;
  static NotificationService Function()? notificationServiceFactory;
  static AlertService Function(AlertDependencies deps)? alertServiceFactory;
  static DiskSpaceService Function()? diskSpaceFactory;
}

class _UnregisteredPhotoPickerService implements PhotoPickerService {
  const _UnregisteredPhotoPickerService();

  @override
  bool get canTakePhoto => false;

  @override
  Future<Uint8List?> takePhoto() async => null;

  @override
  Future<Uint8List?> pickPhoto() async => null;

  @override
  Future<Uint8List?> retrieveLostPhoto() async => null;
}

class _NoopScreenSecurityService implements ScreenSecurityService {
  const _NoopScreenSecurityService();

  @override
  Future<void> setSecureScreenEnabled(bool enabled) async {}
}

class _NoopPdfDeliveryService implements PdfDeliveryService {
  const _NoopPdfDeliveryService();

  @override
  Future<String?> deliverPdf({
    required Uint8List pdfBytes,
    required String suggestedFileName,
    required String title,
  }) async =>
      null;

  @override
  Future<bool> openPdfFile(String filePath) async => false;
}

/// Overridable provider for photo acquisition in UI & widget tests.
final photoPickerServiceProvider = Provider<PhotoPickerService>((ref) {
  final factory = PlatformServiceRegistry.photoPickerFactory;
  if (factory != null) {
    return factory();
  }
  return const _UnregisteredPhotoPickerService();
});

/// Overridable provider controlling window screenshot / Recents preview protection.
final screenSecurityServiceProvider = Provider<ScreenSecurityService>((ref) {
  final factory = PlatformServiceRegistry.screenSecurityFactory;
  if (factory != null) {
    return factory();
  }
  return const _NoopScreenSecurityService();
});

/// Overridable provider delivering generated PDFs via Android Share or Windows Save As.
final pdfDeliveryServiceProvider = Provider<PdfDeliveryService>((ref) {
  final factory = PlatformServiceRegistry.pdfDeliveryFactory;
  if (factory != null) {
    return factory();
  }
  return const _NoopPdfDeliveryService();
});

class _UnregisteredFileExchangeService implements FileExchangeService {
  const _UnregisteredFileExchangeService();

  @override
  Future<BackupFolderRef?> resolveDefaultBackupFolder() async => null;

  @override
  Future<void> ensureLayout(BackupFolderRef ref) async {}

  @override
  Future<BackupFolderRef?> pickBackupFolder() async => null;

  @override
  Future<bool> isInsideAppData(BackupFolderRef ref) async => false;

  @override
  Future<List<BackupFolderFileEntry>> listFiles(
    BackupFolderRef ref,
    String subfolder,
  ) async =>
      const [];

  @override
  Future<List<String>> listSubfolders(
    BackupFolderRef ref,
    String subfolder,
  ) async =>
      const [];

  @override
  Future<void> copyToAppFile(
    BackupFolderRef ref,
    String subfolder,
    String name,
    String destPath,
  ) =>
      Future.error(StateError('FileExchangeService not registered'));

  @override
  Future<Uint8List> readBytes(
    BackupFolderRef ref,
    String subfolder,
    String name,
  ) =>
      Future.error(StateError('FileExchangeService not registered'));

  @override
  Future<String> writeBytes(
    BackupFolderRef ref,
    String subfolder,
    String name,
    Uint8List bytes,
  ) =>
      Future.error(StateError('FileExchangeService not registered'));

  @override
  Future<void> copyFromAppFile(
    BackupFolderRef ref,
    String subfolder,
    String name,
    String sourcePath,
  ) =>
      Future.error(StateError('FileExchangeService not registered'));

  @override
  Future<({String finalName, bool usedFallback})> rename(
    BackupFolderRef ref,
    String subfolder,
    String fromName,
    String toName,
  ) =>
      Future.error(StateError('FileExchangeService not registered'));

  @override
  Future<void> delete(BackupFolderRef ref, String subfolder, String name) async {}

  @override
  Future<void> shareFile(String filePath, String subject) async {}

  @override
  Future<String?> saveAs({
    required Uint8List bytes,
    required String suggestedFileName,
    required String title,
  }) async =>
      null;

  @override
  Future<String?> pickJsonFileContent() async => null;
}

class _NoopAppLockService implements AppLockService {
  const _NoopAppLockService();

  @override
  Future<bool> isBiometricAvailable() async => false;

  @override
  Future<bool> authenticateBiometric({required String reason}) async => false;

  @override
  Future<bool> verifyPin(String enteredPin, String storedPinHash) async => false;
}

/// Overridable provider performing SAF / Windows backup folder & JSON exchange.
final fileExchangeServiceProvider = Provider<FileExchangeService>((ref) {
  final factory = PlatformServiceRegistry.fileExchangeFactory;
  if (factory != null) {
    return factory();
  }
  return const _UnregisteredFileExchangeService();
});

/// Overridable provider for OS biometric / Windows Hello authentication.
final appLockServiceProvider = Provider<AppLockService>((ref) {
  final factory = PlatformServiceRegistry.appLockFactory;
  if (factory != null) {
    return factory();
  }
  return const _NoopAppLockService();
});

/// In-memory [PinSecureStorage] used in headless/unit tests when no platform
/// secure storage is bound.
class InMemoryPinSecureStorage implements PinSecureStorage {
  final Map<String, String> _data = {};

  @override
  Future<String?> read(String key) async => _data[key];

  @override
  Future<void> write(String key, String value) async {
    _data[key] = value;
  }

  @override
  Future<void> delete(String key) async {
    _data.remove(key);
  }

  @override
  Future<void> deleteAll() async {
    _data.clear();
  }
}

/// Overridable provider for salted PIN hash & lockout persistence (§Step 10, D21).
final pinSecureStorageProvider = Provider<PinSecureStorage>((ref) {
  final factory = PlatformServiceRegistry.pinSecureStorageFactory;
  if (factory != null) {
    return factory();
  }
  return InMemoryPinSecureStorage();
});

class _NoopNotificationService implements NotificationService {
  const _NoopNotificationService();

  @override
  Future<void> ensureChannels() async {}

  @override
  Future<bool> requestPermissionIfNeeded() async => false;

  @override
  Future<void> post(
    String channelId,
    int notificationId,
    String title,
    String body,
    String routePayload,
  ) async {}

  @override
  Future<void> cancel(int notificationId) async {}

  @override
  Future<String?> getInitialRoutePayload() async => null;

  @override
  void setRoutePayloadHandler(void Function(String payload)? handler) {}
}

/// Fallback no-op [AlertService] used in headless tests when no platform service is bound.
class NoopAlertService implements AlertService {
  const NoopAlertService();

  @override
  Future<void> initializeAlarmManager() async {}

  @override
  Future<void> scheduleDailyTenAmAlert() async {}

  @override
  Future<void> cancelDailyAlert() async {}

  @override
  Future<void> checkAndShowPendingAlerts() async {}

  @override
  Future<void> onAppResumed() async {}

  @override
  Future<bool> shouldPromptExactAlarmSettings() async => false;

  @override
  Future<void> openExactAlarmSettings() async {}
}

/// Overridable provider for OS-level backup status & daily overdue notifications (D65, D69).
final notificationServiceProvider = Provider<NotificationService>((ref) {
  final factory = PlatformServiceRegistry.notificationServiceFactory;
  if (factory != null) {
    return factory();
  }
  return const _NoopNotificationService();
});

class _NoopDiskSpaceService implements DiskSpaceService {
  const _NoopDiskSpaceService();

  @override
  Future<int?> getFreeSpaceBytes(String directoryPath) async => null;

  @override
  Future<int?> getBackupFolderFreeSpaceBytes(BackupFolderRef ref) async => null;
}

/// Overridable provider for OS free-space checks (D89, Step 10 Free-space guard).
final diskSpaceServiceProvider = Provider<DiskSpaceService>((ref) {
  final factory = PlatformServiceRegistry.diskSpaceFactory;
  if (factory != null) {
    return factory();
  }
  return const _NoopDiskSpaceService();
});

/// Holds processed JPEG bytes recovered at startup via Android `retrieveLostData()`
/// if the system killed the process while the camera was open (§Step 6.2).
class RecoveredLostPhotoNotifier extends Notifier<Uint8List?> {
  @override
  Uint8List? build() => null;

  void setRecoveredPhoto(Uint8List? bytes) {
    state = bytes;
  }

  Uint8List? consumeRecoveredPhoto() {
    final bytes = state;
    state = null;
    return bytes;
  }
}

final recoveredLostPhotoProvider =
    NotifierProvider<RecoveredLostPhotoNotifier, Uint8List?>(
  RecoveredLostPhotoNotifier.new,
);

/// Tracks whether the app lock overlay/state is currently locked (§Step 6.2 / Step 11).
class AppLockedNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void setLocked(bool locked) {
    state = locked;
  }
}

final appLockedProvider = NotifierProvider<AppLockedNotifier, bool>(
  AppLockedNotifier.new,
);
