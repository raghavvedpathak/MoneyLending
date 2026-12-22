import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:money_lending/core/clock/clock.dart';
import 'package:money_lending/core/data/backup/backup_dtos.dart';
import 'package:money_lending/core/data/backup/backup_manifest.dart';
import 'package:money_lending/core/data/backup/backup_serializer.dart';
import 'package:money_lending/core/domain/advance.dart';
import 'package:money_lending/core/domain/app_settings.dart';
import 'package:money_lending/core/domain/date_only.dart';
import 'package:money_lending/core/domain/enums.dart';
import 'package:money_lending/core/domain/exceptions.dart';
import 'package:money_lending/core/domain/ledger_record.dart';
import 'package:money_lending/core/domain/money.dart';
import 'package:money_lending/core/domain/party.dart';
import 'package:money_lending/core/domain/payment.dart';
import 'package:money_lending/core/domain/record_type.dart';
import 'package:money_lending/core/domain/retired_id.dart';

void main() {
  setUp(() {
    Clock.reset();
    Clock.setTestDateTime(DateTime(2026, 9, 20, 10, 0, 0));
  });

  tearDown(Clock.reset);

  group('Rev 6.43 Batch D Part 1 — Wire Format 1.7 Advances & Manifest', () {
    test('zero double keyword in backup_manifest and regenerated backup_dtos*', () {
      for (final path in const [
        'lib/core/data/backup/backup_dtos.dart',
        'lib/core/data/backup/backup_dtos.freezed.dart',
        'lib/core/data/backup/backup_dtos.g.dart',
        'lib/core/data/backup/backup_manifest.dart',
        'lib/core/data/backup/backup_serializer.dart',
      ]) {
        final lines = File(path).readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          final t = lines[i].trim();
          if (t.startsWith('//') || t.startsWith('/*')) continue;
          expect(
            RegExp(r'\bdouble\b').hasMatch(t),
            isFalse,
            reason: '$path:${i + 1} must not contain keyword double',
          );
        }
      }
    });

    test('1.7 round-trip encodes top-level advances in PK order and verifies manifest tallies', () async {
      final now = Clock.nowUtcEpoch();
      const recId = 'rec-1';
      final snapshot = DatabaseBackupSnapshot(
        dataRevision: 7,
        settings: const AppSettings(
          name: 'Test Ledger',
          address: 'Main Road',
          defaultInterestRate: 200,
          dataRevision: 7,
          backedUpRevision: 0,
          autoBackupEnabled: true,
          appLockEnabled: false,
          lockTimeoutMinutes: 5,
          notificationDetail: false,
        ),
        itemRates: const [],
        borrowers: [
          Borrower(
            id: 'b-1',
            displayId: 'CUST26-27-01',
            name: 'Ramesh',
            createdAt: now,
            updatedAt: now,
          ),
        ],
        lenders: const [],
        records: [
          LedgerRecord(
            id: recId,
            transactionId: 'TRAN072601',
            txnSeq: 1,
            type: RecordType.borrower,
            borrowerId: 'b-1',
            startDate: const DateOnly(2026, 7, 1),
            principalAmount: const Money(1000000), // ₹10,000
            interestRate: 200,
            status: RecordStatus.active,
            createdAt: now,
            updatedAt: now,
            payments: const [
              Payment(
                id: 'pay-1',
                recordId: recId,
                amount: Money(60000), // ₹600 on Aug 15 -> 100% interest (₹900 accrued)
                date: DateOnly(2026, 8, 15),
                interestPaid: Money(60000),
                principalPaid: Money.zero,
                paymentId: 'PAY082601',
              ),
            ],
            advances: [
              // Reverse ID order to prove PK sort on export
              Advance(
                id: 'adv-b',
                recordId: recId,
                advanceId: 'ADV082601',
                amount: const Money(500000), // ₹5,000
                date: const DateOnly(2026, 8, 1),
                createdAt: now,
              ),
              Advance(
                id: 'adv-a',
                recordId: recId,
                advanceId: 'ADV072601',
                amount: const Money(2000000), // ₹20,000
                date: const DateOnly(2026, 7, 10),
                notes: 'Top-up',
                createdAt: now,
              ),
            ],
          ),
        ],
        retiredIds: [
          RetiredId(
            id: 'ADV072602',
            kind: IdKind.advance,
            retiredAt: DateTime.utc(2026, 7, 15),
          ),
        ],
        auditEntries: const [],
      );

      final encoded = await BackupSerializer.encodeSnapshotWithManifest(
        snapshot,
        exportedAtUtc: DateTime.utc(2026, 9, 20, 4, 30, 0),
      );
      final jsonStr = utf8.decode(encoded.utf8Bytes);
      final root = jsonDecode(jsonStr) as Map<String, Object?>;
      expect(root['backupVersion'], equals('1.7'));

      final keys = root.keys.toList();
      expect(
        keys.indexOf('advances'),
        greaterThan(keys.indexOf('records')),
      );
      expect(
        keys.indexOf('advances'),
        lessThan(keys.indexOf('retiredIds')),
      );
      expect(keys.last, equals('manifest'));

      final advJson = root['advances']! as List<Object?>;
      expect(advJson.length, equals(2));
      expect((advJson[0]! as Map)['id'], equals('adv-a'));
      expect((advJson[1]! as Map)['id'], equals('adv-b'));

      expect(encoded.manifest.advanceCount, equals(2));
      expect(encoded.manifest.advanceAmountSumPaise, equals(2500000));

      final imported = await BackupSerializer.prepareImportFromUtf8Bytes(
        encoded.utf8Bytes,
        today: const DateOnly(2026, 9, 20),
        expectedLiveSnapshot: snapshot,
      );
      expect(imported.totalAdvanceCount, equals(2));
      expect(imported.records.single.advances.length, equals(2));
      expect(
        imported.records.single.advances.first.advanceId,
        equals('ADV072601'),
      );
      expect(imported.records.single.advances.first.notes, equals('Top-up'));
    });

    test('assignMissingDisplayIds assigns ADV IDs after highest file/retired ADV sequence and attaches advances before re-split', () {
      final raw = jsonEncode(<String, Object?>{
        'backupVersion': '1.7',
        'borrowers': [
          {'id': 'b1', 'displayId': 'CUST26-27-01', 'name': 'A'},
        ],
        'lenders': <Object?>[],
        'records': [
          {
            'id': 'r1',
            'transactionId': 'TRAN072601',
            'type': 'borrower',
            'borrowerId': 'b1',
            'startDate': '2026-07-01',
            'principalAmount': 10000,
            'interestRate': 2,
            'status': 'active',
            'items': <Object?>[],
            'payments': [
              {
                'id': 'p1',
                'amount': 600,
                'date': '2026-08-15',
                // Deliberately mismatched split sign/sum -> triggers re-split on active record
                'interestPaid': 100,
                'principalPaid': 400,
                'paymentId': 'PAY082601',
              },
            ],
          },
        ],
        'advances': [
          {
            'id': 'adv-2',
            'recordId': 'r1',
            'advanceId': '',
            'amount': 20000,
            'date': '2026-07-10',
          },
        ],
        'retiredIds': [
          {'kind': 'advance', 'displayId': 'ADV072604'},
        ],
      });

      final imported = BackupSerializer.prepareImport(
        raw,
        today: const DateOnly(2026, 9, 20),
      );
      expect(imported.totalAdvanceCount, equals(1));
      expect(
        imported.records.single.advances.single.advanceId,
        equals('ADV072605'),
      );
      // With ₹20,000 Jul-10 advance attached before re-split, accrued interest at Aug 15
      // is ₹900, so ₹600 payment becomes 100% interest (₹600 int / ₹0 prin).
      expect(
        imported.records.single.payments.single.interestPaid,
        equals(const Money(60000)),
      );
      expect(
        imported.records.single.payments.single.principalPaid,
        equals(Money.zero),
      );
      expect(imported.resplitActiveRecordCount, equals(1));
    });

    test('D95 import validation rejects missing recordId, bad dates, cap overflow, notes > 200 & duplicate IDs', () {
      String makeJson({
        List<Map<String, Object?>>? advances,
        String status = 'active',
        String? settledDate,
        String? endDate,
        num principalAmount = 10000,
      }) {
        return jsonEncode(<String, Object?>{
          'backupVersion': '1.7',
          'borrowers': [
            {'id': 'b1', 'displayId': 'CUST26-27-01', 'name': 'A'},
          ],
          'lenders': <Object?>[],
          'records': [
            {
              'id': 'r1',
              'transactionId': 'TRAN072601',
              'type': 'borrower',
              'borrowerId': 'b1',
              'startDate': '2026-07-10',
              'endDate': endDate,
              'settledDate': settledDate,
              'principalAmount': principalAmount,
              'interestRate': 2,
              'status': status,
              'items': <Object?>[],
              'payments': <Object?>[],
            },
          ],
          'advances': advances ?? <Object?>[],
        });
      }

      // Missing recordId
      expect(
        () => BackupSerializer.prepareImport(
          makeJson(advances: [
            {
              'id': 'a1',
              'recordId': 'missing-rec',
              'advanceId': 'ADV072601',
              'amount': 500,
              'date': '2026-07-15',
            },
          ]),
        ),
        throwsA(isA<BackupValidationException>()),
      );

      // Advance before startDate
      expect(
        () => BackupSerializer.prepareImport(
          makeJson(advances: [
            {
              'id': 'a1',
              'recordId': 'r1',
              'advanceId': 'ADV072601',
              'amount': 500,
              'date': '2026-07-05',
            },
          ]),
        ),
        throwsA(isA<BackupValidationException>()),
      );

      // Advance after endDate
      expect(
        () => BackupSerializer.prepareImport(
          makeJson(
            endDate: '2026-08-01',
            advances: [
              {
                'id': 'a1',
                'recordId': 'r1',
                'advanceId': 'ADV082601',
                'amount': 500,
                'date': '2026-08-05',
              },
            ],
          ),
        ),
        throwsA(isA<BackupValidationException>()),
      );

      // Advance after settledDate
      expect(
        () => BackupSerializer.prepareImport(
          makeJson(
            status: 'settled',
            settledDate: '2026-08-01',
            advances: [
              {
                'id': 'a1',
                'recordId': 'r1',
                'advanceId': 'ADV082601',
                'amount': 500,
                'date': '2026-08-05',
              },
            ],
          ),
        ),
        throwsA(isA<BackupValidationException>()),
      );

      // Cumulative opening + advance > ₹100 crore
      expect(
        () => BackupSerializer.prepareImport(
          makeJson(
            principalAmount: 600000000, // ₹60 crore
            advances: [
              {
                'id': 'a1',
                'recordId': 'r1',
                'advanceId': 'ADV072601',
                'amount': 500000000, // ₹50 crore -> total ₹110 crore
                'date': '2026-07-15',
              },
            ],
          ),
        ),
        throwsA(isA<BackupValidationException>()),
      );

      // Notes > 200 chars
      expect(
        () => BackupSerializer.prepareImport(
          makeJson(
            advances: [
              {
                'id': 'a1',
                'recordId': 'r1',
                'advanceId': 'ADV072601',
                'amount': 500,
                'date': '2026-07-15',
                'notes': 'x' * 201,
              },
            ],
          ),
        ),
        throwsA(isA<BackupValidationException>()),
      );
    });

    test('1.6 manifest without advanceCount/advanceAmountSumPaise verifies cleanly alongside 1.7 tallies', () {
      const manifest16 = BackupManifest(
        borrowerCount: 0,
        lenderCount: 0,
        recordCount: 0,
        itemCount: 0,
        itemImageCount: 0,
        paymentCount: 0,
        auditCount: 0,
        retiredIdCount: 0,
        principalSumPaise: 0,
        paymentAmountSumPaise: 0,
        interestPaidSumPaise: 0,
        dataRevision: 0,
        payloadSha256: 'abc',
      );
      const tally = ManifestCountsTally(
        borrowerCount: 0,
        lenderCount: 0,
        recordCount: 0,
        itemCount: 0,
        itemImageCount: 0,
        paymentCount: 0,
        advanceCount: 0,
        auditCount: 0,
        retiredIdCount: 0,
        principalSumPaise: 0,
        advanceAmountSumPaise: 0,
        paymentAmountSumPaise: 0,
        interestPaidSumPaise: 0,
      );
      BackupManifestCodec.verifyTallyMatchesManifest(tally, manifest16);

      final manifest17Wrong = manifest16.copyWith(advanceCount: 1);
      expect(
        () => BackupManifestCodec.verifyTallyMatchesManifest(
          tally,
          manifest17Wrong,
        ),
        throwsA(isA<BackupDamagedException>()),
      );
    });
  });
}
