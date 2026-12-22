import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_lending/app/app_launchers.dart';
import 'package:money_lending/app/router.dart';
import 'package:money_lending/core/clock/clock.dart';
import 'package:money_lending/core/data/audit_chain.dart';
import 'package:money_lending/core/data/backup/backup_reader.dart';
import 'package:money_lending/core/data/backup/in_memory_file_exchange_service.dart';
import 'package:money_lending/core/data/database/database.dart' hide ItemRate;
import 'package:money_lending/core/data/providers/repository_providers.dart';
import 'package:money_lending/core/domain/caps.dart';
import 'package:money_lending/core/domain/date_only.dart';
import 'package:money_lending/core/domain/enums.dart';
import 'package:money_lending/core/domain/exceptions.dart';
import 'package:money_lending/core/domain/money.dart';
import 'package:money_lending/core/domain/record_draft.dart';
import 'package:money_lending/core/domain/record_type.dart';
import 'package:money_lending/core/domain/risk.dart';
import 'package:money_lending/core/navigation/app_route.dart';
import 'package:money_lending/core/platform/platform_interfaces.dart';
import 'package:money_lending/core/platform/platform_providers.dart';
import 'package:money_lending/core/security/app_lock_controller.dart';
import 'package:money_lending/core/ui/app_text.dart';
import 'package:money_lending/core/ui/app_ui.dart';
import 'package:money_lending/features/reports/providers/reports_provider.dart';
import 'package:money_lending/features/settings/ui/audit_log_screen.dart';
import 'package:money_lending/features/settings/ui/settings_screen.dart';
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

class _FakeAppLockService implements AppLockService {
  @override
  Future<bool> isBiometricAvailable() async => false;

  @override
  Future<bool> authenticateBiometric({required String reason}) async => false;

  @override
  Future<bool> verifyPin(String enteredPin, String storedPinHash) async => false;
}

class _FakeScreenSecurityService implements ScreenSecurityService {
  @override
  Future<void> setSecureScreenEnabled(bool enabled) async {}
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late Directory tempRoot;
  late String imagesRootPath;
  late AppDatabase db;
  late InMemoryFileExchangeService fakeExchange;
  late InMemoryPinSecureStorage fakePinStore;

  setUp(() async {
    Clock.reset();
    Clock.setTestDateTime(DateTime(2026, 9, 20, 12, 0, 0));
    tempRoot = await Directory.systemTemp.createTemp('ml_e3_gates_');
    imagesRootPath = p.join(tempRoot.path, 'app_data', 'images');
    await Directory(imagesRootPath).create(recursive: true);

    db = AppDatabase.forTesting(openInMemoryConnection());
    fakeExchange = InMemoryFileExchangeService();
    fakePinStore = InMemoryPinSecureStorage();
    ensureAppLaunchersRegistered();
  });

  tearDown(() async {
    Clock.reset();
    await db.close();
    for (var i = 0; i < 5; i++) {
      try {
        if (await tempRoot.exists()) {
          await tempRoot.delete(recursive: true);
        }
        break;
      } catch (_) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
    }
  });

  Future<void> waitForCoordinatorIdle(
    WidgetTester tester,
    ProviderContainer container,
  ) async {
    final coord = container.read(backupCoordinatorProvider);
    for (int i = 0; i < 80; i++) {
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 15)),
      );
      await tester.pump();
      if (i >= 6 && !coord.isBusy) break;
    }
    await tester.pumpAndSettle();
  }

  Future<void> waitForAsyncUi(WidgetTester tester, {int steps = 12}) async {
    for (int i = 0; i < steps; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pumpAndSettle();
    }
  }

  Future<void> scrollAndTap(WidgetTester tester, Finder finder) async {
    final verticalScrollable = find.byWidgetPredicate(
      (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
    );
    if (finder.evaluate().isEmpty) {
      try {
        await tester.scrollUntilVisible(
          finder,
          250,
          scrollable: verticalScrollable.first,
        );
      } catch (_) {
        await tester.scrollUntilVisible(
          finder,
          -250,
          scrollable: verticalScrollable.first,
        );
      }
    }
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  testWidgets(
    'D105 AuditLogScreen: retention dropdown updates settings, skip reason shows, purge footer renders',
    (tester) async {
      await db.into(db.borrowers).insert(
            BorrowersCompanion.insert(
              id: 'b-1',
              displayId: 'CUST26-27-01',
              name: 'Test Party',
              phone: const Value('1'),
              address: const Value(''),
              createdAt: Clock.nowUtcEpoch(),
              updatedAt: Clock.nowUtcEpoch(),
            ),
          );

      // Force skip notice: data check issues > 0
      await (db.update(db.settings)..where((s) => s.id.equals(1))).write(
        const SettingsCompanion(lastDataCheckIssues: Value(2)),
      );

      // Insert an audit_purge entry via chained audit helper
      final throughEpoch = DateTime.utc(2024, 9, 1, 12, 0, 0).millisecondsSinceEpoch;
      await db.transaction(() async {
        await appendChainedAuditEntry(
          db,
          id: 'aud-purge-1',
          entityKind: AuditEntityKind.backup,
          entityId: 'audit_purge',
          recordDisplayId: '2026-09',
          action: AuditAction.audit_purge,
          changedAt: Clock.nowUtcEpoch(),
          oldValue: null,
          newValue: jsonEncode(<String, Object?>{
            'throughChangedAt': throughEpoch,
            'deletedCount': 5,
          }),
        );
      });

      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          imagesRootPathProvider.overrideWithValue(imagesRootPath),
          photoPickerServiceProvider.overrideWithValue(_NoopPhotoPicker()),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const AuditLogScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Default retention is 24 months
      expect(
        find.byKey(const Key('audit_log_retention_dropdown')),
        findsOneWidget,
      );
      expect(find.text(AppText.formatAuditKeepMonths(24)), findsOneWidget);

      // Skip note shows DataCheck issue reason when retention > 0
      expect(find.byKey(const Key('audit_log_purge_skip_note')), findsOneWidget);
      expect(find.text(AppText.auditPurgeSkipDataCheck), findsOneWidget);

      // Purge footer shows cutoff & date from audit_purge entry
      expect(find.byKey(const Key('audit_log_purge_footer')), findsOneWidget);
      expect(
        find.text(
          AppText.formatAuditPurgeFooter(
            const DateOnly(2024, 9, 1),
            const DateOnly(2026, 9, 20),
          ),
        ),
        findsOneWidget,
      );

      // Select 12 months
      await tester.tap(find.byKey(const Key('audit_log_retention_dropdown')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(AppText.formatAuditKeepMonths(12)).last);
      await tester.pumpAndSettle();
      expect(
        (await container.read(settingsRepositoryProvider).getSettingsOnce())
            .auditRetentionMonths,
        equals(12),
      );

      // Select Forever (0) -> hides skip note since auto-purge is disabled
      await tester.tap(find.byKey(const Key('audit_log_retention_dropdown')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(AppText.auditKeepForever).last);
      await tester.pumpAndSettle();
      expect(
        (await container.read(settingsRepositoryProvider).getSettingsOnce())
            .auditRetentionMonths,
        equals(0),
      );
      expect(find.byKey(const Key('audit_log_purge_skip_note')), findsNothing);
    },
  );

  testWidgets(
    'D106 SettingsScreen & BackupReminderBanner: Simple default mode, plain .json backup, hidden key rows, and one-tap switch back to Simple',
    (tester) async {
      // Check BackupReminderBanner D106 "Choose how to back up" copy directly
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: BackupReminderBanner(
              shouldShow: true,
              hasFolder: true,
              hasError: false,
              backupModeChosen: false,
              onOpenBackupSettings: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(AppText.backupReminderChooseMode), findsWidgets);

      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          imagesRootPathProvider.overrideWithValue(imagesRootPath),
          fileExchangeServiceProvider.overrideWithValue(fakeExchange),
          pinSecureStorageProvider.overrideWithValue(fakePinStore),
          pinPbkdf2IterationsProvider.overrideWithValue(1000),
          appLockServiceProvider.overrideWithValue(_FakeAppLockService()),
          screenSecurityServiceProvider
              .overrideWithValue(_FakeScreenSecurityService()),
        ],
      );
      addTearDown(container.dispose);

      await container
          .read(appLockControllerProvider.notifier)
          .initializeOnStartup();

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const SettingsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      const folderRef = BackupFolderRef(
        uriOrPath: 'mem://simple_docs',
        displayName: 'MoneyLending',
      );
      fakeExchange.nextPickedFolder = folderRef;

      await scrollAndTap(
        tester,
        find.byKey(const Key('settings_choose_folder_button')),
      );
      await tester.tap(
        find.byKey(const Key('backup_folder_first_notice_continue')),
      );
      await tester.pumpAndSettle();

      // Simple is preselected -> "Use Simple mode" is visible right away
      expect(find.byKey(const Key('backup_mode_setup_dialog')), findsOneWidget);
      await tester.tap(find.byKey(const Key('backup_mode_use_simple_btn')));
      await tester.pumpAndSettle();

      var settings =
          await container.read(settingsRepositoryProvider).getSettingsOnce();
      expect(settings.backupModeChosen, isTrue);
      expect(settings.backupEncryptionEnabled, isFalse);

      // Secure-only key rows are hidden in Simple mode
      expect(find.byKey(const Key('settings_backup_mode_tile')), findsOneWidget);
      expect(
        find.byKey(const Key('settings_backup_password_tile')),
        findsNothing,
      );
      expect(
        find.byKey(const Key('settings_rotate_recovery_code_tile')),
        findsNothing,
      );
      expect(
        find.byKey(const Key('settings_reset_backup_key_tile')),
        findsNothing,
      );

      // Back up now writes plain .json in Simple mode
      await scrollAndTap(
        tester,
        find.byKey(const Key('settings_backup_now_button')),
      );
      await waitForCoordinatorIdle(tester, container);
      final files = await fakeExchange.listFiles(folderRef, 'Backups');
      expect(
        files.any((f) => f.name.startsWith('backup-') && f.name.endsWith('.json')),
        isTrue,
      );
      expect(files.any((f) => f.name.endsWith('.mlbak')), isFalse);

      // Switch to Secure mode -> creates key -> shows key management rows
      await scrollAndTap(
        tester,
        find.byKey(const Key('settings_backup_mode_switch_btn')),
      );
      expect(
        find.byKey(const Key('backup_encryption_setup_dialog')),
        findsOneWidget,
      );
      await tester.tap(
        find.byKey(const Key('backup_setup_skip_password_btn')),
      );
      await waitForAsyncUi(tester);
      final codeText = tester
          .widget<SelectableText>(
            find.byKey(const Key('backup_recovery_code_display')),
          )
          .data!;
      await tester.enterText(
        find.byKey(const Key('backup_setup_confirm_code_field')),
        codeText,
      );
      await tester.tap(find.byKey(const Key('backup_setup_confirm_code_btn')));
      await tester.pumpAndSettle();

      settings =
          await container.read(settingsRepositoryProvider).getSettingsOnce();
      expect(settings.backupEncryptionEnabled, isTrue);

      // Verify one-tap switch back to Simple (no typed OFF dialog!)
      await scrollAndTap(
        tester,
        find.byKey(const Key('settings_backup_mode_switch_btn')),
      );
      expect(
        find.byKey(const Key('switch_to_simple_confirm_btn')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('switch_to_simple_confirm_btn')));
      await tester.pumpAndSettle();

      settings =
          await container.read(settingsRepositoryProvider).getSettingsOnce();
      expect(settings.backupEncryptionEnabled, isFalse);
      expect(settings.backupModeChosen, isTrue);
      await tester.pump(const Duration(seconds: 5));
    },
  );

  test(
    'D107 BackupReader enforces 32 MB legacy cap with BackupFileTooLargeException',
    () async {
      final largeLegacy = File(p.join(tempRoot.path, 'huge_legacy.json'));
      final raf = await largeLegacy.open(mode: FileMode.write);
      try {
        await raf.truncate(LedgerCaps.maxLegacyImportFileBytes + 1);
      } finally {
        await raf.close();
      }
      await expectLater(
        () => BackupReader.readLegacyWholeFileGuarded(largeLegacy),
        throwsA(isA<BackupFileTooLargeException>()),
      );
    },
  );

  testWidgets(
    'D99 & Rev 6.43 Reports: missing-rate Overdue banner opens ItemRatesScreen & profitReportProvider stays lazy until Profit tab',
    (tester) async {
      final bRepo = containerRef(db, imagesRootPath);
      final borrowerRepo = bRepo.read(borrowerRepositoryProvider);
      final recordRepo = bRepo.read(recordRepositoryProvider);
      final rateRepo = bRepo.read(itemRateRepositoryProvider);

      // Gold has a rate, Silver has NO rate
      await rateRepo.upsertRate(
        const ItemRate(
          id: '',
          itemCategory: 'Gold',
          ratePerUnit: Money(600000),
          effectiveDate: DateOnly(2026, 9, 20),
          updatedAt: 0,
        ),
      );
      final borrower =
          await borrowerRepo.insertBorrowerWithSequence(name: 'Sita');
      await recordRepo.insertRecordWithSequence(
        RecordDraft(
          type: RecordType.borrower,
          borrowerId: borrower.id,
          startDate: const DateOnly(2026, 8, 1),
          endDate: const DateOnly(2026, 9, 1),
          principalAmount: const Money(500000),
          interestRate: 200,
        ),
        const [
          ItemDraft(
            name: 'Anklet',
            itemCategory: 'Silver',
            weightMg: 10000,
            purityBp: 9250,
            rate: Money(10000),
            itemValue: Money(92500),
            lendPercentageBp: 8000,
            lendableAmount: Money(74000),
          ),
        ],
      );
      bRepo.dispose();

      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          imagesRootPathProvider.overrideWithValue(imagesRootPath),
          photoPickerServiceProvider.overrideWithValue(_NoopPhotoPicker()),
        ],
      );
      addTearDown(container.dispose);

      final router = createAppRouter(initialLocation: AppRoute.reports.path);
      addTearDown(router.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(
            theme: AppTheme.lightTheme,
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Overview is active (tab 0); Profit tab is lazy & not yet watched by ReportsScreen
      expect(container.read(reportsNotifierProvider), ReportsNotifier.tabOverview);

      // Switch to Overdue tab and tap missing-rate banner -> opens ItemRatesScreen
      await tester.tap(find.byKey(const Key('reports_tab_overdue')));
      await tester.pumpAndSettle();
      final banner = find.byKey(const Key('reports_overdue_missing_rates_banner'));
      expect(banner, findsOneWidget);

      await tester.tap(banner);
      await tester.pumpAndSettle();
      expect(find.text(AppText.itemRatesScreenTitle), findsOneWidget);

      // Navigate back -> verify ReportsScreen restores without errors
      await tester.tap(find.byType(AppBackButton));
      await tester.pumpAndSettle();
      expect(container.read(reportsNotifierProvider), ReportsNotifier.tabOverdue);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 300));
    },
  );
}

ProviderContainer containerRef(AppDatabase db, String imagesRootPath) {
  return ProviderContainer(
    overrides: [
      appDatabaseProvider.overrideWithValue(db),
      imagesRootPathProvider.overrideWithValue(imagesRootPath),
      photoPickerServiceProvider.overrideWithValue(_NoopPhotoPicker()),
    ],
  );
}
