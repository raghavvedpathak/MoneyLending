import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/app_settings.dart';
import '../domain/date_only.dart';
import '../domain/ledger_record.dart';
import '../domain/party.dart';
import '../platform/platform_interfaces.dart';
import '../platform/platform_providers.dart';
import '../ui/app_text.dart';
import 'package_pdf_generator.dart';
import 'pdf_fonts.dart';
import 'pdf_text_rasterizer.dart';

export '../platform/platform_interfaces.dart' show PdfDeliveryService;

typedef PdfFontsLoader = Future<PdfFonts> Function(
  Iterable<String> candidateTexts,
);

/// Single entry point orchestrating UI-isolate Devanagari rasterization,
/// background `compute()` PDF generation, and platform delivery (§Step 9).
class PdfExportService {
  final PdfDeliveryService deliveryService;
  final PdfFontsLoader loadFonts;

  const PdfExportService({
    required this.deliveryService,
    this.loadFonts = _defaultFontLoader,
  });

  static Future<PdfFonts> _defaultFontLoader(Iterable<String> candidateTexts) {
    return PdfFontLoader.loadWithDevanagari(candidateTexts: candidateTexts);
  }

  /// Generates and delivers a single Borrower Statement PDF (`<displayId>_statement.pdf`).
  Future<String?> exportBorrowerStatement({
    required Borrower borrower,
    required List<LedgerRecord> records,
    required AppSettings businessInfo,
    required DateOnly generatedDate,
  }) async {
    final candidates = collectStatementCandidateTexts(
      businessInfo: businessInfo,
      partyName: borrower.name,
      partyAddress: borrower.address,
      records: records,
    );
    final fonts = await loadFonts(candidates);
    final bytes = await compute(
      generateBorrowerStatementInIsolate,
      BorrowerStatementPdfJob(
        borrower: borrower,
        records: records,
        businessInfo: businessInfo,
        fonts: fonts,
        generatedDate: generatedDate,
      ),
    );
    return deliveryService.deliverPdf(
      pdfBytes: bytes,
      suggestedFileName: '${borrower.displayId}_statement.pdf',
      title: AppText.formatPdfStatementSubject(borrower.name),
    );
  }

  /// Generates and delivers a single Lender Statement PDF (`<displayId>_statement.pdf`).
  Future<String?> exportLenderStatement({
    required Lender lender,
    required List<LedgerRecord> records,
    required AppSettings businessInfo,
    required DateOnly generatedDate,
  }) async {
    final candidates = collectStatementCandidateTexts(
      businessInfo: businessInfo,
      partyName: lender.name,
      institutionDetails: lender.institutionDetails,
      records: records,
    );
    final fonts = await loadFonts(candidates);
    final bytes = await compute(
      generateLenderStatementInIsolate,
      LenderStatementPdfJob(
        lender: lender,
        records: records,
        businessInfo: businessInfo,
        fonts: fonts,
        generatedDate: generatedDate,
      ),
    );
    return deliveryService.deliverPdf(
      pdfBytes: bytes,
      suggestedFileName: '${lender.displayId}_statement.pdf',
      title: AppText.formatPdfStatementSubject(lender.name),
    );
  }

  /// Generates and delivers the All Borrowers PDF report (`all_borrowers_report.pdf`).
  Future<String?> exportAllBorrowersReport({
    required List<Borrower> borrowers,
    required List<LedgerRecord> records,
    required Set<String> overdueRecordIds,
    required AppSettings businessInfo,
    required DateOnly generatedDate,
  }) async {
    final candidates = collectAllBorrowersCandidateTexts(
      businessInfo: businessInfo,
      borrowers: borrowers,
    );
    final fonts = await loadFonts(candidates);
    final bytes = await compute(
      generateAllBorrowersReportInIsolate,
      AllBorrowersPdfJob(
        borrowers: borrowers,
        records: records,
        overdueRecordIds: overdueRecordIds,
        businessInfo: businessInfo,
        fonts: fonts,
        generatedDate: generatedDate,
      ),
    );
    return deliveryService.deliverPdf(
      pdfBytes: bytes,
      suggestedFileName: 'all_borrowers_report.pdf',
      title: AppText.pdfAllBorrowersReportTitle,
    );
  }

  /// Generates and delivers the All Lenders PDF report (`all_lenders_report.pdf`).
  Future<String?> exportAllLendersReport({
    required List<Lender> lenders,
    required List<LedgerRecord> records,
    required Set<String> overdueRecordIds,
    required AppSettings businessInfo,
    required DateOnly generatedDate,
  }) async {
    final candidates = collectAllLendersCandidateTexts(
      businessInfo: businessInfo,
      lenders: lenders,
    );
    final fonts = await loadFonts(candidates);
    final bytes = await compute(
      generateAllLendersReportInIsolate,
      AllLendersPdfJob(
        lenders: lenders,
        records: records,
        overdueRecordIds: overdueRecordIds,
        businessInfo: businessInfo,
        fonts: fonts,
        generatedDate: generatedDate,
      ),
    );
    return deliveryService.deliverPdf(
      pdfBytes: bytes,
      suggestedFileName: 'all_lenders_report.pdf',
      title: AppText.pdfAllLendersReportTitle,
    );
  }

  /// Generates and delivers a D70 Settlement and Collateral Return Receipt PDF
  /// (`<transactionId>_settlement_receipt.pdf`).
  Future<String?> exportSettlementReceipt({
    required LedgerRecord record,
    required AppSettings businessInfo,
    required DateOnly generatedDate,
    Borrower? borrower,
    Lender? lender,
  }) async {
    final candidates = collectSettlementReceiptCandidateTexts(
      businessInfo: businessInfo,
      record: record,
      borrower: borrower,
      lender: lender,
    );
    final fonts = await loadFonts(candidates);
    final bytes = await compute(
      generateSettlementReceiptInIsolate,
      SettlementReceiptPdfJob(
        record: record,
        borrower: borrower,
        lender: lender,
        businessInfo: businessInfo,
        fonts: fonts,
        generatedDate: generatedDate,
      ),
    );
    final partyName = borrower?.name ?? lender?.name ?? record.transactionId;
    return deliveryService.deliverPdf(
      pdfBytes: bytes,
      suggestedFileName: '${record.transactionId}_settlement_receipt.pdf',
      title: AppText.formatPdfReceiptSubject(partyName),
    );
  }

  /// Opens a saved local PDF file (Windows); returns false if launch fails.
  Future<bool> openSavedPdf(String filePath) {
    return deliveryService.openPdfFile(filePath);
  }
}

/// KeepAlive single entry-point provider for PDF exports across the app (§Step 9).
final pdfExportServiceProvider = Provider<PdfExportService>((ref) {
  final deliveryService = ref.watch(pdfDeliveryServiceProvider);
  return PdfExportService(deliveryService: deliveryService);
});
