/// §1.6 Terminology and labels for Borrower and Lender domains.
abstract final class LedgerTerminology {
  static const String borrowerEntity = 'Borrower';
  static const String borrowerPlural = 'Borrowers';
  static const String borrowerTable = 'borrowers';
  static const String borrowerActionVerb = 'lent';
  static const String borrowerDateLabel = 'Date lent';
  static const String borrowerTotalDueToday = 'Total due today';
  static const String borrowerDashboardTotal = 'total lent';
  static const String borrowerScreenTitle = 'BorrowerListScreen';
  static const String legacyCustomer = 'Customer';
  static const String legacyRecordGiven = 'GIVEN';

  static const String lenderEntity = 'Lender';
  static const String lenderPlural = 'Lenders';
  static const String lenderTable = 'lenders';
  static const String lenderActionVerb = 'borrowed';
  static const String lenderDateLabel = 'Date borrowed';
  static const String lenderTotalDueToday = 'Total due to lender today';
  static const String lenderDashboardTotal = 'total borrowed';
  static const String lenderScreenTitle = 'LenderListScreen';
  static const String legacyRecordTaken = 'TAKEN';
}
