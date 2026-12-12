import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:window_manager/window_manager.dart';

import '../../core/platform/platform_interfaces.dart';
import '../../core/ui/app_text.dart';

/// Windows implementation of [NotificationService] via `flutter_local_notifications`
/// (native Windows toast notifications, Step 11B).
class WindowsNotificationService implements NotificationService {
  WindowsNotificationService({FlutterLocalNotificationsPlugin? plugin})
      : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  static const String _appUserModelId = 'com.moneylending';
  static const String _windowsGuid = 'a8e7c1b4-3f20-4c9a-9f41-72b0f1c5d8e2';

  final FlutterLocalNotificationsPlugin _plugin;
  bool _initialized = false;
  void Function(String payload)? _onRoutePayload;

  Future<void> _ensureInitialized() async {
    if (_initialized) return;
    _initialized = true;
    try {
      await _plugin.initialize(
        settings: const InitializationSettings(
          windows: WindowsInitializationSettings(
            appName: AppText.appName,
            appUserModelId: _appUserModelId,
            guid: _windowsGuid,
          ),
        ),
        onDidReceiveNotificationResponse: (response) {
          unawaited(_handleNotificationTap(response.payload));
        },
      );
    } on Object {
      // Headless tests or unsupported Windows builds fall back cleanly to in-app banners.
    }
  }

  Future<void> _handleNotificationTap(String? payload) async {
    try {
      await windowManager.show();
      await windowManager.focus();
    } on Object {
      // Ignore if window_manager channel unavailable.
    }
    if (payload != null && payload.isNotEmpty) {
      _onRoutePayload?.call(payload);
    }
  }

  @override
  Future<void> ensureChannels() async {
    await _ensureInitialized();
  }

  @override
  Future<bool> requestPermissionIfNeeded() async => true;

  @override
  Future<void> post(
    String channelId,
    int notificationId,
    String title,
    String body,
    String routePayload,
  ) async {
    await _ensureInitialized();
    try {
      await _plugin.show(
        id: notificationId,
        title: title,
        body: body,
        notificationDetails: const NotificationDetails(
          windows: WindowsNotificationDetails(),
        ),
        payload: routePayload,
      );
    } on Object catch (e) {
      debugPrint('WindowsNotificationService.post skipped: $e');
    }
  }

  @override
  Future<void> cancel(int notificationId) async {
    try {
      await _plugin.cancel(id: notificationId);
    } on Object {
      // Ignore if unavailable.
    }
  }

  @override
  Future<String?> getInitialRoutePayload() async {
    await _ensureInitialized();
    try {
      final details = await _plugin.getNotificationAppLaunchDetails();
      if (details != null && details.didNotificationLaunchApp) {
        final payload = details.notificationResponse?.payload;
        if (payload != null && payload.isNotEmpty) {
          return payload;
        }
      }
    } on Object {
      // Ignore in headless tests.
    }
    return null;
  }

  @override
  void setRoutePayloadHandler(void Function(String payload)? handler) {
    _onRoutePayload = handler;
  }
}
