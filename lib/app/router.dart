import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/data/providers/repository_providers.dart';
import '../core/navigation/app_route.dart';
import '../core/navigation/navigation_helpers.dart';
import '../core/security/app_lock_controller.dart';
import '../core/ui/app_text.dart';
import '../core/ui/app_ui.dart';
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
import '../features/settings/ui/data_check_screen.dart';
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
GoRouter createAppRouter({String initialLocation = AppRoute.dashboardPattern}) {
  ensureAppLaunchersRegistered();
  return GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: initialLocation,
    routes: [
      // Stateful shell for the tabs (Dashboard, Ledger, Borrowers & Lenders, Reports, Settings)
      StatefulShellRoute(
        navigatorContainerBuilder: (context, navigationShell, children) =>
            _AnimatedBranchContainer(
          currentIndex: navigationShell.currentIndex,
          children: children,
        ),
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
                path: AppRoute.dashboardPattern,
                builder: (context, state) {
                  return const _DashboardRouteAdapter();
                },
              ),
            ],
          ),

          // Branch 1: Ledger (with child selection route for two-pane mode)
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoute.ledgerPattern,
                builder: (context, state) => LedgerScreen(
                  detailBuilder: (context, id) =>
                      RecordDetailScreen(recordId: id, showAppBar: false),
                ),
                routes: [
                  GoRoute(
                    path: AppRoute.ledgerRecordSubPattern,
                    builder: (context, state) {
                      final recordId = state.pathParameters['recordId']!;
                      return LedgerScreen(
                        selectedRecordId: recordId,
                        onClearSelection: () =>
                            GoRouter.of(context).go(AppRoute.ledger.path),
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
                path: AppRoute.borrowersPattern,
                builder: (context, state) {
                  final segment = PartySegment.fromQuery(
                    state.uri.queryParameters['segment'],
                  );
                  return _PartiesTabScreen(segment: segment);
                },
                routes: [
                  GoRoute(
                    path: AppRoute.borrowerSelectedSubPattern,
                    builder: (context, state) {
                      final id = state.pathParameters['id']!;
                      return _PartiesTabScreen(
                        segment: PartySegment.borrowers,
                        selectedId: id,
                        onClearSelection: () =>
                            GoRouter.of(context).go(AppRoute.borrowers.path),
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
                    path: AppRoute.lenderSelectedSubPattern,
                    builder: (context, state) {
                      final id = state.pathParameters['id']!;
                      return _PartiesTabScreen(
                        segment: PartySegment.lenders,
                        selectedId: id,
                        onClearSelection: () => GoRouter.of(context)
                            .go(AppRoute.borrowersLendersSegment.path),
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

          // Branch 3: Reports (4 sub-tabs: Overview, Borrowers, Lenders, Profit + /reports/overdue sub-route, D74)
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoute.reportsPattern,
                builder: (context, state) => const ReportsScreen(),
                routes: [
                  GoRoute(
                    path: AppRoute.overdueSubPattern,
                    pageBuilder: (context, state) => CustomTransitionPage<void>(
                      key: state.pageKey,
                      transitionDuration: AppTokens.durationRouteEnter,
                      reverseTransitionDuration: AppTokens.durationRouteExit,
                      transitionsBuilder: buildSmoothRouteTransition,
                      child: const _ReportsOverdueRouteAdapter(),
                    ),
                  ),
                ],
              ),
            ],
          ),

          // Branch 4: Settings (with /settings/item-rates & /settings/audit-log)
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoute.settingsPattern,
                builder: (context, state) => const SettingsScreen(),
                routes: [
                  GoRoute(
                    path: AppRoute.itemRatesSubPattern,
                    pageBuilder: (context, state) => CustomTransitionPage<void>(
                      key: state.pageKey,
                      transitionDuration: AppTokens.durationRouteEnter,
                      reverseTransitionDuration: AppTokens.durationRouteExit,
                      transitionsBuilder: buildSmoothRouteTransition,
                      child: const ItemRatesScreen(),
                    ),
                  ),
                  GoRoute(
                    path: AppRoute.auditLogSubPattern,
                    pageBuilder: (context, state) => CustomTransitionPage<void>(
                      key: state.pageKey,
                      transitionDuration: AppTokens.durationRouteEnter,
                      reverseTransitionDuration: AppTokens.durationRouteExit,
                      transitionsBuilder: buildSmoothRouteTransition,
                      child: const AuditLogScreen(),
                    ),
                  ),
                  GoRoute(
                    path: AppRoute.dataCheckSubPattern,
                    pageBuilder: (context, state) => CustomTransitionPage<void>(
                      key: state.pageKey,
                      transitionDuration: AppTokens.durationRouteEnter,
                      reverseTransitionDuration: AppTokens.durationRouteExit,
                      transitionsBuilder: buildSmoothRouteTransition,
                      child: const DataCheckScreen(),
                    ),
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
        path: AppRoute.borrowerDetailPattern,
        pageBuilder: (context, state) {
          final id = state.pathParameters['id']!;
          return CustomTransitionPage<void>(
            key: state.pageKey,
            transitionDuration: AppTokens.durationRouteEnter,
            reverseTransitionDuration: AppTokens.durationRouteExit,
            transitionsBuilder: buildSmoothRouteTransition,
            child: _RootDetailResizeWrapper(
              extra: state.extra,
              child: BorrowerDetailScreen(borrowerId: id, showAppBar: true),
            ),
          );
        },
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoute.lenderDetailPattern,
        pageBuilder: (context, state) {
          final id = state.pathParameters['id']!;
          return CustomTransitionPage<void>(
            key: state.pageKey,
            transitionDuration: AppTokens.durationRouteEnter,
            reverseTransitionDuration: AppTokens.durationRouteExit,
            transitionsBuilder: buildSmoothRouteTransition,
            child: _RootDetailResizeWrapper(
              extra: state.extra,
              child: LenderDetailScreen(lenderId: id, showAppBar: true),
            ),
          );
        },
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoute.recordDetailPattern,
        pageBuilder: (context, state) {
          final id = state.pathParameters['id']!;
          return CustomTransitionPage<void>(
            key: state.pageKey,
            transitionDuration: AppTokens.durationRouteEnter,
            reverseTransitionDuration: AppTokens.durationRouteExit,
            transitionsBuilder: buildSmoothRouteTransition,
            child: _RootDetailResizeWrapper(
              extra: state.extra,
              child: RecordDetailScreen(recordId: id, showAppBar: true),
            ),
          );
        },
      ),
    ],
  );
}

class NavItemSpec {
  final String label;
  final IconData icon;
  final IconData selectedIcon;

  const NavItemSpec(
    this.label,
    this.icon, {
    IconData? selectedIcon,
  }) : selectedIcon = selectedIcon ?? icon;
}

Widget _buildNavBadgedIcon(
  BuildContext context, {
  required IconData icon,
  double size = AppTokens.iconSizeSmall,
  Color? color,
  bool showDot = false,
}) {
  final iconWidget = Icon(icon, size: size, color: color);
  if (!showDot) return iconWidget;
  return Badge(
    backgroundColor: context.appColors.amber,
    smallSize: AppTokens.space8,
    child: iconWidget,
  );
}

class NavigationSidebar extends StatelessWidget {
  final List<NavItemSpec> items;
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final Widget header;
  final VoidCallback? onOpenNewRecord;
  final bool showSettingsBadge;
  final Widget? footer;

  const NavigationSidebar({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onSelected,
    required this.header,
    this.onOpenNewRecord,
    this.showSettingsBadge = false,
    this.footer,
  });

  Widget _buildNavTile(BuildContext context, int index) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final item = items[index];
    final isSelected = index == selectedIndex;
    final isSettings = index == items.length - 1;
    final fg = isSelected ? colors.onPrimaryContainer : colors.onSurfaceVariant;

    return AnimatedContainer(
      duration: AppTokens.durationFast,
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        color: isSelected
            ? colors.primaryContainer.withValues(alpha: 0.92)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(AppTokens.radiusFull),
        border: Border.all(
          color: isSelected
              ? colors.primary.withValues(alpha: 0.25)
              : Colors.transparent,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(AppTokens.radiusFull),
        child: InkWell(
          onTap: () => onSelected(index),
          borderRadius: BorderRadius.circular(AppTokens.radiusFull),
          hoverColor: colors.primary.withValues(alpha: 0.06),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppTokens.space16,
              vertical: AppTokens.space12,
            ),
            child: Row(
              children: [
                _buildNavBadgedIcon(
                  context,
                  icon: isSelected ? item.selectedIcon : item.icon,
                  color: fg,
                  showDot: isSettings && showSettingsBadge,
                ),
                const Gap(AppTokens.space12),
                Expanded(
                  child: Text(
                    item.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                      color: isSelected
                          ? colors.onPrimaryContainer
                          : colors.onSurface,
                    ),
                  ),
                ),
                if (isSelected)
                  Container(
                    width: AppTokens.space6,
                    height: AppTokens.space6,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: colors.primary,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final hasSeparateSystemTab = items.length > 1;
    final coreCount = hasSeparateSystemTab ? items.length - 1 : items.length;
    final isWindows = defaultTargetPlatform == TargetPlatform.windows;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        header,
        if (onOpenNewRecord != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppTokens.space12,
              0,
              AppTokens.space12,
              AppTokens.space12,
            ),
            child: AppButton(
              key: const Key('sidebar_new_record_btn'),
              onPressed: onOpenNewRecord,
              child: Row(
                children: [
                  const Icon(AppIcons.add, size: AppTokens.iconSizeSmall),
                  const Gap(AppTokens.space8),
                  const Expanded(
                    child: Text(
                      AppText.actionNewRecord,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (isWindows) ...[
                    const Gap(AppTokens.space6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppTokens.space6,
                        vertical: AppTokens.space2,
                      ),
                      decoration: BoxDecoration(
                        color: colors.onPrimary.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(AppTokens.space6),
                      ),
                      child: Text(
                        AppText.navNewRecordShortcut,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colors.onPrimary,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        Divider(height: 1, thickness: 1, color: colors.outlineVariant),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppTokens.space10,
              AppTokens.space12,
              AppTokens.space10,
              AppTokens.space8,
            ),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppTokens.space12,
                  0,
                  AppTokens.space12,
                  AppTokens.space6,
                ),
                child: Text(
                  AppText.navSectionCore,
                  style: theme.textTheme.labelSmall?.copyWith(
                    letterSpacing: 0.8,
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ),
              for (int i = 0; i < coreCount; i++) ...[
                if (i > 0) const Gap(AppTokens.space4),
                _buildNavTile(context, i),
              ],
            ],
          ),
        ),
        if (hasSeparateSystemTab) ...[
          Divider(height: 1, thickness: 1, color: colors.outlineVariant),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppTokens.space10,
              AppTokens.space8,
              AppTokens.space10,
              AppTokens.space8,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppTokens.space12,
                    0,
                    AppTokens.space12,
                    AppTokens.space4,
                  ),
                  child: Text(
                    AppText.navSectionSystem,
                    style: theme.textTheme.labelSmall?.copyWith(
                      letterSpacing: 0.8,
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ),
                _buildNavTile(context, items.length - 1),
              ],
            ),
          ),
        ],
        if (footer != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppTokens.space12,
              0,
              AppTokens.space12,
              AppTokens.space12,
            ),
            child: footer!,
          ),
      ],
    );
  }
}

class _AppShellScaffold extends ConsumerWidget {
  final StatefulNavigationShell navigationShell;
  final VoidCallback onOpenNewRecord;

  const _AppShellScaffold({
    required this.navigationShell,
    required this.onOpenNewRecord,
  });

  static const int _settingsTabIndex = 4;

  static const List<NavItemSpec> _items = [
    NavItemSpec(
      AppText.tabDashboard,
      AppIcons.dashboardOutlined,
      selectedIcon: AppIcons.dashboard,
    ),
    NavItemSpec(
      AppText.tabLedger,
      AppIcons.ledgerOutlined,
      selectedIcon: AppIcons.ledger,
    ),
    NavItemSpec(
      AppText.tabBorrowersAndLenders,
      AppIcons.borrowersOutlined,
      selectedIcon: AppIcons.borrowers,
    ),
    NavItemSpec(
      AppText.tabReports,
      AppIcons.reportsOutlined,
      selectedIcon: AppIcons.reports,
    ),
    NavItemSpec(
      AppText.tabSettings,
      AppIcons.settingsOutlined,
      selectedIcon: AppIcons.settings,
    ),
  ];

  static const List<String> _compactLabels = [
    AppText.tabCompactDashboard,
    AppText.tabLedger,
    AppText.tabCompactParties,
    AppText.tabReports,
    AppText.tabSettings,
  ];

  void _onSelectIndex(int index) {
    if (defaultTargetPlatform == TargetPlatform.android) {
      HapticFeedback.selectionClick();
    }
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final windowClass = windowClassOf(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final semantic = context.appColors;
    final selectedIndex = navigationShell.currentIndex;

    final backupStatus = ref.watch(backupReminderStatusProvider);
    final lockEnabled = ref.watch(
      appLockControllerProvider.select((s) => s.enabled),
    );
    final showSettingsAttention =
        backupStatus.shouldShow || backupStatus.hasError;

    final Widget shellScaffold;
    if (windowClass.isCompact) {
      shellScaffold = Scaffold(
        extendBody: true,
        body: navigationShell,
        bottomNavigationBar: SafeArea(
          top: false,
          minimum: const EdgeInsets.fromLTRB(
            AppTokens.space12,
            0,
            AppTokens.space12,
            AppTokens.space10,
          ),
          child: AppGlassBar(
            key: const Key('floating_nav_dock'),
            frosted: true,
            borderRadius: BorderRadius.circular(AppTokens.radius24),
            border: Border.all(
              color: colors.outlineVariant.withValues(alpha: 0.9),
            ),
            boxShadow: AppTokens.floatingDockShadows,
            child: NavigationBar(
              selectedIndex: selectedIndex,
              onDestinationSelected: _onSelectIndex,
              destinations: [
                for (int i = 0; i < _items.length; i++)
                  NavigationDestination(
                    icon: _buildNavBadgedIcon(
                      context,
                      icon: _items[i].icon,
                      size: AppTokens.iconSizeMedium,
                      showDot: i == _settingsTabIndex && showSettingsAttention,
                    ),
                    selectedIcon: _buildNavBadgedIcon(
                      context,
                      icon: _items[i].selectedIcon,
                      size: AppTokens.iconSizeMedium,
                      showDot: i == _settingsTabIndex && showSettingsAttention,
                    ),
                    label: _compactLabels[i],
                  ),
              ],
            ),
          ),
        ),
      );
    } else if (windowClass.isExtendedRail) {
      final hasBackupFolder = backupStatus.hasFolder;
      final backupChipBg = backupStatus.hasError
          ? semantic.redContainer
          : (hasBackupFolder && !backupStatus.shouldShow
              ? semantic.greenContainer
              : semantic.amberContainer);
      final backupChipFg = backupStatus.hasError
          ? semantic.red
          : (hasBackupFolder && !backupStatus.shouldShow
              ? semantic.green
              : semantic.amber);
      final backupChipLabel = !hasBackupFolder
          ? AppText.settingsNoBackupFolderChip
          : AppText.settingsBackupReadyChip;

      shellScaffold = Scaffold(
        body: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: 248,
              child: AppGlassBar(
                frosted: true,
                border: Border(
                  right: BorderSide(color: colors.outlineVariant),
                ),
                boxShadow: AppGlassStyle.shadowsFor(subtle: true),
                child: SafeArea(
                  right: false,
                  bottom: false,
                  child: NavigationSidebar(
                    items: _items,
                    selectedIndex: selectedIndex,
                    onSelected: _onSelectIndex,
                    onOpenNewRecord: onOpenNewRecord,
                    showSettingsBadge: showSettingsAttention,
                    header: Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppTokens.space16,
                        AppTokens.space16,
                        AppTokens.space16,
                        AppTokens.space12,
                      ),
                      child: Row(
                        children: [
                          const AppBrandLogo(
                            key: Key('sidebar_brand_logo'),
                            size: 36,
                          ),
                          const Gap(AppTokens.space12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  AppText.appName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  AppText.navOfflineEncryptedBadge,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: colors.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    footer: AppGlassCard(
                      tonal: true,
                      padding: const EdgeInsets.all(AppTokens.space10),
                      borderRadius: BorderRadius.circular(AppTokens.radius12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AppFlowPill(
                            icon: AppIcons.backup,
                            label: backupChipLabel,
                            backgroundColor: backupChipBg,
                            foregroundColor: backupChipFg,
                          ),
                          if (lockEnabled) ...[
                            const Gap(AppTokens.space6),
                            AppFlowPill(
                              icon: AppIcons.lock,
                              label: AppText.settingsPinLockActiveChip,
                              backgroundColor: semantic.greenContainer,
                              foregroundColor: semantic.green,
                            ),
                          ],
                        ],
                      ),
                    ),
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
        body: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: 96,
              child: AppGlassBar(
                frosted: true,
                border: Border(
                  right: BorderSide(color: colors.outlineVariant),
                ),
                child: SafeArea(
                  right: false,
                  bottom: false,
                  child: LayoutBuilder(
                    builder: (context, constraints) => SingleChildScrollView(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: constraints.maxHeight,
                        ),
                        child: IntrinsicHeight(
                          child: NavigationRail(
                            labelType: NavigationRailLabelType.all,
                            backgroundColor: Colors.transparent,
                            selectedIndex: selectedIndex,
                            onDestinationSelected: _onSelectIndex,
                            leading: Padding(
                              padding: const EdgeInsets.only(
                                top: AppTokens.space8,
                                bottom: AppTokens.space8,
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const AppBrandLogo(
                                    key: Key('rail_brand_logo'),
                                    size: 36,
                                  ),
                                  const Gap(AppTokens.space12),
                                  Tooltip(
                                    message: AppText.actionNewRecord,
                                    child: FloatingActionButton.small(
                                      key: const Key('rail_new_record_btn'),
                                      heroTag: null,
                                      elevation: AppTokens.elevation0,
                                      onPressed: onOpenNewRecord,
                                      child: const Icon(AppIcons.add),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            destinations: [
                              for (int i = 0; i < _items.length; i++)
                                NavigationRailDestination(
                                  icon: _buildNavBadgedIcon(
                                    context,
                                    icon: _items[i].icon,
                                    size: AppTokens.iconSizeMedium,
                                    showDot: i == _settingsTabIndex &&
                                        showSettingsAttention,
                                  ),
                                  selectedIcon: _buildNavBadgedIcon(
                                    context,
                                    icon: _items[i].selectedIcon,
                                    size: AppTokens.iconSizeMedium,
                                    showDot: i == _settingsTabIndex &&
                                        showSettingsAttention,
                                  ),
                                  label: SizedBox(
                                    width: 80,
                                    child: Text(
                                      _items[i].label,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      textAlign: TextAlign.center,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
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
  const _DashboardRouteAdapter();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reminder = ref.watch(backupReminderStatusProvider);
    return DashboardScreen(
      backupBannerSlot: BackupReminderBanner(
        shouldShow: reminder.shouldShow,
        hasFolder: reminder.hasFolder,
        hasError: reminder.hasError,
        backupModeChosen: reminder.backupModeChosen,
        lastBackupError: reminder.lastBackupError,
        onOpenBackupSettings: () => context.go(AppRoute.settings.path),
      ),
      onOpenOverdue: () {
        ref
            .read(_openedOverdueFromDashboardProvider.notifier)
            .setFromDashboard(true);
        context.go(AppRoute.reportsOverdue.path);
      },
      onOpenDataCheck: () => openPush(context, AppRoute.settingsDataCheck),
      onOpenSettings: () => context.go(AppRoute.settings.path),
    );
  }
}

/// Combines Borrowers & Lenders segments into Tab 2 (`Borrowers & Lenders`),
/// isolating `features/borrowers` and `features/lenders` inside `app/`.
class _PartiesTabScreen extends StatelessWidget {
  final PartySegment segment;
  final String? selectedId;
  final ValueChanged<String>? onShrinkWithSelection;
  final VoidCallback? onClearSelection;

  const _PartiesTabScreen({
    required this.segment,
    this.selectedId,
    this.onShrinkWithSelection,
    this.onClearSelection,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isCompact = windowClassOf(context).isCompact;
    return Scaffold(
      appBar: AppBar(
        title: const Text(AppText.tabBorrowersAndLenders),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: AppTokens.space12),
            child: AppButton.tonal(
              size: AppButtonSize.sm,
              leading: const Icon(
                AppIcons.add,
                size: AppTokens.iconSizeSmall,
              ),
              onPressed: () => showNewRecordTypeMenuAndSheet(context),
              child: Text(
                isCompact ? AppText.actionNew : AppText.actionNewRecord,
              ),
            ),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(AppTokens.elevation1),
          child: Divider(
            height: AppTokens.elevation1,
            thickness: AppTokens.elevation1,
            color: colors.outlineVariant,
          ),
        ),
      ),
      body: AppCanvasBackdrop(
        child: SafeArea(
          top: false,
          bottom: false,
          child: AdaptiveListDetail(
          selectedId: selectedId,
          onShrinkWithSelection: onShrinkWithSelection,
          onClearSelection: onClearSelection,
          listBuilder: (ctx) => Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppTokens.space12,
                  AppTokens.space12,
                  AppTokens.space12,
                  AppTokens.space4,
                ),
                child: AppTabs<PartySegment>(
                  key: const Key('parties_segment_control'),
                  value: segment,
                  scrollable: MediaQuery.textScalerOf(ctx).scale(13) > 18,
                  onChanged: (next) {
                    ctx.go(
                      next == PartySegment.lenders
                          ? AppRoute.borrowersLendersSegment.path
                          : AppRoute.borrowers.path,
                    );
                  },
                  tabs: const [
                    AppTab(
                      value: PartySegment.borrowers,
                      padding: EdgeInsets.symmetric(
                        horizontal: AppTokens.space8,
                        vertical: 8,
                      ),
                      leading: Icon(AppIcons.borrowers, size: 16),
                      child: Text(
                        AppText.tabBorrowers,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    AppTab(
                      value: PartySegment.lenders,
                      padding: EdgeInsets.symmetric(
                        horizontal: AppTokens.space8,
                        vertical: 8,
                      ),
                      leading: Icon(AppIcons.lenders, size: 16),
                      child: Text(
                        AppText.tabLenders,
                        overflow: TextOverflow.ellipsis,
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

/// GPU-smooth directional transition container for top-level shell branches
/// that preserves each branch's navigator state and scroll offsets while
/// keeping inactive tabs strictly `Offstage` (Skia & widget-test safe).
class _AnimatedBranchContainer extends StatefulWidget {
  const _AnimatedBranchContainer({
    required this.currentIndex,
    required this.children,
  });

  final int currentIndex;
  final List<Widget> children;

  @override
  State<_AnimatedBranchContainer> createState() =>
      _AnimatedBranchContainerState();
}

class _AnimatedBranchContainerState extends State<_AnimatedBranchContainer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late Animation<double> _curved;
  int _direction = 1;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: AppTokens.durationFast,
      value: 1.0,
    );
    _curved = CurvedAnimation(
      parent: _controller,
      curve: AppTokens.easeExpressive,
    );
  }

  @override
  void didUpdateWidget(covariant _AnimatedBranchContainer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.currentIndex != oldWidget.currentIndex) {
      _direction = widget.currentIndex > oldWidget.currentIndex ? 1 : -1;
      _controller.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final slideTween = Tween<Offset>(
      begin: Offset(0.04 * _direction, 0.0),
      end: Offset.zero,
    );
    final scaleTween = Tween<double>(begin: 0.988, end: 1.0);

    return IndexedStack(
      index: widget.currentIndex,
      children: [
        for (var i = 0; i < widget.children.length; i++)
          () {
            final isActive = i == widget.currentIndex;
            return SlideTransition(
              position: isActive
                  ? slideTween.animate(_curved)
                  : const AlwaysStoppedAnimation<Offset>(Offset.zero),
              child: ScaleTransition(
                scale: isActive
                    ? scaleTween.animate(_curved)
                    : const AlwaysStoppedAnimation<double>(1.0),
                child: Offstage(
                  offstage: !isActive,
                  child: TickerMode(
                    enabled: isActive,
                    child: widget.children[i],
                  ),
                ),
              ),
            );
          }(),
      ],
    );
  }
}
