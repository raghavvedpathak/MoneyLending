import '../domain/advance.dart';
import '../domain/app_settings.dart';
import '../domain/date_only.dart';
import '../domain/enums.dart';
import '../domain/exceptions.dart';
import '../domain/ledger_item.dart';
import '../domain/ledger_record.dart';
import '../domain/party.dart';
import '../domain/period.dart';
import '../domain/record_type.dart';
import '../domain/reports.dart';
import '../engine/ledger_engine.dart';
import '../format/format.dart';
import '../ui/app_text.dart';

/// Shared business header displayed at the top of every PDF (R66-5, FIX-TIMESTAMP-PDF-1).
class PdfBusinessHeaderViewModel {
  final String shopName;
  final String phone;
  final String address;
  final String generatedDate;

  const PdfBusinessHeaderViewModel({
    required this.shopName,
    required this.phone,
    required this.address,
    required this.generatedDate,
  });
}

class PdfLabelValueLine {
  final String label;
  final String value;

  const PdfLabelValueLine(this.label, this.value);
}

class PdfPartyInfoBlockViewModel {
  final String title;
  final List<PdfLabelValueLine> lines;

  const PdfPartyInfoBlockViewModel({
    required this.title,
    required this.lines,
  });
}

class PdfItemRowViewModel {
  final String name;
  final String category;
  final String details;
  final String? description;

  const PdfItemRowViewModel({
    required this.name,
    required this.category,
    required this.details,
    this.description,
  });
}

class PdfAdvanceRowViewModel {
  final String advanceId;
  final String date;
  final String amount;
  final String? periodLine;

  const PdfAdvanceRowViewModel({
    required this.advanceId,
    required this.date,
    required this.amount,
    this.periodLine,
  });
}

class PdfPaymentRowViewModel {
  final String date;
  final String paymentId;
  final String amount;
  final String interestPortion;
  final String principalPortion;

  const PdfPaymentRowViewModel({
    required this.date,
    required this.paymentId,
    required this.amount,
    required this.interestPortion,
    required this.principalPortion,
  });
}

class PdfStatementRecordViewModel {
  final String transactionId;
  final String dateLabel;
  final String startDate;
  final String? endDate;
  final String? settledDate;
  final String? periodLine;
  final String? chargedMonthsLine;
  final String? openingAmount;
  final String principalLabel;
  final String principal;
  final String interestRate;
  final String interestLabel;
  final String interestAccrued;
  final String receivedLabel;
  final String amountReceived;
  final String totalDueLabel;
  final String totalDue;
  final String? writtenOffAmount;
  final List<PdfAdvanceRowViewModel> advances;
  final List<PdfItemRowViewModel> items;
  final List<PdfPaymentRowViewModel> payments;

  const PdfStatementRecordViewModel({
    required this.transactionId,
    required this.dateLabel,
    required this.startDate,
    this.endDate,
    this.settledDate,
    this.periodLine,
    this.chargedMonthsLine,
    this.openingAmount,
    required this.principalLabel,
    required this.principal,
    required this.interestRate,
    required this.interestLabel,
    required this.interestAccrued,
    required this.receivedLabel,
    required this.amountReceived,
    required this.totalDueLabel,
    required this.totalDue,
    this.writtenOffAmount,
    this.advances = const [],
    required this.items,
    required this.payments,
  });
}

class PdfStatementFooterViewModel {
  final int activeRecordCount;
  final String amountLabel;
  final String totalPrincipal;
  final String interestLabel;
  final String totalInterest;
  final String totalDueLabel;
  final String totalDue;

  const PdfStatementFooterViewModel({
    required this.activeRecordCount,
    required this.amountLabel,
    required this.totalPrincipal,
    required this.interestLabel,
    required this.totalInterest,
    required this.totalDueLabel,
    required this.totalDue,
  });
}

class PartyStatementViewModel {
  final String documentTitle;
  final PdfBusinessHeaderViewModel businessHeader;
  final PdfPartyInfoBlockViewModel partyInfo;
  final List<PdfStatementRecordViewModel> activeRecords;
  final List<PdfStatementRecordViewModel> settledRecords;
  final PdfStatementFooterViewModel summaryFooter;

  const PartyStatementViewModel({
    required this.documentTitle,
    required this.businessHeader,
    required this.partyInfo,
    required this.activeRecords,
    required this.settledRecords,
    required this.summaryFooter,
  });
}

class AllBorrowersRowViewModel {
  final String borrowerName;
  final String borrowerId;
  final int activeRecords;
  final String totalPrincipalLent;
  final String totalInterestAccrued;
  final String totalDueToYou;
  final String overdueFlag;

  const AllBorrowersRowViewModel({
    required this.borrowerName,
    required this.borrowerId,
    required this.activeRecords,
    required this.totalPrincipalLent,
    required this.totalInterestAccrued,
    required this.totalDueToYou,
    required this.overdueFlag,
  });
}

class AllBorrowersReportViewModel {
  final String documentTitle;
  final PdfBusinessHeaderViewModel businessHeader;
  final List<AllBorrowersRowViewModel> rows;
  final AllBorrowersRowViewModel grandTotalRow;
  final int partyCount;
  final int totalActiveRecords;

  const AllBorrowersReportViewModel({
    required this.documentTitle,
    required this.businessHeader,
    required this.rows,
    required this.grandTotalRow,
    required this.partyCount,
    required this.totalActiveRecords,
  });
}

class AllLendersRowViewModel {
  final String lenderName;
  final String lenderId;
  final String lenderType;
  final int activeRecords;
  final String totalPrincipalBorrowed;
  final String totalInterestPayable;
  final String totalDueToLender;
  final String overdueFlag;

  const AllLendersRowViewModel({
    required this.lenderName,
    required this.lenderId,
    required this.lenderType,
    required this.activeRecords,
    required this.totalPrincipalBorrowed,
    required this.totalInterestPayable,
    required this.totalDueToLender,
    required this.overdueFlag,
  });
}

class AllLendersReportViewModel {
  final String documentTitle;
  final PdfBusinessHeaderViewModel businessHeader;
  final List<AllLendersRowViewModel> rows;
  final AllLendersRowViewModel grandTotalRow;
  final int partyCount;
  final int totalActiveRecords;

  const AllLendersReportViewModel({
    required this.documentTitle,
    required this.businessHeader,
    required this.rows,
    required this.grandTotalRow,
    required this.partyCount,
    required this.totalActiveRecords,
  });
}

PdfBusinessHeaderViewModel _buildBusinessHeader(
  AppSettings businessInfo,
  DateOnly today,
) {
  return PdfBusinessHeaderViewModel(
    shopName: AppText.displayOptionalValue(businessInfo.name),
    phone: AppText.displayOptionalValue(businessInfo.phone),
    address: AppText.displayOptionalValue(businessInfo.address),
    generatedDate: formatDate(today),
  );
}

List<PdfStatementRecordViewModel> _buildStatementRecords(
  List<LedgerRecord> records,
  RecordType type,
  DateOnly today,
) {
  final labels = RecordLabels.forType(type);
  final sorted = List<LedgerRecord>.from(records)
    ..sort((a, b) {
      final dateCmp = a.startDate.compareTo(b.startDate);
      if (dateCmp != 0) return dateCmp;
      return parseNumericSequenceFromId(a.transactionId)
          .compareTo(parseNumericSequenceFromId(b.transactionId));
    });

  return [
    for (final rec in sorted)
      _buildSingleStatementRecord(rec, labels, today),
  ];
}

/// Orders collateral items by `sortOrder ASC` while preserving input order on ties (D75).
List<LedgerItem> _orderedItemsForPdf(List<LedgerItem> items) {
  if (items.length <= 1) return items;
  final pairs = [
    for (var i = 0; i < items.length; i++) (index: i, item: items[i]),
  ]..sort((a, b) {
      final cmp = a.item.sortOrder.compareTo(b.item.sortOrder);
      return cmp != 0 ? cmp : a.index.compareTo(b.index);
    });
  return [for (final p in pairs) p.item];
}

PdfStatementRecordViewModel _buildSingleStatementRecord(
  LedgerRecord rec,
  RecordLabels labels,
  DateOnly today,
) {
  final summary = computeFinancialsSummary(rec, today);
  final fin = summary.financials;
  final rp = getRecordPeriod(rec, today);
  final advPeriodById = {
    for (final ap in rp?.advances ?? const <AdvancePeriodRow>[])
      ap.advanceId: ap,
  };
  final sortedAdvances = List<Advance>.from(rec.advances)
    ..sort((a, b) {
      final dateCmp = a.date.compareTo(b.date);
      if (dateCmp != 0) return dateCmp;
      return parseNumericSequenceFromId(a.advanceId)
          .compareTo(parseNumericSequenceFromId(b.advanceId));
    });
  final sortedPayments = List.of(rec.payments)
    ..sort((a, b) {
      final dateCmp = a.date.compareTo(b.date);
      if (dateCmp != 0) return dateCmp;
      return parseNumericSequenceFromId(a.paymentId)
          .compareTo(parseNumericSequenceFromId(b.paymentId));
    });

  return PdfStatementRecordViewModel(
    transactionId: rec.transactionId,
    dateLabel: labels.dateLabel,
    startDate: formatDate(rec.startDate),
    endDate: rec.endDate != null ? formatDate(rec.endDate!) : null,
    settledDate: rec.settledDate != null ? formatDate(rec.settledDate!) : null,
    periodLine: rp != null
        ? AppText.formatPeriodLine(rp.opening, hasAdvances: rp.hasAdvances)
        : null,
    chargedMonthsLine:
        rp != null ? AppText.formatInterestChargedFor(rp.openingHalfMonths) : null,
    openingAmount:
        rec.advances.isNotEmpty ? formatCurrency(rec.principalAmount) : null,
    principalLabel: labels.amountLabel,
    principal: formatCurrency(summary.totalPrincipal),
    interestRate:
        '${formatRate(rec.interestRate)}${AppText.pdfRatePerMonthSuffix}',
    interestLabel: labels.interestLabel,
    interestAccrued: formatCurrency(fin.totalInterest),
    receivedLabel: labels.receivedLabel,
    amountReceived: formatCurrency(fin.totalPaid),
    totalDueLabel: labels.totalDueLabel,
    totalDue: formatCurrency(fin.totalDue),
    writtenOffAmount:
        rec.status == RecordStatus.settled ? formatCurrency(fin.totalDue) : null,
    advances: [
      for (final adv in sortedAdvances)
        () {
          final ap = advPeriodById[adv.advanceId];
          return PdfAdvanceRowViewModel(
            advanceId: adv.advanceId,
            date: formatDate(adv.date),
            amount: formatCurrency(adv.amount),
            periodLine: ap != null
                ? AppText.formatAdvancePeriodLine(ap.period, ap.halfMonths)
                : null,
          );
        }(),
    ],
    items: [
      for (final item in _orderedItemsForPdf(rec.items))
        PdfItemRowViewModel(
          name: item.name,
          category: item.itemCategory,
          details:
              '${formatWeight(item.weightMg)} g · ${formatRate(item.purityBp)}% · ${formatCurrency(item.itemValue)}',
          description:
              (item.description != null && item.description!.trim().isNotEmpty)
                  ? item.description!.trim()
                  : null,
        ),
    ],
    payments: [
      for (final p in sortedPayments)
        PdfPaymentRowViewModel(
          date: formatDate(p.date),
          paymentId: p.paymentId,
          amount: formatCurrency(p.amount),
          interestPortion: formatCurrency(p.interestPaid),
          principalPortion: formatCurrency(p.principalPaid),
        ),
    ],
  );
}

/// Builds a pure, fully formatted ViewModel for a single Borrower statement (R63-10, R66-5).
PartyStatementViewModel buildBorrowerStatementViewModel(
  Borrower borrower,
  List<LedgerRecord> records,
  AppSettings businessInfo,
  DateOnly today,
) {
  final partyRecords = records
      .where((r) => r.type == RecordType.borrower && r.borrowerId == borrower.id)
      .toList();

  final activeRaw =
      partyRecords.where((r) => r.status == RecordStatus.active).toList();
  final settledRaw =
      partyRecords.where((r) => r.status == RecordStatus.settled).toList();

  final labels = RecordLabels.forType(RecordType.borrower);
  final reports = getBorrowerReports(partyRecords, today);
  final BorrowerReport summaryRow = reports.isNotEmpty
      ? reports.first
      : BorrowerReport(
          borrowerId: borrower.id,
          displayId: borrower.displayId,
          name: borrower.name,
          phone: borrower.phone ?? '',
          activeRecordCount: 0,
          totalPrincipalLent: Money.zero,
          totalInterestAccrued: Money.zero,
          totalPaid: Money.zero,
          totalDue: Money.zero,
        );

  return PartyStatementViewModel(
    documentTitle: AppText.pdfBorrowerStatementTitle,
    businessHeader: _buildBusinessHeader(businessInfo, today),
    partyInfo: PdfPartyInfoBlockViewModel(
      title: AppText.pdfBorrowerInfoTitle,
      lines: [
        PdfLabelValueLine(AppText.pdfNameLabel, borrower.name),
        PdfLabelValueLine(
          AppText.pdfPhoneLabel,
          AppText.displayOptionalValue(borrower.phone),
        ),
        PdfLabelValueLine(
          AppText.pdfAddressLabel,
          AppText.displayOptionalValue(borrower.address),
        ),
        PdfLabelValueLine(AppText.pdfBorrowerIdLabel, borrower.displayId),
      ],
    ),
    activeRecords:
        _buildStatementRecords(activeRaw, RecordType.borrower, today),
    settledRecords:
        _buildStatementRecords(settledRaw, RecordType.borrower, today),
    summaryFooter: PdfStatementFooterViewModel(
      activeRecordCount: summaryRow.activeRecordCount,
      amountLabel: labels.amountLabel,
      totalPrincipal: formatCurrency(summaryRow.totalPrincipalLent),
      interestLabel: labels.interestLabel,
      totalInterest: formatCurrency(summaryRow.totalInterestAccrued),
      totalDueLabel: labels.totalDueLabel,
      totalDue: formatCurrency(summaryRow.totalDue),
    ),
  );
}

/// Builds a pure, fully formatted ViewModel for a single Lender statement (R63-10, R66-5).
PartyStatementViewModel buildLenderStatementViewModel(
  Lender lender,
  List<LedgerRecord> records,
  AppSettings businessInfo,
  DateOnly today,
) {
  final partyRecords = records
      .where((r) => r.type == RecordType.lender && r.lenderId == lender.id)
      .toList();

  final activeRaw =
      partyRecords.where((r) => r.status == RecordStatus.active).toList();
  final settledRaw =
      partyRecords.where((r) => r.status == RecordStatus.settled).toList();

  final labels = RecordLabels.forType(RecordType.lender);
  final reports = getLenderReports(partyRecords, today);
  final LenderReport summaryRow = reports.isNotEmpty
      ? reports.first
      : LenderReport(
          lenderId: lender.id,
          displayId: lender.displayId,
          name: lender.name,
          phone: lender.phone ?? '',
          activeRecordCount: 0,
          totalPrincipalBorrowed: Money.zero,
          totalInterestPayable: Money.zero,
          totalPaid: Money.zero,
          totalDueToLender: Money.zero,
        );

  final typeText = lender.lenderType == LenderType.institution
      ? AppText.lenderTypeInstitution
      : AppText.lenderTypeIndividual;

  final contactLine = lender.lenderType == LenderType.institution
      ? PdfLabelValueLine(
          AppText.pdfInstitutionDetailsLabel,
          AppText.displayOptionalValue(lender.institutionDetails),
        )
      : PdfLabelValueLine(
          AppText.pdfPhoneLabel,
          AppText.displayOptionalValue(lender.phone),
        );

  return PartyStatementViewModel(
    documentTitle: AppText.pdfLenderStatementTitle,
    businessHeader: _buildBusinessHeader(businessInfo, today),
    partyInfo: PdfPartyInfoBlockViewModel(
      title: AppText.pdfLenderInfoTitle,
      lines: [
        PdfLabelValueLine(AppText.pdfNameLabel, lender.name),
        PdfLabelValueLine(AppText.pdfLenderTypeLabel, typeText),
        contactLine,
        PdfLabelValueLine(AppText.pdfLenderIdLabel, lender.displayId),
      ],
    ),
    activeRecords: _buildStatementRecords(activeRaw, RecordType.lender, today),
    settledRecords:
        _buildStatementRecords(settledRaw, RecordType.lender, today),
    summaryFooter: PdfStatementFooterViewModel(
      activeRecordCount: summaryRow.activeRecordCount,
      amountLabel: labels.amountLabel,
      totalPrincipal: formatCurrency(summaryRow.totalPrincipalBorrowed),
      interestLabel: labels.interestLabel,
      totalInterest: formatCurrency(summaryRow.totalInterestPayable),
      totalDueLabel: labels.totalDueLabel,
      totalDue: formatCurrency(summaryRow.totalDueToLender),
    ),
  );
}

/// Builds a pure, fully formatted ViewModel for All Borrowers PDF report (R66-5).
AllBorrowersReportViewModel buildAllBorrowersReportViewModel(
  List<Borrower> borrowers,
  List<LedgerRecord> records,
  Set<String> overdueRecordIds,
  AppSettings businessInfo,
  DateOnly today,
) {
  final byId = <String, Borrower>{
    for (final b in borrowers) b.id: b,
  };
  final rawReports = getBorrowerReports(
    records,
    today,
    overdueRecordIds: overdueRecordIds,
  );
  final enriched = [
    for (final r in rawReports)
      BorrowerReport(
        borrowerId: r.borrowerId,
        displayId: byId[r.borrowerId]?.displayId ?? r.displayId,
        name: byId[r.borrowerId]?.name ?? r.name,
        phone: byId[r.borrowerId]?.phone ?? r.phone,
        activeRecordCount: r.activeRecordCount,
        totalPrincipalLent: r.totalPrincipalLent,
        totalInterestAccrued: r.totalInterestAccrued,
        totalPaid: r.totalPaid,
        totalDue: r.totalDue,
        isOverdue: r.isOverdue,
      ),
  ]..sort((a, b) {
      final cmpDue = b.totalDue.paise.compareTo(a.totalDue.paise);
      if (cmpDue != 0) return cmpDue;
      final cmpName = a.name.toLowerCase().compareTo(b.name.toLowerCase());
      if (cmpName != 0) return cmpName;
      return a.displayId.compareTo(b.displayId);
    });

  final dash = getDashboard(records, today);

  final rows = [
    for (final r in enriched)
      AllBorrowersRowViewModel(
        borrowerName: r.name,
        borrowerId: r.displayId,
        activeRecords: r.activeRecordCount,
        totalPrincipalLent: formatCurrency(r.totalPrincipalLent),
        totalInterestAccrued: formatCurrency(r.totalInterestAccrued),
        totalDueToYou: formatCurrency(r.totalDue),
        overdueFlag:
            r.isOverdue ? AppText.pdfOverdueYes : AppText.emptyValueDash,
      ),
  ];

  final grandTotalRow = AllBorrowersRowViewModel(
    borrowerName: AppText.pdfGrandTotalLabel,
    borrowerId: AppText.emptyValueDash,
    activeRecords: dash.activeBorrowerCount,
    totalPrincipalLent: formatCurrency(dash.totalPrincipalLent),
    totalInterestAccrued: formatCurrency(dash.totalInterestAccruedBorrowers),
    totalDueToYou: formatCurrency(dash.totalDueBorrowers),
    overdueFlag: AppText.emptyValueDash,
  );

  return AllBorrowersReportViewModel(
    documentTitle: AppText.pdfAllBorrowersReportTitle,
    businessHeader: _buildBusinessHeader(businessInfo, today),
    rows: rows,
    grandTotalRow: grandTotalRow,
    partyCount: rows.length,
    totalActiveRecords: dash.activeBorrowerCount,
  );
}

/// Builds a pure, fully formatted ViewModel for All Lenders PDF report (R66-5, R66-13).
AllLendersReportViewModel buildAllLendersReportViewModel(
  List<Lender> lenders,
  List<LedgerRecord> records,
  Set<String> overdueRecordIds,
  AppSettings businessInfo,
  DateOnly today,
) {
  final byId = <String, Lender>{
    for (final l in lenders) l.id: l,
  };
  final rawReports = getLenderReports(
    records,
    today,
    overdueRecordIds: overdueRecordIds,
  );

  final enriched = [
    for (final r in rawReports)
      (
        report: LenderReport(
          lenderId: r.lenderId,
          displayId: byId[r.lenderId]?.displayId ?? r.displayId,
          name: byId[r.lenderId]?.name ?? r.name,
          phone: byId[r.lenderId]?.phone ?? r.phone,
          activeRecordCount: r.activeRecordCount,
          totalPrincipalBorrowed: r.totalPrincipalBorrowed,
          totalInterestPayable: r.totalInterestPayable,
          totalPaid: r.totalPaid,
          totalDueToLender: r.totalDueToLender,
          isOverdue: r.isOverdue,
        ),
        lenderType: byId[r.lenderId]?.lenderType ?? LenderType.individual,
      ),
  ]..sort((a, b) {
      final cmpDue = b.report.totalDueToLender.paise
          .compareTo(a.report.totalDueToLender.paise);
      if (cmpDue != 0) return cmpDue;
      final cmpName =
          a.report.name.toLowerCase().compareTo(b.report.name.toLowerCase());
      if (cmpName != 0) return cmpName;
      return a.report.displayId.compareTo(b.report.displayId);
    });

  final dash = getDashboard(records, today);

  final rows = [
    for (final entry in enriched)
      AllLendersRowViewModel(
        lenderName: entry.report.name,
        lenderId: entry.report.displayId,
        lenderType: entry.lenderType == LenderType.institution
            ? AppText.lenderTypeInstitution
            : AppText.lenderTypeIndividual,
        activeRecords: entry.report.activeRecordCount,
        totalPrincipalBorrowed:
            formatCurrency(entry.report.totalPrincipalBorrowed),
        totalInterestPayable: formatCurrency(entry.report.totalInterestPayable),
        totalDueToLender: formatCurrency(entry.report.totalDueToLender),
        overdueFlag: entry.report.isOverdue
            ? AppText.pdfOverdueYes
            : AppText.emptyValueDash,
      ),
  ];

  final grandTotalRow = AllLendersRowViewModel(
    lenderName: AppText.pdfGrandTotalLabel,
    lenderId: AppText.emptyValueDash,
    lenderType: AppText.emptyValueDash,
    activeRecords: dash.activeLenderCount,
    totalPrincipalBorrowed: formatCurrency(dash.totalPrincipalBorrowed),
    totalInterestPayable: formatCurrency(dash.totalInterestPayableLenders),
    totalDueToLender: formatCurrency(dash.totalDueLenders),
    overdueFlag: AppText.emptyValueDash,
  );

  return AllLendersReportViewModel(
    documentTitle: AppText.pdfAllLendersReportTitle,
    businessHeader: _buildBusinessHeader(businessInfo, today),
    rows: rows,
    grandTotalRow: grandTotalRow,
    partyCount: rows.length,
    totalActiveRecords: dash.activeLenderCount,
  );
}

class PdfReceiptItemRowViewModel {
  const PdfReceiptItemRowViewModel({
    required this.index,
    required this.description,
    required this.category,
    required this.weight,
    required this.purity,
  });

  final int index;
  final String description;
  final String category;
  final String weight;
  final String purity;
}

/// Pure, fully formatted ViewModel for the D70 Settlement and Collateral Return Receipt.
/// Reads `calculateRecordFinancials(record, today)` directly (recomputing nothing).
class SettlementReceiptViewModel {
  const SettlementReceiptViewModel({
    required this.documentTitle,
    required this.businessHeader,
    required this.partyInfo,
    required this.transactionId,
    required this.startDateLabel,
    required this.startDate,
    required this.settledOnLabel,
    required this.settledOnDate,
    this.periodLine,
    this.chargedMonthsLine,
    this.openingAmountValue,
    this.advances = const [],
    required this.amountLabel,
    required this.amountValue,
    required this.interestLabel,
    required this.interestValue,
    required this.receivedLabel,
    required this.receivedValue,
    this.writtenOffLabel,
    this.writtenOffValue,
    required this.items,
    required this.declaration,
    required this.partySignatureLabel,
    required this.partyPrintedName,
    required this.businessSignatureLabel,
    required this.businessPrintedName,
  });

  final String documentTitle;
  final PdfBusinessHeaderViewModel businessHeader;
  final PdfPartyInfoBlockViewModel partyInfo;
  final String transactionId;
  final String startDateLabel;
  final String startDate;
  final String settledOnLabel;
  final String settledOnDate;
  final String? periodLine;
  final String? chargedMonthsLine;
  final String? openingAmountValue;
  final List<PdfAdvanceRowViewModel> advances;
  final String amountLabel;
  final String amountValue;
  final String interestLabel;
  final String interestValue;
  final String receivedLabel;
  final String receivedValue;
  final String? writtenOffLabel;
  final String? writtenOffValue;
  final List<PdfReceiptItemRowViewModel> items;
  final String declaration;
  final String partySignatureLabel;
  final String partyPrintedName;
  final String businessSignatureLabel;
  final String businessPrintedName;
}

/// Builds a pure, fully formatted ViewModel for one SETTLED record's receipt (D70).
/// Throws [RecordStatusException] if [record] is not SETTLED.
SettlementReceiptViewModel buildSettlementReceiptViewModel({
  required LedgerRecord record,
  required AppSettings businessInfo,
  required DateOnly today,
  Borrower? borrower,
  Lender? lender,
  List<LedgerItem>? items,
}) {
  if (record.status != RecordStatus.settled) {
    throw RecordStatusException(
      recordId: record.id,
      expectedStatus: RecordStatus.settled.name,
      actualStatus: record.status.name,
    );
  }

  final isBorrower = record.type == RecordType.borrower;
  final labels = RecordLabels.forType(record.type);
  final summary = computeFinancialsSummary(record, today);
  final fin = summary.financials;
  final rp = getRecordPeriod(record, today);
  final advPeriodById = {
    for (final ap in rp?.advances ?? const <AdvancePeriodRow>[])
      ap.advanceId: ap,
  };
  final sortedAdvances = List<Advance>.from(record.advances)
    ..sort((a, b) {
      final dateCmp = a.date.compareTo(b.date);
      if (dateCmp != 0) return dateCmp;
      return parseNumericSequenceFromId(a.advanceId)
          .compareTo(parseNumericSequenceFromId(b.advanceId));
    });
  final receiptItems = _orderedItemsForPdf(items ?? record.items);

  final String partyName;
  final String partyDisplayId;
  final PdfPartyInfoBlockViewModel partyInfo;

  if (isBorrower) {
    partyName = borrower?.name ?? AppText.emptyValueDash;
    partyDisplayId = borrower?.displayId ?? AppText.emptyValueDash;
    partyInfo = PdfPartyInfoBlockViewModel(
      title: AppText.pdfBorrowerInfoTitle,
      lines: [
        PdfLabelValueLine(AppText.pdfNameLabel, partyName),
        PdfLabelValueLine(
          AppText.pdfPhoneLabel,
          AppText.displayOptionalValue(borrower?.phone),
        ),
        PdfLabelValueLine(
          AppText.pdfAddressLabel,
          AppText.displayOptionalValue(borrower?.address),
        ),
        PdfLabelValueLine(AppText.pdfBorrowerIdLabel, partyDisplayId),
      ],
    );
  } else {
    partyName = lender?.name ?? AppText.emptyValueDash;
    partyDisplayId = lender?.displayId ?? AppText.emptyValueDash;
    final typeText = lender?.lenderType == LenderType.institution
        ? AppText.lenderTypeInstitution
        : AppText.lenderTypeIndividual;
    final contactLine = lender?.lenderType == LenderType.institution
        ? PdfLabelValueLine(
            AppText.pdfInstitutionDetailsLabel,
            AppText.displayOptionalValue(lender?.institutionDetails),
          )
        : PdfLabelValueLine(
            AppText.pdfPhoneLabel,
            AppText.displayOptionalValue(lender?.phone),
          );
    partyInfo = PdfPartyInfoBlockViewModel(
      title: AppText.pdfLenderInfoTitle,
      lines: [
        PdfLabelValueLine(AppText.pdfNameLabel, partyName),
        PdfLabelValueLine(AppText.pdfLenderTypeLabel, typeText),
        contactLine,
        PdfLabelValueLine(AppText.pdfLenderIdLabel, partyDisplayId),
      ],
    );
  }

  final itemRows = <PdfReceiptItemRowViewModel>[];
  for (var i = 0; i < receiptItems.length; i++) {
    final item = receiptItems[i];
    final extraDesc = item.description?.trim();
    final desc = (extraDesc != null && extraDesc.isNotEmpty)
        ? '${item.name} — $extraDesc'
        : item.name;
    itemRows.add(
      PdfReceiptItemRowViewModel(
        index: i + 1,
        description: desc,
        category: item.itemCategory,
        weight: '${formatWeight(item.weightMg)} g',
        purity: '${formatRate(item.purityBp)}%',
      ),
    );
  }

  final businessName = businessInfo.name.trim().isEmpty
      ? AppText.appName
      : businessInfo.name.trim();

  final hasWriteOff = fin.totalDue > Money.zero;

  return SettlementReceiptViewModel(
    documentTitle: isBorrower
        ? AppText.pdfBorrowerReceiptTitle
        : AppText.pdfLenderReceiptTitle,
    businessHeader: _buildBusinessHeader(businessInfo, today),
    partyInfo: partyInfo,
    transactionId: record.transactionId,
    startDateLabel: labels.dateLabel,
    startDate: formatDate(record.startDate),
    settledOnLabel: AppText.pdfSettledOnLabel,
    settledOnDate: record.settledDate != null
        ? formatDate(record.settledDate!)
        : AppText.emptyValueDash,
    periodLine: rp != null
        ? AppText.formatPeriodLine(rp.opening, hasAdvances: rp.hasAdvances)
        : null,
    chargedMonthsLine:
        rp != null ? AppText.formatInterestChargedFor(rp.openingHalfMonths) : null,
    openingAmountValue:
        record.advances.isNotEmpty ? formatCurrency(record.principalAmount) : null,
    advances: [
      for (final adv in sortedAdvances)
        () {
          final ap = advPeriodById[adv.advanceId];
          return PdfAdvanceRowViewModel(
            advanceId: adv.advanceId,
            date: formatDate(adv.date),
            amount: formatCurrency(adv.amount),
            periodLine: ap != null
                ? AppText.formatAdvancePeriodLine(ap.period, ap.halfMonths)
                : null,
          );
        }(),
    ],
    amountLabel: labels.amountLabel,
    amountValue: formatCurrency(summary.totalPrincipal),
    interestLabel: labels.interestLabel,
    interestValue: formatCurrency(fin.totalInterest),
    receivedLabel: labels.receivedLabel,
    receivedValue: formatCurrency(fin.totalPaid),
    writtenOffLabel: hasWriteOff ? AppText.badgeWrittenOffAtSettlement : null,
    writtenOffValue: hasWriteOff ? formatCurrency(fin.totalDue) : null,
    items: itemRows,
    declaration: AppText.formatSettlementReceiptDeclaration(
      recordType: record.type,
      partyName: partyName,
      partyDisplayId: partyDisplayId,
      transactionId: record.transactionId,
      businessName: businessName,
      hasItems: itemRows.isNotEmpty,
    ),
    partySignatureLabel:
        isBorrower ? AppText.pdfSignatureBorrower : AppText.pdfSignatureLender,
    partyPrintedName: partyName,
    businessSignatureLabel: AppText.formatPdfAuthorisedSignature(businessName),
    businessPrintedName: businessName,
  );
}
