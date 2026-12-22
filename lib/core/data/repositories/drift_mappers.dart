import '../../domain/advance.dart';
import '../../domain/app_settings.dart';
import '../../domain/audit_entry.dart';
import '../../domain/caps.dart';
import '../../domain/date_only.dart';
import '../../domain/exceptions.dart';
import '../../domain/ledger_item.dart' as domain_item;
import '../../domain/ledger_record.dart';
import '../../domain/party.dart' as domain_party;
import '../../domain/payment.dart' as domain_payment;
import '../../domain/record_draft.dart';
import '../../domain/risk.dart' as domain_risk;
import '../../engine/ledger_engine.dart';
import '../database/database.dart' as drift_db;

/// Trims an optional phone or text field and turns blank/whitespace into `null` (D63, D67).
String? normalizeOptionalText(String? raw) {
  if (raw == null) return null;
  final trimmed = raw.trim();
  return trimmed.isEmpty ? null : trimmed;
}

domain_party.Borrower borrowerFromRow(drift_db.Borrower row) {
  return domain_party.Borrower(
    id: row.id,
    displayId: row.displayId,
    name: row.name,
    phone: row.phone,
    address: row.address,
    photoFile: row.photoFile,
    createdAt: row.createdAt,
    updatedAt: row.updatedAt,
  );
}

domain_party.Lender lenderFromRow(drift_db.Lender row) {
  return domain_party.Lender(
    id: row.id,
    displayId: row.displayId,
    lenderType: row.lenderType,
    name: row.name,
    phone: row.phone,
    institutionDetails: row.institutionDetails,
    createdAt: row.createdAt,
    updatedAt: row.updatedAt,
  );
}

domain_party.ItemImage itemImageFromRow(drift_db.ItemImage row) {
  return domain_party.ItemImage(
    id: row.id,
    itemId: row.itemId,
    file: row.file,
    createdAt: row.createdAt,
    sortOrder: row.sortOrder,
  );
}

domain_item.LedgerItem ledgerItemFromRow(
  drift_db.LedgerItem row,
  List<domain_party.ItemImage> images,
) {
  return domain_item.LedgerItem(
    id: row.id,
    recordId: row.recordId,
    name: row.name,
    itemCategory: row.itemCategory,
    description: row.description,
    weightMg: row.weight,
    purityBp: row.purity,
    rate: row.rate,
    itemValue: row.itemValue,
    lendPercentageBp: row.lendPercentage,
    lendableAmount: row.lendableAmount,
    sourceItemId: row.sourceItemId,
    sortOrder: row.sortOrder,
    images: images,
  );
}

domain_payment.Payment paymentFromRow(drift_db.Payment row) {
  return domain_payment.Payment(
    id: row.id,
    recordId: row.recordId,
    amount: row.amount,
    date: row.date,
    notes: row.notes,
    interestPaid: row.interestPaid,
    principalPaid: row.principalPaid,
    paymentId: row.paymentId,
  );
}

Advance advanceFromRow(drift_db.Advance row) {
  return Advance(
    id: row.id,
    recordId: row.recordId,
    advanceId: row.advanceId,
    amount: row.amount,
    date: row.date,
    notes: row.notes,
    createdAt: row.createdAt,
  );
}

LedgerRecord recordFromRows({
  required drift_db.Record row,
  required List<domain_item.LedgerItem> items,
  required List<domain_payment.Payment> payments,
  List<Advance> advances = const [],
}) {
  return LedgerRecord(
    id: row.id,
    transactionId: row.transactionId,
    txnSeq: row.txnSeq,
    type: row.type,
    borrowerId: row.borrowerId,
    lenderId: row.lenderId,
    startDate: row.startDate,
    principalAmount: row.principalAmount,
    interestRate: row.interestRate,
    endDate: row.endDate,
    status: row.status,
    settledDate: row.settledDate,
    calculatedInterest: row.calculatedInterest,
    linkedRecordId: row.linkedRecordId,
    createdAt: row.createdAt,
    updatedAt: row.updatedAt,
    items: items,
    payments: payments,
    advances: advances,
  );
}

domain_risk.ItemRate itemRateFromRow(drift_db.ItemRate row) {
  return domain_risk.ItemRate(
    id: row.id,
    itemCategory: row.itemCategory,
    ratePerUnit: row.ratePerUnit,
    effectiveDate: row.effectiveDate,
    updatedAt: row.updatedAt,
  );
}

AppSettings settingsFromRow(drift_db.Setting row) {
  return AppSettings(
    id: row.id,
    name: row.name,
    phone: row.phone,
    address: row.address,
    defaultInterestRate: row.defaultInterestRate,
    defaultItemCategory: row.defaultItemCategory.trim().isEmpty
        ? defaultBuiltInItemCategory
        : row.defaultItemCategory,
    lastBackupAt: row.lastBackupAt,
    dataRevision: row.dataRevision,
    backedUpRevision: row.backedUpRevision,
    lastBackupError: row.lastBackupError,
    autoBackupEnabled: row.autoBackupEnabled,
    restoreToken: row.restoreToken,
    lastDataBackupFile: row.lastDataBackupFile,
    deviceTag: row.deviceTag,
    backupFolder: row.backupFolder,
    appLockEnabled: row.appLockEnabled,
    lockTimeoutMinutes: row.lockTimeoutMinutes,
    notificationDetail: row.notificationDetail,
    dbSuspect: row.dbSuspect,
    lastDataCheckAt: row.lastDataCheckAt,
    lastDataCheckIssues: row.lastDataCheckIssues,
    backupEncryptionEnabled: row.backupEncryptionEnabled,
    backupModeChosen: row.backupModeChosen,
    lockPromptDismissed: row.lockPromptDismissed,
    auditRetentionMonths: row.auditRetentionMonths,
    lastAuditPurgeMonth: row.lastAuditPurgeMonth,
  );
}

AuditEntry auditEntryFromRow(drift_db.RecordAuditData row) {
  return AuditEntry(
    id: row.id,
    entityKind: row.entityKind,
    entityId: row.entityId,
    recordDisplayId: row.recordDisplayId,
    action: row.action,
    changedAt: row.changedAt,
    oldValue: row.oldValue,
    newValue: row.newValue,
    prevHash: row.prevHash,
    hash: row.hash,
  );
}

/// Validates record party invariants (G.6 Gate 19) and §1.1 / Step 6 hard caps.
void validateRecordAndItems(RecordDraft draft, List<ItemDraft> items) {
  final hasBorrower =
      draft.borrowerId != null && draft.borrowerId!.trim().isNotEmpty;
  final hasLender =
      draft.lenderId != null && draft.lenderId!.trim().isNotEmpty;

  if (hasBorrower && hasLender) {
    throw ArgumentError('Record cannot carry both borrowerId and lenderId');
  }
  if (draft.type.isBorrower && !hasBorrower) {
    throw ArgumentError.notNull('borrowerId');
  }
  if (draft.type.isLender && !hasLender) {
    throw ArgumentError.notNull('lenderId');
  }
  if (draft.principalAmount <= Money.zero ||
      draft.principalAmount.paise > LedgerCaps.maxPrincipalPaise) {
    throw const DomainValidationException(
      'principal_out_of_range',
      field: 'principalAmount',
    );
  }
  if (draft.interestRate < 0 ||
      draft.interestRate > LedgerCaps.maxInterestRateBp) {
    throw const DomainValidationException(
      'interest_rate_out_of_range',
      field: 'interestRate',
    );
  }
  if (draft.endDate != null) {
    if (draft.endDate! < draft.startDate) {
      throw const DomainValidationException(
        'end_date_before_start',
        field: 'endDate',
      );
    }
    final span = getMonthsBetween(draft.startDate, draft.endDate!);
    if (span > LedgerCaps.maxLoanMonths) {
      throw const DomainValidationException(
        'loan_span_exceeds_600_months',
        field: 'endDate',
      );
    }
  }

  for (final item in items) {
    final trimmedName = item.name.trim();
    if (trimmedName.isEmpty || trimmedName.length > 60) {
      throw const DomainValidationException(
        'item_name_invalid',
        field: 'item.name',
      );
    }
    if (item.description != null && item.description!.trim().length > 200) {
      throw const DomainValidationException(
        'item_description_too_long',
        field: 'item.description',
      );
    }
    if (item.itemCategory.trim().isEmpty) {
      throw const DomainValidationException(
        'item_category_empty',
        field: 'item.itemCategory',
      );
    }
    if (item.weightMg <= 0 || item.weightMg > LedgerCaps.maxItemWeightMg) {
      throw const DomainValidationException(
        'item_weight_out_of_range',
        field: 'item.weightMg',
      );
    }
    if (item.purityBp <= 0 || item.purityBp > 10000) {
      throw const DomainValidationException(
        'item_purity_out_of_range',
        field: 'item.purityBp',
      );
    }
    if (item.rate <= Money.zero ||
        item.rate.paise > LedgerCaps.maxItemRatePerGramPaise) {
      throw const DomainValidationException(
        'item_rate_out_of_range',
        field: 'item.rate',
      );
    }
    if (item.lendPercentageBp <= 0 || item.lendPercentageBp > 10000) {
      throw const DomainValidationException(
        'item_lend_percentage_out_of_range',
        field: 'item.lendPercentageBp',
      );
    }
    if (item.photos.length > PhotoCaps.maxPhotosPerCollateralItem) {
      throw const DomainValidationException(
        'item_photos_limit_exceeded',
        field: 'item.photos',
      );
    }
  }
}

/// Validates §1.1, D35, and D68 rules on [domain_risk.ItemRate].
/// Throws [InvalidRateException] when rate is `<= 0` or `> ₹1,00,000.00/g` (D68).
void validateMarketRate(domain_risk.ItemRate rate) {
  if (rate.itemCategory.trim().isEmpty) {
    throw const DomainValidationException(
      'item_category_empty',
      field: 'itemCategory',
    );
  }
  if (rate.ratePerUnit <= Money.zero ||
      rate.ratePerUnit.paise > LedgerCaps.maxItemRatePerGramPaise) {
    throw InvalidRateException(rate.ratePerUnit);
  }
}

/// Computes diff of payment splits when `reallocatePayments()` changes allocations.
({
  List<Map<String, dynamic>> oldSplits,
  List<Map<String, dynamic>> newSplits,
})? computeSplitDiff(
  List<domain_payment.Payment> before,
  List<domain_payment.Payment> after,
) {
  final oldById = {for (final p in before) p.id: p};
  final oldDiff = <Map<String, dynamic>>[];
  final newDiff = <Map<String, dynamic>>[];

  for (final newP in after) {
    final oldP = oldById[newP.id];
    if (oldP == null) continue;
    if (oldP.interestPaid != newP.interestPaid ||
        oldP.principalPaid != newP.principalPaid) {
      oldDiff.add({
        'paymentId': oldP.paymentId,
        'interestPaid': oldP.interestPaid.paise,
        'principalPaid': oldP.principalPaid.paise,
      });
      newDiff.add({
        'paymentId': newP.paymentId,
        'interestPaid': newP.interestPaid.paise,
        'principalPaid': newP.principalPaid.paise,
      });
    }
  }

  if (oldDiff.isEmpty) return null;
  return (oldSplits: oldDiff, newSplits: newDiff);
}

DateOnly dateOnlyFromLocalNow(DateTime localNow) {
  return DateOnly(localNow.year, localNow.month, localNow.day);
}
