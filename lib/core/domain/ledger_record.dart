import 'advance.dart';
import 'date_only.dart';
import 'enums.dart';
import 'ledger_item.dart';
import 'money.dart';
import 'payment.dart';
import 'record_type.dart';

/// §3 Full Ledger Record domain model (items + payments always loaded; no summary records).
/// Carries createdAt and updatedAt (D44).
class LedgerRecord {
  final String id;
  final String transactionId;
  final int txnSeq; // D88: numeric sequence parsed from transactionId
  final RecordType type;
  final String? borrowerId;
  final String? lenderId;
  final DateOnly startDate;
  final Money principalAmount;
  final int interestRate; // in basis points (hundredths of a percent, 2 decimals)
  final DateOnly? endDate;
  final RecordStatus status;
  final DateOnly? settledDate;
  final Money? calculatedInterest;
  final String? linkedRecordId;
  final int createdAt; // UTC epoch ms
  final int updatedAt; // UTC epoch ms

  final List<LedgerItem> items;
  final List<Payment> payments;
  final List<Advance> advances;

  const LedgerRecord({
    required this.id,
    required this.transactionId,
    this.txnSeq = 0,
    required this.type,
    this.borrowerId,
    this.lenderId,
    required this.startDate,
    required this.principalAmount,
    required this.interestRate,
    this.endDate,
    required this.status,
    this.settledDate,
    this.calculatedInterest,
    this.linkedRecordId,
    required this.createdAt,
    required this.updatedAt,
    this.items = const [],
    this.payments = const [],
    this.advances = const [],
  });

  LedgerRecord copyWith({
    String? id,
    String? transactionId,
    int? txnSeq,
    RecordType? type,
    String? borrowerId,
    String? lenderId,
    DateOnly? startDate,
    Money? principalAmount,
    int? interestRate,
    DateOnly? endDate,
    bool clearEndDate = false,
    RecordStatus? status,
    DateOnly? settledDate,
    bool clearSettledDate = false,
    Money? calculatedInterest,
    bool clearCalculatedInterest = false,
    String? linkedRecordId,
    bool clearLinkedRecordId = false,
    int? createdAt,
    int? updatedAt,
    List<LedgerItem>? items,
    List<Payment>? payments,
    List<Advance>? advances,
  }) {
    return LedgerRecord(
      id: id ?? this.id,
      transactionId: transactionId ?? this.transactionId,
      txnSeq: txnSeq ?? this.txnSeq,
      type: type ?? this.type,
      borrowerId: borrowerId ?? this.borrowerId,
      lenderId: lenderId ?? this.lenderId,
      startDate: startDate ?? this.startDate,
      principalAmount: principalAmount ?? this.principalAmount,
      interestRate: interestRate ?? this.interestRate,
      endDate: clearEndDate ? null : (endDate ?? this.endDate),
      status: status ?? this.status,
      settledDate: clearSettledDate ? null : (settledDate ?? this.settledDate),
      calculatedInterest: clearCalculatedInterest
          ? null
          : (calculatedInterest ?? this.calculatedInterest),
      linkedRecordId:
          clearLinkedRecordId ? null : (linkedRecordId ?? this.linkedRecordId),
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      items: items ?? this.items,
      payments: payments ?? this.payments,
      advances: advances ?? this.advances,
    );
  }
}
