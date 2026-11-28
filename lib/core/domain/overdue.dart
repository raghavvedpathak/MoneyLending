import 'ledger_record.dart';

/// Reason for marking a record as overdue.
enum OverdueReason {
  noActivity,
  collateralBreachedNow,
  collateralProjected2Months;
}

/// Overdue record domain model.
class OverdueRecord {
  final LedgerRecord record;
  final OverdueReason reason;
  final int daysWithoutActivity;

  const OverdueRecord({
    required this.record,
    required this.reason,
    this.daysWithoutActivity = 0,
  });
}
