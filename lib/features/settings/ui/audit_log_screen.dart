import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart';

import '../../../core/data/providers/repository_providers.dart';
import '../../../core/domain/audit_entry.dart';
import '../../../core/domain/date_only.dart';
import '../../../core/domain/enums.dart';
import '../../../core/format/format.dart';
import '../../../core/ui/app_ui.dart';

/// Read-only Audit Log screen under Settings (`AuditLogRoute`), filterable by
/// record/party ID and action (§Step 7).
class AuditLogScreen extends ConsumerStatefulWidget {
  const AuditLogScreen({super.key});

  @override
  ConsumerState<AuditLogScreen> createState() => _AuditLogScreenState();
}

class _AuditLogScreenState extends ConsumerState<AuditLogScreen> {
  static const String _allActionsKey = '__all__';

  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  AuditAction? _actionFilter;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final entriesAsync = ref.watch(allAuditEntriesProvider);
    final theme = Theme.of(context);
    final selectedKey = _actionFilter?.name ?? _allActionsKey;

    return Scaffold(
      headers: [
        const AppBar(
          leading: [AppBackButton()],
          title: Text('Audit Log'),
        ),
        Divider(height: 1, thickness: 1, color: theme.colorScheme.border),
      ],
      child: SafeArea(
        top: false,
        bottom: false,
        child: ContentFrame(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppTokens.space16,
                  AppTokens.space12,
                  AppTokens.space16,
                  AppTokens.space8,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      key: const Key('audit_log_search_field'),
                      controller: _searchController,
                      hintText: 'Filter by record or party ID',
                      features: [
                        const InputFeature.leading(
                          Icon(AppIcons.search, size: AppTokens.iconSizeSmall),
                        ),
                        if (_searchQuery.isNotEmpty)
                          InputFeature.trailing(
                            IconButton.ghost(
                              density: ButtonDensity.iconDense,
                              icon: const Icon(AppIcons.close, size: 16),
                              onPressed: () {
                                _searchController.clear();
                                setState(() => _searchQuery = '');
                              },
                            ),
                          ),
                      ],
                      onChanged: (v) => setState(() => _searchQuery = v),
                    ),
                    const Gap(AppTokens.space8),
                    AppFormField(
                      label: 'Action filter',
                      child: Select<String>(
                        key: const Key('audit_log_action_dropdown'),
                        value: selectedKey,
                        itemBuilder: (_, val) => Text(
                          val == _allActionsKey ? 'All actions' : val,
                        ),
                        popup: (_) => SelectPopup<String>(
                          items: SelectItemList(
                            children: [
                              const SelectItemButton<String>(
                                value: _allActionsKey,
                                child: Text('All actions'),
                              ),
                              for (final action in AuditAction.values)
                                SelectItemButton<String>(
                                  value: action.name,
                                  child: Text(action.name),
                                ),
                            ],
                          ),
                        ),
                        onChanged: (val) {
                          if (val == null || val == _allActionsKey) {
                            setState(() => _actionFilter = null);
                            return;
                          }
                          final matched = AuditAction.values.firstWhere(
                            (a) => a.name == val,
                          );
                          setState(() => _actionFilter = matched);
                        },
                      ),
                    ),
                  ],
                ),
              ),
              Divider(height: 1, thickness: 1, color: theme.colorScheme.border),
              Expanded(
                child: entriesAsync.when(
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (err, _) => Center(child: Text(err.toString())),
                  data: (entries) {
                    final q = _searchQuery.trim().toLowerCase();
                    final filtered = entries.where((e) {
                      if (_actionFilter != null && e.action != _actionFilter) {
                        return false;
                      }
                      if (q.isEmpty) return true;
                      return e.recordDisplayId.toLowerCase().contains(q) ||
                          e.entityId.toLowerCase().contains(q);
                    }).toList();

                    if (filtered.isEmpty) {
                      return const Center(child: Text('No audit entries found'));
                    }

                    return ListView.separated(
                      padding: EdgeInsets.fromLTRB(
                        AppTokens.space16,
                        AppTokens.space8,
                        AppTokens.space16,
                        MediaQuery.paddingOf(context).bottom +
                            AppTokens.space16,
                      ),
                      itemCount: filtered.length,
                      separatorBuilder: (_, _) => Divider(
                        height: 1,
                        thickness: 1,
                        color: theme.colorScheme.border,
                      ),
                      itemBuilder: (context, index) {
                        final entry = filtered[index];
                        final dateStr = formatDate(
                          DateOnly.fromDateTime(
                            DateTime.fromMillisecondsSinceEpoch(
                              entry.changedAt,
                              isUtc: true,
                            ).toLocal(),
                          ),
                        );
                        return AppListTile(
                          key: ValueKey('audit_entry_row_${entry.id}'),
                          leading: const Icon(AppIcons.history, size: 18),
                          title: Text(
                            '${entry.recordDisplayId} · ${entry.action.name}',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(_formatSubtitle(entry, dateStr)),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _formatSubtitle(AuditEntry entry, String dateStr) {
    final parts = <String>[dateStr, entry.entityKind.name];
    if (entry.oldValue != null && entry.oldValue!.isNotEmpty) {
      parts.add('Old: ${_compact(entry.oldValue!)}');
    }
    if (entry.newValue != null && entry.newValue!.isNotEmpty) {
      parts.add('New: ${_compact(entry.newValue!)}');
    }
    return parts.join(' · ');
  }

  String _compact(String raw) {
    try {
      return jsonEncode(jsonDecode(raw));
    } catch (_) {
      return raw;
    }
  }
}
