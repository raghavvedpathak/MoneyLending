import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:money_lending/core/clock/clock.dart';
import 'package:money_lending/core/data/backup/backup_coordinator.dart';
import 'package:money_lending/core/data/backup/backup_restore_service.dart';
import 'package:money_lending/core/data/backup/backup_serializer.dart';
import 'package:money_lending/core/data/backup/in_memory_file_exchange_service.dart';
import 'package:money_lending/core/data/database/database.dart';
import 'package:money_lending/core/data/repositories/drift_settings_repository.dart';
import 'package:money_lending/core/data/repositories/photo_backup_ledger.dart';
import 'package:money_lending/core/domain/caps.dart';
import 'package:money_lending/core/domain/date_only.dart';
import 'package:money_lending/core/domain/enums.dart';
import 'package:money_lending/core/domain/exceptions.dart';
import 'package:money_lending/core/domain/record_type.dart';
import 'package:money_lending/core/domain/retired_id.dart';
import 'package:money_lending/core/engine/ledger_engine.dart';
import 'package:money_lending/core/media/io_photo_store.dart';
import 'package:money_lending/core/platform/platform_interfaces.dart';
import 'package:money_lending/platform/windows/windows_file_exchange_service.dart';
import 'package:path/path.dart' as p;

class _InMemoryPinSecureStorage implements PinSecureStorage {
  final Map<String, String> _values = {};

  @override
  Future<String?> read(String key) async => _values[key];

  @override
  Future<void> write(String key, String value) async {
    _values[key] = value;
  }

  @override
  Future<void> delete(String key) async {
    _values.remove(key);
  }

  @override
  Future<void> deleteAll() async {
    _values.clear();
  }
}

class _RecordingNotificationService implements NotificationService {
  final List<({String channelId, int id, String title, String body, String payload})>
      posted = [];

  @override
  Future<void> ensureChannels() async {}

  @override
  Future<bool> requestPermissionIfNeeded() async => true;

  @override
  Future<void> post(
    String channelId,
    int notificationId,
    String title,
    String body,
    String routePayload,
  ) async {
    posted.add((
      channelId: channelId,
      id: notificationId,
      title: title,
      body: body,
      payload: routePayload,
    ));
  }

  @override
  Future<void> cancel(int notificationId) async {}

  @override
  Future<String?> getInitialRoutePayload() async => null;

  @override
  void setRoutePayloadHandler(void Function(String payload)? handler) {}
}

Uint8List _makeJpeg({int width = 120, int height = 90}) {
  final image = img.Image(width: width, height: height);
  img.fill(image, color: img.ColorRgb8(60, 120, 200));
  return Uint8List.fromList(img.encodeJpg(image, quality: 85));
}

Uint8List _makePng({int width = 80, int height = 80}) {
  final image = img.Image(width: width, height: height);
  img.fill(image, color: img.ColorRgb8(200, 60, 60));
  return Uint8List.fromList(img.encodePng(image));
}

Future<void> _seedSimpleData(
  AppDatabase db, {
  String borrowerId = 'b-1',
  String borrowerDisplayId = 'CUST26-27-01',
  String recordId = 'r-1',
  String transactionId = 'TRAN072601',
  int principalPaise = 1000000,
  String? photoRelPath,
}) async {
  final now = Clock.nowUtcEpoch();
  await db.into(db.borrowers).insert(
        BorrowersCompanion.insert(
          id: borrowerId,
          displayId: borrowerDisplayId,
          name: 'Seed Borrower',
          phone: const Value('9999999999'),
          address: const Value(''),
          photoFile: Value(photoRelPath),
          createdAt: now,
          updatedAt: now,
        ),
      );
  await db.into(db.records).insert(
        RecordsCompanion.insert(
          id: recordId,
          transactionId: transactionId,
          type: RecordType.borrower,
          borrowerId: Value(borrowerId),
          startDate: const DateOnly(2026, 7, 1),
          principalAmount: Money(principalPaise),
          interestRate: 200,
          status: RecordStatus.active,
          createdAt: now,
          updatedAt: now,
        ),
      );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late Directory tempRoot;
  late Directory appDataDir;
  late String imagesRootPath;
  late AppDatabase db;
  late InMemoryFileExchangeService fakeExchange;
  late IoPhotoStore photoStore;
  late DriftSettingsRepository settingsRepo;
  late _InMemoryPinSecureStorage secureStorage;
  late BackupRestoreService restoreService;
  late BackupCoordinator coordinator;

  setUp(() async {
    Clock.setTestDateTime(DateTime(2026, 9, 20, 10, 15, 30));
    tempRoot = await Directory.systemTemp.createTemp('ml_step10_gates_');
    appDataDir = Directory(p.join(tempRoot.path, 'app_data'));
    imagesRootPath = p.join(appDataDir.path, 'images');
    await Directory(imagesRootPath).create(recursive: true);

    db = AppDatabase.forTesting(openInMemoryConnection());
    fakeExchange = InMemoryFileExchangeService();
    secureStorage = _InMemoryPinSecureStorage();
    photoStore = IoPhotoStore(
      imagesRootPath: imagesRootPath,
      loadReferencedPaths: () async => <String>{},
    );
    settingsRepo = DriftSettingsRepository(db, photoStore: photoStore);
    restoreService = BackupRestoreService(
      db: db,
      fileExchange: fakeExchange,
      imagesRootPath: imagesRootPath,
      keySecureStorage: secureStorage,
    );
    coordinator = BackupCoordinator(
      db: db,
      settingsRepository: settingsRepo,
      fileExchange: fakeExchange,
      photoStore: photoStore,
      restoreService: restoreService,
      photoBackupLedger: PhotoBackupLedger(db),
      keySecureStorage: secureStorage,
      tempDirectoryProvider: () async => tempRoot,
    );
  });

  tearDown(() async {
    Clock.reset();
    await db.close();
    if (await tempRoot.exists()) {
      await tempRoot.delete(recursive: true);
    }
  });

  group('Step 10 — BackupSerializer & 1.6 Wire Format', () {
    test(
      'Zero double keyword in backup_dtos* & backup_serializer; backupStamp & SemVer comparison (1.10 > 1.6)',
      () {
        for (final filePath in [
          'lib/core/data/backup/backup_dtos.dart',
          'lib/core/data/backup/backup_dtos.freezed.dart',
          'lib/core/data/backup/backup_dtos.g.dart',
          'lib/core/data/backup/backup_serializer.dart',
          'lib/core/data/backup/backup_restore_service.dart',
          'lib/core/data/backup/backup_coordinator.dart',
        ]) {
          final lines = File(filePath).readAsLinesSync();
          for (int i = 0; i < lines.length; i++) {
            final t = lines[i].trim();
            if (t.startsWith('//') || t.startsWith('/*')) continue;
            expect(
              RegExp(r'\bdouble\b').hasMatch(t),
              isFalse,
              reason: '$filePath:${i + 1} must not contain keyword double',
            );
          }
        }

        expect(
          backupStamp(DateTime(2026, 9, 20, 10, 15, 30)),
          equals('20260920-101530'),
        );
        final v1_10 = BackupSemVer.tryParse('1.10')!;
        final v1_6 = BackupSemVer.tryParse('1.6')!;
        final v1_5 = BackupSemVer.tryParse('1.5')!;
        expect(v1_10 > v1_6, isTrue);
        expect(v1_6 > v1_5, isTrue);
      },
    );

    test(
      'Version 1.8 rejected with exact R67-9 message leaving existing DB untouched',
      () async {
        await _seedSimpleData(db);
        final futureJson = jsonEncode(<String, Object?>{
          'backupVersion': '1.8',
          'borrowers': <Object?>[],
          'lenders': <Object?>[],
          'records': <Object?>[],
        });

        await expectLater(
          () => restoreService.preparePreviewFromJson(
            futureJson,
            sourceLabel: 'future.json',
          ),
          throwsA(
            isA<BackupVersionUnsupportedException>().having(
              (e) => e.version,
              'version',
              '1.8',
            ),
          ),
        );
        expect((await db.select(db.borrowers).get()).length, equals(1));
      },
    );

    test(
      '1.6 round-trip at caps (100cr, 10kg, 100%), refund payment (negative amount), 0% lend %, D52 integer money/weight',
      () async {
        final now = Clock.nowUtcEpoch();
        await settingsRepo.updateBusinessSettings(
          name: 'Kalyan Jewellers',
          phone: '9876543210',
          address: 'Main Bazaar',
          defaultInterestRate: 10000,
        );
        await db.into(db.itemRates).insert(
              ItemRatesCompanion.insert(
                id: 'rate-gold',
                itemCategory: 'Gold',
                ratePerUnit: const Money(LedgerCaps.maxItemRatePerGramPaise),
                effectiveDate: const DateOnly(2026, 9, 1),
                updatedAt: now,
              ),
            );
        await db.into(db.borrowers).insert(
              BorrowersCompanion.insert(
                id: 'b-cap',
                displayId: 'CUST26-27-01',
                name: 'Cap Borrower',
                phone: const Value('9000000001'),
                address: const Value(''),
                photoFile: const Value('borrowers/CUST26-27-01_abcd1234.jpg'),
                createdAt: now,
                updatedAt: now,
              ),
            );
        await db.into(db.records).insert(
              RecordsCompanion.insert(
                id: 'rec-cap',
                transactionId: 'TRAN092601',
                type: RecordType.borrower,
                borrowerId: const Value('b-cap'),
                startDate: const DateOnly(2026, 1, 1),
                endDate: const Value(null),
                principalAmount: const Money(LedgerCaps.maxPrincipalPaise),
                interestRate: 0,
                status: RecordStatus.active,
                createdAt: now,
                updatedAt: now,
              ),
            );
        await db.into(db.ledgerItems).insert(
              LedgerItemsCompanion.insert(
                id: 'item-cap',
                recordId: 'rec-cap',
                name: 'Heavy bar',
                itemCategory: 'Gold',
                weight: LedgerCaps.maxItemWeightMg,
                purity: 10000,
                rate: const Money(LedgerCaps.maxItemRatePerGramPaise),
                itemValue: const Money(100000000000),
                lendPercentage: 0,
                lendableAmount: Money.zero,
              ),
            );
        await db.into(db.itemImages).insert(
              ItemImagesCompanion.insert(
                id: 'img-1',
                itemId: 'item-cap',
                file: 'ornaments/TRAN092601_xyz98765.jpg',
                createdAt: now,
                sortOrder: 0,
              ),
            );
        await db.into(db.payments).insert(
              PaymentsCompanion.insert(
                id: 'pay-pos',
                recordId: 'rec-cap',
                amount: const Money(50000),
                date: const DateOnly(2026, 2, 1),
                interestPaid: Money.zero,
                principalPaid: const Money(50000),
                paymentId: 'PAY022601',
              ),
            );
        await db.into(db.payments).insert(
              PaymentsCompanion.insert(
                id: 'pay-ref',
                recordId: 'rec-cap',
                amount: const Money(-20000),
                date: const DateOnly(2026, 3, 1),
                interestPaid: Money.zero,
                principalPaid: const Money(-20000),
                paymentId: 'PAY032601',
              ),
            );
        await db.into(db.retiredIds).insert(
              RetiredIdsCompanion.insert(
                kind: IdKind.transaction,
                displayId: 'TRAN012699',
                retiredAt: now,
              ),
            );

        final snap = await BackupRestoreService.readFullSnapshot(db);
        final encoded = BackupSerializer.encodeSnapshot(
          snap,
          exportedAtUtc: DateTime.utc(2026, 9, 20, 4, 45, 30),
        );
        final decodedMap = jsonDecode(encoded) as Map<String, Object?>;
        expect(decodedMap['backupVersion'], equals('1.7'));
        expect(
          (decodedMap['records']! as List).first,
          containsPair('endDate', ''),
        );
        final sMap = decodedMap['settings']! as Map<String, Object?>;
        expect(sMap.containsKey('backupFolder'), isFalse);
        expect(sMap.containsKey('dataRevision'), isFalse);
        expect(sMap.containsKey('lastBackupAt'), isFalse);

        final validated = BackupSerializer.prepareImport(
          encoded,
          today: const DateOnly(2026, 9, 20),
        );
        expect(
          validated.borrowers.single.photoFile,
          equals('borrowers/CUST26-27-01_abcd1234.jpg'),
        );
        expect(
          validated.records.single.principalAmount.paise,
          equals(LedgerCaps.maxPrincipalPaise),
        );
        expect(validated.records.single.endDate, isNull);
        expect(
          validated.records.single.items.single.weightMg,
          equals(LedgerCaps.maxItemWeightMg),
        );
        expect(validated.records.single.items.single.lendPercentageBp, equals(0));
        expect(
          validated.records.single.payments.last.amount.paise,
          equals(-20000),
        );
      },
    );

    test(
      'Strict (>=1.2) rejects 154.325 while legacy (<1.2) rounds and counts; 0.1+0.2 exact paise',
      () {
        final strictBad = jsonEncode(<String, Object?>{
          'backupVersion': '1.6',
          'borrowers': [
            {'id': 'b1', 'displayId': 'CUST26-27-01', 'name': 'A', 'phone': '1'},
          ],
          'lenders': <Object?>[],
          'records': [
            {
              'id': 'r1',
              'transactionId': 'TRAN072601',
              'type': 'borrower',
              'borrowerId': 'b1',
              'startDate': '2026-07-01',
              'endDate': '',
              'principalAmount': 154.325,
              'interestRate': 2,
              'status': 'active',
              'items': <Object?>[],
              'payments': <Object?>[],
            }
          ],
        });
        expect(
          () => BackupSerializer.prepareImport(strictBad),
          throwsA(
            anyOf(
              isA<ImportPrecisionException>(),
              isA<BackupValidationException>(),
            ),
          ),
        );

        final strictOk = jsonEncode(<String, Object?>{
          'backupVersion': '1.6',
          'borrowers': [
            {'id': 'b1', 'displayId': 'CUST26-27-01', 'name': 'A', 'phone': '1'},
          ],
          'lenders': <Object?>[],
          'records': [
            {
              'id': 'r1',
              'transactionId': 'TRAN072601',
              'type': 'borrower',
              'borrowerId': 'b1',
              'startDate': '2026-07-01',
              'endDate': '',
              'principalAmount': 154.30,
              'interestRate': 2,
              'status': 'active',
              'items': <Object?>[],
              'payments': [
                {
                  'id': 'p1',
                  'recordId': 'r1',
                  'amount': 0.1,
                  'date': '2026-07-05',
                  'interestPaid': 0.1,
                  'principalPaid': 0,
                  'paymentId': 'PAY072601',
                },
                {
                  'id': 'p2',
                  'recordId': 'r1',
                  'amount': 0.2,
                  'date': '2026-07-06',
                  'interestPaid': 0.2,
                  'principalPaid': 0,
                  'paymentId': 'PAY072602',
                },
              ],
            }
          ],
        });
        final resOk = BackupSerializer.prepareImport(
          strictOk,
          today: const DateOnly(2026, 7, 10),
        );
        expect(resOk.roundedValueCount, equals(0));
        expect(resOk.records.single.principalAmount.paise, equals(15430));
        final sumPaidPaise = resOk.records.single.payments
            .fold<int>(0, (sum, p) => sum + p.amount.paise);
        expect(sumPaidPaise, equals(30));

        final legacyJson =
            File('test/fixtures/legacy_backup_test.json').readAsStringSync();
        final legacyRes = BackupSerializer.prepareImport(
          legacyJson,
          today: const DateOnly(2026, 9, 20),
        );
        expect(legacyRes.roundedValueCount, greaterThan(0));
        expect(legacyRes.hasInternalIds, isFalse);
        expect(legacyRes.borrowers.length, equals(1));
        expect(legacyRes.lenders.length, equals(2));
        expect(legacyRes.records.first.endDate, isNull);
      },
    );

    test(
      'Fixture backup_1_3_cust_txn_test.json maps CUST-/TXN-, assigns PAY082601 before PAY092601, rounds extra decimals',
      () async {
        final json13 =
            File('test/fixtures/backup_1_3_cust_txn_test.json').readAsStringSync();
        final previewRes = await restoreService.preparePreviewFromJson(
          json13,
          sourceLabel: 'backup_1_3_cust_txn_test.json',
          today: const DateOnly(2026, 9, 20),
        );
        expect(previewRes.preview.isLostCountApproximate, isTrue);
        expect(previewRes.validated.roundedValueCount, greaterThan(0));
        final givenRec = previewRes.validated.records
            .firstWhere((r) => r.type == RecordType.borrower);
        final payIdsSorted = [
          for (final pay in givenRec.payments)
            '${pay.date.toIsoDateString()}:${pay.paymentId}',
        ];
        expect(payIdsSorted, contains('2026-08-05:PAY082601'));
        expect(payIdsSorted, contains('2026-09-03:PAY092601'));
        expect(
          previewRes.validated.borrowers.map((b) => b.name),
          equals(['Sita Devi']),
        );
        expect(
          previewRes.validated.lenders.map((l) => l.name),
          equals(['Mohan Financiers']),
        );
      },
    );

    test(
      'v1-37 1.4 & G.6: century FY boundary (2099/04/01 -> CUST99-00), malformed ID reassignment, TAKEN+customerId rejected when lenders present',
      () {
        final jsonLendersPresentTakenCust = jsonEncode(<String, Object?>{
          'backupVersion': '1.5',
          'customers': [
            {'customerId': 'CUST-0001', 'name': 'X', 'phone': '1'},
          ],
          'lenders': <Object?>[],
          'records': [
            {
              'transactionId': 'TRAN072601',
              'type': 'TAKEN',
              'customerId': 'CUST-0001',
              'date': '2026-07-01',
              'amount': 1000,
              'interestRate': 2,
              'status': 'ACTIVE',
            }
          ],
        });
        expect(
          () => BackupSerializer.prepareImport(jsonLendersPresentTakenCust),
          throwsA(isA<BackupValidationException>()),
        );

        // Malformed non-blank display IDs must be rejected (§1.2, Step 10 Gate)
        final rawMalformed = jsonEncode(<String, Object?>{
          'backupVersion': '1.4',
          'customers': [
            {
              'customerId': 'cust26-27-01',
              'name': 'Future FY',
              'phone': '90000',
              'createdAt': '2099-04-01T10:00:00Z',
            },
          ],
          'records': <Object?>[],
        });
        expect(
          () => BackupSerializer.prepareImport(rawMalformed),
          throwsA(isA<BackupValidationException>()),
        );

        // Blank display IDs are assigned deterministically in ascending timestamp order
        final rawBlankIds = jsonEncode(<String, Object?>{
          'backupVersion': '1.4',
          'customers': [
            {
              'id': 'b-future',
              'customerId': '',
              'name': 'Future FY',
              'phone': '90000',
              'createdAt': '2099-04-01T10:00:00Z',
            },
            {
              'customerId': 'CUST-0002',
              'name': 'March Edge',
              'phone': '90001',
              'createdAt': '2027-03-31T10:00:00Z',
            },
          ],
          'records': [
            {
              'transactionId': 'TXN-000001',
              'type': 'GIVEN',
              'customerId': 'b-future',
              'date': '2027-03-31',
              'amount': 1000,
              'interestRate': 2,
              'status': 'ACTIVE',
              'createdAt': '2027-03-31T10:00:00Z',
              'payments': [
                {
                  'paymentId': '',
                  'date': '2027-04-01',
                  'amount': 100,
                }
              ],
            },
            {
              'transactionId': 'TXN-000002',
              'type': 'TAKEN',
              'customerId': 'CUST-0002',
              'date': '2027-04-01',
              'amount': 500,
              'interestRate': 1,
              'status': 'ACTIVE',
              'createdAt': '2027-04-01T10:00:00Z',
            }
          ],
        });
        final prep = BackupSerializer.prepareImport(
          rawBlankIds,
          today: const DateOnly(2099, 4, 15),
        );
        expect(prep.borrowers.single.displayId, startsWith('CUST99-00-'));
        expect(prep.lenders.single.displayId, startsWith('LEND26-27-'));
        expect(prep.records.first.payments.single.paymentId, equals('PAY042701'));
      },
    );

    test(
      'Exact D60 / D41 vector: <1.5 active re-splits (₹10,000 -> -₹100.00 delta); >=1.5 settled sum mismatch preserved',
      () {
        final jsonLegacyD60 = jsonEncode(<String, Object?>{
          'backupVersion': '1.4',
          'borrowers': [
            {'id': 'b1', 'displayId': 'CUST26-27-01', 'name': 'Ravi', 'phone': '9'},
          ],
          'lenders': <Object?>[],
          'records': [
            {
              'id': 'rec-active',
              'transactionId': 'TRAN012601',
              'type': 'borrower',
              'borrowerId': 'b1',
              'startDate': '2026-01-01',
              'endDate': '',
              'principalAmount': 10000,
              'interestRate': 3,
              'status': 'active',
              'items': <Object?>[],
              'payments': [
                {
                  'id': 'p1',
                  'recordId': 'rec-active',
                  'amount': 700,
                  'date': '2026-03-01',
                  'interestPaid': 700,
                  'principalPaid': 0,
                  'paymentId': 'PAY032601',
                }
              ],
            },
          ],
        });

        final validatedLegacy = BackupSerializer.prepareImport(
          jsonLegacyD60,
          today: const DateOnly(2026, 3, 1),
        );
        expect(validatedLegacy.resplitActiveRecordCount, equals(1));
        expect(validatedLegacy.beforeTotalDue.paise, equals(1000000));
        expect(validatedLegacy.afterTotalDue.paise, equals(990000));
        expect(validatedLegacy.deltaTotalDue.paise, equals(-10000));
        final activeRec = validatedLegacy.records.single;
        expect(activeRec.payments.single.interestPaid.paise, equals(60000));
        expect(activeRec.payments.single.principalPaid.paise, equals(10000));

        final jsonStrictD41 = jsonEncode(<String, Object?>{
          'backupVersion': '1.5',
          'borrowers': [
            {'id': 'b1', 'displayId': 'CUST26-27-01', 'name': 'Ravi', 'phone': '9'},
          ],
          'lenders': <Object?>[],
          'records': [
            {
              'id': 'rec-settled',
              'transactionId': 'TRAN012602',
              'type': 'borrower',
              'borrowerId': 'b1',
              'startDate': '2026-01-01',
              'endDate': '',
              'principalAmount': 10000,
              'interestRate': 3,
              'status': 'settled',
              'settledDate': '2026-03-01',
              'calculatedInterest': 600,
              'items': <Object?>[],
              'payments': [
                {
                  'id': 'p2',
                  'recordId': 'rec-settled',
                  'amount': 10600,
                  'date': '2026-03-01',
                  'interestPaid': 700,
                  'principalPaid': 9800,
                  'paymentId': 'PAY032602',
                }
              ],
            }
          ],
        });

        final validatedStrict = BackupSerializer.prepareImport(
          jsonStrictD41,
          today: const DateOnly(2026, 3, 1),
        );
        expect(validatedStrict.settledSplitMismatchCount, equals(1));
        final settledRec = validatedStrict.records.single;
        expect(settledRec.payments.single.interestPaid.paise, equals(70000));
      },
    );
  });

  group('Step 10 — Crash-Safe Restore, Safety Copies, Photos & Retired IDs', () {
    test(
      'Two-pass link ordering (Lender before Borrower) + dangling link -> null + RetiredIds merge + Undo + Undo of Undo',
      () async {
        await _seedSimpleData(
          db,
          borrowerId: 'local-b',
          borrowerDisplayId: 'CUST26-27-88',
          recordId: 'local-rec',
          transactionId: 'TRAN062688',
        );
        final localImgPath = p.join(
          imagesRootPath,
          'borrowers',
          'CUST26-27-88_old11111.jpg',
        );
        await Directory(p.dirname(localImgPath)).create(recursive: true);
        await File(localImgPath).writeAsBytes(_makeJpeg());
        await (db.update(db.borrowers)..where((b) => b.id.equals('local-b')))
            .write(
          const BorrowersCompanion(
            photoFile: Value('borrowers/CUST26-27-88_old11111.jpg'),
          ),
        );
        await db.into(db.retiredIds).insert(
              RetiredIdsCompanion.insert(
                kind: IdKind.borrower,
                displayId: 'CUST25-26-99',
                retiredAt: 1690000000000,
              ),
            );

        const folder = BackupFolderRef(uriOrPath: 'mem://bkp', displayName: 'bkp');
        fakeExchange.seedFile(
          folder,
          'images/borrowers',
          'CUST26-27-01_new22222.jpg',
          _makeJpeg(),
        );

        final backupJson = jsonEncode(<String, Object?>{
          'backupVersion': '1.6',
          'borrowers': [
            {
              'id': 'b1',
              'displayId': 'CUST26-27-01',
              'name': 'Incoming Borrower',
              'phone': '111',
              'photoFile': 'borrowers/CUST26-27-01_new22222.jpg',
            }
          ],
          'lenders': [
            {
              'id': 'l1',
              'displayId': 'LEND26-27-01',
              'name': 'Incoming Lender',
              'lenderType': 'individual',
              'phone': '222',
            }
          ],
          'records': [
            {
              'id': 'rec-lender',
              'transactionId': 'TRAN072602',
              'type': 'lender',
              'lenderId': 'l1',
              'linkedRecordId': 'rec-borrower',
              'startDate': '2026-07-02',
              'endDate': '',
              'principalAmount': 4000,
              'interestRate': 1,
              'status': 'active',
              'items': [
                {
                  'id': 'item-l',
                  'recordId': 'rec-lender',
                  'name': 'Gold ring',
                  'itemCategory': 'Gold',
                  'weight': 5,
                  'purity': 91.6,
                  'rate': 6000,
                  'itemValue': 27480,
                  'lendPercentage': 80,
                  'lendableAmount': 21984,
                  'sourceItemId': 'missing-item-id',
                  'images': <Object?>[],
                }
              ],
              'payments': <Object?>[],
            },
            {
              'id': 'rec-lender-dangling',
              'transactionId': 'TRAN072603',
              'type': 'lender',
              'lenderId': 'l1',
              'linkedRecordId': 'missing-rec-id',
              'startDate': '2026-07-03',
              'endDate': '',
              'principalAmount': 3000,
              'interestRate': 1,
              'status': 'active',
              'items': <Object?>[],
              'payments': <Object?>[],
            },
            {
              'id': 'rec-borrower',
              'transactionId': 'TRAN072601',
              'type': 'borrower',
              'borrowerId': 'b1',
              'startDate': '2026-07-01',
              'endDate': '',
              'principalAmount': 5000,
              'interestRate': 2,
              'status': 'active',
              'items': <Object?>[],
              'payments': <Object?>[],
            },
          ],
          'retiredIds': [
            {
              'kind': 'borrower',
              'displayId': 'CUST26-27-88',
              'retiredAt': 1700000000000,
            }
          ],
        });

        final prep = await restoreService.preparePreviewFromJson(
          backupJson,
          sourceLabel: 'bkp.json',
        );
        final outcome = await restoreService.executeRestore(
          validated: prep.validated,
          folder: folder,
        );
        expect(outcome.restoredBorrowers, equals(1));
        expect(outcome.restoredLenders, equals(1));
        expect(outcome.lostRecords, equals(1));
        expect(outcome.linksSetToNull, equals(2));
        expect(outcome.restoredPhotos, equals(1));
        expect(
          File(p.join(imagesRootPath, 'borrowers', 'CUST26-27-01_new22222.jpg'))
              .existsSync(),
          isTrue,
        );
        final audits = await db.select(db.recordAudit).get();
        final restoreAudits =
            audits.where((a) => a.action == AuditAction.restore).toList();
        expect(restoreAudits.length, equals(1));
        expect(restoreAudits.single.entityKind, equals(AuditEntityKind.backup));
        final retIds = (await db.select(db.retiredIds).get())
            .map((r) => '${r.kind.value}:${r.displayId}')
            .toSet();
        expect(retIds, contains('borrower:CUST26-27-88'));
        expect(retIds, contains('transaction:TRAN062688'));
        // D76: device's pre-existing retired_ids stay preserved across restore
        expect(retIds, contains('borrower:CUST25-26-99'));

        final safetyCopies = await restoreService.listSafetyCopies();
        expect(safetyCopies.length, equals(1));
        final undoOutcome =
            await restoreService.undoRestoreFromSafety(safetyCopies.first.fileName);
        expect(undoOutcome.restoredPhotos, equals(1));
        expect(
          (await db.select(db.borrowers).get()).single.name,
          equals('Seed Borrower'),
        );

        Clock.setTestDateTime(DateTime(2026, 9, 20, 10, 16, 00));
        final copiesAfterUndo = await restoreService.listSafetyCopies();
        expect(copiesAfterUndo.length, equals(2));
        await restoreService.undoRestoreFromSafety(copiesAfterUndo.first.fileName);
        expect(
          (await db.select(db.borrowers).get()).single.name,
          equals('Incoming Borrower'),
        );
      },
    );

    test(
      'R61-1 Photo rejections (path traversal, invalid D37, >2048px, PNG bytes, >25MB, missing) & photo cap',
      () async {
        const folder = BackupFolderRef(uriOrPath: 'mem://r61', displayName: 'r61');
        fakeExchange.seedFile(folder, 'images/borrowers', 'badname', _makeJpeg());
        fakeExchange.seedFile(
          folder,
          'images/borrowers',
          'CUST26-27-01_big2049x.jpg',
          _makeJpeg(width: 2049, height: 100),
        );
        fakeExchange.seedFile(
          folder,
          'images/ornaments',
          'TRAN072601_pngbytes.jpg',
          _makePng(),
        );
        fakeExchange.seedFile(
          folder,
          'images/ornaments',
          'TRAN072601_ok123456.jpg',
          _makeJpeg(),
        );

        final overCapJson = jsonEncode(<String, Object?>{
          'backupVersion': '1.6',
          'borrowers': <Object?>[],
          'lenders': <Object?>[],
          'records': [
            {
              'id': 'r1',
              'transactionId': 'TRAN072601',
              'type': 'borrower',
              'startDate': '2026-07-01',
              'endDate': '',
              'principalAmount': 100,
              'interestRate': 1,
              'status': 'active',
              'items': [
                {
                  'id': 'i1',
                  'recordId': 'r1',
                  'name': 'Ring',
                  'itemCategory': 'Gold',
                  'weight': 1,
                  'purity': 91.6,
                  'rate': 1000,
                  'itemValue': 916,
                  'lendPercentage': 80,
                  'lendableAmount': 732.8,
                  'images': [
                    for (int idx = 0; idx < 6; idx++)
                      {
                        'id': 'img$idx',
                        'itemId': 'i1',
                        'file': 'ornaments/TRAN072601_a000000$idx.jpg',
                      },
                  ],
                }
              ],
              'payments': <Object?>[],
            }
          ],
        });
        expect(
          () => BackupSerializer.prepareImport(overCapJson),
          throwsA(isA<BackupValidationException>()),
        );

        final r61Json = jsonEncode(<String, Object?>{
          'backupVersion': '1.6',
          'borrowers': [
            {
              'id': 'b-trav',
              'displayId': 'CUST26-27-01',
              'name': 'Traversal',
              'phone': '1',
              'photoFile': '../x.jpg',
            },
            {
              'id': 'b-2049',
              'displayId': 'CUST26-27-02',
              'name': 'TooBig',
              'phone': '2',
              'photoFile': 'borrowers/CUST26-27-01_big2049x.jpg',
            },
          ],
          'lenders': <Object?>[],
          'records': [
            {
              'id': 'r1',
              'transactionId': 'TRAN072601',
              'type': 'borrower',
              'borrowerId': 'b-2049',
              'startDate': '2026-07-01',
              'endDate': '',
              'principalAmount': 1000,
              'interestRate': 2,
              'status': 'active',
              'items': [
                {
                  'id': 'i1',
                  'recordId': 'r1',
                  'name': 'Ring',
                  'itemCategory': 'Gold',
                  'weight': 5,
                  'purity': 91.6,
                  'rate': 5000,
                  'itemValue': 22900,
                  'lendPercentage': 80,
                  'lendableAmount': 18320,
                  'images': [
                    {
                      'id': 'im-png',
                      'itemId': 'i1',
                      'file': 'ornaments/TRAN072601_pngbytes.jpg',
                      'sortOrder': 0,
                    },
                    {
                      'id': 'im-miss',
                      'itemId': 'i1',
                      'file': 'ornaments/TRAN072601_miss9999.jpg',
                      'sortOrder': 1,
                    },
                    {
                      'id': 'im-ok',
                      'itemId': 'i1',
                      'file': 'ornaments/TRAN072601_ok123456.jpg',
                      'sortOrder': 2,
                    },
                  ],
                }
              ],
              'payments': <Object?>[],
            }
          ],
        });
        final prep = await restoreService.preparePreviewFromJson(
          r61Json,
          sourceLabel: 'r61.json',
        );
        final out = await restoreService.executeRestore(
          validated: prep.validated,
          folder: folder,
        );
        expect(out.restoredPhotos, equals(1));
        expect(out.skippedInvalidPhotos, equals(3));
        expect(out.missingPhotos, equals(1));
      },
    );

    test(
      'Crash recovery (R63-4 & R66-12): commit-then-kill finishes swap; kill-before-commit & forced tx failure roll back & sweepOrphans skips restore.pending',
      () async {
        await _seedSimpleData(db);
        const folder = BackupFolderRef(uriOrPath: 'mem://crash', displayName: 'crash');
        fakeExchange.seedFile(
          folder,
          'images/borrowers',
          'CUST26-27-01_crash111.jpg',
          _makeJpeg(),
        );

        final validJson = jsonEncode(<String, Object?>{
          'backupVersion': '1.6',
          'borrowers': [
            {
              'id': 'b-new',
              'displayId': 'CUST26-27-01',
              'name': 'Committed Name',
              'phone': '555',
              'photoFile': 'borrowers/CUST26-27-01_crash111.jpg',
            }
          ],
          'lenders': <Object?>[],
          'records': <Object?>[],
        });
        final prep = await restoreService.preparePreviewFromJson(
          validJson,
          sourceLabel: 'valid.json',
        );

        await expectLater(
          () => restoreService.executeRestore(
            validated: prep.validated,
            folder: folder,
            testFailureInsideTransaction: () async =>
                throw StateError('disk full simulated'),
          ),
          throwsStateError,
        );
        expect(
          (await db.select(db.borrowers).get()).single.name,
          equals('Seed Borrower'),
        );
        expect(Directory(restoreService.imagesNewPath).existsSync(), isFalse);
        expect(File(restoreService.pendingMarkerPath).existsSync(), isFalse);
        expect(
          (await db.select(db.recordAudit).get())
              .where((a) => a.action == AuditAction.restore)
              .isEmpty,
          isTrue,
        );

        await restoreService.executeRestore(
          validated: prep.validated,
          folder: folder,
          simulateCrashAfterCommitBeforeSwap: true,
        );
        expect(File(restoreService.pendingMarkerPath).existsSync(), isTrue);
        expect(Directory(restoreService.imagesNewPath).existsSync(), isTrue);
        expect(await photoStore.sweepOrphans(), equals(0));

        await BackupRestoreService.recoverPendingRestoreIfAny(
          db,
          imagesRootPath: imagesRootPath,
        );
        expect(File(restoreService.pendingMarkerPath).existsSync(), isFalse);
        expect(Directory(restoreService.imagesNewPath).existsSync(), isFalse);
        expect(
          File(p.join(imagesRootPath, 'borrowers', 'CUST26-27-01_crash111.jpg'))
              .existsSync(),
          isTrue,
        );

        await File(restoreService.pendingMarkerPath)
            .writeAsString('uncommitted-token');
        await Directory(p.join(restoreService.imagesNewPath, 'borrowers'))
            .create(recursive: true);
        await File(
          p.join(
            restoreService.imagesNewPath,
            'borrowers',
            'CUST26-27-01_stale000.jpg',
          ),
        ).writeAsBytes(_makeJpeg());
        await BackupRestoreService.recoverPendingRestoreIfAny(
          db,
          imagesRootPath: imagesRootPath,
        );
        expect(File(restoreService.pendingMarkerPath).existsSync(), isFalse);
        expect(Directory(restoreService.imagesNewPath).existsSync(), isFalse);
        expect(
          File(p.join(imagesRootPath, 'borrowers', 'CUST26-27-01_crash111.jpg'))
              .existsSync(),
          isTrue,
        );
      },
    );
  });

  group('Step 10 — Auto-Backup, Windows Folder Round-Trip, Concurrency & Android Manifest', () {
    test(
      'Second backup copies ONLY new photos; real Windows temp folder round-trip, retention=7 & mtime-independent sort',
      () async {
        final winDir = Directory(p.join(tempRoot.path, 'win_backup_folder'));
        await winDir.create(recursive: true);
        const winExchange = WindowsFileExchangeService();
        final winRestore = BackupRestoreService(
          db: db,
          fileExchange: winExchange,
          imagesRootPath: imagesRootPath,
          keySecureStorage: secureStorage,
        );
        final winCoordinator = BackupCoordinator(
          db: db,
          settingsRepository: settingsRepo,
          fileExchange: winExchange,
          photoStore: photoStore,
          restoreService: winRestore,
          photoBackupLedger: PhotoBackupLedger(db),
          keySecureStorage: secureStorage,
          tempDirectoryProvider: () async => tempRoot,
        );

        const imgRel = 'borrowers/2026-09/CUST26-27-01_abcd1234.jpg';
        final imgFile = File(
          p.join(imagesRootPath, 'borrowers', '2026-09', 'CUST26-27-01_abcd1234.jpg'),
        );
        await Directory(p.dirname(imgFile.path)).create(recursive: true);
        await imgFile.writeAsBytes(_makeJpeg());
        await _seedSimpleData(db, photoRelPath: imgRel);

        final winRef =
            BackupFolderRef(uriOrPath: winDir.path, displayName: 'win_backup_folder');
        await winCoordinator.setBackupFolder(winRef);
        await winCoordinator.setupNewBackupKey(
          folder: winRef,
          pbkdf2Iterations: 1000,
        );

        final names = <String>[];
        for (int i = 0; i < 8; i++) {
          Clock.setTestDateTime(DateTime(2026, 9, 20, 10, 0, i));
          final res = await winCoordinator.runFolderBackup();
          expect(res.isEncrypted, isTrue);
          expect(res.fileName.endsWith('.mlbak'), isTrue);
          names.add(res.fileName);
          if (i == 0) {
            expect(res.copiedPhotos, equals(1));
          } else {
            expect(res.copiedPhotos, equals(0));
          }
        }

        final listed = await winRestore.listBackupFiles(winRef);
        expect(listed.length, equals(7));
        expect(listed.first.fileName, equals(names.last));
        expect(listed.any((e) => e.fileName == names.first), isFalse);
        expect(
          File(
            p.join(
              winDir.path,
              'Photos',
              'borrowers',
              '2026-09',
              'CUST26-27-01_abcd1234.jpg.enc',
            ),
          ).existsSync(),
          isTrue,
        );

        await File(p.join(winDir.path, 'Backups', names[1]))
            .setLastModified(DateTime(2030, 1, 1));
        final listedAfterMtime = await winRestore.listBackupFiles(winRef);
        expect(listedAfterMtime.first.fileName, equals(names.last));
      },
    );

    test(
      'Launch 10-min cooldown, background 60-sec rule, concurrent write during backup, failure/recovery metadata & data-only',
      () async {
        const folder = BackupFolderRef(uriOrPath: 'mem://auto', displayName: 'auto');
        await coordinator.setBackupFolder(folder);
        await coordinator.setBackupEncryptionEnabled(false);
        await db.transactionWithDataRevision(() async {
          await _seedSimpleData(db);
        });

        fakeExchange.unwritableFolders.add('mem://auto');
        expect(await coordinator.runAutoBackupOnLaunch(), isNull);
        var s = await settingsRepo.getSettingsOnce();
        expect(s.lastBackupError, isNotNull);
        expect(s.backedUpRevision, equals(0));

        fakeExchange.unwritableFolders.remove('mem://auto');
        final launch1 = await coordinator.runAutoBackupOnLaunch();
        expect(launch1, isNotNull);
        s = await settingsRepo.getSettingsOnce();
        expect(s.lastBackupError, isNull);
        expect(s.backedUpRevision, equals(s.dataRevision));

        Clock.setTestDateTime(DateTime(2026, 9, 20, 10, 17, 0));
        await db.transactionWithDataRevision(() async {
          await (db.update(db.borrowers)..where((b) => b.id.equals('b-1')))
              .write(const BorrowersCompanion(name: Value('Edited')));
        });
        expect(await coordinator.runAutoBackupOnLaunch(), isNull);
        expect(await coordinator.runAutoBackupOnBackground(), isNotNull);

        Clock.setTestDateTime(DateTime(2026, 9, 20, 10, 30, 0));
        await db.transactionWithDataRevision(() async {
          await (db.update(db.borrowers)..where((b) => b.id.equals('b-1')))
              .write(const BorrowersCompanion(name: Value('Before Hook')));
        });
        final resHook = await coordinator.runFolderBackup(
          testAfterSnapshotHook: () async {
            await db.transactionWithDataRevision(() async {
              await (db.update(db.borrowers)..where((b) => b.id.equals('b-1')))
                  .write(const BorrowersCompanion(name: Value('Concurrent Edit')));
            });
          },
        );
        s = await settingsRepo.getSettingsOnce();
        expect(s.dataRevision, greaterThan(resHook.backedUpRevision));
        expect(s.backedUpRevision, equals(resHook.backedUpRevision));

        final prevLastAt = s.lastBackupAt;
        final prevBackedRev = s.backedUpRevision;
        final outPath =
            await coordinator.exportDataOnlyJson(isWindowsPlatform: true);
        expect(outPath, isNotNull);
        expect(fakeExchange.savedAsCalls.length, equals(1));
        s = await settingsRepo.getSettingsOnce();
        expect(s.lastBackupAt, equals(prevLastAt));
        expect(s.backedUpRevision, equals(prevBackedRev));

        fakeExchange.simulateRenameRefusalFallback = true;
        Clock.setTestDateTime(DateTime(2026, 9, 20, 10, 31, 0));
        final fbRes = await coordinator.runFolderBackup();
        expect(fbRes.usedRenameFallback, isTrue);
      },
    );

    test(
      'AndroidManifest sets android:allowBackup="false" and zero broad storage permissions',
      () {
        final manifest =
            File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
        expect(manifest.contains('android:allowBackup="false"'), isTrue);
        expect(manifest.contains('MANAGE_EXTERNAL_STORAGE'), isFalse);
        expect(manifest.contains('WRITE_EXTERNAL_STORAGE'), isFalse);
        expect(manifest.contains('READ_EXTERNAL_STORAGE'), isFalse);
      },
    );

    test(
      'D64/D65/D66: Empty DB skips auto-backup, lastDataBackupFile survives >7 empty backups, notifications post on save/fail, Windows ensureLayout creates subdirs',
      () async {
        final notifications = _RecordingNotificationService();
        final coord = BackupCoordinator(
          db: db,
          settingsRepository: settingsRepo,
          fileExchange: fakeExchange,
          photoStore: photoStore,
          restoreService: restoreService,
          photoBackupLedger: PhotoBackupLedger(db),
          keySecureStorage: secureStorage,
          notificationService: notifications,
          tempDirectoryProvider: () async => tempRoot,
        );
        const folder = BackupFolderRef(uriOrPath: 'mem://d64', displayName: 'd64');
        await coord.setBackupFolder(folder);
        await coord.setupNewBackupKey(folder: folder, pbkdf2Iterations: 1000);

        // Empty DB with raised dataRevision (e.g. business info change) skips auto-backup (D66)
        await settingsRepo.updateBusinessSettings(name: 'Shop Only');
        expect(await coord.runAutoBackupOnLaunch(), isNull);
        expect(notifications.posted, isEmpty);

        // Seed data -> auto-backup runs, ensures D64 layout, sets lastDataBackupFile, posts D65 saved notification
        await db.transactionWithDataRevision(() async {
          await _seedSimpleData(db);
        });
        final ensureLayoutCallsBeforeSave = fakeExchange.ensureLayoutCallCount;
        final savedRes = await coord.runAutoBackupOnLaunch();
        expect(savedRes, isNotNull);
        expect(
          fakeExchange.ensureLayoutCallCount,
          equals(ensureLayoutCallsBeforeSave + 1),
        );
        expect(notifications.posted.length, equals(1));
        expect(notifications.posted.last.id, equals(AppNotificationIds.backupSuccess));
        expect(
          notifications.posted.last.body,
          contains('Documents/MoneyLending'),
        );

        final afterSave = await settingsRepo.getSettingsOnce();
        final protectedName = afterSave.lastDataBackupFile;
        expect(protectedName, equals(savedRes!.fileName));

        // Clear all data, then run 8 manual backups -> protected data backup stays in Backups/
        await settingsRepo.clearAllData();
        for (var i = 1; i <= 8; i++) {
          Clock.setTestDateTime(DateTime(2026, 9, 21, 10, 0, i));
          await coord.runFolderBackup();
        }
        final listedAfterPrune = await restoreService.listBackupFiles(folder);
        expect(
          listedAfterPrune.any((e) => e.fileName == protectedName),
          isTrue,
        );

        // Failure on auto-backup posts D65 failure notification
        await db.transactionWithDataRevision(() async {
          await _seedSimpleData(db, borrowerId: 'b-2', recordId: 'r-2');
        });
        fakeExchange.unwritableFolders.add('mem://d64');
        Clock.setTestDateTime(DateTime(2026, 9, 22, 10, 0, 0));
        expect(await coord.runAutoBackupOnLaunch(), isNull);
        expect(notifications.posted.last.id, equals(AppNotificationIds.backupFailed));
        expect(notifications.posted.last.body, startsWith('Backup failed:'));

        // Windows ensureLayout creates Backups/, Photos/borrowers/, Photos/ornaments/
        final winDir = Directory(p.join(tempRoot.path, 'win_layout_test'));
        await winDir.create(recursive: true);
        const winEx = WindowsFileExchangeService();
        final winRef = BackupFolderRef(uriOrPath: winDir.path, displayName: 'win_layout_test');
        expect(await winEx.isInsideAppData(winRef), isFalse);
        await winEx.ensureLayout(winRef);
        expect(Directory(p.join(winDir.path, 'Backups')).existsSync(), isTrue);
        expect(Directory(p.join(winDir.path, 'Photos', 'borrowers')).existsSync(), isTrue);
        expect(Directory(p.join(winDir.path, 'Photos', 'ornaments')).existsSync(), isTrue);

        // ensureDefaultBackupFolderOnStartup auto-sets & creates layout when unset
        await settingsRepo.resetApp();
        fakeExchange.defaultBackupFolder =
            const BackupFolderRef(uriOrPath: 'mem://win_docs', displayName: r'Documents\MoneyLending');
        final prevLayoutCount = fakeExchange.ensureLayoutCallCount;
        await coord.ensureDefaultBackupFolderOnStartup();
        final postStartupSettings = await settingsRepo.getSettingsOnce();
        expect(
          decodeBackupFolderRef(postStartupSettings.backupFolder)?.uriOrPath,
          equals('mem://win_docs'),
        );
        expect(fakeExchange.ensureLayoutCallCount, equals(prevLayoutCount + 1));
      },
    );

    test(
      'D84 manifest SHA-256 verification, D75 sortOrder, D81 defaultItemCategory, D91 hashes, and D79 custody-link rejections',
      () async {
        final db = AppDatabase.inMemory();
        addTearDown(db.close);
        final settingsRepo = DriftSettingsRepository(db);
        final now = DateTime.utc(2026, 9, 20, 10, 0, 0).millisecondsSinceEpoch;
        await settingsRepo.getSettingsOnce();

        await db.into(db.borrowers).insert(
              BorrowersCompanion.insert(
                id: 'b-d84',
                displayId: 'CUST26-27-01',
                name: 'D84 Borrower',
                createdAt: now,
                updatedAt: now,
              ),
            );
        await db.into(db.records).insert(
              RecordsCompanion.insert(
                id: 'r-d84',
                transactionId: 'TRAN092601',
                txnSeq: const Value(1),
                type: RecordType.borrower,
                borrowerId: const Value('b-d84'),
                startDate: const DateOnly(2026, 9, 1),
                principalAmount: const Money(500000),
                interestRate: 200,
                status: RecordStatus.active,
                createdAt: now,
                updatedAt: now,
              ),
            );
        await db.into(db.ledgerItems).insert(
              LedgerItemsCompanion.insert(
                id: 'i-d84-2',
                recordId: 'r-d84',
                name: 'Second',
                itemCategory: 'Gold',
                weight: 1000,
                purity: 9160,
                rate: const Money(700000),
                itemValue: const Money(641200),
                lendPercentage: 7500,
                lendableAmount: const Money(480900),
                sortOrder: const Value(1),
              ),
            );
        await db.into(db.ledgerItems).insert(
              LedgerItemsCompanion.insert(
                id: 'i-d84-1',
                recordId: 'r-d84',
                name: 'First',
                itemCategory: 'Gold',
                weight: 2000,
                purity: 9160,
                rate: const Money(700000),
                itemValue: const Money(1282400),
                lendPercentage: 7500,
                lendableAmount: const Money(961800),
                sortOrder: const Value(0),
              ),
            );

        final snap = await BackupRestoreService.readFullSnapshot(db);
        final withManifest = await BackupSerializer.encodeSnapshotWithManifest(
          snap,
          exportedAtUtc: DateTime.utc(2026, 9, 20, 10, 0, 0),
        );
        final utf8Str = utf8.decode(withManifest.utf8Bytes);
        expect(utf8Str.contains('\n'), isFalse);
        expect(utf8Str.contains(',"manifest":{'), isTrue);

        final validated = await BackupSerializer.prepareImportFromUtf8Bytes(
          withManifest.utf8Bytes,
          today: const DateOnly(2026, 9, 20),
          expectedLiveSnapshot: snap,
        );
        expect(validated.hasManifest, isTrue);
        expect(validated.manifest, equals(withManifest.manifest));
        expect(
          [for (final i in validated.records.single.items) i.name],
          equals(const ['First', 'Second']),
        );

        // Tamper one byte in payload before manifest -> BackupDamagedException
        final tampered = Uint8List.fromList(withManifest.utf8Bytes);
        tampered[20] = tampered[20] == 0x20 ? 0x21 : 0x20;
        await expectLater(
          BackupSerializer.prepareImportFromUtf8Bytes(
            tampered,
            today: const DateOnly(2026, 9, 20),
          ),
          throwsA(isA<BackupDamagedException>()),
        );

        // D81: unknown defaultItemCategory falls back to Gold
        final unknownCatJson = jsonEncode(<String, Object?>{
          'backupVersion': '1.6',
          'settings': {
            'name': 'Shop',
            'defaultInterestRate': 2,
            'defaultItemCategory': 'Platinum',
          },
          'itemRates': <Object?>[],
          'borrowers': <Object?>[],
          'lenders': <Object?>[],
          'records': <Object?>[],
          'retiredIds': <Object?>[],
        });
        final unknownCatRes = BackupSerializer.prepareImport(unknownCatJson);
        expect(unknownCatRes.resolvedDefaultItemCategory, equals('Gold'));

        // D79: Borrower item with sourceItemId is rejected naming transactionId
        final badBorrowerItemJson = jsonEncode(<String, Object?>{
          'backupVersion': '1.6',
          'borrowers': [
            {'id': 'b1', 'displayId': 'CUST26-27-01', 'name': 'A'},
          ],
          'lenders': <Object?>[],
          'records': [
            {
              'id': 'rb1',
              'transactionId': 'TRAN092699',
              'type': 'borrower',
              'borrowerId': 'b1',
              'startDate': '2026-09-01T00:00:00',
              'endDate': '',
              'principalAmount': 1000,
              'interestRate': 2,
              'status': 'active',
              'items': [
                {
                  'id': 'ib1',
                  'name': 'Ring',
                  'itemCategory': 'Gold',
                  'weight': 1,
                  'purity': 100,
                  'rate': 1000,
                  'itemValue': 1000,
                  'lendPercentage': 80,
                  'lendableAmount': 800,
                  'sourceItemId': 'other-item',
                },
              ],
            },
          ],
        });
        expect(
          () => BackupSerializer.prepareImport(badBorrowerItemJson),
          throwsA(
            isA<BackupValidationException>().having(
              (e) => e.transactionId,
              'transactionId',
              'TRAN092699',
            ),
          ),
        );
      },
    );
  });
}
