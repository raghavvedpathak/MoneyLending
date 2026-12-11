library;

import '../domain/caps.dart';
import '../domain/money.dart';

const int _kMaxInt64 = 9223372036854775807;

/// Pure-integer decimal input validation & parsing status (§1.1, Step 6).
/// Contains NO floating-point math (`double` is forbidden here).
enum DecimalParseStatus {
  ok,
  empty,
  invalid,
  tooManyDecimals,
  notPositive,
  exceedsMax,
}

int? _tryScaleAndAdd(int whole, int scale, int frac) {
  if (whole < 0 || frac < 0 || scale <= 0) return null;
  if (whole > (_kMaxInt64 - frac) ~/ scale) return null;
  return whole * scale + frac;
}

({int? scaledValue, DecimalParseStatus status}) _parseScaledDecimalString(
  String raw, {
  required int maxDecimals,
}) {
  var s = raw.trim();
  if (s.isEmpty) {
    return (scaledValue: null, status: DecimalParseStatus.empty);
  }
  s = s.replaceAll(',', '').replaceFirst('₹', '').trim();
  if (s.isEmpty) {
    return (scaledValue: null, status: DecimalParseStatus.empty);
  }
  if (s.startsWith('-')) {
    return (scaledValue: null, status: DecimalParseStatus.notPositive);
  }

  var scale = 1;
  for (var i = 0; i < maxDecimals; i++) {
    scale *= 10;
  }

  final dotIdx = s.indexOf('.');
  if (dotIdx == -1) {
    if (!RegExp(r'^\d+$').hasMatch(s)) {
      return (scaledValue: null, status: DecimalParseStatus.invalid);
    }
    final whole = int.tryParse(s);
    if (whole == null) {
      return (scaledValue: null, status: DecimalParseStatus.exceedsMax);
    }
    final scaled = _tryScaleAndAdd(whole, scale, 0);
    if (scaled == null) {
      return (scaledValue: null, status: DecimalParseStatus.exceedsMax);
    }
    return (scaledValue: scaled, status: DecimalParseStatus.ok);
  }

  if (s.indexOf('.', dotIdx + 1) != -1) {
    return (scaledValue: null, status: DecimalParseStatus.invalid);
  }
  final wholePart = dotIdx == 0 ? '0' : s.substring(0, dotIdx);
  final fracPart = s.substring(dotIdx + 1);
  if (!RegExp(r'^\d+$').hasMatch(wholePart) ||
      !RegExp(r'^\d*$').hasMatch(fracPart)) {
    return (scaledValue: null, status: DecimalParseStatus.invalid);
  }
  if (fracPart.length > maxDecimals) {
    return (scaledValue: null, status: DecimalParseStatus.tooManyDecimals);
  }

  final whole = int.tryParse(wholePart);
  final paddedFrac = fracPart.padRight(maxDecimals, '0');
  final frac = paddedFrac.isEmpty ? 0 : int.tryParse(paddedFrac);
  if (whole == null || frac == null) {
    return (scaledValue: null, status: DecimalParseStatus.exceedsMax);
  }

  final scaled = _tryScaleAndAdd(whole, scale, frac);
  if (scaled == null) {
    return (scaledValue: null, status: DecimalParseStatus.exceedsMax);
  }
  return (scaledValue: scaled, status: DecimalParseStatus.ok);
}

/// Parses grams input (up to 3 decimals, > 0, <= 10,000 g) into milligrams.
({int? mg, DecimalParseStatus status}) parseWeightMgInput(String raw) {
  final res = _parseScaledDecimalString(raw, maxDecimals: 3);
  if (res.status != DecimalParseStatus.ok) {
    return (mg: null, status: res.status);
  }
  final mg = res.scaledValue!;
  if (mg <= 0) return (mg: null, status: DecimalParseStatus.notPositive);
  if (mg > LedgerCaps.maxItemWeightMg) {
    return (mg: null, status: DecimalParseStatus.exceedsMax);
  }
  return (mg: mg, status: DecimalParseStatus.ok);
}

/// Parses percentage input (up to 2 decimals, 0..maxBp or > 0..maxBp) into basis points.
({int? bp, DecimalParseStatus status}) parseBasisPointsInput(
  String raw, {
  required bool allowZero,
  int maxBp = 10000,
}) {
  final res = _parseScaledDecimalString(raw, maxDecimals: 2);
  if (res.status != DecimalParseStatus.ok) {
    return (bp: null, status: res.status);
  }
  final bp = res.scaledValue!;
  if (!allowZero && bp <= 0) {
    return (bp: null, status: DecimalParseStatus.notPositive);
  }
  if (allowZero && bp < 0) {
    return (bp: null, status: DecimalParseStatus.notPositive);
  }
  if (bp > maxBp) return (bp: null, status: DecimalParseStatus.exceedsMax);
  return (bp: bp, status: DecimalParseStatus.ok);
}

/// Parses money input (up to 2 decimals) distinguishing >2 decimals and cap exceedance.
({Money? money, DecimalParseStatus status}) parseMoneyInputWithStatus(
  String raw, {
  required int maxPaise,
  bool allowZero = false,
}) {
  final res = _parseScaledDecimalString(raw, maxDecimals: 2);
  if (res.status != DecimalParseStatus.ok) {
    return (money: null, status: res.status);
  }
  final paise = res.scaledValue!;
  if (!allowZero && paise <= 0) {
    return (money: null, status: DecimalParseStatus.notPositive);
  }
  if (paise > maxPaise) {
    return (money: null, status: DecimalParseStatus.exceedsMax);
  }
  return (money: Money(paise), status: DecimalParseStatus.ok);
}

/// Formats weight in integer milligrams (mg) to grams string, trailing zeros trimmed (§1.5).
String formatWeight(int weightMg) {
  final isNegative = weightMg < 0;
  final absMg = weightMg.abs();
  final grams = absMg ~/ 1000;
  final rem = absMg % 1000;

  final signStr = isNegative ? '-' : '';
  if (rem == 0) return '$signStr$grams';

  final remStr =
      rem.toString().padLeft(3, '0').replaceFirst(RegExp(r'0+$'), '');
  return '$signStr$grams.$remStr';
}

/// Formats interest rate or percentage in integer basis points (bp), trailing zeros trimmed (§1.5).
String formatRate(int rateBp) {
  final isNegative = rateBp < 0;
  final absBp = rateBp.abs();
  final percent = absBp ~/ 100;
  final rem = absBp % 100;

  final signStr = isNegative ? '-' : '';
  if (rem == 0) return '$signStr$percent';

  final remStr =
      rem.toString().padLeft(2, '0').replaceFirst(RegExp(r'0+$'), '');
  return '$signStr$percent.$remStr';
}
