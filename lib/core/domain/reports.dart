import 'enums.dart';
import 'ledger_record.dart';
import 'money.dart';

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

/// Summary report for a Lender across active records (§3.5, Step 8).
class LenderReport {
  final String lenderId;
  final String displayId;
  final LenderType lenderType;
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
    this.lenderType = LenderType.individual,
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

/// Section classification for a deal in the Profit report (§3.4, D74).
enum ProfitDealKind {
  ownMoney,
  linkedToBorrowed,
  unlinkedBorrowing,
}

/// Single deal row in the Profit report (§3.4, D74, Step 8).
///
/// - `ownMoney`: Borrower record with no linked Lender records (`interestCost` = 0).
/// - `linkedToBorrowed`: Borrower record + all Lender records linked to it.
/// - `unlinkedBorrowing`: Lender record with null or unresolvable `linkedRecordId`
///   (`interestEarned` = 0, `writtenOff` = 0, `accruedProfit` = `-interestCost`).
class ProfitDeal {
  const ProfitDeal({
    required this.kind,
    required this.primaryRecord,
    required this.interestEarned,
    required this.interestCost,
    required this.writtenOff,
    required this.accruedProfit,
    required this.cashProfit,
    required this.isFinal,
    this.linkedLenderRecords = const [],
  });

  final ProfitDealKind kind;
  final LedgerRecord primaryRecord;
  final List<LedgerRecord> linkedLenderRecords;
  final Money interestEarned;
  final Money interestCost;
  final Money writtenOff;
  final Money accruedProfit;
  final Money cashProfit;
  final bool isFinal;
}

/// Aggregated totals for a Profit section or overall Profit report (§3.4, D74).
class ProfitTotals {
  const ProfitTotals({
    this.interestEarned = Money.zero,
    this.interestCost = Money.zero,
    this.writtenOff = Money.zero,
    this.accruedProfit = Money.zero,
    this.cashProfit = Money.zero,
  });

  final Money interestEarned;
  final Money interestCost;
  final Money writtenOff;
  final Money accruedProfit;
  final Money cashProfit;
}

/// Full Profit report covering all active and settled records (§3.4, D74, Step 8).
class ProfitReport {
  const ProfitReport({
    required this.ownMoneyDeals,
    required this.linkedDeals,
    required this.unlinkedBorrowingDeals,
    required this.ownMoneyTotals,
    required this.linkedTotals,
    required this.unlinkedTotals,
    required this.grandTotals,
  });

  final List<ProfitDeal> ownMoneyDeals;
  final List<ProfitDeal> linkedDeals;
  final List<ProfitDeal> unlinkedBorrowingDeals;
  final ProfitTotals ownMoneyTotals;
  final ProfitTotals linkedTotals;
  final ProfitTotals unlinkedTotals;
  final ProfitTotals grandTotals;
}

/// One month's accrual profit and loss line (D103, D104).
class MonthlyProfit {
  const MonthlyProfit({
    required this.year,
    required this.month,
    required this.interestEarned,
    required this.interestCost,
    required this.interestMargin,
    required this.writtenOff,
    required this.lenderWaived,
    required this.profit,
    required this.isPartialMonth,
  });

  final int year;
  final int month;
  final Money interestEarned;
  final Money interestCost;
  final Money interestMargin;
  final Money writtenOff;
  final Money lenderWaived;
  final Money profit;
  final bool isPartialMonth;
}

/// Complete payload for the Reports Monthly Profit & Loss sub-tab (D103, D104).
class MonthlyProfitReport {
  const MonthlyProfitReport({
    required this.selectedMonth,
    required this.strip12Months,
    required this.cashMemo,
    required this.unplacedSettledCount,
    this.uncollectedInterestToday,
    this.overdueInterestOwed,
    this.totalShortfall,
  });

  final MonthlyProfit selectedMonth;
  final List<MonthlyProfit> strip12Months;
  final MonthlyEarning cashMemo;
  final Money? uncollectedInterestToday; // current month only
  final Money? overdueInterestOwed; // current month only
  final Money? totalShortfall; // current month only
  final int unplacedSettledCount;
}
