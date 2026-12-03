import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/clock/today_provider.dart';
import '../../../core/data/providers/repository_providers.dart';
import '../../../core/domain/ledger_record.dart';
import '../../../core/domain/party.dart';
import '../../../core/domain/record_type.dart';
import '../../../core/domain/risk.dart';
import '../../../core/engine/ledger_engine.dart';

/// Resolved state for [LenderDetailScreen].
///
/// Pre-computes [profitByRecordId] (`InterimProfit`, `NetProfit`, `NoProfit`)
/// via `resolveProfitState(...)` so widgets render labels from [ProfitState]
/// without ever inspecting linked Borrower records directly (R66-9, FIX-PROFIT-SCOPE-1).
class LenderDetailData {
  final Lender? lender;
  final List<LedgerRecord> records;
  final Map<String, ProfitState> profitByRecordId;
  final Map<String, String> linkedBorrowerLabelByRecordId;

  const LenderDetailData({
    required this.lender,
    required this.records,
    required this.profitByRecordId,
    this.linkedBorrowerLabelByRecordId = const {},
  });
}

/// Resolves [ProfitState] and Lender-only records for one [lenderId].
final lenderDetailDataProvider =
    Provider.autoDispose.family<AsyncValue<LenderDetailData>, String>(
  (ref, lenderId) {
    final lenderAsync = ref.watch(lenderByIdProvider(lenderId));
    final lenderRecordsAsync = ref.watch(recordsByLenderProvider(lenderId));
    final allRecordsAsync = ref.watch(allRecordsProvider);
    final borrowersAsync = ref.watch(borrowersProvider);
    final today = ref.watch(todayProvider);

    if (lenderAsync.isLoading || lenderRecordsAsync.isLoading) {
      return const AsyncLoading();
    }
    if (lenderAsync.hasError) {
      return AsyncError(lenderAsync.error!, lenderAsync.stackTrace!);
    }
    if (lenderRecordsAsync.hasError) {
      return AsyncError(
        lenderRecordsAsync.error!,
        lenderRecordsAsync.stackTrace!,
      );
    }

    final lender = lenderAsync.asData?.value;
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
    for (final rec in records) {
      profitMap[rec.id] = resolveProfitState(
        lenderRecord: rec,
        allRecords: allRecords,
        today: today,
      );
      if (rec.linkedRecordId != null) {
        final linkedRec = allRecordsById[rec.linkedRecordId!];
        if (linkedRec != null) {
          final borrowerName = linkedRec.borrowerId != null
              ? borrowersById[linkedRec.borrowerId!]?.name
              : null;
          linkedBorrowerLabelMap[rec.id] = borrowerName != null
              ? '$borrowerName · ${linkedRec.transactionId}'
              : linkedRec.transactionId;
        }
      }
    }

    return AsyncData(
      LenderDetailData(
        lender: lender,
        records: records,
        profitByRecordId: profitMap,
        linkedBorrowerLabelByRecordId: linkedBorrowerLabelMap,
      ),
    );
  },
);
