import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/data/providers/repository_providers.dart';
import '../../../core/domain/dashboard_stats.dart';
import '../../../core/domain/date_only.dart';
import '../../../core/domain/party.dart';
import '../../../core/domain/risk.dart';
import '../../../core/engine/ledger_engine.dart';
import '../../../core/format/format.dart';
import '../../../core/navigation/app_route.dart';
import '../../../core/navigation/navigation_helpers.dart';
import '../../../core/ui/app_ui.dart';
import '../providers/dashboard_provider.dart';

/// Dashboard tab screen (v1-37 §10.1 tab 1, §Step 5).
class DashboardScreen extends ConsumerStatefulWidget {
  final bool focusAlerts;
  final Widget? backupBannerSlot;
  final VoidCallback? onOpenOverdue;

  const DashboardScreen({
    super.key,
    this.focusAlerts = false,
    this.backupBannerSlot,
    this.onOpenOverdue,
  });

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
    final liveRatesAsync = ref.watch(currentRatesProvider);
    final semantic = context.appColors;
    final isCompact = windowClassOf(context).isCompact;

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
              label: const Text('New Record'),
            )
          : null,
      body: SafeArea(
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
              liveRates: liveRatesAsync.asData?.value ?? data.debouncedRates,
              backupBannerSlot: widget.backupBannerSlot,
              onTapStaleRatesBanner: _scrollToRateCard,
              onTapOverdueBanner: widget.onOpenOverdue ??
                  () => context.go(AppRoute.reportsOverdue.path),
            ),
        },
      ),
    );
  }
}

class _DashboardBody extends StatelessWidget {
  final ScrollController scrollController;
  final GlobalKey rateCardKey;
  final GlobalKey alertsSectionKey;
  final DashboardViewData data;
  final List<ItemRate> liveRates;
  final Widget? backupBannerSlot;
  final VoidCallback onTapStaleRatesBanner;
  final VoidCallback onTapOverdueBanner;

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
            // Top optional backup reminder banner (Step 10)
            if (backupBannerSlot != null) ...[
              backupBannerSlot!,
              const Gap(AppTokens.space12),
            ],

            // Overdue banner (D59): below backup reminder banner and above stale-rate banner
            if (data.overdueBannerCount > 0) ...[
              _OverdueBanner(
                count: data.overdueBannerCount,
                onTap: onTapOverdueBanner,
              ),
              const Gap(AppTokens.space12),
            ],

            // Portfolio Summary KPIs at the top (Google Pay / Groww fintech hierarchy)
            _SummaryCardsGrid(stats: data.stats),
            const Gap(AppTokens.space16),

            // Stale-rate banner (R66-6): before the Risk Summary line
            if (data.oldestStaleRateDate != null) ...[
              _StaleRateBanner(
                oldestDate: data.oldestStaleRateDate!,
                onTap: onTapStaleRatesBanner,
              ),
              const Gap(AppTokens.space12),
            ],

            // Collection Alert Section (Risk Summary + at-risk unified cards)
            Container(
              key: alertsSectionKey,
              child: _CollectionAlertSection(data: data),
            ),
            const Gap(AppTokens.space16),

            // Live Item Market Rate Management
            _RateManagementCard(
              key: rateCardKey,
              rates: liveRates,
            ),
          ],
        ),
      ),
    );
  }
}

class _OverdueBanner extends StatelessWidget {
  final int count;
  final VoidCallback onTap;

  const _OverdueBanner({
    required this.count,
    required this.onTap,
  });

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
  final DateOnly oldestDate;
  final VoidCallback onTap;

  const _StaleRateBanner({
    required this.oldestDate,
    required this.onTap,
  });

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

class _RateManagementCard extends ConsumerStatefulWidget {
  final List<ItemRate> rates;

  const _RateManagementCard({
    super.key,
    required this.rates,
  });

  @override
  ConsumerState<_RateManagementCard> createState() =>
      _RateManagementCardState();
}

class _RateManagementCardState extends ConsumerState<_RateManagementCard> {
  final TextEditingController _newNameController = TextEditingController();
  Money? _newRate;
  String? _addCategoryError;

  @override
  void dispose() {
    _newNameController.dispose();
    super.dispose();
  }

  Future<void> _handleAddCategory() async {
    final notifier = ref.read(dashboardNotifierProvider.notifier);
    final error = await notifier.addCategory(
      name: _newNameController.text,
      rate: _newRate,
      existingRates: widget.rates,
    );
    if (!mounted) return;
    if (error != null) {
      setState(() {
        _addCategoryError = error;
      });
    } else {
      setState(() {
        _addCategoryError = null;
        _newNameController.clear();
        _newRate = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final semantic = context.appColors;
    final sortedRates = List<ItemRate>.from(widget.rates)
      ..sort((a, b) =>
          a.itemCategory.toLowerCase().compareTo(b.itemCategory.toLowerCase()));

    return AppCard(
      padding: const EdgeInsets.all(AppTokens.space16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              AppIconBadge(
                icon: AppIcons.category,
                backgroundColor: semantic.amberContainer,
                foregroundColor: semantic.amber,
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
                      'Live market rates per gram',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const Gap(AppTokens.space12),
          for (final rate in sortedRates) ...[
            _RateCategoryRow(
              key: ValueKey('dash_rate_${rate.itemCategory}'),
              rate: rate,
            ),
            const Gap(AppTokens.space8),
          ],
          Divider(height: 1, thickness: 1, color: colors.outlineVariant),
          const Gap(AppTokens.space12),
          Container(
            padding: const EdgeInsets.all(AppTokens.space12),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(AppTokens.radius12),
              border: Border.all(
                color: colors.outlineVariant.withValues(alpha: 0.6),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Add category',
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Gap(AppTokens.space8),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final narrow = constraints.maxWidth < 460;
                    final nameField = AppFormField(
                      label: 'Category name',
                      child: AppInput(
                        key: const Key('dash_add_category_name'),
                        controller: _newNameController,
                        placeholder: const Text('e.g., Gold 22K'),
                      ),
                    );
                    final rateField = MoneyInputField(
                      key: const Key('dash_add_category_rate'),
                      value: _newRate,
                      label: 'Rate (₹/g)',
                      onChanged: (val) {
                        setState(() {
                          _newRate = val;
                          _addCategoryError = null;
                        });
                      },
                    );
                    final addButton = AppButton(
                      key: const Key('dash_add_category_btn'),
                      onPressed: _handleAddCategory,
                      leading: const Icon(AppIcons.add, size: 16),
                      child: const Text('Add'),
                    );

                    if (narrow) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          nameField,
                          const Gap(AppTokens.space8),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Expanded(child: rateField),
                              const Gap(AppTokens.space8),
                              addButton,
                            ],
                          ),
                        ],
                      );
                    }

                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(flex: 3, child: nameField),
                        const Gap(AppTokens.space8),
                        Expanded(flex: 2, child: rateField),
                        const Gap(AppTokens.space8),
                        addButton,
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
          if (_addCategoryError != null) ...[
            const Gap(AppTokens.space8),
            Text(
              _addCategoryError!,
              key: const Key('dash_add_category_error'),
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.error,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _RateCategoryRow extends ConsumerStatefulWidget {
  final ItemRate rate;

  const _RateCategoryRow({
    super.key,
    required this.rate,
  });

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
    setState(() {
      _errorText = err;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final narrow = constraints.maxWidth < 460;
        final labelBlock = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.rate.itemCategory,
              style: theme.textTheme.titleSmall,
            ),
            Text(
              formatDate(widget.rate.effectiveDate),
              style: theme.textTheme.bodySmall,
            ),
          ],
        );

        final input = MoneyInputField(
          key: Key('dash_rate_input_${widget.rate.itemCategory}'),
          value: _editedRate,
          label: '₹/g',
          errorText: _errorText,
          onChanged: (v) {
            setState(() {
              _editedRate = v;
              _errorText = null;
            });
          },
        );

        final button = AppButton.outline(
          key: Key('dash_rate_update_${widget.rate.itemCategory}'),
          onPressed: _onUpdatePressed,
          child: const Text('Update'),
        );

        if (narrow) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              labelBlock,
              const Gap(AppTokens.space4),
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
    );
  }
}

class _CollectionAlertSection extends StatelessWidget {
  final DashboardViewData data;

  const _CollectionAlertSection({required this.data});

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
  final RecordRisk risk;
  final Borrower? borrower;
  final VoidCallback onTap;

  const _AlertRecordCard({
    super.key,
    required this.risk,
    required this.borrower,
    required this.onTap,
  });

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
  final DashboardStats stats;

  const _SummaryCardsGrid({required this.stats});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final semantic = context.appColors;
    final isNeg = stats.netInterest.isNegative;
    final isPos = stats.netInterest > Money.zero;
    final netColor = isNeg
        ? semantic.red
        : (isPos ? semantic.green : colors.onSurface);

    return ResponsiveCardGrid(
      children: [
        // Borrowers card (money lent)
        AppCard(
          key: const Key('dashboard_borrowers_card'),
          padding: const EdgeInsets.all(AppTokens.space16),
          onTap: () => context.go(AppRoute.borrowers.path),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const AppIconBadge(icon: AppIcons.borrowers),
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
                          AppText.dashboardBorrowersSubtitle,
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
                          color: colors.primary,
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
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(AppTokens.space12),
                decoration: BoxDecoration(
                  color: colors.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(AppTokens.radius12),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: AppMetricCell(
                        label: 'Principal lent',
                        value: formatCurrency(stats.totalPrincipalLent),
                      ),
                    ),
                    const Gap(AppTokens.space12),
                    Expanded(
                      child: AppMetricCell(
                        label: 'Interest accrued',
                        value: formatCurrency(
                          stats.totalInterestAccruedBorrowers,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        // Lenders card (money borrowed)
        AppCard(
          key: const Key('dashboard_lenders_card'),
          padding: const EdgeInsets.all(AppTokens.space16),
          onTap: () => context.go(AppRoute.borrowersLendersSegment.path),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  AppIconBadge(
                    icon: AppIcons.lenders,
                    backgroundColor: semantic.amberContainer,
                    foregroundColor: semantic.amber,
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
                          AppText.dashboardLendersSubtitle,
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
                          color: semantic.amber,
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
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(AppTokens.space12),
                decoration: BoxDecoration(
                  color: colors.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(AppTokens.radius12),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: AppMetricCell(
                        label: 'Principal borrowed',
                        value: formatCurrency(stats.totalPrincipalBorrowed),
                      ),
                    ),
                    const Gap(AppTokens.space12),
                    Expanded(
                      child: AppMetricCell(
                        label: 'Interest payable',
                        value: formatCurrency(
                          stats.totalInterestPayableLenders,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        // Net interest (accrued) card
        AppCard(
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
                          'Accrued spread (Lent minus Borrowed)',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const Gap(AppTokens.space16),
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
            ],
          ),
        ),
      ],
    );
  }
}
