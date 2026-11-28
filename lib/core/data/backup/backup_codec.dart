import 'dart:convert';

import 'package:drift/drift.dart';

import '../../domain/date_only.dart';
import '../../domain/enums.dart';
import '../../domain/retired_id.dart';
import '../../engine/ledger_engine.dart';
import '../database/database.dart';
import 'backup_decode.dart';

/// Full JSON backup exporter and importer for [AppDatabase].
///
/// Preserves custody links (`ledger_items.sourceItemId` and
/// `records.linkedRecordId`) across export/import round-trips while keeping
/// device-local `settings` columns untouched and defaulting omitted legacy
/// `sourceItemId` fields to `null` (§Step 6.1 Gate 6).
abstract final class BackupCodec {
  static const int currentFormatVersion = 2;

  /// Exports all portable tables from [db] as a formatted JSON string.
  static Future<String> exportJson(AppDatabase db) async {
    final borrowerRows = await db.select(db.borrowers).get();
    final lenderRows = await db.select(db.lenders).get();
    final recordRows = await db.select(db.records).get();
    final itemRows = await db.select(db.ledgerItems).get();
    final imageRows = await db.select(db.itemImages).get();
    final paymentRows = await db.select(db.payments).get();
    final rateRows = await db.select(db.itemRates).get();
    final retiredRows = await db.select(db.retiredIds).get();
    final auditRows = await db.select(db.recordAudit).get();
    final settingsRow = await (db.select(db.settings)
          ..where((s) => s.id.equals(1)))
        .getSingleOrNull();

    final payload = <String, Object?>{
      'formatVersion': currentFormatVersion,
      'schemaVersion': db.schemaVersion,
      'settings': settingsRow == null
          ? null
          : <String, Object?>{
              'name': settingsRow.name,
              'phone': settingsRow.phone,
              'address': settingsRow.address,
              'defaultInterestRate':
                  bpToExportPercent(settingsRow.defaultInterestRate),
            },
      'borrowers': [
        for (final b in borrowerRows)
          <String, Object?>{
            'id': b.id,
            'displayId': b.displayId,
            'name': b.name,
            'phone': b.phone,
            'address': b.address,
            'photoFile': b.photoFile,
            'createdAt': b.createdAt,
            'updatedAt': b.updatedAt,
          },
      ],
      'lenders': [
        for (final l in lenderRows)
          <String, Object?>{
            'id': l.id,
            'displayId': l.displayId,
            'lenderType': l.lenderType.name,
            'name': l.name,
            'phone': l.phone,
            'institutionDetails': l.institutionDetails,
            'notes': l.notes,
            'createdAt': l.createdAt,
            'updatedAt': l.updatedAt,
          },
      ],
      'records': [
        for (final r in recordRows)
          <String, Object?>{
            'id': r.id,
            'transactionId': r.transactionId,
            'type': r.type.toWireString(),
            'borrowerId': r.borrowerId,
            'lenderId': r.lenderId,
            'startDate': r.startDate.toIsoDateString(),
            'principalAmount': r.principalAmount.toExportNum(),
            'interestRate': bpToExportPercent(r.interestRate),
            'endDate': r.endDate?.toIsoDateString(),
            'status': r.status.name,
            'settledDate': r.settledDate?.toIsoDateString(),
            'calculatedInterest': r.calculatedInterest?.toExportNum(),
            'linkedRecordId': r.linkedRecordId,
            'createdAt': r.createdAt,
            'updatedAt': r.updatedAt,
          },
      ],
      'ledgerItems': [
        for (final item in itemRows)
          <String, Object?>{
            'id': item.id,
            'recordId': item.recordId,
            'name': item.name,
            'itemCategory': item.itemCategory,
            'description': item.description,
            'weight': mgToExportGrams(item.weight),
            'purity': bpToExportPercent(item.purity),
            'rate': item.rate.toExportNum(),
            'itemValue': item.itemValue.toExportNum(),
            'lendPercentage': bpToExportPercent(item.lendPercentage),
            'lendableAmount': item.lendableAmount.toExportNum(),
            'sourceItemId': item.sourceItemId,
          },
      ],
      'itemImages': [
        for (final img in imageRows)
          <String, Object?>{
            'id': img.id,
            'itemId': img.itemId,
            'file': img.file,
            'createdAt': img.createdAt,
            'sortOrder': img.sortOrder,
          },
      ],
      'payments': [
        for (final p in paymentRows)
          <String, Object?>{
            'id': p.id,
            'recordId': p.recordId,
            'amount': p.amount.toExportNum(),
            'date': p.date.toIsoDateString(),
            'notes': p.notes,
            'interestPaid': p.interestPaid.toExportNum(),
            'principalPaid': p.principalPaid.toExportNum(),
            'paymentId': p.paymentId,
          },
      ],
      'itemRates': [
        for (final rate in rateRows)
          <String, Object?>{
            'id': rate.id,
            'itemCategory': rate.itemCategory,
            'ratePerUnit': rate.ratePerUnit.toExportNum(),
            'effectiveDate': rate.effectiveDate.toIsoDateString(),
            'updatedAt': rate.updatedAt,
          },
      ],
      'retiredIds': [
        for (final ret in retiredRows)
          <String, Object?>{
            'kind': ret.kind.value,
            'displayId': ret.displayId,
            'retiredAt': ret.retiredAt,
          },
      ],
      'recordAudit': [
        for (final a in auditRows)
          <String, Object?>{
            'id': a.id,
            'entityKind': a.entityKind.name,
            'entityId': a.entityId,
            'recordDisplayId': a.recordDisplayId,
            'action': a.action.name,
            'changedAt': a.changedAt,
            'oldValue': a.oldValue,
            'newValue': a.newValue,
          },
      ],
    };

    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  /// Replaces database portable data atomically from [jsonText].
  ///
  /// Uses parent-before-child ordering so `records.linkedRecordId` and
  /// `ledger_items.sourceItemId` foreign keys are satisfied under
  /// `PRAGMA foreign_keys = ON`. Legacy backups without `sourceItemId` cleanly
  /// default that column to `null`.
  static Future<void> importJson(
    AppDatabase db,
    String jsonText, {
    bool strict = false,
  }) async {
    final decoded = jsonDecode(jsonText);
    if (decoded is! Map<String, Object?>) {
      throw const FormatException('Backup JSON root must be an object');
    }

    final settingsMap = decoded['settings'] as Map<String, Object?>?;
    final borrowerMaps = _mapList(decoded['borrowers']);
    final lenderMaps = _mapList(decoded['lenders']);
    final recordMaps = _mapList(decoded['records']);
    final itemMaps = _mapList(decoded['ledgerItems'] ?? decoded['ledger_items']);
    final imageMaps = _mapList(decoded['itemImages'] ?? decoded['item_images']);
    final paymentMaps = _mapList(decoded['payments']);
    final rateMaps = _mapList(decoded['itemRates'] ?? decoded['item_rates']);
    final retiredMaps = _mapList(decoded['retiredIds'] ?? decoded['retired_ids']);
    final auditMaps = _mapList(decoded['recordAudit'] ?? decoded['record_audit']);

    await db.transactionWithDataRevision(() async {
      // Clear child tables first, breaking self-references safely for FK=ON.
      await db.delete(db.itemImages).go();
      await db.delete(db.payments).go();
      await (db.update(db.ledgerItems))
          .write(const LedgerItemsCompanion(sourceItemId: Value(null)));
      await db.delete(db.ledgerItems).go();
      await (db.update(db.records))
          .write(const RecordsCompanion(linkedRecordId: Value(null)));
      await db.delete(db.records).go();
      await db.delete(db.borrowers).go();
      await db.delete(db.lenders).go();
      await db.delete(db.itemRates).go();
      await db.delete(db.retiredIds).go();
      await db.delete(db.recordAudit).go();

      if (settingsMap != null) {
        final existingSettings = await (db.select(db.settings)
              ..where((s) => s.id.equals(1)))
            .getSingleOrNull();
        final defaultRateBp = BackupDecode.decodePercentage(
          _asNum(settingsMap['defaultInterestRate'], defaultVal: 2),
          strict: strict,
          field: 'settings.defaultInterestRate',
        );
        final companion = SettingsCompanion(
          id: const Value(1),
          name: Value((settingsMap['name'] as String?) ?? ''),
          phone: Value((settingsMap['phone'] as String?) ?? ''),
          address: Value((settingsMap['address'] as String?) ?? ''),
          defaultInterestRate: Value(defaultRateBp),
        );
        if (existingSettings == null) {
          await db.into(db.settings).insert(companion);
        } else {
          await (db.update(db.settings)..where((s) => s.id.equals(1)))
              .write(companion);
        }
      }

      for (final b in borrowerMaps) {
        await db.into(db.borrowers).insert(
              BorrowersCompanion.insert(
                id: b['id'] as String,
                displayId: b['displayId'] as String,
                name: b['name'] as String,
                phone: (b['phone'] as String?) ?? '',
                address: (b['address'] as String?) ?? '',
                photoFile: Value(b['photoFile'] as String?),
                createdAt: _parseEpoch(b['createdAt']),
                updatedAt: _parseEpoch(b['updatedAt']),
              ),
            );
      }

      for (final l in lenderMaps) {
        await db.into(db.lenders).insert(
              LendersCompanion.insert(
                id: l['id'] as String,
                displayId: l['displayId'] as String,
                lenderType: BackupDecode.decodeLenderType(
                  (l['lenderType'] as String?) ?? 'individual',
                ),
                name: l['name'] as String,
                phone: (l['phone'] as String?) ?? '',
                institutionDetails: Value(l['institutionDetails'] as String?),
                notes: Value(l['notes'] as String?),
                createdAt: _parseEpoch(l['createdAt']),
                updatedAt: _parseEpoch(l['updatedAt']),
              ),
            );
      }

      final orderedRecords = _orderByDependency(
        recordMaps,
        idOf: (m) => m['id'] as String,
        parentOf: (m) => m['linkedRecordId'] as String?,
      );
      for (final r in orderedRecords) {
        final txId = r['transactionId'] as String;
        final calcInterestRaw = r['calculatedInterest'];
        await db.into(db.records).insert(
              RecordsCompanion.insert(
                id: r['id'] as String,
                transactionId: txId,
                type: BackupDecode.decodeRecordType(r['type'] as String),
                borrowerId: Value(r['borrowerId'] as String?),
                lenderId: Value(r['lenderId'] as String?),
                startDate: DateOnly.parse(r['startDate'] as String),
                principalAmount: BackupDecode.decodeRupees(
                  _asNum(r['principalAmount']),
                  strict: strict,
                  transactionId: txId,
                  field: 'principalAmount',
                ),
                interestRate: BackupDecode.decodePercentage(
                  _asNum(r['interestRate']),
                  strict: strict,
                  transactionId: txId,
                  field: 'interestRate',
                ),
                endDate: Value(
                  (r['endDate'] as String?) != null
                      ? DateOnly.parse(r['endDate'] as String)
                      : null,
                ),
                status: BackupDecode.decodeRecordStatus(
                  (r['status'] as String?) ?? 'active',
                ),
                settledDate: Value(
                  (r['settledDate'] as String?) != null
                      ? DateOnly.parse(r['settledDate'] as String)
                      : null,
                ),
                calculatedInterest: Value(
                  calcInterestRaw == null
                      ? null
                      : BackupDecode.decodeRupees(
                          _asNum(calcInterestRaw),
                          strict: strict,
                          transactionId: txId,
                          field: 'calculatedInterest',
                        ),
                ),
                linkedRecordId: Value(r['linkedRecordId'] as String?),
                createdAt: _parseEpoch(r['createdAt']),
                updatedAt: _parseEpoch(r['updatedAt']),
              ),
            );
      }

      final orderedItems = _orderByDependency(
        itemMaps,
        idOf: (m) => m['id'] as String,
        parentOf: (m) => m['sourceItemId'] as String?,
      );
      for (final item in orderedItems) {
        final itemId = item['id'] as String;
        await db.into(db.ledgerItems).insert(
              LedgerItemsCompanion.insert(
                id: itemId,
                recordId: item['recordId'] as String,
                name: item['name'] as String,
                itemCategory: (item['itemCategory'] as String?) ?? '',
                description: Value(item['description'] as String?),
                weight: BackupDecode.decodeGrams(
                  _asNum(item['weight']),
                  strict: strict,
                  transactionId: itemId,
                  field: 'weight',
                ),
                purity: BackupDecode.decodePercentage(
                  _asNum(item['purity']),
                  strict: strict,
                  transactionId: itemId,
                  field: 'purity',
                ),
                rate: BackupDecode.decodeRupees(
                  _asNum(item['rate']),
                  strict: strict,
                  transactionId: itemId,
                  field: 'rate',
                ),
                itemValue: BackupDecode.decodeRupees(
                  _asNum(item['itemValue']),
                  strict: strict,
                  transactionId: itemId,
                  field: 'itemValue',
                ),
                lendPercentage: BackupDecode.decodePercentage(
                  _asNum(item['lendPercentage']),
                  strict: strict,
                  transactionId: itemId,
                  field: 'lendPercentage',
                ),
                lendableAmount: BackupDecode.decodeRupees(
                  _asNum(item['lendableAmount']),
                  strict: strict,
                  transactionId: itemId,
                  field: 'lendableAmount',
                ),
                sourceItemId: Value(item['sourceItemId'] as String?),
              ),
            );
      }

      for (final img in imageMaps) {
        await db.into(db.itemImages).insert(
              ItemImagesCompanion.insert(
                id: img['id'] as String,
                itemId: img['itemId'] as String,
                file: img['file'] as String,
                createdAt: _parseEpoch(img['createdAt']),
                sortOrder: (img['sortOrder'] as int?) ?? 0,
              ),
            );
      }

      for (final p in paymentMaps) {
        final payId = p['paymentId'] as String;
        await db.into(db.payments).insert(
              PaymentsCompanion.insert(
                id: p['id'] as String,
                recordId: p['recordId'] as String,
                amount: BackupDecode.decodeRupees(
                  _asNum(p['amount']),
                  strict: strict,
                  transactionId: payId,
                  field: 'amount',
                ),
                date: DateOnly.parse(p['date'] as String),
                notes: Value(p['notes'] as String?),
                interestPaid: BackupDecode.decodeRupees(
                  _asNum(p['interestPaid']),
                  strict: strict,
                  transactionId: payId,
                  field: 'interestPaid',
                ),
                principalPaid: BackupDecode.decodeRupees(
                  _asNum(p['principalPaid']),
                  strict: strict,
                  transactionId: payId,
                  field: 'principalPaid',
                ),
                paymentId: payId,
              ),
            );
      }

      for (final rate in rateMaps) {
        await db.into(db.itemRates).insert(
              ItemRatesCompanion.insert(
                id: rate['id'] as String,
                itemCategory: rate['itemCategory'] as String,
                ratePerUnit: BackupDecode.decodeRupees(
                  _asNum(rate['ratePerUnit']),
                  strict: strict,
                  field: 'itemRate.ratePerUnit',
                ),
                effectiveDate: DateOnly.parse(rate['effectiveDate'] as String),
                updatedAt: _parseEpoch(rate['updatedAt']),
              ),
            );
      }

      for (final ret in retiredMaps) {
        await db.into(db.retiredIds).insert(
              RetiredIdsCompanion.insert(
                kind: IdKind.fromValue(ret['kind'] as String),
                displayId: ret['displayId'] as String,
                retiredAt: _parseEpoch(ret['retiredAt']),
              ),
            );
      }

      for (final a in auditMaps) {
        await db.into(db.recordAudit).insert(
              RecordAuditCompanion.insert(
                id: a['id'] as String,
                entityKind:
                    AuditEntityKind.values.byName(a['entityKind'] as String),
                entityId: a['entityId'] as String,
                recordDisplayId: a['recordDisplayId'] as String,
                action: AuditAction.values.byName(a['action'] as String),
                changedAt: _parseEpoch(a['changedAt']),
                oldValue: Value(a['oldValue'] as String?),
                newValue: Value(a['newValue'] as String?),
              ),
            );
      }
    });
  }

  static List<Map<String, Object?>> _mapList(Object? raw) {
    if (raw == null) return const [];
    return [for (final item in raw as List<Object?>) item as Map<String, Object?>];
  }

  static num _asNum(Object? raw, {num? defaultVal}) {
    if (raw == null) {
      if (defaultVal != null) return defaultVal;
      throw const FormatException('Missing numeric field in backup JSON');
    }
    if (raw is num) return raw;
    if (raw is String) return num.parse(raw);
    throw FormatException('Expected number in backup JSON, got $raw');
  }

  static int _parseEpoch(Object? raw) {
    if (raw is int) return raw;
    if (raw is String) return DateTime.parse(raw).toUtc().millisecondsSinceEpoch;
    throw FormatException('Expected epoch int or ISO date, got $raw');
  }

  /// Orders rows so every self-referenced parent appears before its children.
  static List<Map<String, Object?>> _orderByDependency(
    List<Map<String, Object?>> rows, {
    required String Function(Map<String, Object?>) idOf,
    required String? Function(Map<String, Object?>) parentOf,
  }) {
    final ordered = <Map<String, Object?>>[];
    final remaining = List<Map<String, Object?>>.from(rows);
    final placed = <String>{};

    while (remaining.isNotEmpty) {
      var progressed = false;
      final nextRemaining = <Map<String, Object?>>[];
      for (final row in remaining) {
        final parentId = parentOf(row);
        if (parentId == null || parentId.isEmpty || placed.contains(parentId)) {
          ordered.add(row);
          placed.add(idOf(row));
          progressed = true;
        } else {
          nextRemaining.add(row);
        }
      }
      if (!progressed) {
        ordered.addAll(nextRemaining);
        break;
      }
      remaining
        ..clear()
        ..addAll(nextRemaining);
    }
    return ordered;
  }
}
