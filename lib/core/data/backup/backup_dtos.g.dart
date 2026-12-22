// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'backup_dtos.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_BackupSettings _$BackupSettingsFromJson(Map<String, dynamic> json) =>
    _BackupSettings(
      name: json['name'] as String? ?? '',
      phone: json['phone'] as String?,
      address: json['address'] as String? ?? '',
      defaultInterestRate: json['defaultInterestRate'] as num? ?? 0,
      defaultItemCategory: json['defaultItemCategory'] as String?,
    );

Map<String, dynamic> _$BackupSettingsToJson(_BackupSettings instance) =>
    <String, dynamic>{
      'name': instance.name,
      'phone': instance.phone,
      'address': instance.address,
      'defaultInterestRate': instance.defaultInterestRate,
      'defaultItemCategory': instance.defaultItemCategory,
    };

_BackupItemRate _$BackupItemRateFromJson(Map<String, dynamic> json) =>
    _BackupItemRate(
      id: json['id'] as String?,
      itemCategory: json['itemCategory'] as String,
      ratePerUnit: json['ratePerUnit'] as num,
      effectiveDate: json['effectiveDate'] as String,
      updatedAt: json['updatedAt'],
    );

Map<String, dynamic> _$BackupItemRateToJson(_BackupItemRate instance) =>
    <String, dynamic>{
      'id': instance.id,
      'itemCategory': instance.itemCategory,
      'ratePerUnit': instance.ratePerUnit,
      'effectiveDate': instance.effectiveDate,
      'updatedAt': instance.updatedAt,
    };

_BackupBorrower _$BackupBorrowerFromJson(Map<String, dynamic> json) =>
    _BackupBorrower(
      id: json['id'] as String?,
      displayId: json['displayId'] as String? ?? '',
      name: json['name'] as String,
      phone: json['phone'] as String?,
      address: json['address'] as String? ?? '',
      photoFile: json['photoFile'] as String?,
      createdAt: json['createdAt'],
      updatedAt: json['updatedAt'],
    );

Map<String, dynamic> _$BackupBorrowerToJson(_BackupBorrower instance) =>
    <String, dynamic>{
      'id': instance.id,
      'displayId': instance.displayId,
      'name': instance.name,
      'phone': instance.phone,
      'address': instance.address,
      'photoFile': instance.photoFile,
      'createdAt': instance.createdAt,
      'updatedAt': instance.updatedAt,
    };

_BackupLender _$BackupLenderFromJson(Map<String, dynamic> json) =>
    _BackupLender(
      id: json['id'] as String?,
      displayId: json['displayId'] as String? ?? '',
      lenderType: json['lenderType'] as String? ?? 'individual',
      name: json['name'] as String,
      phone: json['phone'] as String?,
      institutionDetails: json['institutionDetails'] as String?,
      createdAt: json['createdAt'],
      updatedAt: json['updatedAt'],
    );

Map<String, dynamic> _$BackupLenderToJson(_BackupLender instance) =>
    <String, dynamic>{
      'id': instance.id,
      'displayId': instance.displayId,
      'lenderType': instance.lenderType,
      'name': instance.name,
      'phone': instance.phone,
      'institutionDetails': instance.institutionDetails,
      'createdAt': instance.createdAt,
      'updatedAt': instance.updatedAt,
    };

_BackupItemImage _$BackupItemImageFromJson(Map<String, dynamic> json) =>
    _BackupItemImage(
      id: json['id'] as String?,
      itemId: json['itemId'] as String?,
      file: json['file'] as String,
      createdAt: json['createdAt'],
      sortOrder: (json['sortOrder'] as num?)?.toInt() ?? 0,
    );

Map<String, dynamic> _$BackupItemImageToJson(_BackupItemImage instance) =>
    <String, dynamic>{
      'id': instance.id,
      'itemId': instance.itemId,
      'file': instance.file,
      'createdAt': instance.createdAt,
      'sortOrder': instance.sortOrder,
    };

_BackupItem _$BackupItemFromJson(Map<String, dynamic> json) => _BackupItem(
  id: json['id'] as String?,
  recordId: json['recordId'] as String?,
  name: json['name'] as String? ?? '',
  itemCategory: json['itemCategory'] as String? ?? 'Unknown',
  description: json['description'] as String?,
  weight: json['weight'] as num? ?? 0,
  purity: json['purity'] as num? ?? 0,
  rate: json['rate'] as num? ?? 0,
  itemValue: json['itemValue'] as num? ?? 0,
  lendPercentage: json['lendPercentage'] as num? ?? 0,
  lendableAmount: json['lendableAmount'] as num? ?? 0,
  sourceItemId: json['sourceItemId'] as String?,
  sortOrder: (json['sortOrder'] as num?)?.toInt(),
  images:
      (json['images'] as List<dynamic>?)
          ?.map((e) => BackupItemImage.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const <BackupItemImage>[],
);

Map<String, dynamic> _$BackupItemToJson(_BackupItem instance) =>
    <String, dynamic>{
      'id': instance.id,
      'recordId': instance.recordId,
      'name': instance.name,
      'itemCategory': instance.itemCategory,
      'description': instance.description,
      'weight': instance.weight,
      'purity': instance.purity,
      'rate': instance.rate,
      'itemValue': instance.itemValue,
      'lendPercentage': instance.lendPercentage,
      'lendableAmount': instance.lendableAmount,
      'sourceItemId': instance.sourceItemId,
      'sortOrder': instance.sortOrder,
      'images': instance.images,
    };

_BackupPayment _$BackupPaymentFromJson(Map<String, dynamic> json) =>
    _BackupPayment(
      id: json['id'] as String?,
      recordId: json['recordId'] as String?,
      amount: json['amount'] as num,
      date: json['date'] as String,
      notes: json['notes'] as String?,
      interestPaid: json['interestPaid'] as num? ?? 0,
      principalPaid: json['principalPaid'] as num? ?? 0,
      paymentId: json['paymentId'] as String? ?? '',
    );

Map<String, dynamic> _$BackupPaymentToJson(_BackupPayment instance) =>
    <String, dynamic>{
      'id': instance.id,
      'recordId': instance.recordId,
      'amount': instance.amount,
      'date': instance.date,
      'notes': instance.notes,
      'interestPaid': instance.interestPaid,
      'principalPaid': instance.principalPaid,
      'paymentId': instance.paymentId,
    };

_BackupAdvance _$BackupAdvanceFromJson(Map<String, dynamic> json) =>
    _BackupAdvance(
      id: json['id'] as String?,
      recordId: json['recordId'] as String,
      advanceId: json['advanceId'] as String? ?? '',
      amount: json['amount'] as num,
      date: json['date'] as String,
      notes: json['notes'] as String?,
      createdAt: json['createdAt'],
    );

Map<String, dynamic> _$BackupAdvanceToJson(_BackupAdvance instance) =>
    <String, dynamic>{
      'id': instance.id,
      'recordId': instance.recordId,
      'advanceId': instance.advanceId,
      'amount': instance.amount,
      'date': instance.date,
      'notes': instance.notes,
      'createdAt': instance.createdAt,
    };

_BackupRecord _$BackupRecordFromJson(Map<String, dynamic> json) =>
    _BackupRecord(
      id: json['id'] as String?,
      transactionId: json['transactionId'] as String? ?? '',
      type: json['type'] as String? ?? 'borrower',
      borrowerId: json['borrowerId'] as String?,
      lenderId: json['lenderId'] as String?,
      customerId: json['customerId'] as String?,
      customerName: json['customerName'] as String?,
      startDate: json['startDate'] as String,
      principalAmount: json['principalAmount'] as num,
      interestRate: json['interestRate'] as num,
      endDate: json['endDate'] as String?,
      status: json['status'] as String? ?? 'active',
      settledDate: json['settledDate'] as String?,
      calculatedInterest: json['calculatedInterest'] as num?,
      linkedRecordId: json['linkedRecordId'] as String?,
      itemCategory: json['itemCategory'] as String? ?? 'Unknown',
      createdAt: json['createdAt'],
      updatedAt: json['updatedAt'],
      items:
          (json['items'] as List<dynamic>?)
              ?.map((e) => BackupItem.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const <BackupItem>[],
      payments:
          (json['payments'] as List<dynamic>?)
              ?.map((e) => BackupPayment.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const <BackupPayment>[],
    );

Map<String, dynamic> _$BackupRecordToJson(_BackupRecord instance) =>
    <String, dynamic>{
      'id': instance.id,
      'transactionId': instance.transactionId,
      'type': instance.type,
      'borrowerId': instance.borrowerId,
      'lenderId': instance.lenderId,
      'customerId': instance.customerId,
      'customerName': instance.customerName,
      'startDate': instance.startDate,
      'principalAmount': instance.principalAmount,
      'interestRate': instance.interestRate,
      'endDate': instance.endDate,
      'status': instance.status,
      'settledDate': instance.settledDate,
      'calculatedInterest': instance.calculatedInterest,
      'linkedRecordId': instance.linkedRecordId,
      'itemCategory': instance.itemCategory,
      'createdAt': instance.createdAt,
      'updatedAt': instance.updatedAt,
      'items': instance.items,
      'payments': instance.payments,
    };

_BackupRetiredId _$BackupRetiredIdFromJson(Map<String, dynamic> json) =>
    _BackupRetiredId(
      kind: json['kind'] as String,
      displayId: json['displayId'] as String,
      retiredAt: json['retiredAt'],
    );

Map<String, dynamic> _$BackupRetiredIdToJson(_BackupRetiredId instance) =>
    <String, dynamic>{
      'kind': instance.kind,
      'displayId': instance.displayId,
      'retiredAt': instance.retiredAt,
    };

_BackupAuditEntry _$BackupAuditEntryFromJson(Map<String, dynamic> json) =>
    _BackupAuditEntry(
      id: json['id'] as String?,
      entityKind: json['entityKind'] as String,
      entityId: json['entityId'] as String,
      recordDisplayId: json['recordDisplayId'] as String,
      action: json['action'] as String,
      changedAt: json['changedAt'],
      oldValue: json['oldValue'] as String?,
      newValue: json['newValue'] as String?,
      prevHash: json['prevHash'] as String?,
      hash: json['hash'] as String?,
    );

Map<String, dynamic> _$BackupAuditEntryToJson(_BackupAuditEntry instance) =>
    <String, dynamic>{
      'id': instance.id,
      'entityKind': instance.entityKind,
      'entityId': instance.entityId,
      'recordDisplayId': instance.recordDisplayId,
      'action': instance.action,
      'changedAt': instance.changedAt,
      'oldValue': instance.oldValue,
      'newValue': instance.newValue,
      'prevHash': instance.prevHash,
      'hash': instance.hash,
    };

_BackupManifest _$BackupManifestFromJson(Map<String, dynamic> json) =>
    _BackupManifest(
      borrowerCount: (json['borrowerCount'] as num).toInt(),
      lenderCount: (json['lenderCount'] as num).toInt(),
      recordCount: (json['recordCount'] as num).toInt(),
      itemCount: (json['itemCount'] as num).toInt(),
      itemImageCount: (json['itemImageCount'] as num).toInt(),
      paymentCount: (json['paymentCount'] as num).toInt(),
      advanceCount: (json['advanceCount'] as num?)?.toInt(),
      auditCount: (json['auditCount'] as num).toInt(),
      retiredIdCount: (json['retiredIdCount'] as num).toInt(),
      principalSumPaise: (json['principalSumPaise'] as num).toInt(),
      advanceAmountSumPaise: (json['advanceAmountSumPaise'] as num?)?.toInt(),
      paymentAmountSumPaise: (json['paymentAmountSumPaise'] as num).toInt(),
      interestPaidSumPaise: (json['interestPaidSumPaise'] as num).toInt(),
      dataRevision: (json['dataRevision'] as num).toInt(),
      payloadSha256: json['payloadSha256'] as String,
    );

Map<String, dynamic> _$BackupManifestToJson(_BackupManifest instance) =>
    <String, dynamic>{
      'borrowerCount': instance.borrowerCount,
      'lenderCount': instance.lenderCount,
      'recordCount': instance.recordCount,
      'itemCount': instance.itemCount,
      'itemImageCount': instance.itemImageCount,
      'paymentCount': instance.paymentCount,
      'advanceCount': instance.advanceCount,
      'auditCount': instance.auditCount,
      'retiredIdCount': instance.retiredIdCount,
      'principalSumPaise': instance.principalSumPaise,
      'advanceAmountSumPaise': instance.advanceAmountSumPaise,
      'paymentAmountSumPaise': instance.paymentAmountSumPaise,
      'interestPaidSumPaise': instance.interestPaidSumPaise,
      'dataRevision': instance.dataRevision,
      'payloadSha256': instance.payloadSha256,
    };

_BackupWrapper _$BackupWrapperFromJson(Map<String, dynamic> json) =>
    _BackupWrapper(
      backupVersion: json['backupVersion'] as String?,
      exportedAt: json['exportedAt'] as String?,
      settings: json['settings'] == null
          ? null
          : BackupSettings.fromJson(json['settings'] as Map<String, dynamic>),
      itemRates: (json['itemRates'] as List<dynamic>?)
          ?.map((e) => BackupItemRate.fromJson(e as Map<String, dynamic>))
          .toList(),
      borrowers:
          (json['borrowers'] as List<dynamic>?)
              ?.map((e) => BackupBorrower.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const <BackupBorrower>[],
      lenders: (json['lenders'] as List<dynamic>?)
          ?.map((e) => BackupLender.fromJson(e as Map<String, dynamic>))
          .toList(),
      records:
          (json['records'] as List<dynamic>?)
              ?.map((e) => BackupRecord.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const <BackupRecord>[],
      advances:
          (json['advances'] as List<dynamic>?)
              ?.map((e) => BackupAdvance.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const <BackupAdvance>[],
      retiredIds:
          (json['retiredIds'] as List<dynamic>?)
              ?.map((e) => BackupRetiredId.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const <BackupRetiredId>[],
      auditLog: (json['auditLog'] as List<dynamic>?)
          ?.map((e) => BackupAuditEntry.fromJson(e as Map<String, dynamic>))
          .toList(),
      manifest: json['manifest'] == null
          ? null
          : BackupManifest.fromJson(json['manifest'] as Map<String, dynamic>),
    );

Map<String, dynamic> _$BackupWrapperToJson(_BackupWrapper instance) =>
    <String, dynamic>{
      'backupVersion': instance.backupVersion,
      'exportedAt': instance.exportedAt,
      'settings': instance.settings,
      'itemRates': instance.itemRates,
      'borrowers': instance.borrowers,
      'lenders': instance.lenders,
      'records': instance.records,
      'advances': instance.advances,
      'retiredIds': instance.retiredIds,
      'auditLog': instance.auditLog,
      'manifest': instance.manifest,
    };
