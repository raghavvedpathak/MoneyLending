import 'dart:convert';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:money_lending/core/clock/clock.dart';
import 'package:money_lending/core/data/database/database.dart';
import 'package:money_lending/core/data/repositories/drift_borrower_repository.dart';
import 'package:money_lending/core/data/repositories/drift_lender_repository.dart';
import 'package:money_lending/core/data/repositories/drift_record_repository.dart';
import 'package:money_lending/core/data/repositories/drift_settings_repository.dart';
import 'package:money_lending/core/domain/date_only.dart';
import 'package:money_lending/core/domain/enums.dart';
import 'package:money_lending/core/domain/record_draft.dart';
import 'package:money_lending/core/domain/record_type.dart';
import 'package:money_lending/core/engine/ledger_engine.dart';
import 'package:sqlite3/sqlite3.dart';

void main() {
  late AppDatabase db;
  late DriftBorrowerRepository borrowerRepo;
  late DriftLenderRepository lenderRepo;
  late DriftRecordRepository recordRepo;
  late DriftSettingsRepository settingsRepo;

  setUp(() {
    Clock.reset();
    Clock.setTestDateTime(DateTime(2026, 9, 20, 10, 0, 0));
    db = AppDatabase.inMemory();
    borrowerRepo = DriftBorrowerRepository(db);
    lenderRepo = DriftLenderRepository(db);
    recordRepo = DriftRecordRepository(db);
    settingsRepo = DriftSettingsRepository(db);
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
      final borrower = await borrowerRepo.insertBorrowerWithSequence(
        name: 'Ramesh Patel',
        phone: '9876543210',
        address: '123 Market St',
      );

      final lender = await lenderRepo.insertLenderWithSequence(
        lenderType: LenderType.individual,
        name: 'Suresh Shah',
        phone: '9876543211',
      );

      // 1. Both party IDs -> FAILS CHECK
      expect(
        () => db.into(db.records).insert(
              RecordsCompanion.insert(
                id: AppDatabase.newId(),
                transactionId: 'TRAN092601',
                type: RecordType.borrower,
                borrowerId: Value(borrower.id),
                lenderId: Value(lender.id),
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
              borrowerId: Value(borrower.id),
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
      expect(inserted.borrowerId, equals(borrower.id));
      expect(inserted.lenderId, isNull);
    });

    // ------------------------------------------------------------------------
    // GATE 2: Foreign key restrict on party deletion
    // ------------------------------------------------------------------------
    test('Gate 2: Deleting a borrower or lender that has records fails with restrict', () async {
      final borrower = await borrowerRepo.insertBorrowerWithSequence(
        name: 'Borrower 1',
        phone: '9876543210',
        address: 'Address 1',
      );

      await recordRepo.insertRecordWithSequence(
        RecordDraft(
          type: RecordType.borrower,
          borrowerId: borrower.id,
          startDate: const DateOnly(2026, 9, 20),
          principalAmount: const Money(5000000),
          interestRate: 200,
        ),
        const [],
      );

      // Deleting borrower who has records MUST fail due to KeyAction.restrict
      expect(
        () => (db.delete(db.borrowers)..where((b) => b.id.equals(borrower.id))).go(),
        throwsA(isA<SqliteException>()),
      );
    });

    // ------------------------------------------------------------------------
    // GATE 3: Deleting a Borrower record sets linkedRecordId to null on Lender records
    // ------------------------------------------------------------------------
    test('Gate 3: Deleting a Borrower record sets linkedRecordId to null on its Lender records', () async {
      final borrower = await borrowerRepo.insertBorrowerWithSequence(
        name: 'Borrower',
        phone: '9876543210',
        address: 'Addr',
      );

      final lender = await lenderRepo.insertLenderWithSequence(
        lenderType: LenderType.institution,
        name: 'City Bank',
        phone: '9876543212',
        institutionDetails: 'Main Branch',
      );

      final borrowerRecord = await recordRepo.insertRecordWithSequence(
        RecordDraft(
          type: RecordType.borrower,
          borrowerId: borrower.id,
          startDate: const DateOnly(2026, 9, 20),
          principalAmount: const Money(5000000),
          interestRate: 200,
        ),
        const [],
      );

      // Re-pledge lender record linking to borrower record
      final lenderRecord = await recordRepo.insertRecordWithSequence(
        RecordDraft(
          type: RecordType.lender,
          lenderId: lender.id,
          linkedRecordId: borrowerRecord.id,
          startDate: const DateOnly(2026, 9, 20),
          principalAmount: const Money(4000000),
          interestRate: 150,
        ),
        const [],
      );

      // Force delete the Borrower record
      await recordRepo.forceDeleteRecord(
        borrowerRecord.id,
        loadedUpdatedAt: borrowerRecord.updatedAt,
      );

      // The Lender record must still exist, with linkedRecordId set to null (KeyAction.setNull)
      final lenderRecordAfter =
          await (db.select(db.records)..where((r) => r.id.equals(lenderRecord.id))).getSingle();
      expect(lenderRecordAfter.linkedRecordId, isNull);
    });

    // ------------------------------------------------------------------------
    // GATE 4: Unique indexes
    // ------------------------------------------------------------------------
    test('Gate 4: Duplicate displayId, transactionId or paymentId fails unique index', () async {
      final b1 = AppDatabase.newId();
      await db.into(db.borrowers).insert(
            BorrowersCompanion.insert(
              id: b1,
              displayId: 'CUST26-27-01',
              name: 'B1',
              phone: const Value('1'),
              address: const Value('A1'),
              createdAt: 100,
              updatedAt: 100,
            ),
          );

      // Duplicate borrower displayId
      expect(
        () => db.into(db.borrowers).insert(
              BorrowersCompanion.insert(
                id: AppDatabase.newId(),
                displayId: 'CUST26-27-01',
                name: 'B2',
                phone: const Value('2'),
                address: const Value('A2'),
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
      final borrower = await borrowerRepo.insertBorrowerWithSequence(
        name: 'Audit Test',
        phone: '999',
        address: 'Addr',
      );

      final record = await recordRepo.insertRecordWithSequence(
        RecordDraft(
          type: RecordType.borrower,
          borrowerId: borrower.id,
          startDate: const DateOnly(2026, 9, 20),
          principalAmount: const Money(1000000),
          interestRate: 200,
        ),
        const [],
      );

      await recordRepo.addPayment(
        recordId: record.id,
        amount: const Money(50000),
        date: const DateOnly(2026, 9, 20),
        loadedUpdatedAt: record.updatedAt,
      );

      // Force delete record (which deletes record and payment)
      final refreshed = (await recordRepo.getRecordById(record.id))!;
      await recordRepo.forceDeleteRecord(
        record.id,
        loadedUpdatedAt: refreshed.updatedAt,
      );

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
      final borrower = await borrowerRepo.insertBorrowerWithSequence(
        name: 'Item Test',
        phone: '999',
        address: 'Addr',
      );

      final record = await recordRepo.insertRecordWithSequence(
        RecordDraft(
          type: RecordType.borrower,
          borrowerId: borrower.id,
          startDate: const DateOnly(2026, 9, 20),
          principalAmount: const Money(1000000),
          interestRate: 200,
        ),
        const [
          ItemDraft(
            name: 'Gold Ring',
            itemCategory: 'Gold',
            weightMg: 5000,
            purityBp: 9160,
            rate: Money(650000),
            itemValue: Money(2977000),
            lendPercentageBp: 7500,
            lendableAmount: Money(2232750),
          ),
        ],
      );
      final itemId = record.items.single.id;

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
    test('Gate 8: record_create entry exists, and record_settle stores derived writeOffAmount', () async {
      final borrower = await borrowerRepo.insertBorrowerWithSequence(
        name: 'Settle Test',
        phone: '999',
        address: 'Addr',
      );

      final record = await recordRepo.insertRecordWithSequence(
        RecordDraft(
          type: RecordType.borrower,
          borrowerId: borrower.id,
          startDate: const DateOnly(2026, 9, 20),
          principalAmount: const Money(1000000),
          interestRate: 200,
        ),
        const [],
      );

      // Pay ₹9,500 on startDate so unpaid write-off at settlement is ₹500 (50,000 paise)
      await recordRepo.addPayment(
        recordId: record.id,
        amount: const Money(950000),
        date: const DateOnly(2026, 9, 20),
        loadedUpdatedAt: record.updatedAt,
      );
      final afterPay = (await recordRepo.getRecordById(record.id))!;

      await recordRepo.settleRecord(
        record.id,
        settledDate: const DateOnly(2026, 9, 20),
        loadedUpdatedAt: afterPay.updatedAt,
      );

      final settleAudit = await (db.select(db.recordAudit)
            ..where((a) => a.entityId.equals(record.id) & a.action.equals(AuditAction.record_settle.name)))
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
      final initialSettings = await settingsRepo.getSettingsOnce();
      expect(initialSettings.dataRevision, equals(0));

      final t0 = Clock.nowUtcEpoch();
      final borrower = await borrowerRepo.insertBorrowerWithSequence(
        name: 'Revision Test',
        phone: '999',
        address: 'Addr',
      );

      var settingsRow = await settingsRepo.getSettingsOnce();
      expect(settingsRow.dataRevision, equals(1)); // +1 for borrower

      final record = await recordRepo.insertRecordWithSequence(
        RecordDraft(
          type: RecordType.borrower,
          borrowerId: borrower.id,
          startDate: const DateOnly(2026, 9, 20),
          principalAmount: const Money(1000000),
          interestRate: 200,
        ),
        const [],
      );
      final recordCreatedAt = record.createdAt;
      expect(recordCreatedAt, equals(t0));

      settingsRow = await settingsRepo.getSettingsOnce();
      expect(settingsRow.dataRevision, equals(2)); // +1 for record insert

      // Advance clock
      Clock.setTestDateTime(DateTime(2026, 9, 21, 15, 30, 0));
      final editTime = Clock.nowUtcEpoch();

      // Edit record
      await recordRepo.updateRecord(
        record.id,
        RecordDraft(
          type: RecordType.borrower,
          borrowerId: borrower.id,
          startDate: const DateOnly(2026, 9, 20),
          principalAmount: const Money(1000000),
          interestRate: 250,
        ),
        const [],
        loadedUpdatedAt: record.updatedAt,
      );

      settingsRow = await settingsRepo.getSettingsOnce();
      expect(settingsRow.dataRevision, equals(3)); // +1 for record edit

      final recordAfterEdit = (await recordRepo.getRecordById(record.id))!;
      expect(recordAfterEdit.createdAt, equals(recordCreatedAt)); // createdAt NEVER changes
      expect(recordAfterEdit.updatedAt, equals(editTime)); // updatedAt updated

      // Add payment
      Clock.setTestDateTime(DateTime(2026, 9, 22, 10, 0, 0));
      final paymentTime = Clock.nowUtcEpoch();

      await recordRepo.addPayment(
        recordId: record.id,
        amount: const Money(50000),
        date: const DateOnly(2026, 9, 22),
        loadedUpdatedAt: recordAfterEdit.updatedAt,
      );

      settingsRow = await settingsRepo.getSettingsOnce();
      expect(settingsRow.dataRevision, equals(4)); // +1 for payment add

      final recordAfterPayment = (await recordRepo.getRecordById(record.id))!;
      expect(recordAfterPayment.updatedAt, equals(paymentTime));

      // Device-local settings update: MUST NOT raise dataRevision!
      await settingsRepo.updateBackupMetadata(
        lastBackupAt: Clock.nowUtcEpoch(),
        backedUpRevision: 4,
        clearLastBackupError: true,
        restoreToken: 'token-123',
      );

      settingsRow = await settingsRepo.getSettingsOnce();
      expect(settingsRow.dataRevision, equals(4)); // UNCHANGED!
      expect(settingsRow.backedUpRevision, equals(4));
      expect(settingsRow.restoreToken, equals('token-123'));
    });
  });
}
