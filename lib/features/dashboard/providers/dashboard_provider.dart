import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/clock/clock.dart';
import '../../../core/clock/today_provider.dart';
import '../../../core/data/providers/repository_providers.dart';
import '../../../core/domain/caps.dart';
import '../../../core/domain/dashboard_stats.dart';
import '../../../core/domain/date_only.dart';
import '../../../core/domain/exceptions.dart';
import '../../../core/domain/ledger_record.dart';
import '../../../core/domain/risk.dart';
import '../../../core/engine/ledger_engine.dart';
import '../../../core/engine/ledger_engine.dart' as engine
    show oldestStaleRateDate, overdueBannerCount;
import '../../../core/ui/app_text.dart';
import '../../../core/ui/ui_state.dart';

/// Custom StreamTransformer that emits the initial event immediately (zero delay
/// on first Dashboard paint) and debounces subsequent re-emissions by [duration]
/// (300 ms rate-stream debounce, Step 5).
Stream<T> debounceAfterFirst<T>(Stream<T> source, Duration duration) {
  late StreamController<T> controller;
  StreamSubscription<T>? sub;
  Timer? timer;
  var hasEmittedFirst = false;

  controller = StreamController<T>(
    onListen: () {
      sub = source.listen(
        (data) {
          if (!hasEmittedFirst) {
            hasEmittedFirst = true;
            if (!controller.isClosed) {
              controller.add(data);
            }
            return;
          }
          timer?.cancel();
          timer = Timer(duration, () {
            if (!controller.isClosed) {
              controller.add(data);
            }
          });
        },
        onError: (Object error, StackTrace st) {
          if (!controller.isClosed) {
            controller.addError(error, st);
          }
        },
        onDone: () {
          timer?.cancel();
          if (!controller.isClosed) {
            controller.close();
          }
        },
      );
    },
    onCancel: () async {
      timer?.cancel();
      await sub?.cancel();
    },
  );

  return controller.stream;
}

/// Live (un-debounced) default category rate scoped to Dashboard (`settings.defaultItemCategory`),
/// showing only the category chosen as default in Item Market Rates while keeping
/// `dashboard_screen.dart` free of `core/data/` imports (Rule 12).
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

/// Debounced current market rates stream provider (300 ms debounce on re-emits).
final debouncedDashboardRatesProvider = StreamProvider<List<ItemRate>>((ref) {
  final rateRepo = ref.watch(itemRateRepositoryProvider);
  return debounceAfterFirst(
    rateRepo.watchCurrentRates(),
    const Duration(milliseconds: 300),
  );
});

/// Derived immutable snapshot rendered by DashboardScreen (Step 5, D56, D59, D80).
class DashboardViewData {
  const DashboardViewData({
    required this.today,
    required this.stats,
    required this.debouncedRates,
    required this.oldestStaleRateDate,
    required this.overdueBannerCount,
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

    return DashboardViewData(
      today: today,
      stats: stats,
      debouncedRates: rates,
      oldestStaleRateDate: engine.oldestStaleRateDate(rates, today),
      overdueBannerCount: engine.overdueBannerCount(activeRecords, rates, today),
      defaultItemCategory:
          trimmedDefault.isEmpty ? defaultBuiltInItemCategory : trimmedDefault,
      dbSuspect: dbSuspect,
      dataCheckIssues: dataCheckIssues,
      showAppLockOffBanner: showAppLockOffBanner,
    );
  }

  final DateOnly today;
  final DashboardStats stats;
  final List<ItemRate> debouncedRates;
  final DateOnly? oldestStaleRateDate;
  final int overdueBannerCount;
  final String defaultItemCategory;
  final bool dbSuspect;
  final int dataCheckIssues;
  final bool showAppLockOffBanner;
}

/// Manages Dashboard state via [UiState] and handles inline rate updates (Step 5, D68, D80, D81).
class DashboardNotifier extends Notifier<UiState<DashboardViewData>> {
  @override
  UiState<DashboardViewData> build() {
    final today = ref.watch(todayProvider);
    final activeAsync = ref.watch(allActiveRecordsProvider);
    final ratesAsync = ref.watch(debouncedDashboardRatesProvider);
    final settings = ref.watch(appSettingsProvider).asData?.value;

    if (activeAsync.hasError) {
      return UiState.error(activeAsync.error.toString());
    }
    if (ratesAsync.hasError) {
      return UiState.error(ratesAsync.error.toString());
    }

    final activeRecords = activeAsync.asData?.value;
    final rates = ratesAsync.asData?.value;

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

  /// Updates today's rate for a listed category (including first rate for Gold/Silver; D35, D68, D81).
  /// Returns an inline validation error message, or `null` on success.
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
