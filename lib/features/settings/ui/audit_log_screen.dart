import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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
    final selectedKey = _actionFilter?.name ?? _allActionsKey;

    return Scaffold(
      appBar: AppBar(
        leading: const AppBackButton(),
        title: const Text('Audit Log'),
      ),
      body: AppCanvasBackdrop(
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
                  child: AppGlassCard(
                    padding: const EdgeInsets.all(AppTokens.space12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        AppInput(
                          key: const Key('audit_log_search_field'),
                          controller: _searchController,
                          placeholder:
                              const Text('Filter by record or party ID'),
                          leading: const Icon(
                            AppIcons.search,
                            size: AppTokens.iconSizeSmall,
                          ),
                          trailing: _searchQuery.isNotEmpty
                              ? ExcludeFocus(
                                  child: AppIconButton.ghost(
                                    width: 28,
                                    height: 28,
                                    padding: EdgeInsets.zero,
                                    icon: const Icon(AppIcons.close, size: 16),
                                    onPressed: () {
                                      _searchController.clear();
                                      setState(() => _searchQuery = '');
                                    },
                                  ),
                                )
                              : null,
                          onChanged: (v) => setState(() => _searchQuery = v),
                        ),
                        const Gap(AppTokens.space8),
                        AppFormField(
                          label: 'Action filter',
                          child: AppSelect<String>(
                            key: const Key('audit_log_action_dropdown'),
                            value: selectedKey,
                            options: [
                              const AppSelectOption<String>(
                                value: _allActionsKey,
                                label: 'All actions',
                              ),
                              for (final action in AuditAction.values)
                                AppSelectOption<String>(
                                  value: action.name,
                                  label: action.name,
                                ),
                            ],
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
                ),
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
                        return const Center(
                          child: AppEmptyState(
                            icon: AppIcons.history,
                            title: 'No audit entries found',
                          ),
                        );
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
                        separatorBuilder: (_, _) => const Gap(AppTokens.space8),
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
                          return AppGlassCard(
                            padding: EdgeInsets.zero,
                            child: AppListTile(
                              key: ValueKey('audit_entry_row_${entry.id}'),
                              leading: const AppIconBadge(
                                icon: AppIcons.history,
                                size: 36,
                              ),
                              title: Text(
                                '${entry.recordDisplayId} · ${entry.action.name}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              subtitle: Text(_formatSubtitle(entry, dateStr)),
                            ),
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
