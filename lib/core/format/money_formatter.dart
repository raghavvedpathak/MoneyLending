import '../domain/caps.dart';
import '../engine/ledger_engine.dart';

/// Hand-built Indian number grouping and Money formatter.
///
/// Requirement: Money ₹2,45,000.00 (Indian grouping, hand-built).
abstract final class LedgerMoneyFormatter {
  /// Formats [Money] into Indian currency grouping, e.g. "₹2,45,000.00".
  static String format(Money money) {
    return formatPaise(money.paise);
  }

  /// Formats raw integer [paise] into Indian currency grouping, e.g. "₹2,45,000.00".
  /// Handles zero as "₹0.00" (never "-₹0.00").
  static String formatPaise(int paise) {
    if (paise == 0) return '₹0.00';

    final isNegative = paise < 0;
    final absPaise = paise.abs();
    final rupees = absPaise ~/ 100;
    final paisePart = (absPaise % 100).toString().padLeft(2, '0');

    final rupeesStr = rupees.toString();
    String formattedRupees;

    if (rupeesStr.length <= 3) {
      formattedRupees = rupeesStr;
    } else {
      // Last 3 digits grouped together, remaining digits grouped in pairs of 2
      final lastThree = rupeesStr.substring(rupeesStr.length - 3);
      final remaining = rupeesStr.substring(0, rupeesStr.length - 3);

      final buffer = StringBuffer();
      for (int i = 0; i < remaining.length; i++) {
        if (i > 0 && (remaining.length - i) % 2 == 0) {
          buffer.write(',');
        }
        buffer.write(remaining[i]);
      }
      buffer.write(',');
      buffer.write(lastThree);
      formattedRupees = buffer.toString();
    }

    final sign = isNegative ? '-' : '';
    return '$sign₹$formattedRupees.$paisePart';
  }

  /// Parses user UI text input into [Money] (§1.5).
  ///
  /// Rules:
  /// - parseMoney("154.325") == null (rejects > 2 decimal places)
  /// - parseMoney("-5") == null (rejects negative numbers in UI input)
  /// - parseMoney("154.32") == Money(15432)
  static Money? parse(String input) {
    String s = input.trim();
    if (s.isEmpty) return null;
    if (s.startsWith('₹')) {
      s = s.substring(1).trim();
    }
    s = s.replaceAll(',', '');

    // Reject negative values in UI entry
    if (s.startsWith('-')) return null;

    // Validate regex: non-negative integer or up to 2 decimal places
    final regex = RegExp(r'^\d+(\.\d{1,2})?$');
    if (!regex.hasMatch(s)) return null;

    final dotIdx = s.indexOf('.');
    final int rupees;
    final int paise;
    if (dotIdx == -1) {
      rupees = int.tryParse(s) ?? -1;
      paise = 0;
    } else {
      rupees = int.tryParse(s.substring(0, dotIdx)) ?? -1;
      final frac = s.substring(dotIdx + 1).padRight(2, '0');
      paise = int.tryParse(frac) ?? -1;
    }

    if (rupees < 0 || paise < 0) return null;

    try {
      final totalPaise = safeAdd(safeMultiply(rupees, 100), paise);
      if (totalPaise > LedgerCaps.maxPrincipalPaise) return null;
      return Money(totalPaise);
    } catch (_) {
      return null;
    }
  }
}

/// §1.5 formatCurrency: Formats [Money] to Indian currency string, e.g. "₹154.32".
String formatCurrency(Money money) => LedgerMoneyFormatter.format(money);

/// Convenience alias for [formatCurrency].
String formatMoney(Money money) => LedgerMoneyFormatter.format(money);

/// Formats integer [paise] directly.
String formatPaise(int paise) => LedgerMoneyFormatter.formatPaise(paise);

/// §1.5 parseMoney: Parses input string into [Money], returning null on invalid/negative/extra decimals.
Money? parseMoney(String input) => LedgerMoneyFormatter.parse(input);
