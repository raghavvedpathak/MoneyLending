import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_lending/core/domain/app_settings.dart';
import 'package:money_lending/core/domain/date_only.dart';
import 'package:money_lending/core/domain/enums.dart';
import 'package:money_lending/core/domain/exceptions.dart';
import 'package:money_lending/core/domain/ledger_item.dart';
import 'package:money_lending/core/domain/ledger_record.dart';
import 'package:money_lending/core/domain/party.dart';
import 'package:money_lending/core/domain/payment.dart';
import 'package:money_lending/core/domain/record_type.dart';
import 'package:money_lending/core/engine/ledger_engine.dart';
import 'package:money_lending/core/format/format.dart';
import 'package:money_lending/core/pdf/package_pdf_generator.dart';
import 'package:money_lending/core/pdf/pdf_export_service.dart';
import 'package:money_lending/core/pdf/pdf_fonts.dart';
import 'package:money_lending/core/pdf/pdf_generator.dart';
import 'package:money_lending/core/pdf/pdf_text_rasterizer.dart';
import 'package:money_lending/core/pdf/pdf_view_models.dart';
import 'package:money_lending/core/pdf/temp_share_cleanup.dart';
import 'package:money_lending/core/ui/app_text.dart';
import 'package:money_lending/platform/android/android_pdf_delivery_service.dart';
import 'package:money_lending/platform/windows/windows_pdf_delivery_service.dart';
import 'package:path/path.dart' as p;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const today = DateOnly(2026, 9, 20);
  final businessWithPhone = const AppSettings.defaults().copyWith(
    name: 'सोने दुकान — Mahalaxmi Jewellers',
    phone: '9820011223',
    address: 'दक्षिण मुंबई, Maharashtra',
  );
  final businessBlankPhone = const AppSettings.defaults().copyWith(
    name: 'Mahalaxmi Jewellers',
    phone: '',
    address: '',
  );

  const borrowerMarathi = Borrower(
    id: 'b-1',
    displayId: 'CUST0001',
    name: 'रघु पाटील',
    phone: '9911223344',
    address: 'दक्षिण मुंबई',
    createdAt: 1000,
    updatedAt: 1000,
  );
  const borrowerSettledOnly = Borrower(
    id: 'b-2',
    displayId: 'CUST0002',
    name: 'Asha Verma',
    phone: '',
    createdAt: 2000,
    updatedAt: 2000,
  );

  const lenderIndividual = Lender(
    id: 'l-1',
    displayId: 'LEND0001',
    name: 'Ramesh Shah',
    phone: '9811122233',
    lenderType: LenderType.individual,
    createdAt: 3000,
    updatedAt: 3000,
  );
  const lenderInstitution = Lender(
    id: 'l-2',
    displayId: 'LEND0002',
    name: 'Janata Sahakari Bank',
    phone: '',
    lenderType: LenderType.institution,
    institutionDetails: 'Branch Dadar East · Acc 4410',
    createdAt: 4000,
    updatedAt: 4000,
  );

  const activeBorrowerRec = LedgerRecord(
    id: 'rec-b-active',
    transactionId: 'TRAN0001',
    type: RecordType.borrower,
    borrowerId: 'b-1',
    startDate: DateOnly(2026, 6, 20),
    principalAmount: Money(1000000), // ₹10,000.00
    interestRate: 200, // 2.00%/month
    status: RecordStatus.active,
    items: [
      LedgerItem(
        id: 'item-1',
        recordId: 'rec-b-active',
        name: 'सुवर्णहार',
        itemCategory: 'Gold',
        weightMg: 25000,
        purityBp: 9160,
        rate: Money(786000),
        lendPercentageBp: 7500,
        itemValue: Money(1800000),
        lendableAmount: Money(1350000),
        description: 'दक्षिण मुंबई hallmark',
      ),
    ],
    payments: [
      Payment(
        id: 'pay-1',
        recordId: 'rec-b-active',
        paymentId: 'PAY0001',
        date: DateOnly(2026, 7, 20),
        amount: Money(30000),
        interestPaid: Money(20000),
        principalPaid: Money(10000),
      ),
    ],
    createdAt: 5000,
    updatedAt: 6000,
  );

  const settledBorrowerRec = LedgerRecord(
    id: 'rec-b-settled',
    transactionId: 'TRAN0002',
    type: RecordType.borrower,
    borrowerId: 'b-1',
    startDate: DateOnly(2026, 4, 1),
    principalAmount: Money(500000),
    interestRate: 200,
    status: RecordStatus.settled,
    settledDate: DateOnly(2026, 5, 1),
    payments: [
      Payment(
        id: 'pay-2',
        recordId: 'rec-b-settled',
        paymentId: 'PAY0002',
        date: DateOnly(2026, 5, 1),
        amount: Money(480000),
        interestPaid: Money(10000),
        principalPaid: Money(470000),
      ),
    ],
    createdAt: 7000,
    updatedAt: 8000,
  );

  const settledOnlyBorrowerRec = LedgerRecord(
    id: 'rec-b2-settled',
    transactionId: 'TRAN0003',
    type: RecordType.borrower,
    borrowerId: 'b-2',
    startDate: DateOnly(2026, 3, 1),
    principalAmount: Money(200000),
    interestRate: 150,
    status: RecordStatus.settled,
    settledDate: DateOnly(2026, 4, 1),
    createdAt: 9000,
    updatedAt: 9000,
  );

  const activeLenderRec1 = LedgerRecord(
    id: 'rec-l-1',
    transactionId: 'TRAN0004',
    type: RecordType.lender,
    lenderId: 'l-1',
    startDate: DateOnly(2026, 5, 20),
    principalAmount: Money(2000000),
    interestRate: 150,
    status: RecordStatus.active,
    createdAt: 10000,
    updatedAt: 10000,
  );

  const activeLenderRec2 = LedgerRecord(
    id: 'rec-l-2',
    transactionId: 'TRAN0005',
    type: RecordType.lender,
    lenderId: 'l-2',
    startDate: DateOnly(2026, 8, 20),
    principalAmount: Money(500000),
    interestRate: 100,
    status: RecordStatus.active,
    createdAt: 11000,
    updatedAt: 11000,
  );

  const allRecords = [
    activeBorrowerRec,
    settledBorrowerRec,
    settledOnlyBorrowerRec,
    activeLenderRec1,
    activeLenderRec2,
  ];

  group('§Step 9 PDF Gates', () {
    test('View-models match engine totals, date-only format, dash fallbacks, settled written-off, Lender types, and Overdue flags', () {
      // 1. Business phone blank -> '—', date -> '20 September 2026' (no time of day)
      final b1Vm = buildBorrowerStatementViewModel(
        borrowerMarathi,
        allRecords,
        businessBlankPhone,
        today,
      );
      expect(b1Vm.documentTitle, equals(AppText.pdfBorrowerStatementTitle));
      expect(b1Vm.businessHeader.phone, equals(AppText.emptyValueDash));
      expect(b1Vm.businessHeader.address, equals(AppText.emptyValueDash));
      expect(b1Vm.businessHeader.generatedDate, equals('20 September 2026'));

      // Active + Settled sections + written-off on settled row + summary counts active only
      expect(b1Vm.activeRecords.length, equals(1));
      expect(b1Vm.settledRecords.length, equals(1));
      expect(b1Vm.activeRecords.single.transactionId, equals('TRAN0001'));
      expect(b1Vm.activeRecords.single.writtenOffAmount, isNull);
      expect(b1Vm.settledRecords.single.transactionId, equals('TRAN0002'));
      expect(b1Vm.settledRecords.single.writtenOffAmount, isNotNull);
      expect(b1Vm.activeRecords.single.payments.single.paymentId, equals('PAY0001'));
      expect(b1Vm.partyInfo.lines.any((l) => l.value == 'CUST0001'), isTrue);

      final expectedB1Report = getBorrowerReports(
        [activeBorrowerRec, settledBorrowerRec],
        today,
      ).single;
      expect(b1Vm.summaryFooter.activeRecordCount, equals(1));
      expect(
        b1Vm.summaryFooter.totalPrincipal,
        equals(formatCurrency(expectedB1Report.totalPrincipalLent)),
      );
      expect(
        b1Vm.summaryFooter.totalInterest,
        equals(formatCurrency(expectedB1Report.totalInterestAccrued)),
      );
      expect(
        b1Vm.summaryFooter.totalDue,
        equals(formatCurrency(expectedB1Report.totalDue)),
      );

      // 2. Settled-only borrower: activeRecordCount == 0, footer ₹0.00, blank phone -> '—'
      final b2Vm = buildBorrowerStatementViewModel(
        borrowerSettledOnly,
        allRecords,
        businessWithPhone,
        today,
      );
      expect(b2Vm.activeRecords, isEmpty);
      expect(b2Vm.settledRecords.length, equals(1));
      expect(b2Vm.summaryFooter.activeRecordCount, equals(0));
      expect(b2Vm.summaryFooter.totalPrincipal, equals('₹0.00'));
      expect(b2Vm.summaryFooter.totalInterest, equals('₹0.00'));
      expect(b2Vm.summaryFooter.totalDue, equals('₹0.00'));
      expect(
        b2Vm.partyInfo.lines.any(
          (l) => l.label == AppText.pdfPhoneLabel && l.value == '—',
        ),
        isTrue,
      );

      // 3. Lender statements: Individual shows Phone, Institution shows Institution Details
      final l1Vm = buildLenderStatementViewModel(
        lenderIndividual,
        allRecords,
        businessWithPhone,
        today,
      );
      expect(
        l1Vm.partyInfo.lines.any(
          (l) =>
              l.label == AppText.pdfLenderTypeLabel &&
              l.value == AppText.lenderTypeIndividual,
        ),
        isTrue,
      );
      expect(
        l1Vm.partyInfo.lines.any(
          (l) => l.label == AppText.pdfPhoneLabel && l.value == '9811122233',
        ),
        isTrue,
      );

      final l2Vm = buildLenderStatementViewModel(
        lenderInstitution,
        allRecords,
        businessWithPhone,
        today,
      );
      expect(
        l2Vm.partyInfo.lines.any(
          (l) =>
              l.label == AppText.pdfLenderTypeLabel &&
              l.value == AppText.lenderTypeInstitution,
        ),
        isTrue,
      );
      expect(
        l2Vm.partyInfo.lines.any(
          (l) =>
              l.label == AppText.pdfInstitutionDetailsLabel &&
              l.value == 'Branch Dadar East · Acc 4410',
        ),
        isTrue,
      );

      // 4. All Borrowers & All Lenders reports match getDashboard() & derive Overdue Flag
      final overdueIds = {'rec-b-active', 'rec-l-1'};
      final dash = getDashboard(allRecords, today);

      final allB = buildAllBorrowersReportViewModel(
        [borrowerMarathi, borrowerSettledOnly],
        allRecords,
        overdueIds,
        businessWithPhone,
        today,
      );
      expect(allB.rows.length, equals(1)); // Only active borrowers
      expect(allB.rows.single.borrowerId, equals('CUST0001'));
      expect(allB.rows.single.overdueFlag, equals(AppText.pdfOverdueYes));
      expect(allB.grandTotalRow.activeRecords, equals(dash.activeBorrowerCount));
      expect(
        allB.grandTotalRow.totalPrincipalLent,
        equals(formatCurrency(dash.totalPrincipalLent)),
      );
      expect(
        allB.grandTotalRow.totalInterestAccrued,
        equals(formatCurrency(dash.totalInterestAccruedBorrowers)),
      );
      expect(
        allB.grandTotalRow.totalDueToYou,
        equals(formatCurrency(dash.totalDueBorrowers)),
      );

      final allL = buildAllLendersReportViewModel(
        [lenderIndividual, lenderInstitution],
        allRecords,
        overdueIds,
        businessWithPhone,
        today,
      );
      expect(allL.rows.length, equals(2));
      expect(
        allL.rows.firstWhere((r) => r.lenderId == 'LEND0001').overdueFlag,
        equals(AppText.pdfOverdueYes),
      );
      expect(
        allL.rows.firstWhere((r) => r.lenderId == 'LEND0002').overdueFlag,
        equals(AppText.emptyValueDash),
      );
      expect(
        allL.rows.firstWhere((r) => r.lenderId == 'LEND0002').lenderType,
        equals(AppText.lenderTypeInstitution),
      );
      expect(allL.grandTotalRow.activeRecords, equals(dash.activeLenderCount));
      expect(
        allL.grandTotalRow.totalDueToLender,
        equals(formatCurrency(dash.totalDueLenders)),
      );
    });

    test('All 4 PdfGenerator pipelines render valid PDFs inside compute() with Devanagari rasterization & NotoSans ₹', () async {
      final candidates = [
        ...collectStatementCandidateTexts(
          businessInfo: businessWithPhone,
          partyName: borrowerMarathi.name,
          partyAddress: borrowerMarathi.address,
          records: [activeBorrowerRec, settledBorrowerRec],
        ),
        ...collectAllLendersCandidateTexts(
          businessInfo: businessWithPhone,
          lenders: [lenderIndividual, lenderInstitution],
        ),
      ];
      final fonts = await PdfFontLoader.loadWithDevanagari(
        candidateTexts: candidates,
      );

      expect(fonts.baseFontBytes, isNotEmpty);
      expect(fonts.boldFontBytes, isNotEmpty);
      expect(fonts.devanagariFontBytes, isNotEmpty);
      expect(fonts.devanagariBoldFontBytes, isNotEmpty);
      expect(
        fonts.rasterizedDevanagari[PdfFonts.rasterKey('रघु पाटील')],
        isNotNull,
      );
      expect(
        fonts.rasterizedDevanagari[PdfFonts.rasterKey('सुवर्णहार')],
        isNotNull,
      );

      // Run all 4 generators inside compute() isolates
      final bStmt = await compute(
        generateBorrowerStatementInIsolate,
        BorrowerStatementPdfJob(
          borrower: borrowerMarathi,
          records: [activeBorrowerRec, settledBorrowerRec],
          businessInfo: businessWithPhone,
          fonts: fonts,
          generatedDate: today,
        ),
      );
      final lStmt = await compute(
        generateLenderStatementInIsolate,
        LenderStatementPdfJob(
          lender: lenderInstitution,
          records: [activeLenderRec2],
          businessInfo: businessWithPhone,
          fonts: fonts,
          generatedDate: today,
        ),
      );
      final allB = await compute(
        generateAllBorrowersReportInIsolate,
        AllBorrowersPdfJob(
          borrowers: [borrowerMarathi, borrowerSettledOnly],
          records: allRecords,
          overdueRecordIds: const {'rec-b-active'},
          businessInfo: businessWithPhone,
          fonts: fonts,
          generatedDate: today,
        ),
      );
      final allL = await compute(
        generateAllLendersReportInIsolate,
        AllLendersPdfJob(
          lenders: [lenderIndividual, lenderInstitution],
          records: allRecords,
          overdueRecordIds: const {'rec-l-1'},
          businessInfo: businessWithPhone,
          fonts: fonts,
          generatedDate: today,
        ),
      );

      for (final pdfBytes in [bStmt, lStmt, allB, allL]) {
        expect(pdfBytes.length, greaterThan(1500));
        final header = String.fromCharCodes(pdfBytes.take(5));
        expect(header, equals('%PDF-'));
        final rawText = String.fromCharCodes(pdfBytes);
        expect(rawText, contains('/Type/Page'));
      }

      // Also verify PdfGenerator interface directly
      const PdfGenerator gen = PackagePdfGenerator();
      final direct = await gen.generateBorrowerStatement(
        borrowerSettledOnly,
        allRecords,
        businessBlankPhone,
        fonts,
        generatedDate: today,
      );
      expect(String.fromCharCodes(direct.take(5)), equals('%PDF-'));
    });

    test('lib/core/pdf has zero hardcoded report headings, zero double keywords, and strict platform isolation', () {
      final pdfDir = Directory('lib/core/pdf');
      final pdfFiles = pdfDir
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart'))
          .toList();

      const forbiddenHardcoded = [
        "'Borrower Statement'",
        "'Lender Statement'",
        "'All Borrowers Report'",
        "'All Lenders Report'",
        "'Active Records'",
        "'Settled Records'",
        "'Grand Total'",
        "'Overdue Flag'",
        "'Summary (Active Records Only)'",
        "'Individual'",
        "'Institution'",
      ];

      for (final file in pdfFiles) {
        final src = file.readAsStringSync();
        for (final literal in forbiddenHardcoded) {
          expect(src, isNot(contains(literal)), reason: '${file.path} -> $literal');
        }
        expect(src, isNot(contains('package:share_plus')), reason: file.path);
        expect(src, isNot(contains('package:file_picker')), reason: file.path);
      }

      // Windows delivery never imports share_plus or image_picker
      final winFiles = Directory('lib/platform/windows')
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart'));
      for (final file in winFiles) {
        final src = file.readAsStringSync();
        expect(src, isNot(contains('package:share_plus')), reason: file.path);
        expect(src, isNot(contains('package:image_picker')), reason: file.path);
      }
    });

    test('Android temp file deleted in finally on both success and failure; startup sweeps pdfs/ & exports/; Windows Save As + Open mock', () async {
      final tempDir = await Directory.systemTemp.createTemp('ml_s9_io_');
      try {
        // 1. Android normal share -> file written under <temp>/pdfs/, shared, then deleted
        String? capturedSharePath;
        String? capturedTitle;
        bool existedDuringShare = false;

        final androidDelivery = AndroidPdfDeliveryService(
          getTempDirectory: () async => tempDir,
          shareFile: (path, title) async {
            capturedSharePath = path;
            capturedTitle = title;
            existedDuringShare = File(path).existsSync();
          },
        );

        final res = await androidDelivery.deliverPdf(
          pdfBytes: Uint8List.fromList([1, 2, 3, 4]),
          suggestedFileName: 'CUST0001_statement.pdf',
          title: AppText.formatPdfStatementSubject('Raghav'),
        );
        expect(res, isNull);
        expect(existedDuringShare, isTrue);
        expect(
          capturedSharePath,
          equals(p.join(tempDir.path, TempShareFolders.pdfs, 'CUST0001_statement.pdf')),
        );
        expect(capturedTitle, equals('Statement — Raghav'));
        expect(File(capturedSharePath!).existsSync(), isFalse);

        // 2. Android throw during share -> temp file STILL deleted in finally
        final androidThrowingDelivery = AndroidPdfDeliveryService(
          getTempDirectory: () async => tempDir,
          shareFile: (path, title) async {
            expect(File(path).existsSync(), isTrue);
            throw StateError('Share failed');
          },
        );
        await expectLater(
          () => androidThrowingDelivery.deliverPdf(
            pdfBytes: Uint8List.fromList([9, 8, 7]),
            suggestedFileName: 'LEND0001_statement.pdf',
            title: 'Statement',
          ),
          throwsStateError,
        );
        expect(
          File(
            p.join(tempDir.path, TempShareFolders.pdfs, 'LEND0001_statement.pdf'),
          ).existsSync(),
          isFalse,
        );

        // 3. Startup cleanupTempShareDirectories removes stale pdfs/ & exports/ files
        final pdfsDir = Directory(p.join(tempDir.path, TempShareFolders.pdfs))
          ..createSync(recursive: true);
        final exportsDir =
            Directory(p.join(tempDir.path, TempShareFolders.exports))
              ..createSync(recursive: true);
        final stalePdf = File(p.join(pdfsDir.path, 'stale.pdf'))
          ..writeAsBytesSync([1, 2]);
        final staleExport = File(p.join(exportsDir.path, 'stale.mlb'))
          ..writeAsBytesSync([3, 4]);
        final keepFile = File(p.join(tempDir.path, 'keep.txt'))
          ..writeAsStringSync('keep');

        await cleanupTempShareDirectories(tempDirectory: tempDir);
        expect(stalePdf.existsSync(), isFalse);
        expect(staleExport.existsSync(), isFalse);
        expect(keepFile.existsSync(), isTrue);

        // 4. Windows Save As writes bytes, returns path, and openPdfFile invokes launcher
        final saveTarget = p.join(tempDir.path, 'saved', 'all_borrowers_report.pdf');
        Uri? launchedUri;
        final windowsDelivery = WindowsPdfDeliveryService(
          saveDialog: ({
            required String fileName,
            required Uint8List bytes,
            required String title,
          }) async {
            expect(fileName, equals('all_borrowers_report.pdf'));
            return Uri.file(saveTarget, windows: Platform.isWindows);
          },
          launchPdf: (uri) async {
            launchedUri = uri;
            return true;
          },
        );

        final savedPath = await windowsDelivery.deliverPdf(
          pdfBytes: Uint8List.fromList([37, 80, 68, 70]),
          suggestedFileName: 'all_borrowers_report.pdf',
          title: AppText.pdfAllBorrowersReportTitle,
        );
        expect(savedPath, equals(saveTarget));
        expect(File(saveTarget).readAsBytesSync(), equals([37, 80, 68, 70]));

        final opened = await windowsDelivery.openPdfFile(savedPath!);
        expect(opened, isTrue);
        expect(launchedUri?.toFilePath(windows: Platform.isWindows), equals(saveTarget));

        // Windows user cancels Save As -> returns null
        final winCancel = WindowsPdfDeliveryService(
          saveDialog: ({
            required String fileName,
            required Uint8List bytes,
            required String title,
          }) async =>
              null,
        );
        expect(
          await winCancel.deliverPdf(
            pdfBytes: Uint8List.fromList([1]),
            suggestedFileName: 'x.pdf',
            title: 'x',
          ),
          isNull,
        );

        // PdfExportService re-export + keepAlive provider smoke check
        expect(PdfDeliveryService, isNotNull);
        final svc = PdfExportService(
          deliveryService: windowsDelivery,
          loadFonts: (_) => PdfFontLoader.loadWithDevanagari(),
        );
        final endToEndPath = await svc.exportAllBorrowersReport(
          borrowers: [borrowerMarathi],
          records: [activeBorrowerRec],
          overdueRecordIds: const {'rec-b-active'},
          businessInfo: businessWithPhone,
          generatedDate: today,
        );
        expect(endToEndPath, equals(saveTarget));
      } finally {
        if (tempDir.existsSync()) {
          tempDir.deleteSync(recursive: true);
        }
      }
    });

    test('D70 Settlement Receipt view-model & isolate PDF handle Borrower/Lender, write-off visibility, and empty items', () async {
      // 1. Rejects ACTIVE record
      expect(
        () => buildSettlementReceiptViewModel(
          record: activeBorrowerRec,
          businessInfo: businessWithPhone,
          today: today,
          borrower: borrowerMarathi,
        ),
        throwsA(isA<RecordStatusException>()),
      );

      // 2. Settled Borrower record WITH items and write-off (totalDue > 0)
      final withWriteOff = buildSettlementReceiptViewModel(
        record: settledBorrowerRec.copyWith(
          items: activeBorrowerRec.items,
        ),
        businessInfo: businessWithPhone,
        today: today,
        borrower: borrowerMarathi,
      );
      expect(withWriteOff.documentTitle, equals(AppText.pdfBorrowerReceiptTitle));
      expect(withWriteOff.writtenOffLabel, equals(AppText.badgeWrittenOffAtSettlement));
      expect(withWriteOff.writtenOffValue, isNotNull);
      expect(withWriteOff.items.length, equals(1));
      expect(withWriteOff.partySignatureLabel, equals(AppText.pdfSignatureBorrower));

      // 3. Settled Lender record WITHOUT items and zero write-off -> omits write-off row & item table clause
      final settledLenderRec = activeLenderRec1.copyWith(
        status: RecordStatus.settled,
        settledDate: today,
        payments: const [
          Payment(
            id: 'pay-l-settle',
            recordId: 'rec-l-1',
            paymentId: 'PAY0099',
            date: today,
            amount: Money(2120000), // ₹20,000 + ₹1,200 (4 mos @ 1.5%)
            interestPaid: Money(120000),
            principalPaid: Money(2000000),
          ),
        ],
      );
      final lenderNoItems = buildSettlementReceiptViewModel(
        record: settledLenderRec,
        businessInfo: businessBlankPhone,
        today: today,
        lender: lenderInstitution,
      );
      expect(lenderNoItems.documentTitle, equals(AppText.pdfLenderReceiptTitle));
      expect(lenderNoItems.writtenOffLabel, isNull);
      expect(lenderNoItems.writtenOffValue, isNull);
      expect(lenderNoItems.items, isEmpty);
      expect(lenderNoItems.partySignatureLabel, equals(AppText.pdfSignatureLender));

      // 4. Render valid PDFs in compute() for both Borrower & Lender receipts
      final fonts = await PdfFontLoader.loadWithDevanagari(
        candidateTexts: [
          ...collectSettlementReceiptCandidateTexts(
            businessInfo: businessWithPhone,
            record: settledBorrowerRec.copyWith(items: activeBorrowerRec.items),
            borrower: borrowerMarathi,
          ),
        ],
      );
      final receiptPdf = await compute(
        generateSettlementReceiptInIsolate,
        SettlementReceiptPdfJob(
          record: settledBorrowerRec.copyWith(items: activeBorrowerRec.items),
          borrower: borrowerMarathi,
          items: activeBorrowerRec.items,
          businessInfo: businessWithPhone,
          fonts: fonts,
          generatedDate: today,
        ),
      );
      expect(String.fromCharCodes(receiptPdf.take(5)), equals('%PDF-'));
      expect(receiptPdf.length, greaterThan(1500));

      const PdfGenerator gen = PackagePdfGenerator();
      final lenderReceiptPdf = await gen.generateSettlementReceipt(
        settledLenderRec,
        businessBlankPhone,
        fonts,
        lender: lenderInstitution,
        generatedDate: today,
      );
      expect(String.fromCharCodes(lenderReceiptPdf.take(5)), equals('%PDF-'));
    });

    test('Marathi ZWJ/ZWNJ eyelash-ra stays intact and PDF view-models order items by sortOrder (D75)', () {
      const eyelashConjunct = 'र\u094D\u200Dह आणि क\u094D\u200Cष';
      expect(
        PdfFonts.splitDevanagariRuns(eyelashConjunct),
        equals(<String>[eyelashConjunct]),
      );

      final unsortedItems = [
        activeBorrowerRec.items.single.copyWith(
          id: 'item-c',
          name: 'Third Item',
          sortOrder: 2,
        ),
        activeBorrowerRec.items.single.copyWith(
          id: 'item-a',
          name: 'First Item',
          sortOrder: 0,
        ),
        activeBorrowerRec.items.single.copyWith(
          id: 'item-b',
          name: 'Second Item',
          sortOrder: 1,
        ),
      ];

      final recWithUnsorted = activeBorrowerRec.copyWith(items: unsortedItems);
      final stmtVm = buildBorrowerStatementViewModel(
        borrowerMarathi,
        [recWithUnsorted],
        businessWithPhone,
        today,
      );
      expect(
        [for (final i in stmtVm.activeRecords.single.items) i.name],
        equals(const ['First Item', 'Second Item', 'Third Item']),
      );

      final receiptVm = buildSettlementReceiptViewModel(
        record: settledBorrowerRec,
        borrower: borrowerMarathi,
        items: unsortedItems,
        businessInfo: businessWithPhone,
        today: today,
      );
      expect(
        [for (final i in receiptVm.items) i.description],
        equals(const [
          'First Item — दक्षिण मुंबई hallmark',
          'Second Item — दक्षिण मुंबई hallmark',
          'Third Item — दक्षिण मुंबई hallmark',
        ]),
      );
    });
  });
}
