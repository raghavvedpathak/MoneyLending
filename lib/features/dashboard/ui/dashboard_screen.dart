import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/domain/caps.dart';
import '../../../core/domain/dashboard_stats.dart';
import '../../../core/domain/date_only.dart';
import '../../../core/domain/money.dart';
import '../../../core/domain/risk.dart';
import '../../../core/format/format.dart';
import '../../../core/navigation/app_route.dart';
import '../../../core/navigation/navigation_helpers.dart';
import '../../../core/ui/app_text.dart';
import '../../../core/ui/app_ui.dart';
import '../providers/dashboard_provider.dart';

/// Dashboard tab screen (Step 5, D22, D59, D68, D80, D81, D82).
class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({
    super.key,
    this.backupBannerSlot,
    this.onOpenOverdue,
    this.onOpenDataCheck,
    this.onOpenSettings,
  });

  final Widget? backupBannerSlot;
  final VoidCallback? onOpenOverdue;
  final VoidCallback? onOpenDataCheck;
  final VoidCallback? onOpenSettings;

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  final ScrollController _scrollController = ScrollController();
  final GlobalKey _rateCardKey = GlobalKey();

  void _scrollToRateCard() {
    final ctx = _rateCardKey.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(
        ctx,
        duration: AppTokens.durationMedium,
        curve: Curves.easeOut,
      );
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  List<ItemCategoryRate> _fallbackCategories(
    List<ItemRate> rates,
    String defaultCategory,
  ) {
    final target = defaultCategory.trim().isEmpty
        ? defaultBuiltInItemCategory
        : defaultCategory.trim();
    final targetLower = target.toLowerCase();
    for (final r in rates) {
      if (r.itemCategory.trim().toLowerCase() == targetLower) {
        return [ItemCategoryRate(category: r.itemCategory, rate: r)];
      }
    }
    return [ItemCategoryRate(category: target)];
  }

  @override
  Widget build(BuildContext context) {
    final uiState = ref.watch(dashboardNotifierProvider);
    final liveCategories = ref.watch(dashboardLiveCategoriesProvider);
    final semantic = context.appColors;
    final isCompact = windowClassOf(context).isCompact;
    final outerBottomPadding = MediaQuery.paddingOf(context).bottom;

    return Scaffold(
      appBar: AppBar(
        title: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppBrandLogo(
              key: Key('dashboard_brand_logo'),
              size: AppTokens.iconSizeLarge,
            ),
            Gap(AppTokens.space12),
            Flexible(
              child: Text(
                AppText.tabDashboard,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: isCompact
            ? null
            : [
                Padding(
                  padding: const EdgeInsets.only(right: AppTokens.space12),
                  child: AppTooltip(
                    builder: (_) => const Text(AppText.actionNewRecord),
                    child: AppButton(
                      key: const Key('new_record_fab'),
                      size: AppButtonSize.sm,
                      leading: const Icon(
                        AppIcons.add,
                        size: AppTokens.iconSizeSmall,
                      ),
                      onPressed: () => showNewRecordTypeMenuAndSheet(context),
                      child: const Text(AppText.actionNewRecord),
                    ),
                  ),
                ),
              ],
      ),
      floatingActionButton: isCompact
          ? FloatingActionButton.extended(
              key: const Key('new_record_fab'),
              heroTag: null,
              onPressed: () => showNewRecordTypeMenuAndSheet(context),
              icon: const Icon(AppIcons.add),
              label: const Text(AppText.actionNewRecord),
            )
          : null,
      floatingActionButtonLocation: isCompact
          ? _DockedAboveOuterNavFabLocation(outerBottomPadding)
          : null,
      body: AppCanvasBackdrop(
        child: SafeArea(
          top: false,
          bottom: false,
          child: switch (uiState) {
            UiLoading<DashboardViewData>() => const Center(
                child: CircularProgressIndicator(),
              ),
            UiError<DashboardViewData>(:final message) => Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(AppTokens.space24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        AppIcons.errorOutline,
                        color: semantic.red,
                        size: AppTokens.iconSizeLarge,
                      ),
                      const Gap(AppTokens.space12),
                      Text(message, textAlign: TextAlign.center),
                    ],
                  ),
                ),
              ),
            UiSuccess<DashboardViewData>(:final data) => _DashboardBody(
                scrollController: _scrollController,
                rateCardKey: _rateCardKey,
                data: data,
                categories: liveCategories ??
                    _fallbackCategories(
                      data.debouncedRates,
                      data.defaultItemCategory,
                    ),
                backupBannerSlot: widget.backupBannerSlot,
                onTapStaleRatesBanner: data.defaultCategoryIsStale
                    ? _scrollToRateCard
                    : () => openPush(context, AppRoute.settingsItemRates),
                onTapOverdueBanner: widget.onOpenOverdue ??
                    () => context.go(AppRoute.reportsOverdue.path),
                onTapDataCheckBanner: widget.onOpenDataCheck ??
                    () => openPush(context, AppRoute.settingsDataCheck),
                onOpenSettings: widget.onOpenSettings ??
                    () => context.go(AppRoute.settings.path),
                onRetryDatabaseCheck: () => ref
                    .read(dashboardNotifierProvider.notifier)
                    .retryDatabaseCheck(),
                onDismissAppLockBanner: () => ref
                    .read(dashboardNotifierProvider.notifier)
                    .dismissAppLockBanner(),
              ),
          },
        ),
      ),
    );
  }
}

class _DashboardBody extends StatelessWidget {
  const _DashboardBody({
    required this.scrollController,
    required this.rateCardKey,
    required this.data,
    required this.categories,
    required this.backupBannerSlot,
    required this.onTapStaleRatesBanner,
    required this.onTapOverdueBanner,
    required this.onTapDataCheckBanner,
    required this.onOpenSettings,
    required this.onRetryDatabaseCheck,
    required this.onDismissAppLockBanner,
  });

  final ScrollController scrollController;
  final GlobalKey rateCardKey;
  final DashboardViewData data;
  final List<ItemCategoryRate> categories;
  final Widget? backupBannerSlot;
  final VoidCallback onTapStaleRatesBanner;
  final VoidCallback onTapOverdueBanner;
  final VoidCallback onTapDataCheckBanner;
  final VoidCallback onOpenSettings;
  final VoidCallback onRetryDatabaseCheck;
  final VoidCallback onDismissAppLockBanner;

  @override
  Widget build(BuildContext context) {
    final isCompact = windowClassOf(context).isCompact;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final bottomPadding = bottomInset +
        (isCompact
            ? AppTokens.space48 + AppTokens.space40
            : AppTokens.space32);

    return SingleChildScrollView(
      controller: scrollController,
      padding: EdgeInsets.fromLTRB(
        AppTokens.space16,
        AppTokens.space12,
        AppTokens.space16,
        bottomPadding,
      ),
      child: ContentFrame(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 1. Database check failed banner (D89)
            if (data.dbSuspect) ...[
              _DbSuspectBanner(
                onRestore: onOpenSettings,
                onTryAgain: onRetryDatabaseCheck,
              ),
              const Gap(AppTokens.space12),
            ],

            // 2. Backup reminder banner (Step 10)
            if (backupBannerSlot != null) ...[
              backupBannerSlot!,
              const Gap(AppTokens.space12),
            ],

            // 3. Data check issue banner (D90)
            if (data.dataCheckIssues > 0) ...[
              _DataCheckBanner(
                issueCount: data.dataCheckIssues,
                onTap: onTapDataCheckBanner,
              ),
              const Gap(AppTokens.space12),
            ],

            // 4. App lock is off banner (D91)
            if (data.showAppLockOffBanner) ...[
              _AppLockOffBanner(
                onSetPin: onOpenSettings,
                onDismiss: onDismissAppLockBanner,
              ),
              const Gap(AppTokens.space12),
            ],

            // 5. Overdue banner (D59, D80): only overdue/collateral signal on Dashboard
            if (data.overdueBannerCount > 0) ...[
              _OverdueBanner(
                count: data.overdueBannerCount,
                onTap: onTapOverdueBanner,
              ),
              const Gap(AppTokens.space12),
            ],

            // 6. Stale-rate banner (D99): visible above summary cards; tapping scrolls
            // down to Rate Management Card when default category is stale.
            if (data.oldestStaleRateDate != null) ...[
              _StaleRateBanner(
                oldestDate: data.oldestStaleRateDate!,
                onTap: onTapStaleRatesBanner,
              ),
              const Gap(AppTokens.space12),
            ],

            // 7. Borrowers, Lenders, Net interest (accrued) summary cards
            _SummaryCardsGrid(stats: data.stats),
            const Gap(AppTokens.space12),

            // 8. Rate Management Card (bottom of Dashboard; Gold & Silver first, no Add category row; D81)
            _RateManagementCard(
              key: rateCardKey,
              categories: categories,
            ),
          ],
        ),
      ),
    );
  }
}

class _DbSuspectBanner extends StatelessWidget {
  const _DbSuspectBanner({
    required this.onRestore,
    required this.onTryAgain,
  });

  final VoidCallback onRestore;
  final VoidCallback onTryAgain;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = context.appColors;
    return Material(
      key: const Key('dash_db_suspect_banner'),
      color: semantic.redContainer,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTokens.radius12),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppTokens.space16,
          vertical: AppTokens.space12,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  AppIcons.errorOutline,
                  color: semantic.red,
                  size: AppTokens.iconSizeSmall,
                ),
                const Gap(AppTokens.space12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppText.databaseCheckFailedTitle,
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: theme.colorScheme.onSurface,
                        ),
                      ),
                      const Gap(AppTokens.space4),
                      Text(
                        AppText.databaseCheckFailedDescription,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurface,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const Gap(AppTokens.space8),
            Wrap(
              spacing: AppTokens.space8,
              runSpacing: AppTokens.space4,
              alignment: WrapAlignment.end,
              children: [
                AppButton.outline(
                  key: const Key('dash_db_restore_btn'),
                  size: AppButtonSize.sm,
                  onPressed: onRestore,
                  child: const Text(AppText.actionRestoreFromBackup),
                ),
                AppButton.tonal(
                  key: const Key('dash_db_retry_btn'),
                  size: AppButtonSize.sm,
                  onPressed: onTryAgain,
                  child: const Text(AppText.actionTryAgain),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _DataCheckBanner extends StatelessWidget {
  const _DataCheckBanner({
    required this.issueCount,
    required this.onTap,
  });

  final int issueCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = context.appColors;
    return Material(
      key: const Key('dash_data_check_banner'),
      color: semantic.redContainer,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTokens.radius12),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppTokens.radius12),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(
            horizontal: AppTokens.space16,
            vertical: AppTokens.space12,
          ),
          child: Row(
            children: [
              Icon(
                AppIcons.errorOutline,
                color: semantic.red,
                size: AppTokens.iconSizeSmall,
              ),
              const Gap(AppTokens.space12),
              Expanded(
                child: Text(
                  AppText.formatDataCheckBanner(issueCount),
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: theme.colorScheme.onSurface,
                  ),
                ),
              ),
              const Icon(
                AppIcons.arrowForward,
                size: AppTokens.iconSizeSmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AppLockOffBanner extends StatelessWidget {
  const _AppLockOffBanner({
    required this.onSetPin,
    required this.onDismiss,
  });

  final VoidCallback onSetPin;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppGlassCard(
      key: const Key('dash_app_lock_off_banner'),
      padding: const EdgeInsets.symmetric(
        horizontal: AppTokens.space16,
        vertical: AppTokens.space12,
      ),
      child: Wrap(
        spacing: AppTokens.space12,
        runSpacing: AppTokens.space8,
        crossAxisAlignment: WrapCrossAlignment.center,
        alignment: WrapAlignment.spaceBetween,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                AppIcons.lock,
                color: theme.colorScheme.primary,
                size: AppTokens.iconSizeSmall,
              ),
              const Gap(AppTokens.space12),
              Flexible(
                child: Text(
                  AppText.appLockOffBannerMessage,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: theme.colorScheme.onSurface,
                  ),
                ),
              ),
            ],
          ),
          Wrap(
            spacing: AppTokens.space8,
            runSpacing: AppTokens.space4,
            children: [
              AppButton.tonal(
                key: const Key('dash_set_pin_btn'),
                size: AppButtonSize.sm,
                onPressed: onSetPin,
                child: const Text(AppText.actionSetPin),
              ),
              AppButton.ghost(
                key: const Key('dash_dismiss_lock_btn'),
                size: AppButtonSize.sm,
                onPressed: onDismiss,
                child: const Text(AppText.actionDoNotRemindMe),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _OverdueBanner extends StatelessWidget {
  const _OverdueBanner({
    required this.count,
    required this.onTap,
  });

  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = context.appColors;
    return Material(
      key: const Key('dash_overdue_banner'),
      color: semantic.amberContainer,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTokens.radius12),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppTokens.radius12),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(
            horizontal: AppTokens.space16,
            vertical: AppTokens.space12,
          ),
          child: Row(
            children: [
              Icon(
                AppIcons.warning,
                color: semantic.amber,
                size: AppTokens.iconSizeSmall,
              ),
              const Gap(AppTokens.space12),
              Expanded(
                child: Text(
                  AppText.formatOverdueBanner(count),
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: theme.colorScheme.onSurface,
                  ),
                ),
              ),
              const Icon(
                AppIcons.arrowForward,
                size: AppTokens.iconSizeSmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StaleRateBanner extends StatelessWidget {
  const _StaleRateBanner({
    required this.oldestDate,
    required this.onTap,
  });

  final DateOnly oldestDate;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = context.appColors;
    return Material(
      key: const Key('dash_stale_rate_banner'),
      color: semantic.amberContainer,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTokens.radius12),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppTokens.radius12),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(
            horizontal: AppTokens.space16,
            vertical: AppTokens.space12,
          ),
          child: Row(
            children: [
              Icon(
                AppIcons.warning,
                color: semantic.amber,
                size: AppTokens.iconSizeSmall,
              ),
              const Gap(AppTokens.space12),
              Expanded(
                child: Text(
                  AppText.formatStaleRatesBanner(oldestDate),
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: theme.colorScheme.onSurface,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RateManagementCard extends StatelessWidget {
  const _RateManagementCard({
    super.key,
    required this.categories,
  });

  final List<ItemCategoryRate> categories;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isCompact = windowClassOf(context).isCompact;

    return AppGlassCard(
      padding: const EdgeInsets.all(AppTokens.space16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              AppIconBadge(
                icon: AppIcons.category,
                backgroundColor: colors.primaryContainer,
                foregroundColor: colors.primary,
              ),
              const Gap(AppTokens.space12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppText.dashboardRateManagementTitle,
                      style: theme.textTheme.titleMedium,
                    ),
                    Text(
                      AppText.dashboardRateManagementSubtitle,
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              if (!isCompact)
                AppButton.ghost(
                  key: const Key('dash_manage_rates_btn'),
                  size: AppButtonSize.sm,
                  onPressed: () => openPush(context, AppRoute.settingsItemRates),
                  trailing: const Icon(
                    AppIcons.arrowForward,
                    size: AppTokens.iconSizeSmall,
                  ),
                  child: const Text(AppText.dashboardManageRates),
                ),
            ],
          ),
          if (isCompact) ...[
            const Gap(AppTokens.space6),
            Align(
              alignment: Alignment.centerRight,
              child: AppButton.ghost(
                key: const Key('dash_manage_rates_btn'),
                size: AppButtonSize.sm,
                onPressed: () => openPush(context, AppRoute.settingsItemRates),
                trailing: const Icon(
                  AppIcons.arrowForward,
                  size: AppTokens.iconSizeSmall,
                ),
                child: const Text(AppText.dashboardManageRates),
              ),
            ),
          ],
          const Gap(AppTokens.space12),
          for (var i = 0; i < categories.length; i++) ...[
            if (i > 0) const Gap(AppTokens.space8),
            _RateCategoryRow(
              key: ValueKey('dash_rate_${categories[i].category}'),
              categoryRate: categories[i],
            ),
          ],
        ],
      ),
    );
  }
}

class _RateCategoryRow extends ConsumerStatefulWidget {
  const _RateCategoryRow({
    super.key,
    required this.categoryRate,
  });

  final ItemCategoryRate categoryRate;

  @override
  ConsumerState<_RateCategoryRow> createState() => _RateCategoryRowState();
}

class _RateCategoryRowState extends ConsumerState<_RateCategoryRow> {
  Money? _editedRate;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _editedRate = widget.categoryRate.rate?.ratePerUnit;
  }

  @override
  void didUpdateWidget(covariant _RateCategoryRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldRate = oldWidget.categoryRate.rate;
    final newRate = widget.categoryRate.rate;
    if (oldRate?.ratePerUnit != newRate?.ratePerUnit ||
        oldRate?.effectiveDate != newRate?.effectiveDate) {
      _editedRate = newRate?.ratePerUnit;
    }
  }

  Future<void> _onUpdatePressed() async {
    final notifier = ref.read(dashboardNotifierProvider.notifier);
    final err = await notifier.updateCategoryRate(
      category: widget.categoryRate.category,
      rate: _editedRate,
    );
    if (!mounted) return;
    setState(() => _errorText = err);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isCompact = windowClassOf(context).isCompact;
    final currentRate = widget.categoryRate.rate;

    final labelBlock = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          widget.categoryRate.category,
          style: theme.textTheme.titleSmall,
        ),
        Text(
          currentRate == null
              ? AppText.rateNotSet
              : AppText.formatEffectiveDate(currentRate.effectiveDate),
          style: theme.textTheme.bodySmall?.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
      ],
    );

    final input = MoneyInputField(
      key: Key('dash_rate_input_${widget.categoryRate.category}'),
      value: _editedRate,
      label: AppText.ratePerGramLabel,
      errorText: _errorText,
      isLastField: true,
      onChanged: (v) {
        setState(() {
          _editedRate = v;
          _errorText = null;
        });
      },
    );

    final button = AppButton.tonal(
      key: Key('dash_rate_update_${widget.categoryRate.category}'),
      onPressed: _onUpdatePressed,
      child: const Text(AppText.actionUpdate),
    );

    return AppFormScope(
      onSubmit: _onUpdatePressed,
      enablePopScope: false,
      child: Container(
        padding: const EdgeInsets.all(AppTokens.space12),
        decoration: BoxDecoration(
          color: colors.surfaceContainerLow,
          borderRadius: BorderRadius.circular(AppTokens.radius12),
          border: Border.all(
            color: colors.outlineVariant.withValues(alpha: 0.75),
          ),
        ),
        child: isCompact
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  labelBlock,
                  const Gap(AppTokens.space8),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(child: input),
                      const Gap(AppTokens.space8),
                      button,
                    ],
                  ),
                ],
              )
            : Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(flex: 2, child: labelBlock),
                  const Gap(AppTokens.space12),
                  Expanded(flex: 2, child: input),
                  const Gap(AppTokens.space8),
                  button,
                ],
              ),
      ),
    );
  }
}

class _SummaryCardsGrid extends StatelessWidget {
  const _SummaryCardsGrid({required this.stats});

  final DashboardStats stats;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final semantic = context.appColors;
    final isNeg = stats.netInterest.isNegative;
    final isPos = stats.netInterest > Money.zero;
    final netColor =
        isNeg ? semantic.red : (isPos ? semantic.green : colors.onSurface);

    return ResponsiveCardGrid(
      children: [
        AppGlassCard(
          key: const Key('dashboard_borrowers_card'),
          padding: const EdgeInsets.all(AppTokens.space16),
          borderColor: semantic.partyBorder(isBorrower: true),
          onTap: () => context.go(AppRoute.borrowers.path),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  AppIconBadge(
                    icon: AppIcons.borrowers,
                    backgroundColor: semantic.borrowerContainer,
                    foregroundColor: semantic.borrowerAccent,
                  ),
                  const Gap(AppTokens.space12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          AppText.dashboardBorrowersTitle,
                          style: theme.textTheme.titleSmall,
                        ),
                        Text(
                          AppText.dashboardBorrowersCaption,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(
                    AppIcons.arrowForward,
                    size: AppTokens.iconSizeSmall,
                  ),
                ],
              ),
              const Gap(AppTokens.space12),
              Wrap(
                spacing: AppTokens.space8,
                runSpacing: AppTokens.space6,
                crossAxisAlignment: WrapCrossAlignment.center,
                alignment: WrapAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppText.dashboardTotalDueLabel,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                      Text(
                        formatCurrency(stats.totalDueBorrowers),
                        style: theme.textTheme.headlineSmall?.copyWith(
                          color: semantic.borrowerAccent,
                          fontFeatures: AppTokens.tabularFigures,
                        ),
                      ),
                    ],
                  ),
                  AppBadge.secondary(
                    child: Text(
                      AppText.formatActiveRecordsCount(
                        stats.activeBorrowerCount,
                      ),
                    ),
                  ),
                ],
              ),
              const Gap(AppTokens.space12),
              AppKpiGrid(
                items: [
                  AppKpiTileData(
                    label: AppText.dashboardPrincipalLentLabel,
                    value: formatCurrency(stats.totalPrincipalLent),
                  ),
                  AppKpiTileData(
                    label: AppText.dashboardInterestAccruedLabel,
                    value: formatCurrency(
                      stats.totalInterestAccruedBorrowers,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        AppGlassCard(
          key: const Key('dashboard_lenders_card'),
          padding: const EdgeInsets.all(AppTokens.space16),
          borderColor: semantic.partyBorder(isBorrower: false),
          onTap: () => context.go(AppRoute.borrowersLendersSegment.path),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  AppIconBadge(
                    icon: AppIcons.lenders,
                    backgroundColor: semantic.lenderContainer,
                    foregroundColor: semantic.lenderAccent,
                  ),
                  const Gap(AppTokens.space12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          AppText.dashboardLendersTitle,
                          style: theme.textTheme.titleSmall,
                        ),
                        Text(
                          AppText.dashboardLendersCaption,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(
                    AppIcons.arrowForward,
                    size: AppTokens.iconSizeSmall,
                  ),
                ],
              ),
              const Gap(AppTokens.space12),
              Wrap(
                spacing: AppTokens.space8,
                runSpacing: AppTokens.space6,
                crossAxisAlignment: WrapCrossAlignment.center,
                alignment: WrapAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppText.dashboardTotalDueLendersLabel,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                      Text(
                        formatCurrency(stats.totalDueLenders),
                        style: theme.textTheme.headlineSmall?.copyWith(
                          color: semantic.lenderAccent,
                          fontFeatures: AppTokens.tabularFigures,
                        ),
                      ),
                    ],
                  ),
                  AppBadge.secondary(
                    child: Text(
                      AppText.formatActiveRecordsCount(stats.activeLenderCount),
                    ),
                  ),
                ],
              ),
              const Gap(AppTokens.space12),
              AppKpiGrid(
                items: [
                  AppKpiTileData(
                    label: AppText.dashboardPrincipalBorrowedLabel,
                    value: formatCurrency(stats.totalPrincipalBorrowed),
                  ),
                  AppKpiTileData(
                    label: AppText.dashboardInterestPayableLabel,
                    value: formatCurrency(
                      stats.totalInterestPayableLenders,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        AppGlassCard(
          key: const Key('dashboard_net_interest_card'),
          padding: const EdgeInsets.all(AppTokens.space16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  AppIconBadge(
                    icon: isNeg ? AppIcons.trendingDown : AppIcons.trendingUp,
                    backgroundColor: isNeg
                        ? semantic.redContainer
                        : (isPos
                            ? semantic.greenContainer
                            : colors.primaryContainer),
                    foregroundColor: netColor,
                  ),
                  const Gap(AppTokens.space12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          AppText.dashboardNetInterestLabel,
                          style: theme.textTheme.titleSmall,
                        ),
                        Text(
                          AppText.dashboardNetInterestCaption,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const Gap(AppTokens.space12),
              Text(
                formatCurrency(stats.netInterest),
                key: const Key('dashboard_net_interest_value'),
                style: theme.textTheme.headlineMedium?.copyWith(
                  color: isNeg
                      ? semantic.red
                      : (isPos ? semantic.green : null),
                  fontFeatures: AppTokens.tabularFigures,
                ),
              ),
              const Gap(AppTokens.space12),
              AppKpiGrid(
                items: [
                  AppKpiTileData(
                    label: AppText.dashboardEarnedBorrowersLabel,
                    value: formatCurrency(stats.totalInterestAccruedBorrowers),
                    valueColor: semantic.green,
                  ),
                  AppKpiTileData(
                    label: AppText.dashboardOwedLendersLabel,
                    value: formatCurrency(stats.totalInterestPayableLenders),
                    valueColor: semantic.lenderAccent,
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Positions the compact Dashboard FAB `kFloatingActionButtonMargin` above the
/// outer shell's frosted bottom nav dock (`extendBody: true`), using
/// `MediaQuery.padding.bottom` when `DashboardScreen` has no `bottomNavigationBar`
/// of its own.
class _DockedAboveOuterNavFabLocation extends StandardFabLocation
    with FabEndOffsetX {
  const _DockedAboveOuterNavFabLocation(this.outerBottomPadding);

  final double outerBottomPadding;

  @override
  double getOffsetY(
    ScaffoldPrelayoutGeometry scaffoldGeometry,
    double adjustment,
  ) {
    final safeBottom = math.max(
      outerBottomPadding,
      scaffoldGeometry.minViewPadding.bottom,
    );
    final fabHeight = scaffoldGeometry.floatingActionButtonSize.height;
    final baseMaxY = scaffoldGeometry.contentBottom -
        fabHeight -
        kFloatingActionButtonMargin;
    final aboveDockY = scaffoldGeometry.scaffoldSize.height -
        fabHeight -
        safeBottom -
        kFloatingActionButtonMargin;
    return math.min(baseMaxY, aboveDockY);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is _DockedAboveOuterNavFabLocation &&
          other.outerBottomPadding == outerBottomPadding;

  @override
  int get hashCode => outerBottomPadding.hashCode;
}
