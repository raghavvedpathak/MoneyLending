import 'package:flutter/foundation.dart' show kReleaseMode, visibleForTesting;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../clock/clock.dart';
import '../data/providers/repository_providers.dart';
import '../engine/ledger_engine.dart';
import '../platform/platform_interfaces.dart';
import '../platform/platform_providers.dart';
import '../ui/app_text.dart';
import 'pin_hasher.dart';

abstract final class PinStorageKeys {
  static const String pinHash = 'ml_pin_hash_v1';
  static const String failedAttempts = 'ml_pin_failed_attempts_v1';
  static const String lockoutUntilUtcMs = 'ml_pin_lockout_until_utc_ms_v1';
}

/// Immutable state for App Lock & PIN lockout (Step 10, D21, D91).
class AppLockState {
  final bool initialized;
  final bool enabled;
  final bool hasPin;
  final bool isLocked;
  final int timeoutMinutes;
  final int failedAttempts;
  final int? lockoutUntilUtcMs;
  final bool biometricAvailable;
  final int? lastActiveUtcMs;

  const AppLockState({
    this.initialized = false,
    this.enabled = false,
    this.hasPin = false,
    this.isLocked = false,
    this.timeoutMinutes = 5,
    this.failedAttempts = 0,
    this.lockoutUntilUtcMs,
    this.biometricAvailable = false,
    this.lastActiveUtcMs,
  });

  int remainingLockoutSeconds(int nowUtcMs) {
    if (lockoutUntilUtcMs == null) return 0;
    final diffMs = lockoutUntilUtcMs! - nowUtcMs;
    if (diffMs <= 0) return 0;
    return ((diffMs + 999) ~/ 1000);
  }

  AppLockState copyWith({
    bool? initialized,
    bool? enabled,
    bool? hasPin,
    bool? isLocked,
    int? timeoutMinutes,
    int? failedAttempts,
    int? lockoutUntilUtcMs,
    bool clearLockout = false,
    bool? biometricAvailable,
    int? lastActiveUtcMs,
    bool clearLastActive = false,
  }) {
    return AppLockState(
      initialized: initialized ?? this.initialized,
      enabled: enabled ?? this.enabled,
      hasPin: hasPin ?? this.hasPin,
      isLocked: isLocked ?? this.isLocked,
      timeoutMinutes: timeoutMinutes ?? this.timeoutMinutes,
      failedAttempts: failedAttempts ?? this.failedAttempts,
      lockoutUntilUtcMs:
          clearLockout ? null : (lockoutUntilUtcMs ?? this.lockoutUntilUtcMs),
      biometricAvailable: biometricAvailable ?? this.biometricAvailable,
      lastActiveUtcMs:
          clearLastActive ? null : (lastActiveUtcMs ?? this.lastActiveUtcMs),
    );
  }
}

/// Outcome returned when attempting a PIN check/unlock.
class PinAttemptResult {
  final bool success;
  final int lockoutSecondsRemaining;
  final int failedAttempts;
  final String? errorMessage;

  const PinAttemptResult({
    required this.success,
    this.lockoutSecondsRemaining = 0,
    this.failedAttempts = 0,
    this.errorMessage,
  });
}

/// KeepAlive App Lock controller managing D91 PBKDF2 PIN verification in `compute()`,
/// persistent D21 exponential lockout (30 s -> ... -> 15 min), release-always `FLAG_SECURE`,
/// biometric / Windows Hello unlock, and inactivity timeout (Step 10, D21, D91).
class AppLockController extends Notifier<AppLockState> {
  @override
  AppLockState build() => const AppLockState();

  PinSecureStorage get _storage => ref.read(pinSecureStorageProvider);
  AppLockService get _authService => ref.read(appLockServiceProvider);
  ScreenSecurityService get _screenSecurity =>
      ref.read(screenSecurityServiceProvider);

  Future<void> initializeOnStartup() async {
    final settings =
        await ref.read(settingsRepositoryProvider).getSettingsOnce();
    final storedHash = await _storage.read(PinStorageKeys.pinHash);
    final failedRaw = await _storage.read(PinStorageKeys.failedAttempts);
    final lockoutRaw = await _storage.read(PinStorageKeys.lockoutUntilUtcMs);
    final bioAvail = await _authService.isBiometricAvailable();

    final hasPin = storedHash != null && storedHash.isNotEmpty;
    final failed = int.tryParse(failedRaw ?? '') ?? 0;
    final lockoutUntil = int.tryParse(lockoutRaw ?? '');
    final shouldLock = settings.appLockEnabled && hasPin;

    state = AppLockState(
      initialized: true,
      enabled: shouldLock,
      hasPin: hasPin,
      isLocked: shouldLock,
      timeoutMinutes: settings.lockTimeoutMinutes,
      failedAttempts: failed,
      lockoutUntilUtcMs: lockoutUntil,
      biometricAvailable: bioAvail,
      lastActiveUtcMs: Clock.nowUtcEpoch(),
    );

    ref.read(appLockedProvider.notifier).setLocked(shouldLock);
    await _screenSecurity.setSecureScreenEnabled(kReleaseMode || shouldLock);
  }

  /// Sets/updates PIN (4–8 digits) and enables App Lock.
  Future<void> enableWithPin({
    required String pin,
    int? timeoutMinutes,
  }) async {
    if (!PinHasher.isValidPinFormat(pin)) {
      throw ArgumentError(AppText.appLockPinLengthError);
    }
    final hash = await PinHasher.hashPin(
      pin,
      iterationsOverride: ref.read(pinPbkdf2IterationsProvider),
    );
    await _storage.write(PinStorageKeys.pinHash, hash);
    await _storage.delete(PinStorageKeys.failedAttempts);
    await _storage.delete(PinStorageKeys.lockoutUntilUtcMs);

    final effectiveTimeout = timeoutMinutes ?? state.timeoutMinutes;
    await ref.read(settingsRepositoryProvider).updateDeviceLocalSettings(
          appLockEnabled: true,
          lockTimeoutMinutes: effectiveTimeout,
        );
    final bioAvail = await _authService.isBiometricAvailable();

    state = state.copyWith(
      initialized: true,
      enabled: true,
      hasPin: true,
      isLocked: false,
      timeoutMinutes: effectiveTimeout,
      failedAttempts: 0,
      clearLockout: true,
      biometricAvailable: bioAvail,
      lastActiveUtcMs: Clock.nowUtcEpoch(),
    );
    ref.read(appLockedProvider.notifier).setLocked(false);
    await _screenSecurity.setSecureScreenEnabled(true);
  }

  /// Changes timeout (`1`, `5`, or `15` minutes).
  Future<void> setTimeoutMinutes(int minutes) async {
    await ref
        .read(settingsRepositoryProvider)
        .updateDeviceLocalSettings(lockTimeoutMinutes: minutes);
    state = state.copyWith(timeoutMinutes: minutes);
  }

  /// Verifies the current PIN (used before changing PIN) with persistent D21 lockout.
  Future<PinAttemptResult> verifyCurrentPin(String currentPin) {
    return _verifyPinOnly(currentPin);
  }

  /// Turning app lock off requires verifying the current PIN (Step 10).
  Future<PinAttemptResult> disableWithPin(String currentPin) async {
    final attempt = await _verifyPinOnly(currentPin);
    if (!attempt.success) return attempt;

    await _storage.delete(PinStorageKeys.pinHash);
    await _storage.delete(PinStorageKeys.failedAttempts);
    await _storage.delete(PinStorageKeys.lockoutUntilUtcMs);

    await ref
        .read(settingsRepositoryProvider)
        .updateDeviceLocalSettings(appLockEnabled: false);

    state = state.copyWith(
      enabled: false,
      hasPin: false,
      isLocked: false,
      failedAttempts: 0,
      clearLockout: true,
    );
    ref.read(appLockedProvider.notifier).setLocked(false);
    // D91(3): Android release builds keep FLAG_SECURE enabled even with lock off.
    await _screenSecurity.setSecureScreenEnabled(kReleaseMode);
    return attempt;
  }

  /// Attempts to unlock the app using [enteredPin], enforcing persistent D21 lockout.
  Future<PinAttemptResult> verifyAndUnlock(String enteredPin) async {
    final attempt = await _verifyPinOnly(enteredPin);
    if (attempt.success) {
      state = state.copyWith(
        isLocked: false,
        failedAttempts: 0,
        clearLockout: true,
        lastActiveUtcMs: Clock.nowUtcEpoch(),
      );
      ref.read(appLockedProvider.notifier).setLocked(false);
    }
    return attempt;
  }

  Future<PinAttemptResult> _verifyPinOnly(String enteredPin) async {
    final nowEpoch = Clock.nowUtcEpoch();

    // Reload persisted lockout in case process restarted
    final storedLockout = int.tryParse(
      (await _storage.read(PinStorageKeys.lockoutUntilUtcMs)) ?? '',
    );
    final storedFailed = int.tryParse(
          (await _storage.read(PinStorageKeys.failedAttempts)) ?? '',
        ) ??
        0;

    if (storedLockout != null && nowEpoch < storedLockout) {
      final remSec = ((storedLockout - nowEpoch + 999) ~/ 1000);
      state = state.copyWith(
        failedAttempts: storedFailed,
        lockoutUntilUtcMs: storedLockout,
      );
      return PinAttemptResult(
        success: false,
        lockoutSecondsRemaining: remSec,
        failedAttempts: storedFailed,
        errorMessage: AppText.formatPinLockoutRetry(remSec),
      );
    }

    final storedHash = await _storage.read(PinStorageKeys.pinHash);
    final ok =
        storedHash != null && await PinHasher.verifyPin(enteredPin, storedHash);
    if (ok) {
      await _storage.delete(PinStorageKeys.failedAttempts);
      await _storage.delete(PinStorageKeys.lockoutUntilUtcMs);
      return const PinAttemptResult(success: true);
    }

    final nextFailed = storedFailed + 1;
    await _storage.write(PinStorageKeys.failedAttempts, '$nextFailed');

    final waitSec = pinLockoutSchedule(nextFailed);
    int? nextLockoutUntil;
    if (waitSec > 0) {
      nextLockoutUntil = nowEpoch + waitSec * 1000;
      await _storage.write(
        PinStorageKeys.lockoutUntilUtcMs,
        '$nextLockoutUntil',
      );
    } else {
      await _storage.delete(PinStorageKeys.lockoutUntilUtcMs);
    }

    state = state.copyWith(
      failedAttempts: nextFailed,
      lockoutUntilUtcMs: nextLockoutUntil,
      clearLockout: nextLockoutUntil == null,
    );

    return PinAttemptResult(
      success: false,
      lockoutSecondsRemaining: waitSec,
      failedAttempts: nextFailed,
      errorMessage: waitSec > 0
          ? AppText.formatIncorrectPinLocked(waitSec)
          : AppText.errorIncorrectPin,
    );
  }

  /// Unlocks via Android BiometricPrompt / Windows Hello when supported.
  Future<bool> unlockWithBiometric({
    String reason = AppText.biometricUnlockReason,
  }) async {
    final ok = await _authService.authenticateBiometric(reason: reason);
    if (!ok) return false;

    await _storage.delete(PinStorageKeys.failedAttempts);
    await _storage.delete(PinStorageKeys.lockoutUntilUtcMs);
    state = state.copyWith(
      isLocked: false,
      failedAttempts: 0,
      clearLockout: true,
      lastActiveUtcMs: Clock.nowUtcEpoch(),
    );
    ref.read(appLockedProvider.notifier).setLocked(false);
    return true;
  }

  void recordBackgrounded() {
    state = state.copyWith(lastActiveUtcMs: Clock.nowUtcEpoch());
  }

  void recordUserActivity() {
    if (!state.isLocked) {
      state = state.copyWith(lastActiveUtcMs: Clock.nowUtcEpoch());
    }
  }

  void checkInactivityTimeout() {
    if (!state.enabled || !state.hasPin || state.isLocked) return;
    final last = state.lastActiveUtcMs;
    if (last == null) return;
    final timeoutMs = state.timeoutMinutes * 60 * 1000;
    if ((Clock.nowUtcEpoch() - last) >= timeoutMs) {
      lockNow();
    }
  }

  void lockNow() {
    if (!state.enabled || !state.hasPin) return;
    state = state.copyWith(isLocked: true);
    ref.read(appLockedProvider.notifier).setLocked(true);
  }

  Future<void> clearAllSecrets() async {
    await _storage.delete(PinStorageKeys.pinHash);
    await _storage.delete(PinStorageKeys.failedAttempts);
    await _storage.delete(PinStorageKeys.lockoutUntilUtcMs);
    state = const AppLockState(initialized: true);
    ref.read(appLockedProvider.notifier).setLocked(false);
    await _screenSecurity.setSecureScreenEnabled(kReleaseMode);
  }

  /// Performs Forgot-PIN Reset App inside the controller layer.
  Future<void> resetAppFromLockGate() async {
    await ref.read(backupCoordinatorProvider).runExclusive(
          () => ref.read(settingsRepositoryProvider).resetApp(),
        );
    await initializeOnStartup();
  }
}

/// PBKDF2 iteration count used by [AppLockController] (D91 floor: 210,000).
@visibleForTesting
final pinPbkdf2IterationsProvider = Provider<int>(
  (_) => PinHasher.minIterations,
);

final appLockControllerProvider =
    NotifierProvider<AppLockController, AppLockState>(
  AppLockController.new,
);

/// Reactive lock state consumed by `FullScreenPhotoViewer` (Step 6.2, D91).
final photoViewerLockedProvider = Provider<bool>((ref) {
  final appLockEnabled =
      ref.watch(appSettingsProvider).asData?.value.appLockEnabled ?? false;
  final isLocked = ref.watch(appLockedProvider);
  if (kReleaseMode || appLockEnabled) {
    ref.read(screenSecurityServiceProvider).setSecureScreenEnabled(true);
  }
  return appLockEnabled && isLocked;
});

/// Imperative callback to enforce screen security when opening the photo viewer.
final enforcePhotoViewerSecureProvider = Provider<void Function()>((ref) {
  return () {
    final appLockEnabled =
        ref.read(appSettingsProvider).asData?.value.appLockEnabled ?? false;
    if (kReleaseMode || appLockEnabled) {
      ref.read(screenSecurityServiceProvider).setSecureScreenEnabled(true);
    }
  };
});
