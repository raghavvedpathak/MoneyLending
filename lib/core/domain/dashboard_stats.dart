import '../engine/ledger_engine.dart';

/// §3.5 Dashboard summary stats (FIX-DASH-NET-1).
/// Total principal, total interest accrued and total due for Borrower side and Lender side,
/// active count for each side, and netInterest = borrower interest accrued − lender interest accrued
/// (accrual basis, ACTIVE records, may be negative, exact difference in paise with no rounding step).
class DashboardStats {
  // Borrower side
  final Money totalPrincipalLent;
  final Money totalInterestAccruedBorrowers;
  final Money totalDueBorrowers;
  final int activeBorrowerCount;

  // Lender side
  final Money totalPrincipalBorrowed;
  final Money totalInterestPayableLenders;
  final Money totalDueLenders;
  final int activeLenderCount;

  // Aggregate: borrower interest accrued − lender interest accrued (FIX-DASH-NET-1)
  final Money netInterest;

  const DashboardStats({
    required this.totalPrincipalLent,
    required this.totalInterestAccruedBorrowers,
    required this.totalDueBorrowers,
    required this.activeBorrowerCount,
    required this.totalPrincipalBorrowed,
    required this.totalInterestPayableLenders,
    required this.totalDueLenders,
    required this.activeLenderCount,
    required this.netInterest,
  });

  // Backward compatibility & convenience getters
  Money get totalLent => totalPrincipalLent;
  Money get totalBorrowed => totalPrincipalBorrowed;
  Money get totalPrincipalBorrowers => totalPrincipalLent;
  Money get totalPrincipalLenders => totalPrincipalBorrowed;
  Money get totalInterestBorrowers => totalInterestAccruedBorrowers;
  Money get totalInterestLenders => totalInterestPayableLenders;

  static const DashboardStats zero = DashboardStats(
    totalPrincipalLent: Money.zero,
    totalInterestAccruedBorrowers: Money.zero,
    totalDueBorrowers: Money.zero,
    activeBorrowerCount: 0,
    totalPrincipalBorrowed: Money.zero,
    totalInterestPayableLenders: Money.zero,
    totalDueLenders: Money.zero,
    activeLenderCount: 0,
    netInterest: Money.zero,
  );
}

/// Dashboard view data.
class DashboardData {
  final DashboardStats stats;
  const DashboardData(this.stats);
}
