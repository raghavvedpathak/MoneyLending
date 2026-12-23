import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/clock/today_provider.dart';
import '../../../core/data/providers/repository_providers.dart';
import '../../../core/domain/app_settings.dart';
import '../../../core/domain/date_only.dart';
import '../../../core/domain/financials.dart';
import '../../../core/domain/ledger_record.dart';
import '../../../core/domain/party.dart';
import '../../../core/domain/period.dart';
import '../../../core/domain/record_type.dart';
import '../../../core/engine/ledger_engine.dart';
import '../../../core/pdf/pdf_export_service.dart';
import '../../../core/ui/app_text.dart';
import '../../../core/ui/ui_state.dart';

export '../../../core/security/app_lock_controller.dart'
    show enforcePhotoViewerSecureProvider, photoViewerLockedProvider;

@immutable
class BorrowerRecordRowData {
  const BorrowerRecordRowData({
    required this.record,
    required this.financials,
    required this.totalPrincipal,
    required this.monthlyInterest,
    required this.showRefundBanner,
    required this.showFullySettledBanner,
    this.period,
    this.isPastEndDate = false,
    this.totalPaid = Money.zero,
    this.hasPaid = false,
    this.openLinkedLenderCount = 0,
    this.linkedLenderSummary,
  });

  final LedgerRecord record;
  final Financials financials;
  final Money totalPrincipal;
  final Money monthlyInterest;
  final bool showRefundBanner;
  final bool showFullySettledBanner;
  final RecordPeriod? period;
  final bool isPastEndDate;
  final Money totalPaid;
  final bool hasPaid;
  final int openLinkedLenderCount;
  final String? linkedLenderSummary;
}

@immutable
class BorrowerDetailViewData {
  const BorrowerDetailViewData({
    required this.borrower,
    required this.today,
    required this.businessInfo,
    required this.records,
    required this.rows,
    required this.activeCount,
    required this.activePrincipal,
    required this.activeInterest,
    required this.activeTotalDue,
  });

  final Borrower? borrower;
  final DateOnly today;
  final AppSettings businessInfo;
  final List<LedgerRecord> records;
  final List<BorrowerRecordRowData> rows;
  final int activeCount;
  final Money activePrincipal;
  final Money activeInterest;
  final Money activeTotalDue;
}

/// Pre-computes Borrower detail header, active summary totals, and sorted
/// Borrower-only records with engine financials (Step 7, D56).
final borrowerDetailViewProvider = Provider.autoDispose
    .family<UiState<BorrowerDetailViewData>, String>((ref, borrowerId) {
  final borrowerAsync = ref.watch(borrowerByIdProvider(borrowerId));
  final recordsAsync = ref.watch(recordsByBorrowerProvider(borrowerId));
  final activeRecordsAsync = ref.watch(allActiveRecordsProvider);
  final openLenderCountsAsync = ref.watch(
    openLinkedLenderCountsByBorrowerProvider(borrowerId),
  );
  final lendersAsync = ref.watch(lendersProvider);
  final settingsAsync = ref.watch(appSettingsProvider);
  final today = ref.watch(todayProvider);

  if (borrowerAsync.hasError) {
    return UiState.error(borrowerAsync.error.toString());
  }
  if (recordsAsync.hasError) {
    return UiState.error(recordsAsync.error.toString());
  }
  if (activeRecordsAsync.hasError) {
    return UiState.error(activeRecordsAsync.error.toString());
  }
  if (openLenderCountsAsync.hasError) {
    return UiState.error(openLenderCountsAsync.error.toString());
  }
  if (borrowerAsync.isLoading ||
      recordsAsync.isLoading ||
      activeRecordsAsync.isLoading ||
      (openLenderCountsAsync.isLoading && !openLenderCountsAsync.hasValue)) {
    return const UiState.loading();
  }
  final openLenderCounts =
      openLenderCountsAsync.asData?.value ?? const <String, int>{};

  final borrower = borrowerAsync.asData?.value;
  final businessInfo =
      settingsAsync.asData?.value ?? const AppSettings.defaults();
  final lendersById = {
    for (final l in (lendersAsync.asData?.value ?? const <Lender>[])) l.id: l,
  };
  final linkedLendersByBorrowerRecordId = <String, List<LedgerRecord>>{};
  for (final rec
      in (activeRecordsAsync.asData?.value ?? const <LedgerRecord>[])) {
    if (rec.type.isLender && rec.linkedRecordId != null) {
      linkedLendersByBorrowerRecordId
          .putIfAbsent(rec.linkedRecordId!, () => <LedgerRecord>[])
          .add(rec);
    }
  }

  final records = List<LedgerRecord>.from(
    (recordsAsync.asData?.value ?? const <LedgerRecord>[])
        .where((r) => r.type == RecordType.borrower),
  )..sort((a, b) {
      final cmp = b.startDate.compareTo(a.startDate);
      if (cmp != 0) return cmp;
      return parseNumericSequenceFromId(b.transactionId)
          .compareTo(parseNumericSequenceFromId(a.transactionId));
    });

  var activeCount = 0;
  var activePrincipal = Money.zero;
  var activeInterest = Money.zero;
  var activeTotalDue = Money.zero;
  final rows = <BorrowerRecordRowData>[];

  for (final rec in records) {
    final summary = computeFinancialsSummary(rec, today);
    final fin = summary.financials;

    if (rec.status.isActive) {
      activeCount++;
      activePrincipal += summary.totalPrincipal;
      activeInterest += fin.totalInterest;
      activeTotalDue += fin.totalDue;
    }

    final linkedLenders =
        linkedLendersByBorrowerRecordId[rec.id] ?? const <LedgerRecord>[];
    final linkedSummary = linkedLenders.isEmpty
        ? null
        : linkedLenders.map((lr) {
            final lName =
                lendersById[lr.lenderId]?.name ?? AppText.emptyValueDash;
            return '$lName · ${lr.transactionId}';
          }).join(', ');

    rows.add(
      BorrowerRecordRowData(
        record: rec,
        financials: fin,
        totalPrincipal: summary.totalPrincipal,
        monthlyInterest: summary.monthlyInterest,
        showRefundBanner: fin.overpaymentAmount > Money.zero,
        showFullySettledBanner: summary.isFullySettledByExistingPayments,
        period: getRecordPeriod(rec, today),
        isPastEndDate:
            rec.status.isActive && rec.endDate != null && today > rec.endDate!,
        totalPaid: fin.totalPaid,
        hasPaid: fin.totalPaid > Money.zero,
        openLinkedLenderCount: openLenderCounts[rec.id] ?? 0,
        linkedLenderSummary: linkedSummary,
      ),
    );
  }

  return UiState.success(
    BorrowerDetailViewData(
      borrower: borrower,
      today: today,
      businessInfo: businessInfo,
      records: records,
      rows: rows,
      activeCount: activeCount,
      activePrincipal: activePrincipal,
      activeInterest: activeInterest,
      activeTotalDue: activeTotalDue,
    ),
  );
});

class BorrowerDetailActions {
  const BorrowerDetailActions(this._ref);

  final Ref _ref;

  Future<void> deleteBorrower(String borrowerId) {
    return _ref.read(borrowerRepositoryProvider).deleteBorrower(borrowerId);
  }

  Future<String?> exportStatement({
    required Borrower borrower,
    required List<LedgerRecord> records,
    required AppSettings businessInfo,
    required DateOnly generatedDate,
  }) {
    return _ref.read(pdfExportServiceProvider).exportBorrowerStatement(
          borrower: borrower,
          records: records,
          businessInfo: businessInfo,
          generatedDate: generatedDate,
        );
  }

  Future<bool> openSavedPdf(String filePath) {
    return _ref.read(pdfExportServiceProvider).openSavedPdf(filePath);
  }
}

final borrowerDetailActionsProvider = Provider<BorrowerDetailActions>(
  BorrowerDetailActions.new,
);
