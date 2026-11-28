/// Domain exceptions for money lending app (§3).
library;

/// Thrown when an arithmetic operation or partial product exceeds the 64-bit signed integer range.
class MoneyOverflowException implements Exception {
  final String message;
  const MoneyOverflowException([this.message = 'Arithmetic overflow in financial calculation']);

  @override
  String toString() => 'MoneyOverflowException: $message';
}

/// Thrown when an imported number has more decimal places than allowed in strict mode (formats 1.5+).
class ImportPrecisionException implements Exception {
  final String message;
  final String? transactionId;
  final String? field;

  const ImportPrecisionException(this.message, {this.transactionId, this.field});

  @override
  String toString() {
    if (transactionId != null && field != null) {
      return 'ImportPrecisionException: $message (transactionId: $transactionId, field: $field)';
    }
    return 'ImportPrecisionException: $message';
  }
}

/// Thrown when image validation fails (size, format, or pixel limit).
class ImageValidationException implements Exception {
  final String message;
  const ImageValidationException(this.message);

  @override
  String toString() => message;
}

/// Thrown when a Borrower record cannot be deleted because it has payments or linked Lender records.
class RecordLinkedLenderRecordException implements Exception {
  final int linkedCount;
  final int paymentCount;
  final String recordId;

  const RecordLinkedLenderRecordException(
    this.linkedCount,
    this.paymentCount, {
    this.recordId = '',
  });

  @override
  String toString() =>
      'RecordLinkedLenderRecordException: Record $recordId cannot be deleted ($linkedCount linked records, $paymentCount payments)';
}

/// Thrown when an optimistic concurrency check fails: record changed since the screen loaded it.
class StaleRecordException implements Exception {
  final String recordId;
  final int loadedUpdatedAt;
  final int currentUpdatedAt;

  const StaleRecordException({
    required this.recordId,
    required this.loadedUpdatedAt,
    required this.currentUpdatedAt,
  });

  @override
  String toString() =>
      'StaleRecordException: Record $recordId was updated concurrently (loaded: $loadedUpdatedAt, current: $currentUpdatedAt)';
}

/// Thrown when an action does not fit the record's current status (e.g. settling an already settled record).
class RecordStatusException implements Exception {
  final String recordId;
  final String expectedStatus;
  final String actualStatus;

  const RecordStatusException({
    required this.recordId,
    required this.expectedStatus,
    required this.actualStatus,
  });

  @override
  String toString() =>
      'RecordStatusException: Record $recordId expected status $expectedStatus but was $actualStatus';
}

/// Thrown when a collateral item is already pledged to an active Lender loan (R621-2, G.6 Gate 20, §Step 6.1).
class ItemPledgedException implements Exception {
  final String itemId;
  final String recordId;
  final String? itemName;
  final String? lenderRecordId;
  final String? lenderTransactionId;
  final String holdingPartyName;
  final String _holdingRecordId;

  const ItemPledgedException({
    required this.itemId,
    required this.recordId,
    this.itemName,
    String? holdingRecordId,
    this.lenderRecordId,
    this.lenderTransactionId,
    this.holdingPartyName = '',
  }) : _holdingRecordId = holdingRecordId ?? lenderRecordId ?? recordId;

  String get holdingRecordId => _holdingRecordId;

  @override
  String toString() {
    final recLabel = lenderTransactionId ?? holdingRecordId;
    final partySuffix =
        holdingPartyName.isNotEmpty ? ' ($holdingPartyName)' : '';
    return 'ItemPledgedException: Item $itemId is already pledged to active lender record $recLabel$partySuffix';
  }
}

/// Thrown when a payment deletion is refused because an existing refund depends on it (R619-1, D58).
class PaymentRefundDependencyException implements Exception {
  final String paymentId;
  final dynamic onDate;

  const PaymentRefundDependencyException({
    required this.paymentId,
    required this.onDate,
  });

  @override
  String toString() =>
      'PaymentRefundDependencyException: Payment $paymentId cannot be deleted because a refund depends on it on date $onDate';
}

/// Thrown when a party cannot be edited/deleted because it is locked by existing records/payments (R620-4).
class PartyLockedException implements Exception {
  final String recordId;
  final int paymentCount;

  const PartyLockedException({
    required this.recordId,
    required this.paymentCount,
  });

  @override
  String toString() =>
      'PartyLockedException: Record $recordId party is locked ($paymentCount payments present)';
}

/// Thrown when attempting to delete a borrower who has active or settled records.
class BorrowerHasRecordsException implements Exception {
  final String borrowerId;
  final int recordCount;

  const BorrowerHasRecordsException({
    required this.borrowerId,
    required this.recordCount,
  });

  @override
  String toString() =>
      'BorrowerHasRecordsException: Borrower $borrowerId has $recordCount records';
}

/// Thrown when attempting to delete a lender who has active or settled records.
class LenderHasRecordsException implements Exception {
  final String lenderId;
  final int recordCount;

  const LenderHasRecordsException({
    required this.lenderId,
    required this.recordCount,
  });

  @override
  String toString() =>
      'LenderHasRecordsException: Lender $lenderId has $recordCount records';
}

/// Thrown when a requested entity (record, borrower, lender, payment) does not exist.
class RecordNotFoundException implements Exception {
  final String entityKind;
  final String id;

  const RecordNotFoundException(this.entityKind, this.id);

  @override
  String toString() => 'RecordNotFoundException: $entityKind ($id) not found';
}

/// Thrown when a repository or domain validation fails (e.g. §1.1 hard caps or invalid dates).
class DomainValidationException implements Exception {
  final String message;
  final String? field;

  const DomainValidationException(this.message, {this.field});

  @override
  String toString() => field != null
      ? 'DomainValidationException ($field): $message'
      : 'DomainValidationException: $message';
}

/// Thrown when a payment fails repository validation checks (§3, §4).
class PaymentValidationException implements Exception {
  final String check;
  final String message;
  final int? excessPaise;
  final String? onDateIso;

  const PaymentValidationException({
    required this.check,
    required this.message,
    this.excessPaise,
    this.onDateIso,
  });

  @override
  String toString() => 'PaymentValidationException ($check): $message';
}

/// Thrown when settling a record is refused because a refund is due (overpaymentAmount > 0, §4.2 Gate 6).
class RefundDueException implements Exception {
  final String recordId;
  final int overpaymentPaise;

  const RefundDueException({
    required this.recordId,
    required this.overpaymentPaise,
  });

  @override
  String toString() =>
      'RefundDueException: Cannot settle record $recordId while refund of $overpaymentPaise paise is due';
}

/// Base class for typed persistence constraint errors surfaced instead of raw SQLite exceptions (§4.2 Item 9).
sealed class PersistenceConstraintException implements Exception {
  final String message;
  const PersistenceConstraintException(this.message);

  @override
  String toString() => '$runtimeType: $message';
}

/// Thrown when a repository write violates a database FOREIGN KEY constraint (§4.2 Item 9).
class ForeignKeyViolationException extends PersistenceConstraintException {
  const ForeignKeyViolationException([
    super.message = 'Referenced entity does not exist or is restricted',
  ]);
}

/// Thrown when a repository write violates a database CHECK constraint (§4.2 Item 9).
class CheckConstraintViolationException extends PersistenceConstraintException {
  const CheckConstraintViolationException([
    super.message = 'Record violates database integrity CHECK constraint',
  ]);
}

/// Thrown when importing a backup created by a newer app version (> 1.6, R67-9).
class BackupVersionUnsupportedException implements Exception {
  final String version;
  final String message;

  const BackupVersionUnsupportedException(
    this.version, {
    this.message =
        'This backup was created by a newer version of MoneyLending. Please update the app before importing.',
  });

  @override
  String toString() => message;
}

/// Thrown when a backup fails schema/ID/constraint/cap validation during import.
class BackupValidationException implements Exception {
  final String message;
  final String? transactionId;
  final String? field;

  const BackupValidationException(
    this.message, {
    this.transactionId,
    this.field,
  });

  @override
  String toString() {
    final parts = <String>[
      if (transactionId != null) 'transactionId: $transactionId',
      if (field != null) 'field: $field',
    ];
    return parts.isEmpty ? message : '$message (${parts.join(', ')})';
  }
}

/// Thrown when a chosen backup folder is inside the app's own data directory (D38).
class BackupFolderException implements Exception {
  final String message;
  const BackupFolderException([
    this.message =
        'Choose a folder outside the app: uninstalling the app would delete it.',
  ]);

  @override
  String toString() => message;
}
