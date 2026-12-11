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

/// Sealed class representing Collection Alerts (§3.4).
sealed class CollectionAlert {
  const CollectionAlert();

  LedgerRecord get record;
}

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

/// Sealed class representing accrual-basis profit on a linked Lender record (§3.4).
sealed class ProfitState {
  const ProfitState();
}

class InterimProfit extends ProfitState {
  const InterimProfit(this.amount);

  final Money amount;

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is InterimProfit && other.amount == amount;

  @override
  int get hashCode => amount.hashCode;
}

class NetProfit extends ProfitState {
  const NetProfit(this.amount);

  final Money amount;

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is NetProfit && other.amount == amount;

  @override
  int get hashCode => amount.hashCode;
}

class NoProfit extends ProfitState {
  const NoProfit();

  @override
  bool operator ==(Object other) => identical(this, other) || other is NoProfit;

  @override
  int get hashCode => 0;
}

/// Record Risk evaluation for active Borrower records (§3.3).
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
  final int riskGroup; // 1..5

  bool get hasCollateral => record.items.isNotEmpty;

  bool get collateralDrop =>
      hasCollateral &&
      currentCollateralValue != null &&
      currentCollateralValue! <= totalDue;

  bool get overshoot =>
      hasCollateral && projectedOutstanding >= itemValueAtLending;

  bool get atRisk => collateralDrop || overshoot;
}
