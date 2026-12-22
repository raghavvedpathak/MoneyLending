import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/domain/enums.dart';
import '../../../core/ui/app_text.dart';
import '../../../core/ui/app_ui.dart';
import '../providers/audit_log_provider.dart';

/// Read-only keyset-paged Audit Log screen under Settings (`AuditLogRoute`, D86, D82).
class AuditLogScreen extends ConsumerStatefulWidget {
  const AuditLogScreen({super.key});

  @override
  ConsumerState<AuditLogScreen> createState() => _AuditLogScreenState();
}

class _AuditLogScreenState extends ConsumerState<AuditLogScreen> {
  static const String _allActionsKey = '__all__';
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _searchController.text = ref.read(auditLogFilterProvider).recordDisplayId;
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final filter = ref.watch(auditLogFilterProvider);
    final filterNotifier = ref.read(auditLogFilterProvider.notifier);
    final pageState = ref.watch(auditLogPageProvider);
    final pageNotifier = ref.read(auditLogPageProvider.notifier);
    final purgeStatus = ref.watch(auditPurgeStatusProvider).asData?.value;
    final colors = context.appColors;
    final selectedKey = filter.action?.name ?? _allActionsKey;
    const retentionChoices = <int>[12, 24, 36, 60, 0];
    final currentRetention =
        retentionChoices.contains(purgeStatus?.retentionMonths)
            ? purgeStatus!.retentionMonths
            : 24;
    final skipReasonText = switch (purgeStatus?.skipNotice) {
      AuditPurgeSkipNotice.databaseCheckFailed =>
        AppText.auditPurgeSkipDbFailed,
      AuditPurgeSkipNotice.dataCheckFoundProblem =>
        AppText.auditPurgeSkipDataCheck,
      AuditPurgeSkipNotice.waitingForRecentBackup =>
        AppText.auditPurgeSkipWaitingBackup,
      null => null,
    };

    return Scaffold(
      appBar: AppBar(
        leading: const AppBackButton(),
        title: const Text(AppText.auditLogScreenTitle),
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
                        AppTextField(
                          key: const Key('audit_log_search_field'),
                          controller: _searchController,
                          hintText: AppText.auditLogSearchHint,
                          isLastField: true,
                          leading: const Icon(
                            AppIcons.search,
                            size: AppTokens.iconSizeSmall,
                          ),
                          trailing: filter.recordDisplayId.isNotEmpty
                              ? ExcludeFocus(
                                  child: AppIconButton.ghost(
                                    width: AppTokens.space32,
                                    height: AppTokens.space32,
                                    padding: EdgeInsets.zero,
                                    icon: const Icon(
                                      AppIcons.close,
                                      size: AppTokens.iconSizeSmall,
                                    ),
                                    onPressed: () {
                                      _searchController.clear();
                                      filterNotifier.setRecordDisplayId('');
                                    },
                                  ),
                                )
                              : null,
                          onChanged: filterNotifier.setRecordDisplayId,
                        ),
                        const Gap(AppTokens.space8),
                        AppFormField(
                          label: AppText.auditLogActionFilterLabel,
                          child: AppSelect<String>(
                            key: const Key('audit_log_action_dropdown'),
                            value: selectedKey,
                            options: [
                              const AppSelectOption<String>(
                                value: _allActionsKey,
                                label: AppText.auditLogAllActions,
                              ),
                              for (final action in AuditAction.values)
                                AppSelectOption<String>(
                                  value: action.name,
                                  label: action.name,
                                ),
                            ],
                            onChanged: (val) {
                              if (val == null || val == _allActionsKey) {
                                filterNotifier.setAction(null);
                                return;
                              }
                              final matched = AuditAction.values.firstWhere(
                                (a) => a.name == val,
                              );
                              filterNotifier.setAction(matched);
                            },
                          ),
                        ),
                        const Gap(AppTokens.space8),
                        AppFormField(
                          label: AppText.auditRetentionLabel,
                          child: AppSelect<int>(
                            key: const Key('audit_log_retention_dropdown'),
                            value: currentRetention,
                            options: [
                              for (final m in retentionChoices)
                                AppSelectOption<int>(
                                  value: m,
                                  label: m == 0
                                      ? AppText.auditKeepForever
                                      : AppText.formatAuditKeepMonths(m),
                                ),
                            ],
                            onChanged: (val) {
                              if (val == null) return;
                              ref.read(auditRetentionUpdaterProvider)(val);
                            },
                          ),
                        ),
                        if (skipReasonText != null) ...[
                          const Gap(AppTokens.space6),
                          Text(
                            skipReasonText,
                            key: const Key('audit_log_purge_skip_note'),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colors.amber,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: switch (pageState) {
                    UiLoading<AuditLogPageViewData>() => const Center(
                        child: CircularProgressIndicator(),
                      ),
                    UiError<AuditLogPageViewData>(:final message) => Center(
                        child: Padding(
                          padding: const EdgeInsets.all(AppTokens.space24),
                          child: Text(message, textAlign: TextAlign.center),
                        ),
                      ),
                    UiSuccess<AuditLogPageViewData>(:final data) => Column(
                        children: [
                          if (data.isRefreshing)
                            const LinearProgressIndicator(),
                          Expanded(
                            child: data.entries.isEmpty
                                ? const Center(
                                    child: AppEmptyState(
                                      icon: AppIcons.history,
                                      title: AppText.auditLogEmptyTitle,
                                    ),
                                  )
                                : NotificationListener<ScrollNotification>(
                                    onNotification: (notification) {
                                      if (data.hasMore &&
                                          !data.isLoadingMore &&
                                          notification.metrics.pixels >=
                                              notification
                                                      .metrics.maxScrollExtent -
                                                  AppTokens.space48 * 4) {
                                        pageNotifier.loadNextPage();
                                      }
                                      return false;
                                    },
                                    child: ListView.separated(
                                      padding: EdgeInsets.fromLTRB(
                                        AppTokens.space16,
                                        AppTokens.space8,
                                        AppTokens.space16,
                                        MediaQuery.paddingOf(context).bottom +
                                            AppTokens.space16,
                                      ),
                                      itemCount: data.entries.length +
                                          (data.hasMore ? 1 : 0),
                                      separatorBuilder: (_, _) =>
                                          const Gap(AppTokens.space8),
                                      itemBuilder: (context, index) {
                                        if (index >= data.entries.length) {
                                          return Center(
                                            child: Padding(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                vertical: AppTokens.space12,
                                              ),
                                              child: data.isLoadingMore
                                                  ? const CircularProgressIndicator()
                                                  : AppButton.outline(
                                                      key: const Key(
                                                        'audit_log_load_more_btn',
                                                      ),
                                                      onPressed: pageNotifier
                                                          .loadNextPage,
                                                      child: const Text(
                                                        AppText.actionLoadMore,
                                                      ),
                                                    ),
                                            ),
                                          );
                                        }

                                        final entry = data.entries[index];
                                        final row = formatAuditLogRow(entry);
                                        return AppGlassCard(
                                          padding: EdgeInsets.zero,
                                          child: AppListTile(
                                            key: ValueKey(
                                              'audit_entry_row_${entry.id}',
                                            ),
                                            leading: const AppIconBadge(
                                              icon: AppIcons.history,
                                              size: AppTokens.space40,
                                            ),
                                            title: Text(
                                              row.title,
                                              style: theme.textTheme.titleSmall,
                                            ),
                                            subtitle: Text(row.subtitle),
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                          ),
                        ],
                      ),
                  },
                ),
                if (purgeStatus?.purgedBeforeDate != null &&
                    purgeStatus?.purgedOnDate != null)
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      AppTokens.space16,
                      AppTokens.space8,
                      AppTokens.space16,
                      MediaQuery.paddingOf(context).bottom + AppTokens.space12,
                    ),
                    child: Text(
                      AppText.formatAuditPurgeFooter(
                        purgeStatus!.purgedBeforeDate!,
                        purgeStatus.purgedOnDate!,
                      ),
                      key: const Key('audit_log_purge_footer'),
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
