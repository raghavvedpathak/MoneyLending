import 'money.dart';

/// State set by the notifier (never the repository) when deleting a record
/// requires user confirmation for existing payments, advances, or linked Lender
/// records (Step 4, Step 7, D92).
class DeleteConfirmationState {
  final String recordId;
  final int linkedCount;
  final int paymentCount;
  final int advanceCount;
  final String displayId;
  final Money? writeOffAmount;

  const DeleteConfirmationState({
    required this.recordId,
    required this.linkedCount,
    required this.paymentCount,
    this.advanceCount = 0,
    this.displayId = '',
    this.writeOffAmount,
  });

  bool get hasPayments => paymentCount > 0;
  bool get hasAdvances => advanceCount > 0;
}
