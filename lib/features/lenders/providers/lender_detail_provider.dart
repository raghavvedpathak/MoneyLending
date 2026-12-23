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
import '../../../core/domain/risk.dart';
import '../../../core/engine/ledger_engine.dart';
import '../../../core/pdf/pdf_export_service.dart';

@immutable
class LenderRecordRowData {
  const LenderRecordRowData({
    required this.record,
    required this.financials,
    required this.totalPrincipal,
    required this.monthlyInterest,
    required this.profitState,
    required this.showRefundBanner,
    required this.showFullySettledBanner,
    this.period,
    this.isPastEndDate = false,
    this.totalPaid = Money.zero,
    this.hasPaid = false,
    this.linkedBorrowerLabel,
  });

  final LedgerRecord record;
  final Financials financials;
  final Money totalPrincipal;
  final Money monthlyInterest;
  final ProfitState profitState;
  final bool showRefundBanner;
  final bool showFullySettledBanner;
  final RecordPeriod? period;
  final bool isPastEndDate;
  final Money totalPaid;
  final bool hasPaid;
  final String? linkedBorrowerLabel;
}

/// Resolved state for [LenderDetailScreen] (§3.4, Step 7, D56, D74, D92, Rev 6.42).
///
/// Builds each linked record's deal-level [ProfitState] strictly from its own
/// deal records via `dealRecordsProvider(rec.id)` — never calls `getProfitReport()`
/// and never reads unrelated records.
@immutable
class LenderDetailData {
  const LenderDetailData({
    required this.lender,
    required this.today,
    required this.businessInfo,
    required this.records,
    required this.rows,
    required this.profitByRecordId,
    required this.activeCount,
    required this.activePrincipal,
    required this.activeInterest,
    required this.activeTotalDue,
    this.linkedBorrowerLabelByRecordId = const {},
  });

  final Lender? lender;
  final DateOnly today;
  final AppSettings businessInfo;
  final List<LedgerRecord> records;
  final List<LenderRecordRowData> rows;
  final Map<String, ProfitState> profitByRecordId;
  final int activeCount;
  final Money activePrincipal;
  final Money activeInterest;
  final Money activeTotalDue;
  final Map<String, String> linkedBorrowerLabelByRecordId;
}

/// Resolves deal-level [ProfitState], financials, active summary totals, and
/// Lender-only records for one [lenderId] using `watchDealRecords()` (Rev 6.42, D74).
final lenderDetailDataProvider =
    Provider.autoDispose.family<AsyncValue<LenderDetailData>, String>(
  (ref, lenderId) {
    final lenderAsync = ref.watch(lenderByIdProvider(lenderId));
    final lenderRecordsAsync = ref.watch(recordsByLenderProvider(lenderId));
    final borrowersAsync = ref.watch(borrowersProvider);
    final settingsAsync = ref.watch(appSettingsProvider);
    final today = ref.watch(todayProvider);

    if (lenderAsync.hasError) {
      return AsyncError(lenderAsync.error!, lenderAsync.stackTrace!);
    }
    if (lenderRecordsAsync.hasError) {
      return AsyncError(
        lenderRecordsAsync.error!,
        lenderRecordsAsync.stackTrace!,
      );
    }
    if (lenderAsync.isLoading || lenderRecordsAsync.isLoading) {
      return const AsyncLoading();
    }

    final lender = lenderAsync.asData?.value;
    final businessInfo =
        settingsAsync.asData?.value ?? const AppSettings.defaults();
    final borrowersById = {
      for (final b in (borrowersAsync.asData?.value ?? const <Borrower>[]))
        b.id: b,
    };
    final records = List<LedgerRecord>.from(
      (lenderRecordsAsync.asData?.value ?? const <LedgerRecord>[])
          .where((r) => r.type == RecordType.lender),
    )..sort((a, b) {
        final cmp = b.startDate.compareTo(a.startDate);
        if (cmp != 0) return cmp;
        return parseNumericSequenceFromId(b.transactionId)
            .compareTo(parseNumericSequenceFromId(a.transactionId));
      });

    // Watch ONLY each linked Lender record's own deal records (Rev 6.42, zero full-table read).
    final dealRecordsByLenderRecId = <String, List<LedgerRecord>>{};
    for (final rec in records) {
      if (rec.linkedRecordId == null || rec.linkedRecordId!.isEmpty) continue;
      final dealAsync = ref.watch(dealRecordsProvider(rec.id));
      if (dealAsync.hasError) {
        return AsyncError(dealAsync.error!, dealAsync.stackTrace!);
      }
      if (dealAsync.isLoading && !dealAsync.hasValue) {
        return const AsyncLoading();
      }
      dealRecordsByLenderRecId[rec.id] =
          dealAsync.asData?.value ?? const <LedgerRecord>[];
    }

    final profitMap = <String, ProfitState>{};
    final linkedBorrowerLabelMap = <String, String>{};
    final rows = <LenderRecordRowData>[];
    var activeCount = 0;
    var activePrincipal = Money.zero;
    var activeInterest = Money.zero;
    var activeTotalDue = Money.zero;

    for (final rec in records) {
      final summary = computeFinancialsSummary(rec, today);
      final fin = summary.financials;
      if (rec.status.isActive) {
        activeCount++;
        activePrincipal += summary.totalPrincipal;
        activeInterest += fin.totalInterest;
        activeTotalDue += fin.totalDue;
      }

      final dealRecs = dealRecordsByLenderRecId[rec.id];
      final profitState = dealRecs == null
          ? const NoProfit()
          : resolveProfitState(
              lenderRecord: rec,
              dealRecords: dealRecs,
              today: today,
            );
      profitMap[rec.id] = profitState;

      String? linkedLabel;
      if (rec.linkedRecordId != null && dealRecs != null) {
        LedgerRecord? linkedRec;
        for (final candidate in dealRecs) {
          if (candidate.id == rec.linkedRecordId && candidate.type.isBorrower) {
            linkedRec = candidate;
            break;
          }
        }
        if (linkedRec != null) {
          final borrowerName = linkedRec.borrowerId != null
              ? borrowersById[linkedRec.borrowerId!]?.name
              : null;
          linkedLabel = borrowerName != null
              ? '$borrowerName · ${linkedRec.transactionId}'
              : linkedRec.transactionId;
          linkedBorrowerLabelMap[rec.id] = linkedLabel;
        }
      }

      rows.add(
        LenderRecordRowData(
          record: rec,
          financials: fin,
          totalPrincipal: summary.totalPrincipal,
          monthlyInterest: summary.monthlyInterest,
          profitState: profitState,
          showRefundBanner: fin.overpaymentAmount > Money.zero,
          showFullySettledBanner: summary.isFullySettledByExistingPayments,
          period: getRecordPeriod(rec, today),
          isPastEndDate:
              rec.status.isActive && rec.endDate != null && today > rec.endDate!,
          totalPaid: fin.totalPaid,
          hasPaid: fin.totalPaid > Money.zero,
          linkedBorrowerLabel: linkedLabel,
        ),
      );
    }

    return AsyncData(
      LenderDetailData(
        lender: lender,
        today: today,
        businessInfo: businessInfo,
        records: records,
        rows: rows,
        profitByRecordId: profitMap,
        activeCount: activeCount,
        activePrincipal: activePrincipal,
        activeInterest: activeInterest,
        activeTotalDue: activeTotalDue,
        linkedBorrowerLabelByRecordId: linkedBorrowerLabelMap,
      ),
    );
  },
);

class LenderDetailActions {
  const LenderDetailActions(this._ref);

  final Ref _ref;

  Future<void> deleteLender(String lenderId) {
    return _ref.read(lenderRepositoryProvider).deleteLender(lenderId);
  }

  Future<String?> exportStatement({
    required Lender lender,
    required List<LedgerRecord> records,
    required AppSettings businessInfo,
    required DateOnly generatedDate,
  }) {
    return _ref.read(pdfExportServiceProvider).exportLenderStatement(
          lender: lender,
          records: records,
          businessInfo: businessInfo,
          generatedDate: generatedDate,
        );
  }

  Future<bool> openSavedPdf(String filePath) {
    return _ref.read(pdfExportServiceProvider).openSavedPdf(filePath);
  }
}

final lenderDetailActionsProvider = Provider<LenderDetailActions>(
  LenderDetailActions.new,
);
