import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_lending/core/clock/clock.dart';
import 'package:money_lending/core/data/database/database.dart' show AppDatabase;
import 'package:money_lending/core/data/providers/repository_providers.dart';
import 'package:money_lending/core/domain/date_only.dart';
import 'package:money_lending/core/domain/enums.dart';
import 'package:money_lending/core/domain/record_draft.dart';
import 'package:money_lending/core/domain/record_type.dart';
import 'package:money_lending/core/engine/ledger_engine.dart';
import 'package:money_lending/core/pdf/pdf_export_service.dart';
import 'package:money_lending/core/pdf/pdf_text_rasterizer.dart';
import 'package:money_lending/core/platform/platform_interfaces.dart';
import 'package:money_lending/core/platform/platform_providers.dart';
import 'package:money_lending/core/ui/app_text.dart';
import 'package:money_lending/core/ui/app_ui.dart';
import 'package:money_lending/features/borrowers/ui/borrower_detail_screen.dart';
import 'package:money_lending/features/lenders/ui/lender_detail_screen.dart';
import 'package:money_lending/features/record_entry/ui/record_detail_screen.dart';
import 'package:money_lending/features/reports/ui/reports_screen.dart';
import 'package:path/path.dart' as p;

class _NoopPhotoPicker implements PhotoPickerService {
  @override
  bool get canTakePhoto => false;

  @override
  Future<Uint8List?> pickPhoto() async => null;

  @override
  Future<Uint8List?> takePhoto() async => null;

  @override
  Future<Uint8List?> retrieveLostPhoto() async => null;
}

class _FakePdfDeliveryService implements PdfDeliveryService {
  final List<({Uint8List bytes, String fileName, String title})> deliveries = [];
  final List<String> openedPaths = [];
  Completer<String?>? pendingCompleter;
  Object? nextError;
  String? nextReturnPath;

  @override
  Future<String?> deliverPdf({
    required Uint8List pdfBytes,
    required String suggestedFileName,
    required String title,
  }) async {
    deliveries.add((bytes: pdfBytes, fileName: suggestedFileName, title: title));
    if (pendingCompleter != null) {
      return pendingCompleter!.future;
    }
    if (nextError != null) {
      Error.throwWithStackTrace(nextError!, StackTrace.current);
    }
    return nextReturnPath;
  }

  @override
  Future<bool> openPdfFile(String filePath) async {
    openedPaths.add(filePath);
    return true;
  }
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late AppDatabase db;
  late Directory tempDir;

  setUp(() async {
    Clock.reset();
    Clock.setTestDateTime(DateTime(2026, 9, 20, 10, 0, 0));
    tempDir = await Directory.systemTemp.createTemp('ml_s9_ui_');
    db = AppDatabase.inMemory();
  });

  tearDown(() async {
    await db.close();
    Clock.reset();
    for (int i = 0; i < 5; i++) {
      try {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
        break;
      } catch (_) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
    }
  });

  Future<(ProviderContainer, _FakePdfDeliveryService)> pumpScreen(
    WidgetTester tester,
    Widget child,
  ) async {
    final fakeDelivery = _FakePdfDeliveryService();
    final container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWith((ref) => db),
        imagesRootPathProvider.overrideWithValue(p.join(tempDir.path, 'images')),
        photoPickerServiceProvider.overrideWithValue(_NoopPhotoPicker()),
        pdfDeliveryServiceProvider.overrideWithValue(fakeDelivery),
        pdfExportServiceProvider.overrideWithValue(
          PdfExportService(
            deliveryService: fakeDelivery,
            loadFonts: (texts) => PdfFontLoader.loadWithDevanagari(
              candidateTexts: texts,
            ),
          ),
        ),
      ],
    );

    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: child,
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();
    return (container, fakeDelivery);
  }

  Future<void> cleanupScreen(
    WidgetTester tester,
    ProviderContainer container,
  ) async {
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 400));
    container.dispose();
    await tester.pump(const Duration(milliseconds: 50));
  }

  Future<void> waitForCondition(
    WidgetTester tester,
    bool Function() condition,
  ) async {
    await tester.runAsync(() async {
      final deadline = DateTime.now().add(const Duration(seconds: 10));
      while (!condition() && DateTime.now().isBefore(deadline)) {
        await Future<void>.delayed(const Duration(milliseconds: 25));
      }
    });
    await tester.pump();
  }

  group('§Step 9 PDF UI Export Gates', () {
    testWidgets('BorrowerDetail Export statement (PDF) shows blocking progress indicator and delivers <displayId>_statement.pdf', (tester) async {
      final setup = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWith((ref) => db),
          imagesRootPathProvider.overrideWithValue(p.join(tempDir.path, 'images')),
        ],
      );
      final borrower = await setup
          .read(borrowerRepositoryProvider)
          .insertBorrowerWithSequence(
            name: 'रघु पाटील',
            phone: '9911223344',
          );
      await setup.read(recordRepositoryProvider).insertRecordWithSequence(
            RecordDraft(
              type: RecordType.borrower,
              borrowerId: borrower.id,
              startDate: const DateOnly(2026, 6, 1),
              principalAmount: const Money(1000000),
              interestRate: 200,
            ),
            const [],
          );
      setup.dispose();

      final (container, fakeDelivery) = await pumpScreen(
        tester,
        BorrowerDetailScreen(borrowerId: borrower.id),
      );

      try {
        final completer = Completer<String?>();
        fakeDelivery.pendingCompleter = completer;

        await tester.tap(find.byKey(const Key('borrower_detail_overflow_btn')));
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('borrower_detail_export_pdf_menu_item')),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        // Progress dialog blocks interaction until share sheet opens
        expect(find.byKey(const Key('pdf_export_progress_dialog')), findsOneWidget);
        expect(find.text(AppText.pdfGeneratingLabel), findsOneWidget);

        // Wait until isolate PDF bytes arrive in deliverPdf before completing Share sheet
        await waitForCondition(tester, () => fakeDelivery.deliveries.isNotEmpty);
        expect(fakeDelivery.deliveries, isNotEmpty);

        completer.complete(null);
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('pdf_export_progress_dialog')), findsNothing);
        expect(fakeDelivery.deliveries.length, equals(1));
        expect(
          fakeDelivery.deliveries.single.fileName,
          equals('${borrower.displayId}_statement.pdf'),
        );
        expect(
          String.fromCharCodes(fakeDelivery.deliveries.single.bytes.take(5)),
          equals('%PDF-'),
        );
      } finally {
        await cleanupScreen(tester, container);
      }
    });

    testWidgets('LenderDetail Export statement (PDF) shows PDF Saved + Open on Windows path', (tester) async {
      final setup = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWith((ref) => db),
          imagesRootPathProvider.overrideWithValue(p.join(tempDir.path, 'images')),
        ],
      );
      final lender = await setup
          .read(lenderRepositoryProvider)
          .insertLenderWithSequence(
            name: 'Sahakari Bank',
            phone: '',
            lenderType: LenderType.institution,
            institutionDetails: 'Dadar Branch',
          );
      await setup.read(recordRepositoryProvider).insertRecordWithSequence(
            RecordDraft(
              type: RecordType.lender,
              lenderId: lender.id,
              startDate: const DateOnly(2026, 7, 1),
              principalAmount: const Money(500000),
              interestRate: 150,
            ),
            const [],
          );
      setup.dispose();

      final (container, fakeDelivery) = await pumpScreen(
        tester,
        LenderDetailScreen(lenderId: lender.id),
      );

      try {
        final fakeSavedPath = p.join(tempDir.path, '${lender.displayId}_statement.pdf');
        fakeDelivery.nextReturnPath = fakeSavedPath;

        await tester.tap(find.byKey(const Key('lender_detail_overflow_btn')));
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('lender_detail_export_pdf_menu_item')),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        await waitForCondition(tester, () => fakeDelivery.deliveries.isNotEmpty);
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('pdf_export_progress_dialog')), findsNothing);
        expect(find.byKey(const Key('pdf_saved_dialog')), findsOneWidget);
        expect(find.text(AppText.pdfSavedTitle), findsOneWidget);

        await tester.tap(find.byKey(const Key('pdf_saved_open_btn')));
        await tester.pumpAndSettle();

        expect(fakeDelivery.openedPaths, equals([fakeSavedPath]));
      } finally {
        await cleanupScreen(tester, container);
      }
    });

    testWidgets('Reports Borrowers & Lenders Export all PDFs work without ever opening Overdue tab, lock double-tap, and dismiss progress dialog cleanly on error', (tester) async {
      final setup = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWith((ref) => db),
          imagesRootPathProvider.overrideWithValue(p.join(tempDir.path, 'images')),
        ],
      );
      final borrower = await setup
          .read(borrowerRepositoryProvider)
          .insertBorrowerWithSequence(
            name: 'Late Borrower',
            phone: '9000000001',
          );
      await setup.read(recordRepositoryProvider).insertRecordWithSequence(
            RecordDraft(
              type: RecordType.borrower,
              borrowerId: borrower.id,
              startDate: const DateOnly(2026, 7, 1),
              principalAmount: const Money(1000000),
              interestRate: 200,
            ),
            const [],
          );
      final lender = await setup
          .read(lenderRepositoryProvider)
          .insertLenderWithSequence(
            name: 'FinCo',
            phone: '',
            lenderType: LenderType.institution,
            institutionDetails: 'Reg #99',
          );
      await setup.read(recordRepositoryProvider).insertRecordWithSequence(
            RecordDraft(
              type: RecordType.lender,
              lenderId: lender.id,
              startDate: const DateOnly(2026, 9, 1),
              principalAmount: const Money(300000),
              interestRate: 150,
            ),
            const [],
          );
      setup.dispose();

      final (container, fakeDelivery) = await pumpScreen(
        tester,
        const ReportsScreen(),
      );

      try {
        // Go straight to Borrowers tab WITHOUT ever tapping Overdue
        await tester.tap(find.byKey(const Key('reports_tab_borrowers')));
        await tester.pumpAndSettle();

        final exportBtn = find.byKey(const Key('reports_export_all_borrowers_btn'));
        expect(exportBtn, findsOneWidget);

        final blockCompleter = Completer<String?>();
        fakeDelivery.pendingCompleter = blockCompleter;

        await tester.tap(exportBtn);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        // Progress indicator shown and AppButton disabled against double-tap
        expect(find.byKey(const Key('pdf_export_progress_dialog')), findsOneWidget);
        final btnWidget = tester.widget<AppButton>(exportBtn);
        expect(btnWidget.enabled && btnWidget.onPressed != null, isFalse);

        await waitForCondition(tester, () => fakeDelivery.deliveries.isNotEmpty);

        blockCompleter.complete(null);
        await tester.pumpAndSettle();

        expect(
          fakeDelivery.deliveries.single.fileName,
          equals('all_borrowers_report.pdf'),
        );

        // Switch to Lenders tab and verify error path dismisses modal cleanly
        fakeDelivery.pendingCompleter = null;
        fakeDelivery.nextError = StateError('Disk write rejected');

        await tester.tap(find.byKey(const Key('reports_tab_lenders')));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('reports_export_all_lenders_btn')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        await waitForCondition(tester, () => fakeDelivery.deliveries.length >= 2);
        await tester.pump(const Duration(milliseconds: 200));

        expect(find.byKey(const Key('pdf_export_progress_dialog')), findsNothing);
        expect(find.byKey(const Key('pdf_export_error_snackbar')), findsOneWidget);
      } finally {
        await cleanupScreen(tester, container);
      }
    });

    testWidgets('D70 Settlement Receipt UI: RecordDetail settled button & post-settle snackbar export <transactionId>_settlement_receipt.pdf', (tester) async {
      final setup = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWith((ref) => db),
          imagesRootPathProvider.overrideWithValue(p.join(tempDir.path, 'images')),
        ],
      );
      final borrower = await setup
          .read(borrowerRepositoryProvider)
          .insertBorrowerWithSequence(name: 'Suresh', phone: '9822334455');
      final activeRec = await setup.read(recordRepositoryProvider).insertRecordWithSequence(
            RecordDraft(
              type: RecordType.borrower,
              borrowerId: borrower.id,
              startDate: const DateOnly(2026, 8, 20),
              principalAmount: const Money(500000),
              interestRate: 200,
            ),
            const [],
          );
      setup.dispose();

      final (container, fakeDelivery) = await pumpScreen(
        tester,
        RecordDetailScreen(recordId: activeRec.id),
      );
      try {
        // Settle via SettleDialog -> confirm write-off -> post-settle snackbar with "Print receipt"
        await tester.tap(find.byKey(const Key('record_detail_settle_btn')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('settle_confirm_btn')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('settle_writeoff_confirm_btn')));
        await tester.pumpAndSettle();

        final printReceiptBtn = find.byKey(const Key('post_settle_print_receipt_btn'));
        expect(printReceiptBtn, findsOneWidget);

        // Tap Settlement receipt (PDF) button directly on settled RecordDetailScreen
        final settledBtn = find.byKey(const Key('record_detail_settlement_receipt_btn'));
        expect(settledBtn, findsOneWidget);
        await tester.ensureVisible(settledBtn);
        await tester.pumpAndSettle();
        await tester.tap(settledBtn);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        await waitForCondition(tester, () => fakeDelivery.deliveries.isNotEmpty);
        await tester.pump(const Duration(milliseconds: 200));

        expect(
          fakeDelivery.deliveries.single.fileName,
          equals('${activeRec.transactionId}_settlement_receipt.pdf'),
        );
      } finally {
        await cleanupScreen(tester, container);
      }
    });
  });
}
