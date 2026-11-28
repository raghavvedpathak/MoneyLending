import 'terminology.dart';

/// §1.6 RecordType: Distinguishes ledger records between money lent vs money borrowed.
enum RecordType {
  borrower('borrower'),
  lender('lender');

  final String value;
  const RecordType(this.value);

  bool get isBorrower => this == RecordType.borrower;
  bool get isLender => this == RecordType.lender;

  String get actionVerb => isBorrower
      ? LedgerTerminology.borrowerActionVerb
      : LedgerTerminology.lenderActionVerb;

  String get dateLabel => isBorrower
      ? LedgerTerminology.borrowerDateLabel
      : LedgerTerminology.lenderDateLabel;

  String get totalDueTodayLabel => isBorrower
      ? LedgerTerminology.borrowerTotalDueToday
      : LedgerTerminology.lenderTotalDueToday;

  String get dashboardTotalLabel => isBorrower
      ? LedgerTerminology.borrowerDashboardTotal
      : LedgerTerminology.lenderDashboardTotal;

  String get entityName => isBorrower
      ? LedgerTerminology.borrowerEntity
      : LedgerTerminology.lenderEntity;

  String get tableName => isBorrower
      ? LedgerTerminology.borrowerTable
      : LedgerTerminology.lenderTable;

  static RecordType fromWireString(String str) {
    final normalized = str.trim().toUpperCase();
    if (normalized == 'BORROWER' || normalized == LedgerTerminology.legacyRecordGiven) {
      return RecordType.borrower;
    }
    if (normalized == 'LENDER' || normalized == LedgerTerminology.legacyRecordTaken) {
      return RecordType.lender;
    }
    throw ArgumentError('Unknown RecordType string: "$str"');
  }

  String toWireString() => value;
}
