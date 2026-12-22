import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../clock/clock.dart';
import '../domain/app_settings.dart';
import '../domain/date_only.dart';
import '../domain/ledger_item.dart';
import '../domain/ledger_record.dart';
import '../domain/party.dart';
import '../ui/app_text.dart';
import 'pdf_fonts.dart';
import 'pdf_generator.dart';
import 'pdf_view_models.dart';

/// Isolate-safe payload for [generateBorrowerStatementInIsolate].
class BorrowerStatementPdfJob {
  final Borrower borrower;
  final List<LedgerRecord> records;
  final AppSettings businessInfo;
  final PdfFonts fonts;
  final DateOnly generatedDate;

  const BorrowerStatementPdfJob({
    required this.borrower,
    required this.records,
    required this.businessInfo,
    required this.fonts,
    required this.generatedDate,
  });
}

/// Isolate-safe payload for [generateLenderStatementInIsolate].
class LenderStatementPdfJob {
  final Lender lender;
  final List<LedgerRecord> records;
  final AppSettings businessInfo;
  final PdfFonts fonts;
  final DateOnly generatedDate;

  const LenderStatementPdfJob({
    required this.lender,
    required this.records,
    required this.businessInfo,
    required this.fonts,
    required this.generatedDate,
  });
}

/// Isolate-safe payload for [generateAllBorrowersReportInIsolate].
class AllBorrowersPdfJob {
  final List<Borrower> borrowers;
  final List<LedgerRecord> records;
  final Set<String> overdueRecordIds;
  final AppSettings businessInfo;
  final PdfFonts fonts;
  final DateOnly generatedDate;

  const AllBorrowersPdfJob({
    required this.borrowers,
    required this.records,
    required this.overdueRecordIds,
    required this.businessInfo,
    required this.fonts,
    required this.generatedDate,
  });
}

/// Isolate-safe payload for [generateAllLendersReportInIsolate].
class AllLendersPdfJob {
  final List<Lender> lenders;
  final List<LedgerRecord> records;
  final Set<String> overdueRecordIds;
  final AppSettings businessInfo;
  final PdfFonts fonts;
  final DateOnly generatedDate;

  const AllLendersPdfJob({
    required this.lenders,
    required this.records,
    required this.overdueRecordIds,
    required this.businessInfo,
    required this.fonts,
    required this.generatedDate,
  });
}

/// Top-level `compute()` entrypoint for single borrower statement PDF.
Future<Uint8List> generateBorrowerStatementInIsolate(
  BorrowerStatementPdfJob job,
) {
  return const PackagePdfGenerator().generateBorrowerStatement(
    job.borrower,
    job.records,
    job.businessInfo,
    job.fonts,
    generatedDate: job.generatedDate,
  );
}

/// Top-level `compute()` entrypoint for single lender statement PDF.
Future<Uint8List> generateLenderStatementInIsolate(
  LenderStatementPdfJob job,
) {
  return const PackagePdfGenerator().generateLenderStatement(
    job.lender,
    job.records,
    job.businessInfo,
    job.fonts,
    generatedDate: job.generatedDate,
  );
}

/// Top-level `compute()` entrypoint for All Borrowers PDF report.
Future<Uint8List> generateAllBorrowersReportInIsolate(
  AllBorrowersPdfJob job,
) {
  return const PackagePdfGenerator().generateAllBorrowersReport(
    job.borrowers,
    job.records,
    job.overdueRecordIds,
    job.businessInfo,
    job.fonts,
    generatedDate: job.generatedDate,
  );
}

/// Top-level `compute()` entrypoint for All Lenders PDF report.
Future<Uint8List> generateAllLendersReportInIsolate(
  AllLendersPdfJob job,
) {
  return const PackagePdfGenerator().generateAllLendersReport(
    job.lenders,
    job.records,
    job.overdueRecordIds,
    job.businessInfo,
    job.fonts,
    generatedDate: job.generatedDate,
  );
}

/// Isolate-safe payload for [generateSettlementReceiptInIsolate] (D70).
class SettlementReceiptPdfJob {
  const SettlementReceiptPdfJob({
    required this.record,
    required this.businessInfo,
    required this.fonts,
    required this.generatedDate,
    this.borrower,
    this.lender,
    this.items,
  });

  final LedgerRecord record;
  final Borrower? borrower;
  final Lender? lender;
  final List<LedgerItem>? items;
  final AppSettings businessInfo;
  final PdfFonts fonts;
  final DateOnly generatedDate;
}

/// Top-level `compute()` entrypoint for the D70 Settlement Receipt PDF.
Future<Uint8List> generateSettlementReceiptInIsolate(
  SettlementReceiptPdfJob job,
) {
  return const PackagePdfGenerator().generateSettlementReceipt(
    job.record,
    job.businessInfo,
    job.fonts,
    borrower: job.borrower,
    lender: job.lender,
    items: job.items,
    generatedDate: job.generatedDate,
  );
}

class _ResolvedPdfTheme {
  final pw.Font regular;
  final pw.Font bold;
  final pw.Font devRegular;
  final pw.Font devBold;
  final PdfFonts sourceFonts;

  const _ResolvedPdfTheme({
    required this.regular,
    required this.bold,
    required this.devRegular,
    required this.devBold,
    required this.sourceFonts,
  });

  factory _ResolvedPdfTheme.fromFonts(PdfFonts fonts) {
    return _ResolvedPdfTheme(
      regular: pw.Font.ttf(fonts.baseFontBytes.buffer.asByteData()),
      bold: pw.Font.ttf(fonts.boldFontBytes.buffer.asByteData()),
      devRegular: pw.Font.ttf(fonts.devanagariFontBytes.buffer.asByteData()),
      devBold: pw.Font.ttf(fonts.devanagariBoldFontBytes.buffer.asByteData()),
      sourceFonts: fonts,
    );
  }

  pw.ThemeData toThemeData() {
    return pw.ThemeData.withFont(
      base: regular,
      bold: bold,
      fontFallback: [devRegular, devBold],
    );
  }

  pw.TextStyle style({
    num size = 9.5,
    bool isBold = false,
    PdfColor color = PdfColors.grey900,
  }) {
    return pw.TextStyle(
      font: isBold ? bold : regular,
      fontFallback: [isBold ? devBold : devRegular],
      fontSize: size.toDouble(),
      fontWeight: isBold ? pw.FontWeight.bold : pw.FontWeight.normal,
      color: color,
    );
  }
}

/// Pure renderer implementing [PdfGenerator] via `package:pdf` (§Step 9).
///
/// Reads all calculations from [pdf_view_models.dart] and all labels from [AppText].
/// Renders Devanagari segments via UI pre-rasterized PNG snapshots (when supplied on
/// [PdfFonts.rasterizedDevanagari]) alongside vector Noto Sans text and ₹ currency.
class PackagePdfGenerator implements PdfGenerator {
  const PackagePdfGenerator();

  static const _inkPrimary = PdfColor.fromInt(0xFF0F172A);
  static const _inkMuted = PdfColor.fromInt(0xFF475569);
  static const _surfaceSoft = PdfColor.fromInt(0xFFF8FAFC);
  static const _surfaceHeader = PdfColor.fromInt(0xFFE2E8F0);
  static const _borderColor = PdfColor.fromInt(0xFFCBD5E1);
  static const _accentTeal = PdfColor.fromInt(0xFF0F766E);
  static const _overdueRed = PdfColor.fromInt(0xFFB91C1C);

  @override
  Future<Uint8List> generateBorrowerStatement(
    Borrower borrower,
    List<LedgerRecord> records,
    AppSettings businessInfo,
    PdfFonts fonts, {
    DateOnly? generatedDate,
  }) async {
    final vm = buildBorrowerStatementViewModel(
      borrower,
      records,
      businessInfo,
      generatedDate ?? Clock.today(),
    );
    return _renderPartyStatement(vm, fonts);
  }

  @override
  Future<Uint8List> generateLenderStatement(
    Lender lender,
    List<LedgerRecord> records,
    AppSettings businessInfo,
    PdfFonts fonts, {
    DateOnly? generatedDate,
  }) async {
    final vm = buildLenderStatementViewModel(
      lender,
      records,
      businessInfo,
      generatedDate ?? Clock.today(),
    );
    return _renderPartyStatement(vm, fonts);
  }

  @override
  Future<Uint8List> generateAllBorrowersReport(
    List<Borrower> borrowers,
    List<LedgerRecord> records,
    Set<String> overdueRecordIds,
    AppSettings businessInfo,
    PdfFonts fonts, {
    DateOnly? generatedDate,
  }) async {
    final vm = buildAllBorrowersReportViewModel(
      borrowers,
      records,
      overdueRecordIds,
      businessInfo,
      generatedDate ?? Clock.today(),
    );
    return _renderAllBorrowersReport(vm, fonts);
  }

  @override
  Future<Uint8List> generateAllLendersReport(
    List<Lender> lenders,
    List<LedgerRecord> records,
    Set<String> overdueRecordIds,
    AppSettings businessInfo,
    PdfFonts fonts, {
    DateOnly? generatedDate,
  }) async {
    final vm = buildAllLendersReportViewModel(
      lenders,
      records,
      overdueRecordIds,
      businessInfo,
      generatedDate ?? Clock.today(),
    );
    return _renderAllLendersReport(vm, fonts);
  }

  @override
  Future<Uint8List> generateSettlementReceipt(
    LedgerRecord record,
    AppSettings businessInfo,
    PdfFonts fonts, {
    Borrower? borrower,
    Lender? lender,
    List<LedgerItem>? items,
    DateOnly? generatedDate,
  }) async {
    final vm = buildSettlementReceiptViewModel(
      record: record,
      borrower: borrower,
      lender: lender,
      items: items,
      businessInfo: businessInfo,
      today: generatedDate ?? Clock.today(),
    );
    return _renderSettlementReceipt(vm, fonts);
  }

  Future<Uint8List> _renderSettlementReceipt(
    SettlementReceiptViewModel vm,
    PdfFonts fonts,
  ) async {
    final theme = _ResolvedPdfTheme.fromFonts(fonts);
    final doc = pw.Document(theme: theme.toThemeData());

    const black = PdfColors.black;
    const greyText = PdfColors.grey800;
    const ruleColor = PdfColors.grey600;

    pw.Widget receiptKeyValue(String label, String value, {bool bold = false}) {
      return pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 2.5),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              label,
              style: theme.style(size: 9.5, color: greyText),
            ),
            pw.SizedBox(width: 12),
            pw.Expanded(
              child: pw.Align(
                alignment: pw.Alignment.centerRight,
                child: _mixedText(
                  value,
                  theme: theme,
                  size: 9.5,
                  bold: bold,
                  color: black,
                ),
              ),
            ),
          ],
        ),
      );
    }

    pw.Widget signatureColumn({
      required String roleLabel,
      required String printedName,
    }) {
      return pw.Expanded(
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.SizedBox(height: 36),
            pw.Container(height: 0.8, color: black),
            pw.SizedBox(height: 5),
            _mixedText(
              roleLabel,
              theme: theme,
              size: 9,
              bold: true,
              color: black,
            ),
            pw.SizedBox(height: 2),
            _mixedText(
              printedName,
              theme: theme,
              size: 9,
              color: greyText,
            ),
            pw.SizedBox(height: 14),
            pw.Row(
              children: [
                pw.Text(
                  '${AppText.pdfSignatureDateLabel}: ',
                  style: theme.style(size: 9, color: black),
                ),
                pw.Expanded(
                  child: pw.Container(
                    margin: const pw.EdgeInsets.only(top: 8),
                    height: 0.7,
                    color: ruleColor,
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        footer: (ctx) => _pageFooter(ctx, vm.businessHeader, theme),
        build: (_) => [
          // 1. Black-on-white Business Header + Generated Date
          pw.Container(
            padding: const pw.EdgeInsets.only(bottom: 10),
            decoration: const pw.BoxDecoration(
              border: pw.Border(
                bottom: pw.BorderSide(color: black, width: 1),
              ),
            ),
            child: pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Expanded(
                  flex: 3,
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      _mixedText(
                        vm.businessHeader.shopName,
                        theme: theme,
                        size: 13,
                        bold: true,
                        color: black,
                      ),
                      pw.SizedBox(height: 3),
                      _labelValueInline(
                        AppText.pdfPhoneLabel,
                        vm.businessHeader.phone,
                        theme: theme,
                        size: 9,
                      ),
                      pw.SizedBox(height: 2),
                      _labelValueInline(
                        AppText.pdfAddressLabel,
                        vm.businessHeader.address,
                        theme: theme,
                        size: 9,
                      ),
                    ],
                  ),
                ),
                pw.SizedBox(width: 16),
                pw.Expanded(
                  flex: 2,
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      pw.Text(
                        '${AppText.pdfGeneratedOnLabel}: ${vm.businessHeader.generatedDate}',
                        style: theme.style(size: 9, color: greyText),
                        textAlign: pw.TextAlign.right,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 12),

          // 2. Document Title
          pw.Center(
            child: pw.Text(
              vm.documentTitle,
              style: theme.style(size: 13.5, isBold: true, color: black),
              textAlign: pw.TextAlign.center,
            ),
          ),
          pw.SizedBox(height: 12),

          // 3. Party Info Block
          pw.Container(
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: ruleColor, width: 0.7),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  vm.partyInfo.title,
                  style: theme.style(size: 10, isBold: true, color: black),
                ),
                pw.SizedBox(height: 5),
                for (final line in vm.partyInfo.lines) ...[
                  _labelValueInline(
                    line.label,
                    line.value,
                    theme: theme,
                    size: 9.5,
                  ),
                  pw.SizedBox(height: 2),
                ],
              ],
            ),
          ),
          pw.SizedBox(height: 12),

          // 4. Record Figures Block (same figures as Financials Summary)
          pw.Container(
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: ruleColor, width: 0.7),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.stretch,
              children: [
                receiptKeyValue(
                  AppText.pdfRecordIdLabel,
                  vm.transactionId,
                  bold: true,
                ),
                receiptKeyValue(vm.startDateLabel, vm.startDate),
                receiptKeyValue(vm.settledOnLabel, vm.settledOnDate, bold: true),
                if (vm.periodLine != null)
                  pw.Padding(
                    padding: const pw.EdgeInsets.only(top: 2),
                    child: pw.Text(
                      vm.periodLine!,
                      style: theme.style(size: 8.5, color: greyText),
                    ),
                  ),
                if (vm.chargedMonthsLine != null)
                  pw.Padding(
                    padding: const pw.EdgeInsets.only(bottom: 2),
                    child: pw.Text(
                      vm.chargedMonthsLine!,
                      style: theme.style(size: 8.5, color: greyText),
                    ),
                  ),
                pw.Divider(color: ruleColor, thickness: 0.5, height: 10),
                if (vm.advances.isNotEmpty && vm.openingAmountValue != null) ...[
                  receiptKeyValue(
                    AppText.pdfOpeningAmountLabel,
                    vm.openingAmountValue!,
                  ),
                  for (final adv in vm.advances)
                    receiptKeyValue(
                      '${adv.advanceId} (${adv.date})',
                      adv.amount,
                    ),
                  receiptKeyValue(
                    AppText.pdfTotalPrincipalLabel,
                    vm.amountValue,
                    bold: true,
                  ),
                ] else
                  receiptKeyValue(vm.amountLabel, vm.amountValue),
                receiptKeyValue(vm.interestLabel, vm.interestValue),
                receiptKeyValue(vm.receivedLabel, vm.receivedValue, bold: true),
                if (vm.writtenOffLabel != null && vm.writtenOffValue != null)
                  receiptKeyValue(
                    vm.writtenOffLabel!,
                    vm.writtenOffValue!,
                    bold: true,
                  ),
              ],
            ),
          ),

          // 5. Text-only Items Table (omitted completely when record has no items)
          if (vm.items.isNotEmpty) ...[
            pw.SizedBox(height: 12),
            pw.Text(
              AppText.pdfCollateralItemsLabel,
              style: theme.style(size: 10, isBold: true, color: black),
            ),
            pw.SizedBox(height: 4),
            pw.Table(
              border: pw.TableBorder.all(color: ruleColor, width: 0.6),
              columnWidths: const {
                0: pw.FlexColumnWidth(0.7),
                1: pw.FlexColumnWidth(3),
                2: pw.FlexColumnWidth(1.5),
                3: pw.FlexColumnWidth(1.2),
                4: pw.FlexColumnWidth(1),
              },
              children: [
                pw.TableRow(
                  decoration: const pw.BoxDecoration(
                    border: pw.Border(
                      bottom: pw.BorderSide(color: black, width: 0.8),
                    ),
                  ),
                  children: [
                    _textCell(AppText.pdfColNo, theme, bold: true, color: black),
                    _textCell(
                      AppText.pdfColDescription,
                      theme,
                      bold: true,
                      color: black,
                    ),
                    _textCell(
                      AppText.pdfColCategory,
                      theme,
                      bold: true,
                      color: black,
                    ),
                    _textCell(
                      AppText.pdfColWeight,
                      theme,
                      right: true,
                      bold: true,
                      color: black,
                    ),
                    _textCell(
                      AppText.pdfColPurity,
                      theme,
                      right: true,
                      bold: true,
                      color: black,
                    ),
                  ],
                ),
                for (final item in vm.items)
                  pw.TableRow(
                    children: [
                      _textCell('${item.index}', theme, color: black),
                      _paddedCell(
                        _mixedText(
                          item.description,
                          theme: theme,
                          size: 8.5,
                          color: black,
                        ),
                      ),
                      _paddedCell(
                        _mixedText(
                          item.category,
                          theme: theme,
                          size: 8.5,
                          color: black,
                        ),
                      ),
                      _textCell(item.weight, theme, right: true, color: black),
                      _textCell(item.purity, theme, right: true, color: black),
                    ],
                  ),
              ],
            ),
            pw.SizedBox(height: 4),
            pw.Align(
              alignment: pw.Alignment.centerRight,
              child: pw.Text(
                '${AppText.pdfItemsCountLabel}: ${vm.items.length}',
                style: theme.style(size: 9, isBold: true, color: black),
              ),
            ),
          ],

          // 6. Declaration + Both Signature Blocks kept together on one page (D70)
          pw.SizedBox(height: 16),
          pw.Container(
            padding: const pw.EdgeInsets.all(12),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: ruleColor, width: 0.7),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.stretch,
              children: [
                _mixedText(
                  vm.declaration,
                  theme: theme,
                  size: 9.5,
                  color: black,
                ),
                pw.SizedBox(height: 16),
                pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    signatureColumn(
                      roleLabel: vm.partySignatureLabel,
                      printedName: vm.partyPrintedName,
                    ),
                    pw.SizedBox(width: 32),
                    signatureColumn(
                      roleLabel: vm.businessSignatureLabel,
                      printedName: vm.businessPrintedName,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );

    return doc.save();
  }

  Future<Uint8List> _renderPartyStatement(
    PartyStatementViewModel vm,
    PdfFonts fonts,
  ) async {
    final theme = _ResolvedPdfTheme.fromFonts(fonts);
    final doc = pw.Document(theme: theme.toThemeData());

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        footer: (ctx) => _pageFooter(ctx, vm.businessHeader, theme),
        build: (_) => [
          _buildDocumentHeader(vm.documentTitle, vm.businessHeader, theme),
          pw.SizedBox(height: 12),
          _buildPartyInfoBox(vm.partyInfo, theme),
          pw.SizedBox(height: 14),
          _buildSectionHeading(AppText.pdfActiveRecordsSection, theme),
          pw.SizedBox(height: 6),
          if (vm.activeRecords.isEmpty)
            _buildEmptyBox(AppText.pdfNoActiveRecords, theme)
          else
            for (final rec in vm.activeRecords) ...[
              _buildStatementRecordCard(rec, theme),
              pw.SizedBox(height: 10),
            ],
          pw.SizedBox(height: 10),
          _buildSectionHeading(AppText.pdfSettledRecordsSection, theme),
          pw.SizedBox(height: 6),
          if (vm.settledRecords.isEmpty)
            _buildEmptyBox(AppText.pdfNoSettledRecords, theme)
          else
            for (final rec in vm.settledRecords) ...[
              _buildStatementRecordCard(rec, theme),
              pw.SizedBox(height: 10),
            ],
          pw.SizedBox(height: 8),
          _buildStatementFooter(vm.summaryFooter, theme),
        ],
      ),
    );

    return doc.save();
  }

  Future<Uint8List> _renderAllBorrowersReport(
    AllBorrowersReportViewModel vm,
    PdfFonts fonts,
  ) async {
    final theme = _ResolvedPdfTheme.fromFonts(fonts);
    final doc = pw.Document(theme: theme.toThemeData());

    final headers = <String>[
      AppText.pdfColBorrowerName,
      AppText.pdfColBorrowerId,
      AppText.pdfColActiveRecords,
      AppText.pdfColTotalPrincipalLent,
      AppText.pdfColTotalInterestAccrued,
      AppText.pdfColTotalDueToYou,
      AppText.pdfColOverdueFlag,
    ];

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(24),
        footer: (ctx) => _pageFooter(ctx, vm.businessHeader, theme),
        build: (_) => [
          _buildDocumentHeader(vm.documentTitle, vm.businessHeader, theme),
          pw.SizedBox(height: 12),
          pw.Table(
            border: pw.TableBorder.all(color: _borderColor, width: 0.6),
            columnWidths: const {
              0: pw.FlexColumnWidth(2.4),
              1: pw.FlexColumnWidth(1.5),
              2: pw.FlexColumnWidth(1.1),
              3: pw.FlexColumnWidth(1.7),
              4: pw.FlexColumnWidth(1.7),
              5: pw.FlexColumnWidth(1.7),
              6: pw.FlexColumnWidth(1.0),
            },
            children: [
              _tableHeaderRow(
                headers,
                rightAlignedCols: const {2, 3, 4, 5},
                centerCols: const {6},
                theme: theme,
              ),
              for (final row in vm.rows)
                _allBorrowersTableRow(row, theme: theme),
              _allBorrowersTableRow(
                vm.grandTotalRow,
                theme: theme,
                isGrandTotal: true,
              ),
            ],
          ),
          pw.SizedBox(height: 12),
          _buildAggregateFooter(
            partyCount: vm.partyCount,
            activeRecords: vm.totalActiveRecords,
            generatedDate: vm.businessHeader.generatedDate,
            theme: theme,
          ),
        ],
      ),
    );

    return doc.save();
  }

  Future<Uint8List> _renderAllLendersReport(
    AllLendersReportViewModel vm,
    PdfFonts fonts,
  ) async {
    final theme = _ResolvedPdfTheme.fromFonts(fonts);
    final doc = pw.Document(theme: theme.toThemeData());

    final headers = <String>[
      AppText.pdfColLenderName,
      AppText.pdfColLenderId,
      AppText.pdfColLenderType,
      AppText.pdfColActiveRecords,
      AppText.pdfColTotalPrincipalBorrowed,
      AppText.pdfColTotalInterestPayable,
      AppText.pdfColTotalDueToLender,
      AppText.pdfColOverdueFlag,
    ];

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(24),
        footer: (ctx) => _pageFooter(ctx, vm.businessHeader, theme),
        build: (_) => [
          _buildDocumentHeader(vm.documentTitle, vm.businessHeader, theme),
          pw.SizedBox(height: 12),
          pw.Table(
            border: pw.TableBorder.all(color: _borderColor, width: 0.6),
            columnWidths: const {
              0: pw.FlexColumnWidth(2.2),
              1: pw.FlexColumnWidth(1.4),
              2: pw.FlexColumnWidth(1.3),
              3: pw.FlexColumnWidth(1.0),
              4: pw.FlexColumnWidth(1.6),
              5: pw.FlexColumnWidth(1.6),
              6: pw.FlexColumnWidth(1.6),
              7: pw.FlexColumnWidth(0.9),
            },
            children: [
              _tableHeaderRow(
                headers,
                rightAlignedCols: const {3, 4, 5, 6},
                centerCols: const {7},
                theme: theme,
              ),
              for (final row in vm.rows)
                _allLendersTableRow(row, theme: theme),
              _allLendersTableRow(
                vm.grandTotalRow,
                theme: theme,
                isGrandTotal: true,
              ),
            ],
          ),
          pw.SizedBox(height: 12),
          _buildAggregateFooter(
            partyCount: vm.partyCount,
            activeRecords: vm.totalActiveRecords,
            generatedDate: vm.businessHeader.generatedDate,
            theme: theme,
          ),
        ],
      ),
    );

    return doc.save();
  }

  pw.Widget _buildDocumentHeader(
    String documentTitle,
    PdfBusinessHeaderViewModel header,
    _ResolvedPdfTheme theme,
  ) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(12),
      decoration: pw.BoxDecoration(
        color: _surfaceSoft,
        border: pw.Border.all(color: _borderColor, width: 0.8),
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Expanded(
            flex: 3,
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                _mixedText(
                  header.shopName,
                  theme: theme,
                  size: 13,
                  bold: true,
                  color: _accentTeal,
                ),
                pw.SizedBox(height: 4),
                _labelValueInline(
                  AppText.pdfPhoneLabel,
                  header.phone,
                  theme: theme,
                  size: 9,
                ),
                pw.SizedBox(height: 2),
                _labelValueInline(
                  AppText.pdfAddressLabel,
                  header.address,
                  theme: theme,
                  size: 9,
                ),
              ],
            ),
          ),
          pw.SizedBox(width: 16),
          pw.Expanded(
            flex: 2,
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                pw.Text(
                  documentTitle,
                  style: theme.style(size: 14, isBold: true, color: _inkPrimary),
                  textAlign: pw.TextAlign.right,
                ),
                pw.SizedBox(height: 4),
                pw.Text(
                  '${AppText.pdfGeneratedOnLabel}: ${header.generatedDate}',
                  style: theme.style(size: 9, color: _inkMuted),
                  textAlign: pw.TextAlign.right,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  pw.Widget _buildPartyInfoBox(
    PdfPartyInfoBlockViewModel partyInfo,
    _ResolvedPdfTheme theme,
  ) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: _borderColor, width: 0.7),
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            partyInfo.title,
            style: theme.style(size: 10.5, isBold: true, color: _accentTeal),
          ),
          pw.SizedBox(height: 6),
          for (final line in partyInfo.lines) ...[
            _labelValueInline(line.label, line.value, theme: theme, size: 9.5),
            pw.SizedBox(height: 2),
          ],
        ],
      ),
    );
  }

  pw.Widget _buildSectionHeading(String title, _ResolvedPdfTheme theme) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(vertical: 4, horizontal: 8),
      color: _surfaceHeader,
      child: pw.Text(
        title,
        style: theme.style(size: 10.5, isBold: true, color: _inkPrimary),
      ),
    );
  }

  pw.Widget _buildEmptyBox(String message, _ResolvedPdfTheme theme) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: _borderColor, width: 0.5),
      ),
      child: pw.Text(
        message,
        style: theme.style(size: 9, color: _inkMuted),
      ),
    );
  }

  pw.Widget _buildStatementRecordCard(
    PdfStatementRecordViewModel rec,
    _ResolvedPdfTheme theme,
  ) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: _borderColor, width: 0.7),
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                '${AppText.pdfRecordIdLabel}: ${rec.transactionId}',
                style: theme.style(size: 10, isBold: true, color: _inkPrimary),
              ),
              pw.Text(
                '${rec.dateLabel}: ${rec.startDate}',
                style: theme.style(size: 9, color: _inkMuted),
              ),
            ],
          ),
          if (rec.endDate != null || rec.settledDate != null) ...[
            pw.SizedBox(height: 3),
            pw.Wrap(
              spacing: 16,
              children: [
                if (rec.endDate != null)
                  pw.Text(
                    '${AppText.pdfEndDateLabel}: ${rec.endDate!}',
                    style: theme.style(size: 8.5, color: _inkMuted),
                  ),
                if (rec.settledDate != null)
                  pw.Text(
                    '${AppText.pdfSettledDateLabel}: ${rec.settledDate!}',
                    style: theme.style(size: 8.5, color: _inkMuted),
                  ),
              ],
            ),
          ],
          if (rec.periodLine != null || rec.chargedMonthsLine != null) ...[
            pw.SizedBox(height: 3),
            if (rec.periodLine != null)
              pw.Text(
                rec.periodLine!,
                style: theme.style(size: 8.5, color: _inkMuted),
              ),
            if (rec.chargedMonthsLine != null)
              pw.Text(
                rec.chargedMonthsLine!,
                style: theme.style(size: 8.5, color: _inkMuted),
              ),
          ],
          pw.SizedBox(height: 6),
          pw.Wrap(
            spacing: 14,
            runSpacing: 4,
            children: [
              if (rec.advances.isNotEmpty && rec.openingAmount != null) ...[
                _kvMetric(
                  AppText.pdfOpeningAmountLabel,
                  rec.openingAmount!,
                  theme,
                ),
                _kvMetric(
                  AppText.pdfTotalPrincipalLabel,
                  rec.principal,
                  theme,
                  bold: true,
                ),
              ] else
                _kvMetric(rec.principalLabel, rec.principal, theme),
              _kvMetric(AppText.pdfInterestRateLabel, rec.interestRate, theme),
              _kvMetric(rec.interestLabel, rec.interestAccrued, theme),
              _kvMetric(rec.receivedLabel, rec.amountReceived, theme),
              if (rec.writtenOffAmount != null)
                _kvMetric(
                  AppText.pdfWrittenOffLabel,
                  rec.writtenOffAmount!,
                  theme,
                  bold: true,
                )
              else
                _kvMetric(rec.totalDueLabel, rec.totalDue, theme, bold: true),
            ],
          ),
          if (rec.advances.isNotEmpty) ...[
            pw.SizedBox(height: 8),
            pw.Text(
              AppText.formatAdvancesHeading(rec.advances.length),
              style: theme.style(size: 9, isBold: true, color: _inkPrimary),
            ),
            pw.SizedBox(height: 3),
            pw.Table(
              border: pw.TableBorder.all(color: _borderColor, width: 0.5),
              columnWidths: const {
                0: pw.FlexColumnWidth(1.5),
                1: pw.FlexColumnWidth(2.8),
                2: pw.FlexColumnWidth(1.4),
              },
              children: [
                _tableHeaderRow(
                  const [
                    AppText.pdfColDate,
                    AppText.pdfColAdvanceId,
                    AppText.pdfColAmount,
                  ],
                  rightAlignedCols: const {2},
                  theme: theme,
                ),
                for (final adv in rec.advances)
                  pw.TableRow(
                    children: [
                      _textCell(adv.date, theme),
                      _paddedCell(
                        pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                            pw.Text(
                              adv.advanceId,
                              style: theme.style(size: 8.5, color: _inkPrimary),
                            ),
                            if (adv.periodLine != null) ...[
                              pw.SizedBox(height: 1.5),
                              pw.Text(
                                adv.periodLine!,
                                style: theme.style(size: 8, color: _inkMuted),
                              ),
                            ],
                          ],
                        ),
                      ),
                      _textCell(adv.amount, theme, right: true),
                    ],
                  ),
              ],
            ),
          ],
          if (rec.items.isNotEmpty) ...[
            pw.SizedBox(height: 8),
            pw.Text(
              AppText.pdfCollateralItemsLabel,
              style: theme.style(size: 9, isBold: true, color: _inkPrimary),
            ),
            pw.SizedBox(height: 3),
            pw.Table(
              border: pw.TableBorder.all(color: _borderColor, width: 0.5),
              columnWidths: const {
                0: pw.FlexColumnWidth(2.0),
                1: pw.FlexColumnWidth(1.2),
                2: pw.FlexColumnWidth(3.0),
              },
              children: [
                _tableHeaderRow(
                  const [
                    AppText.pdfColItem,
                    AppText.pdfColCategory,
                    AppText.pdfColDetails,
                  ],
                  theme: theme,
                ),
                for (final item in rec.items)
                  pw.TableRow(
                    children: [
                      _paddedCell(
                        _mixedText(item.name, theme: theme, size: 8.5),
                      ),
                      _paddedCell(
                        _mixedText(item.category, theme: theme, size: 8.5),
                      ),
                      _paddedCell(
                        pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                            _mixedText(item.details, theme: theme, size: 8.5),
                            if (item.description != null) ...[
                              pw.SizedBox(height: 2),
                              _mixedText(
                                item.description!,
                                theme: theme,
                                size: 8,
                                color: _inkMuted,
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ],
          pw.SizedBox(height: 8),
          pw.Text(
            AppText.pdfPaymentsLabel,
            style: theme.style(size: 9, isBold: true, color: _inkPrimary),
          ),
          pw.SizedBox(height: 3),
          if (rec.payments.isEmpty)
            pw.Text(
              AppText.pdfNoPayments,
              style: theme.style(size: 8.5, color: _inkMuted),
            )
          else
            pw.Table(
              border: pw.TableBorder.all(color: _borderColor, width: 0.5),
              columnWidths: const {
                0: pw.FlexColumnWidth(1.6),
                1: pw.FlexColumnWidth(1.4),
                2: pw.FlexColumnWidth(1.4),
                3: pw.FlexColumnWidth(1.4),
                4: pw.FlexColumnWidth(1.4),
              },
              children: [
                _tableHeaderRow(
                  const [
                    AppText.pdfColDate,
                    AppText.pdfColPaymentId,
                    AppText.pdfColAmount,
                    AppText.pdfColInterestPortion,
                    AppText.pdfColPrincipalPortion,
                  ],
                  rightAlignedCols: const {2, 3, 4},
                  theme: theme,
                ),
                for (final pay in rec.payments)
                  pw.TableRow(
                    children: [
                      _textCell(pay.date, theme),
                      _textCell(pay.paymentId, theme),
                      _textCell(pay.amount, theme, right: true),
                      _textCell(pay.interestPortion, theme, right: true),
                      _textCell(pay.principalPortion, theme, right: true),
                    ],
                  ),
              ],
            ),
        ],
      ),
    );
  }

  pw.Widget _buildStatementFooter(
    PdfStatementFooterViewModel footer,
    _ResolvedPdfTheme theme,
  ) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        color: _surfaceSoft,
        border: pw.Border.all(color: _accentTeal, width: 0.9),
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            AppText.pdfSummaryFooterTitle,
            style: theme.style(size: 10, isBold: true, color: _accentTeal),
          ),
          pw.SizedBox(height: 6),
          pw.Wrap(
            spacing: 16,
            runSpacing: 4,
            children: [
              _kvMetric(
                AppText.pdfFooterActiveRecordsLabel,
                '${footer.activeRecordCount}',
                theme,
                bold: true,
              ),
              _kvMetric(footer.amountLabel, footer.totalPrincipal, theme),
              _kvMetric(footer.interestLabel, footer.totalInterest, theme),
              _kvMetric(
                footer.totalDueLabel,
                footer.totalDue,
                theme,
                bold: true,
              ),
            ],
          ),
        ],
      ),
    );
  }

  pw.Widget _buildAggregateFooter({
    required int partyCount,
    required int activeRecords,
    required String generatedDate,
    required _ResolvedPdfTheme theme,
  }) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        color: _surfaceSoft,
        border: pw.Border.all(color: _borderColor, width: 0.8),
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          _kvMetric(AppText.pdfFooterPartiesLabel, '$partyCount', theme, bold: true),
          _kvMetric(
            AppText.pdfFooterActiveRecordsLabel,
            '$activeRecords',
            theme,
            bold: true,
          ),
          _kvMetric(AppText.pdfGeneratedOnLabel, generatedDate, theme),
        ],
      ),
    );
  }

  pw.TableRow _tableHeaderRow(
    List<String> headers, {
    Set<int> rightAlignedCols = const <int>{},
    Set<int> centerCols = const <int>{},
    required _ResolvedPdfTheme theme,
  }) {
    return pw.TableRow(
      decoration: const pw.BoxDecoration(color: _surfaceHeader),
      children: [
        for (int i = 0; i < headers.length; i++)
          _paddedCell(
            pw.Text(
              headers[i],
              style: theme.style(size: 8.5, isBold: true, color: _inkPrimary),
              textAlign: rightAlignedCols.contains(i)
                  ? pw.TextAlign.right
                  : centerCols.contains(i)
                      ? pw.TextAlign.center
                      : pw.TextAlign.left,
            ),
          ),
      ],
    );
  }

  pw.TableRow _allBorrowersTableRow(
    AllBorrowersRowViewModel row, {
    required _ResolvedPdfTheme theme,
    bool isGrandTotal = false,
  }) {
    final bg = isGrandTotal ? _surfaceSoft : null;
    final isOverdue = row.overdueFlag == AppText.pdfOverdueYes;

    return pw.TableRow(
      decoration: bg != null ? pw.BoxDecoration(color: bg) : null,
      children: [
        _paddedCell(
          _mixedText(row.borrowerName, theme: theme, size: 8.5, bold: isGrandTotal),
        ),
        _textCell(row.borrowerId, theme, bold: isGrandTotal),
        _textCell('${row.activeRecords}', theme, right: true, bold: isGrandTotal),
        _textCell(row.totalPrincipalLent, theme, right: true, bold: isGrandTotal),
        _textCell(
          row.totalInterestAccrued,
          theme,
          right: true,
          bold: isGrandTotal,
        ),
        _textCell(row.totalDueToYou, theme, right: true, bold: true),
        _textCell(
          row.overdueFlag,
          theme,
          center: true,
          bold: isOverdue || isGrandTotal,
          color: isOverdue ? _overdueRed : _inkPrimary,
        ),
      ],
    );
  }

  pw.TableRow _allLendersTableRow(
    AllLendersRowViewModel row, {
    required _ResolvedPdfTheme theme,
    bool isGrandTotal = false,
  }) {
    final bg = isGrandTotal ? _surfaceSoft : null;
    final isOverdue = row.overdueFlag == AppText.pdfOverdueYes;

    return pw.TableRow(
      decoration: bg != null ? pw.BoxDecoration(color: bg) : null,
      children: [
        _paddedCell(
          _mixedText(row.lenderName, theme: theme, size: 8.5, bold: isGrandTotal),
        ),
        _textCell(row.lenderId, theme, bold: isGrandTotal),
        _textCell(row.lenderType, theme, bold: isGrandTotal),
        _textCell('${row.activeRecords}', theme, right: true, bold: isGrandTotal),
        _textCell(
          row.totalPrincipalBorrowed,
          theme,
          right: true,
          bold: isGrandTotal,
        ),
        _textCell(
          row.totalInterestPayable,
          theme,
          right: true,
          bold: isGrandTotal,
        ),
        _textCell(row.totalDueToLender, theme, right: true, bold: true),
        _textCell(
          row.overdueFlag,
          theme,
          center: true,
          bold: isOverdue || isGrandTotal,
          color: isOverdue ? _overdueRed : _inkPrimary,
        ),
      ],
    );
  }

  pw.Widget _textCell(
    String value,
    _ResolvedPdfTheme theme, {
    bool right = false,
    bool center = false,
    bool bold = false,
    PdfColor color = _inkPrimary,
  }) {
    return _paddedCell(
      pw.Text(
        value,
        style: theme.style(size: 8.5, isBold: bold, color: color),
        textAlign: right
            ? pw.TextAlign.right
            : center
                ? pw.TextAlign.center
                : pw.TextAlign.left,
      ),
    );
  }

  pw.Widget _paddedCell(pw.Widget child) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      child: child,
    );
  }

  pw.Widget _kvMetric(
    String label,
    String value,
    _ResolvedPdfTheme theme, {
    bool bold = false,
  }) {
    return pw.Row(
      mainAxisSize: pw.MainAxisSize.min,
      children: [
        pw.Text(
          '$label: ',
          style: theme.style(size: 8.5, color: _inkMuted),
        ),
        pw.Text(
          value,
          style: theme.style(size: 8.5, isBold: bold, color: _inkPrimary),
        ),
      ],
    );
  }

  pw.Widget _labelValueInline(
    String label,
    String value, {
    required _ResolvedPdfTheme theme,
    required num size,
  }) {
    return pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          '$label: ',
          style: theme.style(size: size, isBold: true, color: _inkMuted),
        ),
        pw.Expanded(
          child: _mixedText(value, theme: theme, size: size),
        ),
      ],
    );
  }

  /// Renders [text] cleanly: Latin + ₹ glyphs use vector Noto Sans; Devanagari runs
  /// embed UI pre-rasterized 3x PNG snapshots when provided so conjuncts shape accurately.
  pw.Widget _mixedText(
    String text, {
    required _ResolvedPdfTheme theme,
    num size = 9.5,
    bool bold = false,
    PdfColor color = _inkPrimary,
  }) {
    if (text.isEmpty || !PdfFonts.containsDevanagari(text)) {
      return pw.Text(
        text,
        style: theme.style(size: size, isBold: bold, color: color),
      );
    }

    final segments = PdfFonts.splitDevanagariRuns(text);
    final children = <pw.Widget>[];

    for (final seg in segments) {
      if (!PdfFonts.containsDevanagari(seg)) {
        children.add(
          pw.Text(
            seg,
            style: theme.style(size: size, isBold: bold, color: color),
          ),
        );
        continue;
      }

      final key = PdfFonts.rasterKey(seg, bold: bold);
      final raster = theme.sourceFonts.rasterizedDevanagari[key] ??
          theme.sourceFonts.rasterizedDevanagari[PdfFonts.rasterKey(seg, bold: false)];
      if (raster != null && raster.pixelHeight > 0 && raster.pixelWidth > 0) {
        final scaledHeight =
            (raster.logicalHeightPt * (size / 10.0)).clamp(7.0, 48.0).toDouble();
        final aspect = raster.pixelWidth / raster.pixelHeight;
        final scaledWidth = (scaledHeight * aspect).toDouble();
        children.add(
          pw.Image(
            pw.MemoryImage(raster.pngBytes),
            width: scaledWidth,
            height: scaledHeight,
            fit: pw.BoxFit.contain,
          ),
        );
      } else {
        children.add(
          pw.Text(
            seg,
            style: theme.style(size: size, isBold: bold, color: color),
          ),
        );
      }
    }

    return pw.Wrap(
      crossAxisAlignment: pw.WrapCrossAlignment.center,
      spacing: 0,
      runSpacing: 1.5,
      children: children,
    );
  }

  pw.Widget _pageFooter(
    pw.Context ctx,
    PdfBusinessHeaderViewModel header,
    _ResolvedPdfTheme theme,
  ) {
    return pw.Container(
      margin: const pw.EdgeInsets.only(top: 8),
      padding: const pw.EdgeInsets.only(top: 4),
      decoration: const pw.BoxDecoration(
        border: pw.Border(
          top: pw.BorderSide(color: _borderColor, width: 0.5),
        ),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            '${AppText.pdfGeneratedOnLabel}: ${header.generatedDate}',
            style: theme.style(size: 8, color: _inkMuted),
          ),
          pw.Text(
            '${ctx.pageNumber} / ${ctx.pagesCount}',
            style: theme.style(size: 8, color: _inkMuted),
          ),
        ],
      ),
    );
  }
}
