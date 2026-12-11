import 'package:flutter/material.dart';

import '../domain/money.dart';
import '../domain/risk.dart';
import '../format/format.dart';
import '../navigation/app_route.dart';
import '../navigation/navigation_helpers.dart';
import 'app_ui.dart';

/// Stateless item category picker in `core/ui` (Step 5, Step 6, D57).
///
/// Receives [rates] from the caller's notifier so `core/ui` never imports
/// `core/data/` or `ledger_engine.dart`.
class ItemCategoryPicker extends StatelessWidget {
  const ItemCategoryPicker({
    super.key,
    required this.rates,
    this.isLoading = false,
    this.loadError,
    this.selectedCategory,
    this.onSelected,
    this.onOpenItemRates,
    this.errorText,
    this.emptyActionLabel,
    this.focusNode,
  });

  final List<ItemRate> rates;
  final bool isLoading;
  final String? loadError;
  final String? selectedCategory;
  final ValueChanged<ItemRate?>? onSelected;
  final VoidCallback? onOpenItemRates;
  final String? errorText;
  final String? emptyActionLabel;
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    if (isLoading) {
      return const LinearProgressIndicator();
    }
    if (loadError != null) {
      return Text(
        loadError!,
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.error,
        ),
      );
    }

    final usable = rates.where((r) => r.ratePerUnit > Money.zero).toList()
      ..sort(
        (a, b) => a.itemCategory
            .toLowerCase()
            .compareTo(b.itemCategory.toLowerCase()),
      );

    if (usable.isEmpty) {
      return AppCard(
        tonal: true,
        padding: const EdgeInsets.all(AppTokens.space12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(AppText.emptyItemCategories),
            const Gap(AppTokens.space8),
            AppButton.outline(
              onPressed: onOpenItemRates ??
                  () => openPush(context, AppRoute.settingsItemRates),
              leading: const Icon(
                AppIcons.category,
                size: AppTokens.iconSizeSmall,
              ),
              child: Text(
                emptyActionLabel ?? AppText.addFirstRatePrompt,
                softWrap: true,
                textAlign: TextAlign.center,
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
  }
}
