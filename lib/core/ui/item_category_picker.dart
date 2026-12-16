import 'package:flutter/material.dart';

import '../domain/caps.dart';
import '../domain/money.dart';
import '../domain/risk.dart';
import 'app_text.dart';
import 'app_ui.dart';

/// Stateless item category picker in `core/ui` (Step 5, Step 6, D57, D81).
///
/// Always lists built-in `Gold` and `Silver` first (showing "Rate not set" before
/// a rate exists), followed by other categories A–Z case-insensitively.
class ItemCategoryPicker extends StatelessWidget {
  const ItemCategoryPicker({
    super.key,
    this.categories,
    this.rates = const [],
    this.isLoading = false,
    this.loadError,
    this.selectedCategory,
    this.onCategorySelected,
    this.onSelected,
    this.onOpenItemRates,
    this.errorText,
    this.emptyActionLabel,
    this.focusNode,
  });

  final List<ItemCategoryRate>? categories;
  final List<ItemRate> rates;
  final bool isLoading;
  final String? loadError;
  final String? selectedCategory;
  final ValueChanged<ItemCategoryRate?>? onCategorySelected;
  final ValueChanged<ItemRate?>? onSelected;
  final VoidCallback? onOpenItemRates;
  final String? errorText;
  final String? emptyActionLabel;
  final FocusNode? focusNode;

  List<ItemCategoryRate> _resolveCategories() {
    if (categories != null && categories!.isNotEmpty) {
      return categories!;
    }
    final byLower = <String, ItemRate>{};
    for (final r in rates) {
      if (r.ratePerUnit > Money.zero) {
        byLower.putIfAbsent(r.itemCategory.trim().toLowerCase(), () => r);
      }
    }
    final result = <ItemCategoryRate>[];
    final seen = <String>{};
    for (final builtIn in builtInItemCategories) {
      final key = builtIn.toLowerCase();
      seen.add(key);
      final existing = byLower[key];
      result.add(
        ItemCategoryRate(
          category: existing?.itemCategory ?? builtIn,
          rate: existing,
        ),
      );
    }
    final extras = byLower.entries
        .where((e) => !seen.contains(e.key))
        .map((e) => e.value)
        .toList()
      ..sort(
        (a, b) => a.itemCategory
            .toLowerCase()
            .compareTo(b.itemCategory.toLowerCase()),
      );
    for (final extra in extras) {
      result.add(ItemCategoryRate(category: extra.itemCategory, rate: extra));
    }
    return result;
  }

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

    final list = _resolveCategories();
    final normalizedSelected = selectedCategory?.trim().toLowerCase();
    ItemCategoryRate? matched;
    if (normalizedSelected != null && normalizedSelected.isNotEmpty) {
      for (final item in list) {
        if (item.category.trim().toLowerCase() == normalizedSelected) {
          matched = item;
          break;
        }
      }
    }

    // Preserve a historical/unknown category on an existing item being edited (D81).
    final optionsList = <ItemCategoryRate>[
      ...list,
      if (matched == null &&
          selectedCategory != null &&
          selectedCategory!.trim().isNotEmpty)
        ItemCategoryRate(category: selectedCategory!.trim()),
    ];
    final resolvedValue = matched?.category ??
        (selectedCategory != null && selectedCategory!.trim().isNotEmpty
            ? selectedCategory!.trim()
            : null);
    final selectedItem = matched ??
        (resolvedValue != null
            ? ItemCategoryRate(category: resolvedValue)
            : null);

    final hasNoRate = selectedItem != null &&
        (selectedItem.rate == null ||
            selectedItem.rate!.ratePerUnit <= Money.zero);

    return AppFormField(
      label: AppText.itemCategoryLabel,
      helperText: hasNoRate
          ? AppText.formatNoRateForCategoryHint(selectedItem.category)
          : null,
      errorText: errorText,
      child: AppSelect<String>(
        focusNode: focusNode,
        value: resolvedValue,
        placeholder: AppText.selectCategoryPlaceholder,
        options: [
          for (final item in optionsList)
            AppSelectOption<String>(
              value: item.category,
              label: AppText.formatCategoryWithRate(
                item.category,
                item.rate?.ratePerUnit,
              ),
            ),
        ],
        onChanged: (value) {
          if (value == null) {
            onCategorySelected?.call(null);
            onSelected?.call(null);
            return;
          }
          final chosen = optionsList.firstWhere(
            (c) => c.category == value,
            orElse: () => optionsList.first,
          );
          onCategorySelected?.call(chosen);
          onSelected?.call(chosen.rate);
        },
      ),
    );
  }
}
