import 'package:freezed_annotation/freezed_annotation.dart';

part 'backup_dtos.freezed.dart';
part 'backup_dtos.g.dart';

/// Wire format 1.7 Backup DTOs (D5, D17, D18, D31, D52, D67, D75, D81, D84, D91, D95).
///
/// Strictly separated from domain models in `core/domain/` and contains
/// zero occurrences of the banned float keyword (`num` is used and decoded
/// via `BackupDecode` D52 converters at the boundary).

@freezed
abstract class BackupSettings with _$BackupSettings {
  const factory BackupSettings({
    @Default('') String name,
    String? phone,
    @Default('') String address,
    @Default(0) num defaultInterestRate,
    String? defaultItemCategory, // D81: nullable on import (absent keeps device value)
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
    String? phone,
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
    String? phone,
    String? institutionDetails,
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
    int? sortOrder, // D75: nullable on import (absent takes position in file)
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
    String? notes, // D67: optional payment note
    @Default(0) num interestPaid,
    @Default(0) num principalPaid,
    @Default('') String paymentId,
  }) = _BackupPayment;

  factory BackupPayment.fromJson(Map<String, Object?> json) =>
      _$BackupPaymentFromJson(json);
}

/// Wire format 1.7 top-level additional advance DTO (D92, D95).
@freezed
abstract class BackupAdvance with _$BackupAdvance {
  const factory BackupAdvance({
    String? id,
    required String recordId,
    @Default('') String advanceId,
    required num amount,
    required String date,
    String? notes,
    Object? createdAt,
  }) = _BackupAdvance;

  factory BackupAdvance.fromJson(Map<String, Object?> json) =>
      _$BackupAdvanceFromJson(json);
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
    String? prevHash, // D91: nullable chain link
    String? hash, // D91: nullable SHA-256 entry hash
  }) = _BackupAuditEntry;

  factory BackupAuditEntry.fromJson(Map<String, Object?> json) =>
      _$BackupAuditEntryFromJson(json);
}

/// Trailing integrity manifest written LAST in every 1.6 / 1.7 backup JSON (D84, D95).
/// `advanceCount` and `advanceAmountSumPaise` are nullable so 1.6 manifests still verify cleanly.
@freezed
abstract class BackupManifest with _$BackupManifest {
  const factory BackupManifest({
    required int borrowerCount,
    required int lenderCount,
    required int recordCount,
    required int itemCount,
    required int itemImageCount,
    required int paymentCount,
    int? advanceCount, // D95: present from 1.7
    required int auditCount,
    required int retiredIdCount,
    required int principalSumPaise,
    int? advanceAmountSumPaise, // D95: present from 1.7
    required int paymentAmountSumPaise,
    required int interestPaidSumPaise,
    required int dataRevision,
    required String payloadSha256,
  }) = _BackupManifest;

  factory BackupManifest.fromJson(Map<String, Object?> json) =>
      _$BackupManifestFromJson(json);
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
    @Default(<BackupAdvance>[]) List<BackupAdvance> advances, // D95: top-level key in 1.7
    @Default(<BackupRetiredId>[]) List<BackupRetiredId> retiredIds,
    List<BackupAuditEntry>? auditLog,
    BackupManifest? manifest, // D84: nullable, always written last
  }) = _BackupWrapper;

  factory BackupWrapper.fromJson(Map<String, Object?> json) =>
      _$BackupWrapperFromJson(json);
}
