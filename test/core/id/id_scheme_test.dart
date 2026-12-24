import 'package:flutter_test/flutter_test.dart';
import 'package:money_lending/core/domain/retired_id.dart';
import 'package:money_lending/core/engine/ledger_engine.dart';

void main() {
  group('§1.2 ID scheme: Prefix & FY rule', () {
    test('FY runs 1 April to 31 March (R610-3)', () {
      // Created 31/03/2027 is still FY 2026-2027 (CUST26-27-NN)
      final d1 = DateTime(2027, 3, 31);
      expect(borrowerIdPrefix(d1), 'CUST26-27-');
      expect(lenderIdPrefix(d1), 'LEND26-27-');

      // Created 01/04/2027 is FY 2027-2028 (CUST27-28-01)
      final d2 = DateTime(2027, 4, 1);
      expect(borrowerIdPrefix(d2), 'CUST27-28-');
      expect(lenderIdPrefix(d2), 'LEND27-28-');

      // Century wrap: FY 2099-2100 is CUST99-00-
      final dWrap = DateTime(2099, 5, 10);
      expect(borrowerIdPrefix(dWrap), 'CUST99-00-');
      expect(lenderIdPrefix(dWrap), 'LEND99-00-');
    });

    test('Transaction and Payment take MM and YY of creation date', () {
      final septDate = DateTime(2026, 9, 20);
      expect(transactionIdPrefix(septDate), 'TRAN0926');
      expect(paymentIdPrefix(septDate), 'PAY0926');

      final janDate = DateTime(2027, 1, 15);
      expect(transactionIdPrefix(janDate), 'TRAN0127');
      expect(paymentIdPrefix(janDate), 'PAY0127');
    });
  });

  group('§1.2 Sequence width & growth (R611-1)', () {
    test('Sequence width is at least 2 digits zero-padded and grows beyond 99', () {
      expect(formatDisplayId('CUST26-27-', 1), 'CUST26-27-01');
      expect(formatDisplayId('CUST26-27-', 9), 'CUST26-27-09');
      expect(formatDisplayId('CUST26-27-', 10), 'CUST26-27-10');
      expect(formatDisplayId('CUST26-27-', 99), 'CUST26-27-99');
      expect(formatDisplayId('CUST26-27-', 100), 'CUST26-27-100');
      expect(formatDisplayId('CUST26-27-', 999), 'CUST26-27-999');
      expect(formatDisplayId('CUST26-27-', 1000), 'CUST26-27-1000');
    });

    test('Full ID generation examples', () {
      final septDate = DateTime(2026, 9, 20);
      expect(formatDisplayId(borrowerIdPrefix(septDate), 1), 'CUST26-27-01');
      expect(formatDisplayId(lenderIdPrefix(septDate), 1), 'LEND26-27-01');
      expect(formatDisplayId(transactionIdPrefix(septDate), 1), 'TRAN092601');
      expect(formatDisplayId(paymentIdPrefix(septDate), 1), 'PAY092601');

      // Growth to 100
      expect(formatDisplayId(borrowerIdPrefix(septDate), 100), 'CUST26-27-100');
      expect(formatDisplayId(transactionIdPrefix(septDate), 100), 'TRAN0926100');
      expect(formatDisplayId(paymentIdPrefix(septDate), 100), 'PAY0926100');
    });
  });

  group('§1.2 Sequence parsing and Next Sequence calculation', () {
    test('Parses numeric sequence by stripping fixed-length prefix', () {
      expect(parseSequence('CUST26-27-01', 'CUST26-27-'), 1);
      expect(parseSequence('CUST26-27-99', 'CUST26-27-'), 99);
      expect(parseSequence('CUST26-27-100', 'CUST26-27-'), 100);
      expect(parseSequence('TRAN092601', 'TRAN0926'), 1);
      expect(parseSequence('PAY092601', 'PAY0926'), 1);
      expect(() => parseSequence('OTHER-ID', 'TRAN0926'), throwsA(isA<ArgumentError>()));
    });

    test('Next sequence = 1 + highest sequence under exact prefix across live rows and retired_ids', () {
      const prefix = 'CUST26-27-';
      final liveRows = ['CUST26-27-01', 'CUST26-27-02'];
      final retired = ['CUST26-27-03'];

      final next = nextSequence(prefix, liveRows, retired);
      expect(next, 4);
    });
  });

  group('§1.2 Reuse rules (v1-37 G.3, D27)', () {
    const prefix = 'CUST26-27-';

    test('Number is freed when highest under prefix is deleted without retired_ids entry', () {
      // Create 01 and 02
      final liveRows = ['CUST26-27-01', 'CUST26-27-02'];
      final retired = <String>[];

      // Delete 02 (unlinked, regular delete does not write retired_ids)
      liveRows.remove('CUST26-27-02');

      // Next sequence is freed and becomes 02
      final nextSeq = nextSequence(prefix, liveRows, retired);
      expect(nextSeq, 2);
      expect(formatDisplayId(prefix, nextSeq), 'CUST26-27-02');
    });

    test('Gap below highest is NEVER refilled while a higher number exists', () {
      // Create 01, 02, 03
      final liveRows = ['CUST26-27-01', 'CUST26-27-02', 'CUST26-27-03'];
      final retired = <String>[];

      // Delete 02 (gap created)
      liveRows.remove('CUST26-27-02');

      // Next sequence must be 04, NOT 02
      final nextSeq = nextSequence(prefix, liveRows, retired);
      expect(nextSeq, 4);
    });

    test('Force-deleted ID written to retired_ids is not reused even if it was highest', () {
      // Create 01 and 02
      final liveRows = ['CUST26-27-01', 'CUST26-27-02'];
      final retired = <String>[];

      // Force-delete 02 writes to retired_ids
      liveRows.remove('CUST26-27-02');
      retired.add('CUST26-27-02');

      // Next sequence is 03, 02 is NOT reused
      final nextSeq = nextSequence(prefix, liveRows, retired);
      expect(nextSeq, 3);
    });
  });

  group('§1.2 Accepted ID patterns & validation (R610-1)', () {
    test('Borrower pattern validation (standard and legacy)', () {
      // Standard: ^CUST\d{2}-\d{2}-\d{2,}$
      expect(isValidDisplayId('CUST26-27-01', IdKind.borrower), isTrue);
      expect(isValidDisplayId('CUST26-27-100', IdKind.borrower), isTrue);
      expect(isValidDisplayId('CUST99-00-01', IdKind.borrower), isTrue);

      // Legacy: ^CUST-\d{4,}$
      expect(isValidDisplayId('CUST-0001', IdKind.borrower), isTrue);
      expect(isValidDisplayId('CUST-12345', IdKind.borrower), isTrue);
      expect(isLegacyDisplayId('CUST-0001', IdKind.borrower), isTrue);
      expect(isLegacyDisplayId('CUST26-27-01', IdKind.borrower), isFalse);

      // Invalid
      expect(isValidDisplayId('cust26-27-01', IdKind.borrower), isFalse); // lowercase
      expect(isValidDisplayId('CUST26-27-1', IdKind.borrower), isFalse); // 1 digit seq
      expect(isValidDisplayId('CUST-123', IdKind.borrower), isFalse); // < 4 digits legacy
    });

    test('Lender pattern validation (no legacy format)', () {
      expect(isValidDisplayId('LEND26-27-01', IdKind.lender), isTrue);
      expect(isValidDisplayId('LEND26-27-100', IdKind.lender), isTrue);

      expect(isValidDisplayId('LEND-0001', IdKind.lender), isFalse); // No legacy
      expect(isValidDisplayId('lend26-27-01', IdKind.lender), isFalse);
    });

    test('Transaction pattern validation (standard and legacy)', () {
      // Standard: ^TRAN(0[1-9]|1[0-2])\d{2}\d{2,}$
      expect(isValidDisplayId('TRAN092601', IdKind.transaction), isTrue);
      expect(isValidDisplayId('TRAN012601', IdKind.transaction), isTrue);
      expect(isValidDisplayId('TRAN1226100', IdKind.transaction), isTrue);

      // Legacy: ^TXN-\d{6,}$
      expect(isValidDisplayId('TXN-000001', IdKind.transaction), isTrue);
      expect(isValidDisplayId('TXN-123456', IdKind.transaction), isTrue);
      expect(isLegacyDisplayId('TXN-000001', IdKind.transaction), isTrue);
      expect(isLegacyDisplayId('TRAN092601', IdKind.transaction), isFalse);

      // Invalid
      expect(isValidDisplayId('TRAN002601', IdKind.transaction), isFalse); // month 00
      expect(isValidDisplayId('TRAN132601', IdKind.transaction), isFalse); // month 13
      expect(isValidDisplayId('TXN-12345', IdKind.transaction), isFalse); // < 6 digits
    });

    test('Payment pattern validation (standard only, no legacy)', () {
      expect(isValidDisplayId('PAY092601', IdKind.payment), isTrue);
      expect(isValidDisplayId('PAY1226100', IdKind.payment), isTrue);

      expect(isValidDisplayId('PAY002601', IdKind.payment), isFalse); // month 00
      expect(isValidDisplayId('PAY132601', IdKind.payment), isFalse); // month 13
      expect(isValidDisplayId('PAY-0001', IdKind.payment), isFalse); // no legacy
    });
  });

  group('§1.2 Sorting rule: Never sort by ID text', () {
    test('Sorts by date first, tie-breaks on numeric sequence', () {
      final d1 = DateTime(2026, 9, 20);
      final d2 = DateTime(2026, 9, 21);

      final items = [
        (date: d2, id: 'TRAN092601'),
        (date: d1, id: 'TRAN092610'),
        (date: d1, id: 'TRAN092602'),
      ]..sort((a, b) {
          final dateCmp = a.date.compareTo(b.date);
          if (dateCmp != 0) return dateCmp;
          final seqA = parseSequence(a.id, transactionIdPrefix(a.date));
          final seqB = parseSequence(b.id, transactionIdPrefix(b.date));
          return seqA.compareTo(seqB);
        });

      expect(items.map((e) => e.id).toList(), [
        'TRAN092602',
        'TRAN092610',
        'TRAN092601',
      ]);
    });
  });

  group('RetiredId model', () {
    test('Serializes to and from map', () {
      final retired = RetiredId(
        id: 'TRAN092602',
        kind: IdKind.transaction,
        retiredAt: DateTime(2026, 9, 20, 10, 30),
      );

      final map = retired.toMap();
      expect(map['id'], 'TRAN092602');
      expect(map['kind'], 'transaction');

      final reconstructed = RetiredId.fromMap(map);
      expect(reconstructed.id, 'TRAN092602');
      expect(reconstructed.kind, IdKind.transaction);
      expect(reconstructed.retiredAt, DateTime(2026, 9, 20, 10, 30));
    });
  });
}
