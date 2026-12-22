import 'date_only.dart';

/// Classification of read-only data integrity faults reported by `checkLedger` and `DataCheckService` (D90).
enum DataCheckIssueKind {
  outstandingSplitMismatch,
  activeSplitDrift,
  paymentSplitSumMismatch,
  paymentSplitSignInvalid,
  negativeRunningNetPaid,
  txnSeqMismatch,
  invalidOrDuplicateId,
  partyInvariantBroken,
  custodyLinkBroken,
  advanceInvalid,
  missingImageFile,
  foreignKeyViolation,
  brokenAuditChain,
}

/// One issue found by `Check data` (D90). Never modifies ledger data.
class DataCheckIssue {
  const DataCheckIssue({
    required this.kind,
    required this.detail,
    this.recordId,
    this.transactionId,
    this.onDate,
  });

  final DataCheckIssueKind kind;
  final String detail;
  final String? recordId;
  final String? transactionId;
  final DateOnly? onDate;
}

/// Result of a full read-only data check run (D90).
class DataCheckResult {
  const DataCheckResult({
    required this.checkedAtUtcMs,
    required this.issues,
  });

  final int checkedAtUtcMs;
  final List<DataCheckIssue> issues;

  int get issueCount => issues.length;
  bool get isClean => issues.isEmpty;
  bool get hasBrokenAuditChain =>
      issues.any((i) => i.kind == DataCheckIssueKind.brokenAuditChain);
}
