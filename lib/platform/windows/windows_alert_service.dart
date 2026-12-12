import 'dart:async';

import 'package:shared_preferences/shared_preferences.dart';

import '../../core/clock/clock.dart';
import '../../core/domain/date_only.dart';
import '../../core/notifications/daily_checks.dart';
import '../../core/platform/platform_interfaces.dart';

/// Windows implementation of [AlertService] (Step 11B).
///
/// Imports ZERO Android plugins; evaluates [runDailyChecks] on launch, window
/// focus/restore, and via an in-app timer targeting the next local 10:00 AM.
class WindowsAlertService implements AlertService {
  WindowsAlertService({
    required this.deps,
    Future<NotificationThrottleStore> Function()? throttleStoreLoader,
  }) : _throttleStoreLoader = throttleStoreLoader ?? _defaultThrottleStore;

  final AlertDependencies deps;
  final Future<NotificationThrottleStore> Function() _throttleStoreLoader;

  Timer? _tenAmTimer;
  bool _isChecking = false;

  static Future<NotificationThrottleStore> _defaultThrottleStore() async {
    final prefs = await SharedPreferences.getInstance();
    return SharedPrefsThrottleStore(prefs);
  }

  @override
  Future<void> initializeAlarmManager() async {}

  @override
  Future<void> checkAndShowPendingAlerts() async {
    if (_isChecking) return;
    _isChecking = true;
    try {
      final throttleStore = await _throttleStoreLoader();
      final today = DateOnly.fromDateTime(Clock.now());
      await runDailyChecks(
        recordRepository: deps.recordRepository,
        itemRateRepository: deps.itemRateRepository,
        settingsRepository: deps.settingsRepository,
        borrowerRepository: deps.borrowerRepository,
        lenderRepository: deps.lenderRepository,
        notificationService: deps.notificationService,
        throttleStore: throttleStore,
        today: today,
      );
    } on Object {
      // Never crash app startup/focus on transient DB/notification failures.
    } finally {
      _isChecking = false;
    }
  }

  @override
  Future<void> scheduleDailyTenAmAlert() async {
    _tenAmTimer?.cancel();
    final now = Clock.now();
    var next10Am = DateTime(now.year, now.month, now.day, 10);
    if (!now.isBefore(next10Am)) {
      next10Am = next10Am.add(const Duration(days: 1));
    }
    final delay = next10Am.difference(now);
    _tenAmTimer = Timer(delay, () async {
      await checkAndShowPendingAlerts();
      await scheduleDailyTenAmAlert();
    });
  }

  @override
  Future<void> cancelDailyAlert() async {
    _tenAmTimer?.cancel();
    _tenAmTimer = null;
  }

  @override
  Future<void> onAppResumed() async {
    await checkAndShowPendingAlerts();
    await scheduleDailyTenAmAlert();
  }

  @override
  Future<bool> shouldPromptExactAlarmSettings() async => false;

  @override
  Future<void> openExactAlarmSettings() async {}
}
