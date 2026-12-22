/// Domain exceptions for MoneyLending (Step 2, Step 3, D58, D62, D68, D71, D81).
///
/// Exceptions carry structured data (IDs, counts, dates, amounts) for UI/AppText
/// rendering — never user-facing copy duplicated from `AppText.messageTable`.
library;

import 'advance.dart';
import 'date_only.dart';
import 'money.dart';

/// Thrown when SQLCipher is unavailable at runtime (`PRAGMA cipher_version` empty, D71).
class DatabaseCipherMissingException implements Exception {
  const DatabaseCipherMissingException([
    this.detail = 'sqlcipher_missing',
  ]);

  final String detail;

  @override
  String toString() => 'DatabaseCipherMissingException: $detail';
}

/// Thrown when an existing database file cannot be opened (missing/wrong key or corrupt, D71).
/// Startup stops before `sweepOrphans()` and shows the unreadable-database screen.
class DatabaseUnreadableException implements Exception {
  const DatabaseUnreadableException([
    this.detail = 'database_unreadable',
  ]);

  final String detail;

  @override
  String toString() => 'DatabaseUnreadableException: $detail';
}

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

/// Thrown when setting a default item category that does not match any listed category (D81).
class InvalidCategoryException implements Exception {
  const InvalidCategoryException(this.name);

  final String name;

  @override
  String toString() => 'InvalidCategoryException: unknown category "$name"';
}

/// Thrown when image validation fails (size, format, or pixel limit).
class ImageValidationException implements Exception {
  const ImageValidationException(this.code, [this.detail]);

  final String code;
  final String? detail;

  @override
  String toString() => detail ?? code;
}

/// Thrown when a record cannot be deleted because it has payments, advances, or linked Lender records.
class RecordLinkedLenderRecordException implements Exception {
  const RecordLinkedLenderRecordException(
    this.linkedCount,
    this.paymentCount, {
    this.recordId = '',
    this.advanceCount = 0,
  });

  final int linkedCount;
  final int paymentCount;
  final int advanceCount;
  final String recordId;

  @override
  String toString() =>
      'RecordLinkedLenderRecordException: Record $recordId ($linkedCount linked, $paymentCount payments, $advanceCount advances)';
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

  Money get amount => Money(overpaymentPaise);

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

/// Thrown when a chosen backup folder is invalid (inside app data D38 or not Documents D78).
/// User-visible wording comes from `AppText` (never stored on the exception).
class BackupFolderException implements Exception {
  const BackupFolderException([this.detail = 'folder_inside_app_data']);

  final String detail;

  @override
  String toString() => 'BackupFolderException: $detail';
}

/// Thrown when available disk space is below the Step 10 free-space guard (D89).
class InsufficientDiskSpaceException implements Exception {
  const InsufficientDiskSpaceException({
    required this.requiredBytes,
    required this.availableBytes,
  });

  final int requiredBytes;
  final int availableBytes;

  @override
  String toString() =>
      'InsufficientDiskSpaceException: required $requiredBytes, available $availableBytes';
}

/// Thrown when an encrypted backup or folder requires a recovery code or password (D83).
class BackupKeyRequiredException implements Exception {
  const BackupKeyRequiredException({
    required this.keyIdHex,
    required this.hasPassword,
  });

  final String keyIdHex;
  final bool hasPassword;

  @override
  String toString() => 'BackupKeyRequiredException: key $keyIdHex';
}

/// Thrown when a recovery code or backup password fails key verification (D83).
class BackupEncryptionException implements Exception {
  const BackupEncryptionException([this.code = 'wrong_secret']);

  final String code;

  @override
  String toString() => 'BackupEncryptionException: $code';
}

/// Thrown when a backup envelope, chunk authentication tag, gzip stream, or manifest fails (D83, D84).
class BackupDamagedException implements Exception {
  const BackupDamagedException([this.detail = 'backup_damaged']);

  final String detail;

  @override
  String toString() => 'BackupDamagedException: $detail';
}

/// Thrown when a Backup Envelope has `envelopeVersion > 1` (D83).
class BackupEnvelopeVersionException implements Exception {
  const BackupEnvelopeVersionException(this.envelopeVersion);

  final int envelopeVersion;

  @override
  String toString() =>
      'BackupEnvelopeVersionException: unsupported envelopeVersion $envelopeVersion';
}

/// Thrown by `updateRecord` when startDate changes on a record that has payments or advances (D92).
class RecordDateLockedException implements Exception {
  const RecordDateLockedException({
    required this.recordId,
    required this.paymentCount,
    required this.advanceCount,
  });

  final String recordId;
  final int paymentCount;
  final int advanceCount;

  @override
  String toString() =>
      'RecordDateLockedException($recordId, payments: $paymentCount, advances: $advanceCount)';
}

/// Thrown by `updateRecord` when endDate is set earlier than the latest advance date (D92).
class EndDateBeforeAdvanceException implements Exception {
  const EndDateBeforeAdvanceException({
    required this.recordId,
    required this.latestAdvanceDate,
  });

  final String recordId;
  final DateOnly latestAdvanceDate;

  @override
  String toString() =>
      'EndDateBeforeAdvanceException($recordId, latestAdvance: ${latestAdvanceDate.toIsoDateString()})';
}

/// Thrown by `updateRecord` when opening principal + advances exceeds ₹100 crore (D92).
class PrincipalCapException implements Exception {
  const PrincipalCapException({
    required this.recordId,
    required this.room,
  });

  final String recordId;
  final Money room;

  @override
  String toString() => 'PrincipalCapException($recordId, room: ${room.paise})';
}

/// Thrown by `addAdvance` when `checkAdvanceInsert` fails inside the transaction (D92, D98).
class InvalidAdvanceException implements Exception {
  const InvalidAdvanceException(this.result);

  final AdvanceCheckResult result;

  AdvanceCheck get check => result.check;

  @override
  String toString() => 'InvalidAdvanceException(${result.check.name})';
}

/// Thrown by `BackupReader` when a legacy/non-streamed backup exceeds 32 MB (D107).
class BackupFileTooLargeException implements Exception {
  const BackupFileTooLargeException({
    required this.fileSizeBytes,
    required this.maxBytes,
  });

  final int fileSizeBytes;
  final int maxBytes;

  @override
  String toString() =>
      'BackupFileTooLargeException($fileSizeBytes > $maxBytes)';
}
