import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:synchronized/synchronized.dart';

import '../../clock/clock.dart';
import '../../domain/caps.dart';
import '../../domain/custody.dart';
import '../../domain/date_only.dart';
import '../../domain/enums.dart';
import '../../domain/exceptions.dart';
import '../../domain/ledger_item.dart' as domain;
import '../../domain/ledger_record.dart';
import '../../domain/party.dart' as domain_party;
import '../../domain/party_option.dart';
import '../../domain/payment.dart' as domain;
import '../../domain/photo_store.dart';
import '../../domain/record_draft.dart';
import '../../domain/record_type.dart';
import '../../domain/repositories.dart';
import '../../domain/retired_id.dart';
import '../../engine/ledger_engine.dart';
import '../database/database.dart';
import 'drift_mappers.dart';

class _ResolvedItemDraft {
  final String itemId;
  final ItemDraft draft;
  final List<_ResolvedPhoto> photos;

  const _ResolvedItemDraft({
    required this.itemId,
    required this.draft,
    required this.photos,
  });
}

class _ResolvedPhoto {
  final String id;
  final String relativePath;
  final int createdAt;

  const _ResolvedPhoto({
    required this.id,
    required this.relativePath,
    required this.createdAt,
  });
}

/// Drift implementation of [RecordRepository] (§4).
class DriftRecordRepository implements RecordRepository {
  final AppDatabase db;
  final PhotoStore? photoStore;
  final Lock _insertLock;
  @visibleForTesting
  final void Function(int itemIndex)? debugOnInsertItem;

  DriftRecordRepository(
    this.db, {
    this.photoStore,
    Lock? insertLock,
    @visibleForTesting this.debugOnInsertItem,
  }) : _insertLock = insertLock ?? Lock();

  // ==========================================================================
  // QUERIES & MULTI-TABLE STREAMS
  // ==========================================================================

  Future<List<LedgerRecord>> _loadFullRecords({
    RecordStatus? status,
    RecordType? type,
    String? borrowerId,
    String? lenderId,
    String? linkedRecordId,
    String? recordId,
  }) async {
    final recQuery = db.select(db.records);
    if (status != null) {
      recQuery.where((r) => r.status.equalsValue(status));
    }
    if (type != null) {
      recQuery.where((r) => r.type.equalsValue(type));
    }
    if (borrowerId != null) {
      recQuery.where((r) => r.borrowerId.equals(borrowerId));
    }
    if (lenderId != null) {
      recQuery.where((r) => r.lenderId.equals(lenderId));
    }
    if (linkedRecordId != null) {
      recQuery.where((r) => r.linkedRecordId.equals(linkedRecordId));
    }
    if (recordId != null) {
      recQuery.where((r) => r.id.equals(recordId));
    }

    final recordRows = await recQuery.get();
    if (recordRows.isEmpty) return const [];

    final List<LedgerItem> itemRows;
    final List<ItemImage> imageRows;
    final List<Payment> paymentRows;

    if (recordId != null) {
      itemRows = await (db.select(db.ledgerItems)
            ..where((i) => i.recordId.equals(recordId)))
          .get();
      final itemIds = itemRows.map((i) => i.id).toList();
      imageRows = itemIds.isEmpty
          ? const []
          : await (db.select(db.itemImages)
                ..where((img) => img.itemId.isIn(itemIds))
                ..orderBy([(img) => OrderingTerm.asc(img.sortOrder)]))
              .get();
      paymentRows = await (db.select(db.payments)
            ..where((p) => p.recordId.equals(recordId)))
          .get();
    } else if (recordRows.length <= 400 &&
        (borrowerId != null || lenderId != null || linkedRecordId != null)) {
      final recIds = recordRows.map((r) => r.id).toList();
      itemRows = await (db.select(db.ledgerItems)
            ..where((i) => i.recordId.isIn(recIds)))
          .get();
      final itemIds = itemRows.map((i) => i.id).toList();
      imageRows = (itemIds.isEmpty || itemIds.length > 400)
          ? await (db.select(db.itemImages)
                ..orderBy([(img) => OrderingTerm.asc(img.sortOrder)]))
              .get()
          : await (db.select(db.itemImages)
                ..where((img) => img.itemId.isIn(itemIds))
                ..orderBy([(img) => OrderingTerm.asc(img.sortOrder)]))
              .get();
      paymentRows = await (db.select(db.payments)
            ..where((p) => p.recordId.isIn(recIds)))
          .get();
    } else if (status != null || type != null) {
      // Filter child rows on the server by matching record IDs (avoids scanning settled child rows)
      final matchingRecIds = db.selectOnly(db.records)
        ..addColumns([db.records.id]);
      if (status != null) {
        matchingRecIds.where(db.records.status.equalsValue(status));
      }
      if (type != null) {
        matchingRecIds.where(db.records.type.equalsValue(type));
      }
      final imageJoin = db.select(db.itemImages).join([
        innerJoin(db.ledgerItems, db.ledgerItems.id.equalsExp(db.itemImages.itemId)),
        innerJoin(db.records, db.records.id.equalsExp(db.ledgerItems.recordId)),
      ]);
      if (status != null) {
        imageJoin.where(db.records.status.equalsValue(status));
      }
      if (type != null) {
        imageJoin.where(db.records.type.equalsValue(type));
      }
      imageJoin.orderBy([
        OrderingTerm.asc(db.itemImages.sortOrder),
        OrderingTerm.asc(db.itemImages.id),
      ]);

      final childResults = await Future.wait<List<dynamic>>([
        (db.select(db.ledgerItems)
              ..where((i) => i.recordId.isInQuery(matchingRecIds)))
            .get(),
        imageJoin.map((row) => row.readTable(db.itemImages)).get(),
        (db.select(db.payments)
              ..where((p) => p.recordId.isInQuery(matchingRecIds)))
            .get(),
      ]);
      itemRows = childResults[0].cast<LedgerItem>();
      imageRows = childResults[1].cast<ItemImage>();
      paymentRows = childResults[2].cast<Payment>();
    } else {
      // Load child tables in 3 flat queries (avoids SQLite 999 parameter limit on large DBs)
      final childResults = await Future.wait<List<dynamic>>([
        db.select(db.ledgerItems).get(),
        (db.select(db.itemImages)
              ..orderBy([
                (img) => OrderingTerm.asc(img.sortOrder),
                (img) => OrderingTerm.asc(img.id),
              ]))
            .get(),
        db.select(db.payments).get(),
      ]);
      itemRows = childResults[0].cast<LedgerItem>();
      imageRows = childResults[1].cast<ItemImage>();
      paymentRows = childResults[2].cast<Payment>();
    }

    final imagesByItemId = <String, List<domain_party.ItemImage>>{};
    for (final img in imageRows) {
      imagesByItemId
          .putIfAbsent(img.itemId, () => [])
          .add(itemImageFromRow(img));
    }

    final itemsByRecordId = <String, List<domain.LedgerItem>>{};
    for (final item in itemRows) {
      final imgs = imagesByItemId[item.id] ?? const [];
      itemsByRecordId
          .putIfAbsent(item.recordId, () => [])
          .add(ledgerItemFromRow(item, imgs));
    }

    final paymentsByRecordId = <String, List<domain.Payment>>{};
    for (final pay in paymentRows) {
      paymentsByRecordId
          .putIfAbsent(pay.recordId, () => [])
          .add(paymentFromRow(pay));
    }

    final result = <({int seq, LedgerRecord record})>[];
    for (final row in recordRows) {
      final items = itemsByRecordId[row.id] ?? const [];
      final payments = paymentsByRecordId[row.id] ?? <domain.Payment>[];
      if (payments.length > 1) {
        payments.sort((a, b) {
          final dateCmp = a.date.compareTo(b.date);
          if (dateCmp != 0) return dateCmp;
          return parseNumericSequenceFromId(a.paymentId)
              .compareTo(parseNumericSequenceFromId(b.paymentId));
        });
      }
      final rec = recordFromRows(
        row: row,
        items: items,
        payments: payments,
      );
      result.add((seq: parseNumericSequenceFromId(rec.transactionId), record: rec));
    }

    // Never sort by ID text: sort chronologically by startDate, tie-break on precomputed numeric sequence
    result.sort((a, b) {
      final dateCmp = a.record.startDate.compareTo(b.record.startDate);
      if (dateCmp != 0) return dateCmp;
      return a.seq.compareTo(b.seq);
    });

    return [for (final item in result) item.record];
  }

  Stream<List<LedgerRecord>> _watchMultiTable(
    Future<List<LedgerRecord>> Function() loader,
  ) {
    return db.customSelect(
      'SELECT 1',
      readsFrom: {db.records, db.ledgerItems, db.itemImages, db.payments},
    ).watch().asyncMap((_) => loader());
  }

  @override
  Stream<List<LedgerRecord>> watchAllActiveRecords() {
    return _watchMultiTable(getAllActiveRecordsOnce);
  }

  @override
  Future<List<LedgerRecord>> getAllActiveRecordsOnce() {
    return _loadFullRecords(status: RecordStatus.active);
  }

  @override
  Stream<List<LedgerRecord>> watchAllRecords() {
    return _watchMultiTable(getAllRecordsOnce);
  }

  @override
  Future<List<LedgerRecord>> getAllRecordsOnce() {
    return _loadFullRecords();
  }

  @override
  Stream<List<LedgerRecord>> watchByBorrower(String borrowerId) {
    return _watchMultiTable(() => _loadFullRecords(borrowerId: borrowerId));
  }

  @override
  Stream<List<LedgerRecord>> watchByLender(String lenderId) {
    return _watchMultiTable(() => _loadFullRecords(lenderId: lenderId));
  }

  @override
  Stream<List<LedgerRecord>> watchActiveBorrowerRecords() {
    return _watchMultiTable(
      () => _loadFullRecords(
        status: RecordStatus.active,
        type: RecordType.borrower,
      ),
    );
  }

  @override
  Stream<LedgerRecord?> watchRecordById(String id) {
    return _watchMultiTable(() async {
      final rec = await getRecordById(id);
      return rec == null ? const [] : [rec];
    }).map((list) => list.isEmpty ? null : list.first);
  }

  @override
  Future<LedgerRecord?> getRecordById(String id) async {
    final list = await _loadFullRecords(recordId: id);
    return list.isEmpty ? null : list.first;
  }

  @override
  Future<Set<String>> getActivePledgedSourceItemIds({
    String? excludingLenderRecordId,
  }) async {
    final query = db.select(db.ledgerItems).join([
      innerJoin(db.records, db.records.id.equalsExp(db.ledgerItems.recordId)),
    ]);
    query.where(
      db.ledgerItems.sourceItemId.isNotNull() &
          db.records.type.equalsValue(RecordType.lender) &
          db.records.status.equalsValue(RecordStatus.active),
    );
    if (excludingLenderRecordId != null) {
      query.where(db.records.id.equals(excludingLenderRecordId).not());
    }
    final rows = await query.map((row) => row.readTable(db.ledgerItems)).get();
    return {
      for (final row in rows)
        if (row.sourceItemId != null && row.sourceItemId!.isNotEmpty)
          row.sourceItemId!,
    };
  }

  @override
  Future<bool> isItemPledgedOut(
    String originalItemId, {
    String? excludeRecordId,
  }) async {
    final result = await db.customSelect(
      'SELECT EXISTS('
      'SELECT 1 FROM ledger_items li '
      'INNER JOIN records r ON r.id = li.record_id '
      "WHERE li.source_item_id = ? AND r.type = 'lender' "
      "AND r.status = 'active' AND r.id <> ?"
      ') AS is_pledged',
      variables: [
        Variable.withString(originalItemId),
        Variable.withString(excludeRecordId ?? ''),
      ],
      readsFrom: {db.ledgerItems, db.records},
    ).getSingle();
    return result.read<int>('is_pledged') != 0;
  }

  @override
  Stream<RecordCustodyInfo> watchRecordCustody(String recordId) {
    return db.customSelect(
      'SELECT 1',
      readsFrom: {db.records, db.ledgerItems, db.borrowers, db.lenders},
    ).watch().asyncMap((_) => _loadRecordCustody(recordId));
  }

  Future<RecordCustodyInfo> _loadRecordCustody(String recordId) async {
    final recordRow = await (db.select(db.records)
          ..where((r) => r.id.equals(recordId)))
        .getSingleOrNull();
    if (recordRow == null) {
      return RecordCustodyInfo.empty;
    }

    final itemRows = await (db.select(db.ledgerItems)
          ..where((i) => i.recordId.equals(recordId)))
        .get();
    if (itemRows.isEmpty) {
      return RecordCustodyInfo.empty;
    }

    if (recordRow.type == RecordType.borrower) {
      final itemIds = [for (final item in itemRows) item.id];
      final pledgeQuery = db.select(db.ledgerItems).join([
        innerJoin(db.records, db.records.id.equalsExp(db.ledgerItems.recordId)),
        leftOuterJoin(
          db.lenders,
          db.lenders.id.equalsExp(db.records.lenderId),
        ),
      ])
        ..where(
          db.ledgerItems.sourceItemId.isIn(itemIds) &
              db.records.type.equalsValue(RecordType.lender) &
              db.records.status.equalsValue(RecordStatus.active),
        );
      final pledgeRows = await pledgeQuery.get();
      final activeHoldings = <String, ActivePledgeHolding>{};
      for (final row in pledgeRows) {
        final pledgedItem = row.readTable(db.ledgerItems);
        final holdingRecord = row.readTable(db.records);
        final lenderRow = row.readTableOrNull(db.lenders);
        final sourceItemId = pledgedItem.sourceItemId;
        if (sourceItemId != null && !activeHoldings.containsKey(sourceItemId)) {
          activeHoldings[sourceItemId] = ActivePledgeHolding(
            itemId: sourceItemId,
            holdingRecordId: holdingRecord.id,
            holdingTransactionId: holdingRecord.transactionId,
            holdingPartyName: lenderRow?.name ?? '',
          );
        }
      }
      return RecordCustodyInfo(activeHoldingsByItemId: activeHoldings);
    }

    final sourceItemIds = <String>[
      for (final item in itemRows)
        if (item.sourceItemId != null && item.sourceItemId!.isNotEmpty)
          item.sourceItemId!,
    ];
    if (sourceItemIds.isEmpty) {
      return RecordCustodyInfo.empty;
    }

    final sourceQuery = db.select(db.ledgerItems).join([
      innerJoin(db.records, db.records.id.equalsExp(db.ledgerItems.recordId)),
      leftOuterJoin(
        db.borrowers,
        db.borrowers.id.equalsExp(db.records.borrowerId),
      ),
    ])
      ..where(db.ledgerItems.id.isIn(sourceItemIds));
    final sourceRows = await sourceQuery.get();
    final sourceByItemId =
        <String, ({String recId, String txId, String borrower})>{};
    for (final row in sourceRows) {
      final srcItem = row.readTable(db.ledgerItems);
      final srcRecord = row.readTable(db.records);
      final borrowerRow = row.readTableOrNull(db.borrowers);
      sourceByItemId[srcItem.id] = (
        recId: srcRecord.id,
        txId: srcRecord.transactionId,
        borrower: borrowerRow?.name ?? '',
      );
    }

    final repledgedSources = <String, RepledgedSourceInfo>{};
    for (final item in itemRows) {
      final srcId = item.sourceItemId;
      if (srcId == null) continue;
      final resolved = sourceByItemId[srcId];
      if (resolved != null) {
        repledgedSources[item.id] = RepledgedSourceInfo(
          itemId: item.id,
          sourceItemId: srcId,
          sourceRecordId: resolved.recId,
          sourceTransactionId: resolved.txId,
          borrowerName: resolved.borrower,
        );
      }
    }
    return RecordCustodyInfo(repledgedSourcesByItemId: repledgedSources);
  }

  @override
  Future<List<LedgerRecord>> getLinkedLenderRecords(
    String borrowerRecordId,
  ) {
    return _loadFullRecords(
      type: RecordType.lender,
      linkedRecordId: borrowerRecordId,
    );
  }

  // ==========================================================================
  // PHOTO PREPARATION & PLEDGE CHECK HELPERS
  // ==========================================================================

  Future<
      ({
        List<_ResolvedItemDraft> resolvedItems,
        List<String> newlyCreatedFiles,
      })> _prepareItemsPhotosBeforeTx(
    List<ItemDraft> items, {
    required String ownerLabel,
    Set<String> existingItemIdsOnRecord = const {},
  }) async {
    final resolvedItems = <_ResolvedItemDraft>[];
    final newlyCreatedFiles = <String>[];
    final now = Clock.nowUtcEpoch();

    try {
      for (int itemIdx = 0; itemIdx < items.length; itemIdx++) {
        final item = items[itemIdx];
        final itemOwnerLabel = '${ownerLabel}_i${itemIdx + 1}';
        final itemId =
            (item.id != null && item.id!.isNotEmpty) ? item.id! : AppDatabase.newId();
        final resolvedPhotos = <_ResolvedPhoto>[];

        for (final photo in item.photos) {
          if (photo.copyFromSource) {
            final store = photoStore;
            if (store == null) {
              throw StateError('PhotoStore is required to copy item photos');
            }
            final copied = await store.copy(
              photo.relativePath,
              folder: PhotoFolder.ornaments,
              ownerDisplayId: itemOwnerLabel,
            );
            newlyCreatedFiles.add(copied.relativePath);
            resolvedPhotos.add(_ResolvedPhoto(
              id: AppDatabase.newId(),
              relativePath: copied.relativePath,
              createdAt: now,
            ));
          } else if (item.sourceItemId != null &&
              !existingItemIdsOnRecord.contains(itemId) &&
              photoStore != null &&
              !photo.isNewlyCreated) {
            // Auto-copied item carrying source item's path: copy file so deletion is isolated
            final existingRows = await (db.select(db.itemImages)
                  ..where((img) => img.file.equals(photo.relativePath)))
                .get();
            if (existingRows.isNotEmpty) {
              final copied = await photoStore!.copy(
                photo.relativePath,
                folder: PhotoFolder.ornaments,
                ownerDisplayId: itemOwnerLabel,
              );
              newlyCreatedFiles.add(copied.relativePath);
              resolvedPhotos.add(_ResolvedPhoto(
                id: AppDatabase.newId(),
                relativePath: copied.relativePath,
                createdAt: now,
              ));
            } else {
              resolvedPhotos.add(_ResolvedPhoto(
                id: photo.existingId ?? AppDatabase.newId(),
                relativePath: photo.relativePath,
                createdAt: photo.createdAt ?? now,
              ));
            }
          } else {
            if (photo.isNewlyCreated) {
              newlyCreatedFiles.add(photo.relativePath);
            }
            resolvedPhotos.add(_ResolvedPhoto(
              id: photo.existingId ?? AppDatabase.newId(),
              relativePath: photo.relativePath,
              createdAt: photo.createdAt ?? now,
            ));
          }
        }

        resolvedItems.add(_ResolvedItemDraft(
          itemId: itemId,
          draft: item,
          photos: resolvedPhotos,
        ));
      }

      return (
        resolvedItems: resolvedItems,
        newlyCreatedFiles: newlyCreatedFiles,
      );
    } catch (_) {
      await photoStore?.deleteMany(newlyCreatedFiles);
      rethrow;
    }
  }

  Future<
      ({
        String itemId,
        String? itemName,
        String lenderRecordId,
        String lenderTransactionId,
        String holdingPartyName,
      })?> _findActivePledge(
    List<String> itemIds, {
    String? excludingRecordId,
  }) async {
    if (itemIds.isEmpty) return null;

    final pledgedItems = await (db.select(db.ledgerItems)
          ..where((i) => i.sourceItemId.isIn(itemIds)))
        .get();
    if (pledgedItems.isEmpty) return null;

    final lenderRecordIds = pledgedItems
        .map((i) => i.recordId)
        .where((id) => id != excludingRecordId)
        .toSet()
        .toList();
    if (lenderRecordIds.isEmpty) return null;

    final activeLenderRecords = await (db.select(db.records)
          ..where((r) =>
              r.id.isIn(lenderRecordIds) &
              r.type.equalsValue(RecordType.lender) &
              r.status.equalsValue(RecordStatus.active)))
        .get();
    if (activeLenderRecords.isEmpty) return null;

    final activeById = {for (final r in activeLenderRecords) r.id: r};
    for (final pledged in pledgedItems) {
      final activeRec = activeById[pledged.recordId];
      if (activeRec != null) {
        final sourceId = pledged.sourceItemId!;
        final sourceItem = await (db.select(db.ledgerItems)
              ..where((i) => i.id.equals(sourceId)))
            .getSingleOrNull();
        final lenderRow = activeRec.lenderId != null
            ? await (db.select(db.lenders)
                  ..where((l) => l.id.equals(activeRec.lenderId!)))
                .getSingleOrNull()
            : null;
        return (
          itemId: sourceId,
          itemName: sourceItem?.name,
          lenderRecordId: activeRec.id,
          lenderTransactionId: activeRec.transactionId,
          holdingPartyName: lenderRow?.name ?? '',
        );
      }
    }
    return null;
  }

  // ==========================================================================
  // WRITES (CREATE / UPDATE / DELETE / PAYMENTS / SETTLE / REOPEN)
  // ==========================================================================

  Future<String> _resolveOwnerLabel({
    required RecordType type,
    String? borrowerId,
    String? lenderId,
    required String recordPart,
  }) async {
    String? partyDisplayId;
    if (type.isBorrower && borrowerId != null && borrowerId.isNotEmpty) {
      final b = await (db.select(db.borrowers)
            ..where((row) => row.id.equals(borrowerId)))
          .getSingleOrNull();
      partyDisplayId = b?.displayId;
    } else if (type.isLender && lenderId != null && lenderId.isNotEmpty) {
      final l = await (db.select(db.lenders)
            ..where((row) => row.id.equals(lenderId)))
          .getSingleOrNull();
      partyDisplayId = l?.displayId;
    }
    return partyDisplayId != null && partyDisplayId.isNotEmpty
        ? '${partyDisplayId}_$recordPart'
        : recordPart;
  }

  @override
  Future<LedgerRecord> insertRecordWithSequence(
    RecordDraft draft,
    List<ItemDraft> items,
  ) async {
    final ownerLabel = await _resolveOwnerLabel(
      type: draft.type,
      borrowerId: draft.borrowerId,
      lenderId: draft.lenderId,
      recordPart: transactionIdPrefix(draft.startDate.toLocalMidnight()),
    );
    final prepared = await _prepareItemsPhotosBeforeTx(
      items,
      ownerLabel: ownerLabel,
    );

    try {
      validateRecordAndItems(draft, items);

      return await _insertLock.synchronized(() {
        return guardSqliteConstraints(() => db.transactionWithDataRevisionRetry(() async {
          if (draft.type.isBorrower &&
              draft.linkedRecordId != null &&
              draft.linkedRecordId!.isNotEmpty) {
            throw const DomainValidationException(
              'Only Lender records can link to a Borrower record',
              field: 'linkedRecordId',
            );
          }

          if (draft.type.isLender &&
              draft.linkedRecordId != null &&
              draft.linkedRecordId!.isNotEmpty) {
            final linked = await (db.select(db.records)
                  ..where((r) => r.id.equals(draft.linkedRecordId!)))
                .getSingleOrNull();
            if (linked == null) {
              throw RecordNotFoundException('record', draft.linkedRecordId!);
            }
            if (linked.type != RecordType.borrower) {
              throw const DomainValidationException(
                'Linked record must be a Borrower record',
                field: 'linkedRecordId',
              );
            }
            if (!linked.status.isActive) {
              throw RecordStatusException(
                recordId: linked.id,
                expectedStatus: RecordStatus.active.name,
                actualStatus: linked.status.name,
              );
            }
            if (draft.startDate < linked.startDate) {
              throw const DomainValidationException(
                'lender_start_before_linked_borrower',
                field: 'startDate',
              );
            }
          }

          if (draft.type.isLender) {
            final sourceIds = items
                .map((i) => i.sourceItemId)
                .whereType<String>()
                .where((s) => s.isNotEmpty)
                .toList();
            final pledge = await _findActivePledge(sourceIds);
            if (pledge != null) {
              throw ItemPledgedException(
                itemId: pledge.itemId,
                recordId: pledge.lenderRecordId,
                itemName: pledge.itemName,
                lenderRecordId: pledge.lenderRecordId,
                lenderTransactionId: pledge.lenderTransactionId,
                holdingPartyName: pledge.holdingPartyName,
              );
            }
          }

          final startDt = draft.startDate.toLocalMidnight();
          final prefix = transactionIdPrefix(startDt);

          final liveRows = await (db.select(db.records)
                ..where((r) => r.transactionId.like('$prefix%')))
              .get();
          final retiredRows = await (db.select(db.retiredIds)
                ..where((r) =>
                    r.kind.equalsValue(IdKind.transaction) &
                    r.displayId.like('$prefix%')))
              .get();

          final seq = nextSequence(
            prefix,
            liveRows.map((r) => r.transactionId),
            retiredRows.map((r) => r.displayId),
          );
          final transactionId = formatDisplayId(prefix, seq);

          final recordId = AppDatabase.newId();
          final now = Clock.nowUtcEpoch();

          await db.into(db.records).insert(
                RecordsCompanion(
                  id: Value(recordId),
                  transactionId: Value(transactionId),
                  type: Value(draft.type),
                  borrowerId: Value(draft.borrowerId),
                  lenderId: Value(draft.lenderId),
                  startDate: Value(draft.startDate),
                  principalAmount: Value(draft.principalAmount),
                  interestRate: Value(draft.interestRate),
                  endDate: Value(draft.endDate),
                  status: const Value(RecordStatus.active),
                  linkedRecordId: Value(draft.linkedRecordId),
                  createdAt: Value(now),
                  updatedAt: Value(now),
                ),
              );

          final createdItems = <domain.LedgerItem>[];
          for (int itemIdx = 0; itemIdx < prepared.resolvedItems.length; itemIdx++) {
            debugOnInsertItem?.call(itemIdx);
            final resItem = prepared.resolvedItems[itemIdx];
            final itemDraft = resItem.draft;
            final computedItemValue = calculateItemValue(
              itemDraft.weightMg,
              itemDraft.purityBp,
              itemDraft.rate,
            );
            final computedLendable = calculateLendable(
              computedItemValue,
              itemDraft.lendPercentageBp,
            );
            await db.into(db.ledgerItems).insert(
                  LedgerItemsCompanion(
                    id: Value(resItem.itemId),
                    recordId: Value(recordId),
                    name: Value(itemDraft.name.trim()),
                    itemCategory: Value(itemDraft.itemCategory.trim()),
                    description: Value(itemDraft.description?.trim()),
                    weight: Value(itemDraft.weightMg),
                    purity: Value(itemDraft.purityBp),
                    rate: Value(itemDraft.rate),
                    itemValue: Value(computedItemValue),
                    lendPercentage: Value(itemDraft.lendPercentageBp),
                    lendableAmount: Value(computedLendable),
                    sourceItemId: Value(itemDraft.sourceItemId),
                  ),
                );

            final createdImages = <domain_party.ItemImage>[];
            for (int sort = 0; sort < resItem.photos.length; sort++) {
              final p = resItem.photos[sort];
              await db.into(db.itemImages).insert(
                    ItemImagesCompanion(
                      id: Value(p.id),
                      itemId: Value(resItem.itemId),
                      file: Value(p.relativePath),
                      createdAt: Value(p.createdAt),
                      sortOrder: Value(sort),
                    ),
                  );
              createdImages.add(domain_party.ItemImage(
                id: p.id,
                itemId: resItem.itemId,
                file: p.relativePath,
                createdAt: p.createdAt,
                sortOrder: sort,
              ));
            }

            createdItems.add(domain.LedgerItem(
              id: resItem.itemId,
              recordId: recordId,
              name: itemDraft.name.trim(),
              itemCategory: itemDraft.itemCategory.trim(),
              description: itemDraft.description?.trim(),
              weightMg: itemDraft.weightMg,
              purityBp: itemDraft.purityBp,
              rate: itemDraft.rate,
              itemValue: computedItemValue,
              lendPercentageBp: itemDraft.lendPercentageBp,
              lendableAmount: computedLendable,
              sourceItemId: itemDraft.sourceItemId,
              images: createdImages,
            ));
          }

          await db.into(db.recordAudit).insert(
                RecordAuditCompanion(
                  id: Value(AppDatabase.newId()),
                  entityKind: const Value(AuditEntityKind.record),
                  entityId: Value(recordId),
                  recordDisplayId: Value(transactionId),
                  action: const Value(AuditAction.record_create),
                  changedAt: Value(now),
                  newValue: Value(jsonEncode({
                    'type': draft.type.name,
                    'borrowerId': draft.borrowerId,
                    'lenderId': draft.lenderId,
                    'principalAmount': draft.principalAmount.paise,
                    'interestRate': draft.interestRate,
                    'startDate': draft.startDate.toIsoDateString(),
                    if (draft.endDate != null)
                      'endDate': draft.endDate!.toIsoDateString(),
                    if (draft.linkedRecordId != null)
                      'linkedRecordId': draft.linkedRecordId,
                    'itemCount': createdItems.length,
                    'photoCount': prepared.resolvedItems
                        .fold<int>(0, (s, i) => s + i.photos.length),
                  })),
                ),
              );

          return LedgerRecord(
            id: recordId,
            transactionId: transactionId,
            type: draft.type,
            borrowerId: draft.borrowerId,
            lenderId: draft.lenderId,
            startDate: draft.startDate,
            principalAmount: draft.principalAmount,
            interestRate: draft.interestRate,
            endDate: draft.endDate,
            status: RecordStatus.active,
            linkedRecordId: draft.linkedRecordId,
            createdAt: now,
            updatedAt: now,
            items: createdItems,
            payments: const [],
          );
        }));
      });
    } catch (_) {
      await photoStore?.deleteMany(prepared.newlyCreatedFiles);
      rethrow;
    }
  }

  @override
  Future<LedgerRecord> updateRecord(
    String id,
    RecordDraft draft,
    List<ItemDraft> items, {
    required int loadedUpdatedAt,
  }) async {
    final existingBeforePrepare = await getRecordById(id);
    final ownerLabel = await _resolveOwnerLabel(
      type: draft.type,
      borrowerId: draft.borrowerId,
      lenderId: draft.lenderId,
      recordPart: existingBeforePrepare?.transactionId ??
          transactionIdPrefix(draft.startDate.toLocalMidnight()),
    );
    final prepared = await _prepareItemsPhotosBeforeTx(
      items,
      ownerLabel: ownerLabel,
      existingItemIdsOnRecord:
          existingBeforePrepare?.items.map((i) => i.id).toSet() ?? const {},
    );

    final removedPhotosToDeleteAfterCommit = <String>[];

    try {
      validateRecordAndItems(draft, items);

      final updatedRecord = await guardSqliteConstraints(() => db.transactionWithDataRevision(() async {
        final oldRecord = await getRecordById(id);
        if (oldRecord == null) {
          throw RecordNotFoundException('record', id);
        }

        if (!oldRecord.status.isActive) {
          throw RecordStatusException(
            recordId: id,
            expectedStatus: RecordStatus.active.name,
            actualStatus: oldRecord.status.name,
          );
        }

        if (draft.type != oldRecord.type) {
          throw ArgumentError('Record type is immutable');
        }

        // Optimistic concurrency guard (R65-4)
        if (oldRecord.updatedAt != loadedUpdatedAt) {
          throw StaleRecordException(
            recordId: id,
            loadedUpdatedAt: loadedUpdatedAt,
            currentUpdatedAt: oldRecord.updatedAt,
          );
        }

        if (draft.startDate != oldRecord.startDate &&
            oldRecord.payments.isNotEmpty) {
          throw const DomainValidationException(
            'start_date_locked_with_payments',
            field: 'startDate',
          );
        }

        if (draft.type.isBorrower &&
            draft.linkedRecordId != null &&
            draft.linkedRecordId!.isNotEmpty) {
          throw const DomainValidationException(
            'Only Lender records can link to a Borrower record',
            field: 'linkedRecordId',
          );
        }

        // Linked-record checks (active check on link add/change, date bound always when linked)
        if (draft.type.isLender &&
            draft.linkedRecordId != null &&
            draft.linkedRecordId!.isNotEmpty) {
          final linked = await (db.select(db.records)
                ..where((r) => r.id.equals(draft.linkedRecordId!)))
              .getSingleOrNull();
          if (linked == null) {
            throw RecordNotFoundException('record', draft.linkedRecordId!);
          }
          if (linked.type != RecordType.borrower) {
            throw const DomainValidationException(
              'Linked record must be a Borrower record',
              field: 'linkedRecordId',
            );
          }
          if (draft.linkedRecordId != oldRecord.linkedRecordId &&
              !linked.status.isActive) {
            throw RecordStatusException(
              recordId: linked.id,
              expectedStatus: RecordStatus.active.name,
              actualStatus: linked.status.name,
            );
          }
          if (draft.startDate < linked.startDate) {
            throw const DomainValidationException(
              'lender_start_before_linked_borrower',
              field: 'startDate',
            );
          }
        }

        if (draft.type.isBorrower && draft.startDate != oldRecord.startDate) {
          final linkedLenders = await (db.select(db.records)
                ..where((r) => r.linkedRecordId.equals(id)))
              .get();
          for (final lRec in linkedLenders) {
            if (draft.startDate > lRec.startDate) {
              throw const DomainValidationException(
                'borrower_start_after_linked_lender',
                field: 'startDate',
              );
            }
          }
        }

        // Party lock check (R620-4)
        final partyChanged = draft.type != oldRecord.type ||
            draft.borrowerId != oldRecord.borrowerId ||
            draft.lenderId != oldRecord.lenderId;
        if (partyChanged && oldRecord.payments.isNotEmpty) {
          throw PartyLockedException(
            recordId: id,
            paymentCount: oldRecord.payments.length,
          );
        }

        // Prevent deleting any item that is currently pledged out by an active Lender record
        final keptItemIds = prepared.resolvedItems.map((i) => i.itemId).toSet();
        final removedItemIds = oldRecord.items
            .where((i) => !keptItemIds.contains(i.id))
            .map((i) => i.id)
            .toList();
        final activePledge = await _findActivePledge(removedItemIds);
        if (activePledge != null) {
          throw ItemPledgedException(
            itemId: activePledge.itemId,
            recordId: id,
            itemName: activePledge.itemName,
            lenderRecordId: activePledge.lenderRecordId,
            lenderTransactionId: activePledge.lenderTransactionId,
            holdingPartyName: activePledge.holdingPartyName,
          );
        }

        if (draft.type.isLender) {
          final incomingSourceIds = items
              .map((i) => i.sourceItemId)
              .whereType<String>()
              .where((s) => s.isNotEmpty)
              .toList();
          final doublePledge = await _findActivePledge(
            incomingSourceIds,
            excludingRecordId: id,
          );
          if (doublePledge != null) {
            throw ItemPledgedException(
              itemId: doublePledge.itemId,
              recordId: id,
              itemName: doublePledge.itemName,
              lenderRecordId: doublePledge.lenderRecordId,
              lenderTransactionId: doublePledge.lenderTransactionId,
              holdingPartyName: doublePledge.holdingPartyName,
            );
          }
        }

        final now = Clock.nowUtcEpoch();

        // Update record fields (transactionId and createdAt NEVER change)
        await (db.update(db.records)..where((r) => r.id.equals(id))).write(
          RecordsCompanion(
            type: Value(draft.type),
            borrowerId: Value(draft.borrowerId),
            lenderId: Value(draft.lenderId),
            startDate: Value(draft.startDate),
            principalAmount: Value(draft.principalAmount),
            interestRate: Value(draft.interestRate),
            endDate: Value(draft.endDate),
            linkedRecordId: Value(draft.linkedRecordId),
            updatedAt: Value(now),
          ),
        );

        // Identify removed item photos for post-commit file deletion
        final keptPhotoPaths = <String>{
          for (final ri in prepared.resolvedItems)
            for (final p in ri.photos) p.relativePath,
        };
        for (final oldItem in oldRecord.items) {
          for (final oldImg in oldItem.images) {
            if (!keptPhotoPaths.contains(oldImg.file)) {
              removedPhotosToDeleteAfterCommit.add(oldImg.file);
            }
          }
        }

        // Delete removed items (cascades their item_images)
        if (removedItemIds.isNotEmpty) {
          await (db.delete(db.ledgerItems)
                ..where((i) => i.id.isIn(removedItemIds)))
              .go();
        }

        // Upsert kept/new items and refresh their item_images
        final oldItemIdsSet = oldRecord.items.map((i) => i.id).toSet();
        final newDomainItems = <domain.LedgerItem>[];

        for (final resItem in prepared.resolvedItems) {
          final itemDraft = resItem.draft;
          final computedItemValue = calculateItemValue(
            itemDraft.weightMg,
            itemDraft.purityBp,
            itemDraft.rate,
          );
          final computedLendable = calculateLendable(
            computedItemValue,
            itemDraft.lendPercentageBp,
          );
          if (oldItemIdsSet.contains(resItem.itemId)) {
            await (db.update(db.ledgerItems)
                  ..where((i) => i.id.equals(resItem.itemId)))
                .write(
              LedgerItemsCompanion(
                name: Value(itemDraft.name.trim()),
                itemCategory: Value(itemDraft.itemCategory.trim()),
                description: Value(itemDraft.description?.trim()),
                weight: Value(itemDraft.weightMg),
                purity: Value(itemDraft.purityBp),
                rate: Value(itemDraft.rate),
                itemValue: Value(computedItemValue),
                lendPercentage: Value(itemDraft.lendPercentageBp),
                lendableAmount: Value(computedLendable),
                sourceItemId: Value(itemDraft.sourceItemId),
              ),
            );
            // Clear and re-insert item_images rows in exact sort order
            await (db.delete(db.itemImages)
                  ..where((img) => img.itemId.equals(resItem.itemId)))
                .go();
          } else {
            await db.into(db.ledgerItems).insert(
                  LedgerItemsCompanion(
                    id: Value(resItem.itemId),
                    recordId: Value(id),
                    name: Value(itemDraft.name.trim()),
                    itemCategory: Value(itemDraft.itemCategory.trim()),
                    description: Value(itemDraft.description?.trim()),
                    weight: Value(itemDraft.weightMg),
                    purity: Value(itemDraft.purityBp),
                    rate: Value(itemDraft.rate),
                    itemValue: Value(computedItemValue),
                    lendPercentage: Value(itemDraft.lendPercentageBp),
                    lendableAmount: Value(computedLendable),
                    sourceItemId: Value(itemDraft.sourceItemId),
                  ),
                );
          }

          final domainImages = <domain_party.ItemImage>[];
          for (int sort = 0; sort < resItem.photos.length; sort++) {
            final p = resItem.photos[sort];
            await db.into(db.itemImages).insert(
                  ItemImagesCompanion(
                    id: Value(p.id),
                    itemId: Value(resItem.itemId),
                    file: Value(p.relativePath),
                    createdAt: Value(p.createdAt),
                    sortOrder: Value(sort),
                  ),
                );
            domainImages.add(domain_party.ItemImage(
              id: p.id,
              itemId: resItem.itemId,
              file: p.relativePath,
              createdAt: p.createdAt,
              sortOrder: sort,
            ));
          }

          newDomainItems.add(domain.LedgerItem(
            id: resItem.itemId,
            recordId: id,
            name: itemDraft.name.trim(),
            itemCategory: itemDraft.itemCategory.trim(),
            description: itemDraft.description?.trim(),
            weightMg: itemDraft.weightMg,
            purityBp: itemDraft.purityBp,
            rate: itemDraft.rate,
            itemValue: computedItemValue,
            lendPercentageBp: itemDraft.lendPercentageBp,
            lendableAmount: computedLendable,
            sourceItemId: itemDraft.sourceItemId,
            images: domainImages,
          ));
        }

        // Reallocate payments inside the same transaction
        final draftUpdatedRecord = oldRecord.copyWith(
          type: draft.type,
          borrowerId: draft.borrowerId,
          lenderId: draft.lenderId,
          startDate: draft.startDate,
          principalAmount: draft.principalAmount,
          interestRate: draft.interestRate,
          endDate: draft.endDate,
          clearEndDate: draft.endDate == null,
          linkedRecordId: draft.linkedRecordId,
          clearLinkedRecordId: draft.linkedRecordId == null,
          updatedAt: now,
          items: newDomainItems,
        );
        final reallocatedPayments = reallocatePayments(draftUpdatedRecord);

        for (final p in reallocatedPayments) {
          await (db.update(db.payments)..where((row) => row.id.equals(p.id)))
              .write(
            PaymentsCompanion(
              interestPaid: Value(p.interestPaid),
              principalPaid: Value(p.principalPaid),
            ),
          );
        }

        // Build audit diff
        final oldAudit = <String, dynamic>{};
        final newAudit = <String, dynamic>{};

        if (oldRecord.type != draft.type) {
          oldAudit['type'] = oldRecord.type.name;
          newAudit['type'] = draft.type.name;
        }
        if (oldRecord.borrowerId != draft.borrowerId) {
          final oldParty = oldRecord.borrowerId != null
              ? await (db.select(db.borrowers)
                    ..where((b) => b.id.equals(oldRecord.borrowerId!)))
                  .getSingleOrNull()
              : null;
          final newParty = draft.borrowerId != null
              ? await (db.select(db.borrowers)
                    ..where((b) => b.id.equals(draft.borrowerId!)))
                  .getSingleOrNull()
              : null;
          oldAudit['borrowerId'] = oldRecord.borrowerId;
          oldAudit['borrowerDisplayId'] = oldParty?.displayId;
          oldAudit['partyDisplayId'] = oldParty?.displayId;
          newAudit['borrowerId'] = draft.borrowerId;
          newAudit['borrowerDisplayId'] = newParty?.displayId;
          newAudit['partyDisplayId'] = newParty?.displayId;
        }
        if (oldRecord.lenderId != draft.lenderId) {
          final oldParty = oldRecord.lenderId != null
              ? await (db.select(db.lenders)
                    ..where((l) => l.id.equals(oldRecord.lenderId!)))
                  .getSingleOrNull()
              : null;
          final newParty = draft.lenderId != null
              ? await (db.select(db.lenders)
                    ..where((l) => l.id.equals(draft.lenderId!)))
                  .getSingleOrNull()
              : null;
          oldAudit['lenderId'] = oldRecord.lenderId;
          oldAudit['lenderDisplayId'] = oldParty?.displayId;
          oldAudit['partyDisplayId'] = oldParty?.displayId;
          newAudit['lenderId'] = draft.lenderId;
          newAudit['lenderDisplayId'] = newParty?.displayId;
          newAudit['partyDisplayId'] = newParty?.displayId;
        }
        if (oldRecord.startDate != draft.startDate) {
          oldAudit['startDate'] = oldRecord.startDate.toIsoDateString();
          newAudit['startDate'] = draft.startDate.toIsoDateString();
        }
        if (oldRecord.principalAmount != draft.principalAmount) {
          oldAudit['principalAmount'] = oldRecord.principalAmount.paise;
          newAudit['principalAmount'] = draft.principalAmount.paise;
        }
        if (oldRecord.interestRate != draft.interestRate) {
          oldAudit['interestRate'] = oldRecord.interestRate;
          newAudit['interestRate'] = draft.interestRate;
        }
        if (oldRecord.endDate != draft.endDate) {
          oldAudit['endDate'] = oldRecord.endDate?.toIsoDateString();
          newAudit['endDate'] = draft.endDate?.toIsoDateString();
        }
        if (oldRecord.linkedRecordId != draft.linkedRecordId) {
          oldAudit['linkedRecordId'] = oldRecord.linkedRecordId;
          newAudit['linkedRecordId'] = draft.linkedRecordId;
        }

        // Record photo ids & counts if item photos changed (never bytes)
        final oldPhotoIds = [
          for (final item in oldRecord.items)
            for (final img in item.images) img.id,
        ];
        final newPhotoIds = [
          for (final item in newDomainItems)
            for (final img in item.images) img.id,
        ];
        if (oldPhotoIds.length != newPhotoIds.length ||
            !_listEquals(oldPhotoIds, newPhotoIds)) {
          oldAudit['itemPhotoIds'] = oldPhotoIds;
          oldAudit['itemPhotoCount'] = oldPhotoIds.length;
          newAudit['itemPhotoIds'] = newPhotoIds;
          newAudit['itemPhotoCount'] = newPhotoIds.length;
        }

        final oldItemsSerialized =
            oldRecord.items.map(_serializeItemForAudit).toList();
        final newItemsSerialized =
            newDomainItems.map(_serializeItemForAudit).toList();
        if (jsonEncode(oldItemsSerialized) != jsonEncode(newItemsSerialized)) {
          oldAudit['items'] = oldItemsSerialized;
          newAudit['items'] = newItemsSerialized;
        }

        final splitDiff =
            computeSplitDiff(oldRecord.payments, reallocatedPayments);
        if (splitDiff != null) {
          oldAudit['paymentSplits'] = splitDiff.oldSplits;
          newAudit['paymentSplits'] = splitDiff.newSplits;
        }

        await db.into(db.recordAudit).insert(
              RecordAuditCompanion(
                id: Value(AppDatabase.newId()),
                entityKind: const Value(AuditEntityKind.record),
                entityId: Value(id),
                recordDisplayId: Value(oldRecord.transactionId),
                action: const Value(AuditAction.record_edit),
                changedAt: Value(now),
                oldValue: Value(jsonEncode(oldAudit)),
                newValue: Value(jsonEncode(newAudit)),
              ),
            );

        return draftUpdatedRecord.copyWith(payments: reallocatedPayments);
      }));

      // Delete removed/replaced photo files strictly AFTER commit
      await photoStore?.deleteMany(removedPhotosToDeleteAfterCommit);

      return updatedRecord;
    } catch (_) {
      await photoStore?.deleteMany(prepared.newlyCreatedFiles);
      rethrow;
    }
  }

  @override
  Future<void> deleteRecord(String id, {int? loadedUpdatedAt}) async {
    final photoPathsToDeleteAfterCommit = <String>[];

    await guardSqliteConstraints(() => db.transactionWithDataRevision(() async {
      final record = await getRecordById(id);
      if (record == null) {
        throw RecordNotFoundException('record', id);
      }
      if (loadedUpdatedAt != null && record.updatedAt != loadedUpdatedAt) {
        throw StaleRecordException(
          recordId: id,
          loadedUpdatedAt: loadedUpdatedAt,
          currentUpdatedAt: record.updatedAt,
        );
      }

      // 1. Pledge check runs FIRST (R621-2)
      final itemIds = record.items.map((i) => i.id).toList();
      final activePledge = await _findActivePledge(itemIds);
      if (activePledge != null) {
        throw ItemPledgedException(
          itemId: activePledge.itemId,
          recordId: id,
          itemName: activePledge.itemName,
          lenderRecordId: activePledge.lenderRecordId,
          lenderTransactionId: activePledge.lenderTransactionId,
          holdingPartyName: activePledge.holdingPartyName,
        );
      }

      // 2. COUNT check for linked Lender records and payments
      final linkedRows = await (db.select(db.records)
            ..where((r) => r.linkedRecordId.equals(id)))
          .get();
      final paymentCount = record.payments.length;
      final linkedCount = linkedRows.length;

      if (linkedCount > 0 || paymentCount > 0) {
        throw RecordLinkedLenderRecordException(
          linkedCount,
          paymentCount,
          recordId: id,
        );
      }

      // 3. Collect item photos for post-commit cleanup
      for (final item in record.items) {
        for (final img in item.images) {
          photoPathsToDeleteAfterCommit.add(img.file);
        }
      }

      final now = Clock.nowUtcEpoch();
      await db.into(db.recordAudit).insert(
            RecordAuditCompanion(
              id: Value(AppDatabase.newId()),
              entityKind: const Value(AuditEntityKind.record),
              entityId: Value(id),
              recordDisplayId: Value(record.transactionId),
              action: const Value(AuditAction.record_delete),
              changedAt: Value(now),
            ),
          );

      // Nothing was linked -> do NOT write retired_ids, so highest number is freed
      await (db.delete(db.records)..where((r) => r.id.equals(id))).go();
    }));

    await photoStore?.deleteMany(photoPathsToDeleteAfterCommit);
  }

  @override
  Future<void> forceDeleteRecord(String id, {int? loadedUpdatedAt}) async {
    final photoPathsToDeleteAfterCommit = <String>[];

    await guardSqliteConstraints(() => db.transactionWithDataRevision(() async {
      final record = await getRecordById(id);
      if (record == null) {
        throw RecordNotFoundException('record', id);
      }
      if (loadedUpdatedAt != null && record.updatedAt != loadedUpdatedAt) {
        throw StaleRecordException(
          recordId: id,
          loadedUpdatedAt: loadedUpdatedAt,
          currentUpdatedAt: record.updatedAt,
        );
      }

      // ItemPledgedException STILL blocks forceDeleteRecord (Step 6.1)
      final itemIds = record.items.map((i) => i.id).toList();
      final activePledge = await _findActivePledge(itemIds);
      if (activePledge != null) {
        throw ItemPledgedException(
          itemId: activePledge.itemId,
          recordId: id,
          itemName: activePledge.itemName,
          lenderRecordId: activePledge.lenderRecordId,
          lenderTransactionId: activePledge.lenderTransactionId,
          holdingPartyName: activePledge.holdingPartyName,
        );
      }

      final now = Clock.nowUtcEpoch();

      // Retire transactionId and all paymentIds
      await db.into(db.retiredIds).insert(
            RetiredIdsCompanion(
              kind: const Value(IdKind.transaction),
              displayId: Value(record.transactionId),
              retiredAt: Value(now),
            ),
            mode: InsertMode.insertOrIgnore,
          );

      for (final p in record.payments) {
        await db.into(db.retiredIds).insert(
              RetiredIdsCompanion(
                kind: const Value(IdKind.payment),
                displayId: Value(p.paymentId),
                retiredAt: Value(now),
              ),
              mode: InsertMode.insertOrIgnore,
            );
      }

      // Clear links on linked Lender records explicitly
      await (db.update(db.records)..where((r) => r.linkedRecordId.equals(id)))
          .write(
        RecordsCompanion(
          linkedRecordId: const Value(null),
          updatedAt: Value(now),
        ),
      );

      for (final item in record.items) {
        for (final img in item.images) {
          photoPathsToDeleteAfterCommit.add(img.file);
        }
      }

      await db.into(db.recordAudit).insert(
            RecordAuditCompanion(
              id: Value(AppDatabase.newId()),
              entityKind: const Value(AuditEntityKind.record),
              entityId: Value(id),
              recordDisplayId: Value(record.transactionId),
              action: const Value(AuditAction.record_force_delete),
              changedAt: Value(now),
              oldValue: Value(jsonEncode({
                'transactionId': record.transactionId,
                'paymentCount': record.payments.length,
              })),
            ),
          );

      await (db.delete(db.records)..where((r) => r.id.equals(id))).go();
    }));

    await photoStore?.deleteMany(photoPathsToDeleteAfterCommit);
  }

  @override
  Future<domain.Payment> addPayment({
    required String recordId,
    required Money amount,
    required DateOnly date,
    required int loadedUpdatedAt,
    String? notes,
    DateOnly? today,
  }) async {
    if (amount.isZero) {
      throw const PaymentValidationException(
        check: 'notPositive',
        message: 'Payment amount must be greater than zero',
      );
    }
    if (amount.paise.abs() > LedgerCaps.maxPaymentPaise) {
      throw const PaymentValidationException(
        check: 'tooLarge',
        message: 'Payment amount cannot exceed ₹100 crore',
      );
    }
    final normalizedNotes = normalizeOptionalText(notes);
    if (normalizedNotes != null && normalizedNotes.length > 200) {
      throw const DomainValidationException(
        'payment_note_too_long',
        field: 'notes',
      );
    }

    return _insertLock.synchronized(() {
      return guardSqliteConstraints(() => db.transactionWithDataRevisionRetry(() async {
        final record = await getRecordById(recordId);
        if (record == null) {
          throw RecordNotFoundException('record', recordId);
        }

        if (record.updatedAt != loadedUpdatedAt) {
          throw StaleRecordException(
            recordId: recordId,
            loadedUpdatedAt: loadedUpdatedAt,
            currentUpdatedAt: record.updatedAt,
          );
        }

        if (!record.status.isActive) {
          throw RecordStatusException(
            recordId: recordId,
            expectedStatus: 'active',
            actualStatus: record.status.name,
          );
        }

        final effectiveToday = today ?? Clock.today();
        final isRefund = amount.isNegative;
        final enteredAmount = Money(amount.paise.abs());
        final checkResult = checkPaymentInsert(
          record: record,
          enteredAmount: enteredAmount,
          isRefund: isRefund,
          date: date,
          today: effectiveToday,
        );

        if (!checkResult.check.isOk) {
          throw PaymentValidationException(
            check: checkResult.check.name,
            message: 'Payment rejected by validation: ${checkResult.check.name}',
            excessPaise: checkResult.excess?.paise,
            onDateIso: checkResult.onDate?.toIsoDateString(),
          );
        }

        final payDt = date.toLocalMidnight();
        final prefix = paymentIdPrefix(payDt);
        final liveRows = await (db.select(db.payments)
              ..where((p) => p.paymentId.like('$prefix%')))
            .get();
        final retiredRows = await (db.select(db.retiredIds)
              ..where((r) =>
                  r.kind.equalsValue(IdKind.payment) &
                  r.displayId.like('$prefix%')))
            .get();

        final seq = nextSequence(
          prefix,
          liveRows.map((p) => p.paymentId),
          retiredRows.map((r) => r.displayId),
        );
        final displayPaymentId = formatDisplayId(prefix, seq);
        final paymentUuid = AppDatabase.newId();

        final draftPayment = domain.Payment(
          id: paymentUuid,
          recordId: recordId,
          amount: amount,
          date: date,
          notes: normalizedNotes,
          interestPaid: Money.zero,
          principalPaid: Money.zero,
          paymentId: displayPaymentId,
        );

        final withNew = record.copyWith(
          payments: [...record.payments, draftPayment],
        );
        final reallocated = reallocatePayments(withNew);
        final insertedFinal =
            reallocated.firstWhere((p) => p.id == paymentUuid);

        await db.into(db.payments).insert(
              PaymentsCompanion(
                id: Value(paymentUuid),
                recordId: Value(recordId),
                amount: Value(amount),
                date: Value(date),
                notes: Value(normalizedNotes),
                interestPaid: Value(insertedFinal.interestPaid),
                principalPaid: Value(insertedFinal.principalPaid),
                paymentId: Value(displayPaymentId),
              ),
            );

        // Update any existing payment splits that changed due to chronological reallocation
        final existingById = {for (final p in record.payments) p.id: p};
        for (final re in reallocated) {
          final old = existingById[re.id];
          if (old != null &&
              (old.interestPaid != re.interestPaid ||
                  old.principalPaid != re.principalPaid)) {
            await (db.update(db.payments)..where((p) => p.id.equals(re.id)))
                .write(
              PaymentsCompanion(
                interestPaid: Value(re.interestPaid),
                principalPaid: Value(re.principalPaid),
              ),
            );
          }
        }

        final now = Clock.nowUtcEpoch();
        await (db.update(db.records)..where((r) => r.id.equals(recordId))).write(
          RecordsCompanion(updatedAt: Value(now)),
        );

        final splitDiff = computeSplitDiff(record.payments, reallocated);

        await db.into(db.recordAudit).insert(
              RecordAuditCompanion(
                id: Value(AppDatabase.newId()),
                entityKind: const Value(AuditEntityKind.payment),
                entityId: Value(paymentUuid),
                recordDisplayId: Value(record.transactionId),
                action: const Value(AuditAction.payment_add),
                changedAt: Value(now),
                oldValue: splitDiff != null
                    ? Value(jsonEncode({'paymentSplits': splitDiff.oldSplits}))
                    : const Value(null),
                newValue: Value(jsonEncode({
                  'paymentId': displayPaymentId,
                  'amount': amount.paise,
                  'date': date.toIsoDateString(),
                  'interestPaid': insertedFinal.interestPaid.paise,
                  'principalPaid': insertedFinal.principalPaid.paise,
                  if (splitDiff != null) 'paymentSplits': splitDiff.newSplits,
                })),
              ),
            );

        return insertedFinal;
      }));
    });
  }

  @override
  Future<void> deletePayment(
    String paymentId, {
    required int loadedUpdatedAt,
  }) async {
    await guardSqliteConstraints(() => db.transactionWithDataRevision(() async {
      final paymentRow = await (db.select(db.payments)
            ..where((p) => p.id.equals(paymentId) | p.paymentId.equals(paymentId)))
          .getSingleOrNull();
      if (paymentRow == null) {
        throw RecordNotFoundException('payment', paymentId);
      }

      final record = await getRecordById(paymentRow.recordId);
      if (record == null) {
        throw RecordNotFoundException('record', paymentRow.recordId);
      }

      if (record.updatedAt != loadedUpdatedAt) {
        throw StaleRecordException(
          recordId: record.id,
          loadedUpdatedAt: loadedUpdatedAt,
          currentUpdatedAt: record.updatedAt,
        );
      }

      // 1. SETTLED record gives RecordStatusException FIRST
      if (!record.status.isActive) {
        throw RecordStatusException(
          recordId: record.id,
          expectedStatus: 'active',
          actualStatus: record.status.name,
        );
      }

      // 2. checkPaymentDelete refuses delete with PaymentRefundDependencyException (R619-1)
      final deleteCheck = checkPaymentDelete(
        record: record,
        paymentId: paymentRow.id,
      );
      if (!deleteCheck.check.isOk) {
        throw PaymentRefundDependencyException(
          paymentId: paymentRow.paymentId,
          onDate: deleteCheck.onDate!,
        );
      }

      // Delete row (do NOT write retired_ids -> number reusable if highest)
      await (db.delete(db.payments)..where((p) => p.id.equals(paymentRow.id)))
          .go();

      final remainingOld =
          record.payments.where((p) => p.id != paymentRow.id).toList();
      final recordWithout = record.copyWith(payments: remainingOld);
      final reallocated = reallocatePayments(recordWithout);

      for (final p in reallocated) {
        await (db.update(db.payments)..where((row) => row.id.equals(p.id)))
            .write(
          PaymentsCompanion(
            interestPaid: Value(p.interestPaid),
            principalPaid: Value(p.principalPaid),
          ),
        );
      }

      final now = Clock.nowUtcEpoch();
      await (db.update(db.records)..where((r) => r.id.equals(record.id))).write(
        RecordsCompanion(updatedAt: Value(now)),
      );

      final splitDiff = computeSplitDiff(remainingOld, reallocated);

      await db.into(db.recordAudit).insert(
            RecordAuditCompanion(
              id: Value(AppDatabase.newId()),
              entityKind: const Value(AuditEntityKind.payment),
              entityId: Value(paymentRow.id),
              recordDisplayId: Value(record.transactionId),
              action: const Value(AuditAction.payment_delete),
              changedAt: Value(now),
              oldValue: Value(jsonEncode({
                'paymentId': paymentRow.paymentId,
                'amount': paymentRow.amount.paise,
                'interestPaid': paymentRow.interestPaid.paise,
                'principalPaid': paymentRow.principalPaid.paise,
                if (splitDiff != null) 'paymentSplits': splitDiff.oldSplits,
              })),
              newValue: splitDiff != null
                  ? Value(jsonEncode({'paymentSplits': splitDiff.newSplits}))
                  : const Value(null),
            ),
          );
    }));
  }

  @override
  Future<LedgerRecord> settleRecord(
    String id, {
    required int loadedUpdatedAt,
    DateOnly? settledDate,
  }) async {
    return guardSqliteConstraints(() => db.transactionWithDataRevision(() async {
      final record = await getRecordById(id);
      if (record == null) {
        throw RecordNotFoundException('record', id);
      }
      if (record.updatedAt != loadedUpdatedAt) {
        throw StaleRecordException(
          recordId: id,
          loadedUpdatedAt: loadedUpdatedAt,
          currentUpdatedAt: record.updatedAt,
        );
      }
      if (!record.status.isActive) {
        throw RecordStatusException(
          recordId: id,
          expectedStatus: 'active',
          actualStatus: record.status.name,
        );
      }

      if (record.type == RecordType.borrower && record.items.isNotEmpty) {
        final activePledge = await _findActivePledge(
          [for (final i in record.items) i.id],
          excludingRecordId: id,
        );
        if (activePledge != null) {
          throw ItemPledgedException(
            itemId: activePledge.itemId,
            recordId: id,
            itemName: activePledge.itemName,
            holdingRecordId: activePledge.lenderRecordId,
            lenderRecordId: activePledge.lenderRecordId,
            lenderTransactionId: activePledge.lenderTransactionId,
            holdingPartyName: activePledge.holdingPartyName,
          );
        }
      }

      final now = Clock.nowUtcEpoch();
      final effectiveSettledDate = settledDate ?? Clock.today();
      if (effectiveSettledDate < record.startDate ||
          effectiveSettledDate < lastActivityDate(record)) {
        throw const DomainValidationException(
          'settled_date_before_start_or_last_payment',
          field: 'settledDate',
        );
      }
      final financialsAtSettle = calculateRecordFinancials(
        record,
        effectiveSettledDate,
      );
      if (financialsAtSettle.overpaymentAmount > Money.zero) {
        throw RefundDueException(
          recordId: id,
          overpaymentPaise: financialsAtSettle.overpaymentAmount.paise,
        );
      }
      final calcInterest = financialsAtSettle.totalInterest;
      final derivedWriteOff = financialsAtSettle.totalDue;

      await (db.update(db.records)..where((r) => r.id.equals(id))).write(
        RecordsCompanion(
          status: const Value(RecordStatus.settled),
          settledDate: Value(effectiveSettledDate),
          calculatedInterest: Value(calcInterest),
          updatedAt: Value(now),
        ),
      );

      await db.into(db.recordAudit).insert(
            RecordAuditCompanion(
              id: Value(AppDatabase.newId()),
              entityKind: const Value(AuditEntityKind.record),
              entityId: Value(id),
              recordDisplayId: Value(record.transactionId),
              action: const Value(AuditAction.record_settle),
              changedAt: Value(now),
              newValue: Value(jsonEncode({
                'writeOffAmount': derivedWriteOff.paise,
                'settledDate': effectiveSettledDate.toIsoDateString(),
                'calculatedInterest': calcInterest.paise,
              })),
            ),
          );

      return record.copyWith(
        status: RecordStatus.settled,
        settledDate: effectiveSettledDate,
        calculatedInterest: calcInterest,
        updatedAt: now,
      );
    }));
  }

  @override
  Future<LedgerRecord> reopenRecord(
    String id, {
    required int loadedUpdatedAt,
  }) async {
    return _insertLock.synchronized(() {
      return guardSqliteConstraints(() => db.transactionWithDataRevision(() async {
      final record = await getRecordById(id);
      if (record == null) {
        throw RecordNotFoundException('record', id);
      }
      if (record.updatedAt != loadedUpdatedAt) {
        throw StaleRecordException(
          recordId: id,
          loadedUpdatedAt: loadedUpdatedAt,
          currentUpdatedAt: record.updatedAt,
        );
      }
      if (!record.status.isSettled) {
        throw RecordStatusException(
          recordId: id,
          expectedStatus: 'settled',
          actualStatus: record.status.name,
        );
      }

      // Guard J.11 Gate 5: Cannot reopen a Lender record if any of its source items is now pledged elsewhere
      if (record.type.isLender) {
        final sourceIds = record.items
            .map((i) => i.sourceItemId)
            .whereType<String>()
            .where((s) => s.isNotEmpty)
            .toList();
        final activePledge = await _findActivePledge(
          sourceIds,
          excludingRecordId: id,
        );
        if (activePledge != null) {
          throw ItemPledgedException(
            itemId: activePledge.itemId,
            recordId: id,
            itemName: activePledge.itemName,
            lenderRecordId: activePledge.lenderRecordId,
            lenderTransactionId: activePledge.lenderTransactionId,
            holdingPartyName: activePledge.holdingPartyName,
          );
        }
      }

      final now = Clock.nowUtcEpoch();

      await (db.update(db.records)..where((r) => r.id.equals(id))).write(
        RecordsCompanion(
          status: const Value(RecordStatus.active),
          settledDate: const Value(null),
          calculatedInterest: const Value(null),
          updatedAt: Value(now),
        ),
      );

      // Reallocate payments upon reopen inside the same transaction
      final reopenedDraft = LedgerRecord(
        id: record.id,
        transactionId: record.transactionId,
        type: record.type,
        borrowerId: record.borrowerId,
        lenderId: record.lenderId,
        startDate: record.startDate,
        principalAmount: record.principalAmount,
        interestRate: record.interestRate,
        endDate: record.endDate,
        status: RecordStatus.active,
        settledDate: null,
        calculatedInterest: null,
        linkedRecordId: record.linkedRecordId,
        createdAt: record.createdAt,
        updatedAt: now,
        items: record.items,
        payments: record.payments,
      );

      final reallocated = reallocatePayments(reopenedDraft);
      for (final p in reallocated) {
        await (db.update(db.payments)..where((row) => row.id.equals(p.id)))
            .write(
          PaymentsCompanion(
            interestPaid: Value(p.interestPaid),
            principalPaid: Value(p.principalPaid),
          ),
        );
      }

      final splitDiff = computeSplitDiff(record.payments, reallocated);

      await db.into(db.recordAudit).insert(
            RecordAuditCompanion(
              id: Value(AppDatabase.newId()),
              entityKind: const Value(AuditEntityKind.record),
              entityId: Value(id),
              recordDisplayId: Value(record.transactionId),
              action: const Value(AuditAction.record_reopen),
              changedAt: Value(now),
              oldValue: Value(jsonEncode({
                'status': record.status.name,
                if (record.settledDate != null)
                  'settledDate': record.settledDate!.toIsoDateString(),
                if (record.calculatedInterest != null)
                  'calculatedInterest': record.calculatedInterest!.paise,
                if (splitDiff != null) 'paymentSplits': splitDiff.oldSplits,
              })),
              newValue: Value(jsonEncode({
                'status': RecordStatus.active.name,
                if (splitDiff != null) 'paymentSplits': splitDiff.newSplits,
              })),
            ),
          );

      return reopenedDraft.copyWith(payments: reallocated);
    }));
    });
  }

  @override
  Future<PaymentWithPartyLink?> getPaymentByPaymentId(String paymentId) async {
    final paymentRow = await (db.select(db.payments)
          ..where(
              (p) => p.paymentId.equals(paymentId) | p.id.equals(paymentId)))
        .getSingleOrNull();
    if (paymentRow == null) return null;

    final recordRow = await (db.select(db.records)
          ..where((r) => r.id.equals(paymentRow.recordId)))
        .getSingleOrNull();
    if (recordRow == null) return null;

    if (recordRow.type == RecordType.borrower && recordRow.borrowerId != null) {
      final b = await (db.select(db.borrowers)
            ..where((x) => x.id.equals(recordRow.borrowerId!)))
          .getSingleOrNull();
      if (b == null) return null;
      return PaymentWithPartyLink(
        paymentId: paymentRow.paymentId,
        recordId: recordRow.id,
        partyId: b.id,
        partyDisplayId: b.displayId,
        partyName: b.name,
        partyType: PartyType.borrower,
        payment: paymentFromRow(paymentRow),
        recordType: recordRow.type,
        transactionId: recordRow.transactionId,
      );
    } else if (recordRow.type == RecordType.lender &&
        recordRow.lenderId != null) {
      final l = await (db.select(db.lenders)
            ..where((x) => x.id.equals(recordRow.lenderId!)))
          .getSingleOrNull();
      if (l == null) return null;
      return PaymentWithPartyLink(
        paymentId: paymentRow.paymentId,
        recordId: recordRow.id,
        partyId: l.id,
        partyDisplayId: l.displayId,
        partyName: l.name,
        partyType: PartyType.lender,
        payment: paymentFromRow(paymentRow),
        recordType: recordRow.type,
        transactionId: recordRow.transactionId,
      );
    }

    return null;
  }

  Map<String, dynamic> _serializeItemForAudit(domain.LedgerItem item) {
    return {
      'id': item.id,
      'name': item.name,
      'itemCategory': item.itemCategory,
      if (item.description != null) 'description': item.description,
      'weightMg': item.weightMg,
      'purityBp': item.purityBp,
      'rate': item.rate.paise,
      'itemValue': item.itemValue.paise,
      'lendPercentageBp': item.lendPercentageBp,
      'lendableAmount': item.lendableAmount.paise,
      if (item.sourceItemId != null) 'sourceItemId': item.sourceItemId,
    };
  }

  bool _listEquals(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (int i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
