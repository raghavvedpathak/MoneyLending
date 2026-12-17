import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/providers/repository_providers.dart';
import '../../../core/domain/audit_entry.dart';
import '../../../core/domain/date_only.dart';
import '../../../core/domain/enums.dart';
import '../../../core/domain/ledger_row.dart';
import '../../../core/format/format.dart';
import '../../../core/ui/ui_state.dart';

const int auditLogPageSize = 50;

@immutable
class AuditLogFilterState {
  const AuditLogFilterState({
    this.recordDisplayId = '',
    this.action,
  });

  final String recordDisplayId;
  final AuditAction? action;

  AuditLogFilterState copyWith({
    String? recordDisplayId,
    AuditAction? action,
    bool clearAction = false,
  }) {
    return AuditLogFilterState(
      recordDisplayId: recordDisplayId ?? this.recordDisplayId,
      action: clearAction ? null : (action ?? this.action),
    );
  }
}

@immutable
class AuditLogPageViewData {
  const AuditLogPageViewData({
    required this.entries,
    required this.hasMore,
    required this.isLoadingMore,
    required this.isRefreshing,
  });

  final List<AuditEntry> entries;
  final bool hasMore;
  final bool isLoadingMore;
  final bool isRefreshing;
}

class AuditLogFilterNotifier extends Notifier<AuditLogFilterState> {
  @override
  AuditLogFilterState build() => const AuditLogFilterState();

  void setRecordDisplayId(String value) {
    if (state.recordDisplayId == value) return;
    state = state.copyWith(recordDisplayId: value);
  }

  void setAction(AuditAction? action) {
    if (state.action == action) return;
    state = state.copyWith(action: action, clearAction: action == null);
  }
}

final auditLogFilterProvider =
    NotifierProvider<AuditLogFilterNotifier, AuditLogFilterState>(
  AuditLogFilterNotifier.new,
);

/// Keyset-paged Audit Log controller (`50` rows/page on `(changedAt DESC, id DESC)`, D86).
/// Never loads the whole `record_audit` table into memory.
class AuditLogPageNotifier extends Notifier<UiState<AuditLogPageViewData>> {
  int _generation = 0;

  @override
  UiState<AuditLogPageViewData> build() {
    final filter = ref.watch(auditLogFilterProvider);
    // Refresh page 1 whenever exported dataRevision changes without unloading visible rows.
    ref.watch(appSettingsProvider.select((s) => s.asData?.value.dataRevision));

    final gen = ++_generation;
    Future<void>.microtask(() => _loadFirstPage(filter, gen));

    final prev = stateOrNull?.dataOrNull;
    if (prev != null) {
      return UiState.success(
        AuditLogPageViewData(
          entries: prev.entries,
          hasMore: prev.hasMore,
          isLoadingMore: false,
          isRefreshing: true,
        ),
      );
    }
    return const UiState.loading();
  }

  Future<void> _loadFirstPage(
    AuditLogFilterState filter,
    int gen,
  ) async {
    try {
      final rows = await ref.read(auditRepositoryProvider).getAuditPage(
            recordDisplayId: filter.recordDisplayId.trim().isEmpty
                ? null
                : filter.recordDisplayId.trim(),
            action: filter.action,
            pageSize: auditLogPageSize,
          );
      if (!ref.mounted || gen != _generation) return;
      state = UiState.success(
        AuditLogPageViewData(
          entries: rows,
          hasMore: rows.length >= auditLogPageSize,
          isLoadingMore: false,
          isRefreshing: false,
        ),
      );
    } on Object catch (e) {
      if (!ref.mounted || gen != _generation) return;
      state = UiState.error(e.toString());
    }
  }

  /// Appends the next 50 entries using keyset cursor `(last.changedAt, last.id)` (D86).
  Future<void> loadNextPage() async {
    final current = state.dataOrNull;
    if (current == null ||
        !current.hasMore ||
        current.isLoadingMore ||
        current.entries.isEmpty) {
      return;
    }

    final gen = _generation;
    state = UiState.success(
      AuditLogPageViewData(
        entries: current.entries,
        hasMore: current.hasMore,
        isLoadingMore: true,
        isRefreshing: false,
      ),
    );

    try {
      final filter = ref.read(auditLogFilterProvider);
      final last = current.entries.last;
      final nextRows = await ref.read(auditRepositoryProvider).getAuditPage(
            recordDisplayId: filter.recordDisplayId.trim().isEmpty
                ? null
                : filter.recordDisplayId.trim(),
            action: filter.action,
            cursor: AuditPageCursor(changedAt: last.changedAt, id: last.id),
            pageSize: auditLogPageSize,
          );
      if (!ref.mounted || gen != _generation) return;
      state = UiState.success(
        AuditLogPageViewData(
          entries: [...current.entries, ...nextRows],
          hasMore: nextRows.length >= auditLogPageSize,
          isLoadingMore: false,
          isRefreshing: false,
        ),
      );
    } on Object {
      if (!ref.mounted || gen != _generation) return;
      state = UiState.success(
        AuditLogPageViewData(
          entries: current.entries,
          hasMore: current.hasMore,
          isLoadingMore: false,
          isRefreshing: false,
        ),
      );
    }
  }
}

final auditLogPageProvider =
    NotifierProvider<AuditLogPageNotifier, UiState<AuditLogPageViewData>>(
  AuditLogPageNotifier.new,
);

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
