import 'package:flutter_test/flutter_test.dart';
import 'package:money_lending/core/engine/ledger_engine.dart';
import 'package:money_lending/core/format/unit_formatters.dart';

void main() {
  group('§3 Item formulas and Golden Path integer calculations', () {
    test('Item golden path in integers: 5000 mg, 9000 bp, ₹14,500/g', () {
      const weightMg = 5000;
      const purityBp = 9000;
      const ratePerGram = Money(1450000); // ₹14,500.00 / g = 1,450,000 paise / g

      // Fine weight: 5000 * 9000 / 10,000 = 4500 mg
      final fineWeight = calculateFineWeightMg(weightMg, purityBp);
      expect(fineWeight, equals(4500));
      expect(formatWeight(fineWeight), equals('4.5'));

      // Item value: 5000 * 9000 * 1,450,000 / 10,000,000 = 6,525,000 paise = ₹65,250.00
      final itemVal = calculateItemValue(weightMg, purityBp, ratePerGram);
      expect(itemVal.paise, equals(6525000));
      expect(itemVal, equals(const Money(6525000)));

      // Lendable at 80% (8,000 bp): 6,525,000 * 8,000 / 10,000 = 5,220,000 paise = ₹52,200.00
      final lendable80 = calculateLendable(itemVal, 8000);
      expect(lendable80.paise, equals(5220000));
      expect(lendable80, equals(const Money(5220000)));

      // Lendable at 70% (7,000 bp): 6,525,000 * 7,000 / 10,000 = 4,567,500 paise = ₹45,675.00
      final lendable70 = calculateLendable(itemVal, 7000);
      expect(lendable70.paise, equals(4567500));
      expect(lendable70, equals(const Money(4567500)));
    });

    test('computeItemSubFormFigures bundles all three calculations synchronously', () {
      final figures = computeItemSubFormFigures(
        weightMg: 5000,
        purityBp: 9000,
        ratePerGram: const Money(1450000),
        lendPercentageBp: 8000,
      );
      expect(figures.fineWeightMg, equals(4500));
      expect(figures.itemValue, equals(const Money(6525000)));
      expect(figures.lendableAmount, equals(const Money(5220000)));
    });
  });
}
