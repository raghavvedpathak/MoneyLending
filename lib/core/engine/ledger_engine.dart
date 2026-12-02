// ============================================================================
// TABLE OF CONTENTS
// ============================================================================
// 1. NUMBERS: Money, mulDivRound, safe arithmetic, D52 converters
// 2. DATES: addMonths, daysInMonth, daysBetween, getMonthsBetween, accrualEndDate
// 3. ITEMS: fine weight, item value, lendable, totals, live item value
// 4. INTEREST AND PAYMENTS: calculateInterestForPeriod, allocatePayment,
//    reallocatePayments, checkPaymentInsert, checkPaymentDelete,
//    legacyRuleTotalDue, calculateRecordFinancials
// 5. COLLATERAL AND RISK: usableRate, computeRecordRisks, computeCollectionAlerts,
//    computeCollateralOverdue, getOverdue, mergeOverdueRecords,
//    categoriesMissingRates, resolveProfitState
// 6. AGGREGATES: getDashboard, getBorrowerReports, getLenderReports, getMonthlyInterest
// 7. IDS: prefix functions, formatDisplayId, nextSequence
// 8. DECISION RULES: shouldNotify, shouldTriggerAutomaticBackup, pinLockoutSchedule
// ============================================================================

import 'dart:math' as math;

import '../domain/caps.dart';
import '../domain/dashboard_stats.dart';
import '../domain/date_only.dart';
import '../domain/enums.dart';
import '../domain/exceptions.dart';
import '../domain/financials.dart';
import '../domain/ledger_item.dart';
import '../domain/ledger_record.dart';
import '../domain/overdue.dart';
import '../domain/payment.dart';
import '../domain/record_type.dart';
import '../domain/reports.dart';
import '../domain/risk.dart';

// ============================================================================
// 1. NUMBERS
// ============================================================================

const int maxInt64 = 0x7fffffffffffffff; // 9,223,372,036,854,775,807
const int minInt64 = -0x8000000000000000; // -9,223,372,036,854,775,808

/// Interest formula divisor: 20,000 (appears as literal only in this file).
const int interestDivisor = 20000;

/// Max half-months bound: 1,200 (600 months).
const int maxHalfMonthsBound = 1200;

/// Item value calculation divisor: 10,000,000 (purityBp 10,000 * mg-to-g 1,000).
const int itemValueDivisor = 10000000;

/// Lendable calculation divisor: 10,000 (lendPercentageBp).
const int lendableDivisor = 10000;

/// Safely multiplies two 64-bit integers, throwing [MoneyOverflowException] if the
/// result exceeds the 64-bit signed integer range.
int safeMultiply(int a, int b) {
  if (a == 0 || b == 0) return 0;
  if (a > 0) {
    if (b > 0) {
      if (a > maxInt64 ~/ b) {
        throw const MoneyOverflowException('Multiplication overflow in partial product');
      }
    } else {
      if (b < minInt64 ~/ a) {
        throw const MoneyOverflowException('Multiplication overflow in partial product');
      }
    }
  } else {
    if (b > 0) {
      if (a < minInt64 ~/ b) {
        throw const MoneyOverflowException('Multiplication overflow in partial product');
      }
    } else {
      if (a == minInt64 || b == minInt64) {
        throw const MoneyOverflowException('Multiplication overflow in partial product');
      }
      if (-a > maxInt64 ~/ (-b)) {
        throw const MoneyOverflowException('Multiplication overflow in partial product');
      }
    }
  }
  return a * b;
}

/// Safely adds two 64-bit integers, throwing [MoneyOverflowException] on overflow.
int safeAdd(int a, int b) {
  if (b > 0 && a > maxInt64 - b) {
    throw const MoneyOverflowException('Addition overflow');
  }
  if (b < 0 && a < minInt64 - b) {
    throw const MoneyOverflowException('Addition overflow');
  }
  return a + b;
}

/// Safely subtracts two 64-bit integers, throwing [MoneyOverflowException] on overflow.
int safeSubtract(int a, int b) {
  if (b < 0 && a > maxInt64 + b) {
    throw const MoneyOverflowException('Subtraction overflow');
  }
  if (b > 0 && a < minInt64 + b) {
    throw const MoneyOverflowException('Subtraction overflow');
  }
  return a - b;
}

/// Rounds integer division [numerator] / [denominator] half away from zero.
int roundHalfAwayFromZero(int numerator, int denominator) {
  if (denominator == 0) {
    throw ArgumentError.value(denominator, 'denominator', 'Denominator cannot be zero');
  }
  if (numerator == 0) return 0;

  int num = numerator;
  int den = denominator;
  if (den < 0) {
    if (num == minInt64 || den == minInt64) {
      final bigNum = -BigInt.from(num);
      final bigDen = -BigInt.from(den);
      final q = (bigNum ~/ bigDen).toInt();
      final r = (bigNum.remainder(bigDen)).abs();
      if (r * BigInt.from(2) >= bigDen) {
        return num >= 0 ? q - 1 : q + 1;
      }
      return q;
    }
    num = -num;
    den = -den;
  }

  final quotient = num ~/ den;
  final remainder = num.remainder(den).abs();

  if (remainder >= (den + 1) ~/ 2) {
    return num >= 0 ? quotient + 1 : quotient - 1;
  }
  return quotient;
}

/// Multiply and divide with half-away-from-zero rounding.
/// Intermediates stay 64-bit integers; throws [MoneyOverflowException] on overflow.
int mulDivRound(int a, int b, [int? c, int? d]) {
  if (c == null && d == null) {
    return roundHalfAwayFromZero(a, b);
  } else if (d == null) {
    final denom = c!;
    final prod = safeMultiply(a, b);
    return roundHalfAwayFromZero(prod, denom);
  } else {
    final factor3 = c!;
    final denom = d;
    final prod1 = safeMultiply(a, b);
    final prod2 = safeMultiply(prod1, factor3);
    return roundHalfAwayFromZero(prod2, denom);
  }
}

/// Normalizes decimal or scientific notation string to standard `intPart.fracPart`.
String normalizeDecimalString(String raw) {
  String s = raw.trim();
  final eIndex = s.indexOf(RegExp(r'[eE]'));
  if (eIndex == -1) return s;

  final mantissaStr = s.substring(0, eIndex);
  final exponentStr = s.substring(eIndex + 1);
  final exponent = int.parse(exponentStr);

  String sign = '';
  String m = mantissaStr;
  if (m.startsWith('-')) {
    sign = '-';
    m = m.substring(1);
  } else if (m.startsWith('+')) {
    m = m.substring(1);
  }

  String intPart;
  String fracPart;
  final dotIdx = m.indexOf('.');
  if (dotIdx == -1) {
    intPart = m;
    fracPart = '';
  } else {
    intPart = m.substring(0, dotIdx);
    fracPart = m.substring(dotIdx + 1);
  }

  if (exponent == 0) {
    return fracPart.isEmpty ? '$sign$intPart' : '$sign$intPart.$fracPart';
  } else if (exponent > 0) {
    if (exponent >= fracPart.length) {
      final zerosToAdd = exponent - fracPart.length;
      return '$sign$intPart$fracPart${'0' * zerosToAdd}';
    } else {
      final newInt = '$intPart${fracPart.substring(0, exponent)}';
      final newFrac = fracPart.substring(exponent);
      return '$sign$newInt.$newFrac';
    }
  } else {
    final shiftLeft = -exponent;
    if (shiftLeft < intPart.length) {
      final splitPos = intPart.length - shiftLeft;
      final newInt = intPart.substring(0, splitPos);
      final newFrac = '${intPart.substring(splitPos)}$fracPart';
      return '$sign$newInt.$newFrac';
    } else {
      final leadingZeros = shiftLeft - intPart.length;
      final newFrac = '${'0' * leadingZeros}$intPart$fracPart';
      return '${sign}0.$newFrac';
    }
  }
}

/// Converts a decimal string into integer units with half-away-from-zero rounding.
int parseDecimalToIntegerUnits(
  Object rawValue, {
  required int targetDecimals,
  required bool strict,
  void Function()? onRounded,
  String? transactionId,
  String? field,
}) {
  final normalized = normalizeDecimalString(rawValue.toString());

  bool isNegative = false;
  String s = normalized;
  if (s.startsWith('-')) {
    isNegative = true;
    s = s.substring(1);
  } else if (s.startsWith('+')) {
    s = s.substring(1);
  }

  final dotIndex = s.indexOf('.');
  String intPartStr = dotIndex == -1 ? s : s.substring(0, dotIndex);
  String fracPartStr = dotIndex == -1 ? '' : s.substring(dotIndex + 1);

  if (intPartStr.isEmpty) intPartStr = '0';

  final effectiveFracPart = fracPartStr.replaceFirst(RegExp(r'0+$'), '');
  final effectiveDecimals = effectiveFracPart.length;

  if (strict && effectiveDecimals > targetDecimals) {
    throw ImportPrecisionException(
      'Value has $effectiveDecimals decimal places (max allowed: $targetDecimals): $rawValue',
      transactionId: transactionId,
      field: field,
    );
  }

  if (!strict && effectiveDecimals > targetDecimals) {
    onRounded?.call();
  }

  String mainFrac = '';
  if (fracPartStr.length <= targetDecimals) {
    mainFrac = fracPartStr.padRight(targetDecimals, '0');
  } else {
    mainFrac = fracPartStr.substring(0, targetDecimals);
  }

  BigInt baseUnits = BigInt.parse(intPartStr);
  final tenPow = BigInt.from(10).pow(targetDecimals);
  baseUnits = baseUnits * tenPow + (mainFrac.isEmpty ? BigInt.zero : BigInt.parse(mainFrac));

  if (fracPartStr.length > targetDecimals) {
    final nextDigitChar = fracPartStr[targetDecimals];
    final nextDigit = int.parse(nextDigitChar);
    if (nextDigit >= 5) {
      baseUnits += BigInt.one;
    }
  }

  if (isNegative) {
    baseUnits = -baseUnits;
  }

  if (baseUnits > BigInt.from(maxInt64) || baseUnits < BigInt.from(minInt64)) {
    throw const MoneyOverflowException('Converted decimal exceeds 64-bit integer range');
  }

  return baseUnits.toInt();
}

/// Builds export decimal text from integer paise: 15,432 paise gives 154.32.
num paiseToExportNum(int paise) {
  final isNegative = paise < 0;
  final absPaise = paise.abs();
  final rupees = absPaise ~/ 100;
  final rem = (absPaise % 100).toString().padLeft(2, '0');
  final signStr = isNegative ? '-' : '';
  return num.parse('$signStr$rupees.$rem');
}

// region double-allowed
/// D52 wire converters: converts double/num to integer domain units.
int importedRupeesToPaise(
  num d, {
  bool strict = false,
  void Function()? onRounded,
  String? transactionId,
  String? field,
}) {
  return parseDecimalToIntegerUnits(
    d,
    targetDecimals: 2,
    strict: strict,
    onRounded: onRounded,
    transactionId: transactionId,
    field: field,
  );
}

int importedGramsToMg(
  num d, {
  bool strict = false,
  void Function()? onRounded,
  String? transactionId,
  String? field,
}) {
  return parseDecimalToIntegerUnits(
    d,
    targetDecimals: 3,
    strict: strict,
    onRounded: onRounded,
    transactionId: transactionId,
    field: field,
  );
}

num mgToExportGrams(int mg) {
  final isNegative = mg < 0;
  final absMg = mg.abs();
  final grams = absMg ~/ 1000;
  final rem = (absMg % 1000).toString().padLeft(3, '0');
  final signStr = isNegative ? '-' : '';
  return num.parse('$signStr$grams.$rem');
}

int importedPercentToBp(
  num d, {
  bool strict = false,
  void Function()? onRounded,
  String? transactionId,
  String? field,
}) {
  return parseDecimalToIntegerUnits(
    d,
    targetDecimals: 2,
    strict: strict,
    onRounded: onRounded,
    transactionId: transactionId,
    field: field,
  );
}

num bpToExportPercent(int bp) {
  final isNegative = bp < 0;
  final absBp = bp.abs();
  final percent = absBp ~/ 100;
  final rem = (absBp % 100).toString().padLeft(2, '0');
  final signStr = isNegative ? '-' : '';
  return num.parse('$signStr$percent.$rem');
}
// endregion

/// §1.1 Money representation: integer paise extension type over [int].
extension type const Money(int paise) {
  static const Money zero = Money(0);

  bool get isNegative => paise < 0;
  bool get isPositive => paise > 0;
  bool get isZero => paise == 0;

  Money get abs => Money(paise.abs());

  Money operator +(Money other) => Money(safeAdd(paise, other.paise));
  Money operator -(Money other) => Money(safeSubtract(paise, other.paise));
  Money operator -() {
    if (paise == minInt64) {
      throw const MoneyOverflowException('Negation overflow on minInt64');
    }
    return Money(-paise);
  }

  Money operator *(int factor) => Money(safeMultiply(paise, factor));

  bool operator <(Money other) => paise < other.paise;
  bool operator <=(Money other) => paise <= other.paise;
  bool operator >(Money other) => paise > other.paise;
  bool operator >=(Money other) => paise >= other.paise;

  int compareTo(Money other) => paise.compareTo(other.paise);

  num toExportNum() => paiseToExportNum(paise);

  factory Money.fromImportedDouble(
    num d, {
    bool strict = false,
    void Function()? onRounded,
    String? transactionId,
    String? field,
  }) {
    return Money(
      importedRupeesToPaise(
        d,
        strict: strict,
        onRounded: onRounded,
        transactionId: transactionId,
        field: field,
      ),
    );
  }
}

/// Engine extension on Iterable of Money.
extension MoneyIterableExtension on Iterable<Money> {
  Money sum() {
    int total = 0;
    for (final m in this) {
      total = safeAdd(total, m.paise);
    }
    return Money(total);
  }
}

// ============================================================================
// 2. DATES
// ============================================================================

int _floorDiv12(int n) => n >= 0 ? n ~/ 12 : -((-n + 11) ~/ 12);

bool _isLeapYear(int year) =>
    (year % 4 == 0) && (year % 100 != 0 || year % 400 == 0);

/// Returns the number of days in [month] of [year] (DST-safe, pure integer).
int daysInMonth(int year, int month) {
  final zeroBased = year * 12 + (month - 1);
  final normYear = _floorDiv12(zeroBased);
  final normMonth = zeroBased - normYear * 12 + 1;
  switch (normMonth) {
    case 1:
    case 3:
    case 5:
    case 7:
    case 8:
    case 10:
    case 12:
      return 31;
    case 4:
    case 6:
    case 9:
    case 11:
      return 30;
    case 2:
      return _isLeapYear(normYear) ? 29 : 28;
    default:
      return 30;
  }
}

/// Converts a Gregorian calendar date to serial days using integer arithmetic.
int _daysFromCivil(int y, int m, int d) {
  final yr = m <= 2 ? y - 1 : y;
  final era = yr >= 0 ? yr ~/ 400 : (yr - 399) ~/ 400;
  final yoe = yr - era * 400;
  final doy = (153 * (m + (m > 2 ? -3 : 9)) + 2) ~/ 5 + d - 1;
  final doe = yoe * 365 + yoe ~/ 4 - yoe ~/ 100 + doy;
  return era * 146097 + doe - 719468;
}

/// Returns the number of calendar days between [from] and [to] (DST-safe).
int daysBetween(DateOnly from, DateOnly to) =>
    _daysFromCivil(to.year, to.month, to.day) -
    _daysFromCivil(from.year, from.month, from.day);

/// Adds [months] to [date], preserving day-of-month and clamping to month end.
/// Uses floor() division for negative month index.
DateOnly addMonths(DateOnly date, int months) {
  final totalMonths = (date.year * 12 + (date.month - 1)) + months;
  final targetYear = _floorDiv12(totalMonths);
  final targetMonth = totalMonths - targetYear * 12 + 1;
  final maxDays = daysInMonth(targetYear, targetMonth);
  final targetDay = math.min(date.day, maxDays);
  return DateOnly(targetYear, targetMonth, targetDay);
}

// region double-allowed
/// Returns the number of months between two dates as multiples of 0.5.
/// Transcribes v1-37 section 5.2 exactly.
double getMonthsBetween(DateOnly start, DateOnly end) {
  if (end < start) {
    return 0.0;
  }
  int months = (end.year - start.year) * 12 + (end.month - start.month);
  final dayDiff = end.day - start.day;
  double frac = 0.0;

  if (dayDiff >= 0) {
    if (dayDiff > 15) {
      frac = 1.0;
    } else if (dayDiff > 0) {
      frac = 0.5;
    }
  } else {
    months -= 1;
    final prevTarget = addMonths(start, months);
    final daysInPrevMonth = daysInMonth(prevTarget.year, prevTarget.month);
    final adjustedDays = daysInPrevMonth - start.day + end.day;
    if (adjustedDays > 15) {
      frac = 1.0;
    } else if (adjustedDays > 0) {
      frac = 0.5;
    }
  }

  final result = months + frac;
  return result < 0.0 ? 0.0 : result;
}

/// Returns the half-month accrual period count between [start] and [end],
/// clamped to 0..[maxHalfMonthsBound].
int getHalfMonthsBetween(DateOnly start, DateOnly end) {
  final raw = (getMonthsBetween(start, end) * 2).round();
  return math.max(0, math.min(raw, maxHalfMonthsBound));
}
// endregion

/// Computes the effective accrual end date: min(endDate, target, addMonths(startDate, 600)).
DateOnly accrualEndDate(LedgerRecord record, DateOnly target) {
  final capDate = addMonths(record.startDate, LedgerCaps.maxLoanMonths); // 600 months
  DateOnly eff = target;
  if (record.endDate != null && record.endDate! < eff) {
    eff = record.endDate!;
  }
  if (capDate < eff) {
    eff = capDate;
  }
  return eff;
}

// ============================================================================
// 3. ITEMS
// ============================================================================

/// Calculates fine weight in milligrams = weightMg * purityBp / 10,000.
int calculateFineWeightMg(int weightMg, int purityBp) {
  return mulDivRound(weightMg, purityBp, 10000);
}

/// Calculates item value in paise = weightMg * purityBp * ratePaise / 10,000,000.
Money calculateItemValue(int weightMg, int purityBp, Money ratePaisePerGram) {
  final valPaise = mulDivRound(weightMg, purityBp, ratePaisePerGram.paise, itemValueDivisor);
  return Money(valPaise);
}

/// Calculates maximum lendable amount = itemValue * lendBp / 10,000.
Money calculateLendable(Money itemValue, int lendPercentageBp) {
  final lendPaise = mulDivRound(itemValue.paise, lendPercentageBp, lendableDivisor);
  return Money(lendPaise);
}

/// Calculates total item value across an iterable of collateral items.
Money calculateTotalItemValue(Iterable<LedgerItem> items) {
  return items.map((i) => i.itemValue).sum();
}

/// Calculates live item value using the current market rate.
Money liveItemValue(LedgerItem item, Money liveRate) {
  return calculateItemValue(item.weightMg, item.purityBp, liveRate);
}

/// Record type holding the three calculated figures for the item sub-form.
typedef ItemSubFormFigures = ({
  int fineWeightMg,
  Money itemValue,
  Money lendableAmount,
});

/// Returns the live sub-form figures for an item.
ItemSubFormFigures computeItemSubFormFigures({
  required int weightMg,
  required int purityBp,
  required Money ratePerGram,
  required int lendPercentageBp,
}) {
  final fineWeight = calculateFineWeightMg(weightMg, purityBp);
  final itemVal = calculateItemValue(weightMg, purityBp, ratePerGram);
  final lendable = calculateLendable(itemVal, lendPercentageBp);
  return (fineWeightMg: fineWeight, itemValue: itemVal, lendableAmount: lendable);
}

// ============================================================================
// 4. INTEREST AND PAYMENTS
// ============================================================================

/// Calculates interest on the ORIGINAL principal for [halfMonths] period.
///
/// Formula: mulDivRound(principalPaise * rateBp * halfMonths, 20,000).
/// Clamps halfMonths at 1,200 (600-month cap).
Money calculateInterestForPeriod(Money principal, int rateBp, int halfMonths) {
  final boundedHalfMonths = math.min(halfMonths, maxHalfMonthsBound);
  final interestPaise = mulDivRound(
    principal.paise,
    rateBp,
    boundedHalfMonths,
    interestDivisor,
  );
  return Money(interestPaise);
}

/// Convenience alias matching calculateInterestForPeriod.
Money calculateInterest({
  required Money originalPrincipal,
  required int rateBp,
  required int halfMonths,
}) =>
    calculateInterestForPeriod(originalPrincipal, rateBp, halfMonths);

/// Record type representing a payment split into interest and principal parts.
typedef PaymentSplit = ({
  Money interestPaid,
  Money principalPaid,
});

/// Allocates [paymentAmount] against [outstandingInterest] (§3.2, v1-37 §5.2.3, R4, R6, R6-6, D23).
///
/// Order of checks is strictly part of the rule (R6-6):
/// 1. Refund first (Case 5): paymentAmount < 0 -> (0, paymentAmount)
/// 2. Zero payment guard: paymentAmount == 0 -> (0, 0)
/// 3. No interest owing (Case 3): outstandingInterest <= 0 -> (0, paymentAmount)
/// 4. Interest covered (Case 1 & Case 4): paymentAmount >= outstandingInterest ->
///      (outstandingInterest, paymentAmount - outstandingInterest)
/// 5. Interest partly covered (Case 2): paymentAmount < outstandingInterest ->
///      (paymentAmount, 0)
///
/// Case 6 is an instance of Case 1 (test vector: 50,010 paise with 15,432 paise -> (15,432, 34,578)).
PaymentSplit allocatePayment({
  required Money paymentAmount,
  required Money outstandingInterest,
}) {
  // Case 5: Refund first (payment < 0) -> (0, paymentAmount)
  // Whatever interest has accrued since overpayment, refund goes entirely to principal.
  // Tested first so a negative amount is never matched as payment < outstandingInterest.
  if (paymentAmount.isNegative) {
    return (interestPaid: Money.zero, principalPaid: paymentAmount);
  }

  // Zero payment guard (rejected upstream by checkPaymentInsert as notPositive)
  if (paymentAmount.isZero) {
    return (interestPaid: Money.zero, principalPaid: Money.zero);
  }

  // Case 3: No interest owing (outstandingInterest <= 0) -> (0, paymentAmount)
  if (outstandingInterest <= Money.zero) {
    return (interestPaid: Money.zero, principalPaid: paymentAmount);
  }

  // Case 1 & Case 4: Interest covered (payment >= outstandingInterest)
  // Case 4 (exact match): payment == outstandingInterest -> (payment, 0)
  // Case 1: payment > outstandingInterest > 0 -> (outstandingInterest, payment - outstandingInterest)
  if (paymentAmount >= outstandingInterest) {
    return (
      interestPaid: outstandingInterest,
      principalPaid: paymentAmount - outstandingInterest,
    );
  }

  // Case 2: Interest partly covered (payment < outstandingInterest) -> (payment, 0)
  return (
    interestPaid: paymentAmount,
    principalPaid: Money.zero,
  );
}

/// Parses numeric sequence from display ID (e.g. "PAY092601" -> 1).
int parseNumericSequenceFromId(String id) {
  int idx = id.length;
  while (idx > 0) {
    final code = id.codeUnitAt(idx - 1);
    if (code < 0x30 || code > 0x39) break;
    idx--;
  }
  if (idx == id.length) return 0;
  return int.tryParse(id.substring(idx)) ?? 0;
}

/// Replays all payments oldest-first, interest-first (R6-5, D2).
///
/// Payments are taken in order of payment date, ties broken by numeric sequence of paymentId.
List<Payment> reallocatePayments(LedgerRecord record) {
  if (record.payments.isEmpty) return const [];

  final sortedPayments = List<Payment>.from(record.payments)
    ..sort((a, b) {
      final dateCmp = a.date.compareTo(b.date);
      if (dateCmp != 0) return dateCmp;
      return parseNumericSequenceFromId(a.paymentId)
          .compareTo(parseNumericSequenceFromId(b.paymentId));
    });

  Money allocatedInterestSoFar = Money.zero;
  final result = <Payment>[];

  for (final p in sortedPayments) {
    final accrualEnd = accrualEndDate(record, p.date);
    final halfMonths = getHalfMonthsBetween(record.startDate, accrualEnd);
    final accruedInterest = calculateInterestForPeriod(
      record.principalAmount,
      record.interestRate,
      halfMonths,
    );
    final outstandingInterest = accruedInterest - allocatedInterestSoFar;
    final split = allocatePayment(
      paymentAmount: p.amount,
      outstandingInterest: outstandingInterest,
    );
    allocatedInterestSoFar += split.interestPaid;
    result.add(p.withSplit(
      interestPaid: split.interestPaid,
      principalPaid: split.principalPaid,
    ));
  }

  return result;
}

({Money interestPaid, Money principalPaid, Money totalPaid}) _sumPayments(
  List<Payment> payments,
) {
  int interestSum = 0;
  int principalSum = 0;
  int totalSum = 0;
  for (final p in payments) {
    interestSum += p.interestPaid.paise;
    principalSum += p.principalPaid.paise;
    totalSum += p.amount.paise;
  }
  return (
    interestPaid: Money(interestSum),
    principalPaid: Money(principalSum),
    totalPaid: Money(totalSum),
  );
}

/// Calculates financial figures for [record] as of [targetDate] (§3.3, R611-4, R617-1, D54).
Financials calculateRecordFinancials(LedgerRecord record, DateOnly targetDate) {
  // Fast-path for SETTLED records (FIX-SETTLED-WRITEOFF-1)
  if (record.status == RecordStatus.settled) {
    final sums = _sumPayments(record.payments);

    // Case 1: calculatedInterest is stored (write-off appears as totalDue)
    if (record.calculatedInterest != null) {
      final totalInterest = record.calculatedInterest!;
      final rawOutstandingInterest = totalInterest - sums.interestPaid;
      final rawOutstandingPrincipal = record.principalAmount - sums.principalPaid;
      final net = rawOutstandingInterest + rawOutstandingPrincipal;
      final totalDue = net.isNegative ? Money.zero : net;
      final overpaymentAmount = net.isNegative ? -net : Money.zero;

      final rawOwedInt = rawOutstandingInterest.isNegative ? 0 : rawOutstandingInterest.paise;
      final clampedInt = math.min(rawOwedInt, totalDue.paise);
      final outstandingInterest = Money(clampedInt);
      final outstandingPrincipal = totalDue - outstandingInterest;

      return Financials(
        totalInterest: totalInterest,
        totalPaid: sums.totalPaid,
        interestPaid: sums.interestPaid,
        principalPaid: sums.principalPaid,
        outstandingInterest: outstandingInterest,
        outstandingPrincipal: outstandingPrincipal,
        totalDue: totalDue,
        overpaymentAmount: overpaymentAmount,
      );
    }

    // Case 2: calculatedInterest is null but settledDate exists: calculate as of settledDate
    if (record.settledDate != null) {
      return _calculateActiveFinancialsWithSums(
        record,
        record.settledDate!,
        sums.interestPaid,
        sums.principalPaid,
        sums.totalPaid,
      );
    }

    // Case 3: Both calculatedInterest and settledDate are null
    final net = record.principalAmount - sums.principalPaid;
    final totalDue = net.isNegative ? Money.zero : net;
    final overpaymentAmount = net.isNegative ? -net : Money.zero;
    return Financials(
      totalInterest: Money.zero,
      totalPaid: sums.totalPaid,
      interestPaid: sums.interestPaid,
      principalPaid: sums.principalPaid,
      outstandingInterest: Money.zero,
      outstandingPrincipal: totalDue,
      totalDue: totalDue,
      overpaymentAmount: overpaymentAmount,
    );
  }

  // Active path
  final sums = _sumPayments(record.payments);
  return _calculateActiveFinancialsWithSums(
    record,
    targetDate,
    sums.interestPaid,
    sums.principalPaid,
    sums.totalPaid,
  );
}

Financials _calculateActiveFinancialsWithSums(
  LedgerRecord record,
  DateOnly targetDate,
  Money interestPaid,
  Money principalPaid,
  Money totalPaid,
) {
  final accrualEnd = accrualEndDate(record, targetDate);
  final halfMonths = getHalfMonthsBetween(record.startDate, accrualEnd);
  final totalInterest = calculateInterestForPeriod(
    record.principalAmount,
    record.interestRate,
    halfMonths,
  );

  final rawOutstandingInterest = totalInterest - interestPaid;
  final rawOutstandingPrincipal = record.principalAmount - principalPaid;
  final netOutstanding = rawOutstandingInterest + rawOutstandingPrincipal;

  final totalDue = netOutstanding.isNegative ? Money.zero : netOutstanding;
  final overpaymentAmount = netOutstanding.isNegative ? -netOutstanding : Money.zero;

  final rawOwedInt = rawOutstandingInterest.isNegative ? 0 : rawOutstandingInterest.paise;
  final clampedInt = math.min(rawOwedInt, totalDue.paise);
  final outstandingInterest = Money(clampedInt);
  final outstandingPrincipal = totalDue - outstandingInterest;

  return Financials(
    totalInterest: totalInterest,
    totalPaid: totalPaid,
    interestPaid: interestPaid,
    principalPaid: principalPaid,
    outstandingInterest: outstandingInterest,
    outstandingPrincipal: outstandingPrincipal,
    totalDue: totalDue,
    overpaymentAmount: overpaymentAmount,
  );
}

/// Legacy Kotlin calculation of total due (floors each part independently).
Money legacyRuleTotalDue(Financials f, Money principalAmount) {
  final intPart = (f.totalInterest - f.interestPaid).paise;
  final prinPart = (principalAmount - f.principalPaid).paise;
  final flooredInt = math.max(0, intPart);
  final flooredPrin = math.max(0, prinPart);
  return Money(flooredInt + flooredPrin);
}

/// Possible check codes returned by dry-run check of payment insert.
enum PaymentCheck {
  ok,
  notPositive,
  tooManyDecimals,
  tooLarge,
  beforeStart,
  inFuture,
  overpays,
  refundTooLarge,
  refundBeforePayment;

  bool get isOk => this == PaymentCheck.ok;
}

/// Result returned by [checkPaymentInsert].
class PaymentCheckResult {
  final PaymentCheck check;
  final DateOnly? onDate;
  final Money? excess;

  const PaymentCheckResult(this.check, {this.onDate, this.excess});

  /// For [PaymentCheck.refundTooLarge], exposes the overpaid limit (`over`).
  Money? get over => excess;

  static const PaymentCheckResult ok = PaymentCheckResult(PaymentCheck.ok);
}

/// Dry-run check for inserting a payment (R614-6, R615-1, J.3).
PaymentCheckResult checkPaymentInsert({
  required LedgerRecord record,
  Money? enteredAmount,
  bool hasExtraDecimals = false,
  bool isRefund = false,
  required DateOnly date,
  required DateOnly today,
}) {
  if (enteredAmount != null && enteredAmount.isNegative) {
    throw ArgumentError.value(enteredAmount, 'enteredAmount', 'Cannot be negative magnitude');
  }

  // Field check 1: notPositive
  if (enteredAmount == null && !hasExtraDecimals) {
    return const PaymentCheckResult(PaymentCheck.notPositive);
  }
  if (enteredAmount != null && enteredAmount.isZero) {
    return const PaymentCheckResult(PaymentCheck.notPositive);
  }

  // Field check 2: tooManyDecimals
  if (hasExtraDecimals) {
    return const PaymentCheckResult(PaymentCheck.tooManyDecimals);
  }

  // Field check 3: tooLarge
  if (enteredAmount != null && enteredAmount.paise > LedgerCaps.maxPaymentPaise) {
    return const PaymentCheckResult(PaymentCheck.tooLarge);
  }

  // Field check 4: beforeStart
  if (date < record.startDate) {
    return const PaymentCheckResult(PaymentCheck.beforeStart);
  }

  // Field check 5: inFuture
  if (date > today) {
    return const PaymentCheckResult(PaymentCheck.inFuture);
  }

  // Signed amount for replay
  final signedAmount = isRefund ? -enteredAmount! : enteredAmount!;

  // Draft payment for replay
  final draft = Payment.draft(
    recordId: record.id,
    amount: signedAmount,
    date: date,
    paymentId: 'DRAFT_TEMP',
  );

  // Combine and sort all payments
  final replayedPayments = [...record.payments, draft]..sort((a, b) {
      final dateCmp = a.date.compareTo(b.date);
      if (dateCmp != 0) return dateCmp;
      if (identical(a, draft)) return 1;
      if (identical(b, draft)) return -1;
      return parseNumericSequenceFromId(a.paymentId)
          .compareTo(parseNumericSequenceFromId(b.paymentId));
    });

  // Replay check 1: Running net paid cannot turn negative at any point (refundBeforePayment)
  Money runningNet = Money.zero;
  for (final p in replayedPayments) {
    runningNet += p.amount;
    if (runningNet.isNegative) {
      return PaymentCheckResult(PaymentCheck.refundBeforePayment, onDate: p.date);
    }
  }

  // Replay check 2: refundTooLarge (a refund cannot exceed overpayment amount on that date)
  if (isRefund) {
    final finOnDate = calculateRecordFinancials(record, date);
    if (enteredAmount! > finOnDate.overpaymentAmount) {
      return PaymentCheckResult(
        PaymentCheck.refundTooLarge,
        onDate: date,
        excess: finOnDate.overpaymentAmount,
      );
    }
  }

  // Replay check 3: overpays (positive draft only; R618-1, D55, v1-37 J.3).
  // Run oldest-first replay without and with draft, comparing max(0, cumPrincipal - principal)
  // after each payment (an existing payment on the same day as the draft counts first).
  if (!isRefund) {
    final withoutDraft = reallocatePayments(record);
    final withoutExcessAfter = <Money>[];
    Money cumWithout = Money.zero;
    for (final p in withoutDraft) {
      cumWithout += p.principalPaid;
      final excessWithout = cumWithout > record.principalAmount
          ? cumWithout - record.principalAmount
          : Money.zero;
      withoutExcessAfter.add(excessWithout);
    }

    Money allocatedInterestSoFar = Money.zero;
    Money cumulativePrincipalPaid = Money.zero;
    int existingIdx = 0;

    for (final p in replayedPayments) {
      final accrualEnd = accrualEndDate(record, p.date);
      final halfMonths = (getMonthsBetween(record.startDate, accrualEnd) * 2).round();
      final accruedInterest = calculateInterestForPeriod(
        record.principalAmount,
        record.interestRate,
        halfMonths,
      );
      final outstandingInterest = accruedInterest - allocatedInterestSoFar;
      final split = allocatePayment(
        paymentAmount: p.amount,
        outstandingInterest: outstandingInterest,
      );
      allocatedInterestSoFar += split.interestPaid;
      cumulativePrincipalPaid += split.principalPaid;

      final excessWith = cumulativePrincipalPaid > record.principalAmount
          ? cumulativePrincipalPaid - record.principalAmount
          : Money.zero;

      if (identical(p, draft)) {
        final baseline = existingIdx == 0
            ? Money.zero
            : withoutExcessAfter[existingIdx - 1];
        if (excessWith > baseline) {
          return PaymentCheckResult(
            PaymentCheck.overpays,
            onDate: draft.date,
            excess: excessWith - baseline,
          );
        }
      } else {
        final baseline = withoutExcessAfter[existingIdx];
        existingIdx++;
        if (excessWith > baseline) {
          return PaymentCheckResult(
            PaymentCheck.overpays,
            onDate: p.date,
            excess: excessWith - baseline,
          );
        }
      }
    }
  }

  return PaymentCheckResult.ok;
}

/// Check code returned by payment deletion dry-run.
enum PaymentDeleteCheck {
  ok,
  refundDependsOnIt;

  bool get isOk => this == PaymentDeleteCheck.ok;
}

/// Result returned by [checkPaymentDelete].
class PaymentDeleteResult {
  final PaymentDeleteCheck check;
  final DateOnly? onDate;

  const PaymentDeleteResult(this.check, {this.onDate});

  static const PaymentDeleteResult ok = PaymentDeleteResult(PaymentDeleteCheck.ok);
}

/// Dry-run check for deleting a payment (D58, R620-2).
PaymentDeleteResult checkPaymentDelete({
  required LedgerRecord record,
  required String paymentId,
}) {
  Payment? target;
  for (final p in record.payments) {
    if (p.id == paymentId || p.paymentId == paymentId) {
      target = p;
      break;
    }
  }

  // Deleting a refund is always ok
  if (target != null && target.amount.isNegative) {
    return PaymentDeleteResult.ok;
  }

  final remaining = record.payments.where((p) => p.id != paymentId && p.paymentId != paymentId).toList()
    ..sort((a, b) {
      final dateCmp = a.date.compareTo(b.date);
      if (dateCmp != 0) return dateCmp;
      return parseNumericSequenceFromId(a.paymentId)
          .compareTo(parseNumericSequenceFromId(b.paymentId));
    });

  Money runningNet = Money.zero;
  for (final p in remaining) {
    runningNet += p.amount;
    if (runningNet.isNegative) {
      return PaymentDeleteResult(PaymentDeleteCheck.refundDependsOnIt, onDate: p.date);
    }
  }

  return PaymentDeleteResult.ok;
}

// ============================================================================
// 5. COLLATERAL AND RISK
// ============================================================================

/// Resolves usable market rate: exists AND > 0 paise, else null.
Money? usableRate(List<ItemRate> rates, String category) {
  final catLower = category.trim().toLowerCase();
  for (final r in rates) {
    if (r.itemCategory.trim().toLowerCase() == catLower) {
      if (r.ratePerUnit > Money.zero) {
        return r.ratePerUnit;
      }
      return null;
    }
  }
  return null;
}

Map<String, Money?> _buildUsableRateMap(List<ItemRate> rates) {
  final map = <String, Money?>{};
  for (final r in rates) {
    final key = r.itemCategory.trim().toLowerCase();
    map.putIfAbsent(
      key,
      () => r.ratePerUnit > Money.zero ? r.ratePerUnit : null,
    );
  }
  return map;
}

/// Returns unique set of item categories that lack a usable rate across active records with items.
Set<String> categoriesMissingRates(Iterable<LedgerRecord> records, List<ItemRate> rates) {
  final rateMap = _buildUsableRateMap(rates);
  final missing = <String>{};
  for (final rec in records) {
    if (rec.status != RecordStatus.active) continue;
    for (final item in rec.items) {
      if (rateMap[item.itemCategory.trim().toLowerCase()] == null) {
        missing.add(item.itemCategory);
      }
    }
  }
  return missing;
}

/// Computes collection risks across all active borrower records (§3.3, §3.5).
/// Returns records sorted into 5 groups:
/// (1) overshoot AND collateralDrop together, by the larger of the two gaps, descending;
/// (2) overshoot only, by projectedOutstanding − itemValueAtLending, descending;
/// (3) collateralDrop only, by totalDue − live value, descending;
/// (4) records with a missing rate and no other alert (informational);
/// (5) safe records, oldest startDate first, then by the numeric sequence of transactionId,
///     never by the ID text (the MMYY format would sort TRAN0127… before TRAN1226…).
List<RecordRisk> computeRecordRisks(
  List<LedgerRecord> records,
  List<ItemRate> rates,
  DateOnly today,
) {
  final rateMap = _buildUsableRateMap(rates);
  final projDate = addMonths(today, 2);
  final risks = <RecordRisk>[];

  for (final record in records) {
    if (!record.status.isActive || record.type != RecordType.borrower) continue;

    final sums = _sumPayments(record.payments);
    final fin = _calculateActiveFinancialsWithSums(
      record,
      today,
      sums.interestPaid,
      sums.principalPaid,
      sums.totalPaid,
    );
    final totalDue = fin.totalDue;
    final projFin = _calculateActiveFinancialsWithSums(
      record,
      projDate,
      sums.interestPaid,
      sums.principalPaid,
      sums.totalPaid,
    );
    final projectedOutstanding = projFin.totalDue;

    final hasCollateral = record.items.isNotEmpty;
    int itemValueAtLendingPaise = 0;
    final missingRateCategories = <String>[];
    int liveSumPaise = 0;
    bool allRatesPresent = true;

    if (hasCollateral) {
      for (final item in record.items) {
        itemValueAtLendingPaise += item.itemValue.paise;
        final rate = rateMap[item.itemCategory.trim().toLowerCase()];
        if (rate == null) {
          allRatesPresent = false;
          if (!missingRateCategories.contains(item.itemCategory)) {
            missingRateCategories.add(item.itemCategory);
          }
        } else if (allRatesPresent) {
          liveSumPaise += liveItemValue(item, rate).paise;
        }
      }
    }

    final itemValueAtLending = Money(itemValueAtLendingPaise);
    final Money? currentCollateralValue =
        (hasCollateral && allRatesPresent) ? Money(liveSumPaise) : null;

    // Overshoot: hasCollateral and projectedOutstanding >= itemValueAtLending
    final isOvershoot = hasCollateral && projectedOutstanding >= itemValueAtLending;

    // Collateral Drop: hasCollateral and currentCollateralValue != null and currentCollateralValue <= totalDue
    final isCollateralDrop = hasCollateral &&
        currentCollateralValue != null &&
        currentCollateralValue <= totalDue;

    // Classify into 5 groups
    int group;
    CollectionAlert? primaryAlert;

    if (isOvershoot && isCollateralDrop) {
      group = 1;
      final overshootGap = projectedOutstanding - itemValueAtLending;
      final dropGap = totalDue - currentCollateralValue!;
      primaryAlert = dropGap > overshootGap
          ? CollateralDrop(record, currentCollateralValue, totalDue)
          : OvershootWarning(record, projectedOutstanding, itemValueAtLending);
    } else if (isOvershoot) {
      group = 2;
      primaryAlert = OvershootWarning(
        record,
        projectedOutstanding,
        itemValueAtLending,
      );
    } else if (isCollateralDrop) {
      group = 3;
      primaryAlert = CollateralDrop(
        record,
        currentCollateralValue!,
        totalDue,
      );
    } else if (missingRateCategories.isNotEmpty) {
      group = 4;
      primaryAlert = RateMissing(record, missingRateCategories.first);
    } else {
      group = 5;
      primaryAlert = null;
    }

    risks.add(RecordRisk(
      record: record,
      currentCollateralValue: currentCollateralValue,
      missingRateCategories: missingRateCategories,
      totalDue: totalDue,
      projectedOutstanding: projectedOutstanding,
      itemValueAtLending: itemValueAtLending,
      financials: fin,
      alert: primaryAlert,
      riskGroup: group,
    ));
  }

  // Sort into 5 groups
  risks.sort((a, b) {
    if (a.riskGroup != b.riskGroup) {
      return a.riskGroup.compareTo(b.riskGroup);
    }

    // Tie-break within same group
    switch (a.riskGroup) {
      case 1:
        // (1) overshoot AND collateralDrop together, by the larger of the two gaps, descending
        final gapA = math.max(
          (a.projectedOutstanding - a.itemValueAtLending).paise,
          (a.totalDue - a.currentCollateralValue!).paise,
        );
        final gapB = math.max(
          (b.projectedOutstanding - b.itemValueAtLending).paise,
          (b.totalDue - b.currentCollateralValue!).paise,
        );
        final cmp = gapB.compareTo(gapA);
        if (cmp != 0) return cmp;
        break;

      case 2:
        // (2) overshoot only, by projectedOutstanding − itemValueAtLending, descending
        final gapA = (a.projectedOutstanding - a.itemValueAtLending).paise;
        final gapB = (b.projectedOutstanding - b.itemValueAtLending).paise;
        final cmp = gapB.compareTo(gapA);
        if (cmp != 0) return cmp;
        break;

      case 3:
        // (3) collateralDrop only, by totalDue − live value, descending
        final gapA = (a.totalDue - a.currentCollateralValue!).paise;
        final gapB = (b.totalDue - b.currentCollateralValue!).paise;
        final cmp = gapB.compareTo(gapA);
        if (cmp != 0) return cmp;
        break;

      case 4:
      case 5:
        // (4) & (5): oldest startDate first, then numeric sequence of transactionId
        break;
    }

    // Chronological tie-break: oldest startDate first, then by numeric sequence of transactionId (never ID text)
    final dateCmp = a.record.startDate.compareTo(b.record.startDate);
    if (dateCmp != 0) return dateCmp;
    return parseNumericSequenceFromId(a.record.transactionId)
        .compareTo(parseNumericSequenceFromId(b.record.transactionId));
  });

  return risks;
}

/// Emits collection alerts from computed risks (§3.4, v1-37, R4).
/// computeCollectionAlerts() is alertsFromRisks(computeRecordRisks(...)):
/// same order, safe records omitted.
/// For each risk that is atRisk or has missing categories it emits:
/// - CollateralDrop(record, currentCollateralValue, totalDue) when collateralDrop
/// - OvershootWarning(record, projectedOutstanding, itemValueAtLending) when overshoot
/// - One RateMissing(record, itemCategory) per missing category
List<CollectionAlert> alertsFromRisks(List<RecordRisk> risks) {
  final alerts = <CollectionAlert>[];
  for (final r in risks) {
    if (r.riskGroup == 5) continue; // safe records omitted

    if (r.overshoot && r.collateralDrop) {
      final overshootGap = r.projectedOutstanding - r.itemValueAtLending;
      final dropGap = r.totalDue - r.currentCollateralValue!;
      if (dropGap > overshootGap) {
        alerts.add(CollateralDrop(r.record, r.currentCollateralValue!, r.totalDue));
        alerts.add(OvershootWarning(r.record, r.projectedOutstanding, r.itemValueAtLending));
      } else {
        alerts.add(OvershootWarning(r.record, r.projectedOutstanding, r.itemValueAtLending));
        alerts.add(CollateralDrop(r.record, r.currentCollateralValue!, r.totalDue));
      }
    } else if (r.overshoot) {
      alerts.add(OvershootWarning(r.record, r.projectedOutstanding, r.itemValueAtLending));
    } else if (r.collateralDrop) {
      alerts.add(CollateralDrop(r.record, r.currentCollateralValue!, r.totalDue));
    }

    if (r.missingRateCategories.isNotEmpty) {
      for (final cat in r.missingRateCategories) {
        alerts.add(RateMissing(r.record, cat));
      }
    }
  }
  return alerts;
}

/// Computes collection alerts from record risks (§3.4).
List<CollectionAlert> computeCollectionAlerts(List<RecordRisk> risks) => alertsFromRisks(risks);

/// Computes collateral-based overdue records across Borrower AND Lender records (§3.3).
List<OverdueRecord> computeCollateralOverdue(
  List<LedgerRecord> records,
  List<ItemRate> rates,
  DateOnly today,
) {
  final rateMap = _buildUsableRateMap(rates);
  final projDate = addMonths(today, 2);
  final overdue = <OverdueRecord>[];

  for (final record in records) {
    if (!record.status.isActive || record.items.isEmpty) continue;

    bool hasMissingRate = false;
    int currentValPaise = 0;
    for (final item in record.items) {
      final rate = rateMap[item.itemCategory.trim().toLowerCase()];
      if (rate == null) {
        hasMissingRate = true;
        break;
      }
      currentValPaise += liveItemValue(item, rate).paise;
    }
    if (hasMissingRate) continue;

    final currentVal = Money(currentValPaise);
    final sums = _sumPayments(record.payments);
    final fin = _calculateActiveFinancialsWithSums(
      record,
      today,
      sums.interestPaid,
      sums.principalPaid,
      sums.totalPaid,
    );

    // Collateral Breached Now: value <= totalDue
    if (currentVal <= fin.totalDue) {
      overdue.add(OverdueRecord(
        record: record,
        reason: OverdueReason.collateralBreachedNow,
      ));
      continue;
    }

    // Projected 2 months
    final projFin = _calculateActiveFinancialsWithSums(
      record,
      projDate,
      sums.interestPaid,
      sums.principalPaid,
      sums.totalPaid,
    );
    if (projFin.totalDue >= currentVal) {
      overdue.add(OverdueRecord(
        record: record,
        reason: OverdueReason.collateralProjected2Months,
      ));
    }
  }

  return overdue;
}

/// Returns the last activity date: latest payment.date or startDate.
DateOnly lastActivityDate(LedgerRecord record) {
  if (record.payments.isEmpty) return record.startDate;
  DateOnly latest = record.startDate;
  for (final p in record.payments) {
    if (p.date > latest) {
      latest = p.date;
    }
  }
  return latest;
}

/// Activity-based overdue evaluation.
List<OverdueRecord> getOverdue(
  List<LedgerRecord> records,
  DateOnly today, {
  int thresholdDays = 30,
}) {
  final overdue = <OverdueRecord>[];
  for (final r in records) {
    if (!r.status.isActive) continue;
    final lastAct = lastActivityDate(r);
    final diff = daysBetween(lastAct, today);
    if (diff >= thresholdDays) {
      overdue.add(OverdueRecord(
        record: r,
        reason: OverdueReason.noActivity,
        daysWithoutActivity: diff,
      ));
    }
  }
  return overdue;
}

/// Merges activity-based and collateral-based overdue records, deduplicating by record.id.
/// Priority: collateralBreachedNow > collateralProjected2Months > noActivity.
List<OverdueRecord> mergeOverdueRecords(
  List<OverdueRecord> activityBased,
  List<OverdueRecord> collateralBased,
) {
  final map = <String, OverdueRecord>{};

  for (final o in activityBased) {
    map[o.record.id] = o;
  }

  for (final o in collateralBased) {
    final existing = map[o.record.id];
    if (existing == null) {
      map[o.record.id] = o;
    } else {
      if (o.reason == OverdueReason.collateralBreachedNow) {
        map[o.record.id] = o;
      } else if (o.reason == OverdueReason.collateralProjected2Months &&
          existing.reason == OverdueReason.noActivity) {
        map[o.record.id] = o;
      }
    }
  }

  return map.values.toList();
}

/// INTENTIONAL accrual-based profit calculation (v1-37, FIX-PROFIT-SCOPE-1):
/// netProfit = borrowerFinancials.totalInterest − lenderFinancials.totalInterest.
/// Accrual basis, deliberately: do not replace it with outstandingInterest or totalDue;
/// a cash-basis figure would be a new field.
///
/// Resolves ProfitState on a re-pledged loan (linkedRecordId):
/// - InterimProfit(netProfit) when the linked Borrower record is ACTIVE
/// - NetProfit(netProfit) when the linked Borrower record is SETTLED (its totalInterest is stored calculatedInterest)
/// - NoProfit when linkedRecordId is null or the record cannot be resolved (never crash)
ProfitState resolveProfitState({
  required LedgerRecord lenderRecord,
  LedgerRecord? linkedRecord,
  List<LedgerRecord>? allRecords,
  required DateOnly today,
}) {
  if (lenderRecord.linkedRecordId == null) {
    return const NoProfit();
  }

  LedgerRecord? linked = linkedRecord;
  if (linked == null && allRecords != null) {
    for (final r in allRecords) {
      if (r.id == lenderRecord.linkedRecordId) {
        linked = r;
        break;
      }
    }
  }

  if (linked == null) {
    return const NoProfit();
  }

  final borrowerFin = calculateRecordFinancials(linked, today);
  final lenderFin = calculateRecordFinancials(lenderRecord, today);
  final profitPaise = borrowerFin.totalInterest.paise - lenderFin.totalInterest.paise;
  final profit = Money(profitPaise);

  if (linked.status == RecordStatus.active) {
    return InterimProfit(profit);
  } else if (linked.status == RecordStatus.settled) {
    return NetProfit(profit);
  }

  return const NoProfit();
}

// ============================================================================
// 6. AGGREGATES
// ============================================================================

/// Calculates Dashboard statistics across active records (§3.5, FIX-DASH-NET-1).
/// Total principal, total interest accrued and total due for Borrower side and Lender side,
/// active counts, and netInterest = borrower interest accrued − lender interest accrued
/// (exact difference in paise, no rounding step, accrual basis, ACTIVE records, may be negative).
DashboardStats getDashboard(List<LedgerRecord> records, DateOnly today) {
  int totalPrincipalLentPaise = 0;
  int borrowerInterestPaise = 0;
  int borrowerTotalDuePaise = 0;
  int activeBorrowerCount = 0;

  int totalPrincipalBorrowedPaise = 0;
  int lenderInterestPaise = 0;
  int lenderTotalDuePaise = 0;
  int activeLenderCount = 0;

  for (final r in records) {
    if (!r.status.isActive) continue;
    final fin = calculateRecordFinancials(r, today);
    if (r.type == RecordType.borrower) {
      activeBorrowerCount++;
      totalPrincipalLentPaise += r.principalAmount.paise;
      borrowerInterestPaise += fin.totalInterest.paise;
      borrowerTotalDuePaise += fin.totalDue.paise;
    } else {
      activeLenderCount++;
      totalPrincipalBorrowedPaise += r.principalAmount.paise;
      lenderInterestPaise += fin.totalInterest.paise;
      lenderTotalDuePaise += fin.totalDue.paise;
    }
  }

  // FIX-DASH-NET-1: accrual basis, ACTIVE records, exact difference in paise with no rounding step
  final netInterestPaise = borrowerInterestPaise - lenderInterestPaise;

  return DashboardStats(
    totalPrincipalLent: Money(totalPrincipalLentPaise),
    totalInterestAccruedBorrowers: Money(borrowerInterestPaise),
    totalDueBorrowers: Money(borrowerTotalDuePaise),
    activeBorrowerCount: activeBorrowerCount,
    totalPrincipalBorrowed: Money(totalPrincipalBorrowedPaise),
    totalInterestPayableLenders: Money(lenderInterestPaise),
    totalDueLenders: Money(lenderTotalDuePaise),
    activeLenderCount: activeLenderCount,
    netInterest: Money(netInterestPaise),
  );
}

/// Builds borrower reports across active records (§3.5).
/// Optional [overdueRecordIds] allows deriving the PDF Overdue Flag without storing it.
List<BorrowerReport> getBorrowerReports(
  List<LedgerRecord> records,
  DateOnly today, {
  Set<String>? overdueRecordIds,
}) {
  final grouped = <String, List<LedgerRecord>>{};
  for (final r in records) {
    if (!r.status.isActive || r.type != RecordType.borrower) continue;
    grouped.putIfAbsent(r.borrowerId ?? '', () => []).add(r);
  }

  final reports = <BorrowerReport>[];
  for (final entry in grouped.entries) {
    final bRecords = entry.value;
    if (bRecords.isEmpty) continue;
    int totalPrinPaise = 0;
    int totalIntPaise = 0;
    int totalPaidPaise = 0;
    int totalDuePaise = 0;
    bool isOverdue = false;

    for (final r in bRecords) {
      totalPrinPaise += r.principalAmount.paise;
      final fin = calculateRecordFinancials(r, today);
      totalIntPaise += fin.totalInterest.paise;
      totalPaidPaise += fin.totalPaid.paise;
      totalDuePaise += fin.totalDue.paise;
      if (!isOverdue &&
          overdueRecordIds != null &&
          overdueRecordIds.contains(r.id)) {
        isOverdue = true;
      }
    }

    reports.add(BorrowerReport(
      borrowerId: entry.key,
      displayId: entry.key, // Filled or supplemented by repository
      name: '',
      phone: '',
      activeRecordCount: bRecords.length,
      totalPrincipalLent: Money(totalPrinPaise),
      totalInterestAccrued: Money(totalIntPaise),
      totalPaid: Money(totalPaidPaise),
      totalDue: Money(totalDuePaise),
      isOverdue: isOverdue,
    ));
  }

  return reports;
}

/// Builds lender reports across active records (§3.5).
/// Optional [overdueRecordIds] allows deriving the PDF Overdue Flag without storing it.
List<LenderReport> getLenderReports(
  List<LedgerRecord> records,
  DateOnly today, {
  Set<String>? overdueRecordIds,
}) {
  final grouped = <String, List<LedgerRecord>>{};
  for (final r in records) {
    if (!r.status.isActive || r.type != RecordType.lender) continue;
    grouped.putIfAbsent(r.lenderId ?? '', () => []).add(r);
  }

  final reports = <LenderReport>[];
  for (final entry in grouped.entries) {
    final lRecords = entry.value;
    if (lRecords.isEmpty) continue;
    int totalPrinPaise = 0;
    int totalIntPaise = 0;
    int totalPaidPaise = 0;
    int totalDuePaise = 0;
    bool isOverdue = false;

    for (final r in lRecords) {
      totalPrinPaise += r.principalAmount.paise;
      final fin = calculateRecordFinancials(r, today);
      totalIntPaise += fin.totalInterest.paise;
      totalPaidPaise += fin.totalPaid.paise;
      totalDuePaise += fin.totalDue.paise;
      if (!isOverdue &&
          overdueRecordIds != null &&
          overdueRecordIds.contains(r.id)) {
        isOverdue = true;
      }
    }

    reports.add(LenderReport(
      lenderId: entry.key,
      displayId: entry.key,
      name: '',
      phone: '',
      activeRecordCount: lRecords.length,
      totalPrincipalBorrowed: Money(totalPrinPaise),
      totalInterestPayable: Money(totalIntPaise),
      totalPaid: Money(totalPaidPaise),
      totalDueToLender: Money(totalDuePaise),
      isOverdue: isOverdue,
    ));
  }

  return reports;
}

/// Calculates cash-basis monthly earnings across records of EVERY status.
List<MonthlyEarning> getMonthlyInterest(List<LedgerRecord> records) {
  final receivedMap = <String, Money>{};
  final paidMap = <String, Money>{};
  final monthsSet = <String>{};

  for (final record in records) {
    for (final p in record.payments) {
      final key = '${p.date.year.toString().padLeft(4, '0')}-${p.date.month.toString().padLeft(2, '0')}';
      monthsSet.add(key);

      if (record.type == RecordType.borrower) {
        receivedMap[key] = (receivedMap[key] ?? Money.zero) + p.interestPaid;
      } else if (record.type == RecordType.lender) {
        paidMap[key] = (paidMap[key] ?? Money.zero) + p.interestPaid;
      }
    }
  }

  final sortedKeys = monthsSet.toList()..sort();
  final result = <MonthlyEarning>[];

  for (final k in sortedKeys) {
    final parts = k.split('-');
    final y = int.parse(parts[0]);
    final m = int.parse(parts[1]);
    final rec = receivedMap[k] ?? Money.zero;
    final pd = paidMap[k] ?? Money.zero;
    final net = rec - pd;

    result.add(MonthlyEarning(
      year: y,
      month: m,
      interestReceived: rec,
      interestPaid: pd,
      net: net,
    ));
  }

  return result;
}

// ============================================================================
// 7. IDS
// ============================================================================

/// Returns FY prefix `CUSTxx-yy-` for [date] (FY runs 1 April – 31 March, G.6 Gate 1).
String borrowerIdPrefix(DateTime date) {
  final int startYear = date.month >= 4 ? date.year : date.year - 1;
  final int endYear = startYear + 1;
  final fyStart = (startYear % 100).toString().padLeft(2, '0');
  final fyEnd = (endYear % 100).toString().padLeft(2, '0');
  return 'CUST$fyStart-$fyEnd-';
}

/// Returns FY prefix `LENDxx-yy-` for [date] (FY runs 1 April – 31 March, G.6 Gate 16).
String lenderIdPrefix(DateTime date) {
  final int startYear = date.month >= 4 ? date.year : date.year - 1;
  final int endYear = startYear + 1;
  final fyStart = (startYear % 100).toString().padLeft(2, '0');
  final fyEnd = (endYear % 100).toString().padLeft(2, '0');
  return 'LEND$fyStart-$fyEnd-';
}

/// Returns month prefix `TRANmmyy` for [date] (G.6 Gate 1).
String transactionIdPrefix(DateTime date) =>
    'TRAN${date.month.toString().padLeft(2, '0')}${(date.year % 100).toString().padLeft(2, '0')}';

/// Returns month prefix `PAYmmyy` for [date] (G.6 Gate 1).
String paymentIdPrefix(DateTime date) =>
    'PAY${date.month.toString().padLeft(2, '0')}${(date.year % 100).toString().padLeft(2, '0')}';

String formatDisplayId(String prefix, int seq) =>
    '$prefix${seq.toString().padLeft(2, '0')}';

int parseSequence(String id, String prefix) {
  if (!id.startsWith(prefix)) {
    throw ArgumentError('ID $id does not start with prefix $prefix');
  }
  return int.parse(id.substring(prefix.length));
}

/// Generates next sequence: 1 + highest sequence under exact prefix across live rows AND retired_ids.
int nextSequence(String prefix, Iterable<String> liveIds, Iterable<String> retiredIds) {
  int maxSeq = 0;
  for (final id in [...liveIds, ...retiredIds]) {
    if (id.startsWith(prefix)) {
      final suffix = id.substring(prefix.length);
      final seq = int.tryParse(suffix);
      if (seq != null && seq > maxSeq) {
        maxSeq = seq;
      }
    }
  }
  return maxSeq + 1;
}

// ============================================================================
// 8. DECISION RULES
// ============================================================================

/// Evaluates if daily alert notification should trigger (§3, §4.2 Gate 12):
/// - empty reasons -> false
/// - never notified -> true
/// - reasons changed -> true
/// - same reasons within [throttleDays] (e.g. yesterday) -> false
/// - same reasons [throttleDays] days ago or older -> true
bool shouldNotify({
  required Iterable<Object> reasons,
  Iterable<Object>? previousReasons,
  DateOnly? lastNotifiedDate,
  DateOnly? today,
  int? lastNotifiedUtcEpoch,
  int? currentUtcEpoch,
  int throttleDays = 7,
}) {
  final currentSet = reasons.map((e) => e.toString()).toSet();
  if (currentSet.isEmpty) return false;

  if (lastNotifiedDate == null && lastNotifiedUtcEpoch == null) {
    return true;
  }

  if (previousReasons != null) {
    final prevSet = previousReasons.map((e) => e.toString()).toSet();
    if (prevSet.length != currentSet.length || !prevSet.containsAll(currentSet)) {
      return true;
    }
  }

  if (lastNotifiedDate != null && today != null) {
    return daysBetween(lastNotifiedDate, today) >= throttleDays;
  }

  if (lastNotifiedUtcEpoch != null && currentUtcEpoch != null) {
    final intervalMs = throttleDays * 24 * 3600 * 1000;
    return (currentUtcEpoch - lastNotifiedUtcEpoch) >= intervalMs;
  }

  return true;
}

/// Evaluates if an automated backup should trigger based on 24-hour spacing rule.
bool shouldTriggerAutomaticBackup({
  required int lastBackupUtcEpoch,
  required int currentUtcEpoch,
  int minIntervalHours = 24,
}) {
  final intervalMs = minIntervalHours * 3600 * 1000;
  return (currentUtcEpoch - lastBackupUtcEpoch) >= intervalMs;
}

/// Returns lockout duration in seconds for PIN failure schedule (D21).
///
/// 5 wrong PINs -> 30 s; each further wrong attempt doubles the wait
/// (60 s, 120 s, 240 s, 480 s) up to a maximum of 900 s (15 minutes).
int pinLockoutSchedule(int failedAttempts) {
  if (failedAttempts < 5) return 0;
  final shift = math.min(failedAttempts - 5, 5);
  return math.min(900, 30 * (1 << shift));
}
