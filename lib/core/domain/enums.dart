// ignore_for_file: constant_identifier_names

/// §2 & §3 Enums for Data Layer entities, audit, and domain rules.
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
  institution,
  person; // legacy alias for individual

  bool get isPerson => this == LenderType.person || this == LenderType.individual;
  bool get isIndividual => this == LenderType.individual || this == LenderType.person;
  bool get isInstitution => this == LenderType.institution;
}

/// Entity kinds for the append-only record_audit table.
enum AuditEntityKind {
  borrower,
  lender,
  record,
  payment;
}

/// Actions recorded in the record_audit table.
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
  restore;
}
