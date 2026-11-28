import 'date_only.dart';
import '../engine/ledger_engine.dart';
import 'enums.dart';
import 'ledger_item.dart';
import 'payment.dart';
import 'record_type.dart';

/// §3 Full Ledger Record domain model (items + payments always loaded; no summary records).
/// Carries createdAt and updatedAt (R65-4).
class LedgerRecord {
  final String id;
  final String transactionId;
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

  const LedgerRecord({
    required this.id,
    required this.transactionId,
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
  });

  LedgerRecord copyWith({
    String? id,
    String? transactionId,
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
    Money? calculatedInterest,
    String? linkedRecordId,
    bool clearLinkedRecordId = false,
    int? createdAt,
    int? updatedAt,
    List<LedgerItem>? items,
    List<Payment>? payments,
  }) {
    return LedgerRecord(
      id: id ?? this.id,
      transactionId: transactionId ?? this.transactionId,
      type: type ?? this.type,
      borrowerId: borrowerId ?? this.borrowerId,
      lenderId: lenderId ?? this.lenderId,
      startDate: startDate ?? this.startDate,
      principalAmount: principalAmount ?? this.principalAmount,
      interestRate: interestRate ?? this.interestRate,
      endDate: clearEndDate ? null : (endDate ?? this.endDate),
      status: status ?? this.status,
      settledDate: settledDate ?? this.settledDate,
      calculatedInterest: calculatedInterest ?? this.calculatedInterest,
      linkedRecordId: clearLinkedRecordId ? null : (linkedRecordId ?? this.linkedRecordId),
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      items: items ?? this.items,
      payments: payments ?? this.payments,
    );
  }
}
