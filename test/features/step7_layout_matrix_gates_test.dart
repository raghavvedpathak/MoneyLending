import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter/material.dart';
import 'package:shadcn_ui/shadcn_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_lending/app/app_launchers.dart';
import 'package:money_lending/app/router.dart';
import 'package:money_lending/core/clock/clock.dart';
import 'package:money_lending/core/data/database/database.dart' show AppDatabase;
import 'package:money_lending/core/data/providers/repository_providers.dart';
import 'package:money_lending/core/domain/date_only.dart';
import 'package:money_lending/core/domain/enums.dart';
import 'package:money_lending/core/domain/record_draft.dart';
import 'package:money_lending/core/domain/record_type.dart';
import 'package:money_lending/core/domain/risk.dart';
import 'package:money_lending/core/engine/ledger_engine.dart';
import 'package:money_lending/core/platform/platform_interfaces.dart';
import 'package:money_lending/core/platform/platform_providers.dart';
import 'package:money_lending/core/ui/app_ui.dart';
import 'package:money_lending/features/borrowers/ui/borrower_detail_screen.dart';
import 'package:money_lending/features/lenders/ui/lender_detail_screen.dart';
import 'package:money_lending/features/record_entry/ui/payment_modal.dart';
import 'package:money_lending/features/record_entry/ui/record_detail_screen.dart';
import 'package:money_lending/features/record_entry/ui/settle_dialog.dart';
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

Future<void> _pumpUntilSettled(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
  await tester.pumpAndSettle();
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late AppDatabase db;
  late Directory tempDir;

  setUp(() async {
    Clock.reset();
    Clock.setTestDateTime(DateTime(2026, 9, 20, 10, 0, 0));
    tempDir = await Directory.systemTemp.createTemp('ml_s7_matrix_');
    db = AppDatabase.inMemory();
    ensureAppLaunchersRegistered();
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

  group('§Step 7 Responsive Size Matrix & Two-Pane Integration', () {
    testWidgets(
      '8-size matrix x2 textScale across RecordDetailScreen, BorrowerDetailScreen, PaymentModal, SettleDialog: zero overflow',
      (tester) async {
        const sizes = <Size>[
          Size(360, 800),
          Size(412, 915),
          Size(600, 960),
          Size(800, 1280),
          Size(1280, 800),
          Size(911, 512),
          Size(1920, 1080),
          Size(800, 480),
        ];

        final originalOnError = FlutterError.onError;
        final capturedErrors = <String>[];
        var currentContextTag = 'init';
        FlutterError.onError = (details) {
          capturedErrors.add('[$currentContextTag] ${details.exceptionAsString()}');
        };
        addTearDown(() => FlutterError.onError = originalOnError);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

        final container = ProviderContainer(
          overrides: [
            appDatabaseProvider.overrideWith((_) => db),
            imagesRootPathProvider
                .overrideWithValue(p.join(tempDir.path, 'images')),
            photoPickerServiceProvider.overrideWithValue(_NoopPhotoPicker()),
          ],
        );
        final bRepo = container.read(borrowerRepositoryProvider);
        final lRepo = container.read(lenderRepositoryProvider);
        final rRepo = container.read(recordRepositoryProvider);
        await container.read(itemRateRepositoryProvider).upsertRate(
              const ItemRate(
                id: '',
                itemCategory: 'Gold',
                ratePerUnit: Money(1400000),
                effectiveDate: DateOnly(2026, 9, 20),
                updatedAt: 0,
              ),
            );
        final b = await bRepo.insertBorrowerWithSequence(
          name: 'Matrix Borrower',
          phone: '9876543210',
        );
        final l = await lRepo.insertLenderWithSequence(
          lenderType: LenderType.institution,
          name: 'Matrix Lender Bank',
          institutionDetails: 'Main Branch, City Center',
          phone: '9876500000',
        );
        final rec = await rRepo.insertRecordWithSequence(
          RecordDraft(
            type: RecordType.borrower,
            borrowerId: b.id,
            startDate: const DateOnly(2026, 7, 1),
            principalAmount: const Money(1000000),
            interestRate: 200,
          ),
          const [
            ItemDraft(
              name: 'Necklace',
              itemCategory: 'Gold',
              weightMg: 10000,
              purityBp: 9160,
              rate: Money(1400000),
              itemValue: Money(12824000),
              lendPercentageBp: 7500,
              lendableAmount: Money(9618000),
            ),
          ],
        );
        await rRepo.addPayment(
          recordId: rec.id,
          amount: const Money(50000),
          date: const DateOnly(2026, 8, 15),
          loadedUpdatedAt: rec.updatedAt,
        );
        final latestRec = (await rRepo.getRecordById(rec.id))!;
        final lRec = await rRepo.insertRecordWithSequence(
          RecordDraft(
            type: RecordType.lender,
            lenderId: l.id,
            startDate: const DateOnly(2026, 7, 15),
            principalAmount: const Money(500000),
            interestRate: 100,
            linkedRecordId: rec.id,
          ),
          const [],
        );

        final router = createAppRouter(initialLocation: '/record/${rec.id}');
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: ShadApp.router(
              theme: AppTheme.lightTheme,
              materialThemeBuilder: AppTheme.buildMaterialTheme,
              routerConfig: router,
            ),
          ),
        );
        await _pumpUntilSettled(tester);

        try {
          for (final size in sizes) {
            tester.view.physicalSize = size;
            tester.view.devicePixelRatio = 1.0;

            for (final textScale in const [1.0, 2.0]) {
              tester.platformDispatcher.textScaleFactorTestValue = textScale;

              // 1. RecordDetailScreen
              currentContextTag = '$size scale=$textScale RecordDetail';
              router.go('/record/${rec.id}');
              await _pumpUntilSettled(tester);
              expect(
                find.byKey(const Key('record_detail_financials_summary')),
                findsOneWidget,
              );

              // 2. BorrowerDetailScreen
              currentContextTag = '$size scale=$textScale BorrowerDetail';
              router.go('/borrower/${b.id}');
              await _pumpUntilSettled(tester);
              expect(
                find.byKey(ValueKey('borrower_record_row_${rec.id}')),
                findsOneWidget,
              );

              // 2b. LenderDetailScreen
              currentContextTag = '$size scale=$textScale LenderDetail';
              router.go('/lender/${l.id}');
              await _pumpUntilSettled(tester);
              expect(
                find.byKey(ValueKey('lender_record_row_${lRec.id}')),
                findsOneWidget,
              );

              // 3. PaymentModal
              currentContextTag = '$size scale=$textScale PaymentModal';
              final payCtx = tester.element(find.byType(Navigator).last);
              PaymentModal.show(
                payCtx,
                record: latestRec,
                today: const DateOnly(2026, 9, 20),
              );
              await _pumpUntilSettled(tester);
              expect(find.byKey(const Key('payment_modal')), findsOneWidget);
              unawaited(
                closeAppModal<void>(
                  tester.element(find.byKey(const Key('payment_modal'))),
                ),
              );
              await _pumpUntilSettled(tester);

              // 4. SettleDialog
              currentContextTag = '$size scale=$textScale SettleDialog';
              final settleCtx = tester.element(find.byType(Navigator).last);
              SettleDialog.show(
                settleCtx,
                record: latestRec,
                today: const DateOnly(2026, 9, 20),
              );
              await _pumpUntilSettled(tester);
              expect(find.byKey(const Key('settle_dialog')), findsOneWidget);
              unawaited(
                closeAppModal<void>(
                  tester.element(find.byKey(const Key('settle_dialog'))),
                ),
              );
              await _pumpUntilSettled(tester);
            }
          }
        } finally {
          FlutterError.onError = originalOnError;
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump(const Duration(milliseconds: 400));
          container.dispose();
          router.dispose();
          await tester.pump(const Duration(milliseconds: 50));
        }
        expect(capturedErrors, isEmpty);
      },
    );

    testWidgets(
      'Two-pane >= 840 dp renders real RecordDetailScreen, BorrowerDetailScreen, and LenderDetailScreen',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final container = ProviderContainer(
          overrides: [
            appDatabaseProvider.overrideWith((_) => db),
            imagesRootPathProvider
                .overrideWithValue(p.join(tempDir.path, 'images')),
            photoPickerServiceProvider.overrideWithValue(_NoopPhotoPicker()),
          ],
        );

        final bRepo = container.read(borrowerRepositoryProvider);
        final lRepo = container.read(lenderRepositoryProvider);
        final rRepo = container.read(recordRepositoryProvider);
        final b = await bRepo.insertBorrowerWithSequence(name: 'TwoPane B');
        final l = await lRepo.insertLenderWithSequence(
          lenderType: LenderType.individual,
          name: 'TwoPane L',
        );
        final rec = await rRepo.insertRecordWithSequence(
          RecordDraft(
            type: RecordType.borrower,
            borrowerId: b.id,
            startDate: const DateOnly(2026, 8, 1),
            principalAmount: const Money(500000),
            interestRate: 200,
          ),
          const [],
        );

        final router = createAppRouter(initialLocation: '/ledger/${rec.id}');
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: ShadApp.router(
              theme: AppTheme.lightTheme,
              materialThemeBuilder: AppTheme.buildMaterialTheme,
              routerConfig: router,
            ),
          ),
        );
        await _pumpUntilSettled(tester);

        try {
          expect(find.byType(RecordDetailScreen), findsOneWidget);
          expect(find.byKey(const Key('record_detail_financials_summary')), findsOneWidget);

          router.go('/borrowers/borrower/${b.id}');
          await _pumpUntilSettled(tester);
          expect(find.byType(BorrowerDetailScreen), findsOneWidget);
          expect(find.byKey(ValueKey('borrower_record_row_${rec.id}')), findsOneWidget);

          router.go('/borrowers/lender/${l.id}');
          await _pumpUntilSettled(tester);
          expect(find.byType(LenderDetailScreen), findsOneWidget);
        } finally {
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump(const Duration(milliseconds: 400));
          container.dispose();
          router.dispose();
          await tester.pump(const Duration(milliseconds: 50));
        }
      },
    );
  });
}
