import '../domain/money.dart';

const int _kMaxInt64 = 9223372036854775807;

/// Hand-built Indian number grouping and Money formatter (§1.1, §1.5).
/// Pure Dart: no `intl`, no Flutter, no `ledger_engine.dart` import.
abstract final class LedgerMoneyFormatter {
  /// Formats [Money] into Indian currency grouping, e.g. "₹2,45,000.00".
  static String format(Money money) => formatPaise(money.paise);

  /// Formats [Money] as a plain decimal string for text inputs (e.g. `154.32`, `150`, `154.3`).
  static String formatForInput(Money money) {
    final p = money.paise;
    final sign = p < 0 ? '-' : '';
    final abs = p.abs();
    final rupees = abs ~/ 100;
    final rem = abs % 100;
    if (rem == 0) return '$sign$rupees';
    final remStr = rem.toString().padLeft(2, '0').replaceFirst(RegExp(r'0+$'), '');
    return '$sign$rupees.$remStr';
  }

  /// Formats raw integer [paise] into Indian currency grouping.
  /// Handles zero as "₹0.00" (never "-₹0.00").
  static String formatPaise(int paise) {
    if (paise == 0) return '₹0.00';

    final isNegative = paise < 0;
    final absPaise = paise.abs();
    final rupees = absPaise ~/ 100;
    final paisePart = (absPaise % 100).toString().padLeft(2, '0');

    final rupeesStr = rupees.toString();
    final String formattedRupees;

    if (rupeesStr.length <= 3) {
      formattedRupees = rupeesStr;
    } else {
      final lastThree = rupeesStr.substring(rupeesStr.length - 3);
      final remaining = rupeesStr.substring(0, rupeesStr.length - 3);

      final buffer = StringBuffer();
      for (var i = 0; i < remaining.length; i++) {
        if (i > 0 && (remaining.length - i) % 2 == 0) {
          buffer.write(',');
        }
        buffer.write(remaining[i]);
      }
      buffer
        ..write(',')
        ..write(lastThree);
      formattedRupees = buffer.toString();
    }

    final sign = isNegative ? '-' : '';
    return '$sign₹$formattedRupees.$paisePart';
  }

  /// Parses user UI text input into [Money] (§1.5).
  ///
  /// - `parseMoney("154.325") == null` (rejects > 2 decimal places)
  /// - `parseMoney("-5") == null` (rejects negative numbers)
  /// - `parseMoney("154.32") == Money(15432)`
  ///
  /// Does not enforce business caps (`maxPrincipalPaise`); validators check caps
  /// so callers can distinguish `tooLarge` from invalid/blank input.
  static Money? parse(String input) {
    var s = input.trim();
    if (s.isEmpty) return null;
    if (s.startsWith('₹')) {
      s = s.substring(1).trim();
    }
    s = s.replaceAll(',', '');

    if (s.startsWith('-')) return null;

    if (!RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(s)) return null;

    final dotIdx = s.indexOf('.');
    final int? rupees;
    final int? paise;
    if (dotIdx == -1) {
      rupees = int.tryParse(s);
      paise = 0;
    } else {
      rupees = int.tryParse(s.substring(0, dotIdx));
      final frac = s.substring(dotIdx + 1).padRight(2, '0');
      paise = int.tryParse(frac);
    }

    if (rupees == null || paise == null || rupees < 0 || paise < 0) {
      return null;
    }
    if (rupees > (_kMaxInt64 - paise) ~/ 100) return null;

    return Money(rupees * 100 + paise);
  }
}

/// Formats [Money] as a plain decimal string for text inputs.
String formatMoneyForInput(Money money) =>
    LedgerMoneyFormatter.formatForInput(money);

/// §1.5 `formatCurrency`: Formats [Money] to Indian currency string, e.g. "₹154.32".
String formatCurrency(Money money) => LedgerMoneyFormatter.format(money);

/// Convenience alias for [formatCurrency].
String formatMoney(Money money) => LedgerMoneyFormatter.format(money);

/// Formats integer [paise] directly.
String formatPaise(int paise) => LedgerMoneyFormatter.formatPaise(paise);

/// §1.5 `parseMoney`: Parses input string into [Money], returning null when invalid.
Money? parseMoney(String input) => LedgerMoneyFormatter.parse(input);
