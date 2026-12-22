import 'dart:io';
import 'dart:ui' show Color;

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:money_lending/core/platform/platform_interfaces.dart';
import 'package:money_lending/platform/android/android_notification_service.dart';

class _MockFlutterLocalNotificationsPlugin extends Mock
    implements FlutterLocalNotificationsPlugin {}

void main() {
  setUpAll(() {
    registerFallbackValue(
      const InitializationSettings(
        android: AndroidInitializationSettings('ic_stat_moneylending'),
      ),
    );
    registerFallbackValue(const NotificationDetails());
  });

  test(
    'Android notification drawable assets (monochrome small icon + rounded large logo) exist',
    () {
      final smallIcon = File(
        'android/app/src/main/res/drawable/ic_stat_moneylending.xml',
      );
      final largeIcon = File(
        'android/app/src/main/res/drawable-nodpi/ic_notif_logo.png',
      );
      expect(smallIcon.existsSync(), isTrue);
      expect(largeIcon.existsSync(), isTrue);
      expect(largeIcon.lengthSync(), greaterThan(1000));
    },
  );

  test(
    'AndroidNotificationService uses monochrome small icon, rounded large logo, brand tint, and BigTextStyleInformation on all 3 channels',
    () async {
      final plugin = _MockFlutterLocalNotificationsPlugin();
      when(
        () => plugin.initialize(
          settings: any(named: 'settings'),
          onDidReceiveNotificationResponse: any(
            named: 'onDidReceiveNotificationResponse',
          ),
        ),
      ).thenAnswer((_) async => true);
      when(
        () => plugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>(),
      ).thenReturn(null);
      when(
        () => plugin.show(
          id: any(named: 'id'),
          title: any(named: 'title'),
          body: any(named: 'body'),
          notificationDetails: any(named: 'notificationDetails'),
          payload: any(named: 'payload'),
        ),
      ).thenAnswer((_) async {});

      final service = AndroidNotificationService(plugin: plugin);

      for (final channelId in const [
        AppNotificationChannels.alerts,
        AppNotificationChannels.backup,
        AppNotificationChannels.backupFailed,
      ]) {
        await service.post(
          channelId,
          42,
          'Overdue alert',
          'Borrower Asha — ₹12,500.00 due today (Past end date)',
          '/reports/overdue',
        );
      }

      final initCaptured = verify(
        () => plugin.initialize(
          settings: captureAny(named: 'settings'),
          onDidReceiveNotificationResponse: any(
            named: 'onDidReceiveNotificationResponse',
          ),
        ),
      ).captured.single as InitializationSettings;
      expect(
        initCaptured.android?.defaultIcon,
        equals('ic_stat_moneylending'),
      );

      final showCaptured = verify(
        () => plugin.show(
          id: 42,
          title: 'Overdue alert',
          body: 'Borrower Asha — ₹12,500.00 due today (Past end date)',
          notificationDetails: captureAny(named: 'notificationDetails'),
          payload: '/reports/overdue',
        ),
      ).captured;
      expect(showCaptured, hasLength(3));

      for (final detailsObj in showCaptured) {
        final details = detailsObj as NotificationDetails;
        final android = details.android!;
        expect(android.icon, equals('ic_stat_moneylending'));
        expect(android.color, equals(const Color(0xFFFF671F)));
        expect(
          android.largeIcon,
          isA<DrawableResourceAndroidBitmap>().having(
            (b) => b.data,
            'resourceName',
            'ic_notif_logo',
          ),
        );
        expect(
          android.styleInformation,
          isA<BigTextStyleInformation>()
              .having((s) => s.contentTitle, 'contentTitle', 'Overdue alert')
              .having(
                (s) => s.bigText,
                'bigText',
                'Borrower Asha — ₹12,500.00 due today (Past end date)',
              ),
        );
      }
    },
  );
}
