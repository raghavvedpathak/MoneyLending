// ============================================================================
// TABLE OF CONTENTS
// ============================================================================
// 1. NUMBERS: Money arithmetic extensions, mulDivRound, safe math, D52 converters
// 2. DATES: addMonths, daysInMonth, daysBetween, getMonthsBetween,
//    getElapsedPeriod (D100), getRecordPeriod (D100), accrualEndDate
// 3. ITEMS: fine weight, item value, lendable, totals, live item value, sub-form
// 4. INTEREST, ADVANCES AND PAYMENTS: calculateInterestForPeriod, monthly interest,
//    principalAsOf, calculateTotalInterest, interestAsOf, earliestSettleDate (D92/D103),
//    allocatePayment, reallocatePayments, checkPaymentInsert, checkPaymentDelete,
//    checkAdvanceInsert (D92/D98), headroom helpers (D94), legacyRuleTotalDue,
//    calculateRecordFinancials, FinancialsSummaryFigures
// 5. COLLATERAL AND RISK: usableRate, oldestStaleRateDate, computeStaleRateInfo (D99),
//    computeCollateralOverdue, getPastEndDateOverdue (D101/D102), mergeOverdueRecords,
//    overdueBannerCount, categoriesMissingRates, resolveProfitState,
//    summarizeLinkedLenders, linkedBorrowerLine (D96)
// 6. AGGREGATES: getDashboard, getBorrowerReports, getLenderReports,
//    getMonthlyInterest, getProfitReport (D74), getMonthlyProfit,
//    getMonthlyProfitReport (D103/D104)
// 7. IDS: prefix functions (incl. advanceIdPrefix D92), formatDisplayId,
//    parseSequence, nextSequence, accepted ID pattern checks
// 8. DECISION RULES: shouldNotify, shouldRunAutomaticBackup (D42/D66/D106),
//    shouldShowBackupReminder (Step 10/D66/D106), pinLockoutSchedule (D21),
//    checkLedger / checkLedgerBatch (D90)
// ============================================================================

import 'dart:math' as math;

import '../domain/advance.dart';
import '../domain/caps.dart';
import '../domain/dashboard_stats.dart';
import '../domain/data_check.dart';
import '../domain/date_only.dart';
import '../domain/enums.dart';
import '../domain/exceptions.dart';
import '../domain/financials.dart';
import '../domain/ledger_item.dart';
import '../domain/ledger_record.dart';
import '../domain/ledger_row.dart';
import '../domain/money.dart';
import '../domain/overdue.dart';
import '../domain/party.dart';
import '../domain/payment.dart';
import '../domain/payment_check.dart';
import '../domain/period.dart';
import '../domain/record_type.dart';
import '../domain/reports.dart';
import '../domain/retired_id.dart';
import '../domain/risk.dart';

export '../domain/money.dart';
export '../domain/payment_check.dart';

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

/// Lendable / percentage divisor: 10,000 (basis points).
const int lendableDivisor = 10000;

/// Safely multiplies two 64-bit integers, throwing [MoneyOverflowException] on overflow.
int safeMultiply(int a, int b) {
  if (a == 0 || b == 0) return 0;
  if (a > 0) {
    if (b > 0) {
      if (a > maxInt64 ~/ b) {
        throw const MoneyOverflowException('mul_overflow');
      }
    } else if (b < minInt64 ~/ a) {
      throw const MoneyOverflowException('mul_overflow');
    }
  } else {
    if (b > 0) {
      if (a < minInt64 ~/ b) {
        throw const MoneyOverflowException('mul_overflow');
      }
    } else {
      if (a == minInt64 || b == minInt64 || -a > maxInt64 ~/ (-b)) {
        throw const MoneyOverflowException('mul_overflow');
      }
    }
  }
  return a * b;
}

/// Safely adds two 64-bit integers, throwing [MoneyOverflowException] on overflow.
int safeAdd(int a, int b) {
  if (b > 0 && a > maxInt64 - b) {
    throw const MoneyOverflowException('add_overflow');
  }
  if (b < 0 && a < minInt64 - b) {
    throw const MoneyOverflowException('add_overflow');
  }
  return a + b;
}

/// Safely subtracts two 64-bit integers, throwing [MoneyOverflowException] on overflow.
int safeSubtract(int a, int b) {
  if (b < 0 && a > maxInt64 + b) {
    throw const MoneyOverflowException('sub_overflow');
  }
  if (b > 0 && a < minInt64 + b) {
    throw const MoneyOverflowException('sub_overflow');
  }
  return a - b;
}

/// Rounds integer division [numerator] / [denominator] half away from zero.
int roundHalfAwayFromZero(int numerator, int denominator) {
  if (denominator == 0) {
    throw ArgumentError.value(denominator, 'denominator', 'Cannot be zero');
  }
  if (numerator == 0) return 0;

  var numVal = numerator;
  var denVal = denominator;
  if (denVal < 0) {
    if (numVal == minInt64 || denVal == minInt64) {
      final bigNum = -BigInt.from(numVal);
      final bigDen = -BigInt.from(denVal);
      final q = (bigNum ~/ bigDen).toInt();
      final r = bigNum.remainder(bigDen).abs();
      if (r * BigInt.from(2) >= bigDen) {
        return numVal >= 0 ? q - 1 : q + 1;
      }
      return q;
    }
    numVal = -numVal;
    denVal = -denVal;
  }

  final quotient = numVal ~/ denVal;
  final remainder = numVal.remainder(denVal).abs();

  if (remainder >= (denVal ~/ 2) + (denVal & 1)) {
    return numVal >= 0 ? quotient + 1 : quotient - 1;
  }
  return quotient;
}

/// Multiply and divide with half-away-from-zero rounding in one rounding step.
/// Intermediates stay 64-bit integers; throws [MoneyOverflowException] on overflow.
int mulDivRound(int a, int b, [int? c, int? d]) {
  if (c == null && d == null) {
    return roundHalfAwayFromZero(a, b);
  }
  if (d == null) {
    return roundHalfAwayFromZero(safeMultiply(a, b), c!);
  }
  final prod1 = safeMultiply(a, b);
  final prod2 = safeMultiply(prod1, c!);
  return roundHalfAwayFromZero(prod2, d);
}

/// Normalizes a decimal or scientific notation string to standard `intPart.fracPart`.
String normalizeDecimalString(String raw) {
  final s = raw.trim();
  final eIndex = s.indexOf(RegExp('[eE]'));
  if (eIndex == -1) return s;

  final mantissaStr = s.substring(0, eIndex);
  final exponent = int.parse(s.substring(eIndex + 1));

  var sign = '';
  var m = mantissaStr;
  if (m.startsWith('-')) {
    sign = '-';
    m = m.substring(1);
  } else if (m.startsWith('+')) {
    m = m.substring(1);
  }

  final dotIdx = m.indexOf('.');
  final intPart = dotIdx == -1 ? m : m.substring(0, dotIdx);
  final fracPart = dotIdx == -1 ? '' : m.substring(dotIdx + 1);

  if (exponent == 0) {
    return fracPart.isEmpty ? '$sign$intPart' : '$sign$intPart.$fracPart';
  }
  if (exponent > 0) {
    if (exponent >= fracPart.length) {
      return '$sign$intPart$fracPart${'0' * (exponent - fracPart.length)}';
    }
    final newInt = '$intPart${fracPart.substring(0, exponent)}';
    final newFrac = fracPart.substring(exponent);
    return '$sign$newInt.$newFrac';
  }
  final shiftLeft = -exponent;
  if (shiftLeft < intPart.length) {
    final splitPos = intPart.length - shiftLeft;
    return '$sign${intPart.substring(0, splitPos)}.${intPart.substring(splitPos)}$fracPart';
  }
  final leadingZeros = shiftLeft - intPart.length;
  return '${sign}0.${'0' * leadingZeros}$intPart$fracPart';
}

/// Converts a decimal value via string into scaled integer units (half away from zero).
int parseDecimalToIntegerUnits(
  Object rawValue, {
  required int targetDecimals,
  required bool strict,
  void Function()? onRounded,
  String? transactionId,
  String? field,
}) {
  if (rawValue is num && !rawValue.isFinite) {
    throw ImportPrecisionException(
      'Non-finite number: $rawValue',
      transactionId: transactionId,
      field: field,
    );
  }

  final normalized = normalizeDecimalString(rawValue.toString());

  var isNegative = false;
  var s = normalized;
  if (s.startsWith('-')) {
    isNegative = true;
    s = s.substring(1);
  } else if (s.startsWith('+')) {
    s = s.substring(1);
  }

  final dotIndex = s.indexOf('.');
  var intPartStr = dotIndex == -1 ? s : s.substring(0, dotIndex);
  final fracPartStr = dotIndex == -1 ? '' : s.substring(dotIndex + 1);
  if (intPartStr.isEmpty) intPartStr = '0';

  final effectiveFracPart = fracPartStr.replaceFirst(RegExp(r'0+$'), '');
  final effectiveDecimals = effectiveFracPart.length;

  if (strict && effectiveDecimals > targetDecimals) {
    throw ImportPrecisionException(
      'Value has $effectiveDecimals decimals (max $targetDecimals): $rawValue',
      transactionId: transactionId,
      field: field,
    );
  }

  if (!strict && effectiveDecimals > targetDecimals) {
    onRounded?.call();
  }

  final mainFrac = fracPartStr.length <= targetDecimals
      ? fracPartStr.padRight(targetDecimals, '0')
      : fracPartStr.substring(0, targetDecimals);

  var baseUnits = BigInt.parse(intPartStr) * BigInt.from(10).pow(targetDecimals) +
      (mainFrac.isEmpty ? BigInt.zero : BigInt.parse(mainFrac));

  if (fracPartStr.length > targetDecimals) {
    final nextDigit = int.parse(fracPartStr[targetDecimals]);
    if (nextDigit >= 5) {
      baseUnits += BigInt.one;
    }
  }

  if (isNegative) {
    baseUnits = -baseUnits;
  }

  if (baseUnits > BigInt.from(maxInt64) || baseUnits < BigInt.from(minInt64)) {
    throw const MoneyOverflowException('decimal_int64_overflow');
  }

  return baseUnits.toInt();
}

/// Builds export decimal number from integer paise: 15,432 paise -> 154.32.
num paiseToExportNum(int paise) {
  final isNegative = paise < 0;
  final absPaise = paise.abs();
  final rupees = absPaise ~/ 100;
  final rem = (absPaise % 100).toString().padLeft(2, '0');
  final signStr = isNegative ? '-' : '';
  return num.parse('$signStr$rupees.$rem');
}

// region double-allowed
/// D52 wire converters: convert imported JSON num/double to integer domain units.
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

/// Engine D52 converter returning [Money] (contract equivalent of Money.fromImportedDouble).
Money moneyFromImportedDouble(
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

/// Arithmetic operators on [Money], declared exclusively inside the engine (D56).
extension MoneyArithmetic on Money {
  Money get abs {
    if (paise == minInt64) {
      throw const MoneyOverflowException('abs_overflow');
    }
    return Money(paise.abs());
  }

  Money operator +(Money other) => Money(safeAdd(paise, other.paise));
  Money operator -(Money other) => Money(safeSubtract(paise, other.paise));

  Money operator -() {
    if (paise == minInt64) {
      throw const MoneyOverflowException('negation_overflow');
    }
    return Money(-paise);
  }

  Money operator *(int factor) => Money(safeMultiply(paise, factor));

  num toExportNum() => paiseToExportNum(paise);
}

/// Engine sum helper on Iterable of [Money].
extension MoneyIterableExtension on Iterable<Money> {
  Money sum() {
    var total = 0;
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
DateOnly addMonths(DateOnly date, int months) {
  final totalMonths = (date.year * 12 + (date.month - 1)) + months;
  final targetYear = _floorDiv12(totalMonths);
  final targetMonth = totalMonths - targetYear * 12 + 1;
  final maxDays = daysInMonth(targetYear, targetMonth);
  final targetDay = math.min(date.day, maxDays);
  return DateOnly(targetYear, targetMonth, targetDay);
}

// region double-allowed
/// Returns the number of months between two dates as multiples of 0.5 (§3.1, D9).
double getMonthsBetween(DateOnly start, DateOnly end) {
  if (end < start) return 0.0;

  var months = (end.year - start.year) * 12 + (end.month - start.month);
  final dayDiff = end.day - start.day;
  var frac = 0.0;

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

/// Returns the half-month accrual count clamped to `0..maxHalfMonthsBound` (1,200).
int getHalfMonthsBetween(DateOnly start, DateOnly end) {
  final raw = (getMonthsBetween(start, end) * 2).round();
  return math.max(0, math.min(raw, maxHalfMonthsBound));
}
// endregion

/// Display-only elapsed calendar period `(months, days)` (D100, §3.5).
/// Largest whole months `m >= 0` with `addMonths(start, m) <= end`, then
/// `daysBetween(addMonths(start, m), end)`. Never feeds any calculation.
ElapsedPeriod getElapsedPeriod(DateOnly start, DateOnly end) {
  if (end < start) return ElapsedPeriod.zero;
  var m = (end.year - start.year) * 12 + (end.month - start.month);
  while (m > 0 && addMonths(start, m) > end) {
    m--;
  }
  final anchor = addMonths(start, m);
  final days = daysBetween(anchor, end);
  return ElapsedPeriod(months: m, days: days < 0 ? 0 : days);
}

/// Display-only period & charged half-months for opening amount and every advance (D100).
/// Returns `null` for a SETTLED record with no `settledDate`.
RecordPeriod? getRecordPeriod(LedgerRecord record, DateOnly target) {
  final DateOnly end;
  if (record.status == RecordStatus.settled) {
    if (record.settledDate == null) return null;
    end = accrualEndDate(record, record.settledDate!);
  } else {
    end = accrualEndDate(record, target);
  }

  final opening = getElapsedPeriod(record.startDate, end);
  final openingHalfMonths = getHalfMonthsBetween(record.startDate, end);

  final sortedAdvances = List<Advance>.from(record.advances)
    ..sort((a, b) {
      final dateCmp = a.date.compareTo(b.date);
      if (dateCmp != 0) return dateCmp;
      return parseNumericSequenceFromId(a.advanceId)
          .compareTo(parseNumericSequenceFromId(b.advanceId));
    });

  final advanceRows = <AdvancePeriodRow>[
    for (final adv in sortedAdvances)
      adv.date > end
          ? AdvancePeriodRow(
              advanceId: adv.advanceId,
              period: ElapsedPeriod.zero,
              halfMonths: 0,
            )
          : AdvancePeriodRow(
              advanceId: adv.advanceId,
              period: getElapsedPeriod(adv.date, end),
              halfMonths: getHalfMonthsBetween(adv.date, end),
            ),
  ];

  return RecordPeriod(
    opening: opening,
    openingHalfMonths: openingHalfMonths,
    advances: List.unmodifiable(advanceRows),
  );
}

@Deprecated('Use getElapsedPeriod (D100) — remove after Batch E cleanup')
({int months, int days}) getCalendarMonthsAndDays(
  DateOnly start,
  DateOnly end,
) {
  final p = getElapsedPeriod(start, end);
  return (months: p.months, days: p.days);
}

/// Effective accrual end date: `min(endDate, target, addMonths(startDate, 600))`.
DateOnly accrualEndDate(LedgerRecord record, DateOnly target) {
  final capDate = addMonths(record.startDate, LedgerCaps.maxLoanMonths);
  var eff = target;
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

/// Fine weight in milligrams = `weightMg * purityBp / 10,000` (display only, D8).
int calculateFineWeightMg(int weightMg, int purityBp) {
  return mulDivRound(weightMg, purityBp, lendableDivisor);
}

/// Item value in paise = `weightMg * purityBp * ratePaise / 10,000,000` (1 rounding step, D8).
Money calculateItemValue(int weightMg, int purityBp, Money ratePaisePerGram) {
  return Money(
    mulDivRound(weightMg, purityBp, ratePaisePerGram.paise, itemValueDivisor),
  );
}

/// Maximum lendable amount = `itemValue * lendPercentageBp / 10,000`.
Money calculateLendable(Money itemValue, int lendPercentageBp) {
  return Money(
    mulDivRound(itemValue.paise, lendPercentageBp, lendableDivisor),
  );
}

/// Total item value across an iterable of collateral items.
Money calculateTotalItemValue(Iterable<LedgerItem> items) {
  return items.map((i) => i.itemValue).sum();
}

/// Live item value using today's market rate.
Money liveItemValue(LedgerItem item, Money liveRate) {
  return calculateItemValue(item.weightMg, item.purityBp, liveRate);
}

/// Calculated figures for the Item Entry Sub-Form (FIX-ITEM-FORM-1).
typedef ItemSubFormFigures = ({
  int fineWeightMg,
  Money itemValue,
  Money lendableAmount,
});

ItemSubFormFigures computeItemSubFormFigures({
  required int weightMg,
  required int purityBp,
  required Money ratePerGram,
  required int lendPercentageBp,
}) {
  final fineWeight = calculateFineWeightMg(weightMg, purityBp);
  final itemVal = calculateItemValue(weightMg, purityBp, ratePerGram);
  final lendable = calculateLendable(itemVal, lendPercentageBp);
  return (
    fineWeightMg: fineWeight,
    itemValue: itemVal,
    lendableAmount: lendable,
  );
}

// ============================================================================
// 4. INTEREST AND PAYMENTS
// ============================================================================

/// Interest on ORIGINAL principal for [halfMonths]:
/// `mulDivRound(principalPaise * rateBp * halfMonths, 20,000)`.
/// Clamps [halfMonths] to `0..1,200` (600-month cap).
Money calculateInterestForPeriod(Money principal, int rateBp, int halfMonths) {
  final bounded = math.max(0, math.min(halfMonths, maxHalfMonthsBound));
  return Money(
    mulDivRound(principal.paise, rateBp, bounded, interestDivisor),
  );
}

/// Per-month interest amount for Financials Summary: `principal * rate / 100`.
Money calculateMonthlyInterestAmount(Money principal, int rateBp) {
  return calculateInterestForPeriod(principal, rateBp, 2);
}

/// Opening amount plus every advance dated on or before [date] (D92).
Money principalAsOf(LedgerRecord record, DateOnly date) {
  var total = record.principalAmount.paise;
  for (final adv in record.advances) {
    if (adv.date <= date) {
      total = safeAdd(total, adv.amount.paise);
    }
  }
  return Money(total);
}

/// Opening amount plus ALL advances on [record] regardless of date (D92).
Money _totalRecordPrincipal(LedgerRecord record) {
  var total = record.principalAmount.paise;
  for (final adv in record.advances) {
    total = safeAdd(total, adv.amount.paise);
  }
  return Money(total);
}

/// Layered interest across opening amount + every advance from its own date to
/// `accrualEndDate(record, target)` (D92). Each layer has its own single rounding step.
Money calculateTotalInterest(LedgerRecord record, DateOnly target) {
  final effEnd = accrualEndDate(record, target);
  final openingHalf = getHalfMonthsBetween(record.startDate, effEnd);
  var totalPaise = calculateInterestForPeriod(
    record.principalAmount,
    record.interestRate,
    openingHalf,
  ).paise;

  for (final adv in record.advances) {
    if (adv.date > effEnd) continue;
    final advHalf = getHalfMonthsBetween(adv.date, effEnd);
    final advInt = calculateInterestForPeriod(
      adv.amount,
      record.interestRate,
      advHalf,
    );
    totalPaise = safeAdd(totalPaise, advInt.paise);
  }

  return Money(totalPaise);
}

/// Interest charged on [record] up to [date] for Monthly Profit & Loss (D103).
/// Never uses the settled fast path; stops accrual at `settledDate` on SETTLED records.
Money interestAsOf(LedgerRecord record, DateOnly date) {
  if (date < record.startDate) return Money.zero;
  if (record.status == RecordStatus.settled && record.settledDate != null) {
    final effDate = date < record.settledDate! ? date : record.settledDate!;
    return calculateTotalInterest(record, effDate);
  }
  return calculateTotalInterest(record, date);
}

/// Earliest valid `Settled on` date: latest of startDate, latest payment, latest advance (D92).
DateOnly earliestSettleDate(LedgerRecord record) {
  var latest = record.startDate;
  for (final p in record.payments) {
    if (p.date > latest) latest = p.date;
  }
  for (final a in record.advances) {
    if (a.date > latest) latest = a.date;
  }
  return latest;
}

/// Payment split into interest and principal components.
typedef PaymentSplit = ({
  Money interestPaid,
  Money principalPaid,
});

/// Allocates [paymentAmount] against [outstandingInterest] (§3.2, D23).
/// Strict order: Case 5 (refund) -> zero -> Case 3 (no interest) -> Case 1/4 -> Case 2.
PaymentSplit allocatePayment({
  required Money paymentAmount,
  required Money outstandingInterest,
}) {
  // Case 5: Refund first (payment < 0) -> (0, paymentAmount)
  if (paymentAmount.isNegative) {
    return (interestPaid: Money.zero, principalPaid: paymentAmount);
  }
  if (paymentAmount.isZero) {
    return (interestPaid: Money.zero, principalPaid: Money.zero);
  }
  // Case 3: No interest owing (outstandingInterest <= 0) -> (0, paymentAmount)
  if (outstandingInterest <= Money.zero) {
    return (interestPaid: Money.zero, principalPaid: paymentAmount);
  }
  // Case 1 & Case 4: payment >= outstandingInterest
  if (paymentAmount >= outstandingInterest) {
    return (
      interestPaid: outstandingInterest,
      principalPaid: paymentAmount - outstandingInterest,
    );
  }
  // Case 2: payment < outstandingInterest
  return (interestPaid: paymentAmount, principalPaid: Money.zero);
}

/// Extracts the numeric sequence from any display ID by stripping its fixed-length prefix (§1.2).
/// Never mixes `MMYY` digits into the sequence (e.g. `TRAN092601` -> `1`, `PAY0926100` -> `100`).
int parseNumericSequenceFromId(String id) {
  if (id.startsWith('CUST') && id.length > 11 && id[6] == '-' && id[9] == '-') {
    return int.tryParse(id.substring(11)) ?? 0;
  }
  if (id.startsWith('LEND') && id.length > 11 && id[6] == '-' && id[9] == '-') {
    return int.tryParse(id.substring(11)) ?? 0;
  }
  if (id.startsWith('TRAN') && id.length > 8) {
    return int.tryParse(id.substring(8)) ?? 0;
  }
  if (id.startsWith('PAY') && id.length > 7) {
    return int.tryParse(id.substring(7)) ?? 0;
  }
  if (id.startsWith('ADV') && id.length > 7) {
    return int.tryParse(id.substring(7)) ?? 0;
  }
  if (id.startsWith('CUST-') && id.length > 5) {
    return int.tryParse(id.substring(5)) ?? 0;
  }
  if (id.startsWith('TXN-') && id.length > 4) {
    return int.tryParse(id.substring(4)) ?? 0;
  }
  // Fallback for synthetic test IDs
  var idx = id.length;
  while (idx > 0) {
    final code = id.codeUnitAt(idx - 1);
    if (code < 0x30 || code > 0x39) break;
    idx--;
  }
  if (idx == id.length) return 0;
  return int.tryParse(id.substring(idx)) ?? 0;
}

/// Replays all payments oldest-first, interest-first (D2, Step 3).
List<Payment> reallocatePayments(LedgerRecord record) {
  if (record.payments.isEmpty) return const [];

  final sortedPayments = List<Payment>.from(record.payments)
    ..sort((a, b) {
      final dateCmp = a.date.compareTo(b.date);
      if (dateCmp != 0) return dateCmp;
      return parseNumericSequenceFromId(a.paymentId)
          .compareTo(parseNumericSequenceFromId(b.paymentId));
    });

  var allocatedInterestSoFar = Money.zero;
  final result = <Payment>[];

  for (final p in sortedPayments) {
    final accruedInterest = calculateTotalInterest(record, p.date);
    final outstandingInterest = accruedInterest - allocatedInterestSoFar;
    final split = allocatePayment(
      paymentAmount: p.amount,
      outstandingInterest: outstandingInterest,
    );
    allocatedInterestSoFar += split.interestPaid;
    result.add(
      p.withSplit(
        interestPaid: split.interestPaid,
        principalPaid: split.principalPaid,
      ),
    );
  }

  return result;
}

({Money interestPaid, Money principalPaid, Money totalPaid}) _sumPayments(
  List<Payment> payments,
) {
  var interestSum = 0;
  var principalSum = 0;
  var totalSum = 0;
  for (final p in payments) {
    interestSum = safeAdd(interestSum, p.interestPaid.paise);
    principalSum = safeAdd(principalSum, p.principalPaid.paise);
    totalSum = safeAdd(totalSum, p.amount.paise);
  }
  return (
    interestPaid: Money(interestSum),
    principalPaid: Money(principalSum),
    totalPaid: Money(totalSum),
  );
}

/// Calculates financial figures for [record] as of [targetDate] (D54, FIX-SETTLED-WRITEOFF-1).
Financials calculateRecordFinancials(LedgerRecord record, DateOnly targetDate) {
  final sums = _sumPayments(record.payments);

  if (record.status == RecordStatus.settled) {
    // Case 1: calculatedInterest stored (write-off appears as totalDue)
    if (record.calculatedInterest != null) {
      final totalInterest = record.calculatedInterest!;
      final totalPrincipal = record.settledDate != null
          ? principalAsOf(record, record.settledDate!)
          : _totalRecordPrincipal(record);
      final rawOutstandingInterest = totalInterest - sums.interestPaid;
      final rawOutstandingPrincipal = totalPrincipal - sums.principalPaid;
      final net = rawOutstandingInterest + rawOutstandingPrincipal;
      final totalDue = net.isNegative ? Money.zero : net;
      final overpaymentAmount = net.isNegative ? -net : Money.zero;

      final rawOwedInt =
          rawOutstandingInterest.isNegative ? 0 : rawOutstandingInterest.paise;
      final outstandingInterest = Money(math.min(rawOwedInt, totalDue.paise));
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

    // Case 2: calculatedInterest null, settledDate exists
    if (record.settledDate != null) {
      return _calculateActiveFinancialsWithSums(
        record,
        record.settledDate!,
        sums.interestPaid,
        sums.principalPaid,
        sums.totalPaid,
      );
    }

    // Case 3: both calculatedInterest and settledDate null
    final net = _totalRecordPrincipal(record) - sums.principalPaid;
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

  return _calculateActiveFinancialsWithSums(
    record,
    targetDate,
    sums.interestPaid,
    sums.principalPaid,
    sums.totalPaid,
  );
}

LedgerRecord _ledgerRecordFromRow(LedgerRow row) {
  return LedgerRecord(
    id: row.id,
    transactionId: row.transactionId,
    txnSeq: row.txnSeq,
    type: row.type,
    startDate: row.startDate,
    principalAmount: row.principalAmount,
    interestRate: row.interestRate,
    endDate: row.endDate,
    status: row.status,
    settledDate: row.settledDate,
    calculatedInterest: row.calculatedInterest,
    linkedRecordId: row.linkedRecordId,
    createdAt: 0,
    updatedAt: 0,
    payments: row.payments,
    advances: row.advances,
  );
}

/// Calculates financial figures for one paged [LedgerRow] without loading items (D88).
Financials calculateLedgerRowFinancials(LedgerRow row, DateOnly targetDate) {
  return calculateRecordFinancials(_ledgerRecordFromRow(row), targetDate);
}

/// Calculates display-only elapsed calendar period & billed half-months for a paged [LedgerRow] (D88, D100).
RecordPeriod? calculateLedgerRowPeriod(LedgerRow row, DateOnly targetDate) {
  return getRecordPeriod(_ledgerRecordFromRow(row), targetDate);
}

Financials _calculateActiveFinancialsWithSums(
  LedgerRecord record,
  DateOnly targetDate,
  Money interestPaid,
  Money principalPaid,
  Money totalPaid,
) {
  final totalInterest = calculateTotalInterest(record, targetDate);
  final principalToDate = principalAsOf(record, targetDate);

  final rawOutstandingInterest = totalInterest - interestPaid;
  final rawOutstandingPrincipal = principalToDate - principalPaid;
  final netOutstanding = rawOutstandingInterest + rawOutstandingPrincipal;

  final totalDue = netOutstanding.isNegative ? Money.zero : netOutstanding;
  final overpaymentAmount =
      netOutstanding.isNegative ? -netOutstanding : Money.zero;

  // D54: derive outstandingInterest and outstandingPrincipal from totalDue
  final rawOwedInt =
      rawOutstandingInterest.isNegative ? 0 : rawOutstandingInterest.paise;
  final outstandingInterest = Money(math.min(rawOwedInt, totalDue.paise));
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

/// Complete engine figures for RecordDetailScreen's Financials Summary (Step 1, Step 7, D92).
typedef FinancialsSummaryFigures = ({
  Financials financials,
  Money totalPrincipal,
  Money advancesTotal,
  Money monthlyInterest,
  Money totalObligation,
  Money? writtenOffAmount,
  bool isFullySettledByExistingPayments,
  DateOnly? interestStopsOn,
});

FinancialsSummaryFigures computeFinancialsSummary(
  LedgerRecord record,
  DateOnly today,
) {
  final fin = calculateRecordFinancials(record, today);
  final effectivePrincipal = record.status == RecordStatus.settled
      ? (record.settledDate != null
          ? principalAsOf(record, record.settledDate!)
          : _totalRecordPrincipal(record))
      : principalAsOf(record, today);
  final advancesTotal = effectivePrincipal - record.principalAmount;
  final monthlyInterest =
      calculateMonthlyInterestAmount(effectivePrincipal, record.interestRate);
  final totalObligation = effectivePrincipal + fin.totalInterest;
  final writtenOffAmount =
      record.status == RecordStatus.settled && fin.totalDue > Money.zero
          ? fin.totalDue
          : null;
  final isFullySettledByExistingPayments = record.status == RecordStatus.active &&
      fin.overpaymentAmount.isZero &&
      fin.totalDue.isZero;

  final capDate = addMonths(record.startDate, LedgerCaps.maxLoanMonths);
  final DateOnly? interestStopsOn;
  if (record.endDate != null) {
    interestStopsOn = record.endDate! < capDate ? record.endDate! : capDate;
  } else if (today >= capDate) {
    interestStopsOn = capDate;
  } else {
    interestStopsOn = null;
  }

  return (
    financials: fin,
    totalPrincipal: effectivePrincipal,
    advancesTotal: advancesTotal,
    monthlyInterest: monthlyInterest,
    totalObligation: totalObligation,
    writtenOffAmount: writtenOffAmount,
    isFullySettledByExistingPayments: isFullySettledByExistingPayments,
    interestStopsOn: interestStopsOn,
  );
}

/// Legacy v1-37 / Kotlin rule for total due: floors each part independently (D60).
Money legacyRuleTotalDue(Financials f, Money principalAmount) {
  final intPart = math.max(0, (f.totalInterest - f.interestPaid).paise);
  final prinPart = math.max(0, (principalAmount - f.principalPaid).paise);
  return Money(safeAdd(intPart, prinPart));
}

/// Dry-run check for inserting a payment (Step 3, J.3, D55).
PaymentCheckResult checkPaymentInsert({
  required LedgerRecord record,
  required DateOnly date,
  required DateOnly today,
  Money? enteredAmount,
  bool hasExtraDecimals = false,
  bool isRefund = false,
}) {
  if (enteredAmount != null && enteredAmount.isNegative) {
    throw ArgumentError.value(
      enteredAmount,
      'enteredAmount',
      'Cannot be negative magnitude',
    );
  }

  // 1. notPositive
  if (enteredAmount == null && !hasExtraDecimals) {
    return const PaymentCheckResult(PaymentCheck.notPositive);
  }
  if (enteredAmount != null && enteredAmount.isZero) {
    return const PaymentCheckResult(PaymentCheck.notPositive);
  }

  // 2. tooManyDecimals
  if (hasExtraDecimals) {
    return const PaymentCheckResult(PaymentCheck.tooManyDecimals);
  }

  // 3. tooLarge
  if (enteredAmount != null &&
      enteredAmount.paise > LedgerCaps.maxPaymentPaise) {
    return const PaymentCheckResult(PaymentCheck.tooLarge);
  }

  // 4. beforeStart
  if (date < record.startDate) {
    return const PaymentCheckResult(PaymentCheck.beforeStart);
  }

  // 5. inFuture
  if (date > today) {
    return const PaymentCheckResult(PaymentCheck.inFuture);
  }

  final signedAmount = isRefund ? -enteredAmount! : enteredAmount!;
  final draft = Payment.draft(
    recordId: record.id,
    amount: signedAmount,
    date: date,
    paymentId: 'DRAFT_TEMP',
  );

  // Sort existing + draft oldest-first (existing payments on the same date come first)
  final replayedPayments = [...record.payments, draft]..sort((a, b) {
      final dateCmp = a.date.compareTo(b.date);
      if (dateCmp != 0) return dateCmp;
      if (identical(a, draft)) return 1;
      if (identical(b, draft)) return -1;
      return parseNumericSequenceFromId(a.paymentId)
          .compareTo(parseNumericSequenceFromId(b.paymentId));
    });

  // Refund checks (Step 3, J.3):
  // Checked in exact spec order: (1) refundTooLarge against live overpaymentAmount,
  // then (2) refundBeforePayment (running net totalPaid must never dip below zero).
  if (isRefund) {
    final liveFin = calculateRecordFinancials(record, today);
    if (enteredAmount! > liveFin.overpaymentAmount) {
      return PaymentCheckResult(
        PaymentCheck.refundTooLarge,
        onDate: date,
        excess: liveFin.overpaymentAmount,
      );
    }

    var runningNet = Money.zero;
    for (final p in replayedPayments) {
      runningNet += p.amount;
      if (runningNet.isNegative) {
        return PaymentCheckResult(
          PaymentCheck.refundBeforePayment,
          onDate: p.date,
        );
      }
    }

    return PaymentCheckResult.ok;
  }

  // Positive draft check: overpays (D55 incremental excess only, D92 principalAsOf)
  final withoutDraft = reallocatePayments(record);
  final withoutExcessAfter = <Money>[];
  var cumWithout = Money.zero;
  for (final p in withoutDraft) {
    cumWithout += p.principalPaid;
    final prinAtDate = principalAsOf(record, p.date);
    final excessWithout =
        cumWithout > prinAtDate ? cumWithout - prinAtDate : Money.zero;
    withoutExcessAfter.add(excessWithout);
  }

  var allocatedInterestSoFar = Money.zero;
  var cumulativePrincipalPaid = Money.zero;
  var existingIdx = 0;

  for (final p in replayedPayments) {
    final accruedInterest = calculateTotalInterest(record, p.date);
    final outstandingInterest = accruedInterest - allocatedInterestSoFar;
    final split = allocatePayment(
      paymentAmount: p.amount,
      outstandingInterest: outstandingInterest,
    );
    allocatedInterestSoFar += split.interestPaid;
    cumulativePrincipalPaid += split.principalPaid;

    final prinAtDate = principalAsOf(record, p.date);
    final excessWith = cumulativePrincipalPaid > prinAtDate
        ? cumulativePrincipalPaid - prinAtDate
        : Money.zero;

    if (identical(p, draft)) {
      final baseline =
          existingIdx == 0 ? Money.zero : withoutExcessAfter[existingIdx - 1];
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

  return PaymentCheckResult.ok;
}

/// Dry-run check for deleting a payment (D58).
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

  final remaining = record.payments
      .where((p) => p.id != paymentId && p.paymentId != paymentId)
      .toList()
    ..sort((a, b) {
      final dateCmp = a.date.compareTo(b.date);
      if (dateCmp != 0) return dateCmp;
      return parseNumericSequenceFromId(a.paymentId)
          .compareTo(parseNumericSequenceFromId(b.paymentId));
    });

  var runningNet = Money.zero;
  for (final p in remaining) {
    runningNet += p.amount;
    if (runningNet.isNegative) {
      return PaymentDeleteResult(
        PaymentDeleteCheck.refundDependsOnIt,
        onDate: p.date,
      );
    }
  }

  return PaymentDeleteResult.ok;
}

/// Dry-run check for adding an advance in exact normative order (D92, D98).
AdvanceCheckResult checkAdvanceInsert({
  required LedgerRecord record,
  required DateOnly date,
  required DateOnly today,
  Money? enteredAmount,
  bool hasExtraDecimals = false,
}) {
  // 1. notPositive
  if (enteredAmount == null && !hasExtraDecimals) {
    return const AdvanceCheckResult(AdvanceCheck.notPositive);
  }
  if (enteredAmount != null && enteredAmount <= Money.zero) {
    return const AdvanceCheckResult(AdvanceCheck.notPositive);
  }

  // 2. tooManyDecimals
  if (hasExtraDecimals) {
    return const AdvanceCheckResult(AdvanceCheck.tooManyDecimals);
  }

  // 3. tooLarge
  if (enteredAmount!.paise > LedgerCaps.maxAdvancePaise) {
    return const AdvanceCheckResult(AdvanceCheck.tooLarge);
  }

  // 4. principalTooLarge (opening + all existing advances + draft <= ₹100 crore)
  final currentTotal = _totalRecordPrincipal(record);
  final roomPaise =
      math.max(0, LedgerCaps.maxPrincipalPaise - currentTotal.paise);
  if (enteredAmount.paise > roomPaise) {
    return AdvanceCheckResult(
      AdvanceCheck.principalTooLarge,
      room: Money(roomPaise),
    );
  }

  // 5. beforeStart
  if (date < record.startDate) {
    return const AdvanceCheckResult(AdvanceCheck.beforeStart);
  }

  // 6. inFuture
  if (date > today) {
    return const AdvanceCheckResult(AdvanceCheck.inFuture);
  }

  // 7. afterEnd
  if (record.endDate != null && date > record.endDate!) {
    return const AdvanceCheckResult(AdvanceCheck.afterEnd);
  }

  // 8. refundDependency (D98): any refund stops being covered on its date
  if (record.payments.any((p) => p.amount.isNegative)) {
    final draftAdv = Advance.draft(
      recordId: record.id,
      amount: enteredAmount,
      date: date,
    );
    final withAdvance = record.copyWith(
      advances: [...record.advances, draftAdv],
    );
    final sortedPayments = List<Payment>.from(record.payments)
      ..sort((a, b) {
        final c = a.date.compareTo(b.date);
        if (c != 0) return c;
        return parseNumericSequenceFromId(a.paymentId)
            .compareTo(parseNumericSequenceFromId(b.paymentId));
      });

    final priorPayments = <Payment>[];
    for (final p in sortedPayments) {
      if (p.amount.isNegative) {
        final beforeRefundRec = withAdvance.copyWith(payments: priorPayments);
        final reallocatedPrior = reallocatePayments(beforeRefundRec);
        final finBeforeRefund = calculateRecordFinancials(
          beforeRefundRec.copyWith(payments: reallocatedPrior),
          p.date,
        );
        final refundMagnitude = -p.amount;
        if (finBeforeRefund.overpaymentAmount < refundMagnitude) {
          return AdvanceCheckResult(
            AdvanceCheck.refundDependency,
            onDate: p.date,
          );
        }
      }
      priorPayments.add(p);
    }
  }

  return const AdvanceCheckResult(AdvanceCheck.ok);
}

/// Live collateral headroom for Add Advance dialog (D94).
/// Returns `null` when [record] has no items.
LendableHeadroom? calculateLendableHeadroom(
  LedgerRecord record,
  List<ItemRate> rates,
  DateOnly today,
) {
  if (record.items.isEmpty) return null;
  final rateMap = _buildUsableRateMap(rates);
  var lendableTodayPaise = 0;
  for (final item in record.items) {
    final rate = rateMap[item.itemCategory.trim().toLowerCase()];
    final itemLendable = rate != null
        ? calculateLendable(liveItemValue(item, rate), item.lendPercentageBp)
        : item.lendableAmount;
    lendableTodayPaise = safeAdd(lendableTodayPaise, itemLendable.paise);
  }
  final lendableToday = Money(lendableTodayPaise);
  final owedToday = calculateRecordFinancials(record, today).totalDue;
  return LendableHeadroom(
    lendableToday: lendableToday,
    owedToday: owedToday,
    headroom: lendableToday - owedToday,
  );
}

/// Amount by which an advance takes `owedToday + amount` over `lendableToday` (D94).
Money overLendableBy(LendableHeadroom? headroomInfo, Money amount) {
  if (headroomInfo == null) return Money.zero;
  final excess = (headroomInfo.owedToday + amount) - headroomInfo.lendableToday;
  return excess.isPositive ? excess : Money.zero;
}

/// Amount by which a new record's principal exceeds the sum of its items' lendableAmount (D94).
Money overLendableForNewRecord(
  Money principal,
  Iterable<LedgerItem> items,
) {
  final list = items.toList();
  if (list.isEmpty) return Money.zero;
  var totalLendablePaise = 0;
  for (final item in list) {
    totalLendablePaise = safeAdd(totalLendablePaise, item.lendableAmount.paise);
  }
  final excess = principal - Money(totalLendablePaise);
  return excess.isPositive ? excess : Money.zero;
}

/// Helper for draft item lists (`ItemDraft`) on AddRecord sheet before domain `LedgerItem`s exist (D94).
Money overLendableForAmounts(
  Money principal,
  Iterable<Money> itemLendableAmounts,
) {
  final list = itemLendableAmounts.toList();
  if (list.isEmpty) return Money.zero;
  final totalLendable = list.sum();
  final excess = principal - totalLendable;
  return excess.isPositive ? excess : Money.zero;
}

// ============================================================================
// 5. COLLATERAL AND RISK
// ============================================================================

/// Resolves usable market rate: exists AND > 0 paise, else null (§3.3, D35).
Money? usableRate(List<ItemRate> rates, String category) {
  final catLower = category.trim().toLowerCase();
  for (final r in rates) {
    if (r.itemCategory.trim().toLowerCase() == catLower) {
      return r.ratePerUnit > Money.zero ? r.ratePerUnit : null;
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

/// Unique item categories lacking a usable rate across ACTIVE records with items.
Set<String> categoriesMissingRates(
  Iterable<LedgerRecord> records,
  List<ItemRate> rates,
) {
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

/// Returns the oldest `effectiveDate` among current rates if any rate is older than
/// [today] or has a legacy `0` value (Step 5 stale-rate banner); otherwise `null`.
DateOnly? oldestStaleRateDate(List<ItemRate> currentRates, DateOnly today) {
  DateOnly? oldest;
  var hasStale = false;
  for (final r in currentRates) {
    if (r.effectiveDate < today || r.ratePerUnit <= Money.zero) {
      hasStale = true;
    }
    if (oldest == null || r.effectiveDate < oldest) {
      oldest = r.effectiveDate;
    }
  }
  return hasStale ? oldest : null;
}

/// Stale-rate banner evaluation including whether `defaultItemCategory` is stale (D99).
({DateOnly? oldestStaleDate, bool defaultCategoryIsStale}) computeStaleRateInfo(
  List<ItemRate> currentRates,
  DateOnly today, {
  required String defaultItemCategory,
}) {
  DateOnly? oldest;
  var hasStale = false;
  var defaultStale = false;
  final defaultLower = defaultItemCategory.trim().toLowerCase();

  for (final r in currentRates) {
    final isStale = r.effectiveDate < today || r.ratePerUnit <= Money.zero;
    if (isStale) {
      hasStale = true;
      if (r.itemCategory.trim().toLowerCase() == defaultLower) {
        defaultStale = true;
      }
    }
    if (oldest == null || r.effectiveDate < oldest) {
      oldest = r.effectiveDate;
    }
  }

  return (
    oldestStaleDate: hasStale ? oldest : null,
    defaultCategoryIsStale: hasStale && defaultStale,
  );
}

/// Computes collection risks across all ACTIVE Borrower records (§3.3).
@Deprecated('Removed in Rev 6.30 D80 — delete after Phase 6 Dashboard cleanup')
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
    var itemValueAtLendingPaise = 0;
    final missingRateCategories = <String>[];
    var liveSumPaise = 0;
    var allRatesPresent = true;

    if (hasCollateral) {
      for (final item in record.items) {
        itemValueAtLendingPaise =
            safeAdd(itemValueAtLendingPaise, item.itemValue.paise);
        final rate = rateMap[item.itemCategory.trim().toLowerCase()];
        if (rate == null) {
          allRatesPresent = false;
          if (!missingRateCategories.contains(item.itemCategory)) {
            missingRateCategories.add(item.itemCategory);
          }
        } else if (allRatesPresent) {
          liveSumPaise =
              safeAdd(liveSumPaise, liveItemValue(item, rate).paise);
        }
      }
    }

    final itemValueAtLending = Money(itemValueAtLendingPaise);
    final currentCollateralValue =
        (hasCollateral && allRatesPresent) ? Money(liveSumPaise) : null;

    final isOvershoot =
        hasCollateral && projectedOutstanding >= itemValueAtLending;
    final isCollateralDrop = hasCollateral &&
        currentCollateralValue != null &&
        currentCollateralValue <= totalDue;

    final int group;
    final CollectionAlert? primaryAlert;

    if (isOvershoot && isCollateralDrop) {
      group = 1;
      final overshootGap = projectedOutstanding - itemValueAtLending;
      final dropGap = totalDue - currentCollateralValue;
      primaryAlert = dropGap > overshootGap
          ? CollateralDrop(record, currentCollateralValue, totalDue)
          : OvershootWarning(record, projectedOutstanding, itemValueAtLending);
    } else if (isOvershoot) {
      group = 2;
      primaryAlert =
          OvershootWarning(record, projectedOutstanding, itemValueAtLending);
    } else if (isCollateralDrop) {
      group = 3;
      primaryAlert = CollateralDrop(record, currentCollateralValue, totalDue);
    } else if (missingRateCategories.isNotEmpty) {
      group = 4;
      primaryAlert = RateMissing(record, missingRateCategories.first);
    } else {
      group = 5;
      primaryAlert = null;
    }

    risks.add(
      RecordRisk(
        record: record,
        currentCollateralValue: currentCollateralValue,
        missingRateCategories: missingRateCategories,
        totalDue: totalDue,
        projectedOutstanding: projectedOutstanding,
        itemValueAtLending: itemValueAtLending,
        financials: fin,
        alert: primaryAlert,
        riskGroup: group,
      ),
    );
  }

  risks.sort((a, b) {
    if (a.riskGroup != b.riskGroup) {
      return a.riskGroup.compareTo(b.riskGroup);
    }

    switch (a.riskGroup) {
      case 1:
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
      case 2:
        final gapA = (a.projectedOutstanding - a.itemValueAtLending).paise;
        final gapB = (b.projectedOutstanding - b.itemValueAtLending).paise;
        final cmp = gapB.compareTo(gapA);
        if (cmp != 0) return cmp;
      case 3:
        final gapA = (a.totalDue - a.currentCollateralValue!).paise;
        final gapB = (b.totalDue - b.currentCollateralValue!).paise;
        final cmp = gapB.compareTo(gapA);
        if (cmp != 0) return cmp;
      default:
        break;
    }

    final dateCmp = a.record.startDate.compareTo(b.record.startDate);
    if (dateCmp != 0) return dateCmp;
    return parseNumericSequenceFromId(a.record.transactionId)
        .compareTo(parseNumericSequenceFromId(b.record.transactionId));
  });

  return risks;
}

/// Risk Summary figures for Dashboard (Step 1, Step 5).
@Deprecated('Removed in Rev 6.30 D80 — delete after Phase 6 Dashboard cleanup')
typedef RiskSummaryFigures = ({
  int atRiskCount,
  Money totalExposure,
});

@Deprecated('Removed in Rev 6.30 D80 — delete after Phase 6 Dashboard cleanup')
RiskSummaryFigures computeRiskSummary(List<RecordRisk> risks) {
  var count = 0;
  var exposurePaise = 0;
  for (final r in risks) {
    if (r.atRisk) {
      count++;
      exposurePaise = safeAdd(exposurePaise, r.totalDue.paise);
    }
  }
  return (atRiskCount: count, totalExposure: Money(exposurePaise));
}

/// Emits collection alerts from computed risks (§3.4); safe records omitted.
@Deprecated('Removed in Rev 6.30 D80 — delete after Phase 6 Dashboard cleanup')
List<CollectionAlert> alertsFromRisks(List<RecordRisk> risks) {
  final alerts = <CollectionAlert>[];
  for (final r in risks) {
    if (r.riskGroup == 5) continue;

    if (r.overshoot && r.collateralDrop) {
      final overshootGap = r.projectedOutstanding - r.itemValueAtLending;
      final dropGap = r.totalDue - r.currentCollateralValue!;
      if (dropGap > overshootGap) {
        alerts
          ..add(CollateralDrop(r.record, r.currentCollateralValue!, r.totalDue))
          ..add(
            OvershootWarning(
              r.record,
              r.projectedOutstanding,
              r.itemValueAtLending,
            ),
          );
      } else {
        alerts
          ..add(
            OvershootWarning(
              r.record,
              r.projectedOutstanding,
              r.itemValueAtLending,
            ),
          )
          ..add(
            CollateralDrop(r.record, r.currentCollateralValue!, r.totalDue),
          );
      }
    } else if (r.overshoot) {
      alerts.add(
        OvershootWarning(
          r.record,
          r.projectedOutstanding,
          r.itemValueAtLending,
        ),
      );
    } else if (r.collateralDrop) {
      alerts.add(
        CollateralDrop(r.record, r.currentCollateralValue!, r.totalDue),
      );
    }

    for (final cat in r.missingRateCategories) {
      alerts.add(RateMissing(r.record, cat));
    }
  }
  return alerts;
}

@Deprecated('Removed in Rev 6.30 D80 — delete after Phase 6 Dashboard cleanup')
List<CollectionAlert> computeCollectionAlerts(List<RecordRisk> risks) =>
    alertsFromRisks(risks);

/// Collateral-based overdue check across ACTIVE Borrower AND Lender records (§3.3, D80, D102).
/// Populates `endDate`, `totalDueToday`, `interestOwedToday`, `collateralValueToday`,
/// `shortfallToday`, and `totalDueIn2Months` for every flagged record.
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

    var hasMissingRate = false;
    var currentValPaise = 0;
    for (final item in record.items) {
      final rate = rateMap[item.itemCategory.trim().toLowerCase()];
      if (rate == null) {
        hasMissingRate = true;
        break;
      }
      currentValPaise =
          safeAdd(currentValPaise, liveItemValue(item, rate).paise);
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
    final projFin = _calculateActiveFinancialsWithSums(
      record,
      projDate,
      sums.interestPaid,
      sums.principalPaid,
      sums.totalPaid,
    );

    final shortfall = fin.totalDue > currentVal
        ? fin.totalDue - currentVal
        : Money.zero;

    if (currentVal <= fin.totalDue) {
      overdue.add(
        OverdueRecord(
          record: record,
          reasons: const [OverdueReason.collateralBreachedNow],
          endDate: record.endDate,
          totalDueToday: fin.totalDue,
          interestOwedToday: fin.outstandingInterest,
          collateralValueToday: currentVal,
          shortfallToday: shortfall,
          totalDueIn2Months: projFin.totalDue,
        ),
      );
      continue;
    }

    if (projFin.totalDue >= currentVal) {
      overdue.add(
        OverdueRecord(
          record: record,
          reasons: const [OverdueReason.collateralProjected2Months],
          endDate: record.endDate,
          totalDueToday: fin.totalDue,
          interestOwedToday: fin.outstandingInterest,
          collateralValueToday: currentVal,
          shortfallToday: shortfall,
          totalDueIn2Months: projFin.totalDue,
        ),
      );
    }
  }

  return overdue;
}

/// ACTIVE Borrower & Lender records whose `endDate < today` and `totalDue > 0` (D102).
/// Takes no threshold and reads no payment or advance date (D101).
List<OverdueRecord> getPastEndDateOverdue(
  List<LedgerRecord> records,
  DateOnly today,
) {
  final overdue = <OverdueRecord>[];
  for (final r in records) {
    if (!r.status.isActive) continue;
    if (r.endDate == null || !(r.endDate! < today)) continue;
    final fin = calculateRecordFinancials(r, today);
    if (fin.totalDue <= Money.zero) continue;
    overdue.add(
      OverdueRecord(
        record: r,
        reasons: const [OverdueReason.pastEndDate],
        endDate: r.endDate,
        totalDueToday: fin.totalDue,
        interestOwedToday: fin.outstandingInterest,
      ),
    );
  }
  return overdue;
}

int _overdueReasonRank(OverdueReason r) {
  switch (r) {
    case OverdueReason.collateralBreachedNow:
      return 0;
    case OverdueReason.collateralProjected2Months:
      return 1;
    case OverdueReason.pastEndDate:
      return 2;
  }
}

/// Merges overdue lists into one row per record, preserving ALL active reasons
/// (ordered by severity) and all D80 / D102 engine figures.
List<OverdueRecord> mergeOverdueRecords(
  List<OverdueRecord> pastEndBased,
  List<OverdueRecord> collateralBased, {
  List<ItemRate>? rates,
}) {
  final byId = <String,
      ({
        LedgerRecord record,
        Set<OverdueReason> reasons,
        DateOnly? endDate,
        Money totalDueToday,
        Money interestOwedToday,
        Money? collateralValueToday,
        Money? shortfallToday,
        Money? totalDueIn2Months,
      })>{};

  void addItem(OverdueRecord o) {
    final existing = byId[o.record.id];
    if (existing == null) {
      byId[o.record.id] = (
        record: o.record,
        reasons: {...o.reasons},
        endDate: o.endDate ?? o.record.endDate,
        totalDueToday: o.totalDueToday,
        interestOwedToday: o.interestOwedToday,
        collateralValueToday: o.collateralValueToday,
        shortfallToday: o.shortfallToday,
        totalDueIn2Months: o.totalDueIn2Months,
      );
    } else {
      existing.reasons.addAll(o.reasons);
      byId[o.record.id] = (
        record: existing.record,
        reasons: existing.reasons,
        endDate: existing.endDate ?? o.endDate ?? existing.record.endDate,
        totalDueToday: o.collateralValueToday != null
            ? o.totalDueToday
            : (existing.totalDueToday.isZero
                ? o.totalDueToday
                : existing.totalDueToday),
        interestOwedToday: o.interestOwedToday.isPositive
            ? o.interestOwedToday
            : existing.interestOwedToday,
        collateralValueToday:
            o.collateralValueToday ?? existing.collateralValueToday,
        shortfallToday: o.shortfallToday ?? existing.shortfallToday,
        totalDueIn2Months: o.totalDueIn2Months ?? existing.totalDueIn2Months,
      );
    }
  }

  for (final o in pastEndBased) {
    addItem(o);
  }
  for (final o in collateralBased) {
    addItem(o);
  }

  final rateMap = rates != null ? _buildUsableRateMap(rates) : null;

  return byId.values.map((entry) {
    final sortedReasons = entry.reasons.toList()
      ..sort((a, b) => _overdueReasonRank(a).compareTo(_overdueReasonRank(b)));

    var collateralVal = entry.collateralValueToday;
    var shortfall = entry.shortfallToday;
    if (collateralVal == null &&
        rateMap != null &&
        entry.record.items.isNotEmpty) {
      var hasMissingRate = false;
      var currentValPaise = 0;
      for (final item in entry.record.items) {
        final rate = rateMap[item.itemCategory.trim().toLowerCase()];
        if (rate == null) {
          hasMissingRate = true;
          break;
        }
        currentValPaise =
            safeAdd(currentValPaise, liveItemValue(item, rate).paise);
      }
      if (!hasMissingRate) {
        collateralVal = Money(currentValPaise);
        shortfall = entry.totalDueToday > collateralVal
            ? entry.totalDueToday - collateralVal
            : Money.zero;
      }
    }

    return OverdueRecord(
      record: entry.record,
      reasons: sortedReasons,
      endDate: entry.endDate,
      totalDueToday: entry.totalDueToday,
      interestOwedToday: entry.interestOwedToday,
      collateralValueToday: collateralVal,
      shortfallToday: shortfall,
      totalDueIn2Months: entry.totalDueIn2Months,
    );
  }).toList();
}

/// Authoritative Dashboard overdue banner count (D59, D101, D102): one per unique overdue record.
int overdueBannerCount(
  List<LedgerRecord> records,
  List<ItemRate> rates,
  DateOnly today,
) {
  final pastEnd = getPastEndDateOverdue(records, today);
  final collateral = computeCollateralOverdue(records, rates, today);
  return mergeOverdueRecords(pastEnd, collateral, rates: rates).length;
}

({
  Money totalInterest,
  Money writtenOff,
  Money accruedFigure,
  Money cashFigure,
}) _profitFiguresForRecord(LedgerRecord record, DateOnly today) {
  final f = calculateRecordFinancials(record, today);
  final writtenOff = record.status.isSettled ? f.totalDue : Money.zero;
  final writtenOffPrincipal =
      record.status.isSettled ? f.outstandingPrincipal : Money.zero;
  return (
    totalInterest: f.totalInterest,
    writtenOff: writtenOff,
    accruedFigure: f.totalInterest - writtenOff,
    cashFigure: f.interestPaid - writtenOffPrincipal,
  );
}

/// Resolves deal-level [ProfitState] for a Lender record (§3.4, D74):
/// - Subtracts ALL Lender records linked to the Borrower record once (never double-counting).
/// - Accounts for write-offs on settled Borrower and Lender records.
/// - Returns [NetProfit] ONLY when the Borrower record AND every linked Lender record
///   are SETTLED; otherwise [InterimProfit].
/// - Returns [NoProfit] when `linkedRecordId` is null or unresolvable.
ProfitState resolveProfitState({
  required LedgerRecord lenderRecord,
  required DateOnly today,
  LedgerRecord? linkedRecord,
  List<LedgerRecord>? allRecords,
  List<LedgerRecord>? dealRecords,
}) {
  final targetId = lenderRecord.linkedRecordId;
  if (targetId == null) {
    return const NoProfit();
  }

  final sourceRecords = dealRecords ?? allRecords;

  var linked = linkedRecord;
  if (linked == null && sourceRecords != null) {
    for (final r in sourceRecords) {
      if (r.id == targetId && r.type == RecordType.borrower) {
        linked = r;
        break;
      }
    }
  }
  if (linked == null || linked.type != RecordType.borrower) {
    return const NoProfit();
  }

  final dealLenders = <LedgerRecord>[];
  if (sourceRecords != null) {
    for (final r in sourceRecords) {
      if (r.type == RecordType.lender && r.linkedRecordId == linked.id) {
        dealLenders.add(r);
      }
    }
  }
  if (!dealLenders.any((r) => r.id == lenderRecord.id)) {
    dealLenders.add(lenderRecord);
  }

  final bFig = _profitFiguresForRecord(linked, today);
  var lenderAccruedSumPaise = 0;
  var allLendersSettled = true;
  for (final l in dealLenders) {
    final lFig = _profitFiguresForRecord(l, today);
    lenderAccruedSumPaise = safeAdd(lenderAccruedSumPaise, lFig.accruedFigure.paise);
    if (!l.status.isSettled) {
      allLendersSettled = false;
    }
  }

  final dealAccruedProfit = Money(
    safeSubtract(bFig.accruedFigure.paise, lenderAccruedSumPaise),
  );
  final isFinal = linked.status.isSettled && allLendersSettled;

  return isFinal
      ? NetProfit(dealAccruedProfit, lenderRecordCount: dealLenders.length)
      : InterimProfit(dealAccruedProfit, lenderRecordCount: dealLenders.length);
}

/// Summarizes all Lender records linked to [borrowerRecord] of every status (D96, §3.4).
LinkedLenderState summarizeLinkedLenders({
  required LedgerRecord borrowerRecord,
  required List<LedgerRecord> lenderRecords,
  required Map<String, Lender> lendersById,
  required DateOnly today,
}) {
  final matching = [
    for (final r in lenderRecords)
      if (r.type == RecordType.lender && r.linkedRecordId == borrowerRecord.id)
        r,
  ]..sort((a, b) {
      final dateCmp = a.startDate.compareTo(b.startDate);
      if (dateCmp != 0) return dateCmp;
      final seqA = a.txnSeq > 0 ? a.txnSeq : parseNumericSequenceFromId(a.transactionId);
      final seqB = b.txnSeq > 0 ? b.txnSeq : parseNumericSequenceFromId(b.transactionId);
      final seqCmp = seqA.compareTo(seqB);
      if (seqCmp != 0) return seqCmp;
      return a.id.compareTo(b.id);
    });

  if (matching.isEmpty) return LinkedLenderState.empty;

  final rows = <LinkedLenderRowData>[];
  var openCount = 0;
  var openDuePaise = 0;

  for (final lr in matching) {
    final lender = lr.lenderId != null ? lendersById[lr.lenderId!] : null;
    final fin = calculateRecordFinancials(lr, today);
    final isActive = lr.status.isActive;
    final dueToday = isActive ? fin.totalDue : Money.zero;
    final writtenOff = isActive ? Money.zero : fin.totalDue;
    if (isActive) {
      openCount++;
      openDuePaise = safeAdd(openDuePaise, dueToday.paise);
    }
    var pledgedCount = 0;
    for (final item in lr.items) {
      if (item.sourceItemId != null && item.sourceItemId!.isNotEmpty) {
        pledgedCount++;
      }
    }
    rows.add(
      LinkedLenderRowData(
        recordId: lr.id,
        transactionId: lr.transactionId,
        lenderId: lr.lenderId ?? '',
        lenderName: lender?.name ?? '',
        lenderDisplayId: lender?.displayId ?? '',
        status: lr.status,
        settledDate: lr.settledDate,
        dueToday: dueToday,
        writtenOff: writtenOff,
        pledgedItemCount: pledgedCount,
      ),
    );
  }

  return LinkedLenderState(
    rows: List.unmodifiable(rows),
    linkedCount: rows.length,
    openCount: openCount,
    openDueToday: Money(openDuePaise),
  );
}

/// Resolves minimal linked Borrower display metadata for a Lender record (D96, §3.4).
LinkedBorrowerInfo? linkedBorrowerLine({
  required LedgerRecord lenderRecord,
  LedgerRecord? borrowerRecord,
}) {
  final linkId = lenderRecord.linkedRecordId;
  if (linkId == null || linkId.isEmpty) return null;
  if (borrowerRecord == null ||
      borrowerRecord.id != linkId ||
      borrowerRecord.type != RecordType.borrower) {
    return null;
  }
  return LinkedBorrowerInfo(
    recordId: borrowerRecord.id,
    transactionId: borrowerRecord.transactionId,
    status: borrowerRecord.status,
    settledDate: borrowerRecord.settledDate,
  );
}

// ============================================================================
// 6. AGGREGATES
// ============================================================================

/// Calculates Dashboard statistics across ACTIVE records (§3.5, D22, FIX-DASH-NET-1).
DashboardStats getDashboard(List<LedgerRecord> records, DateOnly today) {
  var totalPrincipalLentPaise = 0;
  var borrowerInterestPaise = 0;
  var borrowerTotalDuePaise = 0;
  var activeBorrowerCount = 0;

  var totalPrincipalBorrowedPaise = 0;
  var lenderInterestPaise = 0;
  var lenderTotalDuePaise = 0;
  var activeLenderCount = 0;

  for (final r in records) {
    if (!r.status.isActive) continue;
    final fin = calculateRecordFinancials(r, today);
    if (r.type == RecordType.borrower) {
      activeBorrowerCount++;
      totalPrincipalLentPaise =
          safeAdd(totalPrincipalLentPaise, principalAsOf(r, today).paise);
      borrowerInterestPaise =
          safeAdd(borrowerInterestPaise, fin.totalInterest.paise);
      borrowerTotalDuePaise =
          safeAdd(borrowerTotalDuePaise, fin.totalDue.paise);
    } else {
      activeLenderCount++;
      totalPrincipalBorrowedPaise =
          safeAdd(totalPrincipalBorrowedPaise, principalAsOf(r, today).paise);
      lenderInterestPaise =
          safeAdd(lenderInterestPaise, fin.totalInterest.paise);
      lenderTotalDuePaise = safeAdd(lenderTotalDuePaise, fin.totalDue.paise);
    }
  }

  return DashboardStats(
    totalPrincipalLent: Money(totalPrincipalLentPaise),
    totalInterestAccruedBorrowers: Money(borrowerInterestPaise),
    totalDueBorrowers: Money(borrowerTotalDuePaise),
    activeBorrowerCount: activeBorrowerCount,
    totalPrincipalBorrowed: Money(totalPrincipalBorrowedPaise),
    totalInterestPayableLenders: Money(lenderInterestPaise),
    totalDueLenders: Money(lenderTotalDuePaise),
    activeLenderCount: activeLenderCount,
    netInterest: Money(safeSubtract(borrowerInterestPaise, lenderInterestPaise)),
  );
}

/// Builds Borrower report rows across ACTIVE records (§3.5).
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
    var totalPrinPaise = 0;
    var totalIntPaise = 0;
    var totalPaidPaise = 0;
    var totalDuePaise = 0;
    var isOverdue = false;

    for (final r in bRecords) {
      totalPrinPaise = safeAdd(totalPrinPaise, principalAsOf(r, today).paise);
      final fin = calculateRecordFinancials(r, today);
      totalIntPaise = safeAdd(totalIntPaise, fin.totalInterest.paise);
      totalPaidPaise = safeAdd(totalPaidPaise, fin.totalPaid.paise);
      totalDuePaise = safeAdd(totalDuePaise, fin.totalDue.paise);
      if (!isOverdue &&
          overdueRecordIds != null &&
          overdueRecordIds.contains(r.id)) {
        isOverdue = true;
      }
    }

    reports.add(
      BorrowerReport(
        borrowerId: entry.key,
        displayId: entry.key,
        name: '',
        phone: '',
        activeRecordCount: bRecords.length,
        totalPrincipalLent: Money(totalPrinPaise),
        totalInterestAccrued: Money(totalIntPaise),
        totalPaid: Money(totalPaidPaise),
        totalDue: Money(totalDuePaise),
        isOverdue: isOverdue,
      ),
    );
  }

  return reports;
}

/// Builds Lender report rows across ACTIVE records (§3.5).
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
    var totalPrinPaise = 0;
    var totalIntPaise = 0;
    var totalPaidPaise = 0;
    var totalDuePaise = 0;
    var isOverdue = false;

    for (final r in lRecords) {
      totalPrinPaise = safeAdd(totalPrinPaise, principalAsOf(r, today).paise);
      final fin = calculateRecordFinancials(r, today);
      totalIntPaise = safeAdd(totalIntPaise, fin.totalInterest.paise);
      totalPaidPaise = safeAdd(totalPaidPaise, fin.totalPaid.paise);
      totalDuePaise = safeAdd(totalDuePaise, fin.totalDue.paise);
      if (!isOverdue &&
          overdueRecordIds != null &&
          overdueRecordIds.contains(r.id)) {
        isOverdue = true;
      }
    }

    reports.add(
      LenderReport(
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
      ),
    );
  }

  return reports;
}

/// Cash-basis monthly interest earnings across records of EVERY status (§3.5).
List<MonthlyEarning> getMonthlyInterest(List<LedgerRecord> records) {
  final receivedMap = <String, Money>{};
  final paidMap = <String, Money>{};
  final monthsSet = <String>{};

  for (final record in records) {
    for (final p in record.payments) {
      final key =
          '${p.date.year.toString().padLeft(4, '0')}-${p.date.month.toString().padLeft(2, '0')}';
      monthsSet.add(key);

      if (record.type == RecordType.borrower) {
        receivedMap[key] = (receivedMap[key] ?? Money.zero) + p.interestPaid;
      } else if (record.type == RecordType.lender) {
        paidMap[key] = (paidMap[key] ?? Money.zero) + p.interestPaid;
      }
    }
  }

  final sortedKeys = monthsSet.toList()..sort();
  return [
    for (final k in sortedKeys)
      () {
        final parts = k.split('-');
        final rec = receivedMap[k] ?? Money.zero;
        final pd = paidMap[k] ?? Money.zero;
        return MonthlyEarning(
          year: int.parse(parts[0]),
          month: int.parse(parts[1]),
          interestReceived: rec,
          interestPaid: pd,
          net: rec - pd,
        );
      }(),
  ];
}

/// Cash-basis monthly interest earnings from SQL-aggregated [MonthlyInterestRow]s (D88).
/// SQL sums `payments.interestPaid` by month and record type; engine builds `MonthlyEarning`.
List<MonthlyEarning> getMonthlyInterestFromRows(
  Iterable<MonthlyInterestRow> rows,
) {
  final receivedMap = <String, Money>{};
  final paidMap = <String, Money>{};
  final monthsSet = <String>{};

  for (final r in rows) {
    final key =
        '${r.year.toString().padLeft(4, '0')}-${r.month.toString().padLeft(2, '0')}';
    monthsSet.add(key);
    if (r.recordType == RecordType.borrower) {
      receivedMap[key] = (receivedMap[key] ?? Money.zero) + r.interestPaidSum;
    } else if (r.recordType == RecordType.lender) {
      paidMap[key] = (paidMap[key] ?? Money.zero) + r.interestPaidSum;
    }
  }

  final sortedKeys = monthsSet.toList()..sort();
  return [
    for (final k in sortedKeys)
      () {
        final parts = k.split('-');
        final rec = receivedMap[k] ?? Money.zero;
        final pd = paidMap[k] ?? Money.zero;
        return MonthlyEarning(
          year: int.parse(parts[0]),
          month: int.parse(parts[1]),
          interestReceived: rec,
          interestPaid: pd,
          net: rec - pd,
        );
      }(),
  ];
}

DateOnly _dayBeforeMonth(int year, int month) {
  if (month == 1) return DateOnly(year - 1, 12, 31);
  final prevMonth = month - 1;
  return DateOnly(year, prevMonth, daysInMonth(year, prevMonth));
}

int _yearMonthIndex(int year, int month) => year * 12 + (month - 1);

({int year, int month}) _yearMonthFromIndex(int index) {
  final y = _floorDiv12(index);
  final m = index - y * 12 + 1;
  return (year: y, month: m);
}

/// Accrual monthly profit & loss for one calendar month `(year, month)` (D103, D104).
MonthlyProfit getMonthlyProfit(
  List<LedgerRecord> records,
  int year,
  int month,
  DateOnly today,
) {
  final monthStart = DateOnly(year, month, 1);
  final isPartial = year == today.year && month == today.month;
  if (monthStart > today) {
    return MonthlyProfit(
      year: year,
      month: month,
      interestEarned: Money.zero,
      interestCost: Money.zero,
      interestMargin: Money.zero,
      writtenOff: Money.zero,
      lenderWaived: Money.zero,
      profit: Money.zero,
      isPartialMonth: false,
    );
  }

  final monthEnd = DateOnly(year, month, daysInMonth(year, month));
  final periodEnd = monthEnd < today ? monthEnd : today;
  final dayBefore = _dayBeforeMonth(year, month);

  var earnedPaise = 0;
  var costPaise = 0;
  var writtenOffPaise = 0;
  var lenderWaivedPaise = 0;

  for (final rec in records) {
    if (rec.status.isSettled && rec.settledDate == null) continue;
    if (rec.startDate > periodEnd) continue;
    if (rec.status.isSettled && rec.settledDate! < monthStart) continue;
    if (rec.status.isActive && rec.endDate != null && rec.endDate! < monthStart) {
      continue;
    }

    final settledInMonth = rec.status.isSettled &&
        rec.settledDate!.year == year &&
        rec.settledDate!.month == month;

    var chargedPaise = safeSubtract(
      interestAsOf(rec, periodEnd).paise,
      interestAsOf(rec, dayBefore).paise,
    );

    if (settledInMonth && rec.calculatedInterest != null) {
      final atSettled = interestAsOf(rec, rec.settledDate!).paise;
      final trueUp = safeSubtract(rec.calculatedInterest!.paise, atSettled);
      chargedPaise = safeAdd(chargedPaise, trueUp);
    }

    if (rec.type.isBorrower) {
      earnedPaise = safeAdd(earnedPaise, chargedPaise);
    } else {
      costPaise = safeAdd(costPaise, chargedPaise);
    }

    if (settledInMonth) {
      final fin = calculateRecordFinancials(rec, rec.settledDate!);
      if (rec.type.isBorrower) {
        writtenOffPaise = safeAdd(writtenOffPaise, fin.totalDue.paise);
      } else {
        lenderWaivedPaise = safeAdd(lenderWaivedPaise, fin.totalDue.paise);
      }
    }
  }

  final marginPaise = safeSubtract(earnedPaise, costPaise);
  final profitPaise =
      safeAdd(safeSubtract(marginPaise, writtenOffPaise), lenderWaivedPaise);

  return MonthlyProfit(
    year: year,
    month: month,
    interestEarned: Money(earnedPaise),
    interestCost: Money(costPaise),
    interestMargin: Money(marginPaise),
    writtenOff: Money(writtenOffPaise),
    lenderWaived: Money(lenderWaivedPaise),
    profit: Money(profitPaise),
    isPartialMonth: isPartial,
  );
}

/// Complete Monthly Profit & Loss report using the D103 13-boundary single-pass cost rule.
/// [records] should contain the ACTIVE snapshot plus SETTLED records with `settledDate`
/// in the 12-month window (never every settled record).
MonthlyProfitReport getMonthlyProfitReport({
  required List<LedgerRecord> records,
  required List<MonthlyInterestRow> cashRows,
  required List<ItemRate> rates,
  required int year,
  required int month,
  required DateOnly today,
  int? unplacedSettledCount,
}) {
  final endIdx = _yearMonthIndex(year, month);
  final startIdx = endIdx - 11;

  final stripYears = List<int>.filled(12, 0);
  final stripMonths = List<int>.filled(12, 0);
  final stripStarts = <DateOnly>[];
  final stripFuture = List<bool>.filled(12, false);
  final boundaries = <DateOnly>[];

  final firstYm = _yearMonthFromIndex(startIdx);
  boundaries.add(_dayBeforeMonth(firstYm.year, firstYm.month));

  for (var i = 0; i < 12; i++) {
    final ym = _yearMonthFromIndex(startIdx + i);
    stripYears[i] = ym.year;
    stripMonths[i] = ym.month;
    final mStart = DateOnly(ym.year, ym.month, 1);
    stripStarts.add(mStart);
    if (mStart > today) {
      stripFuture[i] = true;
      boundaries.add(boundaries.last);
    } else {
      final mEnd = DateOnly(ym.year, ym.month, daysInMonth(ym.year, ym.month));
      boundaries.add(mEnd < today ? mEnd : today);
    }
  }

  final earnedArr = List<int>.filled(12, 0);
  final costArr = List<int>.filled(12, 0);
  final writtenOffArr = List<int>.filled(12, 0);
  final waivedArr = List<int>.filled(12, 0);

  final windowFirstStart = stripStarts.first;
  final windowLastEnd = boundaries.last;
  var countedUnplaced = 0;

  for (final rec in records) {
    if (rec.status.isSettled && rec.settledDate == null) {
      countedUnplaced++;
      continue;
    }
    if (rec.startDate > windowLastEnd) continue;
    if (rec.status.isSettled && rec.settledDate! < windowFirstStart) continue;
    if (rec.status.isActive &&
        rec.endDate != null &&
        rec.endDate! < windowFirstStart) {
      continue;
    }

    final stopDate = rec.status.isSettled ? rec.settledDate! : rec.endDate;
    var prevVal = interestAsOf(rec, boundaries[0]).paise;

    for (var i = 0; i < 12; i++) {
      if (stripFuture[i]) break;
      if (stopDate != null && stripStarts[i] > stopDate) break;

      final curVal = interestAsOf(rec, boundaries[i + 1]).paise;
      var delta = safeSubtract(curVal, prevVal);
      prevVal = curVal;

      final settledInThisMonth = rec.status.isSettled &&
          rec.settledDate!.year == stripYears[i] &&
          rec.settledDate!.month == stripMonths[i];

      if (settledInThisMonth && rec.calculatedInterest != null) {
        final atSettled = interestAsOf(rec, rec.settledDate!).paise;
        delta = safeAdd(delta, safeSubtract(rec.calculatedInterest!.paise, atSettled));
      }

      if (delta != 0) {
        if (rec.type.isBorrower) {
          earnedArr[i] = safeAdd(earnedArr[i], delta);
        } else {
          costArr[i] = safeAdd(costArr[i], delta);
        }
      }

      if (settledInThisMonth) {
        final fin = calculateRecordFinancials(rec, rec.settledDate!);
        if (rec.type.isBorrower) {
          writtenOffArr[i] = safeAdd(writtenOffArr[i], fin.totalDue.paise);
        } else {
          waivedArr[i] = safeAdd(waivedArr[i], fin.totalDue.paise);
        }
      }
    }
  }

  final strip = <MonthlyProfit>[];
  for (var i = 0; i < 12; i++) {
    final margin = safeSubtract(earnedArr[i], costArr[i]);
    final profit = safeAdd(safeSubtract(margin, writtenOffArr[i]), waivedArr[i]);
    strip.add(
      MonthlyProfit(
        year: stripYears[i],
        month: stripMonths[i],
        interestEarned: Money(earnedArr[i]),
        interestCost: Money(costArr[i]),
        interestMargin: Money(margin),
        writtenOff: Money(writtenOffArr[i]),
        lenderWaived: Money(waivedArr[i]),
        profit: Money(profit),
        isPartialMonth: stripYears[i] == today.year && stripMonths[i] == today.month,
      ),
    );
  }

  // Cash memo for selected month
  final allCash = getMonthlyInterestFromRows(cashRows);
  var cashMemo = MonthlyEarning(
    year: year,
    month: month,
    interestReceived: Money.zero,
    interestPaid: Money.zero,
    net: Money.zero,
  );
  for (final c in allCash) {
    if (c.year == year && c.month == month) {
      cashMemo = c;
      break;
    }
  }

  // Current-month-only exposure memo lines (D102, D103, D104)
  Money? uncollectedInterestToday;
  Money? overdueInterestOwed;
  Money? totalShortfall;
  if (year == today.year && month == today.month) {
    var uncollectedPaise = 0;
    for (final r in records) {
      if (r.status.isActive && r.type.isBorrower) {
        uncollectedPaise = safeAdd(
          uncollectedPaise,
          calculateRecordFinancials(r, today).outstandingInterest.paise,
        );
      }
    }
    uncollectedInterestToday = Money(uncollectedPaise);

    final mergedOverdue = mergeOverdueRecords(
      getPastEndDateOverdue(records, today),
      computeCollateralOverdue(records, rates, today),
      rates: rates,
    );
    var overdueIntPaise = 0;
    var shortfallPaise = 0;
    for (final o in mergedOverdue) {
      if (!o.record.type.isBorrower) continue;
      overdueIntPaise = safeAdd(overdueIntPaise, o.interestOwedToday.paise);
      if (o.shortfallToday != null) {
        shortfallPaise = safeAdd(shortfallPaise, o.shortfallToday!.paise);
      }
    }
    overdueInterestOwed = Money(overdueIntPaise);
    totalShortfall = Money(shortfallPaise);
  }

  return MonthlyProfitReport(
    selectedMonth: strip.last,
    strip12Months: List.unmodifiable(strip),
    cashMemo: cashMemo,
    uncollectedInterestToday: uncollectedInterestToday,
    overdueInterestOwed: overdueInterestOwed,
    totalShortfall: totalShortfall,
    unplacedSettledCount: unplacedSettledCount ?? countedUnplaced,
  );
}

ProfitTotals _sumProfitDeals(List<ProfitDeal> deals) {
  var earned = 0;
  var cost = 0;
  var writtenOff = 0;
  var accrued = 0;
  var cash = 0;
  for (final d in deals) {
    earned = safeAdd(earned, d.interestEarned.paise);
    cost = safeAdd(cost, d.interestCost.paise);
    writtenOff = safeAdd(writtenOff, d.writtenOff.paise);
    accrued = safeAdd(accrued, d.accruedProfit.paise);
    cash = safeAdd(cash, d.cashProfit.paise);
  }
  return ProfitTotals(
    interestEarned: Money(earned),
    interestCost: Money(cost),
    writtenOff: Money(writtenOff),
    accruedProfit: Money(accrued),
    cashProfit: Money(cash),
  );
}

int _compareRecordsNewestFirst(LedgerRecord a, LedgerRecord b) {
  final dateCmp = b.startDate.compareTo(a.startDate);
  if (dateCmp != 0) return dateCmp;
  return parseNumericSequenceFromId(b.transactionId)
      .compareTo(parseNumericSequenceFromId(a.transactionId));
}

/// Builds the full Profit report across ALL active and settled records (§3.4, D74).
///
/// Every record is counted exactly once across three sections:
/// 1. Own money (Borrower records with no linked Lender records)
/// 2. Linked to borrowed money (Borrower record + all Lender records linked to it)
/// 3. Borrowing not linked (Lender records with null or unresolvable `linkedRecordId`)
ProfitReport getProfitReport(List<LedgerRecord> records, DateOnly today) {
  final borrowersById = <String, LedgerRecord>{};
  for (final r in records) {
    if (r.type == RecordType.borrower) {
      borrowersById[r.id] = r;
    }
  }

  final lendersByBorrowerId = <String, List<LedgerRecord>>{};
  final unlinkedLenders = <LedgerRecord>[];

  for (final r in records) {
    if (r.type != RecordType.lender) continue;
    final linkId = r.linkedRecordId;
    if (linkId != null && borrowersById.containsKey(linkId)) {
      lendersByBorrowerId.putIfAbsent(linkId, () => []).add(r);
    } else {
      unlinkedLenders.add(r);
    }
  }

  final ownMoneyDeals = <ProfitDeal>[];
  final linkedDeals = <ProfitDeal>[];

  final sortedBorrowers = borrowersById.values.toList()
    ..sort(_compareRecordsNewestFirst);

  for (final b in sortedBorrowers) {
    final bFig = _profitFiguresForRecord(b, today);
    final linkedLenders = lendersByBorrowerId[b.id];

    if (linkedLenders == null || linkedLenders.isEmpty) {
      ownMoneyDeals.add(
        ProfitDeal(
          kind: ProfitDealKind.ownMoney,
          primaryRecord: b,
          interestEarned: bFig.totalInterest,
          interestCost: Money.zero,
          writtenOff: bFig.writtenOff,
          accruedProfit: bFig.accruedFigure,
          cashProfit: bFig.cashFigure,
          isFinal: b.status.isSettled,
        ),
      );
      continue;
    }

    final sortedLenders = List<LedgerRecord>.from(linkedLenders)
      ..sort(_compareRecordsNewestFirst);

    var costPaise = 0;
    var lenderCashPaise = 0;
    var allLendersSettled = true;

    for (final l in sortedLenders) {
      final lFig = _profitFiguresForRecord(l, today);
      costPaise = safeAdd(costPaise, lFig.accruedFigure.paise);
      lenderCashPaise = safeAdd(lenderCashPaise, lFig.cashFigure.paise);
      if (!l.status.isSettled) {
        allLendersSettled = false;
      }
    }

    final interestCost = Money(costPaise);
    final accruedProfit = Money(
      safeSubtract(bFig.accruedFigure.paise, costPaise),
    );
    final cashProfit = Money(
      safeSubtract(bFig.cashFigure.paise, lenderCashPaise),
    );

    linkedDeals.add(
      ProfitDeal(
        kind: ProfitDealKind.linkedToBorrowed,
        primaryRecord: b,
        linkedLenderRecords: List.unmodifiable(sortedLenders),
        interestEarned: bFig.totalInterest,
        interestCost: interestCost,
        writtenOff: bFig.writtenOff,
        accruedProfit: accruedProfit,
        cashProfit: cashProfit,
        isFinal: b.status.isSettled && allLendersSettled,
      ),
    );
  }

  unlinkedLenders.sort(_compareRecordsNewestFirst);
  final unlinkedDeals = <ProfitDeal>[];
  for (final l in unlinkedLenders) {
    final lFig = _profitFiguresForRecord(l, today);
    unlinkedDeals.add(
      ProfitDeal(
        kind: ProfitDealKind.unlinkedBorrowing,
        primaryRecord: l,
        interestEarned: Money.zero,
        interestCost: lFig.accruedFigure,
        writtenOff: Money.zero,
        accruedProfit: -lFig.accruedFigure,
        cashProfit: -lFig.cashFigure,
        isFinal: l.status.isSettled,
      ),
    );
  }

  final ownTotals = _sumProfitDeals(ownMoneyDeals);
  final linkedTotals = _sumProfitDeals(linkedDeals);
  final unlinkedTotals = _sumProfitDeals(unlinkedDeals);

  final grandTotals = ProfitTotals(
    interestEarned:
        ownTotals.interestEarned + linkedTotals.interestEarned + unlinkedTotals.interestEarned,
    interestCost:
        ownTotals.interestCost + linkedTotals.interestCost + unlinkedTotals.interestCost,
    writtenOff:
        ownTotals.writtenOff + linkedTotals.writtenOff + unlinkedTotals.writtenOff,
    accruedProfit:
        ownTotals.accruedProfit + linkedTotals.accruedProfit + unlinkedTotals.accruedProfit,
    cashProfit:
        ownTotals.cashProfit + linkedTotals.cashProfit + unlinkedTotals.cashProfit,
  );

  return ProfitReport(
    ownMoneyDeals: List.unmodifiable(ownMoneyDeals),
    linkedDeals: List.unmodifiable(linkedDeals),
    unlinkedBorrowingDeals: List.unmodifiable(unlinkedDeals),
    ownMoneyTotals: ownTotals,
    linkedTotals: linkedTotals,
    unlinkedTotals: unlinkedTotals,
    grandTotals: grandTotals,
  );
}

// ============================================================================
// 7. IDS
// ============================================================================

/// Accepted ID patterns (§1.2, G.1).
final RegExp borrowerIdPattern = RegExp(r'^CUST\d{2}-\d{2}-\d{2,}$');
final RegExp legacyBorrowerIdPattern = RegExp(r'^CUST-\d{4,}$');
final RegExp lenderIdPattern = RegExp(r'^LEND\d{2}-\d{2}-\d{2,}$');
final RegExp transactionIdPattern = RegExp(r'^TRAN(0[1-9]|1[0-2])\d{2}\d{2,}$');
final RegExp legacyTransactionIdPattern = RegExp(r'^TXN-\d{6,}$');
final RegExp paymentIdPattern = RegExp(r'^PAY(0[1-9]|1[0-2])\d{2}\d{2,}$');
final RegExp advanceIdPattern = RegExp(r'^ADV(0[1-9]|1[0-2])\d{2}\d{2,}$');

/// Validates a display ID against its accepted pattern (§1.2, case-sensitive).
bool isValidDisplayId(String id, IdKind kind) {
  switch (kind) {
    case IdKind.borrower:
      return borrowerIdPattern.hasMatch(id) ||
          legacyBorrowerIdPattern.hasMatch(id);
    case IdKind.lender:
      return lenderIdPattern.hasMatch(id);
    case IdKind.transaction:
      return transactionIdPattern.hasMatch(id) ||
          legacyTransactionIdPattern.hasMatch(id);
    case IdKind.payment:
      return paymentIdPattern.hasMatch(id);
    case IdKind.advance:
      return advanceIdPattern.hasMatch(id);
  }
}

/// Returns true if [id] uses a legacy pre-1.4 pattern (kept verbatim on import).
bool isLegacyDisplayId(String id, IdKind kind) {
  switch (kind) {
    case IdKind.borrower:
      return legacyBorrowerIdPattern.hasMatch(id);
    case IdKind.transaction:
      return legacyTransactionIdPattern.hasMatch(id);
    case IdKind.lender:
    case IdKind.payment:
    case IdKind.advance:
      return false;
  }
}

/// FY prefix `CUSTxx-yy-` (FY runs 1 April – 31 March, §1.2).
String borrowerIdPrefix(DateTime date) {
  final startYear = date.month >= 4 ? date.year : date.year - 1;
  final endYear = startYear + 1;
  final fyStart = (startYear % 100).toString().padLeft(2, '0');
  final fyEnd = (endYear % 100).toString().padLeft(2, '0');
  return 'CUST$fyStart-$fyEnd-';
}

/// FY prefix `LENDxx-yy-` (FY runs 1 April – 31 March, §1.2).
String lenderIdPrefix(DateTime date) {
  final startYear = date.month >= 4 ? date.year : date.year - 1;
  final endYear = startYear + 1;
  final fyStart = (startYear % 100).toString().padLeft(2, '0');
  final fyEnd = (endYear % 100).toString().padLeft(2, '0');
  return 'LEND$fyStart-$fyEnd-';
}

/// Month prefix `TRANmmyy` (§1.2).
String transactionIdPrefix(DateTime date) =>
    'TRAN${date.month.toString().padLeft(2, '0')}${(date.year % 100).toString().padLeft(2, '0')}';

/// Month prefix `PAYmmyy` (§1.2).
String paymentIdPrefix(DateTime date) =>
    'PAY${date.month.toString().padLeft(2, '0')}${(date.year % 100).toString().padLeft(2, '0')}';

/// Month prefix `ADVmmyy` (§1.2, D92).
String advanceIdPrefix(DateTime date) =>
    'ADV${date.month.toString().padLeft(2, '0')}${(date.year % 100).toString().padLeft(2, '0')}';

String formatDisplayId(String prefix, int seq) {
  if (seq < 1) {
    throw ArgumentError.value(seq, 'seq', 'Sequence must be at least 1');
  }
  return '$prefix${seq.toString().padLeft(2, '0')}';
}

int parseSequence(String id, String prefix) {
  if (!id.startsWith(prefix)) {
    throw ArgumentError('ID $id does not start with prefix $prefix');
  }
  return int.parse(id.substring(prefix.length));
}

/// Next sequence: `1 + max numeric sequence` under [prefix] across live + retired IDs.
int nextSequence(
  String prefix,
  Iterable<String> liveIds,
  Iterable<String> retiredIds,
) {
  var maxSeq = 0;
  for (final id in [...liveIds, ...retiredIds]) {
    if (id.startsWith(prefix)) {
      final seq = int.tryParse(id.substring(prefix.length));
      if (seq != null && seq > maxSeq) maxSeq = seq;
    }
  }
  return maxSeq + 1;
}

// ============================================================================
// 8. DECISION RULES
// ============================================================================

/// 7-day notification throttle check (Step 3, Step 11A, §4.2 Gate 12).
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

  if (lastNotifiedDate == null && lastNotifiedUtcEpoch == null) return true;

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

/// Trigger surface for automatic backup spacing rules (D42).
enum AutoBackupTrigger {
  launch,
  background,
  windowsClose,
}

/// Evaluates whether an automatic backup should run (D42, D48, D66).
/// - Requires autoBackupEnabled, a configured folder, changed data (`dataRevision > backedUpRevision`),
///   and at least one borrower, lender, or record (`hasAnyData`, D66).
/// - Spacing: 10 minutes on launch, 60 seconds on background / Windows close.
bool shouldRunAutomaticBackup({
  required AutoBackupTrigger trigger,
  required bool autoBackupEnabled,
  required bool hasBackupFolder,
  required bool hasAnyData,
  required int dataRevision,
  required int backedUpRevision,
  required int? lastBackupUtcEpoch,
  required int currentUtcEpoch,
  bool backupModeChosen = true,
}) {
  if (!backupModeChosen || !autoBackupEnabled || !hasBackupFolder || !hasAnyData) {
    return false;
  }
  if (dataRevision <= backedUpRevision) return false;
  if (lastBackupUtcEpoch == null) return true;

  final minSpacingMs = trigger == AutoBackupTrigger.launch
      ? 10 * 60 * 1000 // 10 minutes
      : 60 * 1000; // 60 seconds
  return (currentUtcEpoch - lastBackupUtcEpoch) >= minSpacingMs;
}

/// Evaluates whether the in-app backup reminder banner should show (Step 10, D48, D66, D106).
/// Shows when:
/// 1. Backup setup mode has not been chosen yet (`!backupModeChosen`, D106); OR
/// 2. No backup folder is set; OR
/// 3. `lastBackupError` is non-empty; OR
/// 4. Data changed (`dataRevision > backedUpRevision`), database is non-empty (`hasAnyData`),
///    and `lastBackupAt` is null or more than 3 days old.
bool shouldShowBackupReminder({
  required bool hasBackupFolder,
  required String? lastBackupError,
  required int dataRevision,
  required int backedUpRevision,
  required bool hasAnyData,
  required int? lastBackupUtcEpoch,
  required int currentUtcEpoch,
  bool backupModeChosen = true,
}) {
  if (!backupModeChosen) return true;
  if (!hasBackupFolder) return true;
  if (lastBackupError != null && lastBackupError.trim().isNotEmpty) return true;
  if (dataRevision > backedUpRevision && hasAnyData) {
    if (lastBackupUtcEpoch == null) return true;
    const threeDaysMs = 3 * 24 * 3600 * 1000;
    return (currentUtcEpoch - lastBackupUtcEpoch) > threeDaysMs;
  }
  return false;
}

/// Lockout duration in seconds for PIN failure schedule (D21):
/// 5 wrong PINs -> 30 s, doubling up to 900 s (15 minutes).
int pinLockoutSchedule(int failedAttempts) {
  if (failedAttempts < 5) return 0;
  final shift = math.min(failedAttempts - 5, 5);
  return math.min(900, 30 * (1 << shift));
}

/// Cross-batch state for streaming `checkLedgerBatch` over 500-record batches (D90).
class LedgerCheckContext {
  LedgerCheckContext({
    required this.borrowerIds,
    required this.lenderIds,
    required this.recordTypeById,
    required this.itemRecordIdByItemId,
  });

  final Set<String> borrowerIds;
  final Set<String> lenderIds;
  final Map<String, RecordType> recordTypeById;
  final Map<String, String> itemRecordIdByItemId;
  final Set<String> seenTransactionIds = <String>{};
  final Set<String> seenPaymentIds = <String>{};
  final Set<String> seenAdvanceIds = <String>{};
  final Map<String, String> activePledgedSourceOwner = <String, String>{};
}

/// Checks party display IDs for invalid patterns or duplicates (D90).
List<DataCheckIssue> checkPartyDisplayIds({
  required Iterable<Borrower> borrowers,
  required Iterable<Lender> lenders,
}) {
  final issues = <DataCheckIssue>[];
  final seenBorrowers = <String>{};
  for (final b in borrowers) {
    if (!isValidDisplayId(b.displayId, IdKind.borrower)) {
      issues.add(
        DataCheckIssue(
          kind: DataCheckIssueKind.invalidOrDuplicateId,
          transactionId: b.displayId,
          detail: 'Invalid borrower displayId "${b.displayId}"',
        ),
      );
    } else if (!seenBorrowers.add(b.displayId)) {
      issues.add(
        DataCheckIssue(
          kind: DataCheckIssueKind.invalidOrDuplicateId,
          transactionId: b.displayId,
          detail: 'Duplicate borrower displayId "${b.displayId}"',
        ),
      );
    }
  }

  final seenLenders = <String>{};
  for (final l in lenders) {
    if (!isValidDisplayId(l.displayId, IdKind.lender)) {
      issues.add(
        DataCheckIssue(
          kind: DataCheckIssueKind.invalidOrDuplicateId,
          transactionId: l.displayId,
          detail: 'Invalid lender displayId "${l.displayId}"',
        ),
      );
    } else if (!seenLenders.add(l.displayId)) {
      issues.add(
        DataCheckIssue(
          kind: DataCheckIssueKind.invalidOrDuplicateId,
          transactionId: l.displayId,
          detail: 'Duplicate lender displayId "${l.displayId}"',
        ),
      );
    }
  }
  return issues;
}

/// Checks one batch of records against all pure D90 engine invariants.
List<DataCheckIssue> checkLedgerBatch({
  required Iterable<LedgerRecord> records,
  required LedgerCheckContext ctx,
  required DateOnly today,
}) {
  final issues = <DataCheckIssue>[];

  for (final rec in records) {
    // 1. Transaction ID pattern & uniqueness
    if (!isValidDisplayId(rec.transactionId, IdKind.transaction)) {
      issues.add(
        DataCheckIssue(
          kind: DataCheckIssueKind.invalidOrDuplicateId,
          recordId: rec.id,
          transactionId: rec.transactionId,
          detail: 'Invalid transactionId "${rec.transactionId}"',
        ),
      );
    } else if (!ctx.seenTransactionIds.add(rec.transactionId)) {
      issues.add(
        DataCheckIssue(
          kind: DataCheckIssueKind.invalidOrDuplicateId,
          recordId: rec.id,
          transactionId: rec.transactionId,
          detail: 'Duplicate transactionId "${rec.transactionId}"',
        ),
      );
    }

    // 2. txnSeq matches parsed transactionId (D88, D90)
    final expectedSeq = parseNumericSequenceFromId(rec.transactionId);
    if (rec.txnSeq != expectedSeq) {
      issues.add(
        DataCheckIssue(
          kind: DataCheckIssueKind.txnSeqMismatch,
          recordId: rec.id,
          transactionId: rec.transactionId,
          detail:
              'txnSeq ${rec.txnSeq} differs from parsed sequence $expectedSeq',
        ),
      );
    }

    // 3. Party invariant
    if (rec.type.isBorrower) {
      if (rec.borrowerId == null ||
          rec.borrowerId!.isEmpty ||
          rec.lenderId != null ||
          !ctx.borrowerIds.contains(rec.borrowerId)) {
        issues.add(
          DataCheckIssue(
            kind: DataCheckIssueKind.partyInvariantBroken,
            recordId: rec.id,
            transactionId: rec.transactionId,
            detail: 'Borrower record has invalid party assignment',
          ),
        );
      }
    } else {
      if (rec.lenderId == null ||
          rec.lenderId!.isEmpty ||
          rec.borrowerId != null ||
          !ctx.lenderIds.contains(rec.lenderId)) {
        issues.add(
          DataCheckIssue(
            kind: DataCheckIssueKind.partyInvariantBroken,
            recordId: rec.id,
            transactionId: rec.transactionId,
            detail: 'Lender record has invalid party assignment',
          ),
        );
      }
    }

    // 4. Custody link rules (D79, D90)
    if (rec.type.isBorrower &&
        rec.linkedRecordId != null &&
        rec.linkedRecordId!.isNotEmpty) {
      issues.add(
        DataCheckIssue(
          kind: DataCheckIssueKind.custodyLinkBroken,
          recordId: rec.id,
          transactionId: rec.transactionId,
          detail: 'Borrower record cannot carry linkedRecordId',
        ),
      );
    }
    if (rec.type.isLender &&
        rec.linkedRecordId != null &&
        rec.linkedRecordId!.isNotEmpty) {
      final linkedType = ctx.recordTypeById[rec.linkedRecordId!];
      if (linkedType != RecordType.borrower) {
        issues.add(
          DataCheckIssue(
            kind: DataCheckIssueKind.custodyLinkBroken,
            recordId: rec.id,
            transactionId: rec.transactionId,
            detail:
                'Lender record linkedRecordId does not point to a Borrower record',
          ),
        );
      }
    }

    for (final item in rec.items) {
      final srcId = item.sourceItemId;
      if (srcId == null || srcId.isEmpty) continue;

      if (rec.type.isBorrower) {
        issues.add(
          DataCheckIssue(
            kind: DataCheckIssueKind.custodyLinkBroken,
            recordId: rec.id,
            transactionId: rec.transactionId,
            detail: 'Borrower-record item cannot carry sourceItemId',
          ),
        );
        continue;
      }

      final srcOwnerRecId = ctx.itemRecordIdByItemId[srcId];
      if (srcOwnerRecId == null ||
          rec.linkedRecordId == null ||
          srcOwnerRecId != rec.linkedRecordId) {
        issues.add(
          DataCheckIssue(
            kind: DataCheckIssueKind.custodyLinkBroken,
            recordId: rec.id,
            transactionId: rec.transactionId,
            detail:
                'Item sourceItemId points outside the linked Borrower record',
          ),
        );
      }

      if (rec.status.isActive) {
        final existingHolder = ctx.activePledgedSourceOwner[srcId];
        if (existingHolder != null && existingHolder != rec.id) {
          issues.add(
            DataCheckIssue(
              kind: DataCheckIssueKind.custodyLinkBroken,
              recordId: rec.id,
              transactionId: rec.transactionId,
              detail:
                  'Source item $srcId is pledged by multiple active Lender records',
            ),
          );
        } else {
          ctx.activePledgedSourceOwner[srcId] = rec.id;
        }
      }
    }

    // 5. Financial invariant: outstandingInterest + outstandingPrincipal == totalDue
    final fin = calculateRecordFinancials(rec, today);
    if ((fin.outstandingInterest + fin.outstandingPrincipal) != fin.totalDue) {
      issues.add(
        DataCheckIssue(
          kind: DataCheckIssueKind.outstandingSplitMismatch,
          recordId: rec.id,
          transactionId: rec.transactionId,
          detail:
              'outstandingInterest + outstandingPrincipal differs from totalDue',
        ),
      );
    }

    // 6. Payment ID patterns, duplicate IDs, split sum, sign rule (D52), running net paid
    final sortedPayments = List<Payment>.from(rec.payments)
      ..sort((a, b) {
        final dateCmp = a.date.compareTo(b.date);
        if (dateCmp != 0) return dateCmp;
        return parseNumericSequenceFromId(a.paymentId)
            .compareTo(parseNumericSequenceFromId(b.paymentId));
      });

    var runningNet = Money.zero;
    var reportedNegativeNet = false;

    for (final p in sortedPayments) {
      if (!isValidDisplayId(p.paymentId, IdKind.payment)) {
        issues.add(
          DataCheckIssue(
            kind: DataCheckIssueKind.invalidOrDuplicateId,
            recordId: rec.id,
            transactionId: rec.transactionId,
            onDate: p.date,
            detail: 'Invalid paymentId "${p.paymentId}"',
          ),
        );
      } else if (!ctx.seenPaymentIds.add(p.paymentId)) {
        issues.add(
          DataCheckIssue(
            kind: DataCheckIssueKind.invalidOrDuplicateId,
            recordId: rec.id,
            transactionId: rec.transactionId,
            onDate: p.date,
            detail: 'Duplicate paymentId "${p.paymentId}"',
          ),
        );
      }

      if ((p.interestPaid + p.principalPaid) != p.amount) {
        issues.add(
          DataCheckIssue(
            kind: DataCheckIssueKind.paymentSplitSumMismatch,
            recordId: rec.id,
            transactionId: rec.transactionId,
            onDate: p.date,
            detail: 'Payment ${p.paymentId} split does not sum to amount',
          ),
        );
      }

      final signValid = p.amount.isNegative
          ? (p.interestPaid.isZero && p.principalPaid == p.amount)
          : (!p.interestPaid.isNegative && !p.principalPaid.isNegative);
      if (!signValid) {
        issues.add(
          DataCheckIssue(
            kind: DataCheckIssueKind.paymentSplitSignInvalid,
            recordId: rec.id,
            transactionId: rec.transactionId,
            onDate: p.date,
            detail: 'Payment ${p.paymentId} breaks D52 split sign rule',
          ),
        );
      }

      runningNet += p.amount;
      if (runningNet.isNegative && !reportedNegativeNet) {
        reportedNegativeNet = true;
        issues.add(
          DataCheckIssue(
            kind: DataCheckIssueKind.negativeRunningNetPaid,
            recordId: rec.id,
            transactionId: rec.transactionId,
            onDate: p.date,
            detail:
                'Running net amount paid dips below zero on ${p.date.toIsoDateString()}',
          ),
        );
      }
    }

    // 7. Active record stored splits match reallocatePayments()
    if (rec.status.isActive && rec.payments.isNotEmpty) {
      final expected = reallocatePayments(rec);
      final expectedById = {for (final p in expected) p.id: p};
      for (final p in rec.payments) {
        final exp = expectedById[p.id];
        if (exp == null ||
            p.interestPaid != exp.interestPaid ||
            p.principalPaid != exp.principalPaid) {
          issues.add(
            DataCheckIssue(
              kind: DataCheckIssueKind.activeSplitDrift,
              recordId: rec.id,
              transactionId: rec.transactionId,
              onDate: p.date,
              detail:
                  'Active payment ${p.paymentId} split differs from reallocatePayments()',
            ),
          );
          break;
        }
      }
    }

    // 8. Advance invariants: ID pattern, duplicate, amount/principal cap, date range (D90, D92)
    var cumulativePrincipalPaise = rec.principalAmount.paise;
    for (final adv in rec.advances) {
      if (!isValidDisplayId(adv.advanceId, IdKind.advance)) {
        issues.add(
          DataCheckIssue(
            kind: DataCheckIssueKind.invalidOrDuplicateId,
            recordId: rec.id,
            transactionId: rec.transactionId,
            onDate: adv.date,
            detail: 'Invalid advanceId "${adv.advanceId}"',
          ),
        );
      } else if (!ctx.seenAdvanceIds.add(adv.advanceId)) {
        issues.add(
          DataCheckIssue(
            kind: DataCheckIssueKind.invalidOrDuplicateId,
            recordId: rec.id,
            transactionId: rec.transactionId,
            onDate: adv.date,
            detail: 'Duplicate advanceId "${adv.advanceId}"',
          ),
        );
      }

      if (adv.amount <= Money.zero ||
          adv.amount.paise > LedgerCaps.maxAdvancePaise) {
        issues.add(
          DataCheckIssue(
            kind: DataCheckIssueKind.advanceInvalid,
            recordId: rec.id,
            transactionId: rec.transactionId,
            onDate: adv.date,
            detail: 'Advance ${adv.advanceId} amount is out of range',
          ),
        );
      }

      final outsideDates = adv.date < rec.startDate ||
          (rec.endDate != null && adv.date > rec.endDate!) ||
          (rec.status.isSettled &&
              rec.settledDate != null &&
              adv.date > rec.settledDate!);
      if (outsideDates) {
        issues.add(
          DataCheckIssue(
            kind: DataCheckIssueKind.advanceInvalid,
            recordId: rec.id,
            transactionId: rec.transactionId,
            onDate: adv.date,
            detail: 'Advance ${adv.advanceId} date is outside record dates',
          ),
        );
      }

      cumulativePrincipalPaise =
          safeAdd(cumulativePrincipalPaise, adv.amount.paise);
    }

    if (cumulativePrincipalPaise > LedgerCaps.maxPrincipalPaise) {
      issues.add(
        DataCheckIssue(
          kind: DataCheckIssueKind.advanceInvalid,
          recordId: rec.id,
          transactionId: rec.transactionId,
          detail: 'Total principal with advances exceeds ₹100 crore cap',
        ),
      );
    }
  }

  return issues;
}

/// Pure engine data check over a complete ledger snapshot (D90).
/// Read-only; returns every issue without mutating data.
List<DataCheckIssue> checkLedger({
  required List<LedgerRecord> records,
  required List<Borrower> borrowers,
  required List<Lender> lenders,
  required DateOnly today,
}) {
  final ctx = LedgerCheckContext(
    borrowerIds: {for (final b in borrowers) b.id},
    lenderIds: {for (final l in lenders) l.id},
    recordTypeById: {for (final r in records) r.id: r.type},
    itemRecordIdByItemId: {
      for (final r in records)
        for (final i in r.items) i.id: r.id,
    },
  );
  return [
    ...checkPartyDisplayIds(borrowers: borrowers, lenders: lenders),
    ...checkLedgerBatch(records: records, ctx: ctx, today: today),
  ];
}
