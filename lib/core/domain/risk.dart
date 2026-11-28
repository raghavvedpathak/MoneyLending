import 'date_only.dart';
import '../engine/ledger_engine.dart';
import 'financials.dart';
import 'ledger_record.dart';

/// Item market rate model.
class ItemRate {
  final String id;
  final String itemCategory;
  final Money ratePerUnit;
  final DateOnly effectiveDate;
  final int updatedAt;

  const ItemRate({
    required this.id,
    required this.itemCategory,
    required this.ratePerUnit,
    required this.effectiveDate,
    required this.updatedAt,
  });
}

/// Sealed class representing Collection Alerts (§3.4, v1-37, R4).
/// Use class names in code, not COLLATERAL_DROP style labels.
sealed class CollectionAlert {
  LedgerRecord get record;
  const CollectionAlert();
}

class CollateralDrop extends CollectionAlert {
  @override
  final LedgerRecord record;
  final Money currentCollateralValue;
  final Money totalDue;

  const CollateralDrop(this.record, this.currentCollateralValue, this.totalDue);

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
  @override
  final LedgerRecord record;
  final Money projectedOutstanding;
  final Money itemValueAtLending;

  const OvershootWarning(this.record, this.projectedOutstanding, this.itemValueAtLending);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is OvershootWarning &&
          other.record.id == record.id &&
          other.projectedOutstanding == projectedOutstanding &&
          other.itemValueAtLending == itemValueAtLending;

  @override
  int get hashCode => Object.hash(record.id, projectedOutstanding, itemValueAtLending);
}

class RateMissing extends CollectionAlert {
  @override
  final LedgerRecord record;
  final String itemCategory;

  const RateMissing(this.record, this.itemCategory);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RateMissing &&
          other.record.id == record.id &&
          other.itemCategory == itemCategory;

  @override
  int get hashCode => Object.hash(record.id, itemCategory);
}

/// Sealed class representing Profit on a re-pledged loan.
sealed class ProfitState {
  const ProfitState();
}

class InterimProfit extends ProfitState {
  final Money amount;
  const InterimProfit(this.amount);

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is InterimProfit && other.amount == amount;

  @override
  int get hashCode => amount.hashCode;
}

class NetProfit extends ProfitState {
  final Money amount;
  const NetProfit(this.amount);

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

/// Record Risk evaluation for active borrower records (§3.3).
class RecordRisk {
  final LedgerRecord record;
  final Money? currentCollateralValue; // null when any category has no usable rate or no items
  final List<String> missingRateCategories;
  final Money totalDue;
  final Money projectedOutstanding;
  final Money itemValueAtLending;
  final Financials financials;
  final CollectionAlert? alert;
  final int riskGroup; // 1 to 5 for five-group sorting

  const RecordRisk({
    required this.record,
    this.currentCollateralValue,
    required this.missingRateCategories,
    required this.totalDue,
    required this.projectedOutstanding,
    required this.itemValueAtLending,
    required this.financials,
    this.alert,
    required this.riskGroup,
  });

  /// Derived: hasCollateral = items not empty
  bool get hasCollateral => record.items.isNotEmpty;

  /// Derived: collateralDrop = hasCollateral and value not null and value <= totalDue
  bool get collateralDrop =>
      hasCollateral &&
      currentCollateralValue != null &&
      currentCollateralValue! <= totalDue;

  /// Derived: overshoot = hasCollateral and projectedOutstanding >= itemValueAtLending
  bool get overshoot =>
      hasCollateral && projectedOutstanding >= itemValueAtLending;

  /// Derived: atRisk = collateralDrop or overshoot
  bool get atRisk => collateralDrop || overshoot;

  /// All collection alerts applicable to this record (§3.4).
  List<CollectionAlert> get alerts {
    final result = <CollectionAlert>[];
    if (overshoot) {
      result.add(OvershootWarning(
        record,
        projectedOutstanding,
        itemValueAtLending,
      ));
    }
    if (collateralDrop && currentCollateralValue != null) {
      result.add(CollateralDrop(
        record,
        currentCollateralValue!,
        totalDue,
      ));
    }
    if (missingRateCategories.isNotEmpty) {
      for (final cat in missingRateCategories) {
        result.add(RateMissing(record, cat));
      }
    }
    return result;
  }
}
