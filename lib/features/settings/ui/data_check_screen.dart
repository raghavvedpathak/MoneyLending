import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/domain/data_check.dart';
import '../../../core/domain/date_only.dart';
import '../../../core/navigation/app_route.dart';
import '../../../core/navigation/navigation_helpers.dart';
import '../../../core/ui/app_text.dart';
import '../../../core/ui/app_ui.dart';
import '../providers/data_check_provider.dart';

/// Read-only list of faults found by `Check data` (`/settings/data-check`, D90).
class DataCheckScreen extends ConsumerWidget {
  const DataCheckScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uiState = ref.watch(dataCheckNotifierProvider);
    final theme = Theme.of(context);
    final semantic = context.appColors;

    return Scaffold(
      appBar: AppBar(
        leading: const AppBackButton(),
        title: const Text(AppText.dataCheckScreenTitle),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: AppTokens.space12),
            child: AppButton.tonal(
              key: const Key('data_check_run_now_btn'),
              size: AppButtonSize.sm,
              onPressed: uiState.isLoading
                  ? null
                  : () => ref
                      .read(dataCheckNotifierProvider.notifier)
                      .runCheck(),
              child: const Text(AppText.dataCheckRunNow),
            ),
          ),
        ],
      ),
      body: AppCanvasBackdrop(
        child: SafeArea(
          top: false,
          bottom: false,
          child: ContentFrame(
            child: switch (uiState) {
              UiLoading<DataCheckResult>() => const Center(
                  child: CircularProgressIndicator(),
                ),
              UiError<DataCheckResult>(:final message) => Center(
                  child: Padding(
                    padding: const EdgeInsets.all(AppTokens.space24),
                    child: Text(message, textAlign: TextAlign.center),
                  ),
                ),
              UiSuccess<DataCheckResult>(:final data) => _DataCheckBody(
                  result: data,
                  theme: theme,
                  semantic: semantic,
                ),
            },
          ),
        ),
      ),
    );
  }
}

class _DataCheckBody extends StatelessWidget {
  const _DataCheckBody({
    required this.result,
    required this.theme,
    required this.semantic,
  });

  final DataCheckResult result;
  final ThemeData theme;
  final AppSemanticColors semantic;

  @override
  Widget build(BuildContext context) {
    final checkedDate = DateOnly.fromDateTime(
      DateTime.fromMillisecondsSinceEpoch(
        result.checkedAtUtcMs,
        isUtc: true,
      ).toLocal(),
    );

    if (result.isClean) {
      return AppEmptyState(
        icon: AppIcons.check,
        title: AppText.dataCheckCleanMessage,
        subtitle: AppText.formatDataCheckLastRun(checkedDate),
      );
    }

    return ListView.separated(
      padding: EdgeInsets.fromLTRB(
        AppTokens.space16,
        AppTokens.space12,
        AppTokens.space16,
        MediaQuery.paddingOf(context).bottom + AppTokens.space24,
      ),
      itemCount: result.issues.length + 1,
      separatorBuilder: (_, _) => const Gap(AppTokens.space8),
      itemBuilder: (context, index) {
        if (index == 0) {
          return AppGlassCard(
            padding: const EdgeInsets.all(AppTokens.space12),
            borderColor: semantic.red.withValues(alpha: 0.4),
            child: Row(
              children: [
                Icon(
                  AppIcons.warning,
                  color: semantic.red,
                  size: AppTokens.iconSizeSmall,
                ),
                const Gap(AppTokens.space12),
                Expanded(
                  child: Text(
                    AppText.formatDataCheckLastRun(checkedDate),
                    style: theme.textTheme.labelMedium,
                  ),
                ),
              ],
            ),
          );
        }

        final issue = result.issues[index - 1];
        final canOpenRecord =
            issue.recordId != null && issue.recordId!.isNotEmpty;

        return AppGlassCard(
          key: ValueKey('data_check_issue_${index - 1}'),
          padding: EdgeInsets.zero,
          child: AppListTile(
            leading: AppIconBadge(
              icon: AppIcons.errorOutline,
              size: AppTokens.space40,
              backgroundColor: semantic.redContainer,
              foregroundColor: semantic.red,
            ),
            title: Text(issue.transactionId ?? issue.kind.name),
            subtitle: Text(issue.detail),
            trailing: canOpenRecord
                ? const Icon(
                    AppIcons.arrowForward,
                    size: AppTokens.iconSizeSmall,
                  )
                : null,
            onTap: canOpenRecord
                ? () => openPush(
                      context,
                      AppRoute.recordDetail(issue.recordId!),
                    )
                : null,
          ),
        );
      },
    );
  }
}
