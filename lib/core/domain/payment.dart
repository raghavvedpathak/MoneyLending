import 'date_only.dart';
import '../engine/ledger_engine.dart';

/// §3 Payment domain model.
class Payment {
  final String id;
  final String recordId;
  final Money amount;
  final DateOnly date;
  final String? notes;
  final Money interestPaid;
  final Money principalPaid;
  final String paymentId;

  const Payment({
    required this.id,
    required this.recordId,
    required this.amount,
    required this.date,
    this.notes,
    required this.interestPaid,
    required this.principalPaid,
    required this.paymentId,
  });

  /// Draft payment factory for dry runs / inserts.
  factory Payment.draft({
    required String recordId,
    required Money amount,
    required DateOnly date,
    String? notes,
    required String paymentId,
  }) {
    return Payment(
      id: 'draft',
      recordId: recordId,
      amount: amount,
      date: date,
      notes: notes,
      interestPaid: Money.zero,
      principalPaid: Money.zero,
      paymentId: paymentId,
    );
  }

  /// Returns a copy of this payment with the specified interest and principal splits.
  Payment withSplit({
    required Money interestPaid,
    required Money principalPaid,
  }) {
    return Payment(
      id: id,
      recordId: recordId,
      amount: amount,
      date: date,
      notes: notes,
      interestPaid: interestPaid,
      principalPaid: principalPaid,
      paymentId: paymentId,
    );
  }

  Payment copyWith({
    String? id,
    String? recordId,
    Money? amount,
    DateOnly? date,
    String? notes,
    Money? interestPaid,
    Money? principalPaid,
    String? paymentId,
  }) {
    return Payment(
      id: id ?? this.id,
      recordId: recordId ?? this.recordId,
      amount: amount ?? this.amount,
      date: date ?? this.date,
      notes: notes ?? this.notes,
      interestPaid: interestPaid ?? this.interestPaid,
      principalPaid: principalPaid ?? this.principalPaid,
      paymentId: paymentId ?? this.paymentId,
    );
  }
}
