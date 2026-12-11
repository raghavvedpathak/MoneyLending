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
import '../../../core/domain/party.dart';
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

/// Live (un-debounced) current rates stream scoped to the Dashboard feature,
/// keeping `dashboard_screen.dart` free of `core/data/` imports (Rule 12).
final dashboardLiveRatesProvider = Provider<List<ItemRate>?>((ref) {
  return ref.watch(currentRatesProvider).asData?.value;
});

/// Debounced current market rates stream provider (300 ms debounce on re-emits).
final debouncedDashboardRatesProvider = StreamProvider<List<ItemRate>>((ref) {
  final rateRepo = ref.watch(itemRateRepositoryProvider);
  return debounceAfterFirst(
    rateRepo.watchCurrentRates(),
    const Duration(milliseconds: 300),
  );
});

/// Derived immutable snapshot rendered by DashboardScreen (Step 5, D56).
class DashboardViewData {
  const DashboardViewData({
    required this.today,
    required this.stats,
    required this.risks,
    required this.atRiskCards,
    required this.atRiskCount,
    required this.totalAtRiskExposure,
    required this.borrowersById,
    required this.debouncedRates,
    required this.oldestStaleRateDate,
    required this.overdueBannerCount,
  });

  factory DashboardViewData.compute({
    required DateOnly today,
    required List<LedgerRecord> activeRecords,
    required List<ItemRate> rates,
    required List<Borrower> borrowers,
  }) {
    final stats = getDashboard(activeRecords, today);
    final risks = computeRecordRisks(activeRecords, rates, today);
    final riskSummary = computeRiskSummary(risks);
    final atRiskCards = [
      for (final risk in risks)
        if (risk.atRisk) risk,
    ];
    final borrowersById = <String, Borrower>{
      for (final b in borrowers) b.id: b,
    };

    return DashboardViewData(
      today: today,
      stats: stats,
      risks: risks,
      atRiskCards: atRiskCards,
      atRiskCount: riskSummary.atRiskCount,
      totalAtRiskExposure: riskSummary.totalExposure,
      borrowersById: borrowersById,
      debouncedRates: rates,
      oldestStaleRateDate: engine.oldestStaleRateDate(rates, today),
      overdueBannerCount: engine.overdueBannerCount(activeRecords, rates, today),
    );
  }

  final DateOnly today;
  final DashboardStats stats;
  final List<RecordRisk> risks;
  final List<RecordRisk> atRiskCards;
  final int atRiskCount;
  final Money totalAtRiskExposure;
  final Map<String, Borrower> borrowersById;
  final List<ItemRate> debouncedRates;
  final DateOnly? oldestStaleRateDate;
  final int overdueBannerCount;
}

/// Manages Dashboard state via [UiState] and handles Rate Management validations (Step 5, D50, D68).
class DashboardNotifier extends Notifier<UiState<DashboardViewData>> {
  @override
  UiState<DashboardViewData> build() {
    final today = ref.watch(todayProvider);
    final activeAsync = ref.watch(allActiveRecordsProvider);
    final ratesAsync = ref.watch(debouncedDashboardRatesProvider);
    final borrowersAsync = ref.watch(borrowersProvider);

    if (activeAsync.hasError) {
      return UiState.error(activeAsync.error.toString());
    }
    if (ratesAsync.hasError) {
      return UiState.error(ratesAsync.error.toString());
    }
    if (borrowersAsync.hasError) {
      return UiState.error(borrowersAsync.error.toString());
    }

    final activeRecords = activeAsync.asData?.value;
    final rates = ratesAsync.asData?.value;
    final borrowers = borrowersAsync.asData?.value;

    if (activeRecords == null || rates == null || borrowers == null) {
      return const UiState.loading();
    }

    return UiState.success(
      DashboardViewData.compute(
        today: today,
        activeRecords: activeRecords,
        rates: rates,
        borrowers: borrowers,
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

  /// Updates today's rate for an existing category (D35, D68).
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

  /// Adds a new category with today's rate (D50, D68).
  /// Runs all four checks in the notifier before writing to the repository.
  Future<String?> addCategory({
    required String name,
    required Money? rate,
    required List<ItemRate> existingRates,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      return AppText.errorCategoryNameBlank;
    }
    final normalized = trimmed.toLowerCase();
    final duplicate = existingRates.any(
      (r) => r.itemCategory.trim().toLowerCase() == normalized,
    );
    if (duplicate) {
      return AppText.errorCategoryAlreadyExists;
    }
    final rateError = _validateRate(rate);
    if (rateError != null) return rateError;

    final rateRepo = ref.read(itemRateRepositoryProvider);
    final today = ref.read(todayProvider);
    try {
      await rateRepo.upsertRate(
        ItemRate(
          id: '',
          itemCategory: trimmed,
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
