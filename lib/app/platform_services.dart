import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/media/photo_pipeline.dart';
import '../core/platform/platform_interfaces.dart';
import '../core/platform/platform_providers.dart';
import '../platform/android/android_alert_service.dart';
import '../platform/android/android_app_lock_service.dart';
import '../platform/android/android_disk_space_service.dart';
import '../platform/android/android_file_exchange_service.dart';
import '../platform/android/android_notification_service.dart';
import '../platform/android/android_pdf_delivery_service.dart';
import '../platform/android/android_photo_picker_service.dart';
import '../platform/android/android_screen_security_service.dart';
import '../platform/shared/secure_storage_pin_store.dart';
import '../platform/windows/windows_alert_service.dart';
import '../platform/windows/windows_app_lock_service.dart';
import '../platform/windows/windows_disk_space_service.dart';
import '../platform/windows/windows_file_exchange_service.dart';
import '../platform/windows/windows_notification_service.dart';
import '../platform/windows/windows_pdf_delivery_service.dart';
import '../platform/windows/windows_photo_picker_service.dart';
import '../platform/windows/windows_screen_security_service.dart';

bool _platformServicesRegistered = false;

/// Binds platform-specific implementations (`lib/platform/android` vs
/// `lib/platform/windows`) into `core/platform` factories inside `lib/app/`.
void ensurePlatformServicesRegistered() {
  if (_platformServicesRegistered) return;
  _platformServicesRegistered = true;

  PlatformServiceRegistry.photoPickerFactory = () {
    if (Platform.isAndroid) {
      return AndroidPhotoPickerService();
    }
    return const WindowsPhotoPickerService();
  };

  PlatformServiceRegistry.screenSecurityFactory = () {
    if (Platform.isAndroid) {
      return const AndroidScreenSecurityService();
    }
    return const WindowsScreenSecurityService();
  };

  PlatformServiceRegistry.pdfDeliveryFactory = () {
    if (Platform.isAndroid) {
      return AndroidPdfDeliveryService();
    }
    return const WindowsPdfDeliveryService();
  };

  PlatformServiceRegistry.fileExchangeFactory = () {
    if (Platform.isAndroid) {
      return const AndroidFileExchangeService();
    }
    return const WindowsFileExchangeService();
  };

  PlatformServiceRegistry.appLockFactory = () {
    if (Platform.isAndroid) {
      return AndroidAppLockService();
    }
    return WindowsAppLockService();
  };

  PlatformServiceRegistry.pinSecureStorageFactory = () {
    return const SecureStoragePinStore();
  };

  PlatformServiceRegistry.notificationServiceFactory = () {
    if (Platform.isAndroid) {
      return AndroidNotificationService();
    }
    return WindowsNotificationService();
  };

  PlatformServiceRegistry.alertServiceFactory = (deps) {
    if (Platform.isAndroid) {
      final notif = deps.notificationService;
      return AndroidAlertService(
        notificationService:
            notif is AndroidNotificationService ? notif : null,
      );
    }
    return WindowsAlertService(deps: deps);
  };

  PlatformServiceRegistry.diskSpaceFactory = () {
    if (Platform.isAndroid) {
      return const AndroidDiskSpaceService();
    }
    return const WindowsDiskSpaceService();
  };
}

/// Calls [PhotoPickerService.retrieveLostPhoto] on Android at startup so any photo
/// captured right before an OS process kill is recovered and buffered cleanly (§Step 6.2).
Future<Uint8List?> recoverLostCameraPhoto({
  required PhotoPickerService picker,
  ProviderContainer? container,
  void Function(Uint8List bytes)? onRecovered,
}) async {
  if (!picker.canTakePhoto) return null;
  final rawBytes = await picker.retrieveLostPhoto();
  if (rawBytes == null || rawBytes.isEmpty) return null;

  final processed = await compute(processPhoto, rawBytes);
  if (container != null) {
    container
        .read(recoveredLostPhotoProvider.notifier)
        .setRecoveredPhoto(processed.fullJpeg);
  }
  onRecovered?.call(processed.fullJpeg);
  return processed.fullJpeg;
}
