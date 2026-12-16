import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/date_only.dart';
import 'clock.dart';

/// Reactive notifier that supplies the device's local calendar date (§1.3).
///
/// Re-emits at:
/// 1. Local midnight (via a timer scheduled for the next local midnight)
/// 2. `AppLifecycleState.resumed` (catches manual clock / timezone changes)
/// 3. Locale changes (`didChangeLocales`)
/// 4. Periodic wall-clock check (catches OS clock/timezone changes or desktop sleep wake)
class TodayNotifier extends Notifier<DateOnly> with WidgetsBindingObserver {
  Timer? _midnightTimer;
  Timer? _wallClockDriftTimer;
  bool _observerRegistered = false;

  @override
  DateOnly build() {
    _initObserver();
    _scheduleMidnightTimer();
    _wallClockDriftTimer = Timer.periodic(
      const Duration(minutes: 1),
      (_) => _checkClockChange(),
    );

    ref.onDispose(() {
      _midnightTimer?.cancel();
      _wallClockDriftTimer?.cancel();
      _removeObserver();
    });

    return Clock.today();
  }

  void _initObserver() {
    try {
      final binding = WidgetsBinding.instance;
      if (!_observerRegistered) {
        binding.addObserver(this);
        _observerRegistered = true;
      }
    } on Object {
      // WidgetsBinding is absent in pure-Dart unit tests.
    }
  }

  void _removeObserver() {
    try {
      if (_observerRegistered) {
        WidgetsBinding.instance.removeObserver(this);
        _observerRegistered = false;
      }
    } on Object {
      // Safe no-op when binding was never initialized.
    }
  }

  void _scheduleMidnightTimer() {
    _midnightTimer?.cancel();
    final now = Clock.now();
    final nextMidnight = DateTime(now.year, now.month, now.day + 1);
    final rawDelay =
        nextMidnight.difference(now) + const Duration(milliseconds: 100);
    final delay = rawDelay.isNegative ? const Duration(seconds: 1) : rawDelay;

    _midnightTimer = Timer(delay, () {
      _updateToday();
      _scheduleMidnightTimer();
    });
  }

  void _checkClockChange() {
    final currentToday = Clock.today();
    if (state != currentToday) {
      state = currentToday;
      _scheduleMidnightTimer();
    }
  }

  void _updateToday() {
    final newToday = Clock.today();
    if (state != newToday) {
      state = newToday;
    }
  }

  /// Forces an immediate refresh of "today" and reschedules the midnight timer.
  void refresh() {
    _updateToday();
    _scheduleMidnightTimer();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      refresh();
    }
  }

  @override
  void didChangeLocales(List<Locale>? locales) {
    refresh();
  }
}

/// Global keepAlive reactive provider for the local calendar date (§1.3).
final todayProvider = NotifierProvider<TodayNotifier, DateOnly>(
  TodayNotifier.new,
);
