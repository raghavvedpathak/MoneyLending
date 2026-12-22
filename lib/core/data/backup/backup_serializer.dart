import 'dart:convert';
import 'dart:typed_data';

import 'package:uuid/uuid.dart';

import '../../clock/clock.dart';
import '../../domain/advance.dart';
import '../../domain/app_settings.dart';
import '../../domain/audit_entry.dart';
import '../../domain/backup_models.dart';
import '../../domain/caps.dart';
import '../../domain/date_only.dart';
import '../../domain/enums.dart';
import '../../domain/exceptions.dart';
import '../../domain/ledger_item.dart';
import '../../domain/ledger_record.dart';
import '../../domain/party.dart';
import '../../domain/payment.dart';
import '../../domain/photo_store.dart';
import '../../domain/record_type.dart';
import '../../domain/retired_id.dart';
import '../../domain/risk.dart';
import '../../engine/ledger_engine.dart';
import '../../ui/app_text.dart';
import 'backup_decode.dart';
import 'backup_dtos.dart';
import 'backup_manifest.dart';

export '../../domain/backup_models.dart' show BackupSemVer;

/// Builds `yyyyMMdd-HHmmss` strictly from integer date/time components (R69-4).
///
/// Never uses `DateFormat` (avoids locale digits) or `toIso8601String()` (avoids colons).
String backupStamp(DateTime dt) {
  final y = dt.year.toString().padLeft(4, '0');
  final m = dt.month.toString().padLeft(2, '0');
  final d = dt.day.toString().padLeft(2, '0');
  final hh = dt.hour.toString().padLeft(2, '0');
  final mm = dt.minute.toString().padLeft(2, '0');
  final ss = dt.second.toString().padLeft(2, '0');
  return '$y$m$d-$hh$mm$ss';
}

/// In-memory database snapshot ready for JSON encoding or photo counting.
class DatabaseBackupSnapshot {
  final int dataRevision;
  final AppSettings? settings;
  final List<ItemRate> itemRates;
  final List<Borrower> borrowers;
  final List<Lender> lenders;
  final List<LedgerRecord> records;
  final List<RetiredId> retiredIds;
  final List<AuditEntry> auditEntries;

  const DatabaseBackupSnapshot({
    required this.dataRevision,
    required this.settings,
    required this.itemRates,
    required this.borrowers,
    required this.lenders,
    required this.records,
    required this.retiredIds,
    required this.auditEntries,
  });

  /// All relative photo paths referenced in this snapshot (for backup photo copy).
  List<({String relativePath, PhotoFolder folder})> referencedPhotos() {
    final result = <({String relativePath, PhotoFolder folder})>[];
    final seen = <String>{};
    for (final b in borrowers) {
      final path = b.photoFile;
      if (path != null && path.trim().isNotEmpty && seen.add(path)) {
        result.add((relativePath: path, folder: PhotoFolder.borrowers));
      }
    }
    for (final rec in records) {
      for (final item in rec.items) {
        for (final img in item.images) {
          if (img.file.trim().isNotEmpty && seen.add(img.file)) {
            result.add((relativePath: img.file, folder: PhotoFolder.ornaments));
          }
        }
      }
    }
    return result;
  }
}

/// Fully validated, converted domain payload produced by [BackupSerializer.prepareImport].
class ValidatedBackupImport {
  final BackupSemVer? sourceVersion;
  final bool hasInternalIds;
  final String? exportedAt;
  final BackupSettings? settingsDto;
  final int? settingsDefaultRateBp;
  final String? resolvedDefaultItemCategory;
  final BackupManifest? manifest;
  final List<ItemRate>? itemRates;
  final List<Borrower> borrowers;
  final List<Lender> lenders;
  final List<LedgerRecord> records;
  final List<RetiredId> retiredIds;
  final List<AuditEntry>? auditEntries;
  final int roundedValueCount;
  final int resplitActiveRecordCount;
  final Money beforeTotalDue;
  final Money afterTotalDue;
  final Money deltaTotalDue;
  final int settledSplitMismatchCount;
  final Set<String> expectedPhotoRelativePaths;

  const ValidatedBackupImport({
    required this.sourceVersion,
    required this.hasInternalIds,
    required this.exportedAt,
    required this.settingsDto,
    required this.settingsDefaultRateBp,
    this.resolvedDefaultItemCategory,
    this.manifest,
    required this.itemRates,
    required this.borrowers,
    required this.lenders,
    required this.records,
    required this.retiredIds,
    required this.auditEntries,
    required this.roundedValueCount,
    required this.resplitActiveRecordCount,
    required this.beforeTotalDue,
    required this.afterTotalDue,
    required this.deltaTotalDue,
    required this.settledSplitMismatchCount,
    required this.expectedPhotoRelativePaths,
  });

  int get totalPaymentCount {
    int count = 0;
    for (final r in records) {
      count += r.payments.length;
    }
    return count;
  }

  int get totalAdvanceCount {
    var count = 0;
    for (final r in records) {
      count += r.advances.length;
    }
    return count;
  }

  int get totalPhotoEntryCount => expectedPhotoRelativePaths.length;

  bool get hasManifest => manifest != null;
}

/// Pure JSON Backup Serializer & Legacy/1.7 Importer (§Step 10, D5, D17, D18, D31, D95).
abstract final class BackupSerializer {
  static const String currentVersion = '1.7';
  static const BackupSemVer maxSupportedVersion = BackupSemVer(1, 7);
  static const BackupSemVer strictPrecisionMinVersion = BackupSemVer(1, 5);
  static const Uuid _uuid = Uuid();

  /// Encodes [snapshot] into compact UTF-8 JSON Backup 1.6 bytes with trailing
  /// D84 integrity `manifest` and `payloadSha256` (normative Rev 6.32 Step 10).
  static Future<({Uint8List utf8Bytes, BackupManifest manifest})>
      encodeSnapshotWithManifest(
    DatabaseBackupSnapshot snapshot, {
    required DateTime exportedAtUtc,
  }) async {
    final wrapper = snapshotToWrapper(snapshot, exportedAtUtc: exportedAtUtc);
    final payloadBytes = _encodePayloadBytesWithoutClosingBrace(wrapper);
    final shaHex = await BackupManifestCodec.computePayloadSha256(payloadBytes);
    final manifest = BackupManifestCodec.buildFromSnapshot(
      snapshot,
      payloadSha256: shaHex,
    );
    final suffix = utf8.encode(',"manifest":${jsonEncode(manifest.toJson())}}');
    final combined = Uint8List(payloadBytes.length + suffix.length)
      ..setRange(0, payloadBytes.length, payloadBytes)
      ..setRange(payloadBytes.length, payloadBytes.length + suffix.length, suffix);
    return (utf8Bytes: combined, manifest: manifest);
  }

  /// Synchronous compact UTF-8 JSON 1.6 encoder (no manifest; used for data-only share
  /// or sync fixtures). For folder backups and safety copies use [encodeSnapshotWithManifest].
  static String encodeSnapshot(
    DatabaseBackupSnapshot snapshot, {
    required DateTime exportedAtUtc,
  }) {
    final wrapper = snapshotToWrapper(snapshot, exportedAtUtc: exportedAtUtc);
    final payloadBytes = _encodePayloadBytesWithoutClosingBrace(wrapper);
    return '${utf8.decode(payloadBytes)}}';
  }

  /// Produces compact UTF-8 JSON bytes in exact D84 fixed key order up to (not including)
  /// the closing `}` so `,"manifest":{...}}` appends directly while hashing the prefix.
  static Uint8List _encodePayloadBytesWithoutClosingBrace(
    BackupWrapper wrapper,
  ) {
    final map = wrapperToWireMap(wrapper)..remove('manifest');
    final compact = jsonEncode(map);
    // Strip the final `}` so the caller either appends `,"manifest":{...}}` or `}`.
    final prefix = compact.substring(0, compact.length - 1);
    return Uint8List.fromList(utf8.encode(prefix));
  }

  /// Converts a [DatabaseBackupSnapshot] to Freezed [BackupWrapper] (1.6)
  /// with every table deterministically sorted in primary-key order (D84).
  static BackupWrapper snapshotToWrapper(
    DatabaseBackupSnapshot snapshot, {
    required DateTime exportedAtUtc,
  }) {
    final s = snapshot.settings;

    final sortedRates = List<ItemRate>.from(snapshot.itemRates)
      ..sort((a, b) => a.id.compareTo(b.id));
    final sortedBorrowers = List<Borrower>.from(snapshot.borrowers)
      ..sort((a, b) => a.id.compareTo(b.id));
    final sortedLenders = List<Lender>.from(snapshot.lenders)
      ..sort((a, b) => a.id.compareTo(b.id));
    final sortedRecords = List<LedgerRecord>.from(snapshot.records)
      ..sort((a, b) => a.id.compareTo(b.id));
    final sortedAdvances = <Advance>[
      for (final r in sortedRecords) ...r.advances,
    ]..sort((a, b) => a.id.compareTo(b.id));
    final sortedRetired = List<RetiredId>.from(snapshot.retiredIds)
      ..sort((a, b) {
        final k = a.kind.value.compareTo(b.kind.value);
        return k != 0 ? k : a.id.compareTo(b.id);
      });
    final sortedAudit = List<AuditEntry>.from(snapshot.auditEntries)
      ..sort((a, b) => a.id.compareTo(b.id));

    return BackupWrapper(
      backupVersion: currentVersion,
      exportedAt: exportedAtUtc.toUtc().toIso8601String(),
      settings: s == null
          ? null
          : BackupSettings(
              name: s.name,
              phone: s.phone,
              address: s.address,
              defaultInterestRate: bpToExportPercent(s.defaultInterestRate),
              defaultItemCategory: s.defaultItemCategory,
            ),
      itemRates: [
        for (final r in sortedRates)
          BackupItemRate(
            id: r.id,
            itemCategory: r.itemCategory,
            ratePerUnit: r.ratePerUnit.toExportNum(),
            effectiveDate: r.effectiveDate.toBackupString(),
            updatedAt: r.updatedAt,
          ),
      ],
      borrowers: [
        for (final b in sortedBorrowers)
          BackupBorrower(
            id: b.id,
            displayId: b.displayId,
            name: b.name,
            phone: b.phone,
            address: b.address ?? '',
            photoFile: b.photoFile != null && b.photoFile!.trim().isNotEmpty
                ? b.photoFile
                : null,
            createdAt: b.createdAt,
            updatedAt: b.updatedAt,
          ),
      ],
      lenders: [
        for (final l in sortedLenders)
          BackupLender(
            id: l.id,
            displayId: l.displayId,
            lenderType: l.lenderType == LenderType.institution
                ? 'institution'
                : 'individual',
            name: l.name,
            phone: l.phone,
            institutionDetails: l.institutionDetails,
            createdAt: l.createdAt,
            updatedAt: l.updatedAt,
          ),
      ],
      records: [
        for (final r in sortedRecords)
          () {
            final sortedItems = List<LedgerItem>.from(r.items)
              ..sort((a, b) {
                final c = a.sortOrder.compareTo(b.sortOrder);
                return c != 0 ? c : a.id.compareTo(b.id);
              });
            final sortedPayments = List<Payment>.from(r.payments)
              ..sort((a, b) => a.id.compareTo(b.id));
            return BackupRecord(
              id: r.id,
              transactionId: r.transactionId,
              type: r.type.toWireString(),
              borrowerId: r.borrowerId,
              lenderId: r.lenderId,
              startDate: r.startDate.toBackupString(),
              principalAmount: r.principalAmount.toExportNum(),
              interestRate: bpToExportPercent(r.interestRate),
              endDate: r.endDate != null ? r.endDate!.toBackupString() : '',
              status: r.status.name,
              settledDate: r.settledDate?.toBackupString(),
              calculatedInterest: r.calculatedInterest?.toExportNum(),
              linkedRecordId: r.linkedRecordId,
              createdAt: r.createdAt,
              updatedAt: r.updatedAt,
              items: [
                for (var itemIdx = 0; itemIdx < sortedItems.length; itemIdx++)
                  () {
                    final item = sortedItems[itemIdx];
                    final sortedImgs = List<ItemImage>.from(item.images)
                      ..sort((a, b) {
                        final c = a.sortOrder.compareTo(b.sortOrder);
                        return c != 0 ? c : a.id.compareTo(b.id);
                      });
                    return BackupItem(
                      id: item.id,
                      recordId: item.recordId,
                      name: item.name,
                      itemCategory: item.itemCategory,
                      description: item.description,
                      weight: mgToExportGrams(item.weightMg),
                      purity: bpToExportPercent(item.purityBp),
                      rate: item.rate.toExportNum(),
                      itemValue: item.itemValue.toExportNum(),
                      lendPercentage: bpToExportPercent(item.lendPercentageBp),
                      lendableAmount: item.lendableAmount.toExportNum(),
                      sourceItemId: item.sourceItemId,
                      sortOrder: item.sortOrder,
                      images: [
                        for (final img in sortedImgs)
                          BackupItemImage(
                            id: img.id,
                            itemId: img.itemId,
                            file: img.file,
                            createdAt: img.createdAt,
                            sortOrder: img.sortOrder,
                          ),
                      ],
                    );
                  }(),
              ],
              payments: [
                for (final p in sortedPayments)
                  BackupPayment(
                    id: p.id,
                    recordId: p.recordId,
                    amount: p.amount.toExportNum(),
                    date: p.date.toBackupString(),
                    notes: p.notes,
                    interestPaid: p.interestPaid.toExportNum(),
                    principalPaid: p.principalPaid.toExportNum(),
                    paymentId: p.paymentId,
                  ),
              ],
            );
          }(),
      ],
      advances: [
        for (final adv in sortedAdvances)
          BackupAdvance(
            id: adv.id,
            recordId: adv.recordId,
            advanceId: adv.advanceId,
            amount: adv.amount.toExportNum(),
            date: adv.date.toIsoDateString(),
            notes: adv.notes,
            createdAt: adv.createdAt,
          ),
      ],
      retiredIds: [
        for (final ret in sortedRetired)
          BackupRetiredId(
            kind: ret.kind.value,
            displayId: ret.id,
            retiredAt: ret.retiredAt.toUtc().millisecondsSinceEpoch,
          ),
      ],
      auditLog: [
        for (final a in sortedAudit)
          BackupAuditEntry(
            id: a.id,
            entityKind: a.entityKind.name,
            entityId: a.entityId,
            recordDisplayId: a.recordDisplayId,
            action: a.action.name,
            changedAt: a.changedAt,
            oldValue: a.oldValue,
            newValue: a.newValue,
            prevHash: a.prevHash,
            hash: a.hash.isEmpty ? null : a.hash,
          ),
      ],
    );
  }

  /// Emits exact 1.7 wire map in D84 fixed key order (`manifest` LAST when present).
  static Map<String, Object?> wrapperToWireMap(BackupWrapper wrapper) {
    return <String, Object?>{
      if (wrapper.backupVersion != null) 'backupVersion': wrapper.backupVersion,
      if (wrapper.exportedAt != null) 'exportedAt': wrapper.exportedAt,
      if (wrapper.settings != null) 'settings': wrapper.settings!.toJson(),
      if (wrapper.itemRates != null)
        'itemRates': [for (final r in wrapper.itemRates!) r.toJson()],
      'borrowers': [for (final b in wrapper.borrowers) b.toJson()],
      if (wrapper.lenders != null)
        'lenders': [for (final l in wrapper.lenders!) l.toJson()],
      'records': [for (final r in wrapper.records) r.toJson()],
      'advances': [for (final a in wrapper.advances) a.toJson()],
      'retiredIds': [for (final r in wrapper.retiredIds) r.toJson()],
      if (wrapper.auditLog != null)
        'auditLog': [for (final a in wrapper.auditLog!) a.toJson()],
      if (wrapper.manifest != null) 'manifest': wrapper.manifest!.toJson(),
    };
  }

  /// Coerces date-only strings (`YYYY-MM-DD`) to `YYYY-MM-DDT00:00:00` (migrate1_1To1_2).
  static Map<String, Object?> migrate1_1To1_2(Map<String, Object?> raw) {
    String coerceDateTimeStr(String s) {
      final t = s.trim();
      if (RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(t)) {
        return '${t}T00:00:00';
      }
      return t;
    }

    final copy = Map<String, Object?>.from(raw);
    for (final listKey in const [
      'borrowers',
      'customers',
      'lenders',
      'records',
      'retiredIds',
      'retired_ids',
    ]) {
      final rawList = copy[listKey];
      if (rawList is! List) continue;
      final outList = <Object?>[];
      for (final elem in rawList) {
        if (elem is! Map) {
          outList.add(elem);
          continue;
        }
        final m = Map<String, Object?>.from(elem);
        for (final dtKey in const ['createdAt', 'updatedAt', 'retiredAt']) {
          final v = m[dtKey];
          if (v is String && v.trim().isNotEmpty) {
            m[dtKey] = coerceDateTimeStr(v);
          }
        }
        outList.add(m);
      }
      copy[listKey] = outList;
    }
    return copy;
  }

  /// Maps legacy keys/enum strings (`customers`, `customerId`, `GIVEN`/`TAKEN`,
  /// `kind: customer`, flat `ledgerItems`/`payments`/`itemImages`, `endDate: ''`).
  static ({
    BackupWrapper wrapper,
    bool lendersKeyPresent,
    bool hadInternalIds,
  }) decodeToWrapper(String jsonText) {
    final Object? decodedRaw;
    try {
      decodedRaw = jsonDecode(jsonText);
    } catch (e) {
      throw BackupValidationException('Invalid JSON backup file: $e');
    }

    late Map<String, Object?> rootMap;
    if (decodedRaw is List<Object?>) {
      // Legacy bare-array Kotlin format: synthesize borrowers & records without lenders key
      rootMap = _wrapBareArrayRecords(decodedRaw);
    } else if (decodedRaw is Map<String, Object?>) {
      rootMap = Map<String, Object?>.from(decodedRaw);
    } else if (decodedRaw is Map) {
      rootMap = decodedRaw.map((k, v) => MapEntry(k.toString(), v));
    } else {
      throw const BackupValidationException(
        'Backup JSON root must be an object or legacy array',
      );
    }

    // Check backupVersion first before doing strict field work (R6-9, R67-9)
    final verRaw = rootMap['backupVersion'] as String?;
    final semVer = BackupSemVer.tryParse(verRaw);
    if (semVer != null && semVer > maxSupportedVersion) {
      throw BackupVersionUnsupportedException(semVer.toString());
    }

    rootMap = migrate1_1To1_2(rootMap);

    final bool lendersKeyPresent =
        rootMap.containsKey('lenders') && rootMap['lenders'] != null;

    // Normalize borrowers (customers -> borrowers; customerId -> displayId)
    final rawBorrowers = (rootMap['borrowers'] ?? rootMap['customers']) as List?;
    final borrowersList = <Map<String, Object?>>[];
    if (rawBorrowers != null) {
      for (final b in rawBorrowers) {
        if (b is! Map) continue;
        final bm = Map<String, Object?>.from(b);
        if ((bm['displayId'] == null ||
                bm['displayId'].toString().trim().isEmpty) &&
            bm['customerId'] is String) {
          bm['displayId'] = bm['customerId'];
        }
        borrowersList.add(bm);
      }
    }

    // Normalize retired_ids (kind customer -> borrower)
    final rawRetired = (rootMap['retiredIds'] ?? rootMap['retired_ids']) as List?;
    final retiredList = <Map<String, Object?>>[
      if (rawRetired != null)
        for (final r in rawRetired)
          if (r is Map) _normalizeRetiredMap(Map<String, Object?>.from(r)),
    ];

    // Collect flat ledgerItems / itemImages / payments if any (Step 6.1 format compatibility)
    final flatItemsByRecord = <String, List<Map<String, Object?>>>{};
    final flatImagesByItem = <String, List<Map<String, Object?>>>{};
    final flatPaymentsByRecord = <String, List<Map<String, Object?>>>{};

    final rawFlatImages =
        (rootMap['itemImages'] ?? rootMap['item_images']) as List?;
    if (rawFlatImages != null) {
      for (final img in rawFlatImages) {
        if (img is! Map) continue;
        final m = Map<String, Object?>.from(img);
        final itemId = (m['itemId'] as String?) ?? '';
        flatImagesByItem.putIfAbsent(itemId, () => []).add(m);
      }
    }

    final rawFlatItems =
        (rootMap['ledgerItems'] ?? rootMap['ledger_items']) as List?;
    if (rawFlatItems != null) {
      for (final item in rawFlatItems) {
        if (item is! Map) continue;
        final m = Map<String, Object?>.from(item);
        final itemId = (m['id'] as String?) ?? '';
        if (!m.containsKey('images') && flatImagesByItem.containsKey(itemId)) {
          m['images'] = flatImagesByItem[itemId];
        }
        final recId = (m['recordId'] as String?) ?? '';
        flatItemsByRecord.putIfAbsent(recId, () => []).add(m);
      }
    }

    final rawFlatPayments = rootMap['payments'] as List?;
    if (rawFlatPayments != null) {
      for (final p in rawFlatPayments) {
        if (p is! Map) continue;
        final m = Map<String, Object?>.from(p);
        final recId = (m['recordId'] as String?) ?? '';
        flatPaymentsByRecord.putIfAbsent(recId, () => []).add(m);
      }
    }

    // Normalize records
    final rawRecords = rootMap['records'] as List?;
    final recordsList = <Map<String, Object?>>[];
    if (rawRecords != null) {
      for (final r in rawRecords) {
        if (r is! Map) continue;
        final m = Map<String, Object?>.from(r);
        final recId = (m['id'] as String?) ?? '';
        final rawType = (m['type'] as String?) ?? 'borrower';
        final normalizedType = BackupDecode.decodeRecordType(rawType).value;
        m['type'] = normalizedType;
        m['transactionId'] ??= '';
        m['startDate'] ??= m['date'];
        m['principalAmount'] ??= m['amount'];

        // Synthesize single collateral item when flat record fields exist (1.3 / 1.4 legacy)
        if (m['items'] == null &&
            !flatItemsByRecord.containsKey(recId) &&
            (m.containsKey('itemDescription') ||
                m.containsKey('itemWeight') ||
                m.containsKey('itemCategory'))) {
          m['items'] = <Map<String, Object?>>[
            <String, Object?>{
              'name': (m['itemDescription'] as String?) ??
                  (m['itemCategory'] as String?) ??
                  'Collateral item',
              'itemCategory': (m['itemCategory'] as String?) ?? 'Gold',
              'description': m['itemDescription'],
              'weight': m['itemWeight'] ?? 0,
              'purity': m['purity'] ?? 0,
              'rate': m['rate'] ?? 0,
              'itemValue': m['itemValue'] ?? 0,
              'lendPercentage': m['lendPercentage'] ?? 0,
              'lendableAmount': m['lendableAmount'] ?? 0,
            },
          ];
        }

        // endDate: '' -> null (R67-7)
        final rawEnd = m['endDate'];
        if (rawEnd is String && rawEnd.trim().isEmpty) {
          m['endDate'] = null;
        }

        // customerId -> borrowerId ONLY when lenders absent OR type is borrower!
        // If lenders is present AND a TAKEN/lender record still carries customerId without lenderId,
        // keep customerId / reject explicitly per Rule: "A lenders array that is present triggers no split,
        // and a TAKEN record still on a customer key is rejected."
        final custId = m['customerId'] as String?;
        if (custId != null && custId.isNotEmpty && m['borrowerId'] == null) {
          if (normalizedType == RecordType.lender.value && lendersKeyPresent) {
            throw BackupValidationException(
              'Lender/TAKEN record still references customerId while lenders key is present',
              transactionId: (m['transactionId'] as String?) ?? recId,
              field: 'customerId',
            );
          }
          m['borrowerId'] = custId;
        }

        // Fold flat items / payments when nested arrays absent
        if (m['items'] == null && flatItemsByRecord.containsKey(recId)) {
          m['items'] = flatItemsByRecord[recId];
        } else if (m['items'] is List) {
          final itemsOut = <Map<String, Object?>>[];
          for (final item in m['items'] as List) {
            if (item is! Map) continue;
            final im = Map<String, Object?>.from(item);
            final iid = (im['id'] as String?) ?? '';
            if (im['images'] == null && flatImagesByItem.containsKey(iid)) {
              im['images'] = flatImagesByItem[iid];
            }
            im['itemCategory'] ??= 'Unknown';
            itemsOut.add(im);
          }
          m['items'] = itemsOut;
        }
        if (m['payments'] == null && flatPaymentsByRecord.containsKey(recId)) {
          m['payments'] = flatPaymentsByRecord[recId];
        }
        recordsList.add(m);
      }
    }

    final rawAdvances = rootMap['advances'] as List?;
    final advancesList = <Map<String, Object?>>[
      if (rawAdvances != null)
        for (final a in rawAdvances)
          if (a is Map) Map<String, Object?>.from(a),
    ];

    final hasIds = borrowersList.every(
          (b) => b['id'] is String && (b['id'] as String).trim().isNotEmpty,
        ) &&
        recordsList.every(
          (r) => r['id'] is String && (r['id'] as String).trim().isNotEmpty,
        ) &&
        advancesList.every(
          (a) => a['id'] is String && (a['id'] as String).trim().isNotEmpty,
        );

    final wrapperMap = <String, Object?>{
      'backupVersion': rootMap['backupVersion'],
      'exportedAt': rootMap['exportedAt'],
      'settings': rootMap['settings'],
      'itemRates': rootMap['itemRates'] ?? rootMap['item_rates'],
      'borrowers': borrowersList,
      if (lendersKeyPresent) 'lenders': rootMap['lenders'],
      'records': recordsList,
      'advances': advancesList,
      'retiredIds': retiredList,
      'auditLog': rootMap['auditLog'] ??
          rootMap['recordAudit'] ??
          rootMap['record_audit'],
      if (rootMap['manifest'] != null) 'manifest': rootMap['manifest'],
    };

    final wrapper = BackupWrapper.fromJson(wrapperMap);
    return (
      wrapper: wrapper,
      lendersKeyPresent: lendersKeyPresent,
      hadInternalIds: hasIds && (semVer == null || semVer >= const BackupSemVer(1, 6)),
    );
  }

  static Map<String, Object?> _wrapBareArrayRecords(List<Object?> rawArray) {
    final synthesizedBorrowers = <String, Map<String, Object?>>{};
    final normalizedRecords = <Map<String, Object?>>[];

    for (final elem in rawArray) {
      if (elem is! Map) continue;
      final rec = Map<String, Object?>.from(elem);
      final custId = rec['customerId'] as String? ?? rec['borrowerId'] as String?;
      final custName = (rec['customerName'] as String?)?.trim();
      if ((custId == null || custId.isEmpty) &&
          custName != null &&
          custName.isNotEmpty) {
        final key = custName.toLowerCase();
        final existing = synthesizedBorrowers.putIfAbsent(key, () {
          final syntheticId = 'legacy-b-${synthesizedBorrowers.length + 1}';
          return <String, Object?>{
            'id': syntheticId,
            'displayId': '',
            'name': custName,
            'phone': '',
            'address': '',
            'createdAt': rec['createdAt'] ?? rec['startDate'],
          };
        });
        rec['borrowerId'] = existing['id'];
      } else if (custId != null && custId.isNotEmpty) {
        synthesizedBorrowers.putIfAbsent(custId, () {
          return <String, Object?>{
            'id': custId,
            'displayId':
                isValidDisplayId(custId, IdKind.borrower) ? custId : '',
            'name': (custName != null && custName.isNotEmpty) ? custName : custId,
            'phone': '',
            'address': '',
            'createdAt': rec['createdAt'] ?? rec['startDate'],
          };
        });
      }
      // Bare-array legacy item fields may live directly on record when items absent
      if (rec['items'] == null &&
          (rec['itemName'] != null || rec['weight'] != null)) {
        rec['items'] = [
          <String, Object?>{
            'name': (rec['itemName'] as String?) ?? 'Collateral item',
            'itemCategory': (rec['itemCategory'] as String?) ?? 'Unknown',
            'weight': rec['weight'] ?? 0,
            'purity': rec['purity'] ?? 0,
            'rate': rec['rate'] ?? 0,
            'itemValue': rec['itemValue'] ?? 0,
            'lendPercentage': rec['lendPercentage'] ?? 0,
            'lendableAmount': rec['lendableAmount'] ?? 0,
          },
        ];
      }
      normalizedRecords.add(rec);
    }

    return <String, Object?>{
      'borrowers': synthesizedBorrowers.values.toList(),
      'records': normalizedRecords,
    };
  }

  static Map<String, Object?> _normalizeRetiredMap(Map<String, Object?> raw) {
    final m = Map<String, Object?>.from(raw);
    final kind = (m['kind'] as String?)?.trim().toLowerCase();
    if (kind == 'customer') {
      m['kind'] = 'borrower';
    }
    return m;
  }

  /// Splits customers with TAKEN (`lender`) records when `lenders` key was absent
  /// (v1-37 G.6 test 12 rule). Never runs when `wrapper.lenders != null`.
  static BackupWrapper splitLegacyParties(BackupWrapper wrapper) {
    if (wrapper.lenders != null) {
      return wrapper;
    }

    final recordsByBorrowerKey = <String, List<BackupRecord>>{};
    for (final rec in wrapper.records) {
      final bKey = rec.borrowerId ?? rec.customerId ?? '';
      if (bKey.isNotEmpty) {
        recordsByBorrowerKey.putIfAbsent(bKey, () => []).add(rec);
      }
    }

    final keptBorrowers = <BackupBorrower>[];
    final createdLenders = <BackupLender>[];
    final lenderIdByOldBorrowerKey = <String, String>{};

    for (final b in wrapper.borrowers) {
      final keysToMatch = <String>{
        if (b.id != null && b.id!.isNotEmpty) b.id!,
        if (b.displayId.isNotEmpty) b.displayId,
      };
      final matchingRecords = <BackupRecord>[];
      for (final k in keysToMatch) {
        matchingRecords.addAll(recordsByBorrowerKey[k] ?? const []);
      }

      bool hasGiven = false;
      bool hasTaken = false;
      for (final r in matchingRecords) {
        final t = BackupDecode.decodeRecordType(r.type);
        if (t == RecordType.borrower) {
          hasGiven = true;
        } else {
          hasTaken = true;
        }
      }

      if (!hasTaken) {
        // Only GIVEN or no records -> unchanged Borrower
        keptBorrowers.add(b);
      } else {
        // Has TAKEN records: create 1 Lender (individual, same name, phone, createdAt)
        final lenderUuid = _uuid.v4();
        final lender = BackupLender(
          id: lenderUuid,
          displayId: '',
          lenderType: 'individual',
          name: b.name,
          phone: b.phone,
          createdAt: b.createdAt,
          updatedAt: b.createdAt,
        );
        createdLenders.add(lender);
        for (final k in keysToMatch) {
          lenderIdByOldBorrowerKey[k] = lenderUuid;
        }
        if (hasGiven) {
          // Both GIVEN and TAKEN: keep Borrower as well (address stays on Borrower)
          keptBorrowers.add(b);
        }
      }
    }

    final updatedRecords = <BackupRecord>[
      for (final r in wrapper.records)
        () {
          final t = BackupDecode.decodeRecordType(r.type);
          if (t == RecordType.lender) {
            final bKey = r.borrowerId ?? r.customerId ?? '';
            final newLenderId = lenderIdByOldBorrowerKey[bKey];
            return r.copyWith(
              lenderId: newLenderId ?? r.lenderId,
              borrowerId: null,
              customerId: null,
            );
          }
          return r.copyWith(customerId: null);
        }(),
    ];

    return wrapper.copyWith(
      borrowers: keptBorrowers,
      lenders: createdLenders,
      records: updatedRecords,
    );
  }

  /// Pure function assigning missing Borrower, Lender, Transaction, and Payment
  /// display IDs in ascending order of own timestamp, continuing after the highest
  /// sequence under each prefix across file IDs and `retiredIds` (R610-2, v1-37 G.5).
  static BackupWrapper assignMissingDisplayIds(BackupWrapper wrapper) {
    final allBorrowers = List<BackupBorrower>.from(wrapper.borrowers);
    final allLenders = List<BackupLender>.from(wrapper.lenders ?? const []);
    final allRecords = List<BackupRecord>.from(wrapper.records);
    final allAdvances = List<BackupAdvance>.from(wrapper.advances);

    // 1. Seed per-prefix max sequence from valid existing IDs & retiredIds;
    // reject any malformed non-blank display ID (§1.2, Step 10 Gate).
    final maxSeqByPrefix = <String, int>{};

    void recordExisting(String id, IdKind kind) {
      if (id.isEmpty) return;
      if (!isValidDisplayId(id, kind)) {
        throw BackupValidationException(
          'Invalid ${kind.value} display ID: $id',
          field: '${kind.value}Id',
        );
      }
      _trackIdSequence(id, maxSeqByPrefix);
    }

    bool needsId(String id) => id.trim().isEmpty;

    for (final ret in wrapper.retiredIds) {
      final kind = IdKind.fromValue(ret.kind);
      recordExisting(ret.displayId.trim(), kind);
    }
    for (final b in allBorrowers) {
      recordExisting(b.displayId.trim(), IdKind.borrower);
    }
    for (final l in allLenders) {
      recordExisting(l.displayId.trim(), IdKind.lender);
    }
    for (final r in allRecords) {
      recordExisting(r.transactionId.trim(), IdKind.transaction);
      for (final p in r.payments) {
        recordExisting(p.paymentId.trim(), IdKind.payment);
      }
    }
    for (final a in allAdvances) {
      recordExisting(a.advanceId.trim(), IdKind.advance);
    }

    String nextForPrefix(String prefix) {
      final next = (maxSeqByPrefix[prefix] ?? 0) + 1;
      maxSeqByPrefix[prefix] = next;
      return formatDisplayId(prefix, next);
    }

    // 2. Borrowers with blank/malformed displayId (ordered by createdAt, then original index)
    final borrowerDisplayRemap = <String, String>{};
    final missingBorrowerIdx = [
      for (int i = 0; i < allBorrowers.length; i++)
        if (needsId(allBorrowers[i].displayId)) i,
    ]..sort((a, b) {
        final cmp = _timestampForSort(allBorrowers[a].createdAt)
            .compareTo(_timestampForSort(allBorrowers[b].createdAt));
        return cmp != 0 ? cmp : a.compareTo(b);
      });
    for (final idx in missingBorrowerIdx) {
      final b = allBorrowers[idx];
      final oldDisp = b.displayId.trim();
      final dt = _dateTimeForPrefix(b.createdAt);
      final assigned = nextForPrefix(borrowerIdPrefix(dt));
      if (oldDisp.isNotEmpty) {
        borrowerDisplayRemap[oldDisp] = assigned;
      }
      allBorrowers[idx] = b.copyWith(displayId: assigned);
    }

    // 3. Lenders with blank/malformed displayId (ordered by createdAt, then original index)
    final lenderDisplayRemap = <String, String>{};
    final missingLenderIdx = [
      for (int i = 0; i < allLenders.length; i++)
        if (needsId(allLenders[i].displayId)) i,
    ]..sort((a, b) {
        final cmp = _timestampForSort(allLenders[a].createdAt)
            .compareTo(_timestampForSort(allLenders[b].createdAt));
        return cmp != 0 ? cmp : a.compareTo(b);
      });
    for (final idx in missingLenderIdx) {
      final l = allLenders[idx];
      final oldDisp = l.displayId.trim();
      final dt = _dateTimeForPrefix(l.createdAt);
      final assigned = nextForPrefix(lenderIdPrefix(dt));
      if (oldDisp.isNotEmpty) {
        lenderDisplayRemap[oldDisp] = assigned;
      }
      allLenders[idx] = l.copyWith(displayId: assigned);
    }

    // Remap records referencing replaced malformed party display IDs
    if (borrowerDisplayRemap.isNotEmpty || lenderDisplayRemap.isNotEmpty) {
      for (int i = 0; i < allRecords.length; i++) {
        final r = allRecords[i];
        final newB = r.borrowerId != null
            ? (borrowerDisplayRemap[r.borrowerId!] ?? r.borrowerId!)
            : null;
        final newL = r.lenderId != null
            ? (lenderDisplayRemap[r.lenderId!] ?? r.lenderId!)
            : null;
        if (newB != r.borrowerId || newL != r.lenderId) {
          allRecords[i] = r.copyWith(borrowerId: newB, lenderId: newL);
        }
      }
    }

    // 4. Records with blank/malformed transactionId (ordered by startDate, then original index)
    final missingRecIdx = [
      for (int i = 0; i < allRecords.length; i++)
        if (needsId(allRecords[i].transactionId)) i,
    ]..sort((a, b) {
        final da = _dateTimeForPrefix(allRecords[a].startDate);
        final db = _dateTimeForPrefix(allRecords[b].startDate);
        final cmp = da.compareTo(db);
        return cmp != 0 ? cmp : a.compareTo(b);
      });
    for (final idx in missingRecIdx) {
      final r = allRecords[idx];
      final dt = _dateTimeForPrefix(r.startDate);
      allRecords[idx] = r.copyWith(
        transactionId: nextForPrefix(transactionIdPrefix(dt)),
      );
    }

    // 5. Payments with blank/malformed paymentId across all records (ordered by payment date, then file order)
    final missingPayments = <({int recIdx, int payIdx, DateTime date, int seq})>[];
    int seqOrder = 0;
    for (int rIdx = 0; rIdx < allRecords.length; rIdx++) {
      final pays = allRecords[rIdx].payments;
      for (int pIdx = 0; pIdx < pays.length; pIdx++) {
        if (needsId(pays[pIdx].paymentId)) {
          missingPayments.add((
            recIdx: rIdx,
            payIdx: pIdx,
            date: _dateTimeForPrefix(pays[pIdx].date),
            seq: seqOrder,
          ));
        }
        seqOrder++;
      }
    }
    missingPayments.sort((a, b) {
      final cmp = a.date.compareTo(b.date);
      return cmp != 0 ? cmp : a.seq.compareTo(b.seq);
    });
    for (final mp in missingPayments) {
      final rec = allRecords[mp.recIdx];
      final updatedPays = List<BackupPayment>.from(rec.payments);
      updatedPays[mp.payIdx] = updatedPays[mp.payIdx].copyWith(
        paymentId: nextForPrefix(paymentIdPrefix(mp.date)),
      );
      allRecords[mp.recIdx] = rec.copyWith(payments: updatedPays);
    }

    // 6. Advances with blank advanceId (ordered by advance date, then file order)
    final missingAdvIdx = [
      for (var i = 0; i < allAdvances.length; i++)
        if (needsId(allAdvances[i].advanceId)) i,
    ]..sort((a, b) {
        final da = _dateTimeForPrefix(allAdvances[a].date);
        final db = _dateTimeForPrefix(allAdvances[b].date);
        final cmp = da.compareTo(db);
        return cmp != 0 ? cmp : a.compareTo(b);
      });
    for (final idx in missingAdvIdx) {
      final a = allAdvances[idx];
      final dt = _dateTimeForPrefix(a.date);
      allAdvances[idx] = a.copyWith(
        advanceId: nextForPrefix(advanceIdPrefix(dt)),
      );
    }

    return wrapper.copyWith(
      borrowers: allBorrowers,
      lenders: allLenders,
      records: allRecords,
      advances: allAdvances,
    );
  }

  static void _trackIdSequence(String id, Map<String, int> maxSeqByPrefix) {
    final match = RegExp(
      r'^((?:CUST|LEND)\d{2}-\d{2}-|(?:TRAN|PAY|ADV)\d{4}|(?:CUST-|TXN-))(\d+)$',
    ).firstMatch(id);
    if (match == null) return;
    final prefix = match.group(1)!;
    final numVal = int.tryParse(match.group(2)!);
    if (numVal == null) return;
    final cur = maxSeqByPrefix[prefix] ?? 0;
    if (numVal > cur) {
      maxSeqByPrefix[prefix] = numVal;
    }
  }

  /// Pure function filling missing UUID `id` fields and legacy timestamps (R63-1, R63-11, R613-8).
  static BackupWrapper assignMissingIds(
    BackupWrapper wrapper, {
    required int importEpochMs,
  }) {
    final borrowerIdRemap = <String, String>{};
    final updatedBorrowers = <BackupBorrower>[];
    for (final b in wrapper.borrowers) {
      final oldKey = (b.id != null && b.id!.trim().isNotEmpty)
          ? b.id!.trim()
          : b.displayId;
      final newId = (b.id != null && b.id!.trim().isNotEmpty)
          ? b.id!.trim()
          : _uuid.v4();
      if (oldKey.isNotEmpty) borrowerIdRemap[oldKey] = newId;
      if (b.displayId.isNotEmpty) borrowerIdRemap[b.displayId] = newId;
      final created = _parseEpochOrNull(b.createdAt) ?? importEpochMs;
      final updated = _parseEpochOrNull(b.updatedAt) ?? created;
      updatedBorrowers.add(
        b.copyWith(id: newId, createdAt: created, updatedAt: updated),
      );
    }

    final lenderIdRemap = <String, String>{};
    final updatedLenders = <BackupLender>[];
    for (final l in (wrapper.lenders ?? const <BackupLender>[])) {
      final oldKey = (l.id != null && l.id!.trim().isNotEmpty)
          ? l.id!.trim()
          : l.displayId;
      final newId = (l.id != null && l.id!.trim().isNotEmpty)
          ? l.id!.trim()
          : _uuid.v4();
      if (oldKey.isNotEmpty) lenderIdRemap[oldKey] = newId;
      if (l.displayId.isNotEmpty) lenderIdRemap[l.displayId] = newId;
      final created = _parseEpochOrNull(l.createdAt) ?? importEpochMs;
      final updated = _parseEpochOrNull(l.updatedAt) ?? created;
      updatedLenders.add(
        l.copyWith(id: newId, createdAt: created, updatedAt: updated),
      );
    }

    final updatedRecords = <BackupRecord>[];
    for (final r in wrapper.records) {
      final recId = (r.id != null && r.id!.trim().isNotEmpty)
          ? r.id!.trim()
          : _uuid.v4();
      final created = _parseEpochOrNull(r.createdAt) ?? importEpochMs;
      final updated = _parseEpochOrNull(r.updatedAt) ?? created;

      final bId = r.borrowerId != null && r.borrowerId!.isNotEmpty
          ? (borrowerIdRemap[r.borrowerId!] ?? r.borrowerId!)
          : null;
      final lId = r.lenderId != null && r.lenderId!.isNotEmpty
          ? (lenderIdRemap[r.lenderId!] ?? r.lenderId!)
          : null;

      final updatedItems = <BackupItem>[];
      for (final item in r.items) {
        final itemId = (item.id != null && item.id!.trim().isNotEmpty)
            ? item.id!.trim()
            : _uuid.v4();
        final updatedImgs = <BackupItemImage>[
          for (final img in item.images)
            img.copyWith(
              id: (img.id != null && img.id!.trim().isNotEmpty)
                  ? img.id!.trim()
                  : _uuid.v4(),
              itemId: itemId,
              createdAt: _parseEpochOrNull(img.createdAt) ?? importEpochMs,
            ),
        ];
        updatedItems.add(
          item.copyWith(id: itemId, recordId: recId, images: updatedImgs),
        );
      }

      final updatedPays = <BackupPayment>[
        for (final p in r.payments)
          p.copyWith(
            id: (p.id != null && p.id!.trim().isNotEmpty)
                ? p.id!.trim()
                : _uuid.v4(),
            recordId: recId,
          ),
      ];

      updatedRecords.add(
        r.copyWith(
          id: recId,
          borrowerId: bId,
          lenderId: lId,
          createdAt: created,
          updatedAt: updated,
          items: updatedItems,
          payments: updatedPays,
        ),
      );
    }

    final updatedRates = wrapper.itemRates?.map((rate) {
      return rate.copyWith(
        id: (rate.id != null && rate.id!.trim().isNotEmpty)
            ? rate.id!.trim()
            : _uuid.v4(),
        updatedAt: _parseEpochOrNull(rate.updatedAt) ?? importEpochMs,
      );
    }).toList();

    final updatedAudit = wrapper.auditLog?.map((a) {
      return a.copyWith(
        id: (a.id != null && a.id!.trim().isNotEmpty)
            ? a.id!.trim()
            : _uuid.v4(),
        changedAt: _parseEpochOrNull(a.changedAt) ?? importEpochMs,
      );
    }).toList();

    final updatedAdvances = [
      for (final a in wrapper.advances)
        a.copyWith(
          id: (a.id != null && a.id!.trim().isNotEmpty)
              ? a.id!.trim()
              : _uuid.v4(),
          createdAt: _parseEpochOrNull(a.createdAt) ?? importEpochMs,
        ),
    ];

    return wrapper.copyWith(
      borrowers: updatedBorrowers,
      lenders: updatedLenders,
      records: updatedRecords,
      advances: updatedAdvances,
      itemRates: updatedRates,
      auditLog: updatedAudit,
    );
  }

  /// Full Step 10 import pipeline: decode -> legacy map -> split -> IDs ->
  /// pattern/duplicate/cap checks -> strict/legacy D52 parse -> payment split checks.
  static ValidatedBackupImport prepareImport(
    String jsonText, {
    DateOnly? today,
    int? importEpochMs,
  }) {
    final nowEpoch = importEpochMs ?? Clock.nowUtcEpoch();
    final effectiveToday = today ?? Clock.today();

    final decoded = decodeToWrapper(jsonText);
    final semVer = BackupSemVer.tryParse(decoded.wrapper.backupVersion);
    final bool strict = semVer != null && semVer >= strictPrecisionMinVersion;

    var w = decoded.wrapper;
    if (!decoded.lendersKeyPresent || w.lenders == null) {
      w = splitLegacyParties(w);
    }
    w = assignMissingDisplayIds(w);
    w = assignMissingIds(w, importEpochMs: nowEpoch);

    // Track rounded values (< 1.5)
    int roundedCount = 0;
    void countRounded() {
      if (!strict) roundedCount++;
    }

    // Settings
    int? settingsDefaultRateBp;
    if (w.settings != null) {
      settingsDefaultRateBp = BackupDecode.decodePercentage(
        w.settings!.defaultInterestRate,
        strict: strict,
        field: 'settings.defaultInterestRate',
        onRounded: countRounded,
      );
      if (settingsDefaultRateBp < 0 ||
          settingsDefaultRateBp > LedgerCaps.maxInterestRateBp) {
        throw const BackupValidationException(
          'Default interest rate must be 0% to 100%',
          field: 'settings.defaultInterestRate',
        );
      }
    }

    // Item rates (Step 2, D68, Gate 10)
    List<ItemRate>? itemRates;
    if (w.itemRates != null) {
      itemRates = [];
      final seenRateKeys = <(String, DateOnly)>{};
      for (final rateDto in w.itemRates!) {
        final trimmedCategory = rateDto.itemCategory.trim();
        if (trimmedCategory.isEmpty) {
          throw const BackupValidationException(
            'Item rate category cannot be blank',
            field: 'itemRates.itemCategory',
          );
        }
        final rateMoney = BackupDecode.decodeRupees(
          rateDto.ratePerUnit,
          strict: strict,
          field: 'itemRates.ratePerUnit',
          onRounded: countRounded,
        );
        if (rateMoney.isNegative ||
            rateMoney.paise > LedgerCaps.maxItemRatePerGramPaise) {
          throw const BackupValidationException(
            'Item rate out of range',
            field: 'itemRates.ratePerUnit',
          );
        }
        final effDate = _parseDateOnly(rateDto.effectiveDate);
        if (!seenRateKeys.add((trimmedCategory.toLowerCase(), effDate))) {
          throw BackupValidationException(
            'Duplicate item rate for $trimmedCategory on ${effDate.toIsoDateString()}',
            field: 'itemRates',
          );
        }
        itemRates.add(
          ItemRate(
            id: rateDto.id!,
            itemCategory: trimmedCategory,
            ratePerUnit: rateMoney,
            effectiveDate: effDate,
            updatedAt: _parseEpochOrNull(rateDto.updatedAt) ?? nowEpoch,
          ),
        );
      }
    }

    // D81: Resolve settings.defaultItemCategory; missing key keeps device value,
    // unknown category (neither in file's itemRates nor built-in Gold/Silver) becomes Gold.
    String? resolvedDefaultCategory;
    final rawDefCat = w.settings?.defaultItemCategory?.trim();
    if (rawDefCat != null && rawDefCat.isNotEmpty) {
      final targetLower = rawDefCat.toLowerCase();
      String? matched;
      if (itemRates != null) {
        for (final r in itemRates) {
          if (r.itemCategory.toLowerCase() == targetLower) {
            matched = r.itemCategory;
            break;
          }
        }
      }
      if (matched == null) {
        for (final builtIn in builtInItemCategories) {
          if (builtIn.toLowerCase() == targetLower) {
            matched = builtIn;
            break;
          }
        }
      }
      resolvedDefaultCategory = matched ?? defaultBuiltInItemCategory;
    }

    // Duplicate checks & entity conversion: Borrowers
    final seenBorrowerIds = <String>{};
    final seenBorrowerDisplayIds = <String>{};
    final expectedPhotos = <String>{};
    final borrowers = <Borrower>[];

    for (final bDto in w.borrowers) {
      if (!seenBorrowerIds.add(bDto.id!)) {
        throw BackupValidationException(
          'Duplicate borrower id: ${bDto.id}',
          field: 'borrowers.id',
        );
      }
      if (!seenBorrowerDisplayIds.add(bDto.displayId)) {
        throw BackupValidationException(
          'Duplicate borrower displayId: ${bDto.displayId}',
          field: 'borrowers.displayId',
        );
      }
      String? photoRel = bDto.photoFile?.trim();
      if (photoRel != null && photoRel.isEmpty) photoRel = null;
      if (photoRel != null) {
        expectedPhotos.add(photoRel);
      }
      final created = _parseEpochOrNull(bDto.createdAt) ?? nowEpoch;
      final updated = _parseEpochOrNull(bDto.updatedAt) ?? created;
      borrowers.add(
        Borrower(
          id: bDto.id!,
          displayId: bDto.displayId,
          name: bDto.name,
          phone: _normalizeOptionalPhone(bDto.phone),
          address: bDto.address.trim().isEmpty ? null : bDto.address,
          photoFile: photoRel,
          createdAt: created,
          updatedAt: updated,
        ),
      );
    }

    // Lenders
    final seenLenderIds = <String>{};
    final seenLenderDisplayIds = <String>{};
    final lenders = <Lender>[];
    for (final lDto in (w.lenders ?? const <BackupLender>[])) {
      if (!seenLenderIds.add(lDto.id!)) {
        throw BackupValidationException(
          'Duplicate lender id: ${lDto.id}',
          field: 'lenders.id',
        );
      }
      if (!seenLenderDisplayIds.add(lDto.displayId)) {
        throw BackupValidationException(
          'Duplicate lender displayId: ${lDto.displayId}',
          field: 'lenders.displayId',
        );
      }
      final created = _parseEpochOrNull(lDto.createdAt) ?? nowEpoch;
      final updated = _parseEpochOrNull(lDto.updatedAt) ?? created;
      lenders.add(
        Lender(
          id: lDto.id!,
          displayId: lDto.displayId,
          lenderType: BackupDecode.decodeLenderType(lDto.lenderType),
          name: lDto.name,
          phone: _normalizeOptionalPhone(lDto.phone),
          institutionDetails: lDto.institutionDetails,
          createdAt: created,
          updatedAt: updated,
        ),
      );
    }

    // Records, Items, Images, Payments + Caps + Splits
    final seenRecordIds = <String>{};
    final seenTransactionIds = <String>{};
    final seenPaymentIds = <String>{};
    final seenPaymentDisplayIds = <String>{};

    int totalItemCount = 0;
    int rawPhotoEntryCount = borrowers.where((b) => b.photoFile != null).length;
    int resplitActiveCount = 0;
    int beforeDuePaise = 0;
    int afterDuePaise = 0;
    int settledSplitMismatchCount = 0;

    // Pre-index records so D95 advance validation can verify recordId & report transactionId.
    final recordTxById = <String, String>{
      for (final r in w.records)
        if (r.id != null) r.id!: r.transactionId,
    };
    final seenAdvanceIds = <String>{};
    final seenAdvanceDisplayIds = <String>{};
    final advancesByRecordId = <String, List<Advance>>{};

    for (final aDto in w.advances) {
      final advTxId = recordTxById[aDto.recordId];
      if (advTxId == null) {
        throw BackupValidationException(
          'Advance ${aDto.advanceId} references missing recordId ${aDto.recordId}',
          transactionId: aDto.recordId,
          field: 'advances.${aDto.advanceId}',
        );
      }
      if (!seenAdvanceIds.add(aDto.id!)) {
        throw BackupValidationException(
          'Duplicate advance id: ${aDto.id}',
          transactionId: advTxId,
          field: 'advances.${aDto.advanceId}',
        );
      }
      if (!isValidDisplayId(aDto.advanceId, IdKind.advance) ||
          !seenAdvanceDisplayIds.add(aDto.advanceId)) {
        throw BackupValidationException(
          'Invalid or duplicate advanceId: ${aDto.advanceId}',
          transactionId: advTxId,
          field: 'advances.${aDto.advanceId}',
        );
      }

      final advAmount = BackupDecode.decodeRupees(
        aDto.amount,
        strict: strict,
        transactionId: advTxId,
        field: 'advances.${aDto.advanceId}.amount',
        onRounded: countRounded,
      );
      if (advAmount <= Money.zero ||
          advAmount.paise > LedgerCaps.maxAdvancePaise) {
        throw BackupValidationException(
          'Advance amount out of range (must be > 0 and <= ₹100 crore)',
          transactionId: advTxId,
          field: 'advances.${aDto.advanceId}.amount',
        );
      }

      final advNotes = _normalizeOptionalPhone(aDto.notes);
      if (advNotes != null && advNotes.length > 200) {
        throw BackupValidationException(
          'Advance note exceeds 200 characters',
          transactionId: advTxId,
          field: 'advances.${aDto.advanceId}.notes',
        );
      }

      advancesByRecordId.putIfAbsent(aDto.recordId, () => []).add(
            Advance(
              id: aDto.id!,
              recordId: aDto.recordId,
              advanceId: aDto.advanceId,
              amount: advAmount,
              date: _parseDateOnly(aDto.date),
              notes: advNotes,
              createdAt: _parseEpochOrNull(aDto.createdAt) ?? nowEpoch,
            ),
          );
    }

    final records = <LedgerRecord>[];
    for (final rDto in w.records) {
      final txId = rDto.transactionId;
      if (!seenRecordIds.add(rDto.id!)) {
        throw BackupValidationException(
          'Duplicate record id',
          transactionId: txId,
          field: 'id',
        );
      }
      if (!seenTransactionIds.add(txId)) {
        throw BackupValidationException(
          'Duplicate transactionId',
          transactionId: txId,
          field: 'transactionId',
        );
      }

      final type = BackupDecode.decodeRecordType(rDto.type);
      final hasBorrower = rDto.borrowerId != null && rDto.borrowerId!.isNotEmpty;
      final hasLender = rDto.lenderId != null && rDto.lenderId!.isNotEmpty;

      if (type == RecordType.borrower) {
        if (!hasBorrower || hasLender) {
          throw BackupValidationException(
            'Borrower record must have borrowerId and no lenderId',
            transactionId: txId,
            field: hasLender ? 'lenderId' : 'borrowerId',
          );
        }
        if (!seenBorrowerIds.contains(rDto.borrowerId!)) {
          throw BackupValidationException(
            'Borrower record references missing borrowerId ${rDto.borrowerId}',
            transactionId: txId,
            field: 'borrowerId',
          );
        }
      } else {
        if (!hasLender || hasBorrower) {
          throw BackupValidationException(
            'Lender record must have lenderId and no borrowerId',
            transactionId: txId,
            field: hasBorrower ? 'borrowerId' : 'lenderId',
          );
        }
        if (!seenLenderIds.contains(rDto.lenderId!)) {
          throw BackupValidationException(
            'Lender record references missing lenderId ${rDto.lenderId}',
            transactionId: txId,
            field: 'lenderId',
          );
        }
      }

      final principal = BackupDecode.decodeRupees(
        rDto.principalAmount,
        strict: strict,
        transactionId: txId,
        field: 'principalAmount',
        onRounded: countRounded,
      );
      if (principal.isNegative ||
          principal.paise > LedgerCaps.maxPrincipalPaise) {
        throw BackupValidationException(
          'Principal amount out of range (0..₹100 crore)',
          transactionId: txId,
          field: 'principalAmount',
        );
      }

      final rateBp = BackupDecode.decodePercentage(
        rDto.interestRate,
        strict: strict,
        transactionId: txId,
        field: 'interestRate',
        onRounded: countRounded,
      );
      if (rateBp < 0 || rateBp > LedgerCaps.maxInterestRateBp) {
        throw BackupValidationException(
          'Interest rate out of range (0..100%)',
          transactionId: txId,
          field: 'interestRate',
        );
      }

      final startDate = _parseDateOnly(rDto.startDate);
      final endDate = (rDto.endDate != null && rDto.endDate!.trim().isNotEmpty)
          ? _parseDateOnly(rDto.endDate!)
          : null;
      if (endDate != null) {
        if (endDate < startDate) {
          throw BackupValidationException(
            AppText.errorEndDateBeforeStart,
            transactionId: txId,
            field: 'endDate',
          );
        }
        if (getMonthsBetween(startDate, endDate) > LedgerCaps.maxLoanMonths) {
          throw BackupValidationException(
            AppText.errorSpanExceeds600Months,
            transactionId: txId,
            field: 'endDate',
          );
        }
      }
      final status = BackupDecode.decodeRecordStatus(rDto.status);
      final settledDate =
          (rDto.settledDate != null && rDto.settledDate!.trim().isNotEmpty)
              ? _parseDateOnly(rDto.settledDate!)
              : null;
      final calcInt = rDto.calculatedInterest == null
          ? null
          : BackupDecode.decodeRupees(
              rDto.calculatedInterest!,
              strict: strict,
              transactionId: txId,
              field: 'calculatedInterest',
              onRounded: countRounded,
            );
      if (calcInt != null && calcInt.isNegative) {
        throw BackupValidationException(
          'Calculated interest cannot be negative',
          transactionId: txId,
          field: 'calculatedInterest',
        );
      }

      // D95: Validate each advance's date bounds and cumulative ₹100 crore principal cap.
      final recAdvances =
          List<Advance>.from(advancesByRecordId[rDto.id!] ?? const <Advance>[])
            ..sort((a, b) {
              final c = a.date.compareTo(b.date);
              if (c != 0) return c;
              return parseNumericSequenceFromId(a.advanceId)
                  .compareTo(parseNumericSequenceFromId(b.advanceId));
            });

      var cumulativePrincipalPaise = principal.paise;
      for (final adv in recAdvances) {
        if (adv.date < startDate) {
          throw BackupValidationException(
            'Advance ${adv.advanceId} dated before record startDate',
            transactionId: txId,
            field: 'advances.${adv.advanceId}.date',
          );
        }
        if (endDate != null && adv.date > endDate) {
          throw BackupValidationException(
            'Advance ${adv.advanceId} dated after record endDate',
            transactionId: txId,
            field: 'advances.${adv.advanceId}.date',
          );
        }
        if (status.isSettled && settledDate != null && adv.date > settledDate) {
          throw BackupValidationException(
            'Advance ${adv.advanceId} dated after record settledDate',
            transactionId: txId,
            field: 'advances.${adv.advanceId}.date',
          );
        }
        cumulativePrincipalPaise =
            safeAdd(cumulativePrincipalPaise, adv.amount.paise);
        if (cumulativePrincipalPaise > LedgerCaps.maxPrincipalPaise) {
          throw BackupValidationException(
            'Opening principal plus advances exceeds ₹100 crore cap',
            transactionId: txId,
            field: 'advances.${adv.advanceId}.amount',
          );
        }
      }

      final items = <LedgerItem>[];
      for (var itemIdx = 0; itemIdx < rDto.items.length; itemIdx++) {
        final itemDto = rDto.items[itemIdx];
        totalItemCount++;
        final weightMg = BackupDecode.decodeGrams(
          itemDto.weight,
          strict: strict,
          transactionId: txId,
          field: 'weight',
          onRounded: countRounded,
        );
        if (weightMg < 0 || weightMg > LedgerCaps.maxItemWeightMg) {
          throw BackupValidationException(
            'Weight out of range (max 10 kg / 10,000 g)',
            transactionId: txId,
            field: 'weight',
          );
        }
        final purityBp = BackupDecode.decodePercentage(
          itemDto.purity,
          strict: strict,
          transactionId: txId,
          field: 'purity',
          onRounded: countRounded,
        );
        if (purityBp < 0 || purityBp > LedgerCaps.maxInterestRateBp) {
          throw BackupValidationException(
            'Purity out of range (0..100%)',
            transactionId: txId,
            field: 'purity',
          );
        }
        final rateMoney = BackupDecode.decodeRupees(
          itemDto.rate,
          strict: strict,
          transactionId: txId,
          field: 'rate',
          onRounded: countRounded,
        );
        if (rateMoney.isNegative ||
            rateMoney.paise > LedgerCaps.maxItemRatePerGramPaise) {
          throw BackupValidationException(
            'Item rate out of range',
            transactionId: txId,
            field: 'rate',
          );
        }
        final itemVal = BackupDecode.decodeRupees(
          itemDto.itemValue,
          strict: strict,
          transactionId: txId,
          field: 'itemValue',
          onRounded: countRounded,
        );
        if (itemVal.isNegative) {
          throw BackupValidationException(
            'Item value cannot be negative',
            transactionId: txId,
            field: 'itemValue',
          );
        }
        final lendBp = BackupDecode.decodePercentage(
          itemDto.lendPercentage,
          strict: strict,
          transactionId: txId,
          field: 'lendPercentage',
          onRounded: countRounded,
        );
        if (lendBp < 0 || lendBp > LedgerCaps.maxInterestRateBp) {
          throw BackupValidationException(
            'Lend percentage out of range (0..100%)',
            transactionId: txId,
            field: 'lendPercentage',
          );
        }
        final lendable = BackupDecode.decodeRupees(
          itemDto.lendableAmount,
          strict: strict,
          transactionId: txId,
          field: 'lendableAmount',
          onRounded: countRounded,
        );
        if (lendable.isNegative) {
          throw BackupValidationException(
            'Lendable amount cannot be negative',
            transactionId: txId,
            field: 'lendableAmount',
          );
        }

        final imgs = <ItemImage>[];
        for (final imgDto in itemDto.images) {
          rawPhotoEntryCount++;
          final fileRel = imgDto.file.trim();
          if (fileRel.isNotEmpty) {
            expectedPhotos.add(fileRel);
          }
          imgs.add(
            ItemImage(
              id: imgDto.id!,
              itemId: itemDto.id!,
              file: fileRel,
              createdAt: _parseEpochOrNull(imgDto.createdAt) ?? nowEpoch,
              sortOrder: imgDto.sortOrder,
            ),
          );
        }

        items.add(
          LedgerItem(
            id: itemDto.id!,
            recordId: rDto.id!,
            name: itemDto.name,
            itemCategory: itemDto.itemCategory.trim().isEmpty
                ? 'Unknown'
                : itemDto.itemCategory.trim(),
            description: itemDto.description,
            weightMg: weightMg,
            purityBp: purityBp,
            rate: rateMoney,
            itemValue: itemVal,
            lendPercentageBp: lendBp,
            lendableAmount: lendable,
            sourceItemId: itemDto.sourceItemId,
            sortOrder: itemDto.sortOrder ?? itemIdx,
            images: imgs,
          ),
        );
      }

      // Parse payments
      final storedPayments = <Payment>[];
      bool anySplitMismatch = false;
      bool anyBadSign = false;
      for (final pDto in rDto.payments) {
        if (!seenPaymentIds.add(pDto.id!)) {
          throw BackupValidationException(
            'Duplicate payment id: ${pDto.id}',
            transactionId: txId,
            field: 'payments.id',
          );
        }
        if (!seenPaymentDisplayIds.add(pDto.paymentId)) {
          throw BackupValidationException(
            'Duplicate paymentId: ${pDto.paymentId}',
            transactionId: txId,
            field: 'payments.paymentId',
          );
        }
        final amount = BackupDecode.decodeRupees(
          pDto.amount,
          strict: strict,
          transactionId: txId,
          field: 'payments.amount',
          onRounded: countRounded,
        );
        if (amount.paise < -LedgerCaps.maxPaymentPaise ||
            amount.paise > LedgerCaps.maxPaymentPaise) {
          throw BackupValidationException(
            'Payment amount exceeds cap',
            transactionId: txId,
            field: 'payments.amount',
          );
        }
        final intPaid = BackupDecode.decodeRupees(
          pDto.interestPaid,
          strict: strict,
          transactionId: txId,
          field: 'payments.interestPaid',
          onRounded: countRounded,
        );
        final prinPaid = BackupDecode.decodeRupees(
          pDto.principalPaid,
          strict: strict,
          transactionId: txId,
          field: 'payments.principalPaid',
          onRounded: countRounded,
        );
        final bool badSign = amount.isNegative
            ? (intPaid != Money.zero || prinPaid != amount)
            : (intPaid.isNegative || prinPaid.isNegative);
        if (badSign) {
          if (status.isSettled) {
            throw BackupValidationException(
              'Invalid payment split sign on settled record',
              transactionId: txId,
              field: 'payments.interestPaid',
            );
          }
          anyBadSign = true;
        }
        if (intPaid.paise + prinPaid.paise != amount.paise) {
          anySplitMismatch = true;
        }
        storedPayments.add(
          Payment(
            id: pDto.id!,
            recordId: rDto.id!,
            amount: amount,
            date: _parseDateOnly(pDto.date),
            notes: _normalizeOptionalPhone(pDto.notes),
            interestPaid: intPaid,
            principalPaid: prinPaid,
            paymentId: pDto.paymentId,
          ),
        );
      }

      // Running net-paid check (D52 / D58 / J.11 Gate 14) on EVERY record & format
      if (storedPayments.isNotEmpty) {
        final replayOrder = List<Payment>.from(storedPayments)
          ..sort((a, b) {
            final dateCmp = a.date.compareTo(b.date);
            if (dateCmp != 0) return dateCmp;
            return parseNumericSequenceFromId(a.paymentId)
                .compareTo(parseNumericSequenceFromId(b.paymentId));
          });
        var runningNet = Money.zero;
        for (final p in replayOrder) {
          runningNet += p.amount;
          if (runningNet.isNegative) {
            throw BackupValidationException(
              'Running net amount paid is negative on ${p.date.toIsoDateString()}',
              transactionId: txId,
              field: p.date.toIsoDateString(),
            );
          }
        }
      }

      final created = _parseEpochOrNull(rDto.createdAt) ?? nowEpoch;
      final updated = _parseEpochOrNull(rDto.updatedAt) ?? created;
      final baseRec = LedgerRecord(
        id: rDto.id!,
        transactionId: txId,
        txnSeq: parseNumericSequenceFromId(txId),
        type: type,
        borrowerId: rDto.borrowerId,
        lenderId: rDto.lenderId,
        startDate: startDate,
        principalAmount: principal,
        interestRate: rateBp,
        endDate: endDate,
        status: status,
        settledDate: settledDate,
        calculatedInterest: calcInt,
        linkedRecordId: rDto.linkedRecordId,
        createdAt: created,
        updatedAt: updated,
        items: items,
        payments: storedPayments,
        advances: recAdvances,
      );

      final reallocated = storedPayments.isEmpty
          ? const <Payment>[]
          : reallocatePayments(baseRec);

      if (status.isSettled) {
        if (anySplitMismatch && strict) {
          settledSplitMismatchCount++;
        }
        records.add(baseRec);
      } else {
        // D41: < 1.5 always re-splits ACTIVE records; >= 1.5 re-splits only if sum or sign failed.
        final shouldResplit = storedPayments.isNotEmpty &&
            (!strict || anySplitMismatch || anyBadSign);
        if (shouldResplit) {
          final beforeFin = calculateRecordFinancials(baseRec, effectiveToday);
          final beforeDue = legacyRuleTotalDue(
            beforeFin,
            principalAsOf(baseRec, effectiveToday),
          );

          final afterRec = baseRec.copyWith(payments: reallocated);
          final afterFin = calculateRecordFinancials(afterRec, effectiveToday);

          resplitActiveCount++;
          beforeDuePaise = safeAdd(beforeDuePaise, beforeDue.paise);
          afterDuePaise = safeAdd(afterDuePaise, afterFin.totalDue.paise);
          records.add(afterRec);
        } else {
          records.add(baseRec);
        }
      }
    }

    // Custody link validation (D79, Step 10):
    // Reject the whole import naming transactionId when:
    // 1. A Borrower record has a linkedRecordId
    // 2. A Lender record's linkedRecordId points at a Lender record
    // 3. A Borrower-record item has a sourceItemId
    // 4. A sourceItemId (present in file) points at an item outside the linked Borrower record
    // 5. Two ACTIVE Lender records hold copies of the same sourceItemId
    // (Links whose target ID is missing from the file remain allowed here and are
    // set to null and counted during restore.)
    final recordById = <String, LedgerRecord>{
      for (final r in records) r.id: r,
    };
    final itemOwnerRecordId = <String, String>{
      for (final r in records)
        for (final item in r.items) item.id: r.id,
    };
    final activePledgedSourceIds = <String, String>{};

    for (final rec in records) {
      final linkId = rec.linkedRecordId?.trim();
      final hasLink = linkId != null && linkId.isNotEmpty;

      if (rec.type.isBorrower) {
        if (hasLink) {
          throw BackupValidationException(
            'Borrower record cannot carry linkedRecordId',
            transactionId: rec.transactionId,
            field: 'linkedRecordId',
          );
        }
        for (final item in rec.items) {
          if (item.sourceItemId != null &&
              item.sourceItemId!.trim().isNotEmpty) {
            throw BackupValidationException(
              'Borrower-record item cannot carry sourceItemId',
              transactionId: rec.transactionId,
              field: 'sourceItemId',
            );
          }
        }
        continue;
      }

      // Lender record checks
      if (hasLink) {
        final target = recordById[linkId];
        if (target != null && target.type.isLender) {
          throw BackupValidationException(
            'Lender record linkedRecordId cannot point to a Lender record',
            transactionId: rec.transactionId,
            field: 'linkedRecordId',
          );
        }
      }

      for (final item in rec.items) {
        final srcId = item.sourceItemId?.trim();
        if (srcId == null || srcId.isEmpty) continue;

        final ownerRecId = itemOwnerRecordId[srcId];
        if (ownerRecId != null) {
          if (!hasLink || ownerRecId != linkId) {
            throw BackupValidationException(
              'Item sourceItemId points outside the linked Borrower record',
              transactionId: rec.transactionId,
              field: 'sourceItemId',
            );
          }
          if (rec.status.isActive) {
            final existingHolder = activePledgedSourceIds[srcId];
            if (existingHolder != null && existingHolder != rec.id) {
              throw BackupValidationException(
                'Source item $srcId is pledged by multiple active Lender records',
                transactionId: rec.transactionId,
                field: 'sourceItemId',
              );
            }
            activePledgedSourceIds[srcId] = rec.id;
          }
        }
      }
    }

    // Photo entry cap check (R61-1: <= borrowers + 5 * items)
    final maxPhotoEntries = borrowers.length + (5 * totalItemCount);
    if (rawPhotoEntryCount > maxPhotoEntries) {
      throw BackupValidationException(
        'Backup exceeds maximum allowed photo entries ($rawPhotoEntryCount > $maxPhotoEntries)',
        field: 'photos',
      );
    }

    // Deduplicate retired_ids cleanly (R614-2)
    final retiredMap = <(IdKind, String), RetiredId>{};
    for (final ret in w.retiredIds) {
      final kind = IdKind.fromValue(ret.kind);
      final key = (kind, ret.displayId);
      retiredMap.putIfAbsent(
        key,
        () => RetiredId(
          id: ret.displayId,
          kind: kind,
          retiredAt: DateTime.fromMillisecondsSinceEpoch(
            _parseEpochOrNull(ret.retiredAt) ?? nowEpoch,
            isUtc: true,
          ),
        ),
      );
    }

    List<AuditEntry>? auditEntries;
    if (w.auditLog != null) {
      auditEntries = [
        for (final a in w.auditLog!)
          AuditEntry(
            id: a.id!,
            entityKind: AuditEntityKind.values.byName(a.entityKind),
            entityId: a.entityId,
            recordDisplayId: a.recordDisplayId,
            action: AuditAction.values.byName(a.action),
            changedAt: _parseEpochOrNull(a.changedAt) ?? nowEpoch,
            oldValue: a.oldValue,
            newValue: a.newValue,
            prevHash: a.prevHash,
            hash: a.hash ?? '',
          ),
      ];
    }

    final beforeMoney = Money(beforeDuePaise);
    final afterMoney = Money(afterDuePaise);

    return ValidatedBackupImport(
      sourceVersion: semVer,
      hasInternalIds: decoded.hadInternalIds,
      exportedAt: w.exportedAt,
      settingsDto: w.settings,
      settingsDefaultRateBp: settingsDefaultRateBp,
      resolvedDefaultItemCategory: resolvedDefaultCategory,
      manifest: w.manifest,
      itemRates: itemRates,
      borrowers: borrowers,
      lenders: lenders,
      records: records,
      retiredIds: retiredMap.values.toList(),
      auditEntries: auditEntries,
      roundedValueCount: roundedCount,
      resplitActiveRecordCount: resplitActiveCount,
      beforeTotalDue: beforeMoney,
      afterTotalDue: afterMoney,
      deltaTotalDue: Money(afterMoney.paise - beforeMoney.paise),
      settledSplitMismatchCount: settledSplitMismatchCount,
      expectedPhotoRelativePaths: expectedPhotos,
    );
  }

  /// Verifies the trailing D84 `manifest` SHA-256 over raw UTF-8 bytes, runs
  /// [prepareImport], and recounts counts & paise sums against the manifest.
  static Future<ValidatedBackupImport> prepareImportFromUtf8Bytes(
    Uint8List utf8Bytes, {
    DateOnly? today,
    int? importEpochMs,
    DatabaseBackupSnapshot? expectedLiveSnapshot,
  }) async {
    final hashCheck = await BackupManifestCodec.verifyPayloadHash(utf8Bytes);
    final jsonText = utf8.decode(utf8Bytes);
    final imported = prepareImport(
      jsonText,
      today: today,
      importEpochMs: importEpochMs,
    );
    if (hashCheck.hasManifest && hashCheck.manifest != null) {
      BackupManifestCodec.verifyImportMatchesManifest(
        imported,
        hashCheck.manifest!,
        expectedSnapshot: expectedLiveSnapshot,
      );
    }
    return imported;
  }

  static String? _normalizeOptionalPhone(String? raw) {
    if (raw == null) return null;
    final trimmed = raw.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  static int? _parseEpochOrNull(Object? raw) {
    if (raw == null) return null;
    if (raw is int) return raw;
    if (raw is num) return raw.toInt();
    if (raw is String) {
      final trimmed = raw.trim();
      if (trimmed.isEmpty) return null;
      final asInt = int.tryParse(trimmed);
      if (asInt != null) return asInt;
      if (RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(trimmed)) {
        return DateTime.parse('${trimmed}T00:00:00Z').millisecondsSinceEpoch;
      }
      return DateTime.parse(trimmed).toUtc().millisecondsSinceEpoch;
    }
    throw FormatException('Invalid timestamp in backup JSON: $raw');
  }

  static DateOnly _parseDateOnly(String raw) {
    final trimmed = raw.trim();
    if (trimmed.length >= 10 && RegExp(r'^\d{4}-\d{2}-\d{2}').hasMatch(trimmed)) {
      return DateOnly.parse(trimmed.substring(0, 10));
    }
    return DateOnly.parse(trimmed);
  }

  static int _timestampForSort(Object? raw) {
    return _parseEpochOrNull(raw) ?? 0;
  }

  static DateTime _dateTimeForPrefix(Object? raw) {
    if (raw is String) {
      final trimmed = raw.trim();
      if (trimmed.length >= 10 &&
          RegExp(r'^\d{4}-\d{2}-\d{2}').hasMatch(trimmed)) {
        final d = DateOnly.parse(trimmed.substring(0, 10));
        return DateTime(d.year, d.month, d.day);
      }
    }
    final epoch = _parseEpochOrNull(raw);
    if (epoch != null) {
      return DateTime.fromMillisecondsSinceEpoch(epoch, isUtc: true).toLocal();
    }
    return Clock.nowUtc().toLocal();
  }
}
