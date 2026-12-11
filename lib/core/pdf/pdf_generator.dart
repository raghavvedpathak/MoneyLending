import 'dart:typed_data';

import '../domain/app_settings.dart';
import '../domain/date_only.dart';
import '../domain/ledger_item.dart';
import '../domain/ledger_record.dart';
import '../domain/party.dart';
import 'pdf_fonts.dart';

/// Abstract PDF generator contract (`core/pdf`, Step 9, D70 — five generators).
abstract interface class PdfGenerator {
  Future<Uint8List> generateBorrowerStatement(
    Borrower borrower,
    List<LedgerRecord> records,
    AppSettings businessInfo,
    PdfFonts fonts, {
    DateOnly? generatedDate,
  });

  Future<Uint8List> generateLenderStatement(
    Lender lender,
    List<LedgerRecord> records,
    AppSettings businessInfo,
    PdfFonts fonts, {
    DateOnly? generatedDate,
  });

  Future<Uint8List> generateAllBorrowersReport(
    List<Borrower> borrowers,
    List<LedgerRecord> records,
    Set<String> overdueRecordIds,
    AppSettings businessInfo,
    PdfFonts fonts, {
    DateOnly? generatedDate,
  });

  Future<Uint8List> generateAllLendersReport(
    List<Lender> lenders,
    List<LedgerRecord> records,
    Set<String> overdueRecordIds,
    AppSettings businessInfo,
    PdfFonts fonts, {
    DateOnly? generatedDate,
  });

  /// Fifth PDF generator (D70): one-page A4 portrait Settlement and Collateral Return
  /// Receipt (Borrower record) or Acknowledgement (Lender record) for a SETTLED record.
  Future<Uint8List> generateSettlementReceipt(
    LedgerRecord record,
    AppSettings businessInfo,
    PdfFonts fonts, {
    Borrower? borrower,
    Lender? lender,
    List<LedgerItem>? items,
    DateOnly? generatedDate,
  });
}
