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

/// Reads the current tip hash of `record_audit` (inside the caller's transaction)
/// using SQLite `rowid DESC` so insertion order is deterministic even when two
/// writes share a millisecond timestamp.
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

/// Summary of verifying a `record_audit` hash chain (D90, D91).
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

/// Verifies every row's SHA-256 hash and `prevHash -> hash` chain continuity (D90, D91).
/// Works regardless of row ordering (e.g., primary-key order from a D84 backup file).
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

  // Entirely unhashed legacy backup (pre-Rev 6.31) — noted on restore, not broken.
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
    }
  }

  final brokenLinkIds = <String>[];
  final seenPrevHashes = <String>{};
  var genesisCount = 0;

  for (final e in hashedEntries) {
    final prev = e.prevHash;
    if (prev == null || prev.isEmpty) {
      genesisCount++;
      if (genesisCount > 1) {
        brokenLinkIds.add(e.id);
      }
      continue;
    }
    // Every non-genesis entry's prevHash must point to a valid entry hash with no forks.
    if (!validHashes.contains(prev) || !seenPrevHashes.add(prev)) {
      if (!modifiedIds.contains(e.id)) {
        brokenLinkIds.add(e.id);
      }
    }
  }

  // If unhashed entries are mixed into an already-hashed chain (except pre-restore legacy
  // rows preceding a single genesis restore entry), flag missing links cleanly.
  if (genesisCount == 0 && hashedEntries.isNotEmpty) {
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
