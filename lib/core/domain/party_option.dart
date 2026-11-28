import 'enums.dart';
import 'payment.dart';
import 'record_type.dart';

enum PartyType {
  borrower,
  lender;

  bool get isBorrower => this == PartyType.borrower;
  bool get isLender => this == PartyType.lender;
}

/// View data for BorrowerPicker and LenderPicker (Step 6; R618-6).
class PartyOption {
  final String id;
  final String displayId;
  final String name;
  final PartyType partyType;
  final LenderType? lenderType; // null for Borrower
  final String subtitle; // phone or institutionDetails; may be empty
  final int activeRecordCount;

  const PartyOption({
    required this.id,
    required this.displayId,
    required this.name,
    required this.partyType,
    this.lenderType,
    required this.subtitle,
    required this.activeRecordCount,
  });
}

/// Payment with party linking information for lists/history (§4 getPaymentByPaymentId).
class PaymentWithPartyLink {
  final String paymentId;
  final String recordId;
  final String partyId;
  final String partyDisplayId;
  final String partyName;
  final PartyType partyType;
  final Payment? payment;
  final RecordType? recordType;
  final String? transactionId;

  const PaymentWithPartyLink({
    required this.paymentId,
    required this.recordId,
    required this.partyId,
    required this.partyDisplayId,
    required this.partyName,
    required this.partyType,
    this.payment,
    this.recordType,
    this.transactionId,
  });
}
