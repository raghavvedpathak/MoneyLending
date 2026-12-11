import '../domain/date_only.dart';

/// Hand-built date formatting functions (§1.1, §1.5).
/// Output is always "20 September 2026" / "September 2026", independent of locale.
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

  static String formatDate(DateTime date) =>
      '${date.day} ${_monthNames[date.month - 1]} ${date.year}';

  static String formatDateOnly(DateOnly dateOnly) =>
      '${dateOnly.day} ${_monthNames[dateOnly.month - 1]} ${dateOnly.year}';

  static String formatMonthYear(DateTime date) =>
      '${_monthNames[date.month - 1]} ${date.year}';

  static String formatMonthYearOnly(DateOnly dateOnly) =>
      '${_monthNames[dateOnly.month - 1]} ${dateOnly.year}';
}

/// Formats a [DateOnly], [DateTime], or ISO `yyyy-MM-dd` [String] as "20 September 2026".
String formatDate(Object date) {
  if (date is DateOnly) return LedgerDateFormatter.formatDateOnly(date);
  if (date is DateTime) return LedgerDateFormatter.formatDate(date);
  if (date is String) {
    return LedgerDateFormatter.formatDateOnly(DateOnly.parse(date));
  }
  throw ArgumentError('Expected DateTime, DateOnly, or String, got: $date');
}

String formatDateOnly(DateOnly date) =>
    LedgerDateFormatter.formatDateOnly(date);

/// Formats a [DateOnly], [DateTime], or ISO [String] as "September 2026".
String formatMonthYear(Object date) {
  if (date is DateOnly) return LedgerDateFormatter.formatMonthYearOnly(date);
  if (date is DateTime) return LedgerDateFormatter.formatMonthYear(date);
  if (date is String) {
    return LedgerDateFormatter.formatMonthYearOnly(DateOnly.parse(date));
  }
  throw ArgumentError('Expected DateTime, DateOnly, or String, got: $date');
}

String formatMonthYearOnly(DateOnly date) =>
    LedgerDateFormatter.formatMonthYearOnly(date);
