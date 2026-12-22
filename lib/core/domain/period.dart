/// Display-only elapsed period in whole calendar months and remaining days (D100).
/// Never feeds interest or payment calculations.
class ElapsedPeriod {
  const ElapsedPeriod({
    required this.months,
    required this.days,
  });

  static const ElapsedPeriod zero = ElapsedPeriod(months: 0, days: 0);

  final int months;
  final int days;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ElapsedPeriod && other.months == months && other.days == days;

  @override
  int get hashCode => Object.hash(months, days);
}

/// Display-only elapsed period and charged half-months for one advance layer (D100).
class AdvancePeriodRow {
  const AdvancePeriodRow({
    required this.advanceId,
    required this.period,
    required this.halfMonths,
  });

  final String advanceId;
  final ElapsedPeriod period;
  final int halfMonths;
}

/// Display-only period summary for a record's opening layer and all advance layers (D100).
class RecordPeriod {
  const RecordPeriod({
    required this.opening,
    required this.openingHalfMonths,
    this.advances = const [],
  });

  final ElapsedPeriod opening;
  final int openingHalfMonths;
  final List<AdvancePeriodRow> advances;

  bool get hasAdvances => advances.isNotEmpty;
}
