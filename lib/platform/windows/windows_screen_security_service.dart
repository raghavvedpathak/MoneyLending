import '../../core/platform/platform_interfaces.dart';

/// Windows screen security no-op implementation (§Step 6.2).
class WindowsScreenSecurityService implements ScreenSecurityService {
  const WindowsScreenSecurityService();

  @override
  Future<void> setSecureScreenEnabled(bool enabled) async {}
}
