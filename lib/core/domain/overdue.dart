import 'date_only.dart';
import 'ledger_record.dart';
import 'money.dart';

/// Reason for marking a record as overdue (Step 3, D51, D80).
enum OverdueReason {
  noActivity,
  collateralBreachedNow,
  collateralProjected2Months,
}

/// Overdue record domain model (Step 3, Step 8, Step 11A, D80).
/// Holds all active reasons on one row (ordered by severity) plus the exact
/// engine figures displayed on the Overdue tab.
class OverdueRecord {
  OverdueRecord({
    required this.record,
    List<OverdueReason>? reasons,
    OverdueReason? reason,
    this.daysWithoutActivity = 0,
    this.lastActivityDate,
    this.totalDueToday = Money.zero,
    this.collateralValueToday,
    this.totalDueIn2Months,
  }) : reasons = List.unmodifiable(
          reasons ?? (reason != null ? [reason] : const <OverdueReason>[]),
        ) {
    if (this.reasons.isEmpty) {
      throw ArgumentError('OverdueRecord requires at least one reason');
    }
  }

  final LedgerRecord record;
  final List<OverdueReason> reasons;
  final int daysWithoutActivity;
  final DateOnly? lastActivityDate;
  final Money totalDueToday;
  final Money? collateralValueToday;
  final Money? totalDueIn2Months;

  /// Highest-severity reason (convenience accessor).
  OverdueReason get reason => reasons.first;
}
