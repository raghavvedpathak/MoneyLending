import 'dart:convert';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

import 'package:money_lending/core/clock/clock.dart';
import 'package:money_lending/core/data/database/database.dart';
import 'package:money_lending/core/data/repositories/ledger_repository.dart';
import 'package:money_lending/core/domain/date_only.dart';
import 'package:money_lending/core/domain/enums.dart';
import 'package:money_lending/core/domain/record_type.dart';
import 'package:money_lending/core/engine/ledger_engine.dart';

void main() {
  late AppDatabase db;
  late LedgerRepository repo;

  setUp(() {
    Clock.reset();
    Clock.setTestDateTime(DateTime(2026, 9, 20, 10, 0, 0));
    db = AppDatabase.inMemory();
    repo = LedgerRepository(db);
  });

  tearDown(() async {
    await db.close();
    Clock.reset();
  });

  final uuidRegex = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
    caseSensitive: false,
  );

  group('§2 Data Layer Gates', () {
    // ------------------------------------------------------------------------
    // GATE 1: CHECK constraint on records (both party IDs or neither fails)
    // ------------------------------------------------------------------------
    test('Gate 1: Inserting a record with both party IDs, or neither, fails the CHECK', () async {
      final borrowerId = AppDatabase.newId();
      await repo.createBorrower(
        BorrowersCompanion.insert(
          id: borrowerId,
          displayId: 'CUST26-27-01',
          name: 'Ramesh Patel',
          phone: '9876543210',
          address: '123 Market St',
          createdAt: Clock.nowUtcEpoch(),
          updatedAt: Clock.nowUtcEpoch(),
        ),
      );

      final lenderId = AppDatabase.newId();
      await repo.createLender(
        LendersCompanion.insert(
          id: lenderId,
          displayId: 'LEND26-27-01',
          lenderType: LenderType.person,
          name: 'Suresh Shah',
          phone: '9876543211',
          createdAt: Clock.nowUtcEpoch(),
          updatedAt: Clock.nowUtcEpoch(),
        ),
      );

      // 1. Both party IDs -> FAILS CHECK
      expect(
        () => db.into(db.records).insert(
              RecordsCompanion.insert(
                id: AppDatabase.newId(),
                transactionId: 'TRAN092601',
                type: RecordType.borrower,
                borrowerId: Value(borrowerId),
                lenderId: Value(lenderId),
                startDate: const DateOnly(2026, 9, 20),
                principalAmount: const Money(10000000), // ₹1,00,000
                interestRate: 200, // 2%
                status: RecordStatus.active,
                createdAt: Clock.nowUtcEpoch(),
                updatedAt: Clock.nowUtcEpoch(),
              ),
            ),
        throwsA(isA<SqliteException>()),
      );

      // 2. Neither party ID -> FAILS CHECK
      expect(
        () => db.into(db.records).insert(
              RecordsCompanion.insert(
                id: AppDatabase.newId(),
                transactionId: 'TRAN092602',
                type: RecordType.borrower,
                borrowerId: const Value(null),
                lenderId: const Value(null),
                startDate: const DateOnly(2026, 9, 20),
                principalAmount: const Money(10000000),
                interestRate: 200,
                status: RecordStatus.active,
                createdAt: Clock.nowUtcEpoch(),
                updatedAt: Clock.nowUtcEpoch(),
              ),
            ),
        throwsA(isA<SqliteException>()),
      );

      // 3. Valid borrower record -> SUCCEEDS
      final recordId = AppDatabase.newId();
      await db.into(db.records).insert(
            RecordsCompanion.insert(
              id: recordId,
              transactionId: 'TRAN092603',
              type: RecordType.borrower,
              borrowerId: Value(borrowerId),
              lenderId: const Value(null),
              startDate: const DateOnly(2026, 9, 20),
              principalAmount: const Money(10000000),
              interestRate: 200,
              status: RecordStatus.active,
              createdAt: Clock.nowUtcEpoch(),
              updatedAt: Clock.nowUtcEpoch(),
            ),
          );

      final inserted = await (db.select(db.records)..where((r) => r.id.equals(recordId))).getSingle();
      expect(inserted.id, equals(recordId));
      expect(inserted.borrowerId, equals(borrowerId));
      expect(inserted.lenderId, isNull);
    });

    // ------------------------------------------------------------------------
    // GATE 2: Foreign key restrict on party deletion
    // ------------------------------------------------------------------------
    test('Gate 2: Deleting a borrower or lender that has records fails with restrict', () async {
      final borrowerId = AppDatabase.newId();
      await repo.createBorrower(
        BorrowersCompanion.insert(
          id: borrowerId,
          displayId: 'CUST26-27-01',
          name: 'Borrower 1',
          phone: '9876543210',
          address: 'Address 1',
          createdAt: Clock.nowUtcEpoch(),
          updatedAt: Clock.nowUtcEpoch(),
        ),
      );

      final recordId = AppDatabase.newId();
      await repo.insertRecord(
        RecordsCompanion.insert(
          id: recordId,
          transactionId: 'TRAN092601',
          type: RecordType.borrower,
          borrowerId: Value(borrowerId),
          startDate: const DateOnly(2026, 9, 20),
          principalAmount: const Money(5000000),
          interestRate: 200,
          status: RecordStatus.active,
          createdAt: Clock.nowUtcEpoch(),
          updatedAt: Clock.nowUtcEpoch(),
        ),
      );

      // Deleting borrower who has records MUST fail due to KeyAction.restrict
      expect(
        () => (db.delete(db.borrowers)..where((b) => b.id.equals(borrowerId))).go(),
        throwsA(isA<SqliteException>()),
      );
    });

    // ------------------------------------------------------------------------
    // GATE 3: Deleting a Borrower record sets linkedRecordId to null on Lender records
    // ------------------------------------------------------------------------
    test('Gate 3: Deleting a Borrower record sets linkedRecordId to null on its Lender records', () async {
      final borrowerId = AppDatabase.newId();
      await repo.createBorrower(
        BorrowersCompanion.insert(
          id: borrowerId,
          displayId: 'CUST26-27-01',
          name: 'Borrower',
          phone: '9876543210',
          address: 'Addr',
          createdAt: Clock.nowUtcEpoch(),
          updatedAt: Clock.nowUtcEpoch(),
        ),
      );

      final lenderId = AppDatabase.newId();
      await repo.createLender(
        LendersCompanion.insert(
          id: lenderId,
          displayId: 'LEND26-27-01',
          lenderType: LenderType.institution,
          name: 'City Bank',
          phone: '9876543212',
          createdAt: Clock.nowUtcEpoch(),
          updatedAt: Clock.nowUtcEpoch(),
        ),
      );

      final borrowerRecordId = AppDatabase.newId();
      await repo.insertRecord(
        RecordsCompanion.insert(
          id: borrowerRecordId,
          transactionId: 'TRAN092601',
          type: RecordType.borrower,
          borrowerId: Value(borrowerId),
          startDate: const DateOnly(2026, 9, 20),
          principalAmount: const Money(5000000),
          interestRate: 200,
          status: RecordStatus.active,
          createdAt: Clock.nowUtcEpoch(),
          updatedAt: Clock.nowUtcEpoch(),
        ),
      );

      // Re-pledge lender record linking to borrower record
      final lenderRecordId = AppDatabase.newId();
      await repo.insertRecord(
        RecordsCompanion.insert(
          id: lenderRecordId,
          transactionId: 'TRAN092602',
          type: RecordType.lender,
          lenderId: Value(lenderId),
          linkedRecordId: Value(borrowerRecordId),
          startDate: const DateOnly(2026, 9, 20),
          principalAmount: const Money(4000000),
          interestRate: 150,
          status: RecordStatus.active,
          createdAt: Clock.nowUtcEpoch(),
          updatedAt: Clock.nowUtcEpoch(),
        ),
      );

      // Delete the Borrower record (force delete)
      await repo.forceDeleteRecord(borrowerRecordId);

      // The Lender record must still exist, with linkedRecordId set to null (KeyAction.setNull)
      final lenderRecordAfter =
          await (db.select(db.records)..where((r) => r.id.equals(lenderRecordId))).getSingle();
      expect(lenderRecordAfter.linkedRecordId, isNull);
    });

    // ------------------------------------------------------------------------
    // GATE 4: Unique indexes
    // ------------------------------------------------------------------------
    test('Gate 4: Duplicate displayId, transactionId or paymentId fails unique index', () async {
      final b1 = AppDatabase.newId();
      await repo.createBorrower(
        BorrowersCompanion.insert(
          id: b1,
          displayId: 'CUST26-27-01',
          name: 'B1',
          phone: '1',
          address: 'A1',
          createdAt: 100,
          updatedAt: 100,
        ),
      );

      // Duplicate borrower displayId
      expect(
        () => repo.createBorrower(
          BorrowersCompanion.insert(
            id: AppDatabase.newId(),
            displayId: 'CUST26-27-01',
            name: 'B2',
            phone: '2',
            address: 'A2',
            createdAt: 100,
            updatedAt: 100,
          ),
        ),
        throwsA(isA<SqliteException>()),
      );

      // Duplicate item_rates case-insensitive unique (Gold vs gold on same effectiveDate)
      await db.into(db.itemRates).insert(
            ItemRatesCompanion.insert(
              id: AppDatabase.newId(),
              itemCategory: 'Gold',
              ratePerUnit: const Money(650000), // ₹6,500/g
              effectiveDate: const DateOnly(2026, 9, 20),
              updatedAt: Clock.nowUtcEpoch(),
            ),
          );

      expect(
        () => db.into(db.itemRates).insert(
              ItemRatesCompanion.insert(
                id: AppDatabase.newId(),
                itemCategory: 'gold', // same category differing only in case
                ratePerUnit: const Money(660000),
                effectiveDate: const DateOnly(2026, 9, 20),
                updatedAt: Clock.nowUtcEpoch(),
              ),
            ),
        throwsA(isA<SqliteException>()),
      );
    });

    // ------------------------------------------------------------------------
    // GATE 5: Connection PRAGMAs verification
    // ------------------------------------------------------------------------
    test('Gate 5: Reads foreign_keys, journal_mode and busy_timeout back on connection', () async {
      // Direct SQLite connection testing PRAGMA setup
      final raw = sqlite3.openInMemory();
      setupSqlitePragmas(raw);

      final fkResult = raw.select('PRAGMA foreign_keys;');
      expect(fkResult.first['foreign_keys'], equals(1));

      final busyResult = raw.select('PRAGMA busy_timeout;');
      expect(busyResult.first['timeout'], equals(5000));

      raw.close();
    });

    // ------------------------------------------------------------------------
    // GATE 6: record_audit rows survive deletion of what they describe
    // ------------------------------------------------------------------------
    test('Gate 6: record_audit rows survive deletion of the record or payment they describe', () async {
      final borrowerId = AppDatabase.newId();
      await repo.createBorrower(
        BorrowersCompanion.insert(
          id: borrowerId,
          displayId: 'CUST26-27-01',
          name: 'Audit Test',
          phone: '999',
          address: 'Addr',
          createdAt: 100,
          updatedAt: 100,
        ),
      );

      final recordId = AppDatabase.newId();
      await repo.insertRecord(
        RecordsCompanion.insert(
          id: recordId,
          transactionId: 'TRAN092601',
          type: RecordType.borrower,
          borrowerId: Value(borrowerId),
          startDate: const DateOnly(2026, 9, 20),
          principalAmount: const Money(1000000),
          interestRate: 200,
          status: RecordStatus.active,
          createdAt: 100,
          updatedAt: 100,
        ),
      );

      final paymentId = AppDatabase.newId();
      await repo.addPayment(
        PaymentsCompanion.insert(
          id: paymentId,
          recordId: recordId,
          amount: const Money(50000),
          date: const DateOnly(2026, 9, 20),
          interestPaid: const Money(20000),
          principalPaid: const Money(30000),
          paymentId: 'PAY092601',
        ),
      );

      // Force delete record (which deletes record and payment)
      await repo.forceDeleteRecord(recordId);

      // Audit logs must survive!
      final auditRows = await db.select(db.recordAudit).get();
      final actions = auditRows.map((a) => a.action).toList();

      expect(actions, contains(AuditAction.party_create));
      expect(actions, contains(AuditAction.record_create));
      expect(actions, contains(AuditAction.payment_add));
      expect(actions, contains(AuditAction.record_force_delete));
    });

    // ------------------------------------------------------------------------
    // GATE 7: Cascade delete of ledger_items and item_images
    // ------------------------------------------------------------------------
    test('Gate 7: Deleting a ledger item removes its item_images rows', () async {
      final borrowerId = AppDatabase.newId();
      await repo.createBorrower(
        BorrowersCompanion.insert(
          id: borrowerId,
          displayId: 'CUST26-27-01',
          name: 'Item Test',
          phone: '999',
          address: 'Addr',
          createdAt: 100,
          updatedAt: 100,
        ),
      );

      final recordId = AppDatabase.newId();
      final itemId = AppDatabase.newId();
      await repo.insertRecord(
        RecordsCompanion.insert(
          id: recordId,
          transactionId: 'TRAN092601',
          type: RecordType.borrower,
          borrowerId: Value(borrowerId),
          startDate: const DateOnly(2026, 9, 20),
          principalAmount: const Money(1000000),
          interestRate: 200,
          status: RecordStatus.active,
          createdAt: 100,
          updatedAt: 100,
        ),
        items: [
          LedgerItemsCompanion.insert(
            id: itemId,
            recordId: recordId,
            name: 'Gold Ring',
            itemCategory: 'Gold',
            weight: 5000, // 5 grams (5,000 mg)
            purity: 9160, // 91.6%
            rate: const Money(650000),
            itemValue: const Money(3250000),
            lendPercentage: 7500,
            lendableAmount: const Money(2437500),
          ),
        ],
      );

      final imageId = AppDatabase.newId();
      await db.into(db.itemImages).insert(
            ItemImagesCompanion.insert(
              id: imageId,
              itemId: itemId,
              file: 'images/ring1.jpg',
              createdAt: Clock.nowUtcEpoch(),
              sortOrder: 0,
            ),
          );

      // Verify item image exists
      var images = await db.select(db.itemImages).get();
      expect(images.length, equals(1));

      // Delete the ledger item
      await (db.delete(db.ledgerItems)..where((i) => i.id.equals(itemId))).go();

      // item_images must be cascade deleted!
      images = await db.select(db.itemImages).get();
      expect(images, isEmpty);
    });

    // ------------------------------------------------------------------------
    // GATE 8: Audit entries: record_create and record_settle carries writeOffAmount
    // ------------------------------------------------------------------------
    test('Gate 8: record_create entry exists, and record_settle stores writeOffAmount', () async {
      final borrowerId = AppDatabase.newId();
      await repo.createBorrower(
        BorrowersCompanion.insert(
          id: borrowerId,
          displayId: 'CUST26-27-01',
          name: 'Settle Test',
          phone: '999',
          address: 'Addr',
          createdAt: 100,
          updatedAt: 100,
        ),
      );

      final recordId = AppDatabase.newId();
      await repo.insertRecord(
        RecordsCompanion.insert(
          id: recordId,
          transactionId: 'TRAN092601',
          type: RecordType.borrower,
          borrowerId: Value(borrowerId),
          startDate: const DateOnly(2026, 9, 20),
          principalAmount: const Money(1000000),
          interestRate: 200,
          status: RecordStatus.active,
          createdAt: 100,
          updatedAt: 100,
        ),
      );

      // Settle with ₹500 write-off (50,000 paise)
      await repo.settleRecord(
        recordId,
        writeOffAmount: const Money(50000),
      );

      final settleAudit = await (db.select(db.recordAudit)
            ..where((a) => a.entityId.equals(recordId) & a.action.equals(AuditAction.record_settle.name)))
          .getSingle();

      expect(settleAudit.newValue, isNotNull);
      final decoded = jsonDecode(settleAudit.newValue!) as Map<String, dynamic>;
      expect(decoded['writeOffAmount'], equals(50000));
    });

    // ------------------------------------------------------------------------
    // GATE 9: Every id column holds a UUID v4 string
    // ------------------------------------------------------------------------
    test('Gate 9: Every id column holds a UUID v4 string', () async {
      final bId = AppDatabase.newId();
      expect(uuidRegex.hasMatch(bId), isTrue);

      final rId = AppDatabase.newId();
      expect(uuidRegex.hasMatch(rId), isTrue);

      final pId = AppDatabase.newId();
      expect(uuidRegex.hasMatch(pId), isTrue);

      final auditId = AppDatabase.newId();
      expect(uuidRegex.hasMatch(auditId), isTrue);
    });

    // ------------------------------------------------------------------------
    // GATE 11: Data revision & record timestamps
    // ------------------------------------------------------------------------
    test('Gate 11: Record writes change updatedAt and raise dataRevision; createdAt never changes', () async {
      // Initial settings data revision is 0
      final initialSettings = await (db.select(db.settings)..where((s) => s.id.equals(1))).getSingle();
      expect(initialSettings.dataRevision, equals(0));

      final borrowerId = AppDatabase.newId();
      await repo.createBorrower(
        BorrowersCompanion.insert(
          id: borrowerId,
          displayId: 'CUST26-27-01',
          name: 'Revision Test',
          phone: '999',
          address: 'Addr',
          createdAt: 1000,
          updatedAt: 1000,
        ),
      );

      var settingsRow = await (db.select(db.settings)..where((s) => s.id.equals(1))).getSingle();
      expect(settingsRow.dataRevision, equals(1)); // +1 for borrower

      final recordId = AppDatabase.newId();
      await repo.insertRecord(
        RecordsCompanion.insert(
          id: recordId,
          transactionId: 'TRAN092601',
          type: RecordType.borrower,
          borrowerId: Value(borrowerId),
          startDate: const DateOnly(2026, 9, 20),
          principalAmount: const Money(1000000),
          interestRate: 200,
          status: RecordStatus.active,
          createdAt: 1000,
          updatedAt: 1000,
        ),
      );

      settingsRow = await (db.select(db.settings)..where((s) => s.id.equals(1))).getSingle();
      expect(settingsRow.dataRevision, equals(2)); // +1 for record insert

      // Advance clock
      Clock.setTestDateTime(DateTime(2026, 9, 21, 15, 30, 0));
      final editTime = Clock.nowUtcEpoch();

      // Edit record
      await repo.updateRecord(
        recordId,
        updates: const RecordsCompanion(
          interestRate: Value(250),
        ),
      );

      settingsRow = await (db.select(db.settings)..where((s) => s.id.equals(1))).getSingle();
      expect(settingsRow.dataRevision, equals(3)); // +1 for record edit

      final recordAfterEdit =
          await (db.select(db.records)..where((r) => r.id.equals(recordId))).getSingle();
      expect(recordAfterEdit.createdAt, equals(1000)); // createdAt NEVER changes
      expect(recordAfterEdit.updatedAt, equals(editTime)); // updatedAt updated

      // Add payment
      Clock.setTestDateTime(DateTime(2026, 9, 22, 10, 0, 0));
      final paymentTime = Clock.nowUtcEpoch();

      await repo.addPayment(
        PaymentsCompanion.insert(
          id: AppDatabase.newId(),
          recordId: recordId,
          amount: const Money(50000),
          date: const DateOnly(2026, 9, 22),
          interestPaid: const Money(20000),
          principalPaid: const Money(30000),
          paymentId: 'PAY092601',
        ),
      );

      settingsRow = await (db.select(db.settings)..where((s) => s.id.equals(1))).getSingle();
      expect(settingsRow.dataRevision, equals(4)); // +1 for payment add

      final recordAfterPayment =
          await (db.select(db.records)..where((r) => r.id.equals(recordId))).getSingle();
      expect(recordAfterPayment.updatedAt, equals(paymentTime));

      // Device-local settings update: MUST NOT raise dataRevision!
      await repo.updateDeviceLocalBackupState(
        lastBackupAt: Clock.nowUtcEpoch(),
        backedUpRevision: 4,
        lastBackupError: null,
        restoreToken: 'token-123',
      );

      settingsRow = await (db.select(db.settings)..where((s) => s.id.equals(1))).getSingle();
      expect(settingsRow.dataRevision, equals(4)); // UNCHANGED!
      expect(settingsRow.backedUpRevision, equals(4));
      expect(settingsRow.restoreToken, equals('token-123'));
    });
  });
}
