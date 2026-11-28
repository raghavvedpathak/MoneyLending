import 'package:flutter_test/flutter_test.dart';
import 'package:money_lending/core/engine/ledger_engine.dart';
import 'package:money_lending/core/format/date_formatter.dart';
import 'package:money_lending/core/format/money_formatter.dart';

void main() {
  group('Hand-built Date formatting', () {
    test('formatDate outputs "20 September 2026"', () {
      final date = DateTime(2026, 9, 20);
      expect(formatDate(date), '20 September 2026');
    });

    test('formatMonthYear outputs "September 2026"', () {
      final date = DateTime(2026, 9, 20);
      expect(formatMonthYear(date), 'September 2026');
    });

    test('formatDate handles all months correctly', () {
      expect(formatDate(DateTime(2026, 1, 1)), '1 January 2026');
      expect(formatDate(DateTime(2026, 12, 31)), '31 December 2026');
    });
  });

  group('Hand-built Indian Money formatting', () {
    test('formatMoney outputs ₹2,45,000.00 exactly as required', () {
      const money = Money(24500000); // ₹2,45,000.00
      expect(formatMoney(money), '₹2,45,000.00');
    });

    test('Indian grouping progression', () {
      expect(formatPaise(0), '₹0.00');
      expect(formatPaise(50), '₹0.50');
      expect(formatPaise(500), '₹5.00');
      expect(formatPaise(5000), '₹50.00');
      expect(formatPaise(50000), '₹500.00');
      expect(formatPaise(500000), '₹5,000.00');
      expect(formatPaise(5000000), '₹50,000.00');
      expect(formatPaise(50000000), '₹5,00,000.00');
      expect(formatPaise(500000000), '₹50,00,000.00');
      expect(formatPaise(5000000000), '₹5,00,00,000.00'); // 5 crore
      expect(formatPaise(100000000000), '₹1,00,00,00,000.00'); // 100 crore cap
    });

    test('Negative money format', () {
      expect(formatPaise(-24500000), '-₹2,45,000.00');
      expect(formatPaise(-1), '-₹0.01');
    });
  });
}
