import 'dart:async';

import 'package:window_manager/window_manager.dart';

/// Windows desktop close hook waiting at most 10 seconds for the final automatic
/// backup to complete before closing the window (D42, §Step 10).
class WindowsCloseBackupHook with WindowListener {
  final Future<void> Function() onBeforeCloseBackup;
  bool _isClosing = false;

  WindowsCloseBackupHook({required this.onBeforeCloseBackup});

  Future<void> attach() async {
    try {
      await windowManager.ensureInitialized();
      await windowManager.setPreventClose(true);
      windowManager.addListener(this);
    } catch (_) {
      // Non-fatal in headless test bindings where window_manager channel is absent.
    }
  }

  void detach() {
    windowManager.removeListener(this);
  }

  @override
  Future<void> onWindowClose() async {
    if (_isClosing) return;
    _isClosing = true;
    try {
      await onBeforeCloseBackup().timeout(
        const Duration(seconds: 10),
        onTimeout: () {},
      );
    } catch (_) {
      // Failure never blocks closing the window.
    } finally {
      await windowManager.destroy();
    }
  }
}
