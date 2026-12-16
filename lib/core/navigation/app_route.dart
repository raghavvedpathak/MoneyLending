/// Party segment enum for the Borrowers & Lenders tab (§1.7, v1-37 §2.4).
enum PartySegment {
  borrowers('borrowers'),
  lenders('lenders');

  final String value;
  const PartySegment(this.value);

  static PartySegment fromQuery(String? q) {
    if (q == 'lenders') return PartySegment.lenders;
    return PartySegment.borrowers;
  }
}

/// §1.7 Routing (v1-37 §2.4): One sealed class AppRoute in lib/core/navigation
/// is the ONLY place route strings exist. Each route holds its path and parameters.
sealed class AppRoute {
  final String path;
  const AppRoute(this.path);

  // Route patterns (the ONLY place route pattern strings exist)
  static const String dashboardPattern = '/dashboard';
  static const String ledgerPattern = '/ledger';
  static const String ledgerRecordSubPattern = ':recordId';
  static const String borrowersPattern = '/borrowers';
  static const String borrowerSelectedSubPattern = 'borrower/:id';
  static const String lenderSelectedSubPattern = 'lender/:id';
  static const String reportsPattern = '/reports';
  static const String overdueSubPattern = 'overdue';
  static const String settingsPattern = '/settings';
  static const String itemRatesSubPattern = 'item-rates';
  static const String auditLogSubPattern = 'audit-log';
  static const String dataCheckSubPattern = 'data-check';
  static const String borrowerDetailPattern = '/borrower/:id';
  static const String lenderDetailPattern = '/lender/:id';
  static const String recordDetailPattern = '/record/:id';

  // Tab Shell Routes
  static const dashboard = DashboardRoute();
  static const borrowers = BorrowersRoute();
  static const ledger = LedgerRoute();
  static const reports = ReportsRoute();
  static const settings = SettingsRoute();

  // Sub-routes & Queries
  @Deprecated('Removed in Rev 6.30 D80 — delete after Phases 6 & 10 cleanup')
  static const dashboardAlerts = DashboardRoute(focusAlerts: true);
  static const borrowersLendersSegment = BorrowersRoute(segment: PartySegment.lenders);
  static const reportsOverdue = ReportsOverdueRoute();
  static const settingsItemRates = SettingsItemRatesRoute();
  static const settingsAuditLog = SettingsAuditLogRoute();
  static const settingsDataCheck = SettingsDataCheckRoute();

  // Factory methods for parameterized routes
  static BorrowerDetailRoute borrowerDetail(String id) => BorrowerDetailRoute(id);
  static LenderDetailRoute lenderDetail(String id) => LenderDetailRoute(id);
  static RecordDetailRoute recordDetail(String id) => RecordDetailRoute(id);

  // Selection Routes (Expanded/Large two-pane routes under owning tabs)
  static LedgerSelectionRoute ledgerSelection(String recordId) => LedgerSelectionRoute(recordId);
  static BorrowerSelectionRoute borrowerSelection(String id) => BorrowerSelectionRoute(id);
  static LenderSelectionRoute lenderSelection(String id) => LenderSelectionRoute(id);
}

// Shell Tab Routes
final class DashboardRoute extends AppRoute {
  @Deprecated('Removed in Rev 6.30 D80 — delete after Phases 6 & 10 cleanup')
  final bool focusAlerts;

  const DashboardRoute({
    @Deprecated('Removed in Rev 6.30 D80') this.focusAlerts = false,
  }) : super(focusAlerts ? '/dashboard?focus=alerts' : '/dashboard');
}

@Deprecated('Removed in Rev 6.30 D80 — delete after Phases 6 & 10 cleanup')
final class DashboardAlertsRoute extends DashboardRoute {
  const DashboardAlertsRoute() : super(focusAlerts: true);
}

final class BorrowersRoute extends AppRoute {
  final PartySegment segment;
  const BorrowersRoute({this.segment = PartySegment.borrowers})
      : super(segment == PartySegment.lenders
            ? '/borrowers?segment=lenders'
            : '/borrowers');
}

final class LedgerRoute extends AppRoute {
  const LedgerRoute() : super('/ledger');
}

final class ReportsRoute extends AppRoute {
  const ReportsRoute() : super('/reports');
}

final class ReportsOverdueRoute extends AppRoute {
  const ReportsOverdueRoute() : super('/reports/overdue');
}

typedef OverdueReportRoute = ReportsOverdueRoute;

final class SettingsRoute extends AppRoute {
  const SettingsRoute() : super('/settings');
}

final class SettingsItemRatesRoute extends AppRoute {
  const SettingsItemRatesRoute() : super('/settings/item-rates');
}

typedef ItemRatesRoute = SettingsItemRatesRoute;

final class SettingsAuditLogRoute extends AppRoute {
  const SettingsAuditLogRoute() : super('/settings/audit-log');
}

typedef AuditLogRoute = SettingsAuditLogRoute;

final class SettingsDataCheckRoute extends AppRoute {
  const SettingsDataCheckRoute() : super('/settings/data-check');
}

typedef DataCheckRoute = SettingsDataCheckRoute;

// Detail Routes (Sit on the root navigator)
final class BorrowerDetailRoute extends AppRoute {
  final String id;
  BorrowerDetailRoute(this.id) : super('/borrower/$id');
}

final class LenderDetailRoute extends AppRoute {
  final String id;
  LenderDetailRoute(this.id) : super('/lender/$id');
}

final class RecordDetailRoute extends AppRoute {
  final String id;
  RecordDetailRoute(this.id) : super('/record/$id');
}

// Selection Routes (Two-pane selection inside shell for Expanded/Large >= 840 dp)
final class LedgerSelectionRoute extends AppRoute {
  final String recordId;
  LedgerSelectionRoute(this.recordId) : super('/ledger/$recordId');
}

typedef LedgerRecordRoute = LedgerSelectionRoute;

final class BorrowerSelectionRoute extends AppRoute {
  final String id;
  BorrowerSelectionRoute(this.id) : super('/borrowers/borrower/$id');
}

typedef BorrowerSelectedRoute = BorrowerSelectionRoute;

final class LenderSelectionRoute extends AppRoute {
  final String id;
  LenderSelectionRoute(this.id) : super('/borrowers/lender/$id');
}

typedef LenderSelectedRoute = LenderSelectionRoute;
