import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_lending/core/clock/clock.dart';
import 'package:money_lending/core/domain/date_only.dart';
import 'package:money_lending/core/domain/money.dart';
import 'package:money_lending/core/ui/app_text.dart';
import 'package:money_lending/core/ui/app_ui.dart';

void main() {
  group('§1.7 UI Inputs: MoneyInputField and DateInputField', () {
    testWidgets('MoneyInputField rejects 3rd decimal and parses Money', (tester) async {
      Money? receivedMoney;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: MoneyInputField(
              label: 'Amount',
              onChanged: (money) => receivedMoney = money,
            ),
          ),
        ),
      );

      final finder = find.byType(AppTextField);
      expect(finder, findsOneWidget);

      // Enter valid 2 decimal input
      await tester.enterText(finder, '154.32');
      await tester.pump();
      expect(receivedMoney, equals(const Money(15432)));

      // Enter 3rd decimal place: TwoDecimalTextInputFormatter rejects it, leaving 154.32
      await tester.enterText(finder, '154.327');
      await tester.pump();
      expect(find.text('154.32'), findsOneWidget);
      expect(receivedMoney, equals(const Money(15432)));

      // Enter whole rupees
      await tester.enterText(finder, '500');
      await tester.pump();
      expect(receivedMoney, equals(const Money(50000)));

      // Clear input
      await tester.enterText(finder, '');
      await tester.pump();
      expect(receivedMoney, isNull);
    });

    testWidgets('1. DateInputField masks pure digits as DD/MM/YYYY on blur',
        (tester) async {
      DateOnly? receivedDate;
      Clock.setTestDateTime(DateTime(2026, 9, 20));
      addTearDown(Clock.reset);

      final focusNode = FocusNode();
      final otherFocusNode = FocusNode();
      addTearDown(focusNode.dispose);
      addTearDown(otherFocusNode.dispose);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: Column(
              children: [
                DateInputField(
                  focusNode: focusNode,
                  label: 'Date',
                  onChanged: (date) => receivedDate = date,
                ),
                AppTextField(focusNode: otherFocusNode),
              ],
            ),
          ),
        ),
      );

      final dateField = find.byType(AppTextField).first;
      focusNode.requestFocus();
      await tester.pump();
      // Verify real keystroke-by-keystroke typing (20092026 -> 20/09/2026)
      const typed = '20092026';
      for (var i = 0; i < typed.length; i++) {
        final current = tester
            .widget<EditableText>(
              find.descendant(
                of: dateField,
                matching: find.byType(EditableText),
              ),
            )
            .controller
            .text;
        await tester.enterText(dateField, '$current${typed[i]}');
        await tester.pump();
      }
      expect(find.text('20/09/2026'), findsOneWidget);

      otherFocusNode.requestFocus();
      await tester.pumpAndSettle();
      expect(receivedDate, equals(const DateOnly(2026, 9, 20)));
      expect(find.text('20 September 2026'), findsOneWidget);
    });

    testWidgets('2. DateInputField expands typing "8/5/26" and blurring to "8 May 2026"',
        (tester) async {
      DateOnly? receivedDate;
      final focusNode = FocusNode();
      final otherFocusNode = FocusNode();
      addTearDown(focusNode.dispose);
      addTearDown(otherFocusNode.dispose);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: Column(
              children: [
                DateInputField(
                  focusNode: focusNode,
                  label: 'Date',
                  onChanged: (date) => receivedDate = date,
                ),
                AppTextField(focusNode: otherFocusNode),
              ],
            ),
          ),
        ),
      );

      focusNode.requestFocus();
      await tester.pump();
      await tester.enterText(find.byType(AppTextField).first, '8/5/26');
      await tester.pump();
      otherFocusNode.requestFocus();
      await tester.pumpAndSettle();

      expect(receivedDate, equals(const DateOnly(2026, 5, 8)));
      expect(find.text('8 May 2026'), findsOneWidget);
    });

    testWidgets('3. DateInputField accepts dash separators "8-5-26"',
        (tester) async {
      DateOnly? receivedDate;
      final focusNode = FocusNode();
      final otherFocusNode = FocusNode();
      addTearDown(focusNode.dispose);
      addTearDown(otherFocusNode.dispose);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: Column(
              children: [
                DateInputField(
                  focusNode: focusNode,
                  label: 'Date',
                  onChanged: (date) => receivedDate = date,
                ),
                AppTextField(focusNode: otherFocusNode),
              ],
            ),
          ),
        ),
      );

      focusNode.requestFocus();
      await tester.pump();
      await tester.enterText(find.byType(AppTextField).first, '8-5-26');
      await tester.pump();
      otherFocusNode.requestFocus();
      await tester.pumpAndSettle();

      expect(receivedDate, equals(const DateOnly(2026, 5, 8)));
      expect(find.text('8 May 2026'), findsOneWidget);
    });

    testWidgets('4. DateInputField rejects mixed "/" and "-" separators',
        (tester) async {
      final focusNode = FocusNode();
      final otherFocusNode = FocusNode();
      addTearDown(focusNode.dispose);
      addTearDown(otherFocusNode.dispose);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: Column(
              children: [
                DateInputField(focusNode: focusNode, label: 'Date'),
                AppTextField(focusNode: otherFocusNode),
              ],
            ),
          ),
        ),
      );

      focusNode.requestFocus();
      await tester.pump();
      await tester.enterText(find.byType(AppTextField).first, '8/5-26');
      await tester.pump();
      otherFocusNode.requestFocus();
      await tester.pumpAndSettle();

      expect(find.text(AppText.errorInvalidDate), findsOneWidget);
    });

    testWidgets('5. DateInputField rejects invalid calendar dates like 31 Feb or month 13',
        (tester) async {
      final focusNode = FocusNode();
      final otherFocusNode = FocusNode();
      addTearDown(focusNode.dispose);
      addTearDown(otherFocusNode.dispose);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: Column(
              children: [
                DateInputField(focusNode: focusNode, label: 'Date'),
                AppTextField(focusNode: otherFocusNode),
              ],
            ),
          ),
        ),
      );

      focusNode.requestFocus();
      await tester.pump();
      await tester.enterText(find.byType(AppTextField).first, '31/02/2026');
      await tester.pump();
      otherFocusNode.requestFocus();
      await tester.pumpAndSettle();
      expect(find.text(AppText.errorInvalidDate), findsOneWidget);

      focusNode.requestFocus();
      await tester.pump();
      await tester.enterText(find.byType(AppTextField).first, '15/13/2026');
      await tester.pump();
      otherFocusNode.requestFocus();
      await tester.pumpAndSettle();
      expect(find.text(AppText.errorInvalidDate), findsOneWidget);
    });

    testWidgets('6. DateInputField validates minDate bound on blur',
        (tester) async {
      final focusNode = FocusNode();
      final otherFocusNode = FocusNode();
      addTearDown(focusNode.dispose);
      addTearDown(otherFocusNode.dispose);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: Column(
              children: [
                DateInputField(
                  focusNode: focusNode,
                  label: 'Date',
                  minDate: const DateOnly(2026, 1, 1),
                  maxDate: const DateOnly(2026, 12, 31),
                ),
                AppTextField(focusNode: otherFocusNode),
              ],
            ),
          ),
        ),
      );

      focusNode.requestFocus();
      await tester.pump();
      await tester.enterText(find.byType(AppTextField).first, '01/01/2025');
      await tester.pump();
      otherFocusNode.requestFocus();
      await tester.pumpAndSettle();

      expect(find.text(AppText.errorDateBefore('1 January 2026')), findsOneWidget);
    });

    testWidgets('7. DateInputField validates future date when maxDate is today',
        (tester) async {
      final focusNode = FocusNode();
      final otherFocusNode = FocusNode();
      addTearDown(focusNode.dispose);
      addTearDown(otherFocusNode.dispose);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: Column(
              children: [
                DateInputField(
                  focusNode: focusNode,
                  label: 'Date',
                  maxDate: const DateOnly(2026, 9, 20),
                  todayForFutureCheck: const DateOnly(2026, 9, 20),
                ),
                AppTextField(focusNode: otherFocusNode),
              ],
            ),
          ),
        ),
      );

      focusNode.requestFocus();
      await tester.pump();
      await tester.enterText(find.byType(AppTextField).first, '21/09/2026');
      await tester.pump();
      otherFocusNode.requestFocus();
      await tester.pumpAndSettle();

      expect(find.text(AppText.errorFutureDate), findsOneWidget);
    });

    testWidgets('8. DateInputField clears to null when emptied and blurred',
        (tester) async {
      DateOnly? receivedDate = const DateOnly(2026, 5, 8);
      final focusNode = FocusNode();
      final otherFocusNode = FocusNode();
      addTearDown(focusNode.dispose);
      addTearDown(otherFocusNode.dispose);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: Column(
              children: [
                DateInputField(
                  focusNode: focusNode,
                  value: receivedDate,
                  label: 'Date',
                  onChanged: (d) => receivedDate = d,
                ),
                AppTextField(focusNode: otherFocusNode),
              ],
            ),
          ),
        ),
      );

      focusNode.requestFocus();
      await tester.pump();
      await tester.enterText(find.byType(AppTextField).first, '');
      await tester.pump();
      otherFocusNode.requestFocus();
      await tester.pumpAndSettle();

      expect(receivedDate, isNull);
      expect(find.text(AppText.errorInvalidDate), findsNothing);
    });

    testWidgets('9. DateInputField disabled state & calendar picker selection',
        (tester) async {
      Clock.setTestDateTime(DateTime(2026, 9, 20));
      addTearDown(Clock.reset);

      DateOnly? received;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: Column(
              children: [
                DateInputField(
                  value: const DateOnly(2026, 9, 20),
                  enabled: false,
                  label: 'Locked Date',
                  helperText: AppText.dateLockedHint,
                ),
                DateInputField(
                  value: const DateOnly(2026, 9, 20),
                  minDate: const DateOnly(2000, 1, 1),
                  maxDate: const DateOnly(2026, 9, 20),
                  label: 'Active Date',
                  onChanged: (d) => received = d,
                ),
              ],
            ),
          ),
        ),
      );

      expect(find.text(AppText.dateLockedHint), findsOneWidget);
      final buttons = find.byType(AppIconButton);
      expect(tester.widget<AppIconButton>(buttons.first).onPressed, isNull);
      expect(tester.widget<AppIconButton>(buttons.last).onPressed, isNotNull);

      await tester.tap(buttons.last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('15'));
      await tester.tap(find.text('Confirm'));
      await tester.pumpAndSettle();
      expect(received, equals(const DateOnly(2026, 9, 15)));
    });

    testWidgets(
        '10. Non-today maxDate shows errorDateAfter (not future) and rejects 3-digit years',
        (tester) async {
      Clock.setTestDateTime(DateTime(2026, 9, 20));
      addTearDown(Clock.reset);

      final focusNode = FocusNode();
      final otherFocusNode = FocusNode();
      addTearDown(focusNode.dispose);
      addTearDown(otherFocusNode.dispose);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: Column(
              children: [
                DateInputField(
                  focusNode: focusNode,
                  label: 'Date',
                  maxDate: const DateOnly(2026, 9, 15),
                ),
                AppTextField(focusNode: otherFocusNode),
              ],
            ),
          ),
        ),
      );

      // Entering 18/09/2026 (> maxDate 15 Sep, <= today 20 Sep) must say "Date cannot be after ..."
      focusNode.requestFocus();
      await tester.pump();
      await tester.enterText(find.byType(AppTextField).first, '18/09/2026');
      await tester.pump();
      otherFocusNode.requestFocus();
      await tester.pumpAndSettle();
      expect(find.text(AppText.errorDateAfter('15 September 2026')), findsOneWidget);
      expect(find.text(AppText.errorFutureDate), findsNothing);

      // Entering malformed 3-digit year 8/5/123 must be rejected as invalid date
      focusNode.requestFocus();
      await tester.pump();
      await tester.enterText(find.byType(AppTextField).first, '8/5/123');
      await tester.pump();
      otherFocusNode.requestFocus();
      await tester.pumpAndSettle();
      expect(find.text(AppText.errorInvalidDate), findsOneWidget);
    });
  });
}
