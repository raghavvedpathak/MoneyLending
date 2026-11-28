import 'package:drift/drift.dart';
import '../../domain/date_only.dart';
import '../../engine/ledger_engine.dart';

/// Drift TypeConverter for [DateOnly] stored as TEXT `yyyy-MM-dd`.
class DriftDateOnlyConverter extends TypeConverter<DateOnly, String> {
  const DriftDateOnlyConverter();

  @override
  DateOnly fromSql(String fromDb) => DateOnly.parse(fromDb);

  @override
  String toSql(DateOnly value) => value.toIsoDateString();
}

/// Drift TypeConverter for [Money] stored as INTEGER paise.
class MoneyConverter extends TypeConverter<Money, int> {
  const MoneyConverter();

  @override
  Money fromSql(int fromDb) => Money(fromDb);

  @override
  int toSql(Money value) => value.paise;
}
