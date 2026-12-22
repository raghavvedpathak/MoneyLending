import 'advance.dart';
import 'date_only.dart';
import 'enums.dart';
import 'money.dart';
import 'payment.dart';
import 'record_type.dart';

/// Keyset cursor for paged Ledger queries ordered by `(startDate, txnSeq)` (D88).
class LedgerPageCursor {
  const LedgerPageCursor({
    required this.startDate,
    required this.txnSeq,
    required this.id,
  });

  final DateOnly startDate;
  final int txnSeq;
  final String id;
}

/// Summary row for one paged Ledger item (D88).
/// Carries payments loaded only for the 50 rows of the current page so the
/// engine computes total due; items and item images are NOT loaded.
class LedgerRow {
  const LedgerRow({
    required this.id,
    required this.transactionId,
    required this.txnSeq,
    required this.startDate,
    required this.type,
    required this.status,
    required this.partyDisplayId,
    required this.partyName,
    required this.principalAmount,
    required this.interestRate,
    this.endDate,
    this.settledDate,
    this.calculatedInterest,
    this.linkedRecordId,
    this.linkedBorrowerName,
    this.linkedBorrowerTransactionId,
    this.advancesTotal = Money.zero,
    this.openLinkedLenderCount = 0,
    this.payments = const [],
    this.advances = const [],
  });

  final String id;
  final String transactionId;
  final int txnSeq;
  final DateOnly startDate;
  final RecordType type;
  final RecordStatus status;
  final String partyDisplayId;
  final String partyName;
  final Money principalAmount;
  final int interestRate;
  final DateOnly? endDate;
  final DateOnly? settledDate;
  final Money? calculatedInterest;
  final String? linkedRecordId;
  final String? linkedBorrowerName;
  final String? linkedBorrowerTransactionId;
  final Money advancesTotal;
  final int openLinkedLenderCount;
  final List<Payment> payments;
  final List<Advance> advances;
}

/// Keyset cursor for paged Audit Log queries ordered by `(changedAt DESC, id DESC)` (D86).
class AuditPageCursor {
  const AuditPageCursor({
    required this.changedAt,
    required this.id,
  });

  final int changedAt;
  final String id;
}

/// SQL-aggregated monthly interest sum passed into `getMonthlyInterest()` (D88).
/// SQL adds `payments.interestPaid` by `yyyy-MM` and record type; engine builds `MonthlyEarning`.
class MonthlyInterestRow {
  const MonthlyInterestRow({
    required this.year,
    required this.month,
    required this.recordType,
    required this.interestPaidSum,
  });

  final int year;
  final int month;
  final RecordType recordType;
  final Money interestPaidSum;
}
