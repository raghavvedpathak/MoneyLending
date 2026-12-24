import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/clock/clock.dart';
import '../../../core/clock/today_provider.dart';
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

/// Feature-level skip notice enum for `AuditLogScreen` (keeps `core/domain/repositories.dart`
/// out of UI files per Step 1 UI boundary).
enum AuditPurgeSkipNotice {
  databaseCheckFailed,
  dataCheckFoundProblem,
  waitingForRecentBackup,
}

@immutable
class AuditPurgeStatusViewData {
  const AuditPurgeStatusViewData({
    required this.retentionMonths,
    this.purgedBeforeDate,
    this.purgedOnDate,
    this.skipNotice,
  });

  final int retentionMonths; // 0 = Forever, or 12 / 24 / 36 / 60
  final DateOnly? purgedBeforeDate;
  final DateOnly? purgedOnDate;
  final AuditPurgeSkipNotice? skipNotice;
}

final auditPurgeStatusProvider =
    FutureProvider.autoDispose<AuditPurgeStatusViewData>((ref) async {
  final settings = ref.watch(appSettingsProvider).asData?.value;
  final today = ref.watch(todayProvider);
  final retention = settings?.auditRetentionMonths ?? 24;
  final latestPurge =
      await ref.watch(auditRepositoryProvider).getLatestPurgeEntry();

  DateOnly? purgedBefore;
  DateOnly? purgedOn;
  if (latestPurge != null) {
    purgedOn = DateOnly.fromDateTime(
      DateTime.fromMillisecondsSinceEpoch(latestPurge.changedAt, isUtc: true)
          .toLocal(),
    );
    try {
      final decoded = jsonDecode(latestPurge.newValue ?? '');
      if (decoded is Map<String, Object?>) {
        final through = (decoded['throughChangedAt'] as num?)?.toInt();
        if (through != null) {
          purgedBefore = DateOnly.fromDateTime(
            DateTime.fromMillisecondsSinceEpoch(through, isUtc: true).toLocal(),
          );
        }
      }
    } on Object {
      // Ignore malformed legacy purge payload JSON.
    }
  }

  AuditPurgeSkipNotice? skipNotice;
  if (settings != null && retention > 0) {
    final currentYm =
        '${today.year.toString().padLeft(4, '0')}-${today.month.toString().padLeft(2, '0')}';
    if (settings.lastAuditPurgeMonth != currentYm) {
      const sevenDaysMs = 7 * 24 * 3600 * 1000;
      if (settings.dbSuspect) {
        skipNotice = AuditPurgeSkipNotice.databaseCheckFailed;
      } else if ((settings.lastDataCheckIssues ?? 0) > 0) {
        skipNotice = AuditPurgeSkipNotice.dataCheckFoundProblem;
      } else if (settings.lastBackupAt == null ||
          (Clock.nowUtcEpoch() - settings.lastBackupAt!) > sevenDaysMs) {
        skipNotice = AuditPurgeSkipNotice.waitingForRecentBackup;
      }
    }
  }

  return AuditPurgeStatusViewData(
    retentionMonths: retention,
    purgedBeforeDate: purgedBefore,
    purgedOnDate: purgedOn,
    skipNotice: skipNotice,
  );
});

final auditRetentionUpdaterProvider =
    Provider<Future<void> Function(int)>((ref) {
  return (int months) => ref
      .read(settingsRepositoryProvider)
      .updateDeviceLocalSettings(auditRetentionMonths: months);
});

String _compactJson(String raw) {
  try {
    return jsonEncode(jsonDecode(raw));
  } on Object {
    return raw;
  }
}
