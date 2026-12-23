import 'dart:io';

import 'package:flutter/painting.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/clock/today_provider.dart';
import '../../../core/data/providers/repository_providers.dart';
import '../../../core/domain/date_only.dart';
import '../../../core/domain/ledger_record.dart';
import '../../../core/domain/party.dart';
import '../../../core/domain/photo_store.dart';
import '../../../core/engine/ledger_engine.dart';
import '../../../core/platform/platform_providers.dart';
import '../../../core/ui/ui_state.dart';

class BorrowerListFilterState {
  const BorrowerListFilterState({
    this.searchQuery = '',
    this.newestFirst = true,
    this.activeOnly = false,
  });

  final String searchQuery;
  final bool newestFirst;
  final bool activeOnly;

  bool get hasActiveFilters =>
      activeOnly || searchQuery.trim().isNotEmpty;

  BorrowerListFilterState copyWith({
    String? searchQuery,
    bool? newestFirst,
    bool? activeOnly,
  }) {
    return BorrowerListFilterState(
      searchQuery: searchQuery ?? this.searchQuery,
      newestFirst: newestFirst ?? this.newestFirst,
      activeOnly: activeOnly ?? this.activeOnly,
    );
  }
}

class BorrowerListFilterNotifier extends Notifier<BorrowerListFilterState> {
  @override
  BorrowerListFilterState build() => const BorrowerListFilterState();

  void setSearchQuery(String query) =>
      state = state.copyWith(searchQuery: query);

  void toggleSortOrder() =>
      state = state.copyWith(newestFirst: !state.newestFirst);

  void toggleActiveOnly() =>
      state = state.copyWith(activeOnly: !state.activeOnly);

  void clearFilters() =>
      state = BorrowerListFilterState(newestFirst: state.newestFirst);
}

final borrowerListFilterProvider =
    NotifierProvider<BorrowerListFilterNotifier, BorrowerListFilterState>(
  BorrowerListFilterNotifier.new,
);

/// Feature-scoped accessors so `features/borrowers/ui/` never imports `core/data/` or `core/platform/`.
final borrowerPhotoStoreProvider = Provider<PhotoStore>((ref) {
  return ref.watch(photoStoreProvider);
});

final borrowerCanTakePhotoProvider = Provider.autoDispose<bool>((ref) {
  return ref.watch(photoPickerServiceProvider).canTakePhoto;
});

class BorrowerRowViewData {
  const BorrowerRowViewData({
    required this.borrower,
    required this.activeCount,
    required this.activeInterest,
    required this.activeDue,
    required this.createdDate,
    this.firstDate,
    this.latestDate,
  });

  final Borrower borrower;
  final int activeCount;
  final Money activeInterest;
  final Money activeDue;
  final DateOnly createdDate;
  final DateOnly? firstDate;
  final DateOnly? latestDate;
}

class BorrowerListViewData {
  const BorrowerListViewData({
    required this.totalCount,
    required this.rows,
  });

  final int totalCount;
  final List<BorrowerRowViewData> rows;
}

/// Pre-aggregates per-borrower financials once per data/today change so search
/// typing does not recompute financials across thousands of records (§4.3).
final _allBorrowerRowsProvider =
    Provider<UiState<List<BorrowerRowViewData>>>((ref) {
  final borrowersAsync = ref.watch(borrowersProvider);
  final activeRecordsAsync = ref.watch(allActiveRecordsProvider);
  final today = ref.watch(todayProvider);

  if (borrowersAsync.hasError) {
    return UiState.error(borrowersAsync.error.toString());
  }
  final borrowers = borrowersAsync.asData?.value;
  if (borrowers == null) {
    return const UiState.loading();
  }

  final activeRecords =
      activeRecordsAsync.asData?.value ?? const <LedgerRecord>[];

  final activeCountByBorrower = <String, int>{};
  final activeInterestByBorrower = <String, Money>{};
  final activeDueByBorrower = <String, Money>{};
  final firstDateByBorrower = <String, DateOnly>{};
  final latestDateByBorrower = <String, DateOnly>{};

  for (final rec in activeRecords) {
    if (rec.type.isBorrower && rec.borrowerId != null) {
      final bid = rec.borrowerId!;
      final fin = calculateRecordFinancials(rec, today);
      activeCountByBorrower[bid] = (activeCountByBorrower[bid] ?? 0) + 1;
      activeInterestByBorrower[bid] =
          (activeInterestByBorrower[bid] ?? Money.zero) + fin.totalInterest;
      activeDueByBorrower[bid] =
          (activeDueByBorrower[bid] ?? Money.zero) + fin.totalDue;

      final existingFirst = firstDateByBorrower[bid];
      if (existingFirst == null || rec.startDate < existingFirst) {
        firstDateByBorrower[bid] = rec.startDate;
      }
      final existingLatest = latestDateByBorrower[bid];
      if (existingLatest == null || rec.startDate > existingLatest) {
        latestDateByBorrower[bid] = rec.startDate;
      }
    }
  }

  final rows = [
    for (final b in borrowers)
      BorrowerRowViewData(
        borrower: b,
        activeCount: activeCountByBorrower[b.id] ?? 0,
        activeInterest: activeInterestByBorrower[b.id] ?? Money.zero,
        activeDue: activeDueByBorrower[b.id] ?? Money.zero,
        createdDate: DateOnly.fromDateTime(
          DateTime.fromMillisecondsSinceEpoch(b.createdAt, isUtc: true)
              .toLocal(),
        ),
        firstDate: firstDateByBorrower[b.id],
        latestDate: latestDateByBorrower[b.id],
      ),
  ];

  return UiState.success(rows);
});

final borrowerListProvider = Provider<UiState<BorrowerListViewData>>((ref) {
  final allRowsState = ref.watch(_allBorrowerRowsProvider);
  final filter = ref.watch(borrowerListFilterProvider);

  return switch (allRowsState) {
    UiLoading<List<BorrowerRowViewData>>() => const UiState.loading(),
    UiError<List<BorrowerRowViewData>>(:final message) => UiState.error(message),
    UiSuccess<List<BorrowerRowViewData>>(data: final allRows) => () {
        final query = filter.searchQuery.trim().toLowerCase();
        final filtered = [
          for (final row in allRows)
            if ((!filter.activeOnly || row.activeCount > 0) &&
                (query.isEmpty ||
                    row.borrower.name.toLowerCase().contains(query) ||
                    row.borrower.displayId.toLowerCase().contains(query) ||
                    (row.borrower.phone?.toLowerCase().contains(query) ??
                        false)))
              row,
        ];

        DateOnly activityDateFor(BorrowerRowViewData r) =>
            r.latestDate ?? r.createdDate;

        filtered.sort((a, b) {
          final dateCmp = filter.newestFirst
              ? activityDateFor(b).compareTo(activityDateFor(a))
              : activityDateFor(a).compareTo(activityDateFor(b));
          if (dateCmp != 0) return dateCmp;
          return filter.newestFirst
              ? b.borrower.createdAt.compareTo(a.borrower.createdAt)
              : a.borrower.createdAt.compareTo(b.borrower.createdAt);
        });

        return UiState.success(
          BorrowerListViewData(totalCount: allRows.length, rows: filtered),
        );
      }(),
  };
});

/// Encapsulates Borrower photo acquisition and persistence writes for `AddEditBorrowerDialog`.
class BorrowerFormActions {
  const BorrowerFormActions(this._ref);

  final Ref _ref;

  Future<SavedPhoto?> acquirePhoto({
    required bool fromCamera,
    required String ownerDisplayId,
  }) async {
    final picker = _ref.read(photoPickerServiceProvider);
    final photoStore = _ref.read(photoStoreProvider);
    final rawBytes =
        fromCamera ? await picker.takePhoto() : await picker.pickPhoto();
    if (rawBytes == null) return null;
    return photoStore.save(
      rawBytes,
      folder: PhotoFolder.borrowers,
      ownerDisplayId: ownerDisplayId,
    );
  }

  Future<void> deleteUnsavedPhoto(String relativePath) {
    return _ref.read(photoStoreProvider).delete(relativePath);
  }

  Future<Borrower> saveBorrower({
    required String name,
    required String phone,
    required String address,
    Borrower? existing,
    SavedPhoto? newlyPickedPhoto,
    bool removedExistingPhoto = false,
  }) async {
    final repo = _ref.read(borrowerRepositoryProvider);
    final today = _ref.read(todayProvider);
    final trimmedName = name.trim();
    final trimmedPhone = phone.trim();
    final trimmedAddress = address.trim();

    if (existing == null) {
      return repo.insertBorrowerWithSequence(
        name: trimmedName,
        phone: trimmedPhone.isEmpty ? null : trimmedPhone,
        address: trimmedAddress,
        photo: newlyPickedPhoto,
        createdDate: today,
      );
    }

    final photoStore = _ref.read(photoStoreProvider);
    final replacingOrRemoving =
        newlyPickedPhoto != null || removedExistingPhoto;
    final oldPath = existing.photoFile;

    final saved = await repo.updateBorrower(
      existing.copyWith(
        name: trimmedName,
        phone: trimmedPhone.isEmpty ? null : trimmedPhone,
        clearPhone: trimmedPhone.isEmpty,
        address: trimmedAddress,
      ),
      photo: newlyPickedPhoto,
      removePhoto: removedExistingPhoto && newlyPickedPhoto == null,
    );

    if (replacingOrRemoving && oldPath != null && oldPath.isNotEmpty) {
      PaintingBinding.instance.imageCache
          .evict(FileImage(File(photoStore.resolveFullPath(oldPath))));
      PaintingBinding.instance.imageCache.evict(
        ResizeImage(
          FileImage(File(photoStore.resolveThumbPath(oldPath))),
          width: 256,
          height: 256,
        ),
      );
    }

    return saved;
  }
}

final borrowerFormActionsProvider = Provider<BorrowerFormActions>(
  BorrowerFormActions.new,
);
