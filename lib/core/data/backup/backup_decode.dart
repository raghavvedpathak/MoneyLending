import '../../domain/enums.dart';
import '../../domain/exceptions.dart';
import '../../domain/record_type.dart';
import '../../engine/ledger_engine.dart';

/// Backup JSON decoder (§1.1, §1.7, D52).
///
/// The ONLY file outside `ledger_engine.dart` allow-listed to bridge decoded
/// JSON numbers straight into the engine's D52 converters, and the ONLY place
/// legacy enum names (`GIVEN`/`TAKEN`) are mapped.
abstract final class BackupDecode {
  /// Maps legacy Kotlin names (`GIVEN` / `TAKEN`) and modern names (`borrower` / `lender`).
  static RecordType decodeRecordType(String raw) {
    switch (raw.trim().toLowerCase()) {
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

  /// Maps legacy Kotlin status names (`ACTIVE` / `SETTLED`) and modern names.
  static RecordStatus decodeRecordStatus(String raw) {
    switch (raw.trim().toLowerCase()) {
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

  /// Maps lender types (`individual`, legacy `person` -> `individual`, `institution`).
  static LenderType decodeLenderType(String raw) {
    switch (raw.trim().toLowerCase()) {
      case 'individual':
      case 'person':
        return LenderType.individual;
      case 'institution':
        return LenderType.institution;
      default:
        throw DomainValidationException(
          'Unknown lender type in backup: $raw',
          field: 'lenderType',
        );
    }
  }

  /// Converts a decoded JSON rupee number to [Money] via the engine's D52 converter.
  static Money decodeRupees(
    num jsonNum, {
    required bool strict,
    String? transactionId,
    String? field,
    void Function()? onRounded,
  }) {
    return moneyFromImportedDouble(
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
