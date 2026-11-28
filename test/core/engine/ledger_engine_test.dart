import 'package:flutter_test/flutter_test.dart';
import 'package:money_lending/core/domain/caps.dart';
import 'package:money_lending/core/domain/exceptions.dart';
import 'package:money_lending/core/engine/ledger_engine.dart';

void main() {
  group('Money extension type & arithmetic', () {
    test('Money is integer paise and supports safe arithmetic', () {
      const m1 = Money(15000);
      const m2 = Money(3500);

      expect((m1 + m2).paise, 18500);
      expect((m1 - m2).paise, 11500);
      expect((-m2).paise, -3500);
      expect((m2 * 3).paise, 10500);
      expect(m1 > m2, isTrue);
      expect(m2 < m1, isTrue);
      expect(m1.compareTo(m2) > 0, isTrue);
      expect(m1.isPositive, isTrue);
      expect(const Money(-500).isNegative, isTrue);
      expect(Money.zero.isZero, isTrue);
    });

    test('safeMultiply and safeAdd throw MoneyOverflowException on 64-bit int overflow', () {
      expect(() => safeMultiply(maxInt64, 2), throwsA(isA<MoneyOverflowException>()));
      expect(() => safeMultiply(minInt64, 2), throwsA(isA<MoneyOverflowException>()));
      expect(() => safeMultiply(-maxInt64, -2), throwsA(isA<MoneyOverflowException>()));
      expect(() => safeAdd(maxInt64, 1), throwsA(isA<MoneyOverflowException>()));
      expect(() => safeSubtract(minInt64, 1), throwsA(isA<MoneyOverflowException>()));
    });
  });

  group('mulDivRound and rounding half away from zero', () {
    test('roundHalfAwayFromZero rounds half away from zero exactly', () {
      expect(roundHalfAwayFromZero(15, 10), 2);
      expect(roundHalfAwayFromZero(14, 10), 1);
      expect(roundHalfAwayFromZero(5, 10), 1);
      expect(roundHalfAwayFromZero(4, 10), 0);
      expect(roundHalfAwayFromZero(0, 10), 0);

      expect(roundHalfAwayFromZero(-15, 10), -2);
      expect(roundHalfAwayFromZero(-14, 10), -1);
      expect(roundHalfAwayFromZero(-5, 10), -1);
      expect(roundHalfAwayFromZero(-4, 10), 0);
    });

    test('mulDivRound checks partial products and handles factor combinations', () {
      expect(mulDivRound(150, 10), 15);
      expect(mulDivRound(155, 10), 16);
      expect(mulDivRound(100, 200, 10), 2000);
      expect(mulDivRound(10, 20, 30, 100), 60);

      expect(
        () => mulDivRound(maxInt64, 2, 1),
        throwsA(isA<MoneyOverflowException>()),
      );
    });

    test('Interest formula: mulDivRound(principalPaise * rateBp * halfMonths, 20000)', () {
      const principal = Money(10000000);
      final interest = calculateInterest(
        originalPrincipal: principal,
        rateBp: 200,
        halfMonths: 2,
      );
      expect(interest.paise, 200000);

      final halfMonthInterest = calculateInterest(
        originalPrincipal: principal,
        rateBp: 200,
        halfMonths: 1,
      );
      expect(halfMonthInterest.paise, 100000);

      final roundedInterest1 = calculateInterest(
        originalPrincipal: const Money(10005),
        rateBp: 200,
        halfMonths: 1,
      );
      expect(roundedInterest1.paise, 100);

      final roundedInterest2 = calculateInterest(
        originalPrincipal: const Money(10050),
        rateBp: 200,
        halfMonths: 1,
      );
      expect(roundedInterest2.paise, 101);
    });

    test('Hard caps: worst-case interest and item value numerators stay within 64-bit limits', () {
      const maxP = LedgerCaps.maxPrincipalPaise;
      const maxR = LedgerCaps.maxInterestRateBp;
      const maxH = LedgerCaps.maxLoanHalfMonths;

      expect(maxP, 100000000000);
      expect(maxR, 10000);
      expect(maxH, 1200);

      final worstNumerator = safeMultiply(safeMultiply(maxP, maxR), maxH);
      expect(worstNumerator, LedgerCaps.worstCaseInterestNumerator);
      expect(worstNumerator < maxInt64, isTrue);

      final maxInterest = calculateInterest(
        originalPrincipal: LedgerCaps.maxPrincipal,
        rateBp: maxR,
        halfMonths: maxH,
      );
      expect(maxInterest.paise, 60000000000000);
    });
  });
}
