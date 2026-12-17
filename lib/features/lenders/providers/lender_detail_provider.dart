import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/clock/today_provider.dart';
import '../../../core/data/providers/repository_providers.dart';
import '../../../core/domain/app_settings.dart';
import '../../../core/domain/date_only.dart';
import '../../../core/domain/financials.dart';
import '../../../core/domain/ledger_record.dart';
import '../../../core/domain/party.dart';
import '../../../core/domain/record_type.dart';
import '../../../core/domain/risk.dart';
import '../../../core/engine/ledger_engine.dart';
import '../../../core/pdf/pdf_export_service.dart';

@immutable
class LenderRecordRowData {
  const LenderRecordRowData({
    required this.record,
    required this.financials,
    required this.monthlyInterest,
    required this.profitState,
    required this.showRefundBanner,
    required this.showFullySettledBanner,
    this.linkedBorrowerLabel,
  });

  final LedgerRecord record;
  final Financials financials;
  final Money monthlyInterest;
  final ProfitState profitState;
  final bool showRefundBanner;
  final bool showFullySettledBanner;
  final String? linkedBorrowerLabel;
}

/// Resolved state for [LenderDetailScreen] (§3.4, Step 7, D56, D74).
///
/// Computes deal-level accrual profit via `resolveProfitState(...)` across all
/// linked Lender records in the deal, accounting for write-offs and returning
/// `NetProfit` only when the Borrower record and every linked Lender record are settled.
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
/// Lender-only records for one [lenderId] (§3.4, D74).
final lenderDetailDataProvider =
    Provider.autoDispose.family<AsyncValue<LenderDetailData>, String>(
  (ref, lenderId) {
    final lenderAsync = ref.watch(lenderByIdProvider(lenderId));
    final lenderRecordsAsync = ref.watch(recordsByLenderProvider(lenderId));
    final allRecordsAsync = ref.watch(allRecordsProvider);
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
    if (allRecordsAsync.hasError) {
      return AsyncError(
        allRecordsAsync.error!,
        allRecordsAsync.stackTrace!,
      );
    }
    if (lenderAsync.isLoading ||
        lenderRecordsAsync.isLoading ||
        allRecordsAsync.isLoading) {
      return const AsyncLoading();
    }

    final lender = lenderAsync.asData?.value;
    final businessInfo =
        settingsAsync.asData?.value ?? const AppSettings.defaults();
    final allRecords = allRecordsAsync.asData?.value ?? const <LedgerRecord>[];
    final allRecordsById = {for (final r in allRecords) r.id: r};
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
        activePrincipal += rec.principalAmount;
        activeInterest += fin.totalInterest;
        activeTotalDue += fin.totalDue;
      }

      // Deal-level accrual profit across all linked Lender records (§3.4, D74)
      final profitState = resolveProfitState(
        lenderRecord: rec,
        allRecords: allRecords,
        today: today,
      );
      profitMap[rec.id] = profitState;

      String? linkedLabel;
      if (rec.linkedRecordId != null) {
        final linkedRec = allRecordsById[rec.linkedRecordId!];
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
          monthlyInterest: summary.monthlyInterest,
          profitState: profitState,
          showRefundBanner: fin.overpaymentAmount > Money.zero,
          showFullySettledBanner: summary.isFullySettledByExistingPayments,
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
