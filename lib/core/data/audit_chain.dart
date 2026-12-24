import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:drift/drift.dart';

import '../domain/audit_entry.dart';
import '../domain/enums.dart';
import 'database/database.dart';

final Sha256 _sha256 = Sha256();

/// Builds canonical UTF-8 JSON bytes for hashing one audit entry (D91).
/// Never includes secrets (PIN, recovery code, backup password).
String canonicalAuditEntryPayload({
  required String id,
  required AuditEntityKind entityKind,
  required String entityId,
  required String recordDisplayId,
  required AuditAction action,
  required int changedAt,
  String? oldValue,
  String? newValue,
  String? prevHash,
}) {
  return jsonEncode(<String, Object?>{
    'prevHash': prevHash,
    'id': id,
    'entityKind': entityKind.name,
    'entityId': entityId,
    'recordDisplayId': recordDisplayId,
    'action': action.name,
    'changedAt': changedAt,
    'oldValue': oldValue,
    'newValue': newValue,
  });
}

String _bytesToLowerHex(List<int> bytes) {
  final buf = StringBuffer();
  for (final b in bytes) {
    buf.write(b.toRadixString(16).padLeft(2, '0'));
  }
  return buf.toString();
}

/// Extracts `lastPurgedHash` from a verified `audit_purge` entry's `newValue` JSON (D105).
String? extractLastPurgedHash(AuditEntry entry) {
  if (entry.action != AuditAction.audit_purge) return null;
  final raw = entry.newValue;
  if (raw == null || raw.isEmpty) return null;
  try {
    final decoded = jsonDecode(raw);
    if (decoded is Map<String, Object?>) {
      final hash = decoded['lastPurgedHash'];
      if (hash is String && hash.isNotEmpty) return hash;
    }
  } on Object {
    return null;
  }
  return null;
}

/// Computes the 64-char lowercase hex SHA-256 chain hash for an audit entry (D91).
Future<String> computeAuditHash({
  required String id,
  required AuditEntityKind entityKind,
  required String entityId,
  required String recordDisplayId,
  required AuditAction action,
  required int changedAt,
  String? oldValue,
  String? newValue,
  String? prevHash,
}) async {
  final payload = canonicalAuditEntryPayload(
    id: id,
    entityKind: entityKind,
    entityId: entityId,
    recordDisplayId: recordDisplayId,
    action: action,
    changedAt: changedAt,
    oldValue: oldValue,
    newValue: newValue,
    prevHash: prevHash,
  );
  final digest = await _sha256.hash(utf8.encode(payload));
  return _bytesToLowerHex(digest.bytes);
}

/// Reads the current tip hash of `record_audit` inside the caller's transaction
/// using SQLite `rowid DESC` so insertion order is deterministic even under a fixed clock.
Future<String?> readLatestAuditHash(AppDatabase db) async {
  final rows = await db
      .customSelect(
        'SELECT hash FROM record_audit ORDER BY rowid DESC LIMIT 1;',
        readsFrom: {db.recordAudit},
      )
      .get();
  if (rows.isEmpty) return null;
  final raw = rows.first.readNullable<String>('hash');
  return (raw == null || raw.isEmpty) ? null : raw;
}

/// Appends one hash-chained `record_audit` row inside the caller's transaction (D91).
Future<AuditEntry> appendChainedAuditEntry(
  AppDatabase db, {
  String? id,
  required AuditEntityKind entityKind,
  required String entityId,
  required String recordDisplayId,
  required AuditAction action,
  required int changedAt,
  String? oldValue,
  String? newValue,
}) async {
  final entryId = (id != null && id.isNotEmpty) ? id : AppDatabase.newId();
  final prevHash = await readLatestAuditHash(db);
  final hash = await computeAuditHash(
    id: entryId,
    entityKind: entityKind,
    entityId: entityId,
    recordDisplayId: recordDisplayId,
    action: action,
    changedAt: changedAt,
    oldValue: oldValue,
    newValue: newValue,
    prevHash: prevHash,
  );

  await db.into(db.recordAudit).insert(
        RecordAuditCompanion(
          id: Value(entryId),
          entityKind: Value(entityKind),
          entityId: Value(entityId),
          recordDisplayId: Value(recordDisplayId),
          action: Value(action),
          changedAt: Value(changedAt),
          oldValue: Value(oldValue),
          newValue: Value(newValue),
          prevHash: Value(prevHash),
          hash: Value(hash),
        ),
      );

  return AuditEntry(
    id: entryId,
    entityKind: entityKind,
    entityId: entityId,
    recordDisplayId: recordDisplayId,
    action: action,
    changedAt: changedAt,
    oldValue: oldValue,
    newValue: newValue,
    prevHash: prevHash,
    hash: hash,
  );
}

/// Summary of verifying a `record_audit` hash chain (D90, D91, D105).
class AuditChainVerificationResult {
  const AuditChainVerificationResult({
    required this.totalEntries,
    required this.unhashedCount,
    required this.modifiedIds,
    required this.brokenLinkIds,
  });

  final int totalEntries;
  final int unhashedCount;
  final List<String> modifiedIds;
  final List<String> brokenLinkIds;

  bool get isUnhashedLegacy =>
      totalEntries > 0 && unhashedCount == totalEntries;

  int get issueCount => modifiedIds.length + brokenLinkIds.length;
  bool get isIntact =>
      issueCount == 0 && (unhashedCount == 0 || isUnhashedLegacy);
}

/// O(1)-memory insertion-order (`rowid ASC`) streaming chain verifier (D91, D105, Rev 6.42).
/// Supports post-purge starts whose oldest kept entry has a non-null `prevHash`
/// matching a verified `audit_purge.lastPurgedHash`.
class AuditChainStreamingVerifier {
  int _totalEntries = 0;
  int _unhashedCount = 0;
  bool _seenAnyHashed = false;
  String? _expectedPrevHash;
  String? _firstHashedId;
  String? _firstNonNullPrevHash;
  final Set<String> _purgedAnchorHashes = <String>{};
  final List<String> _modifiedIds = <String>[];
  final List<String> _brokenLinkIds = <String>[];

  Future<void> addBatch(List<AuditEntry> batch) async {
    for (final e in batch) {
      _totalEntries++;
      if (e.hash.isEmpty) {
        _unhashedCount++;
        if (_seenAnyHashed) {
          _brokenLinkIds.add(e.id);
        }
        continue;
      }

      final expected = await computeAuditHash(
        id: e.id,
        entityKind: e.entityKind,
        entityId: e.entityId,
        recordDisplayId: e.recordDisplayId,
        action: e.action,
        changedAt: e.changedAt,
        oldValue: e.oldValue,
        newValue: e.newValue,
        prevHash: e.prevHash,
      );

      final isValidHash = expected == e.hash;
      if (!isValidHash) {
        _modifiedIds.add(e.id);
      } else {
        final anchor = extractLastPurgedHash(e);
        if (anchor != null) {
          _purgedAnchorHashes.add(anchor);
        }
      }

      if (!_seenAnyHashed) {
        _seenAnyHashed = true;
        _firstHashedId = e.id;
        if (e.prevHash != null && e.prevHash!.isNotEmpty) {
          _firstNonNullPrevHash = e.prevHash;
        }
      } else {
        final prev = e.prevHash;
        if (_expectedPrevHash == null || prev != _expectedPrevHash) {
          if (isValidHash) {
            _brokenLinkIds.add(e.id);
          }
        }
      }

      _expectedPrevHash = isValidHash ? e.hash : null;
    }
  }

  AuditChainVerificationResult finalize() {
    if (_totalEntries == 0 || !_seenAnyHashed) {
      return AuditChainVerificationResult(
        totalEntries: _totalEntries,
        unhashedCount: _unhashedCount,
        modifiedIds: const [],
        brokenLinkIds: const [],
      );
    }

    // D105: A non-null prevHash on the oldest kept entry is valid ONLY when
    // it matches a verified `audit_purge.lastPurgedHash`.
    final firstId = _firstHashedId;
    if (_firstNonNullPrevHash != null &&
        firstId != null &&
        !_purgedAnchorHashes.contains(_firstNonNullPrevHash) &&
        !_modifiedIds.contains(firstId) &&
        !_brokenLinkIds.contains(firstId)) {
      _brokenLinkIds.add(firstId);
    }

    return AuditChainVerificationResult(
      totalEntries: _totalEntries,
      unhashedCount: _unhashedCount,
      modifiedIds: List.unmodifiable(_modifiedIds),
      brokenLinkIds: List.unmodifiable(_brokenLinkIds),
    );
  }
}

/// Verifies every row's SHA-256 hash and `prevHash -> hash` continuity regardless of
/// row order (e.g., PK-ordered backup files during restore preview; D90, D91, D105).
Future<AuditChainVerificationResult> verifyAuditChain(
  List<AuditEntry> entries,
) async {
  if (entries.isEmpty) {
    return const AuditChainVerificationResult(
      totalEntries: 0,
      unhashedCount: 0,
      modifiedIds: [],
      brokenLinkIds: [],
    );
  }

  final hashedEntries = <AuditEntry>[];
  var unhashedCount = 0;

  for (final e in entries) {
    if (e.hash.isEmpty) {
      unhashedCount++;
    } else {
      hashedEntries.add(e);
    }
  }

  if (hashedEntries.isEmpty) {
    return AuditChainVerificationResult(
      totalEntries: entries.length,
      unhashedCount: unhashedCount,
      modifiedIds: const [],
      brokenLinkIds: const [],
    );
  }

  final modifiedIds = <String>[];
  final validHashes = <String>{};
  final purgedAnchorHashes = <String>{};

  for (final e in hashedEntries) {
    final expected = await computeAuditHash(
      id: e.id,
      entityKind: e.entityKind,
      entityId: e.entityId,
      recordDisplayId: e.recordDisplayId,
      action: e.action,
      changedAt: e.changedAt,
      oldValue: e.oldValue,
      newValue: e.newValue,
      prevHash: e.prevHash,
    );
    if (expected != e.hash) {
      modifiedIds.add(e.id);
    } else {
      validHashes.add(e.hash);
      final anchor = extractLastPurgedHash(e);
      if (anchor != null) {
        purgedAnchorHashes.add(anchor);
      }
    }
  }

  final brokenLinkIds = <String>[];
  final seenPrevHashes = <String>{};
  var genesisCount = 0;
  var postPurgeStartCount = 0;

  for (final e in hashedEntries) {
    final prev = e.prevHash;
    if (prev == null || prev.isEmpty) {
      genesisCount++;
      if (genesisCount > 1) {
        brokenLinkIds.add(e.id);
      }
      continue;
    }

    final pointsToValidRow = validHashes.contains(prev);
    final pointsToPurgeAnchor =
        !pointsToValidRow && purgedAnchorHashes.contains(prev);

    if (pointsToPurgeAnchor) {
      postPurgeStartCount++;
      if (postPurgeStartCount > 1 && !modifiedIds.contains(e.id)) {
        brokenLinkIds.add(e.id);
      }
      if (!seenPrevHashes.add(prev) && !modifiedIds.contains(e.id)) {
        brokenLinkIds.add(e.id);
      }
      continue;
    }

    if (!pointsToValidRow || !seenPrevHashes.add(prev)) {
      if (!modifiedIds.contains(e.id)) {
        brokenLinkIds.add(e.id);
      }
    }
  }

  // Must have exactly one start (either null genesis or a verified post-purge anchor).
  if (genesisCount == 0 && postPurgeStartCount == 0 && hashedEntries.isNotEmpty) {
    final firstId = hashedEntries.first.id;
    if (!modifiedIds.contains(firstId) && !brokenLinkIds.contains(firstId)) {
      brokenLinkIds.add(firstId);
    }
  }

  return AuditChainVerificationResult(
    totalEntries: entries.length,
    unhashedCount: unhashedCount,
    modifiedIds: List.unmodifiable(modifiedIds),
    brokenLinkIds: List.unmodifiable(brokenLinkIds),
  );
}
