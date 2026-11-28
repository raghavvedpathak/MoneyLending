import 'package:flutter_test/flutter_test.dart';
import 'package:money_lending/core/ui/app_ui.dart';

void main() {
  group('§1.4 Window size classes (R64-3, D46)', () {
    test('windowClassForWidth maps widths accurately to WindowClass', () {
      // Compact: under 600 dp
      expect(windowClassForWidth(0.0), WindowClass.compact);
      expect(windowClassForWidth(360.0), WindowClass.compact); // typical phone
      expect(windowClassForWidth(599.9), WindowClass.compact);

      // Medium: 600 to 839 dp (lower bound belongs to higher class)
      expect(windowClassForWidth(600.0), WindowClass.medium);
      expect(windowClassForWidth(720.0), WindowClass.medium);
      expect(windowClassForWidth(839.9), WindowClass.medium);

      // Expanded: 840 to 1,199 dp
      expect(windowClassForWidth(840.0), WindowClass.expanded);
      expect(windowClassForWidth(1024.0), WindowClass.expanded); // tablet landscape / small desktop
      expect(windowClassForWidth(1199.9), WindowClass.expanded);

      // Large: 1,200 dp and up
      expect(windowClassForWidth(1200.0), WindowClass.large);
      expect(windowClassForWidth(1440.0), WindowClass.large);
      expect(windowClassForWidth(1920.0), WindowClass.large); // 1080p desktop
    });

    test('Two-pane layout activates from 840 dp (Expanded and Large)', () {
      expect(WindowClass.compact.isTwoPane, isFalse);
      expect(WindowClass.medium.isTwoPane, isFalse);
      expect(WindowClass.expanded.isTwoPane, isTrue);
      expect(WindowClass.large.isTwoPane, isTrue);
    });

    test('Extended NavigationRail activates from 1,200 dp (Large)', () {
      expect(WindowClass.compact.isExtendedRail, isFalse);
      expect(WindowClass.medium.isExtendedRail, isFalse);
      expect(WindowClass.expanded.isExtendedRail, isFalse);
      expect(WindowClass.large.isExtendedRail, isTrue);
    });

    test('Windows desktop minimum size constraints: 800x480 dp', () {
      expect(LayoutBreakpoints.minWindowWidth, 800.0);
      expect(LayoutBreakpoints.minWindowHeight, 480.0);

      // Windows is never Compact because its minimum width is 800 dp
      final windowsMinClass = windowClassForWidth(LayoutBreakpoints.minWindowWidth);
      expect(windowsMinClass, isNot(WindowClass.compact));
      expect(windowsMinClass, WindowClass.medium);
    });
  });
}
