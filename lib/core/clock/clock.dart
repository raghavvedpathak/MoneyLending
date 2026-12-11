import '../domain/date_only.dart';

/// The centralized application clock (§1.3, D69).
///
/// RULE: Nothing outside `core/clock` calls `DateTime.now()`.
/// The architecture test enforces this strictly.
abstract final class Clock {
  static DateTime? _testDateTime;
  static DateTime Function()? _clockOverride;

  /// Returns the current local [DateTime]. Uses test override if set.
  static DateTime now() {
    if (_clockOverride != null) return _clockOverride!();
    return _testDateTime ?? DateTime.now();
  }

  /// Returns the current local calendar date.
  static DateOnly today() {
    return DateOnly.fromDateTime(now());
  }

  /// Returns the single authoritative UTC instant (D69).
  /// Used for `createdAt`, `updatedAt`, `retiredAt`, `lastBackupAt`,
  /// PIN lockout wait-until, and the caller of `backupStamp()`.
  static DateTime nowUtc() {
    return now().toUtc();
  }

  /// Returns the current UTC epoch timestamp in milliseconds, derived from [nowUtc].
  static int nowUtcEpoch() {
    return nowUtc().millisecondsSinceEpoch;
  }

  /// Sets a fixed [DateTime] for unit and integration testing.
  static void setTestDateTime(DateTime? dateTime) {
    _clockOverride = null;
    _testDateTime = dateTime;
  }

  /// Sets a dynamic clock function (e.g., `fake_async`) for advancing-time tests.
  static void setClock(DateTime Function()? clock) {
    _testDateTime = null;
    _clockOverride = clock;
  }

  /// Resets test overrides to the device clock.
  static void reset() {
    _testDateTime = null;
    _clockOverride = null;
  }
}
