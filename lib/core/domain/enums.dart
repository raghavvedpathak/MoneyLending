// ignore_for_file: constant_identifier_names

/// §2 & §3 Enums for Data Layer entities, audit, and domain rules (Rev 6.30, D73).
library;

/// Status of a ledger record (stored as lowercase via textEnum).
enum RecordStatus {
  active,
  settled;

  bool get isActive => this == RecordStatus.active;
  bool get isSettled => this == RecordStatus.settled;
}

/// Categorization of a lender (stored as lowercase via textEnum).
enum LenderType {
  individual,
  institution;

  bool get isIndividual => this == LenderType.individual;
  bool get isInstitution => this == LenderType.institution;
}

/// Entity kinds for the append-only record_audit table (Step 2, D73).
/// Spec kinds: `borrower`, `lender`, `record` (record & payment actions), `rate`, `backup`.
enum AuditEntityKind {
  borrower,
  lender,
  record,
  rate,
  backup,
  @Deprecated('Step 2: payment actions use AuditEntityKind.record; remove in Phase 4')
  payment;
}

/// Actions recorded in the record_audit table (Step 2, D73).
/// Stored in lowercase with underscores matching action.name.
enum AuditAction {
  record_create,
  record_edit,
  record_delete,
  record_force_delete,
  payment_add,
  payment_delete,
  record_settle,
  record_reopen,
  party_create,
  party_edit,
  party_delete,
  rate_change,
  restore,
  advance_add,
  advance_delete,
  audit_purge;
}
