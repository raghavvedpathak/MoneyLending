import 'package:local_auth/local_auth.dart';

import '../../core/platform/platform_interfaces.dart';
import '../../core/security/pin_hasher.dart';

/// Android BiometricPrompt + PIN hash verification implementation of [AppLockService].
class AndroidAppLockService implements AppLockService {
  final LocalAuthentication _localAuth;

  AndroidAppLockService({LocalAuthentication? localAuth})
      : _localAuth = localAuth ?? LocalAuthentication();

  @override
  Future<bool> isBiometricAvailable() async {
    try {
      final supported = await _localAuth.isDeviceSupported();
      final canCheck = await _localAuth.canCheckBiometrics;
      return supported && canCheck;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> authenticateBiometric({required String reason}) async {
    try {
      return await _localAuth.authenticate(
        localizedReason: reason,
        biometricOnly: true,
      );
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> verifyPin(String enteredPin, String storedPinHash) async {
    return PinHasher.verifyPin(enteredPin, storedPinHash);
  }
}
