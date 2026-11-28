import 'package:flutter_test/flutter_test.dart';
import 'package:money_lending/core/domain/caps.dart';
import 'package:money_lending/core/domain/exceptions.dart';
import 'package:money_lending/core/engine/ledger_engine.dart';

void main() {
  group('Wire numbers: rupees (2 decimals)', () {
    test('15,432 paise gives "154.32" on export and round-trips exactly', () {
      const money = Money(15432);
      expect(money.toExportNum(), 154.32);

      final imported = Money.fromImportedDouble(154.32, strict: true);
      expect(imported.paise, 15432);
    });

    test('Strict mode rejects extra decimal places but accepts trailing zeros', () {
      final m1 = Money.fromImportedDouble(154.30, strict: true);
      expect(m1.paise, 15430);

      expect(
        () => Money.fromImportedDouble(154.321, strict: true, transactionId: 'TX-1', field: 'principal'),
        throwsA(
          isA<ImportPrecisionException>()
              .having((e) => e.transactionId, 'transactionId', 'TX-1')
              .having((e) => e.field, 'field', 'principal'),
        ),
      );
    });

    test('Legacy mode (strict: false) rounds half away from zero and triggers onRounded', () {
      int roundedCount = 0;
      final m = Money.fromImportedDouble(
        154.326,
        strict: false,
        onRounded: () => roundedCount++,
      );
      expect(m.paise, 15433);
      expect(roundedCount, 1);

      int floatNoiseCount = 0;
      final noise = Money.fromImportedDouble(
        0.30000000000000004,
        strict: false,
        onRounded: () => floatNoiseCount++,
      );
      expect(noise.paise, 30);
      expect(floatNoiseCount, 1);
    });

    test('Scientific notation / exponent format conversion', () {
      final m1 = Money.fromImportedDouble(-4e-3, strict: false);
      expect(m1.paise, 0);

      final m2 = Money.fromImportedDouble(1.5e3, strict: true);
      expect(m2.paise, 150000);
    });

    test('Vector test: rounding before negative check (D52)', () {
      int previewCount1 = 0;
      final legacyPrincipal1 = Money.fromImportedDouble(
        -0.004,
        strict: false,
        onRounded: () => previewCount1++,
      );
      expect(legacyPrincipal1.paise, 0);
      expect(previewCount1, 1);

      int previewCount2 = 0;
      final convertedVal2 = Money.fromImportedDouble(
        -0.006,
        strict: false,
        onRounded: () => previewCount2++,
      );
      expect(convertedVal2.paise, -1);
      expect(previewCount2, 1);
      expect(convertedVal2.isNegative, isTrue);

      final legacyPayment = Money.fromImportedDouble(-0.006, strict: false);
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
        final imported = Money.fromImportedDouble(exported, strict: true);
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
