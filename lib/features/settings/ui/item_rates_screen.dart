import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/domain/date_only.dart';
import '../../../core/domain/money.dart';
import '../../../core/domain/risk.dart';
import '../../../core/ui/app_text.dart';
import '../../../core/ui/app_ui.dart';
import '../providers/item_rates_provider.dart';

/// Item market rates screen under Settings (Step 5, D35, D68, D73, D81, D82).
class ItemRatesScreen extends ConsumerStatefulWidget {
  const ItemRatesScreen({super.key});

  @override
  ConsumerState<ItemRatesScreen> createState() => _ItemRatesScreenState();
}

class _ItemRatesScreenState extends ConsumerState<ItemRatesScreen> {
  final TextEditingController _nameController = TextEditingController();
  Money? _newRate;
  String? _addError;
  bool _isSaving = false;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _addNewCategory(ItemRatesViewData viewData) async {
    if (_isSaving) return;
    setState(() {
      _isSaving = true;
      _addError = null;
    });

    try {
      final err =
          await ref.read(itemRatesNotifierProvider.notifier).addCategoryRate(
                name: _nameController.text,
                rate: _newRate,
                effectiveDate: viewData.today,
                existingCategories: viewData.categories,
              );
      if (!mounted) return;
      if (err == null) {
        _nameController.clear();
        setState(() {
          _isSaving = false;
          _newRate = null;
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

  Future<void> _showUpdateRateDialog(
    ItemCategoryRate categoryRate,
    DateOnly today,
  ) async {
    Money? editedRate = categoryRate.rate?.ratePerUnit;
    DateOnly? editedDate = today;
    String? dialogError;

    await showAdaptiveModal<void>(
      context: context,
      builder: (modalContext) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final theme = Theme.of(ctx);
            final colors = ctx.appColors;

            Future<void> handleSave() async {
              final err = await ref
                  .read(itemRatesNotifierProvider.notifier)
                  .updateCategoryRate(
                    category: categoryRate.category,
                    rate: editedRate,
                    effectiveDate: editedDate,
                  );
              if (!ctx.mounted) return;
              if (err != null) {
                setModalState(() => dialogError = err);
                return;
              }
              await closeAppModal<void>(ctx);
            }

            return AppFormScope(
              onSubmit: handleSave,
              onCancel: () => closeAppModal<void>(ctx),
              enablePopScope: false,
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(AppTokens.space24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      AppText.formatUpdateCategoryRateTitle(
                        categoryRate.category,
                      ),
                      style: theme.textTheme.titleMedium,
                    ),
                    const Gap(AppTokens.space16),
                    MoneyInputField(
                      key: const Key('item_rates_dialog_rate'),
                      value: editedRate,
                      label: AppText.ratePerGramLabel,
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
                      label: AppText.itemRatesEffectiveDateLabel,
                      maxDate: today,
                      isLastField: true,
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
                          onPressed: handleSave,
                          child: const Text(AppText.actionSave),
                        ),
                      ],
                    ),
                  ],
                ),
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
    final isCompact = windowClassOf(context).isCompact;

    return Scaffold(
      appBar: AppBar(
        leading: const AppBackButton(),
        title: const Text(AppText.itemRatesScreenTitle),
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
                      // 1. Default category for new items (D81)
                      AppGlassCard(
                        padding: const EdgeInsets.all(AppTokens.space16),
                        child: AppFormField(
                          label: AppText.defaultCategoryForNewItems,
                          child: AppSelect<String>(
                            key: const Key('item_rates_default_category'),
                            value: viewData.defaultItemCategory,
                            options: [
                              for (final cat in viewData.categories)
                                AppSelectOption<String>(
                                  value: cat.category,
                                  label: cat.category,
                                ),
                            ],
                            onChanged: (selected) {
                              if (selected != null) {
                                ref
                                    .read(itemRatesNotifierProvider.notifier)
                                    .setDefaultItemCategory(selected);
                              }
                            },
                          ),
                        ),
                      ),
                      const Gap(AppTokens.space16),

                      // 2. Category rows (Gold & Silver first, then others A–Z; D81)
                      Text(
                        AppText.itemRatesCurrentCategoriesHeading,
                        style: theme.textTheme.titleSmall,
                      ),
                      const Gap(AppTokens.space8),
                      for (final cat in viewData.categories) ...[
                        AppGlassCard(
                          key: ValueKey('item_rates_row_${cat.category}'),
                          padding: EdgeInsets.zero,
                          child: AppListTile(
                            leading: AppIconBadge(
                              icon: AppIcons.category,
                              size: AppTokens.space40,
                              backgroundColor: colors.amberContainer,
                              foregroundColor: colors.amber,
                            ),
                            title: Text(cat.category),
                            subtitle: Text(
                              cat.rate == null
                                  ? AppText.rateNotSet
                                  : AppText.formatEffectiveDate(
                                      cat.rate!.effectiveDate,
                                    ),
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (cat.rate != null) ...[
                                  Text(
                                    AppText.formatRatePerGram(
                                      cat.rate!.ratePerUnit,
                                    ),
                                    style: theme.textTheme.labelMedium?.copyWith(
                                      fontFeatures: AppTokens.tabularFigures,
                                    ),
                                  ),
                                  const Gap(AppTokens.space8),
                                ],
                                AppButton.tonal(
                                  key: ValueKey(
                                    'item_rates_update_${cat.category}',
                                  ),
                                  size: AppButtonSize.sm,
                                  onPressed: () => _showUpdateRateDialog(
                                    cat,
                                    viewData.today,
                                  ),
                                  child: const Text(AppText.actionUpdate),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const Gap(AppTokens.space8),
                      ],
                      const Gap(AppTokens.space12),

                      // 3. Add category row at the end (only place categories are created; D81)
                      AppFormScope(
                        onSubmit: () => _addNewCategory(viewData),
                        enablePopScope: false,
                        child: AppGlassCard(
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
                                          AppText.addCategoryLabel,
                                          style: theme.textTheme.titleSmall,
                                        ),
                                        Text(
                                          AppText.itemRatesAddCategorySubtitle,
                                          style: theme.textTheme.bodySmall,
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const Gap(AppTokens.space12),
                              if (isCompact) ...[
                                AppFormField(
                                  label: AppText.itemRatesCategoryNameLabel,
                                  child: AppTextField(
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
                                const Gap(AppTokens.space8),
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Expanded(
                                      child: MoneyInputField(
                                        key: const Key('item_rates_add_rate'),
                                        value: _newRate,
                                        label: AppText.ratePerGramLabel,
                                        enabled: !_isSaving,
                                        isLastField: true,
                                        onChanged: (v) {
                                          setState(() {
                                            _newRate = v;
                                            _addError = null;
                                          });
                                        },
                                      ),
                                    ),
                                    const Gap(AppTokens.space8),
                                    AppIconButton.tonal(
                                      key: const Key('item_rates_add_btn'),
                                      enabled: !_isSaving,
                                      tooltip: AppText.addCategoryLabel,
                                      icon: const Icon(
                                        AppIcons.add,
                                        size: AppTokens.iconSizeSmall,
                                      ),
                                      onPressed: () =>
                                          _addNewCategory(viewData),
                                    ),
                                  ],
                                ),
                              ] else
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Expanded(
                                      flex: 2,
                                      child: AppFormField(
                                        label:
                                            AppText.itemRatesCategoryNameLabel,
                                        child: AppTextField(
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
                                    ),
                                    const Gap(AppTokens.space8),
                                    Expanded(
                                      flex: 2,
                                      child: MoneyInputField(
                                        key: const Key('item_rates_add_rate'),
                                        value: _newRate,
                                        label: AppText.ratePerGramLabel,
                                        enabled: !_isSaving,
                                        isLastField: true,
                                        onChanged: (v) {
                                          setState(() {
                                            _newRate = v;
                                            _addError = null;
                                          });
                                        },
                                      ),
                                    ),
                                    const Gap(AppTokens.space8),
                                    AppIconButton.tonal(
                                      key: const Key('item_rates_add_btn'),
                                      enabled: !_isSaving,
                                      tooltip: AppText.addCategoryLabel,
                                      icon: const Icon(
                                        AppIcons.add,
                                        size: AppTokens.iconSizeSmall,
                                      ),
                                      onPressed: () =>
                                          _addNewCategory(viewData),
                                    ),
                                  ],
                                ),
                              if (_addError != null) ...[
                                const Gap(AppTokens.space8),
                                Text(
                                  _addError!,
                                  key: const Key('item_rates_add_error'),
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: colors.red,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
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
