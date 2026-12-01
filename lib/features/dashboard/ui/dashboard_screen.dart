import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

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
    final theme = ShadTheme.of(context);
    final isCompact = windowClassOf(context).isCompact;

    return Scaffold(
      appBar: AppBar(
        title: const Text(AppText.tabDashboard),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: AppTokens.space12),
            child: ShadTooltip(
              builder: (_) => const Text(AppText.actionNewRecord),
              child: ShadButton(
                key: const Key('new_record_fab'),
                size: ShadButtonSize.sm,
                leading: const Icon(AppIcons.add, size: 16),
                onPressed: () => showNewRecordTypeMenuAndSheet(context),
                child: Text(isCompact ? 'New' : AppText.actionNewRecord),
              ),
            ),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(
            height: 1,
            thickness: 1,
            color: theme.colorScheme.border,
          ),
        ),
      ),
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
                    const Icon(
                      AppIcons.errorOutline,
                      color: AppTokens.semanticRed,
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
    final bottomPadding = MediaQuery.paddingOf(context).bottom + 32.0;

    return SingleChildScrollView(
      controller: scrollController,
      padding: EdgeInsets.fromLTRB(
        AppTokens.space16,
        AppTokens.space16,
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

            // (0) Rate Management Card
            _RateManagementCard(
              key: rateCardKey,
              rates: liveRates,
            ),
            const Gap(AppTokens.space16),

            // Stale-rate banner (R66-6): before the Risk Summary line
            if (data.oldestStaleRateDate != null) ...[
              _StaleRateBanner(
                oldestDate: data.oldestStaleRateDate!,
                onTap: onTapStaleRatesBanner,
              ),
              const Gap(AppTokens.space12),
            ],

            // (1) Collection Alert Section (Risk Summary + at-risk unified cards)
            Container(
              key: alertsSectionKey,
              child: _CollectionAlertSection(data: data),
            ),
            const Gap(AppTokens.space16),

            // (2) Borrowers, (3) Lenders, (4) Net interest cards in ResponsiveCardGrid
            _SummaryCardsGrid(stats: data.stats),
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
    final theme = ShadTheme.of(context);
    return Material(
      color: AppTokens.semanticYellowContainer,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTokens.radius12),
        side: const BorderSide(color: AppTokens.semanticYellow),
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
              const Icon(
                AppIcons.warning,
                color: AppTokens.semanticYellow,
                size: AppTokens.iconSizeSmall,
              ),
              const Gap(AppTokens.space12),
              Expanded(
                child: Text(
                  AppText.formatOverdueBanner(count),
                  style: theme.textTheme.small.copyWith(
                    fontWeight: FontWeight.w600,
                    color: theme.colorScheme.foreground,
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
    final theme = ShadTheme.of(context);
    return Material(
      color: AppTokens.semanticYellowContainer,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTokens.radius12),
        side: const BorderSide(color: AppTokens.semanticYellow),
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
              const Icon(
                AppIcons.warning,
                color: AppTokens.semanticYellow,
                size: AppTokens.iconSizeSmall,
              ),
              const Gap(AppTokens.space12),
              Expanded(
                child: Text(
                  AppText.formatStaleRatesBanner(oldestDate),
                  style: theme.textTheme.small.copyWith(
                    color: theme.colorScheme.foreground,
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
    final theme = ShadTheme.of(context);
    final sortedRates = List<ItemRate>.from(widget.rates)
      ..sort((a, b) =>
          a.itemCategory.toLowerCase().compareTo(b.itemCategory.toLowerCase()));

    return ShadCard(
      backgroundColor: theme.colorScheme.card,
      padding: const EdgeInsets.all(AppTokens.space16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const AppIconBadge(
                icon: AppIcons.category,
                backgroundColor: AppTokens.accentGoldLight,
                foregroundColor: AppTokens.accentGold,
              ),
              const Gap(AppTokens.space12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppText.dashboardRateManagementTitle,
                      style: theme.textTheme.p.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      'Live market rates per gram',
                      style: theme.textTheme.muted,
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
          Divider(height: 1, thickness: 1, color: theme.colorScheme.border),
          const Gap(AppTokens.space12),
          Text(
            'Add category',
            style: theme.textTheme.small.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const Gap(AppTokens.space8),
          LayoutBuilder(
            builder: (context, constraints) {
              final narrow = constraints.maxWidth < 460;
              final nameField = AppFormField(
                label: 'Category name',
                child: ShadInput(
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
              final addButton = ShadButton(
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
          if (_addCategoryError != null) ...[
            const Gap(AppTokens.space8),
            Text(
              _addCategoryError!,
              key: const Key('dash_add_category_error'),
              style: theme.textTheme.small.copyWith(
                color: AppTokens.semanticRed,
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
    final theme = ShadTheme.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final narrow = constraints.maxWidth < 460;
        final labelBlock = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.rate.itemCategory,
              style: theme.textTheme.small.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            Text(
              formatDate(widget.rate.effectiveDate),
              style: theme.textTheme.muted,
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

        final button = ShadButton.outline(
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
    final theme = ShadTheme.of(context);
    final safe = data.atRiskCount == 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const AppSectionHeader(
          title: AppText.dashboardCollectionsTitle,
        ),
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppTokens.space12,
            vertical: AppTokens.space12,
          ),
          decoration: BoxDecoration(
            color: safe
                ? AppTokens.semanticGreenContainer
                : AppTokens.semanticRedContainer,
            borderRadius: BorderRadius.circular(AppTokens.radius12),
            border: Border.all(
              color: (safe ? AppTokens.semanticGreen : AppTokens.semanticRed)
                  .withValues(alpha: 0.25),
            ),
          ),
          child: Row(
            children: [
              Icon(
                safe ? AppIcons.check : AppIcons.warning,
                size: AppTokens.iconSizeSmall,
                color: safe ? AppTokens.semanticGreen : AppTokens.semanticRed,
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
                  style: theme.textTheme.p.copyWith(
                    fontWeight: FontWeight.w600,
                    color:
                        safe ? AppTokens.semanticGreen : AppTokens.semanticRed,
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
    final theme = ShadTheme.of(context);
    final name = borrower?.name ?? AppText.emptyValueDash;
    final custId = borrower?.displayId ?? AppText.emptyValueDash;

    return ShadCard(
      backgroundColor: AppTokens.semanticRedContainer,
      border: ShadBorder.all(
        color: AppTokens.semanticRed.withValues(alpha: 0.4),
        width: 1,
      ),
      padding: EdgeInsets.zero,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(AppTokens.radius12),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppTokens.radius12),
          child: Padding(
            padding: const EdgeInsets.all(AppTokens.space16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header: Borrower name, CUST ID, transactionId
                Wrap(
                  spacing: AppTokens.space8,
                  runSpacing: AppTokens.space4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      name,
                      style: theme.textTheme.p.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(custId, style: theme.textTheme.small),
                    Text(risk.record.transactionId, style: theme.textTheme.small),
                  ],
                ),
                const Gap(AppTokens.space8),

                if (!risk.hasCollateral) ...[
                  const ShadBadge.secondary(
                    child: Text(AppText.noCollateralChip),
                  ),
                ] else ...[
                  // Collateral today -> Due today (or yellow missing rate chip(s))
                  if (risk.currentCollateralValue == null &&
                      risk.missingRateCategories.isNotEmpty) ...[
                    Wrap(
                      spacing: AppTokens.space8,
                      runSpacing: AppTokens.space4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        for (final cat in risk.missingRateCategories)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppTokens.space8,
                              vertical: AppTokens.space4,
                            ),
                            decoration: BoxDecoration(
                              color: AppTokens.semanticYellowContainer,
                              borderRadius:
                                  BorderRadius.circular(AppTokens.radius8),
                              border:
                                  Border.all(color: AppTokens.semanticYellow),
                            ),
                            child: Text(
                              AppText.formatRateMissingChip(cat),
                              style: theme.textTheme.muted.copyWith(
                                fontWeight: FontWeight.w600,
                                color: theme.colorScheme.foreground,
                              ),
                            ),
                          ),
                        Text(
                          'Due today: ${formatCurrency(risk.totalDue)}',
                          style: theme.textTheme.small,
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
                              ? AppTokens.semanticRed
                              : AppTokens.semanticGreen,
                          size: AppTokens.iconSizeSmall,
                        ),
                        const Gap(AppTokens.space8),
                        Expanded(
                          child: Text(
                            'Collateral today ${formatCurrency(risk.currentCollateralValue ?? Money.zero)} → Due today ${formatCurrency(risk.totalDue)}',
                          ),
                        ),
                      ],
                    ),
                  ],
                  const Gap(AppTokens.space4),

                  // Due in 2 months -> Item value at lending
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        risk.overshoot ? AppIcons.warning : AppIcons.check,
                        color: risk.overshoot
                            ? AppTokens.semanticRed
                            : AppTokens.semanticGreen,
                        size: AppTokens.iconSizeSmall,
                      ),
                      const Gap(AppTokens.space8),
                      Expanded(
                        child: Text(
                          'Due in 2 months ${formatCurrency(risk.projectedOutstanding)} → Item value at lending ${formatCurrency(risk.itemValueAtLending)}',
                        ),
                      ),
                    ],
                  ),
                ],
                const Gap(AppTokens.space12),

                // R67-5: Bold red action line on every alert card
                Text(
                  AppText.contactBorrowerNow,
                  style: theme.textTheme.small.copyWith(
                    color: AppTokens.semanticRed,
                    fontWeight: FontWeight.bold,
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

class _SummaryCardsGrid extends StatelessWidget {
  final DashboardStats stats;

  const _SummaryCardsGrid({required this.stats});

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    final isNeg = stats.netInterest.isNegative;
    final isPos = stats.netInterest > Money.zero;
    final netColor = isNeg
        ? AppTokens.semanticRed
        : (isPos ? AppTokens.semanticGreen : null);

    return ResponsiveCardGrid(
      children: [
        // (2) Borrowers card (money lent)
        AppCard(
          key: const Key('dashboard_borrowers_card'),
          backgroundColor: theme.colorScheme.card,
          padding: EdgeInsets.zero,
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(AppTokens.radius12),
            child: InkWell(
              onTap: () => context.go(AppRoute.borrowers.path),
              borderRadius: BorderRadius.circular(AppTokens.radius12),
              child: Padding(
                padding: const EdgeInsets.all(AppTokens.space16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const AppIconBadge(icon: AppIcons.borrowers),
                        const Gap(AppTokens.space12),
                        Expanded(
                          child: Text(
                            '${AppText.dashboardBorrowersTitle} (${AppText.dashboardBorrowersSubtitle})',
                            style: theme.textTheme.p.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const Icon(AppIcons.arrowForward, size: 18),
                      ],
                    ),
                    const Gap(AppTokens.space12),
                    Divider(
                      height: 1,
                      thickness: 1,
                      color: theme.colorScheme.border,
                    ),
                    const Gap(AppTokens.space12),
                    Text('Active records: ${stats.activeBorrowerCount}'),
                    const Gap(AppTokens.space4),
                    Text(
                      'Principal lent: ${formatCurrency(stats.totalPrincipalLent)}',
                    ),
                    Text(
                      'Interest accrued: ${formatCurrency(stats.totalInterestAccruedBorrowers)}',
                    ),
                    const Gap(AppTokens.space12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppTokens.space12,
                        vertical: AppTokens.space8,
                      ),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.accent,
                        borderRadius: BorderRadius.circular(AppTokens.radius8),
                      ),
                      child: Text(
                        'Total due: ${formatCurrency(stats.totalDueBorrowers)}',
                        style: theme.textTheme.small.copyWith(
                          fontWeight: FontWeight.w700,
                          color: theme.colorScheme.accentForeground,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),

        // (3) Lenders card (money borrowed)
        AppCard(
          key: const Key('dashboard_lenders_card'),
          backgroundColor: theme.colorScheme.card,
          padding: EdgeInsets.zero,
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(AppTokens.radius12),
            child: InkWell(
              onTap: () => context.go(AppRoute.borrowersLendersSegment.path),
              borderRadius: BorderRadius.circular(AppTokens.radius12),
              child: Padding(
                padding: const EdgeInsets.all(AppTokens.space16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const AppIconBadge(
                          icon: AppIcons.lenders,
                          backgroundColor: AppTokens.accentGoldLight,
                          foregroundColor: AppTokens.accentGold,
                        ),
                        const Gap(AppTokens.space12),
                        Expanded(
                          child: Text(
                            '${AppText.dashboardLendersTitle} (${AppText.dashboardLendersSubtitle})',
                            style: theme.textTheme.p.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const Icon(AppIcons.arrowForward, size: 18),
                      ],
                    ),
                    const Gap(AppTokens.space12),
                    Divider(
                      height: 1,
                      thickness: 1,
                      color: theme.colorScheme.border,
                    ),
                    const Gap(AppTokens.space12),
                    Text('Active records: ${stats.activeLenderCount}'),
                    const Gap(AppTokens.space4),
                    Text(
                      'Principal borrowed: ${formatCurrency(stats.totalPrincipalBorrowed)}',
                    ),
                    Text(
                      'Interest payable: ${formatCurrency(stats.totalInterestPayableLenders)}',
                    ),
                    const Gap(AppTokens.space12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppTokens.space12,
                        vertical: AppTokens.space8,
                      ),
                      decoration: BoxDecoration(
                        color: theme.brightness == Brightness.dark
                            ? theme.colorScheme.muted
                            : AppTokens.accentGoldLight,
                        borderRadius: BorderRadius.circular(AppTokens.radius8),
                      ),
                      child: Text(
                        'Total due to lenders: ${formatCurrency(stats.totalDueLenders)}',
                        style: theme.textTheme.small.copyWith(
                          fontWeight: FontWeight.w700,
                          color: theme.brightness == Brightness.dark
                              ? theme.colorScheme.foreground
                              : AppTokens.accentGold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),

        // (4) Net interest (accrued) card
        AppCard(
          key: const Key('dashboard_net_interest_card'),
          backgroundColor: theme.colorScheme.card,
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
                        ? AppTokens.semanticRedContainer
                        : (isPos
                            ? AppTokens.semanticGreenContainer
                            : AppTokens.primaryTint),
                    foregroundColor: netColor,
                  ),
                  const Gap(AppTokens.space12),
                  Expanded(
                    child: Text(
                      AppText.dashboardNetInterestLabel,
                      style: theme.textTheme.p.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const Gap(AppTokens.space16),
              Text(
                formatCurrency(stats.netInterest),
                key: const Key('dashboard_net_interest_value'),
                style: theme.textTheme.h3.copyWith(
                  fontWeight: FontWeight.bold,
                  color: netColor,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
