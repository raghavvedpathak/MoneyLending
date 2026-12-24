import 'dart:io';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_lending/core/clock/clock.dart';
import 'package:money_lending/core/data/database/database.dart';
import 'package:money_lending/core/data/providers/repository_providers.dart';
import 'package:money_lending/core/data/repositories/drift_borrower_repository.dart';
import 'package:money_lending/core/data/repositories/drift_item_rate_repository.dart';
import 'package:money_lending/core/data/repositories/drift_lender_repository.dart';
import 'package:money_lending/core/data/repositories/drift_record_repository.dart';
import 'package:money_lending/core/domain/date_only.dart';
import 'package:money_lending/core/domain/enums.dart';
import 'package:money_lending/core/domain/ledger_record.dart';
import 'package:money_lending/core/domain/party.dart' as domain_party;
import 'package:money_lending/core/domain/payment.dart' as domain_payment;
import 'package:money_lending/core/domain/record_draft.dart';
import 'package:money_lending/core/domain/record_type.dart';
import 'package:money_lending/core/domain/risk.dart' as domain_risk;
import 'package:money_lending/core/engine/ledger_engine.dart';
import 'package:path/path.dart' as p;

void main() {
  setUp(() {
    Clock.reset();
    Clock.setTestDateTime(DateTime(2026, 9, 20, 10, 0, 0));
  });

  tearDown(Clock.reset);

  group('§4 Step 4 Gate: Repository Providers keepAlive Verification', () {
    test('Every repository provider stays keepAlive across watch calls with a dispose gap', () async {
      final tempDir = await Directory.systemTemp.createTemp('ml_keepalive_');
      addTearDown(() async {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      });

      final db = AppDatabase.inMemory();
      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          imagesRootPathProvider.overrideWithValue(p.join(tempDir.path, 'images')),
        ],
      );
      addTearDown(container.dispose);

      Future<void> verifyKeepAlive<T>(Provider<T> provider, String name) async {
        final sub1 = container.listen(provider, (_, _) {});
        final inst1 = sub1.read();
        sub1.close();

        // Pump a dispose gap
        await Future<void>.delayed(const Duration(milliseconds: 50));

        final sub2 = container.listen(provider, (_, _) {});
        final inst2 = sub2.read();
        sub2.close();

        expect(
          identical(inst1, inst2),
          isTrue,
          reason: '$name MUST be keepAlive: true so in-process locks are never recreated',
        );
      }

      await verifyKeepAlive(appDatabaseProvider, 'appDatabaseProvider');
      await verifyKeepAlive(insertLockProvider, 'insertLockProvider');
      await verifyKeepAlive(rateUpsertLockProvider, 'rateUpsertLockProvider');
      await verifyKeepAlive(photoStoreProvider, 'photoStoreProvider');
      await verifyKeepAlive(auditRepositoryProvider, 'auditRepositoryProvider');
      await verifyKeepAlive(borrowerRepositoryProvider, 'borrowerRepositoryProvider');
      await verifyKeepAlive(lenderRepositoryProvider, 'lenderRepositoryProvider');
      await verifyKeepAlive(recordRepositoryProvider, 'recordRepositoryProvider');
      await verifyKeepAlive(settingsRepositoryProvider, 'settingsRepositoryProvider');
      await verifyKeepAlive(itemRateRepositoryProvider, 'itemRateRepositoryProvider');
    });
  });

  group('§4 Step 4 Gate: Concurrency across two independent DB connections', () {
    test('Two independent connections inserting simultaneously produce zero duplicate IDs', () async {
      final prevWarnSetting = driftRuntimeOptions.dontWarnAboutMultipleDatabases;
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      addTearDown(() {
        driftRuntimeOptions.dontWarnAboutMultipleDatabases = prevWarnSetting;
      });

      final tempDir = await Directory.systemTemp.createTemp('ml_concurrency_');
      final dbFile = File(p.join(tempDir.path, 'concurrent.sqlite'));

      final db1 = AppDatabase.forTesting(openFileConnection(dbFile));
      final db2 = AppDatabase.forTesting(openFileConnection(dbFile));

      addTearDown(() async {
        await db1.close();
        await db2.close();
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      });

      // Verify SQLite PRAGMAs on both connections
      final fk1 = await db1.customSelect('PRAGMA foreign_keys;').getSingle();
      final wal1 = await db1.customSelect('PRAGMA journal_mode;').getSingle();
      final busy1 = await db1.customSelect('PRAGMA busy_timeout;').getSingle();
      expect(fk1.read<int>('foreign_keys'), equals(1));
      expect(wal1.read<String>('journal_mode').toLowerCase(), equals('wal'));
      expect(busy1.read<int>('timeout'), equals(5000));

      // Separate repository instances with separate in-process locks to prove
      // DB BEGIN IMMEDIATE + unique indexes + retry enforce uniqueness across isolates/processes!
      final bRepo1 = DriftBorrowerRepository(db1);
      final bRepo2 = DriftBorrowerRepository(db2);
      final lRepo1 = DriftLenderRepository(db1);
      final lRepo2 = DriftLenderRepository(db2);
      final rRepo1 = DriftRecordRepository(db1);
      final rRepo2 = DriftRecordRepository(db2);
      final rateRepo1 = DriftItemRateRepository(db1);
      final rateRepo2 = DriftItemRateRepository(db2);

      // 1. Concurrent borrower inserts across db1 and db2
      final borrowerFutures = <Future<domain_party.Borrower>>[];
      for (int i = 0; i < 6; i++) {
        final repo = i.isEven ? bRepo1 : bRepo2;
        borrowerFutures.add(repo.insertBorrowerWithSequence(
          name: 'Borrower $i',
          phone: '900000000$i',
        ));
      }
      final borrowers = await Future.wait(borrowerFutures);
      final borrowerIds = borrowers.map((b) => b.displayId).toSet();
      expect(borrowerIds.length, equals(6));
      expect(
        borrowerIds,
        containsAll([
          'CUST26-27-01',
          'CUST26-27-02',
          'CUST26-27-03',
          'CUST26-27-04',
          'CUST26-27-05',
          'CUST26-27-06',
        ]),
      );

      // 2. Concurrent lender inserts across db1 and db2
      final lenderFutures = <Future<domain_party.Lender>>[];
      for (int i = 0; i < 4; i++) {
        final repo = i.isEven ? lRepo1 : lRepo2;
        lenderFutures.add(repo.insertLenderWithSequence(
          lenderType: LenderType.individual,
          name: 'Lender $i',
          phone: '800000000$i',
        ));
      }
      final lenders = await Future.wait(lenderFutures);
      final lenderIds = lenders.map((l) => l.displayId).toSet();
      expect(lenderIds.length, equals(4));

      // 3. Concurrent record inserts across db1 and db2
      final borrowerId = borrowers.first.id;
      final recordFutures = <Future<LedgerRecord>>[];
      for (int i = 0; i < 8; i++) {
        final repo = i.isEven ? rRepo1 : rRepo2;
        recordFutures.add(repo.insertRecordWithSequence(
          RecordDraft(
            type: RecordType.borrower,
            borrowerId: borrowerId,
            startDate: const DateOnly(2026, 9, 20),
            principalAmount: const Money(100000),
            interestRate: 200,
          ),
          const [],
        ));
      }
      final records = await Future.wait(recordFutures);
      final txIds = records.map((r) => r.transactionId).toSet();
      expect(txIds.length, equals(8));
      expect(
        txIds,
        containsAll([
          'TRAN092601',
          'TRAN092602',
          'TRAN092603',
          'TRAN092604',
          'TRAN092605',
          'TRAN092606',
          'TRAN092607',
          'TRAN092608',
        ]),
      );

      // 4. Concurrent payment inserts on separate records sharing prefix PAY0926
      final payFutures = <Future<domain_payment.Payment>>[];
      for (int i = 0; i < 6; i++) {
        final repo = i.isEven ? rRepo1 : rRepo2;
        final rec = records[i];
        payFutures.add(repo.addPayment(
          recordId: rec.id,
          amount: const Money(10000),
          date: const DateOnly(2026, 9, 20),
          loadedUpdatedAt: rec.updatedAt,
        ));
      }
      final payments = await Future.wait(payFutures);
      final payIds = payments.map((p) => p.paymentId).whereType<String>().toSet();
      expect(payIds.length, equals(6));

      // 5. Concurrent rate upserts on same category + date
      await Future.wait([
        rateRepo1.upsertRate(const domain_risk.ItemRate(
          id: '',
          itemCategory: 'Gold',
          ratePerUnit: Money(700000),
          effectiveDate: DateOnly(2026, 9, 20),
          updatedAt: 0,
        )),
        rateRepo2.upsertRate(const domain_risk.ItemRate(
          id: '',
          itemCategory: 'gold',
          ratePerUnit: Money(710000),
          effectiveDate: DateOnly(2026, 9, 20),
          updatedAt: 0,
        )),
      ]);
      final rates = await rateRepo1.getCurrentRatesOnce();
      expect(rates.length, equals(1));
      expect(rates.first.ratePerUnit.paise, anyOf(700000, 710000));
    });
  });
}
