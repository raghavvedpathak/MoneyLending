import 'package:flutter_test/flutter_test.dart';
import 'package:money_lending/core/domain/date_only.dart';
import 'package:money_lending/core/domain/exceptions.dart';
import 'package:money_lending/core/engine/ledger_engine.dart';
import 'package:money_lending/core/format/date_formatter.dart';
import 'package:money_lending/core/format/money_formatter.dart';
import 'package:money_lending/core/format/unit_formatters.dart';

void main() {
  group('§1.5 Pillar test vectors', () {
    test('formatCurrency vectors', () {
      expect(formatCurrency(const Money(15432)), '₹154.32');
      expect(formatCurrency(const Money(24500000)), '₹2,45,000.00');
      expect(formatCurrency(const Money(-50000)), '-₹500.00');
      expect(formatCurrency(const Money(0)), '₹0.00'); // never "-₹0.00"
    });

    test('Money.fromImportedDouble legacy vectors (strict: false, formats 1.1 to 1.4)', () {
      expect(Money.fromImportedDouble(154.325), const Money(15433));
      expect(Money.fromImportedDouble(154.320875), const Money(15432));
      expect(Money.fromImportedDouble(0.1 + 0.2), const Money(30));
      expect(Money.fromImportedDouble(-0.004), const Money(0));
    });

    test('Strict path vectors (strict: true, formats 1.5 and later)', () {
      expect(Money.fromImportedDouble(154.32, strict: true), const Money(15432));
      expect(Money.fromImportedDouble(154.3, strict: true), const Money(15430));

      expect(
        () => Money.fromImportedDouble(154.325, strict: true),
        throwsA(isA<ImportPrecisionException>()),
      );
      expect(
        () => Money.fromImportedDouble(0.1 + 0.2, strict: true),
        throwsA(isA<ImportPrecisionException>()),
      );
      expect(
        () => Money.fromImportedDouble(-0.004, strict: true),
        throwsA(isA<ImportPrecisionException>()),
      );

      expect(importedGramsToMg(2.5, strict: true), 2500);
      expect(
        () => importedGramsToMg(2.5004, strict: true),
        throwsA(isA<ImportPrecisionException>()),
      );

      expect(importedPercentToBp(91.67, strict: true), 9167);
      expect(
        () => importedPercentToBp(91.666, strict: true),
        throwsA(isA<ImportPrecisionException>()),
      );
    });

    test('parseMoney UI input vectors', () {
      expect(parseMoney('154.325'), isNull);
      expect(parseMoney('-5'), isNull);
      expect(parseMoney('154.32'), const Money(15432));
    });

    test('formatDate vectors', () {
      expect(formatDate(DateTime(2026, 9, 20)), '20 September 2026');
      expect(formatDate(const DateOnly(2026, 9, 20)), '20 September 2026');
      expect(formatDate('2026-09-20'), '20 September 2026');
    });

    test('formatWeight and formatRate vectors (trailing zeros trimmed)', () {
      expect(formatWeight(4125), '4.125'); // 4125 mg == "4.125"
      expect(formatRate(200), '2'); // 200 bp == "2" (trailing zeros trimmed)
    });
  });
}
