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
    required this.sortedRates,
  });

  final DateOnly today;
  final List<ItemRate> sortedRates;
}

class ItemRatesNotifier extends Notifier<UiState<ItemRatesViewData>> {
  @override
  UiState<ItemRatesViewData> build() {
    final today = ref.watch(todayProvider);
    final ratesAsync = ref.watch(currentRatesProvider);

    if (ratesAsync.hasError) {
      return UiState.error(ratesAsync.error.toString());
    }
    final rates = ratesAsync.asData?.value;
    if (rates == null) {
      return const UiState.loading();
    }

    final sorted = List<ItemRate>.from(rates)
      ..sort(
        (a, b) => a.itemCategory
            .toLowerCase()
            .compareTo(b.itemCategory.toLowerCase()),
      );

    return UiState.success(
      ItemRatesViewData(today: today, sortedRates: sorted),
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

  /// Adds a brand-new item category and starting rate (D35, D50, D68).
  Future<String?> addCategoryRate({
    required String name,
    required Money? rate,
    required DateOnly? effectiveDate,
    required List<ItemRate> existingRates,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      return AppText.errorCategoryNameBlank;
    }
    final normalized = trimmed.toLowerCase();
    if (existingRates.any(
      (r) => r.itemCategory.trim().toLowerCase() == normalized,
    )) {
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

  /// Updates an existing category's rate on [effectiveDate] (D35, D68).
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
