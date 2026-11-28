import '../engine/ledger_engine.dart';

/// State set by the notifier (never the repository) when deleting a record
/// requires user confirmation for existing payments or linked Lender records
/// (R66-1, §Step 7).
class DeleteConfirmationState {
  final String recordId;
  final int linkedCount;
  final int paymentCount;
  final String displayId;
  final Money? writeOffAmount;

  const DeleteConfirmationState({
    required this.recordId,
    required this.linkedCount,
    required this.paymentCount,
    this.displayId = '',
    this.writeOffAmount,
  });

  bool get hasPayments => paymentCount > 0;
}
