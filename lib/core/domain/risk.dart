import 'date_only.dart';
import 'financials.dart';
import 'ledger_record.dart';
import 'money.dart';

/// Item market rate model (Step 3).
class ItemRate {
  const ItemRate({
    required this.id,
    required this.itemCategory,
    required this.ratePerUnit,
    required this.effectiveDate,
    required this.updatedAt,
  });

  final String id;
  final String itemCategory;
  final Money ratePerUnit;
  final DateOnly effectiveDate;
  final int updatedAt;
}

/// Category entry with its current market rate, if set (Step 4, D81).
/// Built-in categories (`Gold`, `Silver`) appear first even when `rate` is null.
class ItemCategoryRate {
  const ItemCategoryRate({
    required this.category,
    this.rate,
  });

  final String category;
  final ItemRate? rate;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ItemCategoryRate &&
          other.category == category &&
          other.rate?.id == rate?.id &&
          other.rate?.ratePerUnit == rate?.ratePerUnit &&
          other.rate?.effectiveDate == rate?.effectiveDate;

  @override
  int get hashCode =>
      Object.hash(category, rate?.id, rate?.ratePerUnit, rate?.effectiveDate);
}

/// Sealed class representing accrual-basis deal profit on a linked Lender record (§3.4, D74).
sealed class ProfitState {
  const ProfitState();
}

class InterimProfit extends ProfitState {
  const InterimProfit(this.amount, {this.lenderRecordCount = 1});

  final Money amount;
  final int lenderRecordCount;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is InterimProfit &&
          other.amount == amount &&
          other.lenderRecordCount == lenderRecordCount;

  @override
  int get hashCode => Object.hash(amount, lenderRecordCount);
}

class NetProfit extends ProfitState {
  const NetProfit(this.amount, {this.lenderRecordCount = 1});

  final Money amount;
  final int lenderRecordCount;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is NetProfit &&
          other.amount == amount &&
          other.lenderRecordCount == lenderRecordCount;

  @override
  int get hashCode => Object.hash(amount, lenderRecordCount);
}

class NoProfit extends ProfitState {
  const NoProfit();

  @override
  bool operator ==(Object other) => identical(this, other) || other is NoProfit;

  @override
  int get hashCode => 0;
}

/// Removed in Rev 6.30 D80 (Dashboard alert cards & lending-time overshoot removed).
/// Kept temporarily so existing callers compile until cleaned up in Phases 3 & 6.
@Deprecated('Removed in Rev 6.30 D80 — delete after Phases 3 & 6 cleanup')
sealed class CollectionAlert {
  const CollectionAlert();

  LedgerRecord get record;
}

@Deprecated('Removed in Rev 6.30 D80 — delete after Phases 3 & 6 cleanup')
class CollateralDrop extends CollectionAlert {
  const CollateralDrop(this.record, this.currentCollateralValue, this.totalDue);

  @override
  final LedgerRecord record;
  final Money currentCollateralValue;
  final Money totalDue;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CollateralDrop &&
          other.record.id == record.id &&
          other.currentCollateralValue == currentCollateralValue &&
          other.totalDue == totalDue;

  @override
  int get hashCode => Object.hash(record.id, currentCollateralValue, totalDue);
}

@Deprecated('Removed in Rev 6.30 D80 — delete after Phases 3 & 6 cleanup')
class OvershootWarning extends CollectionAlert {
  const OvershootWarning(
    this.record,
    this.projectedOutstanding,
    this.itemValueAtLending,
  );

  @override
  final LedgerRecord record;
  final Money projectedOutstanding;
  final Money itemValueAtLending;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is OvershootWarning &&
          other.record.id == record.id &&
          other.projectedOutstanding == projectedOutstanding &&
          other.itemValueAtLending == itemValueAtLending;

  @override
  int get hashCode =>
      Object.hash(record.id, projectedOutstanding, itemValueAtLending);
}

@Deprecated('Removed in Rev 6.30 D80 — delete after Phases 3 & 6 cleanup')
class RateMissing extends CollectionAlert {
  const RateMissing(this.record, this.itemCategory);

  @override
  final LedgerRecord record;
  final String itemCategory;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RateMissing &&
          other.record.id == record.id &&
          other.itemCategory == itemCategory;

  @override
  int get hashCode => Object.hash(record.id, itemCategory);
}

@Deprecated('Removed in Rev 6.30 D80 — delete after Phases 3 & 6 cleanup')
class RecordRisk {
  const RecordRisk({
    required this.record,
    required this.missingRateCategories,
    required this.totalDue,
    required this.projectedOutstanding,
    required this.itemValueAtLending,
    required this.financials,
    required this.riskGroup,
    this.currentCollateralValue,
    this.alert,
  });

  final LedgerRecord record;
  final Money? currentCollateralValue;
  final List<String> missingRateCategories;
  final Money totalDue;
  final Money projectedOutstanding;
  final Money itemValueAtLending;
  final Financials financials;
  final CollectionAlert? alert;
  final int riskGroup;

  bool get hasCollateral => record.items.isNotEmpty;

  bool get collateralDrop =>
      hasCollateral &&
      currentCollateralValue != null &&
      currentCollateralValue! <= totalDue;

  bool get overshoot =>
      hasCollateral && projectedOutstanding >= itemValueAtLending;

  bool get atRisk => collateralDrop || overshoot;
}
