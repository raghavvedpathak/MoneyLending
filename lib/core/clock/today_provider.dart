import 'dart:async';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../domain/date_only.dart';
import 'clock.dart';

/// Reactive notifier that supplies the device's local calendar date (§1.3).
///
/// Re-emits at:
/// 1. Local midnight (a timer set for the next midnight)
/// 2. AppLifecycleState.resumed
/// 3. System clock or timezone changes
class TodayNotifier extends Notifier<DateOnly> with WidgetsBindingObserver {
  Timer? _midnightTimer;
  bool _observerRegistered = false;

  @override
  DateOnly build() {
    _initObserver();
    _scheduleMidnightTimer();

    ref.onDispose(() {
      _midnightTimer?.cancel();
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
    } catch (_) {
      // WidgetsBinding not initialized (e.g. pure Dart unit tests without flutter binding)
    }
  }

  void _removeObserver() {
    try {
      if (_observerRegistered) {
        WidgetsBinding.instance.removeObserver(this);
        _observerRegistered = false;
      }
    } catch (_) {}
  }

  void _scheduleMidnightTimer() {
    _midnightTimer?.cancel();
    final now = Clock.now();
    final nextMidnight = DateTime(now.year, now.month, now.day + 1);
    final delay = nextMidnight.difference(now) + const Duration(milliseconds: 100);

    _midnightTimer = Timer(delay, () {
      _updateToday();
      _scheduleMidnightTimer();
    });
  }

  /// Updates the local date state if it has changed.
  void _updateToday() {
    final newToday = Clock.today();
    if (state != newToday) {
      state = newToday;
    }
  }

  /// Forces an immediate refresh of "today" (used on resume or in tests).
  void refresh() {
    _updateToday();
    _scheduleMidnightTimer();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _updateToday();
      _scheduleMidnightTimer();
    }
  }

  @override
  void didChangeLocales(List<Locale>? locales) {
    _updateToday();
    _scheduleMidnightTimer();
  }
}

/// The single global reactive provider for local calendar date (§1.3).
///
/// Every provider or UI screen (such as Dashboard) that depends on "today" watches this provider.
final todayProvider = NotifierProvider<TodayNotifier, DateOnly>(TodayNotifier.new);
