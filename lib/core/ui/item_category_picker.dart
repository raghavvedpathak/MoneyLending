import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../data/providers/repository_providers.dart';
import '../domain/risk.dart';
import '../engine/ledger_engine.dart';
import '../format/format.dart';
import '../navigation/app_route.dart';
import '../navigation/navigation_helpers.dart';
import 'app_text.dart';
import 'app_ui.dart';

/// Live item category picker backed by `watchCurrentRates()` (§Step 5).
///
/// Categories are never pre-seeded: new categories appear automatically when added
/// via Dashboard Rate Management or [ItemRatesScreen]. When empty, displays an empty
/// state action linking directly to [ItemRatesRoute].
class ItemCategoryPicker extends ConsumerWidget {
  final String? selectedCategory;
  final ValueChanged<ItemRate?>? onSelected;
  final VoidCallback? onOpenItemRates;
  final String? errorText;
  final String? emptyActionLabel;
  final FocusNode? focusNode;

  const ItemCategoryPicker({
    super.key,
    this.selectedCategory,
    this.onSelected,
    this.onOpenItemRates,
    this.errorText,
    this.emptyActionLabel,
    this.focusNode,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ratesAsync = ref.watch(currentRatesProvider);
    final theme = ShadTheme.of(context);

    return ratesAsync.when(
      loading: () => const LinearProgressIndicator(),
      error: (err, _) => Text(
        err.toString(),
        style: TextStyle(color: theme.colorScheme.destructive),
      ),
      data: (rates) {
        final usable = rates.where((r) => r.ratePerUnit > Money.zero).toList()
          ..sort((a, b) => a.itemCategory.toLowerCase().compareTo(b.itemCategory.toLowerCase()));

        if (usable.isEmpty) {
          return ShadCard(
            backgroundColor: theme.colorScheme.muted,
            padding: const EdgeInsets.all(AppTokens.space12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(AppText.emptyItemCategories),
                const Gap(AppTokens.space8),
                ShadButton.outline(
                  onPressed: onOpenItemRates ??
                      () => openPush(context, AppRoute.settingsItemRates),
                  leading: const Icon(AppIcons.category, size: AppTokens.iconSizeSmall),
                  child: Flexible(
                    child: Text(
                      emptyActionLabel ?? AppText.addFirstRatePrompt,
                      softWrap: true,
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ],
            ),
          );
        }

        final normalizedSelected = selectedCategory?.trim().toLowerCase();
        ItemRate? matched;
        if (normalizedSelected != null) {
          for (final r in usable) {
            if (r.itemCategory.trim().toLowerCase() == normalizedSelected) {
              matched = r;
              break;
            }
          }
        }

        return AppFormField(
          label: 'Item Category',
          errorText: errorText,
          child: AppSelect<String>(
            focusNode: focusNode,
            value: matched?.itemCategory,
            placeholder: 'Select category',
            options: [
              for (final rate in usable)
                AppSelectOption<String>(
                  value: rate.itemCategory,
                  label:
                      '${rate.itemCategory} (${formatCurrency(rate.ratePerUnit)}/g)',
                ),
            ],
            onChanged: (value) {
              if (value == null) {
                onSelected?.call(null);
                return;
              }
              final chosen = usable.firstWhere(
                (r) => r.itemCategory == value,
                orElse: () => usable.first,
              );
              onSelected?.call(chosen);
            },
          ),
        );
      },
    );
  }
}
