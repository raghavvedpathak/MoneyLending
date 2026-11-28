import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart';

import '../core/navigation/app_route.dart';
import '../core/navigation/navigation_helpers.dart';
import '../core/ui/adaptive_list_detail.dart';
import '../core/ui/app_text.dart';
import '../core/ui/app_ui.dart';
import '../core/ui/backup_reminder_banner.dart';
import '../core/ui/new_record_launcher.dart';
import '../features/borrowers/ui/borrower_detail_screen.dart';
import '../features/borrowers/ui/borrower_list_screen.dart';
import '../features/dashboard/ui/dashboard_screen.dart';
import '../features/ledger/ui/ledger_screen.dart';
import '../features/lenders/ui/lender_detail_screen.dart';
import '../features/lenders/ui/lender_list_screen.dart';
import '../features/record_entry/ui/record_detail_screen.dart';
import '../features/reports/ui/reports_screen.dart';
import '../features/settings/ui/audit_log_screen.dart';
import '../features/settings/ui/item_rates_screen.dart';
import '../features/settings/ui/settings_screen.dart';
import 'app_launchers.dart';

final GlobalKey<NavigatorState> rootNavigatorKey = GlobalKey<NavigatorState>();

/// Tracks when `/reports/overdue` was opened directly from the Dashboard overdue banner
/// so system/app-bar Back returns cleanly to `/dashboard` (§Step 5 Gate).
class _OverdueFromDashboardNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void setFromDashboard(bool value) {
    state = value;
  }
}

final _openedOverdueFromDashboardProvider =
    NotifierProvider<_OverdueFromDashboardNotifier, bool>(
  _OverdueFromDashboardNotifier.new,
);

/// Creates the application GoRouter with StatefulShellRoute.indexedStack (§1.7, §Step 5).
GoRouter createAppRouter({String initialLocation = '/dashboard'}) {
  ensureAppLaunchersRegistered();
  return GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: initialLocation,
    routes: [
      // Stateful shell for the tabs (Dashboard, Ledger, Borrowers & Lenders, Reports, Settings)
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return _AppShellScaffold(
            navigationShell: navigationShell,
            onOpenNewRecord: () {
              final targetContext = rootNavigatorKey.currentContext ?? context;
              showNewRecordTypeMenuAndSheet(targetContext);
            },
          );
        },
        branches: [
          // Branch 0: Dashboard
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/dashboard',
                builder: (context, state) {
                  final focusAlerts =
                      state.uri.queryParameters['focus'] == 'alerts';
                  return _DashboardRouteAdapter(focusAlerts: focusAlerts);
                },
              ),
            ],
          ),

          // Branch 1: Ledger (with child selection route for two-pane mode)
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/ledger',
                builder: (context, state) => LedgerScreen(
                  detailBuilder: (context, id) =>
                      RecordDetailScreen(recordId: id, showAppBar: false),
                ),
                routes: [
                  GoRoute(
                    path: ':recordId',
                    builder: (context, state) {
                      final recordId = state.pathParameters['recordId']!;
                      return LedgerScreen(
                        selectedRecordId: recordId,
                        detailBuilder: (context, id) =>
                            RecordDetailScreen(recordId: id, showAppBar: false),
                        onShrinkWithSelection: (id) {
                          final router = GoRouter.of(context);
                          router.go(AppRoute.ledger.path);
                          WidgetsBinding.instance.addPostFrameCallback((_) {
                            router.push(
                              AppRoute.recordDetail(id).path,
                              extra: DetailNavigationExtra(
                                origin: DetailOrigin.listPane,
                                selectionRoutePath:
                                    AppRoute.ledgerSelection(id).path,
                                listBaseRoutePath: AppRoute.ledger.path,
                              ),
                            );
                          });
                        },
                      );
                    },
                  ),
                ],
              ),
            ],
          ),

          // Branch 2: Borrowers & Lenders (with segment query & selection routes)
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/borrowers',
                builder: (context, state) {
                  final segment = PartySegment.fromQuery(
                    state.uri.queryParameters['segment'],
                  );
                  return _PartiesTabScreen(segment: segment);
                },
                routes: [
                  GoRoute(
                    path: 'borrower/:id',
                    builder: (context, state) {
                      final id = state.pathParameters['id']!;
                      return _PartiesTabScreen(
                        segment: PartySegment.borrowers,
                        selectedId: id,
                        onShrinkWithSelection: (selectedId) {
                          final router = GoRouter.of(context);
                          router.go(AppRoute.borrowers.path);
                          WidgetsBinding.instance.addPostFrameCallback((_) {
                            router.push(
                              AppRoute.borrowerDetail(selectedId).path,
                              extra: DetailNavigationExtra(
                                origin: DetailOrigin.listPane,
                                selectionRoutePath:
                                    AppRoute.borrowerSelection(selectedId).path,
                                listBaseRoutePath: AppRoute.borrowers.path,
                              ),
                            );
                          });
                        },
                      );
                    },
                  ),
                  GoRoute(
                    path: 'lender/:id',
                    builder: (context, state) {
                      final id = state.pathParameters['id']!;
                      return _PartiesTabScreen(
                        segment: PartySegment.lenders,
                        selectedId: id,
                        onShrinkWithSelection: (selectedId) {
                          final router = GoRouter.of(context);
                          router.go(AppRoute.borrowersLendersSegment.path);
                          WidgetsBinding.instance.addPostFrameCallback((_) {
                            router.push(
                              AppRoute.lenderDetail(selectedId).path,
                              extra: DetailNavigationExtra(
                                origin: DetailOrigin.listPane,
                                selectionRoutePath:
                                    AppRoute.lenderSelection(selectedId).path,
                                listBaseRoutePath:
                                    AppRoute.borrowersLendersSegment.path,
                              ),
                            );
                          });
                        },
                      );
                    },
                  ),
                ],
              ),
            ],
          ),

          // Branch 3: Reports (5 sub-tabs + /reports/overdue sub-route)
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/reports',
                builder: (context, state) => const ReportsScreen(),
                routes: [
                  GoRoute(
                    path: 'overdue',
                    builder: (context, state) =>
                        const _ReportsOverdueRouteAdapter(),
                  ),
                ],
              ),
            ],
          ),

          // Branch 4: Settings (with /settings/item-rates & /settings/audit-log)
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/settings',
                builder: (context, state) => const SettingsScreen(),
                routes: [
                  GoRoute(
                    path: 'item-rates',
                    builder: (context, state) => const ItemRatesScreen(),
                  ),
                  GoRoute(
                    path: 'audit-log',
                    builder: (context, state) => const AuditLogScreen(),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),

      // Detail routes on root navigator (full screen when pushed)
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/borrower/:id',
        builder: (context, state) {
          final id = state.pathParameters['id']!;
          return _RootDetailResizeWrapper(
            extra: state.extra,
            child: BorrowerDetailScreen(borrowerId: id, showAppBar: true),
          );
        },
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/lender/:id',
        builder: (context, state) {
          final id = state.pathParameters['id']!;
          return _RootDetailResizeWrapper(
            extra: state.extra,
            child: LenderDetailScreen(lenderId: id, showAppBar: true),
          );
        },
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/record/:id',
        builder: (context, state) {
          final id = state.pathParameters['id']!;
          return _RootDetailResizeWrapper(
            extra: state.extra,
            child: RecordDetailScreen(recordId: id, showAppBar: true),
          );
        },
      ),
    ],
  );
}

class _AppShellScaffold extends StatelessWidget {
  final StatefulNavigationShell navigationShell;
  final VoidCallback onOpenNewRecord;

  const _AppShellScaffold({
    required this.navigationShell,
    required this.onOpenNewRecord,
  });

  List<NavigationItem> _navItems() {
    return const [
      NavigationItem(
        key: ValueKey<int>(0),
        overflow: NavigationOverflow.ellipsis,
        label: Text(AppText.tabDashboard),
        child: Icon(AppIcons.dashboard),
      ),
      NavigationItem(
        key: ValueKey<int>(1),
        overflow: NavigationOverflow.ellipsis,
        label: Text(AppText.tabLedger),
        child: Icon(AppIcons.ledger),
      ),
      NavigationItem(
        key: ValueKey<int>(2),
        overflow: NavigationOverflow.ellipsis,
        label: Text(AppText.tabBorrowersAndLenders),
        child: Icon(AppIcons.borrowers),
      ),
      NavigationItem(
        key: ValueKey<int>(3),
        overflow: NavigationOverflow.ellipsis,
        label: Text(AppText.tabReports),
        child: Icon(AppIcons.reports),
      ),
      NavigationItem(
        key: ValueKey<int>(4),
        overflow: NavigationOverflow.ellipsis,
        label: Text(AppText.tabSettings),
        child: Icon(AppIcons.settings),
      ),
    ];
  }

  void _onSelectKey(Key? key) {
    if (key is ValueKey<int>) {
      final index = key.value;
      navigationShell.goBranch(
        index,
        initialLocation: index == navigationShell.currentIndex,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final windowClass = windowClassOf(context);
    final theme = Theme.of(context);
    final selectedKey = ValueKey<int>(navigationShell.currentIndex);

    final Widget shellScaffold;
    if (windowClass.isCompact) {
      shellScaffold = Scaffold(
        footers: [
          DecoratedBox(
            decoration: BoxDecoration(
              color: theme.colorScheme.card,
              border: Border(top: BorderSide(color: theme.colorScheme.border)),
            ),
            child: NavigationBar(
              expanded: true,
              alignment: NavigationBarAlignment.spaceAround,
              labelType: NavigationLabelType.all,
              backgroundColor: theme.colorScheme.card,
              selectedKey: selectedKey,
              onSelected: _onSelectKey,
              children: _navItems(),
            ),
          ),
        ],
        child: navigationShell,
      );
    } else if (windowClass.isExtendedRail) {
      shellScaffold = Scaffold(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: 236,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: theme.colorScheme.card,
                  border: Border(
                    right: BorderSide(color: theme.colorScheme.border),
                  ),
                ),
                child: SafeArea(
                  right: false,
                  bottom: false,
                  child: NavigationSidebar(
                    backgroundColor: theme.colorScheme.card,
                    selectedKey: selectedKey,
                    onSelected: _onSelectKey,
                    header: [
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(
                            AppTokens.space12,
                            AppTokens.space12,
                            AppTokens.space12,
                            AppTokens.space8,
                          ),
                          child: Row(
                            children: [
                              const AppIconBadge(
                                icon: AppIcons.lenders,
                                size: 32,
                              ),
                              const Gap(AppTokens.space8),
                              Expanded(
                                child: Text(
                                  AppText.appName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.typography.base.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                    children: _navItems(),
                  ),
                ),
              ),
            ),
            Expanded(child: navigationShell),
          ],
        ),
      );
    } else {
      shellScaffold = Scaffold(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: 96,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: theme.colorScheme.card,
                  border: Border(
                    right: BorderSide(color: theme.colorScheme.border),
                  ),
                ),
                child: SafeArea(
                  right: false,
                  bottom: false,
                  child: NavigationRail(
                    alignment: NavigationRailAlignment.start,
                    labelType: NavigationLabelType.all,
                    labelPosition: NavigationLabelPosition.bottom,
                    backgroundColor: theme.colorScheme.card,
                    selectedKey: selectedKey,
                    onSelected: _onSelectKey,
                    children: _navItems(),
                  ),
                ),
              ),
            ),
            Expanded(child: navigationShell),
          ],
        ),
      );
    }

    return AppShortcuts(
      onNewRecord: onOpenNewRecord,
      child: shellScaffold,
    );
  }
}

/// Bridges Dashboard Overdue banner navigation (`router.go(OverdueReportRoute)`)
/// with clean Back-to-Dashboard support (§Step 5 Gate).
class _DashboardRouteAdapter extends ConsumerWidget {
  final bool focusAlerts;

  const _DashboardRouteAdapter({required this.focusAlerts});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return DashboardScreen(
      focusAlerts: focusAlerts,
      backupBannerSlot: BackupReminderBanner(
        onOpenBackupSettings: () => context.go(AppRoute.settings.path),
      ),
      onOpenOverdue: () {
        ref
            .read(_openedOverdueFromDashboardProvider.notifier)
            .setFromDashboard(true);
        context.go(AppRoute.reportsOverdue.path);
      },
    );
  }
}

/// Combines Borrowers & Lenders segments into Tab 2 (`Borrowers & Lenders`),
/// isolating `features/borrowers` and `features/lenders` inside `app/`.
class _PartiesTabScreen extends StatelessWidget {
  final PartySegment segment;
  final String? selectedId;
  final ValueChanged<String>? onShrinkWithSelection;

  const _PartiesTabScreen({
    required this.segment,
    this.selectedId,
    this.onShrinkWithSelection,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      headers: [
        AppBar(
          title: const Text(AppText.tabBorrowersAndLenders),
        ),
        Divider(height: 1, thickness: 1, color: theme.colorScheme.border),
      ],
      child: SafeArea(
        top: false,
        bottom: false,
        child: AdaptiveListDetail(
          selectedId: selectedId,
          onShrinkWithSelection: onShrinkWithSelection,
          listBuilder: (ctx) => Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppTokens.space12,
                  AppTokens.space12,
                  AppTokens.space12,
                  AppTokens.space4,
                ),
                child: Tabs(
                  key: const Key('parties_segment_control'),
                  index: segment == PartySegment.borrowers ? 0 : 1,
                  expand: true,
                  onChanged: (idx) {
                    ctx.go(
                      idx == 1
                          ? AppRoute.borrowersLendersSegment.path
                          : AppRoute.borrowers.path,
                    );
                  },
                  children: const [
                    TabItem(
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(AppIcons.borrowers, size: 16),
                          Gap(6),
                          Flexible(
                            child: Text(
                              AppText.tabBorrowers,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                    TabItem(
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(AppIcons.lenders, size: 16),
                          Gap(6),
                          Flexible(
                            child: Text(
                              AppText.tabLenders,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: segment == PartySegment.borrowers
                    ? BorrowerListScreen(selectedBorrowerId: selectedId)
                    : LenderListScreen(selectedLenderId: selectedId),
              ),
            ],
          ),
          detailBuilder: (ctx, id) => segment == PartySegment.borrowers
              ? BorrowerDetailScreen(borrowerId: id, showAppBar: false)
              : LenderDetailScreen(lenderId: id, showAppBar: false),
        ),
      ),
    );
  }
}

/// Promotes a full-screen detail back into its two-pane selection route when
/// the window grows past 840 dp ONLY when opened from a list pane (§Step 5).
class _RootDetailResizeWrapper extends StatefulWidget {
  final Object? extra;
  final Widget child;

  const _RootDetailResizeWrapper({
    required this.extra,
    required this.child,
  });

  @override
  State<_RootDetailResizeWrapper> createState() =>
      _RootDetailResizeWrapperState();
}

class _RootDetailResizeWrapperState extends State<_RootDetailResizeWrapper> {
  bool _promoted = false;

  @override
  Widget build(BuildContext context) {
    final extra = widget.extra;
    final windowClass = windowClassOf(context);
    if (!_promoted &&
        windowClass.isTwoPane &&
        extra is DetailNavigationExtra &&
        extra.origin == DetailOrigin.listPane) {
      _promoted = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        GoRouter.of(context).go(extra.selectionRoutePath);
      });
    }
    return widget.child;
  }
}

class _ReportsOverdueRouteAdapter extends ConsumerWidget {
  const _ReportsOverdueRouteAdapter();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fromDashboard = ref.watch(_openedOverdueFromDashboardProvider);

    void handleBack() {
      if (fromDashboard) {
        ref
            .read(_openedOverdueFromDashboardProvider.notifier)
            .setFromDashboard(false);
        context.go(AppRoute.dashboard.path);
      } else if (context.canPop()) {
        context.pop();
      } else {
        context.go(AppRoute.reports.path);
      }
    }

    return PopScope(
      canPop: !fromDashboard && context.canPop(),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) handleBack();
      },
      child: ReportsScreen(
        openOnOverdue: true,
        onBack: handleBack,
      ),
    );
  }
}
