import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/clock/clock.dart';
import '../../../core/clock/today_provider.dart';
import '../../../core/data/providers/repository_providers.dart';
import '../../../core/domain/date_only.dart';
import '../../../core/domain/risk.dart';
import '../../../core/engine/ledger_engine.dart';
import '../../../core/format/format.dart';
import '../../../core/ui/app_ui.dart';

/// Item market rates screen under Settings (D35, R66-8, §Step 5).
///
/// - Displays one row per category showing current rate and effective date.
/// - Categories are never pre-seeded; adding the first rate creates a category.
/// - Rate must be > 0 ("Rate must be greater than zero").
/// - Adding a new category enforces blank & case-insensitive duplicate checks
///   ("Category name cannot be blank", "Category already exists").
class ItemRatesScreen extends ConsumerStatefulWidget {
  const ItemRatesScreen({super.key});

  @override
  ConsumerState<ItemRatesScreen> createState() => _ItemRatesScreenState();
}

class _ItemRatesScreenState extends ConsumerState<ItemRatesScreen> {
  final TextEditingController _nameController = TextEditingController();
  Money? _newRate;
  DateOnly? _newEffectiveDate;
  String? _addError;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _newEffectiveDate = ref.read(todayProvider);
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _addNewCategory(List<ItemRate> existingRates) async {
    final today = ref.read(todayProvider);
    final trimmedName = _nameController.text.trim();

    if (trimmedName.isEmpty) {
      setState(() => _addError = AppText.errorCategoryNameBlank);
      return;
    }

    final normalized = trimmedName.toLowerCase();
    final duplicate = existingRates.any(
      (r) => r.itemCategory.trim().toLowerCase() == normalized,
    );
    if (duplicate) {
      setState(() => _addError = AppText.errorCategoryAlreadyExists);
      return;
    }

    final rate = _newRate;
    if (rate == null || rate <= Money.zero) {
      setState(() => _addError = AppText.errorRateMustBePositive);
      return;
    }

    final effDate = _newEffectiveDate ?? today;
    if (effDate > today) {
      setState(() => _addError = AppText.errorFutureDate);
      return;
    }

    setState(() {
      _isSaving = true;
      _addError = null;
    });

    try {
      await ref.read(itemRateRepositoryProvider).upsertRate(
            ItemRate(
              id: '',
              itemCategory: trimmedName,
              ratePerUnit: rate,
              effectiveDate: effDate,
              updatedAt: Clock.nowUtcEpoch(),
            ),
          );
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _nameController.clear();
        _newRate = null;
        _newEffectiveDate = today;
        _addError = null;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSaving = false;
          _addError = e.toString();
        });
      }
    }
  }

  Future<void> _showUpdateRateDialog(ItemRate existing) async {
    final today = ref.read(todayProvider);
    Money? editedRate = existing.ratePerUnit;
    DateOnly? editedDate = today;
    String? dialogError;

    await showAdaptiveModal<void>(
      context: context,
      builder: (modalContext) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final theme = Theme.of(ctx);
            final colors = ctx.appColors;
            return SingleChildScrollView(
              padding: const EdgeInsets.all(AppTokens.space24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Update ${existing.itemCategory} Rate',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const Gap(AppTokens.space16),
                  MoneyInputField(
                    key: const Key('item_rates_dialog_rate'),
                    value: editedRate,
                    label: 'Rate (₹/g)',
                    onChanged: (v) {
                      setModalState(() {
                        editedRate = v;
                        dialogError = null;
                      });
                    },
                  ),
                  const Gap(AppTokens.space12),
                  DateInputField(
                    key: const Key('item_rates_dialog_date'),
                    value: editedDate,
                    label: 'Effective Date',
                    maxDate: today,
                    onChanged: (d) {
                      setModalState(() {
                        editedDate = d;
                        dialogError = null;
                      });
                    },
                  ),
                  if (dialogError != null) ...[
                    const Gap(AppTokens.space8),
                    Text(
                      dialogError!,
                      key: const Key('item_rates_dialog_error'),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.red,
                      ),
                    ),
                  ],
                  const Gap(AppTokens.space16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      AppButton.ghost(
                        onPressed: () => closeAppModal<void>(ctx),
                        child: const Text(AppText.actionCancel),
                      ),
                      const Gap(AppTokens.space8),
                      AppButton(
                        key: const Key('item_rates_dialog_save'),
                        onPressed: () async {
                          final r = editedRate;
                          if (r == null || r <= Money.zero) {
                            setModalState(() {
                              dialogError = AppText.errorRateMustBePositive;
                            });
                            return;
                          }
                          final d = editedDate;
                          if (d == null) {
                            setModalState(() {
                              dialogError = AppText.errorInvalidDate;
                            });
                            return;
                          }
                          if (d > today) {
                            setModalState(() {
                              dialogError = AppText.errorFutureDate;
                            });
                            return;
                          }
                          await ref.read(itemRateRepositoryProvider).upsertRate(
                                ItemRate(
                                  id: '',
                                  itemCategory: existing.itemCategory,
                                  ratePerUnit: r,
                                  effectiveDate: d,
                                  updatedAt: Clock.nowUtcEpoch(),
                                ),
                              );
                          if (ctx.mounted) {
                            await closeAppModal<void>(ctx);
                          }
                        },
                        child: const Text(AppText.actionSave),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final ratesAsync = ref.watch(currentRatesProvider);
    final today = ref.watch(todayProvider);
    final theme = Theme.of(context);
    final colors = context.appColors;

    return Scaffold(
      appBar: AppBar(
        leading: const AppBackButton(),
        title: const Text('Item Market Rates'),
      ),
      body: AppCanvasBackdrop(
        child: SafeArea(
          top: false,
          bottom: false,
          child: ContentFrame(
            child: ratesAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => Center(child: Text(err.toString())),
              data: (rates) {
                final sortedRates = List<ItemRate>.from(rates)
                  ..sort((a, b) => a.itemCategory
                      .toLowerCase()
                      .compareTo(b.itemCategory.toLowerCase()));

                return SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(
                    AppTokens.space16,
                    AppTokens.space12,
                    AppTokens.space16,
                    MediaQuery.paddingOf(context).bottom + AppTokens.space24,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      AppGlassCard(
                        padding: const EdgeInsets.all(AppTokens.space16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                AppIconBadge(
                                  icon: AppIcons.add,
                                  backgroundColor: colors.amberContainer,
                                  foregroundColor: colors.amber,
                                ),
                                const Gap(AppTokens.space12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Add Category / Rate',
                                        style: theme.textTheme.titleSmall
                                            ?.copyWith(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      Text(
                                        'Create a new collateral item category and starting per-gram rate',
                                        style: theme.textTheme.bodySmall,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const Gap(AppTokens.space12),
                          AppFormField(
                            label: 'Category name',
                            child: AppInput(
                              key: const Key('item_rates_add_name'),
                              controller: _nameController,
                              enabled: !_isSaving,
                              onChanged: (_) {
                                if (_addError != null) {
                                  setState(() => _addError = null);
                                }
                              },
                            ),
                          ),
                          const Gap(AppTokens.space12),
                          LayoutBuilder(
                            builder: (context, constraints) {
                              final narrow = constraints.maxWidth < 460;
                              final rateField = MoneyInputField(
                                key: const Key('item_rates_add_rate'),
                                value: _newRate,
                                label: 'Rate (₹/g)',
                                enabled: !_isSaving,
                                onChanged: (v) {
                                  setState(() {
                                    _newRate = v;
                                    _addError = null;
                                  });
                                },
                              );
                              final dateField = DateInputField(
                                key: const Key('item_rates_add_date'),
                                value: _newEffectiveDate,
                                label: 'Effective Date',
                                maxDate: today,
                                enabled: !_isSaving,
                                onChanged: (d) {
                                  setState(() {
                                    _newEffectiveDate = d;
                                    _addError = null;
                                  });
                                },
                              );

                              if (narrow) {
                                return Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    rateField,
                                    const Gap(AppTokens.space12),
                                    dateField,
                                  ],
                                );
                              }

                              return Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(child: rateField),
                                  const Gap(AppTokens.space12),
                                  Expanded(child: dateField),
                                ],
                              );
                            },
                          ),
                          if (_addError != null) ...[
                            const Gap(AppTokens.space8),
                            Text(
                              _addError!,
                              key: const Key('item_rates_add_error'),
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colors.red,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                          const Gap(AppTokens.space12),
                          Align(
                            alignment: Alignment.centerRight,
                            child: AppButton(
                              key: const Key('item_rates_add_btn'),
                              enabled: !_isSaving,
                              onPressed: () => _addNewCategory(sortedRates),
                              leading: const Icon(AppIcons.add, size: 16),
                              child: const Text('Add Category Rate'),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Gap(AppTokens.space16),
                    Text(
                      'Current Categories',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const Gap(AppTokens.space8),
                    if (sortedRates.isEmpty)
                      const AppGlassCard(
                        padding: EdgeInsets.all(AppTokens.space16),
                        child: Text(AppText.emptyItemCategories),
                      )
                    else
                      for (final rate in sortedRates) ...[
                        AppGlassCard(
                          key: ValueKey('item_rates_row_${rate.itemCategory}'),
                          padding: EdgeInsets.zero,
                          child: AppListTile(
                            leading: AppIconBadge(
                              icon: AppIcons.category,
                              size: 36,
                              backgroundColor: colors.amberContainer,
                              foregroundColor: colors.amber,
                            ),
                            title: Text(rate.itemCategory),
                            subtitle: Text(
                              'Effective: ${formatDate(rate.effectiveDate)}',
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  '${formatCurrency(rate.ratePerUnit)}/g',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    fontWeight: FontWeight.w700,
                                    fontFeatures: AppTokens.tabularFigures,
                                  ),
                                ),
                                const Gap(AppTokens.space8),
                                AppButton.tonal(
                                  key: ValueKey(
                                    'item_rates_update_${rate.itemCategory}',
                                  ),
                                  size: AppButtonSize.sm,
                                  onPressed: () =>
                                      _showUpdateRateDialog(rate),
                                  child: const Text('Update'),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const Gap(AppTokens.space8),
                      ],
                  ],
                ),
              );
            },
          ),
        ),
        ),
      ),
    );
  }
}
