import 'enums.dart';

/// Append-only hash-chained audit entry stored in `record_audit` (§2, §3, §4, D91).
class AuditEntry {
  final String id;
  final AuditEntityKind entityKind;
  final String entityId;
  final String recordDisplayId;
  final AuditAction action;
  final int changedAt; // UTC epoch ms
  final String? oldValue; // JSON text
  final String? newValue; // JSON text
  final String? prevHash; // D91
  final String hash; // D91

  const AuditEntry({
    required this.id,
    required this.entityKind,
    required this.entityId,
    required this.recordDisplayId,
    required this.action,
    required this.changedAt,
    this.oldValue,
    this.newValue,
    this.prevHash,
    this.hash = '',
  });
}
