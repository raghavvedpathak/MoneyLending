import 'dart:ui' show DartPluginRegistrant;

import 'package:android_alarm_manager_plus/android_alarm_manager_plus.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/clock/clock.dart';
import '../../core/data/database/database.dart';
import '../../core/data/repositories/drift_borrower_repository.dart';
import '../../core/data/repositories/drift_item_rate_repository.dart';
import '../../core/data/repositories/drift_lender_repository.dart';
import '../../core/data/repositories/drift_record_repository.dart';
import '../../core/data/repositories/drift_settings_repository.dart';
import '../../core/domain/date_only.dart';
import '../../core/domain/exceptions.dart';
import '../../core/notifications/daily_checks.dart';
import '../../core/platform/platform_interfaces.dart';
import 'android_notification_service.dart';

const int _dailyTenAmAlarmId = 1001;
const String _exactAlarmPromptShownKey = 'exact_alarm_prompt_shown';

/// Android background alarm isolate entry point running daily 10:00 AM checks (Step 11A, D71, D77).
@pragma('vm:entry-point')
Future<void> dailyOverdueCallback() async {
  DartPluginRegistrant.ensureInitialized();
  final db = AppDatabase.forTesting(openAppConnection(inBackgroundIsolate: true));
  try {
    // Verify encrypted DB is openable before creating channels or posting (D71).
    await db.customSelect('SELECT 1').get();

    final notificationService = AndroidNotificationService();
    await notificationService.ensureChannels();
    final prefs = await SharedPreferences.getInstance();
    final throttleStore = SharedPrefsThrottleStore(prefs);
    final today = DateOnly.fromDateTime(Clock.now());

    await runDailyChecks(
      recordRepository: DriftRecordRepository(db),
      itemRateRepository: DriftItemRateRepository(db),
      settingsRepository: DriftSettingsRepository(db),
      borrowerRepository: DriftBorrowerRepository(db),
      lenderRepository: DriftLenderRepository(db),
      notificationService: notificationService,
      throttleStore: throttleStore,
      today: today,
    );
  } on DatabaseUnreadableException {
    // D71 / Step 2: Background run that cannot open DB posts no notification and still reschedules.
  } on DatabaseCipherMissingException {
    // D71 / Step 2: Quietly skip posting and still reschedule.
  } on Object {
    // Never abort alarm chain on transient isolate errors.
  } finally {
    try {
      await db.close();
    } on Object {
      // Best-effort database handle close before rescheduling.
    }
    await scheduleNextTenAm();
  }
}

/// Computes next local 10:00 AM and schedules a one-shot Android alarm with
/// `wakeup: true` and `allowWhileIdle: true` in BOTH exact and inexact modes (D77).
Future<void> scheduleNextTenAm({
  AndroidNotificationService? notificationService,
}) async {
  final now = Clock.now();
  var next10Am = DateTime(now.year, now.month, now.day, 10);
  if (now.hour >= 10) {
    next10Am = next10Am.add(const Duration(days: 1));
  }
  final notif = notificationService ?? AndroidNotificationService();
  final exact = await notif.canScheduleExactAlarms();
  await AndroidAlarmManager.oneShotAt(
    next10Am,
    _dailyTenAmAlarmId,
    dailyOverdueCallback,
    exact: exact,
    wakeup: true,
    allowWhileIdle: true,
    rescheduleOnReboot: true,
  );
}

/// Android [AlertService] powered by `android_alarm_manager_plus` (Step 11A, D77).
class AndroidAlertService implements AlertService {
  AndroidAlertService({
    AndroidNotificationService? notificationService,
  }) : _notificationService =
            notificationService ?? AndroidNotificationService();

  static const MethodChannel _exactAlarmChannel =
      MethodChannel('com.moneylending/exact_alarm');

  final AndroidNotificationService _notificationService;

  @override
  Future<void> initializeAlarmManager() async {
    await AndroidAlarmManager.initialize();
  }

  @override
  Future<void> scheduleDailyTenAmAlert() async {
    try {
      await scheduleNextTenAm(notificationService: _notificationService);
    } on Object {
      // Non-fatal in unit/widget test bindings.
    }
  }

  @override
  Future<void> cancelDailyAlert() async {
    try {
      await AndroidAlarmManager.cancel(_dailyTenAmAlarmId);
    } on Object {
      // Ignore outside Android runtime.
    }
  }

  @override
  Future<void> checkAndShowPendingAlerts() async {
    // On Android, daily notifications run in the dedicated 10:00 AM AlarmManager isolate.
  }

  @override
  Future<void> onAppResumed() async {
    // Re-evaluate exact-alarm permission and upgrade inexact -> exact schedule if granted.
    await scheduleDailyTenAmAlert();
  }

  @override
  Future<bool> shouldPromptExactAlarmSettings() async {
    try {
      final canExact = await _notificationService.canScheduleExactAlarms();
      if (canExact) return false;
      final prefs = await SharedPreferences.getInstance();
      final alreadyShown = prefs.getBool(_exactAlarmPromptShownKey) ?? false;
      if (alreadyShown) return false;
      await prefs.setBool(_exactAlarmPromptShownKey, true);
      return true;
    } on Object {
      return false;
    }
  }

  @override
  Future<void> openExactAlarmSettings() async {
    try {
      await _exactAlarmChannel.invokeMethod<void>('openExactAlarmSettings');
    } on Object {
      // Non-fatal if native channel unavailable.
    }
  }
}
