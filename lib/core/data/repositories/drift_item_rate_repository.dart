import 'package:drift/drift.dart';
import 'package:synchronized/synchronized.dart';

import '../../clock/clock.dart';
import '../../domain/date_only.dart';
import '../../domain/repositories.dart';
import '../../domain/risk.dart' as domain;
import '../../engine/ledger_engine.dart';
import '../database/database.dart';
import 'drift_mappers.dart';

/// Drift implementation of [ItemRateRepository] (§4).
class DriftItemRateRepository implements ItemRateRepository {
  final AppDatabase db;
  final Lock _rateUpsertLock;

  DriftItemRateRepository(
    this.db, {
    Lock? rateUpsertLock,
  }) : _rateUpsertLock = rateUpsertLock ?? Lock();

  @override
  Future<domain.ItemRate> upsertRate(domain.ItemRate rate) async {
    validateMarketRate(rate);
    final trimmedCategory = rate.itemCategory.trim();

    return _rateUpsertLock.synchronized(() {
      return guardSqliteConstraints(() => db.transactionWithDataRevisionRetry(() async {
        final now = Clock.nowUtcEpoch();

        // Check-then-branch inside transaction (case-insensitive on category + effectiveDate)
        final existing = await (db.select(db.itemRates)
              ..where((r) =>
                  r.itemCategory.lower().equals(trimmedCategory.toLowerCase()) &
                  r.effectiveDate.equalsValue(rate.effectiveDate)))
            .getSingleOrNull();

        if (existing != null) {
          await (db.update(db.itemRates)..where((r) => r.id.equals(existing.id)))
              .write(
            ItemRatesCompanion(
              itemCategory: Value(trimmedCategory),
              ratePerUnit: Value(rate.ratePerUnit),
              updatedAt: Value(now),
            ),
          );
          return domain.ItemRate(
            id: existing.id,
            itemCategory: trimmedCategory,
            ratePerUnit: rate.ratePerUnit,
            effectiveDate: existing.effectiveDate,
            updatedAt: now,
          );
        }

        final id = rate.id.isNotEmpty ? rate.id : AppDatabase.newId();
        await db.into(db.itemRates).insert(
              ItemRatesCompanion(
                id: Value(id),
                itemCategory: Value(trimmedCategory),
                ratePerUnit: Value(rate.ratePerUnit),
                effectiveDate: Value(rate.effectiveDate),
                updatedAt: Value(now),
              ),
            );

        return domain.ItemRate(
          id: id,
          itemCategory: trimmedCategory,
          ratePerUnit: rate.ratePerUnit,
          effectiveDate: rate.effectiveDate,
          updatedAt: now,
        );
      }));
    });
  }

  List<domain.ItemRate> _latestPerCategory(List<ItemRate> rows) {
    final seen = <String, domain.ItemRate>{};
    for (final row in rows) {
      final key = row.itemCategory.trim().toLowerCase();
      seen.putIfAbsent(key, () => itemRateFromRow(row));
    }
    return seen.values.toList();
  }

  @override
  Stream<List<domain.ItemRate>> watchCurrentRates() {
    return (db.select(db.itemRates)
          ..orderBy([
            (r) => OrderingTerm.desc(r.effectiveDate),
            (r) => OrderingTerm.desc(r.updatedAt),
          ]))
        .watch()
        .map(_latestPerCategory);
  }

  @override
  Future<List<domain.ItemRate>> getCurrentRatesOnce() async {
    final rows = await (db.select(db.itemRates)
          ..orderBy([
            (r) => OrderingTerm.desc(r.effectiveDate),
            (r) => OrderingTerm.desc(r.updatedAt),
          ]))
        .get();
    return _latestPerCategory(rows);
  }

  @override
  Future<domain.ItemRate?> getRateAsOf(String category, DateOnly date) async {
    final targetCat = category.trim().toLowerCase();
    // Latest usable rate (> 0) on or before [date]
    final rows = await (db.select(db.itemRates)
          ..where((r) => r.itemCategory.lower().equals(targetCat))
          ..orderBy([
            (r) => OrderingTerm.desc(r.effectiveDate),
            (r) => OrderingTerm.desc(r.updatedAt),
          ]))
        .get();

    for (final row in rows) {
      if (row.effectiveDate <= date && row.ratePerUnit > Money.zero) {
        return itemRateFromRow(row);
      }
    }
    return null;
  }
}
