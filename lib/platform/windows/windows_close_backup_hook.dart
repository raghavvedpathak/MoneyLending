import 'dart:async';
import 'dart:ui' show Size;

import 'package:window_manager/window_manager.dart';

/// Windows desktop window lifecycle hook:
/// - Enforces minimum logical window size 800x480 dp (D45, §1.4)
/// - Runs final automatic backup on close (max 10 s timeout, D42)
/// - Notifies Step 11B alert checks on window focus / restore
class WindowsCloseBackupHook with WindowListener {
  WindowsCloseBackupHook({
    required this.onBeforeCloseBackup,
    this.onWindowFocused,
  });

  static const Size minLogicalWindowSize = Size(800, 480);

  final Future<void> Function() onBeforeCloseBackup;
  final Future<void> Function()? onWindowFocused;
  bool _isClosing = false;

  Future<void> attach() async {
    try {
      await windowManager.ensureInitialized();
      await windowManager.setMinimumSize(minLogicalWindowSize);
      await windowManager.setPreventClose(true);
      windowManager.addListener(this);
    } on Object {
      // Non-fatal in headless test bindings where window_manager channel is absent.
    }
  }

  void detach() {
    windowManager.removeListener(this);
  }

  @override
  void onWindowFocus() {
    final cb = onWindowFocused;
    if (cb != null) {
      unawaited(cb().catchError((Object _) {}));
    }
  }

  @override
  void onWindowRestore() {
    onWindowFocus();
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
    } on Object {
      // Failure never blocks closing the window.
    } finally {
      await windowManager.destroy();
    }
  }
}
