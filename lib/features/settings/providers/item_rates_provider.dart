import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/clock/clock.dart';
import '../../../core/clock/today_provider.dart';
import '../../../core/data/providers/repository_providers.dart';
import '../../../core/domain/caps.dart';
import '../../../core/domain/date_only.dart';
import '../../../core/domain/exceptions.dart';
import '../../../core/domain/money.dart';
import '../../../core/domain/risk.dart';
import '../../../core/ui/app_text.dart';
import '../../../core/ui/ui_state.dart';

class ItemRatesViewData {
  const ItemRatesViewData({
    required this.today,
    required this.categories,
    required this.defaultItemCategory,
  });

  final DateOnly today;
  final List<ItemCategoryRate> categories;
  final String defaultItemCategory;

  List<ItemRate> get sortedRates => [
        for (final c in categories)
          if (c.rate != null) c.rate!,
      ];
}

class ItemRatesNotifier extends Notifier<UiState<ItemRatesViewData>> {
  @override
  UiState<ItemRatesViewData> build() {
    final today = ref.watch(todayProvider);
    final categoriesAsync = ref.watch(itemCategoriesProvider);
    final settingsAsync = ref.watch(appSettingsProvider);

    if (categoriesAsync.hasError) {
      return UiState.error(categoriesAsync.error.toString());
    }
    if (settingsAsync.hasError) {
      return UiState.error(settingsAsync.error.toString());
    }

    final categories = categoriesAsync.asData?.value;
    final settings = settingsAsync.asData?.value;
    if (categories == null || settings == null) {
      return const UiState.loading();
    }

    return UiState.success(
      ItemRatesViewData(
        today: today,
        categories: categories,
        defaultItemCategory: settings.defaultItemCategory,
      ),
    );
  }

  String? _validateRate(Money? rate) {
    if (rate == null || rate <= Money.zero) {
      return AppText.errorRateMustBePositive;
    }
    if (rate > LedgerCaps.maxItemRatePerGram) {
      return AppText.errorItemRateExceedsCap;
    }
    return null;
  }

  /// Updates `settings.defaultItemCategory` to any listed category (D81).
  Future<void> setDefaultItemCategory(String categoryName) async {
    await ref
        .read(settingsRepositoryProvider)
        .setDefaultItemCategory(categoryName);
  }

  /// Adds a brand-new item category with today's rate (Step 5, D35, D68, D81).
  /// Runs all four checks in the notifier (counting built-in Gold & Silver even without a rate).
  Future<String?> addCategoryRate({
    required String name,
    required Money? rate,
    DateOnly? effectiveDate,
    List<ItemCategoryRate>? existingCategories,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      return AppText.errorCategoryNameBlank;
    }
    final normalized = trimmed.toLowerCase();

    final listed = existingCategories ??
        (state.dataOrNull?.categories ??
            [
              for (final b in builtInItemCategories)
                ItemCategoryRate(category: b),
            ]);

    final alreadyExists = listed.any(
          (c) => c.category.trim().toLowerCase() == normalized,
        ) ||
        builtInItemCategories.any((b) => b.toLowerCase() == normalized);

    if (alreadyExists) {
      return AppText.errorCategoryAlreadyExists;
    }

    final rateErr = _validateRate(rate);
    if (rateErr != null) return rateErr;

    final today = ref.read(todayProvider);
    final effDate = effectiveDate ?? today;
    if (effDate > today) {
      return AppText.errorFutureDate;
    }

    try {
      await ref.read(itemRateRepositoryProvider).upsertRate(
            ItemRate(
              id: '',
              itemCategory: trimmed,
              ratePerUnit: rate!,
              effectiveDate: effDate,
              updatedAt: Clock.nowUtcEpoch(),
            ),
          );
      return null;
    } on InvalidRateException {
      return rate! > LedgerCaps.maxItemRatePerGram
          ? AppText.errorItemRateExceedsCap
          : AppText.errorRateMustBePositive;
    }
  }

  /// Adds or updates a listed category's rate on [effectiveDate] (D35, D68, D81).
  Future<String?> updateCategoryRate({
    required String category,
    required Money? rate,
    required DateOnly? effectiveDate,
  }) async {
    final rateErr = _validateRate(rate);
    if (rateErr != null) return rateErr;

    if (effectiveDate == null) {
      return AppText.errorInvalidDate;
    }
    final today = ref.read(todayProvider);
    if (effectiveDate > today) {
      return AppText.errorFutureDate;
    }

    try {
      await ref.read(itemRateRepositoryProvider).upsertRate(
            ItemRate(
              id: '',
              itemCategory: category.trim(),
              ratePerUnit: rate!,
              effectiveDate: effectiveDate,
              updatedAt: Clock.nowUtcEpoch(),
            ),
          );
      return null;
    } on InvalidRateException {
      return rate! > LedgerCaps.maxItemRatePerGram
          ? AppText.errorItemRateExceedsCap
          : AppText.errorRateMustBePositive;
    }
  }
}

final itemRatesNotifierProvider =
    NotifierProvider<ItemRatesNotifier, UiState<ItemRatesViewData>>(
  ItemRatesNotifier.new,
);
