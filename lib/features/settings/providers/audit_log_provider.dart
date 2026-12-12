import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/providers/repository_providers.dart';
import '../../../core/domain/audit_entry.dart';
import '../../../core/domain/date_only.dart';
import '../../../core/format/format.dart';

/// Feature-scoped provider exposing audit log entries without letting
/// `features/settings/ui/` import `core/data/` directly (Rule 12).
final auditLogEntriesProvider = Provider<AsyncValue<List<AuditEntry>>>((ref) {
  return ref.watch(allAuditEntriesProvider);
});

/// Formats one [AuditEntry] into its display title and compact subtitle.
({String title, String subtitle}) formatAuditLogRow(AuditEntry entry) {
  final dateStr = formatDate(
    DateOnly.fromDateTime(
      DateTime.fromMillisecondsSinceEpoch(
        entry.changedAt,
        isUtc: true,
      ).toLocal(),
    ),
  );
  final parts = <String>[dateStr, entry.entityKind.name];
  if (entry.oldValue != null && entry.oldValue!.isNotEmpty) {
    parts.add('Old: ${_compactJson(entry.oldValue!)}');
  }
  if (entry.newValue != null && entry.newValue!.isNotEmpty) {
    parts.add('New: ${_compactJson(entry.newValue!)}');
  }
  return (
    title: '${entry.recordDisplayId} · ${entry.action.name}',
    subtitle: parts.join(' · '),
  );
}

String _compactJson(String raw) {
  try {
    return jsonEncode(jsonDecode(raw));
  } on Object {
    return raw;
  }
}
