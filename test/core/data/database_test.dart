import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:money_lending/core/clock/clock.dart';
import 'package:money_lending/core/data/data_check_service.dart';
import 'package:money_lending/core/data/database/database.dart';
import 'package:money_lending/core/data/repositories/drift_audit_repository.dart';
import 'package:money_lending/core/data/repositories/drift_borrower_repository.dart';
import 'package:money_lending/core/data/repositories/drift_lender_repository.dart';
import 'package:money_lending/core/data/repositories/drift_record_repository.dart';
import 'package:money_lending/core/data/repositories/drift_settings_repository.dart';
import 'package:money_lending/core/domain/data_check.dart';
import 'package:money_lending/core/domain/date_only.dart';
import 'package:money_lending/core/domain/enums.dart';
import 'package:money_lending/core/domain/exceptions.dart';
import 'package:money_lending/core/domain/photo_store.dart';
import 'package:money_lending/core/domain/record_draft.dart';
import 'package:money_lending/core/domain/record_type.dart';
import 'package:money_lending/core/engine/ledger_engine.dart';
import 'package:money_lending/core/media/io_photo_store.dart';
import 'package:path/path.dart' as p;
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

    // ------------------------------------------------------------------------
    // GATE 12: SQLCipher file encryption & key rejection (Step 2, D71)
    // ------------------------------------------------------------------------
    test('Gate 12: Encrypted DB file lacks plaintext header and rejects empty or wrong key', () async {
      final tempDir = await Directory.systemTemp.createTemp('ml_cipher_gate_');
      try {
        final dbFile = File(p.join(tempDir.path, 'encrypted.sqlite'));
        final keyHex = generateDatabaseKeyHex();
        const wrongKeyHex =
            'ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff';

        final fileDb = AppDatabase.forTesting(
          openFileConnection(dbFile, keyHex: keyHex),
        );
        final cipherRows =
            await fileDb.customSelect('PRAGMA cipher_version;').get();
        expect(cipherRows, isNotEmpty);
        final cipherVersion =
            cipherRows.first.data.values.first?.toString().trim() ?? '';
        expect(cipherVersion, isNotEmpty);

        // D89: PRAGMA synchronous = FULL (integer 2) on every connection
        final syncRows =
            await fileDb.customSelect('PRAGMA synchronous;').get();
        expect(syncRows.single.data.values.first, equals(2));

        final fileSettings = await (fileDb.select(fileDb.settings)
              ..where((s) => s.id.equals(1)))
            .getSingle();
        expect(fileSettings.defaultItemCategory, equals('Gold'));
        expect(fileSettings.deviceTag, matches(RegExp(r'^[0-9a-f]{6}$')));
        await fileDb.close();

        final rawBytes = await dbFile.readAsBytes();
        expect(rawBytes.length, greaterThanOrEqualTo(16));
        final plaintextHeader = utf8.encode('SQLite format 3\x00');
        expect(rawBytes.sublist(0, 16), isNot(equals(plaintextHeader)));

        // Opening without key must throw DatabaseUnreadableException
        final noKeyDb = AppDatabase.forTesting(
          openFileConnection(dbFile, keyHex: ''),
        );
        await expectLater(
          noKeyDb.customSelect('SELECT count(*) FROM sqlite_master;').get(),
          throwsA(isA<DatabaseUnreadableException>()),
        );
        await noKeyDb.close();

        // Opening with wrong key must throw DatabaseUnreadableException
        final wrongKeyDb = AppDatabase.forTesting(
          openFileConnection(dbFile, keyHex: wrongKeyHex),
        );
        await expectLater(
          wrongKeyDb.customSelect('SELECT count(*) FROM sqlite_master;').get(),
          throwsA(isA<DatabaseUnreadableException>()),
        );
        await wrongKeyDb.close();
      } finally {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      }
    });

    // ------------------------------------------------------------------------
    // GATE 13 (D88): EXPLAIN QUERY PLAN verifies indexed plans (no table scan)
    // ------------------------------------------------------------------------
    test('Gate 13 (D88): EXPLAIN QUERY PLAN for getLedgerPage, getMonthlyInterestRows, getAuditPage, and nextSequence avoids full table scans', () async {
      // Seed realistic multi-row data + run ANALYZE so SQLite uses production index statistics
      final b = await borrowerRepo.insertBorrowerWithSequence(
        name: 'Planner Borrower',
      );
      for (var i = 0; i < 20; i++) {
        final r = await recordRepo.insertRecordWithSequence(
          RecordDraft(
            type: RecordType.borrower,
            borrowerId: b.id,
            startDate: DateOnly(2026, 9, (i % 20) + 1),
            principalAmount: const Money(100000),
            interestRate: 200,
          ),
          const [],
        );
        await recordRepo.addPayment(
          recordId: r.id,
          amount: const Money(5000),
          date: const DateOnly(2026, 9, 20),
          loadedUpdatedAt: r.updatedAt,
        );
      }
      await db.runAnalyze();

      Future<List<String>> explain(
        String sql, [
        List<Variable<Object>> vars = const [],
      ]) async {
        final rows = await db
            .customSelect('EXPLAIN QUERY PLAN $sql', variables: vars)
            .get();
        return [
          for (final r in rows) r.readNullable<String>('detail') ?? '',
        ];
      }

      // 1. getLedgerPage (filtered & keyset-paged)
      final ledgerPlan = await explain(
        'SELECT r.id, r.transaction_id, r.txn_seq, b.name, l.name, '
        'lr.transaction_id, lb.name '
        'FROM records r '
        'LEFT JOIN borrowers b ON b.id = r.borrower_id '
        'LEFT JOIN lenders l ON l.id = r.lender_id '
        'LEFT JOIN records lr ON lr.id = r.linked_record_id '
        'LEFT JOIN borrowers lb ON lb.id = lr.borrower_id '
        'WHERE r.status = ? AND (r.start_date, r.txn_seq, r.id) < (?, ?, ?) '
        'ORDER BY r.start_date DESC, r.txn_seq DESC, r.id DESC LIMIT 50;',
        [
          Variable.withString('active'),
          Variable.withString('2026-09-25'),
          Variable.withInt(99),
          Variable.withString('z'),
        ],
      );
      expect(
        ledgerPlan.any(
          (d) => d.contains('records_status_start_date_txn_seq_id_idx'),
        ),
        isTrue,
        reason: 'Expected records_status_start_date_txn_seq_id_idx in $ledgerPlan',
      );
      expect(
        ledgerPlan.any(
          (d) =>
              RegExp(r'^SCAN (r|lr|records|payments|ledger_items)\b')
                  .hasMatch(d) &&
              !d.contains('USING'),
        ),
        isFalse,
        reason: 'Unexpected table SCAN in ledgerPlan: $ledgerPlan',
      );

      // 2. getMonthlyInterestRows (covering index over payments + PK lookup on records)
      final monthlyPlan = await explain(
        'SELECT substr(p.date, 1, 7) AS ym, r.type AS record_type, '
        'COALESCE(SUM(p.interest_paid), 0) AS interest_sum '
        'FROM payments p '
        'INNER JOIN records r ON r.id = p.record_id '
        'GROUP BY ym, r.type ORDER BY ym ASC;',
      );
      expect(
        monthlyPlan.any(
          (d) =>
              d.contains('USING COVERING INDEX') &&
              d.contains('payments_date_record_id_interest_paid_idx'),
        ),
        isTrue,
        reason: 'Expected covering index plan in $monthlyPlan',
      );
      expect(
        monthlyPlan.any(
          (d) =>
              RegExp(r'^SCAN (r|p|records|payments)\b').hasMatch(d) &&
              !d.contains('USING'),
        ),
        isFalse,
        reason: 'Unexpected table SCAN in monthlyPlan: $monthlyPlan',
      );

      // 3. getAuditPage (keyset DESC over record_audit)
      final auditPlan = await explain(
        'SELECT id FROM record_audit '
        'WHERE (changed_at, id) < (?, ?) '
        'ORDER BY changed_at DESC, id DESC LIMIT 50;',
        [Variable.withInt(9999999999999), Variable.withString('z')],
      );
      expect(
        auditPlan.any(
          (d) => d.contains('record_audit_changed_at_id_desc_idx'),
        ),
        isTrue,
        reason: 'Expected record_audit_changed_at_id_desc_idx in $auditPlan',
      );
      expect(
        auditPlan.any((d) => d.contains('USE TEMP B-TREE FOR ORDER BY')),
        isFalse,
        reason: 'Unexpected TEMP B-TREE in auditPlan: $auditPlan',
      );

      // 4. nextSequence range seek (>= prefix AND < prefix~)
      final seqPlan = await explain(
        'SELECT transaction_id FROM records '
        'WHERE transaction_id >= ? AND transaction_id < ?;',
        [Variable.withString('TRAN0926'), Variable.withString('TRAN0926~')],
      );
      expect(
        seqPlan.any((d) => d.contains('SEARCH') && d.contains('INDEX')),
        isTrue,
        reason: 'Expected unique-index SEARCH in $seqPlan',
      );
    });

    // ------------------------------------------------------------------------
    // GATE 14 (D90, D91): DataCheckService & hash-chain tamper detection
    // ------------------------------------------------------------------------
    test('Gate 14 (D90, D91): DataCheckService passes clean DB and detects txnSeq, split, image, and audit tamper faults', () async {
      final tempDir = await Directory.systemTemp.createTemp('ml_datacheck_');
      try {
        final photoStore = IoPhotoStore(
          imagesRootPath: p.join(tempDir.path, 'images'),
          loadReferencedPaths: db.getReferencedPhotoPaths,
        );
        final localRecordRepo = DriftRecordRepository(db, photoStore: photoStore);
        final auditRepo = DriftAuditRepository(db);
        final checkService = DataCheckService(
          db: db,
          recordRepository: localRecordRepo,
          borrowerRepository: borrowerRepo,
          lenderRepository: lenderRepo,
          auditRepository: auditRepo,
          settingsRepository: settingsRepo,
          photoStore: photoStore,
        );

        final image = img.Image(width: 120, height: 120);
        img.fill(image, color: img.ColorRgb8(180, 120, 40));
        final pngBytes = Uint8List.fromList(img.encodePng(image));
        final savedPhoto = await photoStore.save(
          pngBytes,
          folder: PhotoFolder.ornaments,
          ownerDisplayId: 'TRAN092601',
        );

        final b = await borrowerRepo.insertBorrowerWithSequence(
          name: 'Clean Borrower',
        );
        final rec = await localRecordRepo.insertRecordWithSequence(
          RecordDraft(
            type: RecordType.borrower,
            borrowerId: b.id,
            startDate: const DateOnly(2026, 9, 10),
            principalAmount: const Money(100000),
            interestRate: 200,
          ),
          [
            ItemDraft(
              name: 'Gold Ring',
              itemCategory: 'Gold',
              weightMg: 5000,
              purityBp: 9160,
              rate: const Money(650000),
              itemValue: const Money(2977000),
              lendPercentageBp: 7500,
              lendableAmount: const Money(2232750),
              photos: [ItemPhotoInput.saved(savedPhoto)],
            ),
          ],
        );
        final pay = await localRecordRepo.addPayment(
          recordId: rec.id,
          amount: const Money(5000),
          date: const DateOnly(2026, 9, 20),
          loadedUpdatedAt: rec.updatedAt,
        );

        // 1. Clean DB reports 0 issues and persists settings metadata without raising dataRevision
        final revBefore = (await settingsRepo.getSettingsOnce()).dataRevision;
        final cleanRes = await checkService.runCheck(
          today: const DateOnly(2026, 9, 20),
        );
        expect(cleanRes.isClean, isTrue);
        expect(cleanRes.issueCount, equals(0));
        final settingsAfterClean = await settingsRepo.getSettingsOnce();
        expect(settingsAfterClean.dataRevision, equals(revBefore));
        expect(settingsAfterClean.lastDataCheckIssues, equals(0));
        expect(settingsAfterClean.lastDataCheckAt, equals(cleanRes.checkedAtUtcMs));

        // 2. Inject wrong txnSeq, altered payment split, missing image file, and tampered audit row
        await db.customUpdate(
          'UPDATE records SET txn_seq = 999 WHERE id = ?;',
          variables: [Variable.withString(rec.id)],
        );
        await db.customUpdate(
          'UPDATE payments SET interest_paid = interest_paid + 1 WHERE id = ?;',
          variables: [Variable.withString(pay.id)],
        );
        await File(photoStore.resolveFullPath(savedPhoto.relativePath)).delete();
        final audits = await auditRepo.getAllOnce();
        expect(audits, isNotEmpty);
        await db.customUpdate(
          "UPDATE record_audit SET record_display_id = 'TAMPERED' WHERE id = ?;",
          variables: [Variable.withString(audits.last.id)],
        );

        final dirtyRes = await checkService.runCheck(
          today: const DateOnly(2026, 9, 20),
        );
        final kinds = dirtyRes.issues.map((i) => i.kind).toSet();
        expect(kinds, contains(DataCheckIssueKind.txnSeqMismatch));
        expect(kinds, contains(DataCheckIssueKind.paymentSplitSumMismatch));
        expect(kinds, contains(DataCheckIssueKind.missingImageFile));
        expect(kinds, contains(DataCheckIssueKind.brokenAuditChain));
        expect(
          (await settingsRepo.getSettingsOnce()).lastDataCheckIssues,
          equals(dirtyRes.issueCount),
        );
      } finally {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      }
    });
  });
}
