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

/// Maps Drift rows to clean domain models and performs §1.1 hard-cap validation (§4).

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
    notes: row.notes,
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

LedgerRecord recordFromRows({
  required drift_db.Record row,
  required List<domain_item.LedgerItem> items,
  required List<domain_payment.Payment> payments,
}) {
  return LedgerRecord(
    id: row.id,
    transactionId: row.transactionId,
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
    lastBackupAt: row.lastBackupAt,
    dataRevision: row.dataRevision,
    backedUpRevision: row.backedUpRevision,
    lastBackupError: row.lastBackupError,
    autoBackupEnabled: row.autoBackupEnabled,
    restoreToken: row.restoreToken,
    backupFolder: row.backupFolder,
    appLockEnabled: row.appLockEnabled,
    lockTimeoutMinutes: row.lockTimeoutMinutes,
    notificationDetail: row.notificationDetail,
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
  );
}

/// Validates record party invariants (Gate 19) and §1.1 hard caps on [RecordDraft] and [ItemDraft] items.
void validateRecordAndItems(RecordDraft draft, List<ItemDraft> items) {
  final hasBorrower =
      draft.borrowerId != null && draft.borrowerId!.trim().isNotEmpty;
  final hasLender =
      draft.lenderId != null && draft.lenderId!.trim().isNotEmpty;

  // G.6 Gate 19: Saving a Borrower record without borrowerId, a Lender record without lenderId,
  // or a record carrying both MUST throw ArgumentError.
  if (hasBorrower && hasLender) {
    throw ArgumentError(
      'Record cannot carry both borrowerId and lenderId',
    );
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
      'Principal must be greater than 0 and at most ₹100 crore',
      field: 'principalAmount',
    );
  }
  if (draft.interestRate < 0 ||
      draft.interestRate > LedgerCaps.maxInterestRateBp) {
    throw const DomainValidationException(
      'Interest rate must be between 0% and 100% per month (10,000 bp)',
      field: 'interestRate',
    );
  }
  if (draft.endDate != null) {
    if (draft.endDate! < draft.startDate) {
      throw const DomainValidationException(
        'End date cannot be before start date',
        field: 'endDate',
      );
    }
    final span = getMonthsBetween(draft.startDate, draft.endDate!);
    if (span > LedgerCaps.maxLoanMonths) {
      throw const DomainValidationException(
        'Loan span cannot exceed 600 months',
        field: 'endDate',
      );
    }
  }

  for (final item in items) {
    if (item.name.trim().isEmpty) {
      throw const DomainValidationException(
        'Item name cannot be empty',
        field: 'item.name',
      );
    }
    if (item.itemCategory.trim().isEmpty) {
      throw const DomainValidationException(
        'Item category cannot be empty',
        field: 'item.itemCategory',
      );
    }
    if (item.weightMg <= 0 || item.weightMg > LedgerCaps.maxItemWeightMg) {
      throw const DomainValidationException(
        'Item weight must be > 0 and at most 10 kg (10,000,000 mg)',
        field: 'item.weightMg',
      );
    }
    if (item.purityBp <= 0 || item.purityBp > 10000) {
      throw const DomainValidationException(
        'Item purity must be > 0% and at most 100%',
        field: 'item.purityBp',
      );
    }
    if (item.rate < Money.zero ||
        item.rate.paise > LedgerCaps.maxItemRatePerGramPaise) {
      throw const DomainValidationException(
        'Item rate must be between ₹0 and ₹1,00,000 per gram',
        field: 'item.rate',
      );
    }
    if (item.lendPercentageBp < 0 || item.lendPercentageBp > 10000) {
      throw const DomainValidationException(
        'Lend percentage must be between 0% and 100%',
        field: 'item.lendPercentageBp',
      );
    }
    if (item.photos.length > PhotoCaps.maxPhotosPerCollateralItem) {
      throw const DomainValidationException(
        PhotoCaps.errorMaxPhotosPerItem,
        field: 'item.photos',
      );
    }
  }
}

/// Validates §1.1 & D35 rules on [domain_risk.ItemRate].
void validateMarketRate(domain_risk.ItemRate rate) {
  if (rate.itemCategory.trim().isEmpty) {
    throw const DomainValidationException(
      'Rate category cannot be empty',
      field: 'itemCategory',
    );
  }
  if (rate.ratePerUnit <= Money.zero ||
      rate.ratePerUnit.paise > LedgerCaps.maxItemRatePerGramPaise) {
    throw const DomainValidationException(
      'Market rate must be greater than ₹0 and at most ₹1,00,000 per gram',
      field: 'ratePerUnit',
    );
  }
}

/// Computes diff of payment splits when `reallocatePayments()` changes existing allocations.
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
