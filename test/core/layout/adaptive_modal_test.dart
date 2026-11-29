import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_lending/core/ui/app_ui.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

void main() {
  testWidgets('showAdaptiveModal displays BottomSheet in Compact width (<600 dp)', (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ShadApp(
        theme: AppTheme.lightTheme,
        materialThemeBuilder: AppTheme.buildMaterialTheme,
        home: Scaffold(
          body: Builder(
            builder: (context) {
              return ShadButton(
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

    // In Compact mode, a bottom sheet surface is used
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
      ShadApp(
        theme: AppTheme.lightTheme,
        materialThemeBuilder: AppTheme.buildMaterialTheme,
        home: Scaffold(
          body: Builder(
            builder: (context) {
              return ShadButton(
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
    expect(find.byKey(const Key('adaptive_modal_dialog_surface')), findsOneWidget);
    expect(find.byType(ShadCard), findsOneWidget);
    expect(find.byKey(const Key('adaptive_modal_sheet_surface')), findsNothing);
    expect(find.text('Dialog Content'), findsOneWidget);

    // Verify dialog width is constrained to max 640 dp
    final constrainedBoxFinder = find.ancestor(
      of: find.byKey(const Key('adaptive_modal_dialog_surface')),
      matching: find.byType(ConstrainedBox),
    );
    expect(constrainedBoxFinder, findsWidgets);

    final constrainedBox = tester.widget<ConstrainedBox>(constrainedBoxFinder.first);
    expect(constrainedBox.constraints.maxWidth, LayoutBreakpoints.maxDialogWidth);
    expect(constrainedBox.constraints.maxWidth, 640.0);
  });
}
