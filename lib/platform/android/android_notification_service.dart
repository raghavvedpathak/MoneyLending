import 'dart:ui' show Color;

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../../core/platform/platform_interfaces.dart';
import '../../core/ui/app_text.dart';

/// Android implementation of [NotificationService] using `flutter_local_notifications`
/// with 3 Rev 6.32 channels (alerts, silent backup, high-priority backup failure).
class AndroidNotificationService implements NotificationService {
  AndroidNotificationService({FlutterLocalNotificationsPlugin? plugin})
      : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  bool _initialized = false;
  void Function(String payload)? _onRoutePayload;

  static const String _smallIconName = 'ic_stat_moneylending';
  static const String _largeIconName = 'ic_notif_logo';
  static const Color _brandAccentColor = Color(0xFFFF671F);

  static const _alertsChannel = AndroidNotificationChannel(
    AppNotificationChannels.alerts,
    AppText.notifChannelAlertsName,
    description: 'Daily overdue and collateral risk notifications',
    importance: Importance.defaultImportance,
  );

  static const _backupChannel = AndroidNotificationChannel(
    AppNotificationChannels.backup,
    AppText.notifChannelBackupName,
    description: 'Silent automatic backup confirmations',
    importance: Importance.low,
    playSound: false,
    enableVibration: false,
  );

  static const _backupFailedChannel = AndroidNotificationChannel(
    AppNotificationChannels.backupFailed,
    AppText.notifChannelBackupFailedName,
    description: 'Alerts when an automatic backup fails',
    importance: Importance.high,
  );

  Future<void> _ensureInitialized() async {
    if (_initialized) return;
    _initialized = true;
    try {
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings(_smallIconName),
        ),
        onDidReceiveNotificationResponse: (response) {
          final payload = response.payload;
          if (payload != null && payload.isNotEmpty) {
            _onRoutePayload?.call(payload);
          }
        },
      );
    } on Object {
      // Non-fatal in headless test bindings lacking native channels.
    }
  }

  @override
  Future<void> ensureChannels() async {
    await _ensureInitialized();
    try {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      if (android == null) return;
      await android.createNotificationChannel(_alertsChannel);
      await android.createNotificationChannel(_backupChannel);
      await android.createNotificationChannel(_backupFailedChannel);
    } on Object {
      // Ignore if running outside Android runtime.
    }
  }

  @override
  Future<bool> requestPermissionIfNeeded() async {
    await _ensureInitialized();
    try {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      return await android?.requestNotificationsPermission() ?? false;
    } on Object {
      return false;
    }
  }

  /// Checks Android 12+ `SCHEDULE_EXACT_ALARM` permission state (Step 11A).
  Future<bool> canScheduleExactAlarms() async {
    await _ensureInitialized();
    try {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      return await android?.canScheduleExactNotifications() ?? false;
    } on Object {
      return false;
    }
  }

  AndroidNotificationDetails _buildAndroidDetails({
    required String channelId,
    required String title,
    required String body,
  }) {
    final style = BigTextStyleInformation(body, contentTitle: title);
    const largeIcon = DrawableResourceAndroidBitmap(_largeIconName);
    return switch (channelId) {
      AppNotificationChannels.backup => AndroidNotificationDetails(
          AppNotificationChannels.backup,
          AppText.notifChannelBackupName,
          channelDescription: 'Silent automatic backup confirmations',
          importance: Importance.low,
          priority: Priority.low,
          playSound: false,
          enableVibration: false,
          icon: _smallIconName,
          color: _brandAccentColor,
          largeIcon: largeIcon,
          styleInformation: style,
          category: AndroidNotificationCategory.status,
        ),
      AppNotificationChannels.backupFailed => AndroidNotificationDetails(
          AppNotificationChannels.backupFailed,
          AppText.notifChannelBackupFailedName,
          channelDescription: 'Alerts when an automatic backup fails',
          importance: Importance.high,
          priority: Priority.high,
          icon: _smallIconName,
          color: _brandAccentColor,
          largeIcon: largeIcon,
          styleInformation: style,
          category: AndroidNotificationCategory.error,
        ),
      _ => AndroidNotificationDetails(
          AppNotificationChannels.alerts,
          AppText.notifChannelAlertsName,
          channelDescription: 'Daily overdue and collateral risk notifications',
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
          icon: _smallIconName,
          color: _brandAccentColor,
          largeIcon: largeIcon,
          styleInformation: style,
          category: AndroidNotificationCategory.reminder,
        ),
    };
  }

  @override
  Future<void> post(
    String channelId,
    int notificationId,
    String title,
    String body,
    String routePayload,
  ) async {
    await ensureChannels();
    final androidDetails = _buildAndroidDetails(
      channelId: channelId,
      title: title,
      body: body,
    );

    try {
      await _plugin.show(
        id: notificationId,
        title: title,
        body: body,
        notificationDetails: NotificationDetails(android: androidDetails),
        payload: routePayload,
      );
    } on Object catch (e) {
      debugPrint('AndroidNotificationService.post failed: $e');
    }
  }

  @override
  Future<void> cancel(int notificationId) async {
    try {
      await _plugin.cancel(id: notificationId);
    } on Object {
      // Non-fatal in headless test environments.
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
