import '../domain/date_only.dart';

/// The centralized application clock (§1.3).
///
/// RULE: Nothing outside `core/clock` calls `DateTime.now()`.
/// The architecture test enforces this strictly.
abstract final class Clock {
  static DateTime? _testDateTime;

  /// Returns the current local calendar date.
  static DateOnly today() {
    return DateOnly.fromDateTime(now());
  }

  /// Returns the current [DateTime]. Uses mock time if set.
  static DateTime now() {
    return _testDateTime ?? DateTime.now();
  }

  /// Returns the current UTC epoch timestamp in milliseconds.
  /// Used for `createdAt`, `updatedAt`, and `retiredAt`.
  static int nowUtcEpoch() {
    return now().toUtc().millisecondsSinceEpoch;
  }

  /// Sets a fixed or mock [DateTime] for unit and integration testing.
  static void setTestDateTime(DateTime? dateTime) {
    _testDateTime = dateTime;
  }

  /// Resets test time to device time.
  static void reset() {
    _testDateTime = null;
  }
}
