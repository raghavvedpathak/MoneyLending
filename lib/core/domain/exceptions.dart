/// Domain exceptions for MoneyLending (Step 3, D58, D62, D68).
///
/// Exceptions carry structured data (IDs, counts, dates, amounts) for UI/AppText
/// rendering — never user-facing copy duplicated from `AppText.messageTable`.
library;

import 'date_only.dart';
import 'money.dart';

/// Thrown when an arithmetic operation or partial product exceeds signed 64-bit range.
class MoneyOverflowException implements Exception {
  const MoneyOverflowException([this.detail = 'money_overflow']);

  final String detail;

  @override
  String toString() => 'MoneyOverflowException: $detail';
}

/// Thrown when an imported number has more decimal places than allowed in strict mode (1.5+).
class ImportPrecisionException implements Exception {
  const ImportPrecisionException(
    this.detail, {
    this.transactionId,
    this.field,
  });

  final String detail;
  final String? transactionId;
  final String? field;

  @override
  String toString() {
    if (transactionId != null && field != null) {
      return 'ImportPrecisionException: $detail (transactionId: $transactionId, field: $field)';
    }
    return 'ImportPrecisionException: $detail';
  }
}

/// Thrown when storing an item rate that is <= 0 or > ₹1,00,000.00 per gram (D35, D68).
class InvalidRateException implements Exception {
  const InvalidRateException(this.rate);

  final Money rate;

  @override
  String toString() => 'InvalidRateException: invalid rate ${rate.paise} paise/g';
}

/// Thrown when image validation fails (size, format, or pixel limit).
class ImageValidationException implements Exception {
  const ImageValidationException(this.code, [this.detail]);

  final String code;
  final String? detail;

  @override
  String toString() => detail ?? code;
}

/// Thrown when a record cannot be deleted because it has payments or linked Lender records.
class RecordLinkedLenderRecordException implements Exception {
  const RecordLinkedLenderRecordException(
    this.linkedCount,
    this.paymentCount, {
    this.recordId = '',
  });

  final int linkedCount;
  final int paymentCount;
  final String recordId;

  @override
  String toString() =>
      'RecordLinkedLenderRecordException: Record $recordId ($linkedCount linked, $paymentCount payments)';
}

/// Thrown when optimistic concurrency fails: record changed since the screen loaded it.
class StaleRecordException implements Exception {
  const StaleRecordException({
    required this.recordId,
    required this.loadedUpdatedAt,
    required this.currentUpdatedAt,
  });

  final String recordId;
  final int loadedUpdatedAt;
  final int currentUpdatedAt;

  @override
  String toString() =>
      'StaleRecordException: Record $recordId (loaded: $loadedUpdatedAt, current: $currentUpdatedAt)';
}

/// Thrown when an action does not match the record's current status.
class RecordStatusException implements Exception {
  const RecordStatusException({
    required this.recordId,
    required this.expectedStatus,
    required this.actualStatus,
  });

  final String recordId;
  final String expectedStatus;
  final String actualStatus;

  @override
  String toString() =>
      'RecordStatusException: Record $recordId expected $expectedStatus, actual $actualStatus';
}

/// Thrown when a collateral item is pledged to an active Lender record (Step 6.1, G.6 Gate 20).
class ItemPledgedException implements Exception {
  const ItemPledgedException({
    required this.itemId,
    required this.recordId,
    this.itemName,
    String? holdingRecordId,
    this.lenderRecordId,
    this.lenderTransactionId,
    this.holdingPartyName = '',
  }) : holdingRecordId = holdingRecordId ?? lenderRecordId ?? recordId;

  final String itemId;
  final String recordId;
  final String? itemName;
  final String holdingRecordId;
  final String? lenderRecordId;
  final String? lenderTransactionId;
  final String holdingPartyName;

  @override
  String toString() {
    final recLabel = lenderTransactionId ?? holdingRecordId;
    final partySuffix =
        holdingPartyName.isNotEmpty ? ' ($holdingPartyName)' : '';
    return 'ItemPledgedException: Item $itemId held by $recLabel$partySuffix';
  }
}

/// Thrown when deleting a payment is refused because a later refund depends on it (D58).
class PaymentRefundDependencyException implements Exception {
  const PaymentRefundDependencyException({
    required this.paymentId,
    required this.onDate,
  });

  final String paymentId;
  final DateOnly onDate;

  @override
  String toString() =>
      'PaymentRefundDependencyException: Payment $paymentId required by refund on ${onDate.toIsoDateString()}';
}

/// Thrown when changing the party of a saved record that already has payments (D62).
class PartyLockedException implements Exception {
  const PartyLockedException({
    required this.recordId,
    required this.paymentCount,
  });

  final String recordId;
  final int paymentCount;

  @override
  String toString() =>
      'PartyLockedException: Record $recordId has $paymentCount payment(s)';
}

/// Thrown when attempting to delete a borrower who still has records.
class BorrowerHasRecordsException implements Exception {
  const BorrowerHasRecordsException({
    required this.borrowerId,
    required this.recordCount,
  });

  final String borrowerId;
  final int recordCount;

  @override
  String toString() =>
      'BorrowerHasRecordsException: Borrower $borrowerId has $recordCount record(s)';
}

/// Thrown when attempting to delete a lender who still has records.
class LenderHasRecordsException implements Exception {
  const LenderHasRecordsException({
    required this.lenderId,
    required this.recordCount,
  });

  final String lenderId;
  final int recordCount;

  @override
  String toString() =>
      'LenderHasRecordsException: Lender $lenderId has $recordCount record(s)';
}

/// Thrown when a requested entity does not exist.
class RecordNotFoundException implements Exception {
  const RecordNotFoundException(this.entityKind, this.id);

  final String entityKind;
  final String id;

  @override
  String toString() => 'RecordNotFoundException: $entityKind ($id) not found';
}

/// Thrown when domain/repository validation fails (e.g., §1.1 caps or date rules).
class DomainValidationException implements Exception {
  const DomainValidationException(this.message, {this.field});

  final String message;
  final String? field;

  @override
  String toString() => field != null
      ? 'DomainValidationException ($field): $message'
      : 'DomainValidationException: $message';
}

/// Thrown when a payment fails repository validation checks (Step 3, Step 4).
class PaymentValidationException implements Exception {
  const PaymentValidationException({
    required this.check,
    required this.message,
    this.excessPaise,
    this.onDateIso,
  });

  final String check;
  final String message;
  final int? excessPaise;
  final String? onDateIso;

  @override
  String toString() => 'PaymentValidationException ($check): $message';
}

/// Thrown when settling is refused while a refund is due (overpaymentAmount > 0).
class RefundDueException implements Exception {
  const RefundDueException({
    required this.recordId,
    required this.overpaymentPaise,
  });

  final String recordId;
  final int overpaymentPaise;

  @override
  String toString() =>
      'RefundDueException: Record $recordId has overpayment of $overpaymentPaise paise';
}

/// Base class for typed persistence constraint errors (§4.2 Item 9).
sealed class PersistenceConstraintException implements Exception {
  const PersistenceConstraintException(this.detail);

  final String detail;

  @override
  String toString() => '$runtimeType: $detail';
}

/// Thrown when a repository write violates a database FOREIGN KEY constraint.
class ForeignKeyViolationException extends PersistenceConstraintException {
  const ForeignKeyViolationException([super.detail = 'foreign_key_violation']);
}

/// Thrown when a repository write violates a database CHECK constraint.
class CheckConstraintViolationException extends PersistenceConstraintException {
  const CheckConstraintViolationException([super.detail = 'check_violation']);
}

/// Thrown when importing a backup created by a newer app version (> 1.6, Step 10).
/// User-visible wording comes from `AppText` (never stored on the exception).
class BackupVersionUnsupportedException implements Exception {
  const BackupVersionUnsupportedException(this.version);

  final String version;

  @override
  String toString() =>
      'BackupVersionUnsupportedException: unsupported backupVersion $version';
}

/// Thrown when a backup fails schema/ID/constraint/cap validation during import.
class BackupValidationException implements Exception {
  const BackupValidationException(
    this.message, {
    this.transactionId,
    this.field,
  });

  final String message;
  final String? transactionId;
  final String? field;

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
/// User-visible wording comes from `AppText` (never stored on the exception).
class BackupFolderException implements Exception {
  const BackupFolderException([this.detail = 'folder_inside_app_data']);

  final String detail;

  @override
  String toString() => 'BackupFolderException: $detail';
}
