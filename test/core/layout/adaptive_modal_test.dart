import 'package:flutter_test/flutter_test.dart';
import 'package:money_lending/core/ui/app_ui.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart';

void main() {
  testWidgets('showAdaptiveModal displays BottomSheet in Compact width (<600 dp)', (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ShadcnApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          child: Builder(
            builder: (context) {
              return PrimaryButton(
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

    // Tap to open modal
    await tester.tap(find.text('Open Modal'));
    await tester.pumpAndSettle();

    // In Compact mode, a SheetWrapper (bottom sheet) is used
    expect(find.byType(SheetWrapper), findsOneWidget);
    expect(find.byType(DialogOverlayContent), findsNothing);
    expect(find.text('Modal Content'), findsOneWidget);
  });

  testWidgets('showAdaptiveModal displays Centered Dialog in Medium/Expanded width (>=600 dp)', (tester) async {
    tester.view.physicalSize = const Size(1000, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ShadcnApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          child: Builder(
            builder: (context) {
              return PrimaryButton(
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

    // Tap to open dialog
    await tester.tap(find.text('Open Dialog'));
    await tester.pumpAndSettle();

    // In Medium/Expanded mode, a Dialog is used
    expect(find.byType(SurfaceCard), findsOneWidget);
    expect(find.byType(SheetWrapper), findsNothing);
    expect(find.text('Dialog Content'), findsOneWidget);

    // Verify dialog width is constrained to max 640 dp
    final constrainedBoxFinder = find.ancestor(
      of: find.byType(SurfaceCard),
      matching: find.byType(ConstrainedBox),
    );
    expect(constrainedBoxFinder, findsWidgets);

    final constrainedBox = tester.widget<ConstrainedBox>(constrainedBoxFinder.first);
    expect(constrainedBox.constraints.maxWidth, LayoutBreakpoints.maxDialogWidth);
    expect(constrainedBox.constraints.maxWidth, 640.0);
  });
}
