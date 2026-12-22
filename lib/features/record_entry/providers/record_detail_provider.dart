import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/clock/today_provider.dart';
import '../../../core/data/providers/repository_providers.dart';
import '../../../core/domain/advance.dart';
import '../../../core/domain/app_settings.dart';
import '../../../core/domain/audit_entry.dart';
import '../../../core/domain/caps.dart';
import '../../../core/domain/custody.dart';
import '../../../core/domain/date_only.dart';
import '../../../core/domain/delete_confirmation.dart';
import '../../../core/domain/enums.dart';
import '../../../core/domain/exceptions.dart';
import '../../../core/domain/financials.dart';
import '../../../core/domain/ledger_record.dart';
import '../../../core/domain/party.dart';
import '../../../core/domain/payment.dart';
import '../../../core/domain/period.dart';
import '../../../core/domain/photo_store.dart';
import '../../../core/domain/risk.dart';
import '../../../core/engine/ledger_engine.dart';
import '../../../core/format/format.dart';
import '../../../core/navigation/app_route.dart';
import '../../../core/pdf/pdf_export_service.dart';
import '../../../core/ui/app_text.dart';
import '../../../core/ui/ui_state.dart';

export '../../../core/security/app_lock_controller.dart'
    show enforcePhotoViewerSecureProvider, photoViewerLockedProvider;

/// Feature-scoped PhotoStore provider so `record_entry/ui/` never imports `core/data/`.
final recordDetailPhotoStoreProvider = Provider<PhotoStore>((ref) {
  return ref.watch(photoStoreProvider);
});

/// Feature-scoped live record provider so PaymentModal/SettleDialog never import `core/data/`.
final recordEntryLiveRecordProvider =
    Provider.family<LedgerRecord?, String>((ref, id) {
  return ref.watch(recordByIdProvider(id)).asData?.value;
});

final recordDetailCurrentRatesProvider = Provider<List<ItemRate>>((ref) {
  return ref.watch(currentRatesProvider).asData?.value ?? const <ItemRate>[];
});

final recordDetailCustodyProvider =
    Provider.family<RecordCustodyInfo, String>((ref, id) {
  return ref.watch(recordCustodyProvider(id)).asData?.value ??
      RecordCustodyInfo.empty;
});

final recordDetailLinkedLenderStateProvider =
    Provider.family<LinkedLenderState, String>((ref, borrowerRecordId) {
  final rec = ref.watch(recordByIdProvider(borrowerRecordId)).asData?.value;
  if (rec == null || !rec.type.isBorrower) return LinkedLenderState.empty;
  final linked =
      ref.watch(linkedLendersProvider(borrowerRecordId)).asData?.value ??
          const <LedgerRecord>[];
  final lenders = {
    for (final l in (ref.watch(lendersProvider).asData?.value ?? const <Lender>[]))
      l.id: l,
  };
  final today = ref.watch(todayProvider);
  return summarizeLinkedLenders(
    borrowerRecord: rec,
    lenderRecords: linked,
    lendersById: lenders,
    today: today,
  );
});

@immutable
class AuditRowViewData {
  const AuditRowViewData({
    required this.title,
    required this.subtitle,
  });

  final String title;
  final String subtitle;
}

/// Complete engine-computed snapshot rendered by `RecordDetailScreen` (D56, Step 7).
@immutable
class RecordDetailViewData {
  const RecordDetailViewData({
    required this.record,
    required this.today,
    required this.businessInfo,
    required this.summary,
    required this.recordPeriod,
    required this.sortedAdvancesDesc,
    required this.advancePeriodById,
    required this.repaymentProgressPct,
    required this.partyLabel,
    required this.partyTargetRoute,
    required this.borrower,
    required this.lender,
    required this.linkedBorrowerRecord,
    required this.linkedBorrower,
    required this.linkedLenderRecords,
    required this.linkedLenderState,
    required this.linkedBorrowerInfo,
    required this.linkedBorrowerIsActive,
    required this.otherOpenLendersInDeal,
    required this.lendersById,
    required this.custody,
    required this.liveItemValues,
    required this.totalCollateralToday,
    required this.auditRows,
  });

  final LedgerRecord record;
  final DateOnly today;
  final AppSettings businessInfo;
  final FinancialsSummaryFigures summary;
  final RecordPeriod? recordPeriod;
  final List<Advance> sortedAdvancesDesc;
  final Map<String, AdvancePeriodRow> advancePeriodById;
  final int repaymentProgressPct;
  final String partyLabel;
  final AppRoute? partyTargetRoute;
  final Borrower? borrower;
  final Lender? lender;
  final LedgerRecord? linkedBorrowerRecord;
  final Borrower? linkedBorrower;
  final List<LedgerRecord> linkedLenderRecords;
  final LinkedLenderState linkedLenderState;
  final LinkedBorrowerInfo? linkedBorrowerInfo;
  final bool linkedBorrowerIsActive;
  final int otherOpenLendersInDeal;
  final Map<String, Lender> lendersById;
  final RecordCustodyInfo custody;
  final Map<String, Money?> liveItemValues;
  final Money? totalCollateralToday;
  final List<AuditRowViewData> auditRows;

  Financials get financials => summary.financials;
  bool get showRefundBanner => financials.overpaymentAmount > Money.zero;
  bool get showFullySettledBanner => summary.isFullySettledByExistingPayments;
  bool get showWrittenOffRow => summary.writtenOffAmount != null;
}

final recordDetailViewProvider =
    Provider.family<UiState<RecordDetailViewData?>, String>((ref, recordId) {
  final recordAsync = ref.watch(recordByIdProvider(recordId));
  final auditAsync = ref.watch(auditForRecordProvider(recordId));
  final borrowersAsync = ref.watch(borrowersProvider);
  final lendersAsync = ref.watch(lendersProvider);
  final ratesAsync = ref.watch(currentRatesProvider);
  final custodyAsync = ref.watch(recordCustodyProvider(recordId));
  final settingsAsync = ref.watch(appSettingsProvider);
  final today = ref.watch(todayProvider);

  if (recordAsync.isLoading && !recordAsync.hasValue) {
    return const UiState.loading();
  }
  if (recordAsync.hasError) {
    return UiState.error(recordAsync.error.toString());
  }
  final record = recordAsync.asData?.value;
  if (record == null) {
    return const UiState.success(null);
  }

  final summary = computeFinancialsSummary(record, today);
  final fin = summary.financials;
  final recordPeriod = getRecordPeriod(record, today);
  final sortedAdvancesDesc = List<Advance>.from(record.advances)
    ..sort((a, b) {
      final dateCmp = b.date.compareTo(a.date);
      if (dateCmp != 0) return dateCmp;
      return parseNumericSequenceFromId(b.advanceId)
          .compareTo(parseNumericSequenceFromId(a.advanceId));
    });
  final advancePeriodById = {
    for (final ap in recordPeriod?.advances ?? const <AdvancePeriodRow>[])
      ap.advanceId: ap,
  };

  final lifetimePaise = summary.totalObligation.paise;
  final safeTotal = lifetimePaise > 0 ? lifetimePaise : 1;
  final clampedPaid = fin.totalPaid.paise.clamp(0, safeTotal);
  final repaymentProgressPct = record.status.isSettled
      ? 100
      : ((clampedPaid * 100) ~/ safeTotal).clamp(0, 100);

  final borrowers = {
    for (final b in (borrowersAsync.asData?.value ?? const <Borrower>[]))
      b.id: b,
  };
  final lenders = {
    for (final l in (lendersAsync.asData?.value ?? const <Lender>[])) l.id: l,
  };

  LedgerRecord? linkedBorrowerRec;
  Borrower? linkedBorrower;
  var linkedBorrowerIsActive = false;
  var otherOpenLendersInDeal = 0;
  if (record.type.isLender &&
      record.linkedRecordId != null &&
      record.linkedRecordId!.isNotEmpty) {
    final dealRecs =
        ref.watch(dealRecordsProvider(record.id)).asData?.value ??
            const <LedgerRecord>[];
    for (final r in dealRecs) {
      if (r.type.isBorrower && r.id == record.linkedRecordId) {
        linkedBorrowerRec = r;
      } else if (r.type.isLender && r.id != record.id && r.status.isActive) {
        otherOpenLendersInDeal++;
      }
    }
    linkedBorrowerRec ??=
        ref.watch(recordByIdProvider(record.linkedRecordId!)).asData?.value;
    if (linkedBorrowerRec != null) {
      linkedBorrowerIsActive = linkedBorrowerRec.status.isActive;
      if (linkedBorrowerRec.borrowerId != null) {
        linkedBorrower = borrowers[linkedBorrowerRec.borrowerId!];
      }
    }
  }
  final linkedLenderRecords = record.type.isBorrower
      ? (ref.watch(linkedLendersProvider(record.id)).asData?.value ??
          const <LedgerRecord>[])
      : const <LedgerRecord>[];
  final linkedLenderState = record.type.isBorrower
      ? summarizeLinkedLenders(
          borrowerRecord: record,
          lenderRecords: linkedLenderRecords,
          lendersById: lenders,
          today: today,
        )
      : LinkedLenderState.empty;
  final linkedBorrowerInfo = record.type.isLender
      ? linkedBorrowerLine(
          lenderRecord: record,
          borrowerRecord: linkedBorrowerRec,
        )
      : null;

  Borrower? borrower;
  Lender? lender;
  var partyLabel = AppText.emptyValueDash;
  AppRoute? partyTargetRoute;
  if (record.type.isBorrower && record.borrowerId != null) {
    borrower = borrowers[record.borrowerId!];
    if (borrower != null) {
      partyLabel = '${borrower.name} (${borrower.displayId})';
      partyTargetRoute = AppRoute.borrowerDetail(borrower.id);
    }
  } else if (record.type.isLender && record.lenderId != null) {
    lender = lenders[record.lenderId!];
    if (lender != null) {
      partyLabel = '${lender.name} (${lender.displayId})';
      partyTargetRoute = AppRoute.lenderDetail(lender.id);
    }
  }

  final currentRates = ratesAsync.asData?.value ?? const <ItemRate>[];
  final liveItemValues = <String, Money?>{};
  var liveTotalPaise = 0;
  var allItemsHaveRate = record.items.isNotEmpty;
  for (final item in record.items) {
    final rate = usableRate(currentRates, item.itemCategory);
    if (rate != null) {
      final val = liveItemValue(item, rate);
      liveItemValues[item.id] = val;
      liveTotalPaise = safeAdd(liveTotalPaise, val.paise);
    } else {
      liveItemValues[item.id] = null;
      allItemsHaveRate = false;
    }
  }
  final totalCollateralToday = allItemsHaveRate ? Money(liveTotalPaise) : null;

  final audits = auditAsync.asData?.value ?? const <AuditEntry>[];
  final auditRows = [
    for (final entry in audits) _buildAuditRow(entry),
  ];

  return UiState.success(
    RecordDetailViewData(
      record: record,
      today: today,
      businessInfo:
          settingsAsync.asData?.value ?? const AppSettings.defaults(),
      summary: summary,
      recordPeriod: recordPeriod,
      sortedAdvancesDesc: sortedAdvancesDesc,
      advancePeriodById: advancePeriodById,
      repaymentProgressPct: repaymentProgressPct,
      partyLabel: partyLabel,
      partyTargetRoute: partyTargetRoute,
      borrower: borrower,
      lender: lender,
      linkedBorrowerRecord: linkedBorrowerRec,
      linkedBorrower: linkedBorrower,
      linkedLenderRecords: linkedLenderRecords,
      linkedLenderState: linkedLenderState,
      linkedBorrowerInfo: linkedBorrowerInfo,
      linkedBorrowerIsActive: linkedBorrowerIsActive,
      otherOpenLendersInDeal: otherOpenLendersInDeal,
      lendersById: lenders,
      custody: custodyAsync.asData?.value ?? RecordCustodyInfo.empty,
      liveItemValues: liveItemValues,
      totalCollateralToday: totalCollateralToday,
      auditRows: auditRows,
    ),
  );
});

AuditRowViewData _buildAuditRow(AuditEntry entry) {
  final actionLabel = switch (entry.action) {
    AuditAction.record_create => 'Created',
    AuditAction.record_edit => 'Updated',
    AuditAction.record_delete => 'Deleted',
    AuditAction.record_force_delete => 'Force Deleted',
    AuditAction.payment_add => 'Payment Added',
    AuditAction.payment_delete => 'Payment Removed',
    AuditAction.record_settle => 'Settled',
    AuditAction.record_reopen => 'Reopened',
    AuditAction.party_create => 'Party Created',
    AuditAction.party_edit => 'Party Updated',
    AuditAction.party_delete => 'Party Deleted',
    AuditAction.rate_change => AppText.auditActionRateChange,
    AuditAction.restore => 'Restored',
    AuditAction.advance_add => 'Advance Added',
    AuditAction.advance_delete => 'Advance Removed',
    AuditAction.audit_purge => 'Audit Purged',
  };
  final dateStr = formatDate(
    DateOnly.fromDateTime(
      DateTime.fromMillisecondsSinceEpoch(entry.changedAt, isUtc: true)
          .toLocal(),
    ),
  );

  final parts = <String>[entry.recordDisplayId];
  if (entry.oldValue != null && entry.oldValue!.isNotEmpty) {
    parts.add('Previous: ${_humanizeAuditValue(entry.oldValue!)}');
  }
  if (entry.newValue != null && entry.newValue!.isNotEmpty) {
    parts.add('Updated: ${_humanizeAuditValue(entry.newValue!)}');
  }

  return AuditRowViewData(
    title: '$actionLabel · $dateStr',
    subtitle: parts.join('\n'),
  );
}

String _humanizeAuditValue(String raw) {
  try {
    final decoded = jsonDecode(raw);
    if (decoded is Map<String, dynamic>) {
      return decoded.entries
          .map((kv) => _formatAuditPair(kv.key, kv.value))
          .join(', ');
    }
    return decoded.toString();
  } on Object {
    return raw;
  }
}

String _formatAuditPair(String key, dynamic value) {
  if ((key == 'principalAmount' || key == 'amount' || key == 'writeOffAmount') &&
      value is int) {
    final label = switch (key) {
      'principalAmount' => 'Principal',
      'writeOffAmount' => 'Write-off',
      _ => AppText.pdfColAmount,
    };
    return '$label: ${formatCurrency(Money(value))}';
  }
  if (key == 'interestRate' && value is int) {
    return 'Rate: ${formatRate(value)}%/mo';
  }
  final label = switch (key) {
    'principalAmount' => 'Principal',
    'interestRate' => 'Rate',
    'startDate' => 'Start date',
    'endDate' => 'End date',
    'settledDate' => 'Settled date',
    'amount' => AppText.pdfColAmount,
    'notes' => 'Notes',
    'status' => 'Status',
    'items' => 'Items',
    _ => key,
  };
  return '$label: $value';
}

// ============================================================================
// PAYMENT MODAL & SETTLE DIALOG ENGINE CONTROLLERS (D56)
// ============================================================================

@immutable
class PaymentDraftEvaluation {
  const PaymentDraftEvaluation({
    required this.currentFinancials,
    required this.canSubmit,
    this.amountError,
    this.dateError,
    this.noteError,
    this.parsedAmount,
    this.previewNewTotalDue,
    this.previewInterestPaid,
    this.previewPrincipalPaid,
  });

  final Financials currentFinancials;
  final bool canSubmit;
  final String? amountError;
  final String? dateError;
  final String? noteError;
  final Money? parsedAmount;
  final Money? previewNewTotalDue;
  final Money? previewInterestPaid;
  final Money? previewPrincipalPaid;
}

@immutable
class AdvanceDraftEvaluation {
  const AdvanceDraftEvaluation({
    required this.canSubmit,
    this.headroom,
    this.parsedAmount,
    this.amountError,
    this.dateError,
    this.noteError,
    this.currentTotalDue,
    this.previewNewTotalDue,
    this.overLendableBy = Money.zero,
    this.recalculatesPaymentsCount = 0,
  });

  final bool canSubmit;
  final LendableHeadroom? headroom;
  final Money? parsedAmount;
  final String? amountError;
  final String? dateError;
  final String? noteError;
  final Money? currentTotalDue;
  final Money? previewNewTotalDue;
  final Money overLendableBy;
  final int recalculatesPaymentsCount;
}

@immutable
class SettlePreviewData {
  const SettlePreviewData({
    required this.minSettleDate,
    required this.financials,
    required this.hasRefundDue,
    required this.hasUnpaidBalance,
    this.recordPeriod,
  });

  final DateOnly minSettleDate;
  final Financials financials;
  final bool hasRefundDue;
  final bool hasUnpaidBalance;
  final RecordPeriod? recordPeriod;
}

/// Pure engine evaluator & repository gateway for PaymentModal, PaymentDelete, and SettleDialog.
class RecordActionController {
  const RecordActionController(this._ref);

  final Ref _ref;

  PaymentDraftEvaluation evaluatePaymentDraft({
    required LedgerRecord record,
    required DateOnly today,
    required String rawAmountText,
    required bool isRefund,
    required bool amountTouched,
    required DateOnly? paymentDate,
    required String notesText,
  }) {
    final currentFin = calculateRecordFinancials(record, today);
    String? amountError;
    String? dateError;
    String? noteError;

    if (notesText.trim().length > 200) {
      noteError = AppText.errorPaymentNoteTooLong;
    }

    final parsedStatus = parseMoneyInputWithStatus(
      rawAmountText,
      maxPaise: LedgerCaps.maxPaymentPaise,
    );
    final hasExtraDecimals =
        parsedStatus.status == DecimalParseStatus.tooManyDecimals;
    final exceedsMax = parsedStatus.status == DecimalParseStatus.exceedsMax;
    final candidateAmount = exceedsMax
        ? const Money(LedgerCaps.maxPaymentPaise + 1)
        : parsedStatus.money;

    if (paymentDate != null) {
      final dateOnlyCheck = checkPaymentInsert(
        record: record,
        enteredAmount: const Money(1),
        isRefund: false,
        date: paymentDate,
        today: today,
      );
      if (dateOnlyCheck.check == PaymentCheck.beforeStart ||
          dateOnlyCheck.check == PaymentCheck.inFuture) {
        dateError = AppText.paymentCheckMessage(
          dateOnlyCheck,
          startDate: record.startDate,
        );
      }

      if (amountTouched || candidateAmount != null || hasExtraDecimals) {
        final result = checkPaymentInsert(
          record: record,
          enteredAmount: candidateAmount,
          hasExtraDecimals: hasExtraDecimals,
          isRefund: isRefund,
          date: paymentDate,
          today: today,
        );
        if (!result.check.isOk) {
          final msg = AppText.paymentCheckMessage(
            result,
            startDate: record.startDate,
          );
          final isDateErr = result.check == PaymentCheck.beforeStart ||
              result.check == PaymentCheck.inFuture ||
              result.check == PaymentCheck.refundBeforePayment;
          if (isDateErr) {
            dateError = msg;
          } else {
            amountError = msg;
          }
        }
      }
    }

    Money? previewDue;
    Money? previewInt;
    Money? previewPrin;
    final canSubmit = paymentDate != null &&
        parsedStatus.money != null &&
        parsedStatus.money! > Money.zero &&
        amountError == null &&
        dateError == null &&
        noteError == null;

    if (canSubmit) {
      final signedAmount = isRefund ? -parsedStatus.money! : parsedStatus.money!;
      final draft = Payment.draft(
        recordId: record.id,
        amount: signedAmount,
        date: paymentDate,
        paymentId: 'PREVIEW',
      );
      final simulated = record.copyWith(payments: [...record.payments, draft]);
      final reallocated = reallocatePayments(simulated);
      final inserted = reallocated.firstWhere((p) => p.id == draft.id);
      final nextFin = calculateRecordFinancials(
        simulated.copyWith(payments: reallocated),
        today,
      );
      previewDue = nextFin.totalDue;
      previewInt = inserted.interestPaid;
      previewPrin = inserted.principalPaid;
    }

    return PaymentDraftEvaluation(
      currentFinancials: currentFin,
      canSubmit: canSubmit,
      amountError: amountError,
      dateError: dateError,
      noteError: noteError,
      parsedAmount: parsedStatus.money,
      previewNewTotalDue: previewDue,
      previewInterestPaid: previewInt,
      previewPrincipalPaid: previewPrin,
    );
  }

  Future<Payment> addPayment({
    required String recordId,
    required Money amount,
    required bool isRefund,
    required DateOnly date,
    required String? notes,
    required int loadedUpdatedAt,
    required DateOnly today,
  }) async {
    final signedAmount = isRefund ? -amount : amount;
    try {
      return await _ref.read(recordRepositoryProvider).addPayment(
            recordId: recordId,
            amount: signedAmount,
            date: date,
            notes: notes,
            loadedUpdatedAt: loadedUpdatedAt,
            today: today,
          );
    } on StaleRecordException {
      _ref.invalidate(recordByIdProvider(recordId));
      rethrow;
    } on RecordStatusException {
      _ref.invalidate(recordByIdProvider(recordId));
      rethrow;
    }
  }

  PaymentDeleteResult checkPaymentDeleteDryRun({
    required LedgerRecord record,
    required String paymentId,
  }) {
    return checkPaymentDelete(record: record, paymentId: paymentId);
  }

  Future<void> deletePayment({
    required String recordId,
    required String paymentId,
    required int loadedUpdatedAt,
  }) async {
    final container = _ref.container;
    try {
      await _ref.read(recordRepositoryProvider).deletePayment(
            paymentId,
            loadedUpdatedAt: loadedUpdatedAt,
          );
      container.invalidate(recordByIdProvider(recordId));
    } on StaleRecordException {
      container.invalidate(recordByIdProvider(recordId));
      rethrow;
    } on RecordStatusException {
      container.invalidate(recordByIdProvider(recordId));
      rethrow;
    }
  }

  Future<int?> fetchLatestUpdatedAt(String recordId) async {
    final rec =
        await _ref.read(recordRepositoryProvider).getRecordById(recordId);
    return rec?.updatedAt;
  }

  SettlePreviewData computeSettlePreview(
    LedgerRecord record,
    DateOnly settledOn,
  ) {
    final fin = calculateRecordFinancials(record, settledOn);
    return SettlePreviewData(
      minSettleDate: earliestSettleDate(record),
      financials: fin,
      hasRefundDue: fin.overpaymentAmount > Money.zero,
      hasUnpaidBalance: fin.totalDue > Money.zero,
      recordPeriod: getRecordPeriod(record, settledOn),
    );
  }

  AdvanceDraftEvaluation evaluateAdvanceDraft({
    required LedgerRecord record,
    required List<ItemRate> rates,
    required DateOnly today,
    required String rawAmountText,
    required bool amountTouched,
    required DateOnly? advanceDate,
    required String notesText,
  }) {
    final headroom = calculateLendableHeadroom(record, rates, today);
    final currentFin = calculateRecordFinancials(record, today);
    String? amountError;
    String? dateError;
    String? noteError;

    if (notesText.trim().length > 200) {
      noteError = AppText.advanceNoteTooLongError;
    }

    final parsedStatus = parseMoneyInputWithStatus(
      rawAmountText,
      maxPaise: LedgerCaps.maxAdvancePaise,
    );
    final hasExtraDecimals =
        parsedStatus.status == DecimalParseStatus.tooManyDecimals;
    final exceedsMax = parsedStatus.status == DecimalParseStatus.exceedsMax;
    final candidateAmount = exceedsMax
        ? const Money(LedgerCaps.maxAdvancePaise + 1)
        : parsedStatus.money;

    if (advanceDate != null) {
      final dateOnlyCheck = checkAdvanceInsert(
        record: record,
        enteredAmount: const Money(1),
        date: advanceDate,
        today: today,
      );
      if (dateOnlyCheck.check == AdvanceCheck.beforeStart ||
          dateOnlyCheck.check == AdvanceCheck.inFuture ||
          dateOnlyCheck.check == AdvanceCheck.afterEnd) {
        dateError = AppText.advanceCheckMessage(
          dateOnlyCheck,
          startDate: record.startDate,
          endDate: record.endDate,
        );
      }

      if (amountTouched || candidateAmount != null || hasExtraDecimals) {
        final result = checkAdvanceInsert(
          record: record,
          enteredAmount: candidateAmount,
          hasExtraDecimals: hasExtraDecimals,
          date: advanceDate,
          today: today,
        );
        if (!result.check.isOk) {
          final msg = AppText.advanceCheckMessage(
            result,
            startDate: record.startDate,
            endDate: record.endDate,
          );
          final isDateErr = result.check == AdvanceCheck.beforeStart ||
              result.check == AdvanceCheck.inFuture ||
              result.check == AdvanceCheck.afterEnd;
          if (isDateErr) {
            dateError = msg;
          } else {
            amountError = msg;
          }
        }
      }
    }

    Money? previewNewTotalDue;
    var overBy = Money.zero;
    var recalculatesPaymentsCount = 0;

    final canSubmit = advanceDate != null &&
        parsedStatus.money != null &&
        parsedStatus.money! > Money.zero &&
        amountError == null &&
        dateError == null &&
        noteError == null;

    if (canSubmit) {
      final draftAdv = Advance.draft(
        recordId: record.id,
        amount: parsedStatus.money!,
        date: advanceDate,
      );
      final withAdv = record.copyWith(
        advances: [...record.advances, draftAdv],
      );
      final reallocated = reallocatePayments(withAdv);
      final nextFin = calculateRecordFinancials(
        withAdv.copyWith(payments: reallocated),
        today,
      );
      previewNewTotalDue = nextFin.totalDue;
      overBy = overLendableBy(headroom, parsedStatus.money!);
      if (record.payments.any((p) => p.date >= advanceDate)) {
        recalculatesPaymentsCount = record.payments.length;
      }
    }

    return AdvanceDraftEvaluation(
      canSubmit: canSubmit,
      headroom: headroom,
      parsedAmount: parsedStatus.money,
      amountError: amountError,
      dateError: dateError,
      noteError: noteError,
      currentTotalDue: currentFin.totalDue,
      previewNewTotalDue: previewNewTotalDue,
      overLendableBy: overBy,
      recalculatesPaymentsCount: recalculatesPaymentsCount,
    );
  }

  Future<Advance> addAdvance({
    required String recordId,
    required AdvanceDraft draft,
    required int loadedUpdatedAt,
    DateOnly? today,
  }) async {
    try {
      return await _ref.read(recordRepositoryProvider).addAdvance(
            recordId: recordId,
            draft: draft,
            loadedUpdatedAt: loadedUpdatedAt,
            today: today,
          );
    } on StaleRecordException {
      _ref.invalidate(recordByIdProvider(recordId));
      rethrow;
    } on RecordStatusException {
      _ref.invalidate(recordByIdProvider(recordId));
      rethrow;
    }
  }

  ({Money oldTotalDue, Money newTotalDue}) previewDeleteAdvance(
    LedgerRecord record,
    String advanceId,
    DateOnly today,
  ) {
    final oldTotalDue = calculateRecordFinancials(record, today).totalDue;
    final remaining = [
      for (final adv in record.advances)
        if (adv.id != advanceId) adv,
    ];
    final simulated = record.copyWith(advances: remaining);
    final reallocated = reallocatePayments(simulated);
    final newTotalDue = calculateRecordFinancials(
      simulated.copyWith(payments: reallocated),
      today,
    ).totalDue;
    return (oldTotalDue: oldTotalDue, newTotalDue: newTotalDue);
  }

  Future<void> deleteAdvance({
    required String recordId,
    required String advanceId,
    required int loadedUpdatedAt,
  }) async {
    final container = _ref.container;
    try {
      await _ref.read(recordRepositoryProvider).deleteAdvance(
            advanceId,
            loadedUpdatedAt: loadedUpdatedAt,
          );
      container.invalidate(recordByIdProvider(recordId));
    } on StaleRecordException {
      container.invalidate(recordByIdProvider(recordId));
      rethrow;
    } on RecordStatusException {
      container.invalidate(recordByIdProvider(recordId));
      rethrow;
    }
  }

  Future<LedgerRecord> settleRecord({
    required String recordId,
    required DateOnly settledDate,
    required int loadedUpdatedAt,
  }) async {
    try {
      return await _ref.read(recordRepositoryProvider).settleRecord(
            recordId,
            settledDate: settledDate,
            loadedUpdatedAt: loadedUpdatedAt,
          );
    } on StaleRecordException {
      _ref.invalidate(recordByIdProvider(recordId));
      rethrow;
    } on RecordStatusException {
      _ref.invalidate(recordByIdProvider(recordId));
      rethrow;
    }
  }

  Future<String?> exportSettlementReceipt({
    required LedgerRecord record,
    required AppSettings businessInfo,
    required DateOnly generatedDate,
    Borrower? borrower,
    Lender? lender,
  }) {
    return _ref.read(pdfExportServiceProvider).exportSettlementReceipt(
          record: record,
          borrower: borrower,
          lender: lender,
          businessInfo: businessInfo,
          generatedDate: generatedDate,
        );
  }

  Future<bool> openSavedPdf(String filePath) {
    return _ref.read(pdfExportServiceProvider).openSavedPdf(filePath);
  }
}

final recordActionControllerProvider = Provider<RecordActionController>(
  RecordActionController.new,
);

// ============================================================================
// RECORD DETAIL DELETE / REOPEN ACTION NOTIFIER
// ============================================================================

sealed class RecordDeleteAttemptResult {
  const RecordDeleteAttemptResult();
}

class RecordDeleteSuccess extends RecordDeleteAttemptResult {
  const RecordDeleteSuccess();
}

class RecordDeleteNeedsConfirmation extends RecordDeleteAttemptResult {
  const RecordDeleteNeedsConfirmation(this.confirmation);
  final DeleteConfirmationState confirmation;
}

class RecordDeleteFailure extends RecordDeleteAttemptResult {
  const RecordDeleteFailure(this.message, {this.staleOrStatusMismatch = false});
  final String message;
  final bool staleOrStatusMismatch;
}

class RecordDetailActionState {
  const RecordDetailActionState({
    this.isBusy = false,
    this.deleteConfirmation,
    this.errorMessage,
  });

  final bool isBusy;
  final DeleteConfirmationState? deleteConfirmation;
  final String? errorMessage;

  RecordDetailActionState copyWith({
    bool? isBusy,
    DeleteConfirmationState? deleteConfirmation,
    bool clearDeleteConfirmation = false,
    String? errorMessage,
    bool clearError = false,
  }) {
    return RecordDetailActionState(
      isBusy: isBusy ?? this.isBusy,
      deleteConfirmation: clearDeleteConfirmation
          ? null
          : (deleteConfirmation ?? this.deleteConfirmation),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class RecordDetailNotifier extends Notifier<RecordDetailActionState> {
  RecordDetailNotifier(this.recordId);

  final String recordId;

  @override
  RecordDetailActionState build() => const RecordDetailActionState();

  void clearDeleteConfirmation() {
    state = state.copyWith(clearDeleteConfirmation: true);
  }

  Future<RecordDeleteAttemptResult> requestDelete(LedgerRecord record) async {
    final container = ref.container;
    state = state.copyWith(isBusy: true, clearError: true);
    try {
      await ref.read(recordRepositoryProvider).deleteRecord(
            record.id,
            loadedUpdatedAt: record.updatedAt,
          );
      if (!ref.mounted) return const RecordDeleteSuccess();
      state = state.copyWith(isBusy: false, clearDeleteConfirmation: true);
      return const RecordDeleteSuccess();
    } on ItemPledgedException catch (e) {
      final msg = e.toString();
      if (ref.mounted) state = state.copyWith(isBusy: false, errorMessage: msg);
      return RecordDeleteFailure(msg);
    } on RecordLinkedLenderRecordException catch (e) {
      final confirmation = DeleteConfirmationState(
        recordId: record.id,
        linkedCount: e.linkedCount,
        paymentCount: e.paymentCount,
        advanceCount: e.advanceCount,
        displayId: record.transactionId,
      );
      if (ref.mounted) {
        state = state.copyWith(isBusy: false, deleteConfirmation: confirmation);
      }
      return RecordDeleteNeedsConfirmation(confirmation);
    } on StaleRecordException catch (e) {
      container.invalidate(recordByIdProvider(record.id));
      final msg = e.toString();
      if (ref.mounted) state = state.copyWith(isBusy: false, errorMessage: msg);
      return RecordDeleteFailure(msg, staleOrStatusMismatch: true);
    } on Object catch (e) {
      final msg = e.toString();
      if (ref.mounted) state = state.copyWith(isBusy: false, errorMessage: msg);
      return RecordDeleteFailure(msg);
    }
  }

  Future<RecordDeleteAttemptResult> confirmForceDelete(
    LedgerRecord record,
  ) async {
    final container = ref.container;
    state = state.copyWith(isBusy: true, clearError: true);
    try {
      await ref.read(recordRepositoryProvider).forceDeleteRecord(
            record.id,
            loadedUpdatedAt: record.updatedAt,
          );
      if (!ref.mounted) return const RecordDeleteSuccess();
      state = state.copyWith(isBusy: false, clearDeleteConfirmation: true);
      return const RecordDeleteSuccess();
    } on ItemPledgedException catch (e) {
      final msg = e.toString();
      if (ref.mounted) {
        state = state.copyWith(
          isBusy: false,
          clearDeleteConfirmation: true,
          errorMessage: msg,
        );
      }
      return RecordDeleteFailure(msg);
    } on StaleRecordException catch (e) {
      container.invalidate(recordByIdProvider(record.id));
      final msg = e.toString();
      if (ref.mounted) {
        state = state.copyWith(
          isBusy: false,
          clearDeleteConfirmation: true,
          errorMessage: msg,
        );
      }
      return RecordDeleteFailure(msg, staleOrStatusMismatch: true);
    } on Object catch (e) {
      final msg = e.toString();
      if (ref.mounted) {
        state = state.copyWith(
          isBusy: false,
          clearDeleteConfirmation: true,
          errorMessage: msg,
        );
      }
      return RecordDeleteFailure(msg);
    }
  }

  Future<String?> reopen(LedgerRecord record) async {
    final container = ref.container;
    state = state.copyWith(isBusy: true, clearError: true);
    try {
      await ref.read(recordRepositoryProvider).reopenRecord(
            record.id,
            loadedUpdatedAt: record.updatedAt,
          );
      container.invalidate(recordByIdProvider(record.id));
      if (ref.mounted) state = state.copyWith(isBusy: false);
      return null;
    } on StaleRecordException catch (e) {
      container.invalidate(recordByIdProvider(record.id));
      if (ref.mounted) state = state.copyWith(isBusy: false);
      return e.toString();
    } on RecordStatusException catch (e) {
      container.invalidate(recordByIdProvider(record.id));
      if (ref.mounted) state = state.copyWith(isBusy: false);
      return e.toString();
    } on ItemPledgedException catch (e) {
      if (ref.mounted) state = state.copyWith(isBusy: false);
      return e.toString();
    } on Object catch (e) {
      if (ref.mounted) state = state.copyWith(isBusy: false);
      return e.toString();
    }
  }
}

final recordDetailNotifierProvider = NotifierProvider.autoDispose
    .family<RecordDetailNotifier, RecordDetailActionState, String>(
  RecordDetailNotifier.new,
);
