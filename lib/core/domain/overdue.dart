import 'ledger_record.dart';

/// Reason for marking a record as overdue (Step 3, D51).
enum OverdueReason {
  noActivity,
  collateralBreachedNow,
  collateralProjected2Months,
}

/// Overdue record domain model (Step 8, Step 11A).
/// Holds all active reasons on one row (ordered by severity) so the Overdue tab
/// renders one badge per reason and notifications record all reasons.
class OverdueRecord {
  OverdueRecord({
    required this.record,
    List<OverdueReason>? reasons,
    OverdueReason? reason,
    this.daysWithoutActivity = 0,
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

  /// Highest-severity reason (convenience accessor).
  OverdueReason get reason => reasons.first;
}
