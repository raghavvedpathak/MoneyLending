/// Integer-paise monetary value type (§1.1, D56).
///
/// Holds ONLY its integer value, equality, and ordering.
/// All arithmetic operators (`+`, `-`, `*`, `sum`, `mulDivRound`, wire converters)
/// live exclusively in `lib/core/engine/ledger_engine.dart` so files that cannot
/// import the engine cannot perform financial calculations.
extension type const Money(int paise) {
  static const Money zero = Money(0);

  bool get isZero => paise == 0;
  bool get isPositive => paise > 0;
  bool get isNegative => paise < 0;

  int compareTo(Money other) => paise.compareTo(other.paise);

  bool operator <(Money other) => paise < other.paise;
  bool operator <=(Money other) => paise <= other.paise;
  bool operator >(Money other) => paise > other.paise;
  bool operator >=(Money other) => paise >= other.paise;
}
