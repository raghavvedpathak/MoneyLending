import 'package:flutter_test/flutter_test.dart';
import 'package:money_lending/core/domain/record_type.dart';
import 'package:money_lending/core/domain/terminology.dart';

void main() {
  group('§1.6 Terminology and RecordType [R4]', () {
    test('Borrower domain labels and invariants', () {
      const type = RecordType.borrower;

      expect(type.isBorrower, isTrue);
      expect(type.isLender, isFalse);
      expect(type.entityName, 'Borrower');
      expect(type.tableName, 'borrowers');

      // Word order rule: "lent" belongs to Borrower records
      expect(type.actionVerb, 'lent');
      expect(type.dateLabel, 'Date lent');
      expect(type.totalDueTodayLabel, 'Total due today');
      expect(type.dashboardTotalLabel, 'total lent');

      // Legacy names
      expect(LedgerTerminology.legacyCustomer, 'Customer');
      expect(LedgerTerminology.legacyRecordGiven, 'GIVEN');
    });

    test('Lender domain labels and invariants', () {
      const type = RecordType.lender;

      expect(type.isLender, isTrue);
      expect(type.isBorrower, isFalse);
      expect(type.entityName, 'Lender');
      expect(type.tableName, 'lenders');

      // Word order rule: "borrowed" belongs to Lender records
      expect(type.actionVerb, 'borrowed');
      expect(type.dateLabel, 'Date borrowed');
      expect(type.totalDueTodayLabel, 'Total due to lender today');
      expect(type.dashboardTotalLabel, 'total borrowed');

      // Legacy names
      expect(LedgerTerminology.legacyRecordTaken, 'TAKEN');
    });

    test('Wire string parsing with legacy compatibility', () {
      // Legacy wire strings
      expect(RecordType.fromWireString('GIVEN'), RecordType.borrower);
      expect(RecordType.fromWireString('given'), RecordType.borrower);
      expect(RecordType.fromWireString('TAKEN'), RecordType.lender);
      expect(RecordType.fromWireString('taken'), RecordType.lender);

      // Modern wire strings
      expect(RecordType.fromWireString('borrower'), RecordType.borrower);
      expect(RecordType.fromWireString('lender'), RecordType.lender);

      // Invalid wire string throws ArgumentError
      expect(() => RecordType.fromWireString('UNKNOWN'), throwsA(isA<ArgumentError>()));
    });
  });
}
