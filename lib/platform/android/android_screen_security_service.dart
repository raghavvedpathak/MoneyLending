import 'package:flutter/services.dart';

import '../../core/platform/platform_interfaces.dart';

/// Controls Android `WindowManager.LayoutParams.FLAG_SECURE` via MethodChannel
/// so screenshots and Recents previews are blocked when app lock is enabled (§Step 6.2).
class AndroidScreenSecurityService implements ScreenSecurityService {
  static const MethodChannel _channel =
      MethodChannel('com.moneylending/security');

  final MethodChannel channel;

  const AndroidScreenSecurityService({MethodChannel? channel})
      : channel = channel ?? _channel;

  @override
  Future<void> setSecureScreenEnabled(bool enabled) async {
    try {
      await channel.invokeMethod<void>(
        'setSecure',
        <String, Object>{'enabled': enabled},
      );
    } on MissingPluginException {
      // Safe fallback in host-side unit/widget test environments without Android embedding.
    }
  }
}
