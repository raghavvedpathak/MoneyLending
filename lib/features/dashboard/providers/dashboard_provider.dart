import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/clock/clock.dart';
import '../../../core/clock/today_provider.dart';
import '../../../core/data/providers/repository_providers.dart';
import '../../../core/domain/caps.dart';
import '../../../core/domain/dashboard_stats.dart';
import '../../../core/domain/date_only.dart';
import '../../../core/domain/exceptions.dart';
import '../../../core/domain/ledger_record.dart';
import '../../../core/domain/money.dart';
import '../../../core/domain/risk.dart';
import '../../../core/engine/ledger_engine.dart' show getDashboard;
import '../../../core/engine/ledger_engine.dart' as engine
    show computeStaleRateInfo, overdueBannerCount;
import '../../../core/ui/app_text.dart';
import '../../../core/ui/ui_state.dart';

/// Live default-category rate scoped to Dashboard (`settings.defaultItemCategory`, D99).
final dashboardLiveCategoriesProvider = Provider<List<ItemCategoryRate>?>((ref) {
  final all = ref.watch(itemCategoriesProvider).asData?.value;
  if (all == null) return null;
  final configured = ref.watch(
    appSettingsProvider.select((s) => s.asData?.value.defaultItemCategory),
  );
  final target = (configured == null || configured.trim().isEmpty)
      ? defaultBuiltInItemCategory
      : configured.trim();
  final targetLower = target.toLowerCase();
  for (final cat in all) {
    if (cat.category.trim().toLowerCase() == targetLower) {
      return [cat];
    }
  }
  return all.isNotEmpty ? [all.first] : [ItemCategoryRate(category: target)];
});

/// Live current market rates stream for Dashboard (Rev 6.41: immediate refresh, no 300 ms delay).
final debouncedDashboardRatesProvider = StreamProvider<List<ItemRate>>((ref) {
  return ref.watch(itemRateRepositoryProvider).watchCurrentRates();
});

/// Derived immutable snapshot rendered by DashboardScreen (Step 5, D56, D59, D80, D99).
class DashboardViewData {
  const DashboardViewData({
    required this.today,
    required this.stats,
    required this.debouncedRates,
    required this.oldestStaleRateDate,
    required this.overdueBannerCount,
    this.defaultCategoryIsStale = true,
    this.defaultItemCategory = defaultBuiltInItemCategory,
    this.dbSuspect = false,
    this.dataCheckIssues = 0,
    this.showAppLockOffBanner = false,
  });

  factory DashboardViewData.compute({
    required DateOnly today,
    required List<LedgerRecord> activeRecords,
    required List<ItemRate> rates,
    String defaultItemCategory = defaultBuiltInItemCategory,
    bool dbSuspect = false,
    int dataCheckIssues = 0,
    bool showAppLockOffBanner = false,
  }) {
    final stats = getDashboard(activeRecords, today);
    final trimmedDefault = defaultItemCategory.trim();
    final effectiveDefault =
        trimmedDefault.isEmpty ? defaultBuiltInItemCategory : trimmedDefault;
    final staleInfo = engine.computeStaleRateInfo(
      rates,
      today,
      defaultItemCategory: effectiveDefault,
    );

    return DashboardViewData(
      today: today,
      stats: stats,
      debouncedRates: rates,
      oldestStaleRateDate: staleInfo.oldestStaleDate,
      defaultCategoryIsStale: staleInfo.defaultCategoryIsStale,
      overdueBannerCount: engine.overdueBannerCount(activeRecords, rates, today),
      defaultItemCategory: effectiveDefault,
      dbSuspect: dbSuspect,
      dataCheckIssues: dataCheckIssues,
      showAppLockOffBanner: showAppLockOffBanner,
    );
  }

  final DateOnly today;
  final DashboardStats stats;
  final List<ItemRate> debouncedRates;
  final DateOnly? oldestStaleRateDate;
  final bool defaultCategoryIsStale;
  final int overdueBannerCount;
  final String defaultItemCategory;
  final bool dbSuspect;
  final int dataCheckIssues;
  final bool showAppLockOffBanner;
}

/// Manages Dashboard state via [UiState] and handles inline rate updates (Step 5, D68, D80, D81, D99).
class DashboardNotifier extends Notifier<UiState<DashboardViewData>> {
  @override
  UiState<DashboardViewData> build() {
    final today = ref.watch(todayProvider);
    final activeAsync = ref.watch(allActiveRecordsProvider);
    final ratesAsync = ref.watch(currentRatesProvider);
    final settingsAsync = ref.watch(appSettingsProvider);

    if (activeAsync.hasError) {
      return UiState.error(activeAsync.error.toString());
    }
    if (ratesAsync.hasError) {
      return UiState.error(ratesAsync.error.toString());
    }

    final activeRecords = activeAsync.asData?.value;
    final rates = ratesAsync.asData?.value;
    final settings = settingsAsync.asData?.value;

    if (activeRecords == null || rates == null) {
      return const UiState.loading();
    }

    return UiState.success(
      DashboardViewData.compute(
        today: today,
        activeRecords: activeRecords,
        rates: rates,
        defaultItemCategory:
            settings?.defaultItemCategory ?? defaultBuiltInItemCategory,
        dbSuspect: settings?.dbSuspect ?? false,
        dataCheckIssues: settings?.lastDataCheckIssues ?? 0,
        showAppLockOffBanner: settings != null &&
            !settings.appLockEnabled &&
            !settings.lockPromptDismissed,
      ),
    );
  }

  /// Dismisses the "App lock is off" Dashboard banner without raising `dataRevision` (D91).
  Future<void> dismissAppLockBanner() async {
    await ref
        .read(settingsRepositoryProvider)
        .updateDeviceLocalSettings(lockPromptDismissed: true);
  }

  /// Re-runs `PRAGMA integrity_check` for the D89 "Database check failed" banner;
  /// clears `settings.dbSuspect` if the check passes.
  Future<bool> retryDatabaseCheck() async {
    final ok = await ref.read(appDatabaseProvider).runIntegrityCheck();
    if (ok) {
      await ref
          .read(settingsRepositoryProvider)
          .updateDeviceLocalSettings(dbSuspect: false);
    }
    return ok;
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

  /// Updates today's rate for the default category (D35, D68, D81, D99).
  Future<String?> updateCategoryRate({
    required String category,
    required Money? rate,
  }) async {
    final rateError = _validateRate(rate);
    if (rateError != null) return rateError;

    final rateRepo = ref.read(itemRateRepositoryProvider);
    final today = ref.read(todayProvider);
    try {
      await rateRepo.upsertRate(
        ItemRate(
          id: '',
          itemCategory: category.trim(),
          ratePerUnit: rate!,
          effectiveDate: today,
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

final dashboardNotifierProvider =
    NotifierProvider<DashboardNotifier, UiState<DashboardViewData>>(
  DashboardNotifier.new,
);
