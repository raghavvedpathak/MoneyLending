import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_lending/core/clock/clock.dart';
import 'package:money_lending/core/data/backup/backup_coordinator.dart';
import 'package:money_lending/core/data/backup/in_memory_file_exchange_service.dart';
import 'package:money_lending/core/data/database/database.dart';
import 'package:money_lending/core/data/providers/repository_providers.dart';
import 'package:money_lending/core/domain/date_only.dart';
import 'package:money_lending/core/domain/enums.dart';
import 'package:money_lending/core/domain/record_type.dart';
import 'package:money_lending/core/domain/retired_id.dart';
import 'package:money_lending/core/engine/ledger_engine.dart';
import 'package:money_lending/core/platform/platform_interfaces.dart';
import 'package:money_lending/core/platform/platform_providers.dart';
import 'package:money_lending/core/security/app_lock_controller.dart';
import 'package:money_lending/core/security/pin_hasher.dart';
import 'package:money_lending/core/ui/app_text.dart';
import 'package:money_lending/core/ui/app_ui.dart';
import 'package:money_lending/features/settings/ui/settings_screen.dart';
import 'package:path/path.dart' as p;

class _FakeAppLockService implements AppLockService {
  bool biometricSupported = false;
  bool nextBiometricSuccess = false;
  int biometricCalls = 0;

  @override
  Future<bool> isBiometricAvailable() async => biometricSupported;

  @override
  Future<bool> authenticateBiometric({required String reason}) async {
    biometricCalls++;
    return nextBiometricSuccess;
  }

  @override
  Future<bool> verifyPin(String enteredPin, String storedPinHash) async => false;
}

class _FakeScreenSecurityService implements ScreenSecurityService {
  bool lastSecureEnabled = false;

  @override
  Future<void> setSecureScreenEnabled(bool enabled) async {
    lastSecureEnabled = enabled;
  }
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late Directory tempRoot;
  late String imagesRootPath;
  late AppDatabase db;
  late InMemoryFileExchangeService fakeExchange;
  late InMemoryPinSecureStorage fakePinStore;
  late _FakeAppLockService fakeLockSvc;
  late _FakeScreenSecurityService fakeScreenSec;

  setUp(() async {
    Clock.setTestDateTime(DateTime(2026, 9, 20, 12, 0, 0));
    tempRoot = await Directory.systemTemp.createTemp('ml_step10_ui_');
    imagesRootPath = p.join(tempRoot.path, 'app_data', 'images');
    await Directory(imagesRootPath).create(recursive: true);

    db = AppDatabase.forTesting(openInMemoryConnection());
    fakeExchange = InMemoryFileExchangeService();
    fakePinStore = InMemoryPinSecureStorage();
    fakeLockSvc = _FakeAppLockService();
    fakeScreenSec = _FakeScreenSecurityService();
  });

  tearDown(() async {
    Clock.reset();
    await db.close();
    if (await tempRoot.exists()) {
      await tempRoot.delete(recursive: true);
    }
  });

  Future<ProviderContainer> pumpSettingsHarness(
    WidgetTester tester, {
    Widget? home,
    bool initLock = true,
  }) async {
    final container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        imagesRootPathProvider.overrideWithValue(imagesRootPath),
        fileExchangeServiceProvider.overrideWithValue(fakeExchange),
        pinSecureStorageProvider.overrideWithValue(fakePinStore),
        pinPbkdf2IterationsProvider.overrideWithValue(1000),
        appLockServiceProvider.overrideWithValue(fakeLockSvc),
        screenSecurityServiceProvider.overrideWithValue(fakeScreenSec),
      ],
    );
    addTearDown(container.dispose);

    if (initLock) {
      await container
          .read(appLockControllerProvider.notifier)
          .initializeOnStartup();
    }

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          builder: (ctx, child) =>
              AppLockGate(child: child ?? const SizedBox.shrink()),
          home: home ?? const SettingsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return container;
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

  group('Step 10 — Settings UI, Reminder Banner, Clear All Data & Reset App', () {
    testWidgets(
      'Business info + Default rate 0..100% max 2 decimals validates & saves',
      (tester) async {
        final container = await pumpSettingsHarness(tester);

        await tester.enterText(
          find.byKey(const Key('settings_business_name_field')),
          'Shree Pawn',
        );
        await tester.enterText(
          find.byKey(const Key('settings_default_rate_field')),
          '1.255',
        );
        await scrollAndTap(
          tester,
          find.byKey(const Key('settings_save_business_button')),
        );
        expect(find.text(AppText.errorUseAtMost2Decimals), findsOneWidget);

        await tester.enterText(
          find.byKey(const Key('settings_default_rate_field')),
          '105',
        );
        await scrollAndTap(
          tester,
          find.byKey(const Key('settings_save_business_button')),
        );
        expect(find.text(AppText.errorInterestRateRange), findsOneWidget);

        await tester.enterText(
          find.byKey(const Key('settings_default_rate_field')),
          '0',
        );
        await scrollAndTap(
          tester,
          find.byKey(const Key('settings_save_business_button')),
        );
        final s =
            await container.read(settingsRepositoryProvider).getSettingsOnce();
        expect(s.name, equals('Shree Pawn'));
        expect(s.defaultInterestRate, equals(0));
        await tester.pump(const Duration(seconds: 5));
      },
    );

    testWidgets(
      'Backup folder inside app data refused; reminder banner hides once backed up & reappears after 3 days unbacked up',
      (tester) async {
        final container = await pumpSettingsHarness(tester);
        expect(find.byKey(const Key('backup_reminder_banner')), findsOneWidget);

        const badRef = BackupFolderRef(
          uriOrPath: 'mem://inside_app',
          displayName: 'inside',
        );
        fakeExchange.insideAppDataUris.add('mem://inside_app');
        fakeExchange.nextPickedFolder = badRef;
        await scrollAndTap(
          tester,
          find.byKey(const Key('settings_choose_folder_button')),
        );
        await tester.tap(
          find.byKey(const Key('backup_folder_first_notice_continue')),
        );
        await tester.pumpAndSettle();
        expect(find.text(AppText.backupFolderInsideAppError), findsOneWidget);

        // First-time notice still shows since folder was NOT saved yet
        const goodRef = BackupFolderRef(
          uriOrPath: 'mem://external',
          displayName: 'External',
        );
        fakeExchange.nextPickedFolder = goodRef;
        await scrollAndTap(
          tester,
          find.byKey(const Key('settings_choose_folder_button')),
        );
        await tester.tap(
          find.byKey(const Key('backup_folder_first_notice_continue')),
        );
        await tester.pumpAndSettle();

        // D106 Backup mode setup dialog appears right after first folder selection;
        // choose Secure mode and finish D83 recovery-code setup.
        expect(
          find.byKey(const Key('backup_mode_setup_dialog')),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const Key('backup_mode_choice_secure')));
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('backup_mode_continue_secure_btn')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('backup_encryption_setup_dialog')),
          findsOneWidget,
        );
        await tester.tap(
          find.byKey(const Key('backup_setup_skip_password_btn')),
        );
        await waitForAsyncUi(tester);
        final codeDisplay = tester.widget<SelectableText>(
          find.byKey(const Key('backup_recovery_code_display')),
        );
        await tester.enterText(
          find.byKey(const Key('backup_setup_confirm_code_field')),
          codeDisplay.data!,
        );
        await tester.tap(
          find.byKey(const Key('backup_setup_confirm_code_btn')),
        );
        await tester.pumpAndSettle();

        // D78: Healthy folder hides "Choose folder again" (no "Change folder" button).
        expect(
          find.byKey(const Key('settings_choose_folder_button')),
          findsNothing,
        );

        // When folder permission/folder errors on non-Windows, "Choose folder again"
        // appears and skips the first-time notice.
        await container.read(settingsRepositoryProvider).updateBackupMetadata(
              lastBackupError: 'Folder permission lost',
            );
        await tester.pumpAndSettle();
        fakeExchange.nextPickedFolder = null;
        await scrollAndTap(
          tester,
          find.byKey(const Key('settings_choose_folder_button')),
        );
        expect(
          find.byKey(const Key('backup_folder_first_notice_continue')),
          findsNothing,
        );
        await container.read(settingsRepositoryProvider).updateBackupMetadata(
              clearLastBackupError: true,
            );
        await tester.pumpAndSettle();

        await scrollAndTap(
          tester,
          find.byKey(const Key('settings_backup_now_button')),
        );
        await waitForCoordinatorIdle(tester, container);
        expect(find.byKey(const Key('backup_reminder_banner')), findsNothing);

        final sAfterBkp =
            await container.read(settingsRepositoryProvider).getSettingsOnce();
        await db.transactionWithDataRevision(() async {
          await db.into(db.borrowers).insert(
                BorrowersCompanion.insert(
                  id: 'b-x',
                  displayId: 'CUST26-27-01',
                  name: 'X',
                  phone: const Value('1'),
                  address: const Value(''),
                  createdAt: Clock.nowUtcEpoch(),
                  updatedAt: Clock.nowUtcEpoch(),
                ),
              );
        });
        final edited =
            await container.read(settingsRepositoryProvider).getSettingsOnce();
        expect(
          shouldShowBackupReminderBanner(
            edited,
            nowUtcEpochMs: sAfterBkp.lastBackupAt! + 2 * 24 * 3600 * 1000,
          ),
          isFalse,
        );
        expect(
          shouldShowBackupReminderBanner(
            edited,
            nowUtcEpochMs: sAfterBkp.lastBackupAt! + 4 * 24 * 3600 * 1000,
          ),
          isTrue,
        );
        await tester.pump(const Duration(seconds: 5));
      },
    );

    testWidgets(
      'Clear all data (DELETE) keeps business info, item rates, and PIN while wiping ledger, retired_ids, photos, & safety',
      (tester) async {
        final container = await pumpSettingsHarness(tester);
        await container.read(settingsRepositoryProvider).updateBusinessSettings(
              name: 'Kept Shop',
              defaultInterestRate: 300,
            );
        await tester.runAsync(
          () => container
              .read(appLockControllerProvider.notifier)
              .enableWithPin(pin: '2468'),
        );
        await db.into(db.itemRates).insert(
              ItemRatesCompanion.insert(
                id: 'rate-1',
                itemCategory: 'Gold',
                ratePerUnit: const Money(600000),
                effectiveDate: const DateOnly(2026, 9, 1),
                updatedAt: Clock.nowUtcEpoch(),
              ),
            );
        await db.into(db.borrowers).insert(
              BorrowersCompanion.insert(
                id: 'b-1',
                displayId: 'CUST26-27-01',
                name: 'Gone',
                phone: const Value('1'),
                address: const Value(''),
                createdAt: Clock.nowUtcEpoch(),
                updatedAt: Clock.nowUtcEpoch(),
              ),
            );
        await db.into(db.retiredIds).insert(
              RetiredIdsCompanion.insert(
                kind: IdKind.borrower,
                displayId: 'CUST26-27-02',
                retiredAt: Clock.nowUtcEpoch(),
              ),
            );

        await scrollAndTap(
          tester,
          find.byKey(const Key('settings_clear_all_data_button')),
        );
        expect(find.textContaining('business info'), findsOneWidget);
        expect(find.textContaining('item rates'), findsOneWidget);
        expect(find.textContaining('app lock'), findsOneWidget);
        expect(find.textContaining('01'), findsOneWidget);
        expect(find.textContaining('safety copies'), findsOneWidget);

        await tester.enterText(
          find.byKey(const Key('clear_data_confirm_input')),
          'DELETE',
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('clear_data_confirm_button')));
        await tester.pumpAndSettle();

        expect(await db.select(db.borrowers).get(), isEmpty);
        expect(await db.select(db.retiredIds).get(), isEmpty);
        expect((await db.select(db.itemRates).get()).length, equals(1));
        final kept =
            await container.read(settingsRepositoryProvider).getSettingsOnce();
        expect(kept.name, equals('Kept Shop'));
        expect(kept.appLockEnabled, isTrue);
        expect(await fakePinStore.read(PinStorageKeys.pinHash), isNotNull);
      },
    );

    testWidgets(
      'Reset app (RESET) clears settings, item rates, PIN, safety copies, lastBackupAt, returning to first run',
      (tester) async {
        final container = await pumpSettingsHarness(tester);
        await container.read(settingsRepositoryProvider).updateBusinessSettings(
              name: 'Resettable Shop',
              defaultInterestRate: 450,
            );
        await tester.runAsync(
          () => container
              .read(appLockControllerProvider.notifier)
              .enableWithPin(pin: '1357'),
        );
        await db.into(db.itemRates).insert(
              ItemRatesCompanion.insert(
                id: 'rate-1',
                itemCategory: 'Silver',
                ratePerUnit: const Money(8000),
                effectiveDate: const DateOnly(2026, 9, 1),
                updatedAt: Clock.nowUtcEpoch(),
              ),
            );

        await scrollAndTap(
          tester,
          find.byKey(const Key('settings_reset_app_button')),
        );
        await tester.enterText(
          find.byKey(const Key('reset_app_confirm_input')),
          'RESET',
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('reset_app_confirm_button')));
        await tester.pumpAndSettle();

        expect(await db.select(db.itemRates).get(), isEmpty);
        final resetSettings =
            await container.read(settingsRepositoryProvider).getSettingsOnce();
        expect(resetSettings.name, isEmpty);
        expect(resetSettings.appLockEnabled, isFalse);
        expect(resetSettings.lastBackupAt, isNull);
        expect(await fakePinStore.read(PinStorageKeys.pinHash), isNull);
      },
    );

    testWidgets(
      'Restore Preview dialog shows D60 delta, red lost-record warning & approximate note; Notification privacy toggles & Undo button',
      (tester) async {
        final container = await pumpSettingsHarness(tester);
        await db.into(db.borrowers).insert(
              BorrowersCompanion.insert(
                id: 'b-loc',
                displayId: 'CUST26-27-01',
                name: 'Local Only',
                phone: const Value('1'),
                address: const Value(''),
                createdAt: Clock.nowUtcEpoch(),
                updatedAt: Clock.nowUtcEpoch(),
              ),
            );
        await db.into(db.records).insert(
              RecordsCompanion.insert(
                id: 'r-loc',
                transactionId: 'TRAN072601',
                type: RecordType.borrower,
                borrowerId: const Value('b-loc'),
                startDate: const DateOnly(2026, 2, 1),
                principalAmount: const Money(200000),
                interestRate: 200,
                status: RecordStatus.active,
                createdAt: Clock.nowUtcEpoch(),
                updatedAt: Clock.nowUtcEpoch(),
              ),
            );
        Clock.setTestDateTime(DateTime(2026, 3, 1, 12, 0, 0));

        await scrollAndTap(
          tester,
          find.byKey(const Key('settings_notif_counts_only')),
        );
        expect(
          (await container.read(settingsRepositoryProvider).getSettingsOnce())
              .notificationDetail,
          isFalse,
        );

        fakeExchange.nextPickedJsonContent = jsonEncode(<String, Object?>{
          'backupVersion': '1.4',
          'customers': [
            {'customerId': 'CUST26-27-99', 'name': 'Ravi', 'phone': '9'},
          ],
          'records': [
            {
              'transactionId': 'TRAN012601',
              'type': 'GIVEN',
              'customerId': 'CUST26-27-99',
              'date': '2026-01-01',
              'amount': 10000,
              'interestRate': 3,
              'status': 'ACTIVE',
              'payments': [
                {
                  'paymentId': 'PAY032601',
                  'date': '2026-03-01',
                  'amount': 700,
                  'interestPaid': 700,
                  'principalPaid': 0,
                }
              ],
            }
          ],
        });

        await scrollAndTap(
          tester,
          find.byKey(const Key('settings_import_json_button')),
        );
        for (int i = 0; i < 60; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
          await tester.pumpAndSettle();
          if (find.byKey(const Key('restore_preview_dialog')).evaluate().isNotEmpty) {
            break;
          }
        }
        expect(find.byKey(const Key('restore_preview_dialog')), findsOneWidget);
        expect(
          find.byKey(const Key('restore_preview_lost_warning')),
          findsOneWidget,
        );
        expect(find.textContaining('approximate'), findsOneWidget);
        expect(find.textContaining('-₹100.00'), findsOneWidget);

        await tester.tap(find.byKey(const Key('restore_preview_confirm')));
        await waitForCoordinatorIdle(tester, container);
        await waitForAsyncUi(tester);
        // Clear any floating restore outcome toast so undo button is unobstructed.
        await tester.pump(const Duration(seconds: 5));
        await tester.pumpAndSettle();
        expect(
          (await db.select(db.borrowers).get()).single.name,
          equals('Ravi'),
        );

        // Undo restore button restores Local Only back
        await scrollAndTap(
          tester,
          find.byKey(const Key('settings_undo_restore_button')),
        );
        for (int i = 0; i < 60; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
          await tester.pump();
          if (find.byKey(const Key('undo_restore_confirm_button')).evaluate().isNotEmpty) {
            break;
          }
        }
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('undo_restore_confirm_button')));
        await waitForCoordinatorIdle(tester, container);
        await waitForAsyncUi(tester);
        expect(
          (await db.select(db.borrowers).get()).single.name,
          equals('Local Only'),
        );
        await tester.pump(const Duration(seconds: 5));
      },
    );
  });

  group('Step 10 — App Lock, Exponential Lockout, Inactivity & Gate', () {
    test(
      'D91 PinHasher stores structured PBKDF2-HMAC-SHA256 (>= 210,000 iter) in compute()',
      () async {
        expect(PinHasher.minIterations, greaterThanOrEqualTo(210000));
        final recordJson = await PinHasher.hashPin('2468');
        final decoded = jsonDecode(recordJson) as Map<String, Object?>;
        expect(decoded['v'], equals(2));
        expect(decoded['alg'], equals('pbkdf2-hmac-sha256'));
        expect((decoded['iter']! as num).toInt(), greaterThanOrEqualTo(210000));
        expect(base64Decode(decoded['salt']! as String).length, equals(16));
        expect(base64Decode(decoded['hash']! as String).length, equals(32));
        expect(await PinHasher.verifyPin('2468', recordJson), isTrue);
        expect(await PinHasher.verifyPin('0000', recordJson), isFalse);
      },
    );

    test(
      'PIN lockout schedule: 5 wrong = 30s, doubles to 60s/120s/240s/480s, max 15 min = 900s',
      () {
        expect(pinLockoutSchedule(4), equals(0));
        expect(pinLockoutSchedule(5), equals(30));
        expect(pinLockoutSchedule(6), equals(60));
        expect(pinLockoutSchedule(7), equals(120));
        expect(pinLockoutSchedule(8), equals(240));
        expect(pinLockoutSchedule(9), equals(480));
        expect(pinLockoutSchedule(10), equals(900));
        expect(pinLockoutSchedule(15), equals(900));
      },
    );

    testWidgets(
      'LockGate blocks underlying UI, persists 30s lockout across container restart, supports biometric & timeout & disable-requires-PIN',
      (tester) async {
        fakeLockSvc.biometricSupported = true;
        var nowEpoch =
            DateTime(2026, 9, 20, 12, 0, 0).millisecondsSinceEpoch;
        Clock.setTestDateTime(DateTime.fromMillisecondsSinceEpoch(nowEpoch));

        final container = await pumpSettingsHarness(tester);
        await scrollAndTap(
          tester,
          find.byKey(const Key('settings_app_lock_switch')),
        );
        await tester.enterText(find.byKey(const Key('set_pin_field')), '2468');
        await tester.enterText(
          find.byKey(const Key('set_pin_confirm_field')),
          '2468',
        );
        await tester.tap(find.byKey(const Key('set_pin_save_button')));
        await waitForAsyncUi(tester);
        expect(fakeScreenSec.lastSecureEnabled, isTrue);

        await scrollAndTap(
          tester,
          find.byKey(const Key('settings_app_lock_switch')),
        );
        await tester.enterText(
          find.byKey(const Key('disable_pin_field')),
          '9999',
        );
        await tester.tap(find.byKey(const Key('disable_pin_confirm_button')));
        await waitForAsyncUi(tester);
        expect(find.byKey(const Key('disable_pin_error')), findsOneWidget);
        await tester.tap(find.text(AppText.actionCancel));
        await tester.pumpAndSettle();

        await container
            .read(appLockControllerProvider.notifier)
            .setTimeoutMinutes(1);
        container.read(appLockControllerProvider.notifier).recordBackgrounded();
        nowEpoch += 61 * 1000;
        Clock.setTestDateTime(DateTime.fromMillisecondsSinceEpoch(nowEpoch));
        container
            .read(appLockControllerProvider.notifier)
            .checkInactivityTimeout();
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('app_lock_gate_screen')), findsOneWidget);

        for (int i = 0; i < 5; i++) {
          await tester.enterText(
            find.byKey(const Key('lock_gate_pin_field')),
            '0000',
          );
          await tester.tap(find.byKey(const Key('lock_gate_unlock_button')));
          await waitForAsyncUi(tester);
        }
        expect(
          find.byKey(const Key('lock_gate_lockout_banner')),
          findsOneWidget,
        );
        expect(find.textContaining('30 s'), findsOneWidget);

        final container2 = ProviderContainer(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            imagesRootPathProvider.overrideWithValue(imagesRootPath),
            fileExchangeServiceProvider.overrideWithValue(fakeExchange),
            pinSecureStorageProvider.overrideWithValue(fakePinStore),
            appLockServiceProvider.overrideWithValue(fakeLockSvc),
            screenSecurityServiceProvider.overrideWithValue(fakeScreenSec),
          ],
        );
        addTearDown(container2.dispose);
        await container2
            .read(appLockControllerProvider.notifier)
            .initializeOnStartup();
        expect(container2.read(appLockControllerProvider).isLocked, isTrue);
        expect(
          container2
              .read(appLockControllerProvider)
              .remainingLockoutSeconds(nowEpoch),
          equals(30),
        );

        nowEpoch += 31 * 1000;
        Clock.setTestDateTime(DateTime.fromMillisecondsSinceEpoch(nowEpoch));
        await tester.pump(const Duration(seconds: 2));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('lock_gate_lockout_banner')), findsNothing);
        await tester.tap(find.byKey(const Key('lock_gate_pin_field')));
        await tester.pump();
        await tester.enterText(
          find.byKey(const Key('lock_gate_pin_field')),
          '2468',
        );
        await tester.pumpAndSettle();
        final unlockBtn = find.byKey(const Key('lock_gate_unlock_button'));
        final unlockBtnWidget = tester.widget<AppButton>(unlockBtn);
        expect(unlockBtnWidget.enabled && unlockBtnWidget.onPressed != null, isTrue);
        await tester.ensureVisible(unlockBtn);
        await tester.pumpAndSettle();
        await tester.tap(unlockBtn);
        await waitForAsyncUi(tester);
        expect(
          container.read(appLockControllerProvider).isLocked,
          isFalse,
        );
        expect(find.byKey(const Key('app_lock_gate_screen')), findsNothing);
        expect(
          container.read(appLockControllerProvider).failedAttempts,
          equals(0),
        );

        container.read(appLockControllerProvider.notifier).lockNow();
        await tester.pumpAndSettle();
        fakeLockSvc.nextBiometricSuccess = true;
        await tester.tap(find.byKey(const Key('lock_gate_biometric_button')));
        await tester.pumpAndSettle();
        expect(fakeLockSvc.biometricCalls, equals(1));
        expect(find.byKey(const Key('app_lock_gate_screen')), findsNothing);
      },
    );

    testWidgets(
      'AppLockGate Forgot PIN Reset clears PIN/data and immediately unlocks UI',
      (tester) async {
        final container = await pumpSettingsHarness(
          tester,
          home: const Scaffold(
            body: Center(child: Text('Unlocked Home')),
          ),
        );
        await tester.runAsync(
          () => container
              .read(appLockControllerProvider.notifier)
              .enableWithPin(pin: '2468'),
        );
        container.read(appLockControllerProvider.notifier).lockNow();
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('app_lock_gate_screen')), findsOneWidget);
        expect(find.text('Unlocked Home'), findsNothing);

        final forgotBtn = find.byKey(const Key('lock_gate_forgot_pin_reset'));
        await tester.ensureVisible(forgotBtn);
        await tester.pumpAndSettle();
        await tester.tap(forgotBtn);
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('lock_gate_reset_confirm_field')),
          'RESET',
        );
        await tester.pumpAndSettle();
        final confirmBtn =
            find.byKey(const Key('lock_gate_reset_confirm_button'));
        expect(tester.widget<AppButton>(confirmBtn).enabled, isTrue);
        await tester.ensureVisible(confirmBtn);
        await tester.pumpAndSettle();
        await tester.tap(confirmBtn);
        await tester.pumpAndSettle();
        for (int i = 0;
            i < 20 && container.read(appLockControllerProvider).isLocked;
            i++) {
          await tester.runAsync(() async {
            await Future<void>.delayed(const Duration(milliseconds: 50));
          });
          await tester.pumpAndSettle();
        }

        expect(confirmBtn, findsNothing);
        expect(find.textContaining('Reset app failed'), findsNothing);
        expect(await fakePinStore.read(PinStorageKeys.pinHash), isNull);
        final postSettings =
            await container.read(settingsRepositoryProvider).getSettingsOnce();
        expect(postSettings.appLockEnabled, isFalse);
        expect(container.read(appLockControllerProvider).isLocked, isFalse);
        expect(container.read(appLockControllerProvider).enabled, isFalse);
        expect(find.byKey(const Key('app_lock_gate_screen')), findsNothing);
        expect(find.text('Unlocked Home'), findsOneWidget);
      },
    );
  });
}
