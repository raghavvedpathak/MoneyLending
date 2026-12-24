import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_lending/core/ui/app_ui.dart';

void main() {
  group('§1.4 Window size classes (R64-3, D46)', () {
    test('windowClassForWidth maps widths accurately to WindowClass', () {
      // Compact: under 600 dp
      expect(windowClassForWidth(0.0), WindowClass.compact);
      expect(windowClassForWidth(360.0), WindowClass.compact);
      expect(windowClassForWidth(599.9), WindowClass.compact);

      // Medium: 600 to 839 dp
      expect(windowClassForWidth(600.0), WindowClass.medium);
      expect(windowClassForWidth(720.0), WindowClass.medium);
      expect(windowClassForWidth(839.9), WindowClass.medium);

      // Expanded: 840 to 1,199 dp
      expect(windowClassForWidth(840.0), WindowClass.expanded);
      expect(windowClassForWidth(1024.0), WindowClass.expanded);
      expect(windowClassForWidth(1199.9), WindowClass.expanded);

      // Large: 1,200 dp and up
      expect(windowClassForWidth(1200.0), WindowClass.large);
      expect(windowClassForWidth(1440.0), WindowClass.large);
      expect(windowClassForWidth(1920.0), WindowClass.large);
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

      final windowsMinClass = windowClassForWidth(LayoutBreakpoints.minWindowWidth);
      expect(windowsMinClass, isNot(WindowClass.compact));
      expect(windowsMinClass, WindowClass.medium);
    });
  });

  group('Adaptive modal surfaces', () {
    testWidgets('showAdaptiveModal displays BottomSheet in Compact width (<600 dp)', (tester) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: Builder(
              builder: (context) {
                return AppButton(
                  onPressed: () {
                    showAdaptiveModal<void>(
                      context: context,
                      builder: (modalCtx) => const Text('Modal Content'),
                    );
                  },
                  child: const Text('Open Modal'),
                );
              },
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Modal'));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('adaptive_modal_sheet_surface')), findsOneWidget);
      expect(find.byKey(const Key('adaptive_modal_dialog_surface')), findsNothing);
      expect(find.text('Modal Content'), findsOneWidget);
    });

    testWidgets('showAdaptiveModal displays Centered Dialog in Medium/Expanded width (>=600 dp)', (tester) async {
      tester.view.physicalSize = const Size(1000, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: Builder(
              builder: (context) {
                return AppButton(
                  onPressed: () {
                    showAdaptiveModal<void>(
                      context: context,
                      builder: (dialogCtx) => const Text('Dialog Content'),
                    );
                  },
                  child: const Text('Open Dialog'),
                );
              },
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Dialog'));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('adaptive_modal_dialog_surface')), findsOneWidget);
      expect(find.byType(Dialog), findsOneWidget);
      expect(find.byKey(const Key('adaptive_modal_sheet_surface')), findsNothing);
      expect(find.text('Dialog Content'), findsOneWidget);

      final constrainedBoxFinder = find.ancestor(
        of: find.byKey(const Key('adaptive_modal_dialog_surface')),
        matching: find.byType(ConstrainedBox),
      );
      expect(constrainedBoxFinder, findsWidgets);

      final constrainedBox = tester.widget<ConstrainedBox>(constrainedBoxFinder.first);
      expect(constrainedBox.constraints.maxWidth, LayoutBreakpoints.maxDialogWidth);
      expect(constrainedBox.constraints.maxWidth, 640.0);
    });
  });
}
