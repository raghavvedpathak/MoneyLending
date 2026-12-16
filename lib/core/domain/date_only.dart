/// §1.3 Date-only representation for business dates.
class DateOnly implements Comparable<DateOnly> {
  final int year;
  final int month;
  final int day;

  const DateOnly(this.year, this.month, this.day)
      : assert(month >= 1 && month <= 12, 'Month must be between 1 and 12'),
        assert(day >= 1 && day <= 31, 'Day must be between 1 and 31');

  factory DateOnly.fromDateTime(DateTime dateTime) {
    return DateOnly(dateTime.year, dateTime.month, dateTime.day);
  }

  static int _parsePositiveDigits(String text, int start, int length) {
    int value = 0;
    for (int i = 0; i < length; i++) {
      final code = text.codeUnitAt(start + i);
      if (code < 0x30 || code > 0x39) return -1;
      value = value * 10 + (code - 0x30);
    }
    return value;
  }

  static DateOnly _validated(int y, int m, int d, String raw) {
    if (m < 1 || m > 12 || d < 1 || d > 31) {
      throw FormatException('Invalid calendar date: "$raw"');
    }
    final check = DateTime.utc(y, m, d);
    if (check.year != y || check.month != m || check.day != d) {
      throw FormatException('Invalid calendar date: "$raw"');
    }
    return DateOnly(y, m, d);
  }

  factory DateOnly.parse(String text) {
    final trimmed = text.trim();
    if (trimmed.length < 10) {
      throw FormatException('Invalid date string, expected yyyy-MM-dd: "$text"');
    }
    if (trimmed.codeUnitAt(4) == 0x2D && trimmed.codeUnitAt(7) == 0x2D) {
      final y = _parsePositiveDigits(trimmed, 0, 4);
      final m = _parsePositiveDigits(trimmed, 5, 2);
      final d = _parsePositiveDigits(trimmed, 8, 2);
      if (y >= 0 && m >= 0 && d >= 0) {
        return _validated(y, m, d, text);
      }
    }
    final datePart = trimmed.substring(0, 10);
    final parts = datePart.split('-');
    if (parts.length != 3) {
      throw FormatException('Invalid date format, expected yyyy-MM-dd: "$text"');
    }

    final y = int.parse(parts[0]);
    final m = int.parse(parts[1]);
    final d = int.parse(parts[2]);
    return _validated(y, m, d, text);
  }

  String toBackupString() => '${toIsoDateString()}T00:00:00';

  factory DateOnly.fromBackupString(String text) {
    return DateOnly.parse(text);
  }

  String toIsoDateString() {
    final y = year.toString().padLeft(4, '0');
    final m = month.toString().padLeft(2, '0');
    final d = day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  DateTime toLocalMidnight() => DateTime(year, month, day);

  int differenceInDays(DateOnly other) {
    final dt1 = DateTime.utc(year, month, day);
    final dt2 = DateTime.utc(other.year, other.month, other.day);
    return dt1.difference(dt2).inDays;
  }

  DateOnly addDays(int days) {
    final next = DateTime.utc(year, month, day).add(Duration(days: days));
    return DateOnly(next.year, next.month, next.day);
  }

  bool isBefore(DateOnly other) => compareTo(other) < 0;
  bool isAfter(DateOnly other) => compareTo(other) > 0;
  bool isAtSameMomentAs(DateOnly other) => compareTo(other) == 0;

  bool operator <(DateOnly other) => compareTo(other) < 0;
  bool operator <=(DateOnly other) => compareTo(other) <= 0;
  bool operator >(DateOnly other) => compareTo(other) > 0;
  bool operator >=(DateOnly other) => compareTo(other) >= 0;

  @override
  int compareTo(DateOnly other) {
    if (year != other.year) return year.compareTo(other.year);
    if (month != other.month) return month.compareTo(other.month);
    return day.compareTo(other.day);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DateOnly &&
          runtimeType == other.runtimeType &&
          year == other.year &&
          month == other.month &&
          day == other.day;

  @override
  int get hashCode => Object.hash(year, month, day);

  @override
  String toString() => toIsoDateString();
}

abstract final class DateOnlyConverter {
  static String toSql(DateOnly date) => date.toIsoDateString();
  static DateOnly fromSql(String sqlText) => DateOnly.parse(sqlText);
}
