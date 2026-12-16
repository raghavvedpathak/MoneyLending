import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:synchronized/synchronized.dart';

import '../../clock/clock.dart';
import '../../domain/caps.dart';
import '../../domain/date_only.dart';
import '../../domain/enums.dart';
import '../../domain/repositories.dart';
import '../../domain/risk.dart' as domain;
import '../../engine/ledger_engine.dart';
import '../audit_chain.dart';
import '../database/database.dart';
import 'drift_mappers.dart';

/// Drift implementation of [ItemRateRepository] (Step 4, D35, D68, D73, D81).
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
    final lowerCategory = trimmedCategory.toLowerCase();

    return _rateUpsertLock.synchronized(() {
      return guardSqliteConstraints(() async {
        var attempt = 0;
        while (true) {
          try {
            return await db.transaction(() async {
              final now = Clock.nowUtcEpoch();

              // Check-then-branch inside transaction (case-insensitive on category + effectiveDate)
              final existing = await (db.select(db.itemRates)
                    ..where((r) =>
                        r.itemCategory.lower().equals(lowerCategory) &
                        r.effectiveDate.equalsValue(rate.effectiveDate)))
                  .getSingleOrNull();

              if (existing != null) {
                // D73: Same value for the same date writes nothing and leaves dataRevision unchanged.
                if (existing.ratePerUnit == rate.ratePerUnit) {
                  return itemRateFromRow(existing);
                }

                final canonicalName = existing.itemCategory;
                await (db.update(db.itemRates)
                      ..where((r) => r.id.equals(existing.id)))
                    .write(
                  ItemRatesCompanion(
                    ratePerUnit: Value(rate.ratePerUnit),
                    updatedAt: Value(now),
                  ),
                );

                await appendChainedAuditEntry(
                  db,
                  entityKind: AuditEntityKind.rate,
                  entityId: existing.id,
                  recordDisplayId: canonicalName,
                  action: AuditAction.rate_change,
                  changedAt: now,
                  oldValue: jsonEncode({
                    'ratePerUnit': existing.ratePerUnit.paise,
                    'effectiveDate': existing.effectiveDate.toIsoDateString(),
                  }),
                  newValue: jsonEncode({
                    'ratePerUnit': rate.ratePerUnit.paise,
                    'effectiveDate': existing.effectiveDate.toIsoDateString(),
                  }),
                );

                await db.customUpdate(
                  'UPDATE settings SET data_revision = data_revision + 1 WHERE id = 1;',
                  updates: {db.settings},
                );

                return domain.ItemRate(
                  id: existing.id,
                  itemCategory: canonicalName,
                  ratePerUnit: rate.ratePerUnit,
                  effectiveDate: existing.effectiveDate,
                  updatedAt: now,
                );
              }

              // Look up latest prior rate for this category (D73: oldValue null for first rate).
              final priorRows = await (db.select(db.itemRates)
                    ..where((r) => r.itemCategory.lower().equals(lowerCategory))
                    ..orderBy([
                      (r) => OrderingTerm.desc(r.effectiveDate),
                      (r) => OrderingTerm.desc(r.updatedAt),
                    ])
                    ..limit(1))
                  .get();
              final prior = priorRows.isEmpty ? null : priorRows.first;
              final canonicalName = prior?.itemCategory ?? trimmedCategory;

              final id = rate.id.isNotEmpty ? rate.id : AppDatabase.newId();
              await db.into(db.itemRates).insert(
                    ItemRatesCompanion(
                      id: Value(id),
                      itemCategory: Value(canonicalName),
                      ratePerUnit: Value(rate.ratePerUnit),
                      effectiveDate: Value(rate.effectiveDate),
                      updatedAt: Value(now),
                    ),
                  );

              await appendChainedAuditEntry(
                db,
                entityKind: AuditEntityKind.rate,
                entityId: id,
                recordDisplayId: canonicalName,
                action: AuditAction.rate_change,
                changedAt: now,
                oldValue: prior == null
                    ? null
                    : jsonEncode({
                        'ratePerUnit': prior.ratePerUnit.paise,
                        'effectiveDate': prior.effectiveDate.toIsoDateString(),
                      }),
                newValue: jsonEncode({
                  'ratePerUnit': rate.ratePerUnit.paise,
                  'effectiveDate': rate.effectiveDate.toIsoDateString(),
                }),
              );

              await db.customUpdate(
                'UPDATE settings SET data_revision = data_revision + 1 WHERE id = 1;',
                updates: {db.settings},
              );

              return domain.ItemRate(
                id: id,
                itemCategory: canonicalName,
                ratePerUnit: rate.ratePerUnit,
                effectiveDate: rate.effectiveDate,
                updatedAt: now,
              );
            });
          } on Object catch (e) {
            if (attempt >= 3 || !isRetryableSqliteConflict(e)) {
              rethrow;
            }
            attempt++;
            await Future<void>.delayed(Duration(milliseconds: 5 * attempt));
          }
        }
      });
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

  /// Gold and Silver first (preserving stored spelling if a rate exists),
  /// then other categories sorted A–Z case-insensitively (D81).
  List<domain.ItemCategoryRate> _categoriesFromRows(List<ItemRate> rows) {
    final latestByLower = <String, domain.ItemRate>{};
    for (final row in rows) {
      final key = row.itemCategory.trim().toLowerCase();
      latestByLower.putIfAbsent(key, () => itemRateFromRow(row));
    }

    final result = <domain.ItemCategoryRate>[];
    final consumedKeys = <String>{};

    for (final builtIn in builtInItemCategories) {
      final key = builtIn.toLowerCase();
      consumedKeys.add(key);
      final existing = latestByLower[key];
      result.add(
        domain.ItemCategoryRate(
          category: existing?.itemCategory ?? builtIn,
          rate: existing,
        ),
      );
    }

    final extras = latestByLower.entries
        .where((e) => !consumedKeys.contains(e.key))
        .map((e) => e.value)
        .toList()
      ..sort(
        (a, b) => a.itemCategory
            .toLowerCase()
            .compareTo(b.itemCategory.toLowerCase()),
      );

    for (final extra in extras) {
      result.add(
        domain.ItemCategoryRate(
          category: extra.itemCategory,
          rate: extra,
        ),
      );
    }

    return result;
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
  Stream<List<domain.ItemCategoryRate>> watchCategories() {
    return (db.select(db.itemRates)
          ..orderBy([
            (r) => OrderingTerm.desc(r.effectiveDate),
            (r) => OrderingTerm.desc(r.updatedAt),
          ]))
        .watch()
        .map(_categoriesFromRows);
  }

  @override
  Future<List<domain.ItemCategoryRate>> getCategoriesOnce() async {
    final rows = await (db.select(db.itemRates)
          ..orderBy([
            (r) => OrderingTerm.desc(r.effectiveDate),
            (r) => OrderingTerm.desc(r.updatedAt),
          ]))
        .get();
    return _categoriesFromRows(rows);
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
