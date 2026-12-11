/// Distinguishes Borrower records (money lent) from Lender records (money borrowed) (§1.6, D17).
///
/// User-visible wording lives exclusively in `RecordLabels` (`app_text.dart` / `app_ui.dart`).
/// Legacy wire names (`GIVEN` / `TAKEN`) exist ONLY in `BackupDecode` (Step 10).
enum RecordType {
  borrower('borrower'),
  lender('lender');

  const RecordType(this.value);

  final String value;

  bool get isBorrower => this == RecordType.borrower;
  bool get isLender => this == RecordType.lender;

  String toWireString() => value;

  static RecordType fromWireString(String raw) {
    switch (raw.trim().toLowerCase()) {
      case 'borrower':
        return RecordType.borrower;
      case 'lender':
        return RecordType.lender;
      default:
        throw ArgumentError('Unknown RecordType string: "$raw"');
    }
  }
}
