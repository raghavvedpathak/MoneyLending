/// Derived item custody metadata for [RecordDetailScreen] chips (§Step 6.1, never stored).
class ActivePledgeHolding {
  final String itemId;
  final String holdingRecordId;
  final String holdingTransactionId;
  final String holdingPartyName;

  const ActivePledgeHolding({
    required this.itemId,
    required this.holdingRecordId,
    required this.holdingTransactionId,
    required this.holdingPartyName,
  });
}

/// Resolved source origin for a copied item on a Lender record (§Step 6.1).
class RepledgedSourceInfo {
  final String itemId;
  final String sourceItemId;
  final String sourceRecordId;
  final String sourceTransactionId;
  final String borrowerName;

  const RepledgedSourceInfo({
    required this.itemId,
    required this.sourceItemId,
    required this.sourceRecordId,
    required this.sourceTransactionId,
    required this.borrowerName,
  });
}

/// Combined derived custody lookup for one [LedgerRecord].
class RecordCustodyInfo {
  final Map<String, ActivePledgeHolding> activeHoldingsByItemId;
  final Map<String, RepledgedSourceInfo> repledgedSourcesByItemId;

  const RecordCustodyInfo({
    this.activeHoldingsByItemId = const {},
    this.repledgedSourcesByItemId = const {},
  });

  static const RecordCustodyInfo empty = RecordCustodyInfo();
}
