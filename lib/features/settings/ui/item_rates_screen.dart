import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/domain/date_only.dart';
import '../../../core/domain/money.dart';
import '../../../core/domain/risk.dart';
import '../../../core/format/format.dart';
import '../../../core/ui/app_ui.dart';
import '../providers/item_rates_provider.dart';

/// Item market rates screen under Settings (D35, D50, D68, Step 5).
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
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _addNewCategory(ItemRatesViewData viewData) async {
    setState(() {
      _isSaving = true;
      _addError = null;
    });

    try {
      final err =
          await ref.read(itemRatesNotifierProvider.notifier).addCategoryRate(
                name: _nameController.text,
                rate: _newRate,
                effectiveDate: _newEffectiveDate ?? viewData.today,
                existingRates: viewData.sortedRates,
              );
      if (!mounted) return;
      if (err == null) {
        _nameController.clear();
        setState(() {
          _isSaving = false;
          _newRate = null;
          _newEffectiveDate = viewData.today;
          _addError = null;
        });
      } else {
        setState(() {
          _isSaving = false;
          _addError = err;
        });
      }
    } on Object catch (e) {
      if (mounted) {
        setState(() {
          _isSaving = false;
          _addError = e.toString();
        });
      }
    }
  }

  Future<void> _showUpdateRateDialog(ItemRate existing, DateOnly today) async {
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
                          final err = await ref
                              .read(itemRatesNotifierProvider.notifier)
                              .updateCategoryRate(
                                category: existing.itemCategory,
                                rate: editedRate,
                                effectiveDate: editedDate,
                              );
                          if (!ctx.mounted) return;
                          if (err != null) {
                            setModalState(() => dialogError = err);
                            return;
                          }
                          await closeAppModal<void>(ctx);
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
    final uiState = ref.watch(itemRatesNotifierProvider);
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
            child: switch (uiState) {
              UiLoading<ItemRatesViewData>() => const Center(
                  child: CircularProgressIndicator(),
                ),
              UiError<ItemRatesViewData>(:final message) => Center(
                  child: Text(message),
                ),
              UiSuccess<ItemRatesViewData>(data: final viewData) =>
                SingleChildScrollView(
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
                                  value: _newEffectiveDate ?? viewData.today,
                                  label: 'Effective Date',
                                  maxDate: viewData.today,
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
                                onPressed: () => _addNewCategory(viewData),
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
                      if (viewData.sortedRates.isEmpty)
                        const AppGlassCard(
                          padding: EdgeInsets.all(AppTokens.space16),
                          child: Text(AppText.emptyItemCategories),
                        )
                      else
                        for (final rate in viewData.sortedRates) ...[
                          AppGlassCard(
                            key: ValueKey(
                              'item_rates_row_${rate.itemCategory}',
                            ),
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
                                    onPressed: () => _showUpdateRateDialog(
                                      rate,
                                      viewData.today,
                                    ),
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
                ),
            },
          ),
        ),
      ),
    );
  }
}
