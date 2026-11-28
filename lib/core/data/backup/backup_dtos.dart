import 'package:freezed_annotation/freezed_annotation.dart';

part 'backup_dtos.freezed.dart';
part 'backup_dtos.g.dart';

/// Wire format 1.6 Backup DTOs (R610-5, D5, D17, D18, D31, R66-11).
///
/// Strictly separated from domain models in `core/domain/` and contains
/// zero occurrences of the banned float keyword (`num` is used and decoded
/// via `BackupDecode` D52 converters at the repository boundary).

@freezed
abstract class BackupSettings with _$BackupSettings {
  const factory BackupSettings({
    @Default('') String name,
    @Default('') String phone,
    @Default('') String address,
    @Default(2) num defaultInterestRate,
  }) = _BackupSettings;

  factory BackupSettings.fromJson(Map<String, Object?> json) =>
      _$BackupSettingsFromJson(json);
}

@freezed
abstract class BackupItemRate with _$BackupItemRate {
  const factory BackupItemRate({
    String? id,
    required String itemCategory,
    required num ratePerUnit,
    required String effectiveDate,
    Object? updatedAt,
  }) = _BackupItemRate;

  factory BackupItemRate.fromJson(Map<String, Object?> json) =>
      _$BackupItemRateFromJson(json);
}

@freezed
abstract class BackupBorrower with _$BackupBorrower {
  const factory BackupBorrower({
    String? id,
    @Default('') String displayId,
    required String name,
    @Default('') String phone,
    @Default('') String address,
    String? photoFile,
    Object? createdAt,
    Object? updatedAt,
  }) = _BackupBorrower;

  factory BackupBorrower.fromJson(Map<String, Object?> json) =>
      _$BackupBorrowerFromJson(json);
}

@freezed
abstract class BackupLender with _$BackupLender {
  const factory BackupLender({
    String? id,
    @Default('') String displayId,
    @Default('individual') String lenderType,
    required String name,
    @Default('') String phone,
    String? institutionDetails,
    String? notes,
    Object? createdAt,
    Object? updatedAt,
  }) = _BackupLender;

  factory BackupLender.fromJson(Map<String, Object?> json) =>
      _$BackupLenderFromJson(json);
}

@freezed
abstract class BackupItemImage with _$BackupItemImage {
  const factory BackupItemImage({
    String? id,
    String? itemId,
    required String file,
    Object? createdAt,
    @Default(0) int sortOrder,
  }) = _BackupItemImage;

  factory BackupItemImage.fromJson(Map<String, Object?> json) =>
      _$BackupItemImageFromJson(json);
}

@freezed
abstract class BackupItem with _$BackupItem {
  const factory BackupItem({
    String? id,
    String? recordId,
    @Default('') String name,
    @Default('Unknown') String itemCategory,
    String? description,
    @Default(0) num weight,
    @Default(0) num purity,
    @Default(0) num rate,
    @Default(0) num itemValue,
    @Default(0) num lendPercentage,
    @Default(0) num lendableAmount,
    String? sourceItemId,
    @Default(<BackupItemImage>[]) List<BackupItemImage> images,
  }) = _BackupItem;

  factory BackupItem.fromJson(Map<String, Object?> json) =>
      _$BackupItemFromJson(json);
}

@freezed
abstract class BackupPayment with _$BackupPayment {
  const factory BackupPayment({
    String? id,
    String? recordId,
    required num amount,
    required String date,
    String? notes,
    @Default(0) num interestPaid,
    @Default(0) num principalPaid,
    @Default('') String paymentId,
  }) = _BackupPayment;

  factory BackupPayment.fromJson(Map<String, Object?> json) =>
      _$BackupPaymentFromJson(json);
}

@freezed
abstract class BackupRecord with _$BackupRecord {
  const factory BackupRecord({
    String? id,
    @Default('') String transactionId,
    @Default('borrower') String type,
    String? borrowerId,
    String? lenderId,
    String? customerId,
    String? customerName,
    required String startDate,
    required num principalAmount,
    required num interestRate,
    String? endDate,
    @Default('active') String status,
    String? settledDate,
    num? calculatedInterest,
    String? linkedRecordId,
    @Default('Unknown') String itemCategory,
    Object? createdAt,
    Object? updatedAt,
    @Default(<BackupItem>[]) List<BackupItem> items,
    @Default(<BackupPayment>[]) List<BackupPayment> payments,
  }) = _BackupRecord;

  factory BackupRecord.fromJson(Map<String, Object?> json) =>
      _$BackupRecordFromJson(json);
}

@freezed
abstract class BackupRetiredId with _$BackupRetiredId {
  const factory BackupRetiredId({
    required String kind,
    required String displayId,
    Object? retiredAt,
  }) = _BackupRetiredId;

  factory BackupRetiredId.fromJson(Map<String, Object?> json) =>
      _$BackupRetiredIdFromJson(json);
}

@freezed
abstract class BackupAuditEntry with _$BackupAuditEntry {
  const factory BackupAuditEntry({
    String? id,
    required String entityKind,
    required String entityId,
    required String recordDisplayId,
    required String action,
    Object? changedAt,
    String? oldValue,
    String? newValue,
  }) = _BackupAuditEntry;

  factory BackupAuditEntry.fromJson(Map<String, Object?> json) =>
      _$BackupAuditEntryFromJson(json);
}

@freezed
abstract class BackupWrapper with _$BackupWrapper {
  const factory BackupWrapper({
    String? backupVersion,
    String? exportedAt,
    BackupSettings? settings,
    List<BackupItemRate>? itemRates,
    @Default(<BackupBorrower>[]) List<BackupBorrower> borrowers,
    List<BackupLender>? lenders,
    @Default(<BackupRecord>[]) List<BackupRecord> records,
    @Default(<BackupRetiredId>[]) List<BackupRetiredId> retiredIds,
    List<BackupAuditEntry>? auditLog,
  }) = _BackupWrapper;

  factory BackupWrapper.fromJson(Map<String, Object?> json) =>
      _$BackupWrapperFromJson(json);
}
