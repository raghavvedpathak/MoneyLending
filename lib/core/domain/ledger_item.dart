import '../engine/ledger_engine.dart';
import 'party.dart';

/// §3 Collateral item domain model.
///
/// Note: No arithmetic on the model itself; the engine computes fine weight,
/// item value, lendable amount, etc. (R618-5).
class LedgerItem {
  final String id;
  final String recordId;
  final String name;
  final String itemCategory;
  final String? description;
  final int weightMg;
  final int purityBp;
  final Money rate;
  final Money itemValue;
  final int lendPercentageBp;
  final Money lendableAmount;
  final String? sourceItemId;
  final List<ItemImage> images;

  const LedgerItem({
    required this.id,
    required this.recordId,
    required this.name,
    required this.itemCategory,
    this.description,
    required this.weightMg,
    required this.purityBp,
    required this.rate,
    required this.itemValue,
    required this.lendPercentageBp,
    required this.lendableAmount,
    this.sourceItemId,
    this.images = const [],
  });

  LedgerItem copyWith({
    String? id,
    String? recordId,
    String? name,
    String? itemCategory,
    String? description,
    int? weightMg,
    int? purityBp,
    Money? rate,
    Money? itemValue,
    int? lendPercentageBp,
    Money? lendableAmount,
    String? sourceItemId,
    List<ItemImage>? images,
  }) {
    return LedgerItem(
      id: id ?? this.id,
      recordId: recordId ?? this.recordId,
      name: name ?? this.name,
      itemCategory: itemCategory ?? this.itemCategory,
      description: description ?? this.description,
      weightMg: weightMg ?? this.weightMg,
      purityBp: purityBp ?? this.purityBp,
      rate: rate ?? this.rate,
      itemValue: itemValue ?? this.itemValue,
      lendPercentageBp: lendPercentageBp ?? this.lendPercentageBp,
      lendableAmount: lendableAmount ?? this.lendableAmount,
      sourceItemId: sourceItemId ?? this.sourceItemId,
      images: images ?? this.images,
    );
  }
}
