import 'package:flutter_test/flutter_test.dart';
import 'package:money_lending/core/data/backup/backup_decode.dart';
import 'package:money_lending/core/domain/caps.dart';
import 'package:money_lending/core/domain/date_only.dart';
import 'package:money_lending/core/domain/exceptions.dart';
import 'package:money_lending/core/domain/record_type.dart';
import 'package:money_lending/core/engine/ledger_engine.dart';
import 'package:money_lending/core/format/date_formatter.dart';
import 'package:money_lending/core/format/money_formatter.dart';
import 'package:money_lending/core/format/unit_formatters.dart';
import 'package:money_lending/core/ui/app_text.dart';

void main() {
  group('§1.5 Pillar test vectors', () {
    test('formatCurrency vectors', () {
      expect(formatCurrency(const Money(15432)), '₹154.32');
      expect(formatCurrency(const Money(24500000)), '₹2,45,000.00');
      expect(formatCurrency(const Money(-50000)), '-₹500.00');
      expect(formatCurrency(Money.zero), '₹0.00'); // never "-₹0.00"
    });

    test('moneyFromImportedDouble legacy vectors (strict: false, formats 1.1 to 1.4)', () {
      expect(moneyFromImportedDouble(154.325), const Money(15433));
      expect(moneyFromImportedDouble(154.320875), const Money(15432));
      expect(moneyFromImportedDouble(0.1 + 0.2), const Money(30));
      expect(moneyFromImportedDouble(-0.004), Money.zero);
    });

    test('Strict path vectors (strict: true, formats 1.5 and later)', () {
      expect(moneyFromImportedDouble(154.32, strict: true), const Money(15432));
      expect(moneyFromImportedDouble(154.3, strict: true), const Money(15430));

      expect(
        () => moneyFromImportedDouble(154.325, strict: true),
        throwsA(isA<ImportPrecisionException>()),
      );
      expect(
        () => moneyFromImportedDouble(0.1 + 0.2, strict: true),
        throwsA(isA<ImportPrecisionException>()),
      );
      expect(
        () => moneyFromImportedDouble(-0.004, strict: true),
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

  group('§1.6 RecordLabels and RecordType [R4, D57]', () {
    test('Borrower domain flags and UI RecordLabels', () {
      const type = RecordType.borrower;
      final labels = RecordLabels.forType(type);

      expect(type.isBorrower, isTrue);
      expect(type.isLender, isFalse);
      expect(type.toWireString(), 'borrower');

      expect(labels.typeLabel, 'Lent to Borrower');
      expect(labels.dateLabel, 'Date lent');
      expect(labels.totalDueLabel, 'Total due today');
    });

    test('Lender domain flags and UI RecordLabels', () {
      const type = RecordType.lender;
      final labels = RecordLabels.forType(type);

      expect(type.isLender, isTrue);
      expect(type.isBorrower, isFalse);
      expect(type.toWireString(), 'lender');

      expect(labels.typeLabel, 'Borrowed from Lender');
      expect(labels.dateLabel, 'Date borrowed');
      expect(labels.totalDueLabel, 'Total due to lender today');
    });

    test('Modern RecordType wire string parsing rejects legacy strings', () {
      expect(RecordType.fromWireString('borrower'), RecordType.borrower);
      expect(RecordType.fromWireString('lender'), RecordType.lender);

      expect(() => RecordType.fromWireString('GIVEN'), throwsA(isA<ArgumentError>()));
      expect(() => RecordType.fromWireString('TAKEN'), throwsA(isA<ArgumentError>()));
      expect(() => RecordType.fromWireString('UNKNOWN'), throwsA(isA<ArgumentError>()));
    });

    test('Legacy GIVEN/TAKEN strings are mapped only in BackupDecode', () {
      expect(BackupDecode.decodeRecordType('GIVEN'), RecordType.borrower);
      expect(BackupDecode.decodeRecordType('given'), RecordType.borrower);
      expect(BackupDecode.decodeRecordType('TAKEN'), RecordType.lender);
      expect(BackupDecode.decodeRecordType('taken'), RecordType.lender);
      expect(BackupDecode.decodeRecordType('borrower'), RecordType.borrower);
      expect(BackupDecode.decodeRecordType('lender'), RecordType.lender);
    });
  });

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

  group('Wire numbers: rupees (2 decimals)', () {
    test('15,432 paise gives "154.32" on export and round-trips exactly', () {
      const money = Money(15432);
      expect(money.toExportNum(), 154.32);

      final imported = moneyFromImportedDouble(154.32, strict: true);
      expect(imported.paise, 15432);
    });

    test('Strict mode rejects extra decimal places but accepts trailing zeros', () {
      final m1 = moneyFromImportedDouble(154.30, strict: true);
      expect(m1.paise, 15430);

      expect(
        () => moneyFromImportedDouble(154.321, strict: true, transactionId: 'TX-1', field: 'principal'),
        throwsA(
          isA<ImportPrecisionException>()
              .having((e) => e.transactionId, 'transactionId', 'TX-1')
              .having((e) => e.field, 'field', 'principal'),
        ),
      );
    });

    test('Legacy mode (strict: false) rounds half away from zero and triggers onRounded', () {
      int roundedCount = 0;
      final m = moneyFromImportedDouble(
        154.326,
        strict: false,
        onRounded: () => roundedCount++,
      );
      expect(m.paise, 15433);
      expect(roundedCount, 1);

      int floatNoiseCount = 0;
      final noise = moneyFromImportedDouble(
        0.30000000000000004,
        strict: false,
        onRounded: () => floatNoiseCount++,
      );
      expect(noise.paise, 30);
      expect(floatNoiseCount, 1);
    });

    test('Scientific notation / exponent format conversion', () {
      final m1 = moneyFromImportedDouble(-4e-3, strict: false);
      expect(m1.paise, 0);

      final m2 = moneyFromImportedDouble(1.5e3, strict: true);
      expect(m2.paise, 150000);
    });

    test('Vector test: rounding before negative check (D52)', () {
      int previewCount1 = 0;
      final legacyPrincipal1 = moneyFromImportedDouble(
        -0.004,
        strict: false,
        onRounded: () => previewCount1++,
      );
      expect(legacyPrincipal1.paise, 0);
      expect(previewCount1, 1);

      int previewCount2 = 0;
      final convertedVal2 = moneyFromImportedDouble(
        -0.006,
        strict: false,
        onRounded: () => previewCount2++,
      );
      expect(convertedVal2.paise, -1);
      expect(previewCount2, 1);
      expect(convertedVal2.isNegative, isTrue);

      final legacyPayment = moneyFromImportedDouble(-0.006, strict: false);
      expect(legacyPayment.paise, -1);
    });
  });

  group('Wire numbers: weight (3 decimals)', () {
    test('mgToExportGrams and importedGramsToMg round-trip correctly', () {
      const weightMg = 1234;
      expect(mgToExportGrams(weightMg), 1.234);

      final imported = importedGramsToMg(1.234, strict: true);
      expect(imported, 1234);
    });

    test('Weight strict mode rejects > 3 decimals', () {
      expect(
        () => importedGramsToMg(1.2345, strict: true),
        throwsA(isA<ImportPrecisionException>()),
      );

      int roundCount = 0;
      final rounded = importedGramsToMg(1.2346, strict: false, onRounded: () => roundCount++);
      expect(rounded, 1235);
      expect(roundCount, 1);
    });
  });

  group('Wire numbers: percentages and rates (2 decimals)', () {
    test('bpToExportPercent and importedPercentToBp round-trip correctly', () {
      const rateBp = 200;
      expect(bpToExportPercent(rateBp), 2.0);

      final imported = importedPercentToBp(2.0, strict: true);
      expect(imported, 200);

      const rateBp2 = 125;
      expect(bpToExportPercent(rateBp2), 1.25);
      expect(importedPercentToBp(1.25, strict: true), 125);
    });

    test('Percent strict mode rejects > 2 decimals', () {
      expect(
        () => importedPercentToBp(1.234, strict: true),
        throwsA(isA<ImportPrecisionException>()),
      );
    });
  });

  group('Round-trip fidelity: import(export(v)) == v up to each cap', () {
    test('Money round-trips up to ₹100 crore cap', () {
      final values = <int>[
        0,
        1,
        100,
        15432,
        99999999,
        LedgerCaps.maxPrincipalPaise,
      ];

      for (final v in values) {
        final m = Money(v);
        final exported = m.toExportNum();
        final imported = moneyFromImportedDouble(exported, strict: true);
        expect(imported.paise, v, reason: 'Failed for Money $v paise');
      }
    });

    test('Weight round-trips up to 10 kg cap', () {
      final weights = <int>[
        0,
        1,
        1000,
        1234,
        9876543,
        LedgerCaps.maxItemWeightMg,
      ];

      for (final w in weights) {
        final exported = mgToExportGrams(w);
        final imported = importedGramsToMg(exported, strict: true);
        expect(imported, w, reason: 'Failed for weight $w mg');
      }
    });

    test('Percentage round-trips up to 10,000 bp cap', () {
      final rates = <int>[
        0,
        1,
        100,
        250,
        5000,
        LedgerCaps.maxInterestRateBp,
      ];

      for (final r in rates) {
        final exported = bpToExportPercent(r);
        final imported = importedPercentToBp(exported, strict: true);
        expect(imported, r, reason: 'Failed for rate $r bp');
      }
    });
  });
}
