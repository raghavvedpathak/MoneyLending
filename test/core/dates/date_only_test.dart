import 'package:flutter_test/flutter_test.dart';
import 'package:money_lending/core/domain/date_only.dart';
import 'package:money_lending/core/format/date_formatter.dart';

void main() {
  group('§1.3 DateOnly model and converters', () {
    test('Constructs from y, m, d and converts to local midnight', () {
      const date = DateOnly(2026, 9, 20);
      expect(date.year, 2026);
      expect(date.month, 9);
      expect(date.day, 20);

      final midnight = date.toLocalMidnight();
      expect(midnight.year, 2026);
      expect(midnight.month, 9);
      expect(midnight.day, 20);
      expect(midnight.hour, 0);
      expect(midnight.minute, 0);
      expect(midnight.second, 0);
    });

    test('SQLite converter: stores and reads as TEXT yyyy-MM-dd', () {
      const date = DateOnly(2026, 9, 20);
      final sql = DateOnlyConverter.toSql(date);
      expect(sql, '2026-09-20');

      final fromSql = DateOnlyConverter.fromSql(sql);
      expect(fromSql, date);
    });

    test('Backup export: writes yyyy-MM-ddT00:00:00 (no zone)', () {
      const date = DateOnly(2026, 9, 20);
      expect(date.toBackupString(), '2026-09-20T00:00:00');
    });

    test('Backup import: reads first 10 characters', () {
      const backupString = '2026-09-20T00:00:00';
      final imported = DateOnly.fromBackupString(backupString);
      expect(imported, const DateOnly(2026, 9, 20));

      // Also accepts plain 10-char date string
      final plain = DateOnly.fromBackupString('2026-09-20');
      expect(plain, const DateOnly(2026, 9, 20));
    });

    test('Date comparisons and day difference', () {
      const d1 = DateOnly(2026, 9, 20);
      const d2 = DateOnly(2026, 9, 25);
      const d3 = DateOnly(2026, 9, 20);

      expect(d1 < d2, isTrue);
      expect(d2 > d1, isTrue);
      expect(d1 == d3, isTrue);
      expect(d2.differenceInDays(d1), 5);
      expect(d1.addDays(5), d2);
    });

    test('Formatting DateOnly with hand-built formatters', () {
      const date = DateOnly(2026, 9, 20);
      expect(formatDateOnly(date), '20 September 2026');
      expect(formatMonthYearOnly(date), 'September 2026');
    });
  });
}
