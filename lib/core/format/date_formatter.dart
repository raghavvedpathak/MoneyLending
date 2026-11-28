import '../domain/date_only.dart';

/// Hand-built date formatting functions.
///
/// Requirement: Date format "20 September 2026" everywhere (hand-built formatDate/formatMonthYear).
abstract final class LedgerDateFormatter {
  static const List<String> _monthNames = <String>[
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  /// Formats [date] as "20 September 2026".
  static String formatDate(DateTime date) {
    final day = date.day;
    final month = _monthNames[date.month - 1];
    final year = date.year;
    return '$day $month $year';
  }

  /// Formats [dateOnly] as "20 September 2026".
  static String formatDateOnly(DateOnly dateOnly) {
    final day = dateOnly.day;
    final month = _monthNames[dateOnly.month - 1];
    final year = dateOnly.year;
    return '$day $month $year';
  }

  /// Formats [date] as "September 2026".
  static String formatMonthYear(DateTime date) {
    final month = _monthNames[date.month - 1];
    final year = date.year;
    return '$month $year';
  }

  /// Formats [dateOnly] as "September 2026".
  static String formatMonthYearOnly(DateOnly dateOnly) {
    final month = _monthNames[dateOnly.month - 1];
    final year = dateOnly.year;
    return '$month $year';
  }
}

/// Convenience top-level function for [LedgerDateFormatter.formatDate].
/// Supports [DateTime], [DateOnly], or ISO String ("2026-09-20").
String formatDate(dynamic date) {
  if (date is DateOnly) {
    return LedgerDateFormatter.formatDateOnly(date);
  } else if (date is DateTime) {
    return LedgerDateFormatter.formatDate(date);
  } else if (date is String) {
    return LedgerDateFormatter.formatDateOnly(DateOnly.parse(date));
  }
  throw ArgumentError('Expected DateTime, DateOnly, or String, got: $date');
}

/// Convenience top-level function for [LedgerDateFormatter.formatDateOnly].
String formatDateOnly(DateOnly date) => LedgerDateFormatter.formatDateOnly(date);

/// Convenience top-level function for [LedgerDateFormatter.formatMonthYear].
String formatMonthYear(DateTime date) => LedgerDateFormatter.formatMonthYear(date);

/// Convenience top-level function for [LedgerDateFormatter.formatMonthYearOnly].
String formatMonthYearOnly(DateOnly date) => LedgerDateFormatter.formatMonthYearOnly(date);
