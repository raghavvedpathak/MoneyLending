import 'package:flutter_test/flutter_test.dart';
import 'package:money_lending/core/domain/date_only.dart';
import 'package:money_lending/core/engine/ledger_engine.dart';

void main() {
  group('§3 getMonthsBetween (v1-37 §5.2)', () {
    test('3.1 getMonthsBetween test table: all 17 rows asserted digit-for-digit (R5, D9)', () {
      final table = <({DateOnly start, DateOnly end, double expected, String note})>[
        // Row 1
        (
          start: const DateOnly(2026, 1, 31),
          end: const DateOnly(2026, 3, 5),
          expected: 1.5,
          note: 'rollover, adjustedDays = 28 − 31 + 5 = 2',
        ),
        // Row 2
        (
          start: const DateOnly(2026, 1, 1),
          end: const DateOnly(2026, 1, 1),
          expected: 0.0,
          note: 'same day, dayDiff 0',
        ),
        // Row 3
        (
          start: const DateOnly(2026, 1, 1),
          end: const DateOnly(2026, 1, 16),
          expected: 0.5,
          note: 'dayDiff 15: not > 15, is > 0',
        ),
        // Row 4
        (
          start: const DateOnly(2026, 1, 1),
          end: const DateOnly(2026, 1, 17),
          expected: 1.0,
          note: 'dayDiff 16 > 15',
        ),
        // Row 5
        (
          start: const DateOnly(2026, 1, 1),
          end: const DateOnly(2026, 2, 1),
          expected: 1.0,
          note: 'dayDiff 0',
        ),
        // Row 6
        (
          start: const DateOnly(2026, 1, 31),
          end: const DateOnly(2026, 2, 28),
          expected: 1.0,
          note: 'rollover, adjustedDays = 31 − 31 + 28 = 28',
        ),
        // Row 7
        (
          start: const DateOnly(2026, 12, 15),
          end: const DateOnly(2027, 1, 1),
          expected: 1.0,
          note: 'rollover across a year, adjustedDays = 31 − 15 + 1 = 17',
        ),
        // Row 8
        (
          start: const DateOnly(2026, 1, 1),
          end: const DateOnly(2027, 1, 1),
          expected: 12.0,
          note: 'full year',
        ),
        // Row 9
        (
          start: const DateOnly(2026, 3, 5),
          end: const DateOnly(2026, 3, 5),
          expected: 0.0,
          note: 'same day',
        ),
        // Row 10
        (
          start: const DateOnly(2026, 1, 15),
          end: const DateOnly(2026, 1, 1),
          expected: 0.0,
          note: 'end before start, floored at 0',
        ),
        // Row 11
        (
          start: const DateOnly(2026, 1, 31),
          end: const DateOnly(2026, 3, 1),
          expected: 1.0,
          note: 'adjustedDays = 28 − 31 + 1 = −2, adds nothing',
        ),
        // Row 12
        (
          start: const DateOnly(2026, 1, 30),
          end: const DateOnly(2026, 3, 2),
          expected: 1.0,
          note: 'adjustedDays = 28 − 30 + 2 = 0, adds nothing',
        ),
        // Row 13
        (
          start: const DateOnly(2026, 9, 20),
          end: const DateOnly(2026, 10, 5),
          expected: 0.5,
          note: 'adjustedDays = 30 − 20 + 5 = 15, not > 15',
        ),
        // Row 14
        (
          start: const DateOnly(2026, 9, 20),
          end: const DateOnly(2026, 10, 6),
          expected: 1.0,
          note: 'adjustedDays = 16 > 15',
        ),
        // Row 15
        (
          start: const DateOnly(2026, 9, 20),
          end: const DateOnly(2026, 11, 25),
          expected: 2.5,
          note: 'dayDiff 5',
        ),
        // Row 16
        (
          start: const DateOnly(2028, 1, 31),
          end: const DateOnly(2028, 2, 29),
          expected: 1.0,
          note: 'adjustedDays = 31 − 31 + 29 = 29',
        ),
        // Row 17
        (
          start: const DateOnly(2028, 1, 31),
          end: const DateOnly(2028, 3, 1),
          expected: 1.0,
          note: 'Feb 2028 has 29 days: 29 − 31 + 1 = −1, adds nothing',
        ),
      ];

      for (int i = 0; i < table.length; i++) {
        final row = table[i];
        final actual = getMonthsBetween(row.start, row.end);
        expect(
          actual,
          equals(row.expected),
          reason: 'Row ${i + 1} failed: ${row.start} to ${row.end} (${row.note}). '
              'Expected ${row.expected}, got $actual',
        );
      }
    });

    test('Basic exact months and half-month intervals', () {
      expect(getMonthsBetween(const DateOnly(2026, 1, 1), const DateOnly(2026, 1, 1)), equals(0.0));
      expect(getMonthsBetween(const DateOnly(2026, 1, 1), const DateOnly(2026, 2, 1)), equals(1.0));
      expect(getMonthsBetween(const DateOnly(2026, 1, 1), const DateOnly(2026, 3, 1)), equals(2.0));
      expect(getMonthsBetween(const DateOnly(2026, 1, 1), const DateOnly(2027, 1, 1)), equals(12.0));
    });

    test('dayDiff >= 0 rules: 0 -> 0.0, 1..15 -> 0.5, >15 -> 1.0', () {
      const start = DateOnly(2026, 1, 10);

      // dayDiff == 0
      expect(getMonthsBetween(start, const DateOnly(2026, 2, 10)), equals(1.0));

      // dayDiff == 1 (11 - 10) -> +0.5
      expect(getMonthsBetween(start, const DateOnly(2026, 2, 11)), equals(1.5));

      // dayDiff == 15 (25 - 10) -> +0.5
      expect(getMonthsBetween(start, const DateOnly(2026, 2, 25)), equals(1.5));

      // dayDiff == 16 (26 - 10) -> +1.0
      expect(getMonthsBetween(start, const DateOnly(2026, 2, 26)), equals(2.0));
    });

    test('dayDiff < 0 rules with adjustedDays across different month lengths', () {
      // Start on 31 Jan, end on 1 March 2026
      // months = (2026-2026)*12 + (3-1) = 2. dayDiff = 1 - 31 = -30.
      // months -= 1 (1). addMonths(start, 1) = addMonths(2026-01-31, 1) = 2026-02-28.
      // daysInPrevMonth = 28. adjustedDays = 28 - 31 + 1 = -2 <= 0.
      // frac = 0. Total = 1.0.
      expect(getMonthsBetween(const DateOnly(2026, 1, 31), const DateOnly(2026, 3, 1)), equals(1.0));

      // Start on 20 Jan 2026, end on 5 Feb 2026
      // months = 1. dayDiff = 5 - 20 = -15.
      // months -= 1 (0). addMonths(2026-01-20, 0) = 2026-01-20.
      // daysInPrevMonth = 31. adjustedDays = 31 - 20 + 5 = 16 > 15 -> +1.0.
      // Total = 0 + 1.0 = 1.0.
      expect(getMonthsBetween(const DateOnly(2026, 1, 20), const DateOnly(2026, 2, 5)), equals(1.0));

      // Start on 20 Jan 2026, end on 2 Feb 2026
      // adjustedDays = 31 - 20 + 2 = 13 (between 1 and 15) -> +0.5.
      expect(getMonthsBetween(const DateOnly(2026, 1, 20), const DateOnly(2026, 2, 2)), equals(0.5));
    });

    test('Floors at 0 when end is before start', () {
      expect(getMonthsBetween(const DateOnly(2026, 5, 1), const DateOnly(2026, 4, 1)), equals(0.0));
      expect(getMonthsBetween(const DateOnly(2026, 5, 1), const DateOnly(2025, 5, 1)), equals(0.0));
    });

    test('Monotonicity: For a fixed start, a later end date NEVER gives a smaller result', () {
      const start = DateOnly(2026, 1, 15);
      double lastResult = 0.0;

      for (int m = 1; m <= 12; m++) {
        final days = daysInMonth(2026, m);
        for (int d = 1; d <= days; d++) {
          final end = DateOnly(2026, m, d);
          if (end < start) continue;
          final result = getMonthsBetween(start, end);
          expect(result >= lastResult, isTrue,
              reason: 'Monotonicity failed at end date $end: $result < $lastResult');
          lastResult = result;
        }
      }
    });

    test('Every result is a multiple of 0.5', () {
      const start = DateOnly(2026, 1, 1);
      for (int m = 1; m <= 12; m++) {
        for (int d = 1; d <= 28; d++) {
          final end = DateOnly(2026, m, d);
          final res = getMonthsBetween(start, end);
          final doubled = res * 2;
          expect(doubled, equals(doubled.roundToDouble()),
              reason: 'Result $res for $end is not a multiple of 0.5');
        }
      }
    });

    test('getCalendarMonthsAndDays returns exact calendar months and remaining days', () {
      expect(
        getCalendarMonthsAndDays(const DateOnly(2026, 1, 1), const DateOnly(2026, 12, 18)),
        equals((months: 11, days: 17)),
      );
      expect(
        getCalendarMonthsAndDays(const DateOnly(2026, 7, 20), const DateOnly(2026, 9, 20)),
        equals((months: 2, days: 0)),
      );
      expect(
        getCalendarMonthsAndDays(const DateOnly(2026, 1, 20), const DateOnly(2026, 2, 5)),
        equals((months: 0, days: 16)),
      );
      expect(
        getCalendarMonthsAndDays(const DateOnly(2026, 5, 1), const DateOnly(2026, 4, 1)),
        equals((months: 0, days: 0)),
      );
    });
  });
}
