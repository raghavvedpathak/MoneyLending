import 'package:flutter_test/flutter_test.dart';
import 'package:money_lending/core/domain/date_only.dart';
import 'package:money_lending/core/engine/ledger_engine.dart';

void main() {
  group('§3 addMonths & daysBetween (R611-3, v1-37 §5.2)', () {
    test('The five required addMonths tests pass exactly', () {
      // 1. 2026-09-20 + 2 -> 2026-11-20
      expect(
        addMonths(const DateOnly(2026, 9, 20), 2),
        equals(const DateOnly(2026, 11, 20)),
      );

      // 2. 2026-12-31 + 2 -> 2027-02-28
      expect(
        addMonths(const DateOnly(2026, 12, 31), 2),
        equals(const DateOnly(2027, 2, 28)),
      );

      // 3. 2027-12-31 + 2 -> 2028-02-29 (Leap year)
      expect(
        addMonths(const DateOnly(2027, 12, 31), 2),
        equals(const DateOnly(2028, 2, 29)),
      );

      // 4. 2026-01-31 + 1 -> 2026-02-28
      expect(
        addMonths(const DateOnly(2026, 1, 31), 1),
        equals(const DateOnly(2026, 2, 28)),
      );

      // 5. 2026-03-15 + (-4) -> 2025-11-15
      expect(
        addMonths(const DateOnly(2026, 3, 15), -4),
        equals(const DateOnly(2025, 11, 15)),
      );
    });

    test('daysBetween(2026-03-07, 2026-03-09) == 2 on any timezone', () {
      expect(
        daysBetween(const DateOnly(2026, 3, 7), const DateOnly(2026, 3, 9)),
        equals(2),
      );
    });

    test('daysBetween handles month and year boundaries correctly', () {
      expect(
        daysBetween(const DateOnly(2026, 1, 31), const DateOnly(2026, 2, 1)),
        equals(1),
      );
      expect(
        daysBetween(const DateOnly(2026, 12, 31), const DateOnly(2027, 1, 1)),
        equals(1),
      );
    });
  });
}
