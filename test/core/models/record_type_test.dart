import 'package:flutter_test/flutter_test.dart';
import 'package:money_lending/core/data/backup/backup_decode.dart';
import 'package:money_lending/core/domain/record_type.dart';
import 'package:money_lending/core/ui/app_text.dart';

void main() {
  group('§1.6 RecordLabels and RecordType [R4, D57]', () {
    test('Borrower domain flags and UI RecordLabels', () {
      const type = RecordType.borrower;
      final labels = RecordLabels.forType(type);

      expect(type.isBorrower, isTrue);
      expect(type.isLender, isFalse);
      expect(type.toWireString(), 'borrower');

      // Word order rule: "lent" belongs to Borrower records
      expect(labels.typeLabel, 'Lent to Borrower');
      expect(labels.dateLabel, 'Date lent');
      expect(labels.totalDueLabel, 'Total due today');
    });

    test('Lender domain flags and UI RecordLabels', () {
      const type = RecordType.lender;
      final labels = RecordLabels.forType(type);

      expect(type.isLender, isTrue);
      expect(type.isBorrower, isFalse);
      expect(type.toWireString(), 'lender');

      // Word order rule: "borrowed" belongs to Lender records
      expect(labels.typeLabel, 'Borrowed from Lender');
      expect(labels.dateLabel, 'Date borrowed');
      expect(labels.totalDueLabel, 'Total due to lender today');
    });

    test('Modern RecordType wire string parsing rejects legacy strings', () {
      expect(RecordType.fromWireString('borrower'), RecordType.borrower);
      expect(RecordType.fromWireString('lender'), RecordType.lender);

      expect(() => RecordType.fromWireString('GIVEN'), throwsA(isA<ArgumentError>()));
      expect(() => RecordType.fromWireString('TAKEN'), throwsA(isA<ArgumentError>()));
      expect(() => RecordType.fromWireString('UNKNOWN'), throwsA(isA<ArgumentError>()));
    });

    test('Legacy GIVEN/TAKEN strings are mapped only in BackupDecode', () {
      expect(BackupDecode.decodeRecordType('GIVEN'), RecordType.borrower);
      expect(BackupDecode.decodeRecordType('given'), RecordType.borrower);
      expect(BackupDecode.decodeRecordType('TAKEN'), RecordType.lender);
      expect(BackupDecode.decodeRecordType('taken'), RecordType.lender);
      expect(BackupDecode.decodeRecordType('borrower'), RecordType.borrower);
      expect(BackupDecode.decodeRecordType('lender'), RecordType.lender);
    });
  });
}
