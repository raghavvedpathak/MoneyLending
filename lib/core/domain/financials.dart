import '../engine/ledger_engine.dart';

/// §3 Domain model for financial calculations (8 fields).
class Financials {
  final Money totalInterest;
  final Money totalPaid;
  final Money interestPaid;
  final Money principalPaid;
  final Money outstandingInterest;
  final Money outstandingPrincipal;
  final Money totalDue;
  final Money overpaymentAmount;

  const Financials({
    required this.totalInterest,
    required this.totalPaid,
    required this.interestPaid,
    required this.principalPaid,
    required this.outstandingInterest,
    required this.outstandingPrincipal,
    required this.totalDue,
    required this.overpaymentAmount,
  });

  static const Financials zero = Financials(
    totalInterest: Money.zero,
    totalPaid: Money.zero,
    interestPaid: Money.zero,
    principalPaid: Money.zero,
    outstandingInterest: Money.zero,
    outstandingPrincipal: Money.zero,
    totalDue: Money.zero,
    overpaymentAmount: Money.zero,
  );
}
