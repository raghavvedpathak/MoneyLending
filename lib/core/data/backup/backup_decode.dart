import '../../domain/enums.dart';
import '../../domain/exceptions.dart';
import '../../domain/record_type.dart';
import '../../engine/ledger_engine.dart';

/// §1.1, §1.7, §4 Backup JSON decoder (R618-5, R619-5, R4).
///
/// Allow-listed for double solely to receive raw decoded JSON numbers from older backups
/// and pass them straight to the engine converters. Backup DTO fields are typed `num`.
abstract final class BackupDecode {
  /// Maps legacy Kotlin enum names (`GIVEN` / `TAKEN`) as well as modern names
  /// (`borrower` / `lender`) to [RecordType].
  static RecordType decodeRecordType(String raw) {
    final normalized = raw.trim().toLowerCase();
    switch (normalized) {
      case 'given':
      case 'borrower':
        return RecordType.borrower;
      case 'taken':
      case 'lender':
        return RecordType.lender;
      default:
        throw DomainValidationException(
          'Unknown record type in backup: $raw',
          field: 'type',
        );
    }
  }

  /// Maps legacy Kotlin status names (`ACTIVE` / `SETTLED`) and modern names to [RecordStatus].
  static RecordStatus decodeRecordStatus(String raw) {
    final normalized = raw.trim().toLowerCase();
    switch (normalized) {
      case 'active':
        return RecordStatus.active;
      case 'settled':
        return RecordStatus.settled;
      default:
        throw DomainValidationException(
          'Unknown record status in backup: $raw',
          field: 'status',
        );
    }
  }

  /// Maps legacy lender types to [LenderType].
  static LenderType decodeLenderType(String raw) {
    final normalized = raw.trim().toLowerCase();
    switch (normalized) {
      case 'individual':
        return LenderType.individual;
      case 'institution':
        return LenderType.institution;
      case 'person':
        return LenderType.person;
      default:
        throw DomainValidationException(
          'Unknown lender type in backup: $raw',
          field: 'lenderType',
        );
    }
  }
  /// Converts a decoded JSON rupee number to [Money].
  static Money decodeRupees(
    num jsonNum, {
    required bool strict,
    String? transactionId,
    String? field,
    void Function()? onRounded,
  }) {
    return Money.fromImportedDouble(
      jsonNum,
      strict: strict,
      transactionId: transactionId,
      field: field,
      onRounded: onRounded,
    );
  }

  /// Converts a decoded JSON gram weight number to milligrams.
  static int decodeGrams(
    num jsonNum, {
    required bool strict,
    String? transactionId,
    String? field,
    void Function()? onRounded,
  }) {
    return importedGramsToMg(
      jsonNum,
      strict: strict,
      transactionId: transactionId,
      field: field,
      onRounded: onRounded,
    );
  }

  /// Converts a decoded JSON percentage number to basis points.
  static int decodePercentage(
    num jsonNum, {
    required bool strict,
    String? transactionId,
    String? field,
    void Function()? onRounded,
  }) {
    return importedPercentToBp(
      jsonNum,
      strict: strict,
      transactionId: transactionId,
      field: field,
      onRounded: onRounded,
    );
  }
}
