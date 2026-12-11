import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/domain/dashboard_stats.dart';
import '../../../core/domain/date_only.dart';
import '../../../core/domain/money.dart';
import '../../../core/domain/party.dart';
import '../../../core/domain/risk.dart';
import '../../../core/format/format.dart';
import '../../../core/navigation/app_route.dart';
import '../../../core/navigation/navigation_helpers.dart';
import '../../../core/ui/app_ui.dart';
import '../providers/dashboard_provider.dart';

/// Dashboard tab screen (v1-37 §10.1 tab 1, Step 5, D50, D59, D68).
class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({
    super.key,
    this.focusAlerts = false,
    this.backupBannerSlot,
    this.onOpenOverdue,
  });

  final bool focusAlerts;
  final Widget? backupBannerSlot;
  final VoidCallback? onOpenOverdue;

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  final ScrollController _scrollController = ScrollController();
  final GlobalKey _rateCardKey = GlobalKey();
  final GlobalKey _alertsSectionKey = GlobalKey();
  bool _scrolledToAlerts = false;

  @override
  void initState() {
    super.initState();
    if (widget.focusAlerts) {
      _scheduleScrollToAlerts();
    }
  }

  @override
  void didUpdateWidget(covariant DashboardScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.focusAlerts && !oldWidget.focusAlerts) {
      _scrolledToAlerts = false;
      _scheduleScrollToAlerts();
    }
  }

  void _scheduleScrollToAlerts() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _scrolledToAlerts) return;
      final ctx = _alertsSectionKey.currentContext;
      if (ctx != null) {
        _scrolledToAlerts = true;
        Scrollable.ensureVisible(
          ctx,
          duration: AppTokens.durationMedium,
          curve: Curves.easeOut,
        );
      }
    });
  }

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

  @override
  Widget build(BuildContext context) {
    final uiState = ref.watch(dashboardNotifierProvider);
    final liveRates = ref.watch(dashboardLiveRatesProvider);
    final semantic = context.appColors;
    final isCompact = windowClassOf(context).isCompact;

    if (widget.focusAlerts &&
        !_scrolledToAlerts &&
        uiState is UiSuccess<DashboardViewData>) {
      _scheduleScrollToAlerts();
    }

    return Scaffold(
      appBar: AppBar(
        title: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppBrandLogo(
              key: Key('dashboard_brand_logo'),
              size: 30,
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
                      leading: const Icon(AppIcons.add, size: 16),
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
              onPressed: () => showNewRecordTypeMenuAndSheet(context),
              icon: const Icon(AppIcons.add),
              label: const Text(AppText.actionNewRecord),
            )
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
                alertsSectionKey: _alertsSectionKey,
                data: data,
                liveRates: liveRates ?? data.debouncedRates,
                backupBannerSlot: widget.backupBannerSlot,
                onTapStaleRatesBanner: _scrollToRateCard,
                onTapOverdueBanner: widget.onOpenOverdue ??
                    () => context.go(AppRoute.reportsOverdue.path),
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
    required this.alertsSectionKey,
    required this.data,
    required this.liveRates,
    required this.backupBannerSlot,
    required this.onTapStaleRatesBanner,
    required this.onTapOverdueBanner,
  });

  final ScrollController scrollController;
  final GlobalKey rateCardKey;
  final GlobalKey alertsSectionKey;
  final DashboardViewData data;
  final List<ItemRate> liveRates;
  final Widget? backupBannerSlot;
  final VoidCallback onTapStaleRatesBanner;
  final VoidCallback onTapOverdueBanner;

  @override
  Widget build(BuildContext context) {
    final isCompact = windowClassOf(context).isCompact;
    final bottomPadding =
        MediaQuery.paddingOf(context).bottom + (isCompact ? 88.0 : 32.0);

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
            // 1. Backup reminder banner (Step 10)
            if (backupBannerSlot != null) ...[
              backupBannerSlot!,
              const Gap(AppTokens.space12),
            ],

            // 2. Overdue banner (D59): directly below backup banner, above Rate Management Card
            if (data.overdueBannerCount > 0) ...[
              _OverdueBanner(
                count: data.overdueBannerCount,
                onTap: onTapOverdueBanner,
              ),
              const Gap(AppTokens.space12),
            ],

            // 3. (0) Rate Management Card (with D50 Add category row)
            _RateManagementCard(
              key: rateCardKey,
              rates: liveRates,
            ),
            const Gap(AppTokens.space12),

            // 4. Stale-rate banner: directly after Rate Management Card, before Risk Summary
            if (data.oldestStaleRateDate != null) ...[
              _StaleRateBanner(
                oldestDate: data.oldestStaleRateDate!,
                onTap: onTapStaleRatesBanner,
              ),
              const Gap(AppTokens.space12),
            ],

            // 5. (1) Collection Alert Section: between Rate Management Card and Summary Cards
            Container(
              key: alertsSectionKey,
              child: _CollectionAlertSection(data: data),
            ),
            const Gap(AppTokens.space16),

            // 6. (2) Borrowers, (3) Lenders, (4) Net Interest (accrued) cards
            _SummaryCardsGrid(stats: data.stats),
          ],
        ),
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
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: theme.colorScheme.onSurface,
                  ),
                ),
              ),
              const Icon(AppIcons.arrowForward, size: 18),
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
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurface,
                    fontWeight: FontWeight.w500,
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
    required this.rates,
  });

  final List<ItemRate> rates;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final sortedRates = List<ItemRate>.from(rates)
      ..sort(
        (a, b) => a.itemCategory
            .toLowerCase()
            .compareTo(b.itemCategory.toLowerCase()),
      );

    return AppGlassCard(
      padding: const EdgeInsets.all(AppTokens.space16),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isTightHeader = constraints.maxWidth < 340 ||
              MediaQuery.textScalerOf(context).scale(14) > 20;
          final manageButton = AppButton.ghost(
            key: const Key('dash_manage_rates_btn'),
            size: AppButtonSize.sm,
            onPressed: () => openPush(context, AppRoute.settingsItemRates),
            trailing: const Icon(AppIcons.arrowForward, size: 16),
            child: const Text('Manage'),
          );

          return Column(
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
                          'Update live market rates per gram',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  if (!isTightHeader) manageButton,
                ],
              ),
              if (isTightHeader) ...[
                const Gap(AppTokens.space6),
                Align(
                  alignment: Alignment.centerRight,
                  child: manageButton,
                ),
              ],
              const Gap(AppTokens.space12),
              if (sortedRates.isEmpty) ...[
                Text(
                  AppText.emptyItemCategories,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
                const Gap(AppTokens.space8),
              ] else
                for (var i = 0; i < sortedRates.length; i++) ...[
                  if (i > 0) const Gap(AppTokens.space8),
                  _RateCategoryRow(
                    key: ValueKey('dash_rate_${sortedRates[i].itemCategory}'),
                    rate: sortedRates[i],
                  ),
                ],
              const Gap(AppTokens.space12),
              _AddCategoryRow(existingRates: sortedRates),
            ],
          );
        },
      ),
    );
  }
}

class _RateCategoryRow extends ConsumerStatefulWidget {
  const _RateCategoryRow({
    super.key,
    required this.rate,
  });

  final ItemRate rate;

  @override
  ConsumerState<_RateCategoryRow> createState() => _RateCategoryRowState();
}

class _RateCategoryRowState extends ConsumerState<_RateCategoryRow> {
  Money? _editedRate;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _editedRate = widget.rate.ratePerUnit;
  }

  @override
  void didUpdateWidget(covariant _RateCategoryRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.rate.ratePerUnit != widget.rate.ratePerUnit ||
        oldWidget.rate.effectiveDate != widget.rate.effectiveDate) {
      _editedRate = widget.rate.ratePerUnit;
    }
  }

  Future<void> _onUpdatePressed() async {
    final notifier = ref.read(dashboardNotifierProvider.notifier);
    final err = await notifier.updateCategoryRate(
      category: widget.rate.itemCategory,
      rate: _editedRate,
    );
    if (!mounted) return;
    setState(() => _errorText = err);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.all(AppTokens.space12),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppTokens.radius12),
        border: Border.all(
          color: colors.outlineVariant.withValues(alpha: 0.75),
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final narrow = constraints.maxWidth < 460;
          final labelBlock = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.rate.itemCategory,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                'Effective: ${formatDate(widget.rate.effectiveDate)}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
          );

          final input = MoneyInputField(
            key: Key('dash_rate_input_${widget.rate.itemCategory}'),
            value: _editedRate,
            label: 'Rate (₹/g)',
            errorText: _errorText,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _onUpdatePressed(),
            onChanged: (v) {
              setState(() {
                _editedRate = v;
                _errorText = null;
              });
            },
          );

          final button = AppButton.tonal(
            key: Key('dash_rate_update_${widget.rate.itemCategory}'),
            onPressed: _onUpdatePressed,
            child: const Text('Update'),
          );

          if (narrow) {
            return Column(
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
            );
          }

          return Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(flex: 2, child: labelBlock),
              const Gap(AppTokens.space12),
              Expanded(flex: 2, child: input),
              const Gap(AppTokens.space8),
              button,
            ],
          );
        },
      ),
    );
  }
}

/// D50 / D68 Add category row at the bottom of the Dashboard Rate Management Card.
class _AddCategoryRow extends ConsumerStatefulWidget {
  const _AddCategoryRow({required this.existingRates});

  final List<ItemRate> existingRates;

  @override
  ConsumerState<_AddCategoryRow> createState() => _AddCategoryRowState();
}

class _AddCategoryRowState extends ConsumerState<_AddCategoryRow> {
  final TextEditingController _nameController = TextEditingController();
  Money? _rate;
  String? _errorText;
  bool _saving = false;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _onAddPressed() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final err = await ref.read(dashboardNotifierProvider.notifier).addCategory(
            name: _nameController.text,
            rate: _rate,
            existingRates: widget.existingRates,
          );
      if (!mounted) return;
      if (err == null) {
        _nameController.clear();
        setState(() {
          _rate = null;
          _errorText = null;
        });
      } else {
        setState(() => _errorText = err);
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final semantic = context.appColors;

    return Container(
      padding: const EdgeInsets.all(AppTokens.space12),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppTokens.radius12),
        border: Border.all(
          color: colors.outlineVariant.withValues(alpha: 0.75),
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final narrow = constraints.maxWidth < 460;
          final nameField = AppFormField(
            label: 'Add category',
            child: AppInput(
              key: const Key('dash_add_category_name'),
              controller: _nameController,
              enabled: !_saving,
              placeholder: const Text('Category name'),
              textInputAction: TextInputAction.next,
              onChanged: (_) {
                if (_errorText != null) setState(() => _errorText = null);
              },
            ),
          );
          final rateField = MoneyInputField(
            key: const Key('dash_add_category_rate'),
            value: _rate,
            label: 'Rate (₹/g)',
            enabled: !_saving,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _onAddPressed(),
            onChanged: (v) {
              setState(() {
                _rate = v;
                _errorText = null;
              });
            },
          );
          final addBtn = AppIconButton.tonal(
            key: const Key('dash_add_category_btn'),
            enabled: !_saving,
            tooltip: 'Add category',
            icon: const Icon(AppIcons.add, size: AppTokens.iconSizeSmall),
            onPressed: _onAddPressed,
          );

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (narrow) ...[
                nameField,
                const Gap(AppTokens.space8),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(child: rateField),
                    const Gap(AppTokens.space8),
                    addBtn,
                  ],
                ),
              ] else
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(flex: 2, child: nameField),
                    const Gap(AppTokens.space8),
                    Expanded(flex: 2, child: rateField),
                    const Gap(AppTokens.space8),
                    addBtn,
                  ],
                ),
              if (_errorText != null) ...[
                const Gap(AppTokens.space8),
                Text(
                  _errorText!,
                  key: const Key('dash_add_category_error'),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: semantic.red,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _CollectionAlertSection extends StatelessWidget {
  const _CollectionAlertSection({required this.data});

  final DashboardViewData data;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = context.appColors;
    final safe = data.atRiskCount == 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const AppSectionHeader(
          title: AppText.dashboardCollectionsTitle,
        ),
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppTokens.space16,
            vertical: AppTokens.space12,
          ),
          decoration: BoxDecoration(
            color: safe ? semantic.greenContainer : semantic.redContainer,
            borderRadius: BorderRadius.circular(AppTokens.radius12),
          ),
          child: Row(
            children: [
              Icon(
                safe ? AppIcons.check : AppIcons.warning,
                size: AppTokens.iconSizeSmall,
                color: safe ? semantic.green : semantic.red,
              ),
              const Gap(AppTokens.space8),
              Expanded(
                child: Text(
                  safe
                      ? AppText.allRecordsSafeToday
                      : AppText.formatRiskSummary(
                          data.atRiskCount,
                          data.totalAtRiskExposure,
                        ),
                  key: const Key('dashboard_risk_summary'),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: safe ? semantic.green : semantic.red,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (data.atRiskCards.isNotEmpty) ...[
          const Gap(AppTokens.space12),
          for (final risk in data.atRiskCards) ...[
            _AlertRecordCard(
              key: ValueKey('alert_card_${risk.record.id}'),
              risk: risk,
              borrower: data.borrowersById[risk.record.borrowerId],
              onTap: () =>
                  openPush(context, AppRoute.recordDetail(risk.record.id)),
            ),
            const Gap(AppTokens.space12),
          ],
        ],
      ],
    );
  }
}

class _AlertRecordCard extends StatelessWidget {
  const _AlertRecordCard({
    super.key,
    required this.risk,
    required this.borrower,
    required this.onTap,
  });

  final RecordRisk risk;
  final Borrower? borrower;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = context.appColors;
    final name = borrower?.name ?? AppText.emptyValueDash;
    final custId = borrower?.displayId ?? AppText.emptyValueDash;

    return AppCard(
      backgroundColor: semantic.redContainer,
      borderColor: semantic.red.withValues(alpha: 0.35),
      padding: EdgeInsets.zero,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(AppTokens.space16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Wrap(
                    spacing: AppTokens.space8,
                    runSpacing: AppTokens.space4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        name,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      AppBadge.outline(
                        child: Text('$custId · ${risk.record.transactionId}'),
                      ),
                    ],
                  ),
                ),
                const Icon(AppIcons.arrowForward, size: 18),
              ],
            ),
            const Gap(AppTokens.space12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppTokens.space12),
              decoration: BoxDecoration(
                color: theme.colorScheme.surface.withValues(alpha: 0.78),
                borderRadius: BorderRadius.circular(AppTokens.radius12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (!risk.hasCollateral) ...[
                    const AppBadge.secondary(
                      child: Text(AppText.noCollateralChip),
                    ),
                  ] else ...[
                    if (risk.currentCollateralValue == null &&
                        risk.missingRateCategories.isNotEmpty) ...[
                      Wrap(
                        spacing: AppTokens.space8,
                        runSpacing: AppTokens.space6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          for (final cat in risk.missingRateCategories)
                            AppBadge(
                              backgroundColor: semantic.amberContainer,
                              foregroundColor: semantic.amber,
                              child: Text(AppText.formatRateMissingChip(cat)),
                            ),
                          Text(
                            'Due today: ${formatCurrency(risk.totalDue)}',
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ] else ...[
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            risk.collateralDrop
                                ? AppIcons.warning
                                : AppIcons.check,
                            color: risk.collateralDrop
                                ? semantic.red
                                : semantic.green,
                            size: AppTokens.iconSizeSmall,
                          ),
                          const Gap(AppTokens.space8),
                          Expanded(
                            child: Text(
                              'Collateral today ${formatCurrency(risk.currentCollateralValue ?? Money.zero)} → Due today ${formatCurrency(risk.totalDue)}',
                              style: theme.textTheme.bodySmall?.copyWith(
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                    const Gap(AppTokens.space6),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          risk.overshoot ? AppIcons.warning : AppIcons.check,
                          color: risk.overshoot ? semantic.red : semantic.green,
                          size: AppTokens.iconSizeSmall,
                        ),
                        const Gap(AppTokens.space8),
                        Expanded(
                          child: Text(
                            'Due in 2 months ${formatCurrency(risk.projectedOutstanding)} → Item value at lending ${formatCurrency(risk.itemValueAtLending)}',
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const Gap(AppTokens.space12),
            Row(
              children: [
                Icon(
                  AppIcons.warning,
                  color: semantic.red,
                  size: 16,
                ),
                const Gap(AppTokens.space6),
                Expanded(
                  child: Text(
                    AppText.contactBorrowerNow,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: semantic.red,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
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
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          '${AppText.dashboardBorrowersSubtitle} · To collect',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(AppIcons.arrowForward, size: 18),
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
                        'Total due',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                      Text(
                        formatCurrency(stats.totalDueBorrowers),
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: semantic.borrowerAccent,
                          fontFeatures: AppTokens.tabularFigures,
                        ),
                      ),
                    ],
                  ),
                  AppBadge.secondary(
                    child: Text('Active records: ${stats.activeBorrowerCount}'),
                  ),
                ],
              ),
              const Gap(AppTokens.space12),
              AppKpiGrid(
                items: [
                  AppKpiTileData(
                    label: 'Principal lent',
                    value: formatCurrency(stats.totalPrincipalLent),
                  ),
                  AppKpiTileData(
                    label: 'Interest accrued',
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
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          '${AppText.dashboardLendersSubtitle} · To pay',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(AppIcons.arrowForward, size: 18),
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
                        'Total due to lenders',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                      Text(
                        formatCurrency(stats.totalDueLenders),
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: semantic.lenderAccent,
                          fontFeatures: AppTokens.tabularFigures,
                        ),
                      ),
                    ],
                  ),
                  AppBadge.secondary(
                    child: Text('Active records: ${stats.activeLenderCount}'),
                  ),
                ],
              ),
              const Gap(AppTokens.space12),
              AppKpiGrid(
                items: [
                  AppKpiTileData(
                    label: 'Principal borrowed',
                    value: formatCurrency(stats.totalPrincipalBorrowed),
                  ),
                  AppKpiTileData(
                    label: 'Interest payable',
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
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          'Earned on lending minus owed on borrowing',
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
                  fontWeight: FontWeight.w700,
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
                    label: 'Earned (Borrowers)',
                    value: formatCurrency(stats.totalInterestAccruedBorrowers),
                    valueColor: semantic.green,
                  ),
                  AppKpiTileData(
                    label: 'Owed (Lenders)',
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
