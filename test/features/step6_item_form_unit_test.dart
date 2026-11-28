import 'package:flutter_test/flutter_test.dart';
import 'package:money_lending/core/domain/date_only.dart';
import 'package:money_lending/core/domain/risk.dart';
import 'package:money_lending/core/engine/ledger_engine.dart';
import 'package:money_lending/core/ui/app_text.dart';
import 'package:money_lending/features/record_entry/providers/item_entry_notifier.dart';

void main() {
  group('FIX-ITEM-FORM-1 Unit Tests (ItemEntryLogic & FIX-RATE-ASOF-1)', () {
    test('Golden path (v1-37): 5g / 90% / ₹14,500 / 80% and 70% lend %', () {
      var state = const ItemSubFormState(
        name: 'Gold Necklace',
        category: 'Gold',
        weightText: '5',
        purityText: '90',
        rateText: '14500',
        lendPercentText: '80',
      );
      state = ItemEntryLogic.evaluate(state);

      expect(state.isValid, isTrue);
      expect(state.fineWeightMg, equals(4500)); // 4.5 g
      expect(state.itemValue, equals(const Money(6525000))); // ₹65,250.00
      expect(state.lendableAmount, equals(const Money(5220000))); // ₹52,200.00

      // Change lend % to 70% -> Lendable ₹45,675.00
      state = state.copyWith(lendPercentText: '70');
      expect(state.fineWeightMg, equals(4500));
      expect(state.itemValue, equals(const Money(6525000)));
      expect(state.lendableAmount, equals(const Money(4567500))); // ₹45,675.00

      // Purity 100% -> Fine weight equals weight
      state = state.copyWith(purityText: '100');
      expect(state.fineWeightMg, equals(5000));
    });

    test('Invalid inputs produce exact messages and null figures (displayed as dash)',
        () {
      // Weight <= 0 -> "Weight must be greater than zero"
      final wZero = ItemEntryLogic.evaluate(
        const ItemSubFormState(
          weightText: '0',
          purityText: '90',
          rateText: '14500',
          lendPercentText: '80',
        ),
      );
      expect(wZero.weightError, equals(AppText.errorWeightMustBePositive));
      expect(wZero.fineWeightMg, isNull);
      expect(wZero.itemValue, isNull);
      expect(wZero.lendableAmount, isNull);
      expect(wZero.isValid, isFalse);

      // Weight > 10,000 g -> "Weight cannot exceed 10,000 g"
      final wCap = ItemEntryLogic.evaluate(
        const ItemSubFormState(weightText: '10000.001'),
      );
      expect(wCap.weightError, equals(AppText.errorWeightExceedsCap));

      // Weight > 3 decimals -> "Use at most 3 decimals"
      final wDec = ItemEntryLogic.evaluate(
        const ItemSubFormState(weightText: '5.1234'),
      );
      expect(wDec.weightError, equals(AppText.errorUseAtMost3Decimals));

      // Purity range & 2-decimal check
      final pRange = ItemEntryLogic.evaluate(
        const ItemSubFormState(purityText: '100.01'),
      );
      expect(pRange.purityError, equals(AppText.errorPurityRange));
      final pDec = ItemEntryLogic.evaluate(
        const ItemSubFormState(purityText: '91.667'),
      );
      expect(pDec.purityError, equals(AppText.errorUseAtMost2Decimals));

      // Rate checks: <= 0, > ₹1,00,000, > 2 decimals
      final rZero = ItemEntryLogic.evaluate(
        const ItemSubFormState(rateText: '0'),
      );
      expect(rZero.rateError, equals(AppText.errorRateMustBePositive));
      final rCap = ItemEntryLogic.evaluate(
        const ItemSubFormState(rateText: '100000.01'),
      );
      expect(rCap.rateError, equals('Rate cannot exceed ₹1,00,000.00 per gram'));
      final rDec = ItemEntryLogic.evaluate(
        const ItemSubFormState(rateText: '14500.123'),
      );
      expect(rDec.rateError, equals(AppText.errorUseAtMost2Decimals));

      // Lend % range & 2-decimal check
      final lRange = ItemEntryLogic.evaluate(
        const ItemSubFormState(lendPercentText: '0'),
      );
      expect(lRange.lendPercentError, equals(AppText.errorLendPercentRange));
      final lOver = ItemEntryLogic.evaluate(
        const ItemSubFormState(lendPercentText: '105'),
      );
      expect(lOver.lendPercentError, equals(AppText.errorLendPercentRange));
      final lDec = ItemEntryLogic.evaluate(
        const ItemSubFormState(lendPercentText: '75.125'),
      );
      expect(lDec.lendPercentError, equals(AppText.errorUseAtMost2Decimals));
    });

    test('FIX-RATE-ASOF-1: as-of rate resolution vs today fallback', () {
      const todayRate = ItemRate(
        id: 'r1',
        itemCategory: 'Gold',
        ratePerUnit: Money(1450000),
        effectiveDate: DateOnly(2026, 9, 20),
        updatedAt: 100,
      );
      const oldRate = ItemRate(
        id: 'r0',
        itemCategory: 'Gold',
        ratePerUnit: Money(1200000),
        effectiveDate: DateOnly(2026, 5, 1),
        updatedAt: 50,
      );

      final direct = resolveRateAutoFill(
        asOfRate: oldRate,
        currentRates: const [todayRate],
        category: 'gold',
      );
      expect(direct.rate, equals(const Money(1200000)));
      expect(direct.usedTodayFallback, isFalse);

      final fallback = resolveRateAutoFill(
        asOfRate: null,
        currentRates: const [todayRate],
        category: 'gold',
      );
      expect(fallback.rate, equals(const Money(1450000)));
      expect(fallback.usedTodayFallback, isTrue);
    });
  });
}
