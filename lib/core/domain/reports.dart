import '../engine/ledger_engine.dart';

/// Summary report for a Borrower across active records (§3.5).
class BorrowerReport {
  final String borrowerId;
  final String displayId;
  final String name;
  final String phone;
  final int activeRecordCount;
  final Money totalPrincipalLent;
  final Money totalInterestAccrued;
  final Money totalPaid;
  final Money totalDue;
  final bool isOverdue; // PDF Overdue Flag derived from the overdue list, never stored

  const BorrowerReport({
    required this.borrowerId,
    required this.displayId,
    required this.name,
    required this.phone,
    required this.activeRecordCount,
    required this.totalPrincipalLent,
    required this.totalInterestAccrued,
    required this.totalPaid,
    required this.totalDue,
    this.isOverdue = false,
  });

  Money get totalPrincipal => totalPrincipalLent;
  Money get totalInterest => totalInterestAccrued;
}

/// Summary report for a Lender across active records (§3.5).
class LenderReport {
  final String lenderId;
  final String displayId;
  final String name;
  final String phone;
  final int activeRecordCount;
  final Money totalPrincipalBorrowed;
  final Money totalInterestPayable;
  final Money totalPaid;
  final Money totalDueToLender;
  final bool isOverdue; // PDF Overdue Flag derived from the overdue list, never stored

  const LenderReport({
    required this.lenderId,
    required this.displayId,
    required this.name,
    required this.phone,
    required this.activeRecordCount,
    required this.totalPrincipalBorrowed,
    required this.totalInterestPayable,
    required this.totalPaid,
    required this.totalDueToLender,
    this.isOverdue = false,
  });

  Money get totalPrincipal => totalPrincipalBorrowed;
  Money get totalInterest => totalInterestPayable;
  Money get totalDue => totalDueToLender;
}

/// Monthly earnings entry (§3.5).
/// Cash-basis: interest received (Borrower records) − interest paid (Lender records).
/// Labelled "Net interest (cash)". Records of every status are read.
class MonthlyEarning {
  final int year;
  final int month;
  final Money interestReceived;
  final Money interestPaid;
  final Money net; // net = received - paid

  const MonthlyEarning({
    required this.year,
    required this.month,
    required this.interestReceived,
    required this.interestPaid,
    required this.net,
  });
}
