import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';
import '../ui/app_ui.dart';
import 'app_route.dart';

/// Identifies how a detail route was opened so window resizing knows whether
/// to convert between root full-screen push and two-pane shell selection (§Step 5).
enum DetailOrigin {
  listPane,
  external,
}

/// Extra route metadata passed when pushing a detail from a list pane.
class DetailNavigationExtra {
  final DetailOrigin origin;
  final String selectionRoutePath;
  final String listBaseRoutePath;

  const DetailNavigationExtra({
    required this.origin,
    required this.selectionRoutePath,
    required this.listBaseRoutePath,
  });
}

/// Navigation helper for list panes (Ledger, Borrowers & Lenders) (§1.7, R612-1, R613-2).
///
/// Behavior:
/// - Expanded and Large (>= 840 dp): Goes to the matching selection route inside the shell,
///   keeping the list visible on the left.
/// - Compact and Medium (< 840 dp): Pushes the detail route onto the root navigator with
///   [DetailOrigin.listPane] so growing past 840 dp promotes it into the right pane.
void openDetail(BuildContext context, AppRoute route) {
  final windowClass = windowClassOf(context);
  final selectionPath = _selectionPathFor(route);
  final listBasePath = _listBasePathFor(route);

  if (windowClass.isTwoPane && selectionPath != null) {
    context.go(selectionPath);
    return;
  }

  context.push(
    route.path,
    extra: (selectionPath != null && listBasePath != null)
        ? DetailNavigationExtra(
            origin: DetailOrigin.listPane,
            selectionRoutePath: selectionPath,
            listBaseRoutePath: listBasePath,
          )
        : null,
  );
}

/// Opens a screen or detail full screen via push (used by Dashboard, Reports, notifications).
///
/// Always pushes full screen at every width and is never converted into a two-pane selection.
void openPush(BuildContext context, AppRoute route) {
  context.push(route.path);
}

String? _selectionPathFor(AppRoute route) {
  if (route is BorrowerDetailRoute) {
    return AppRoute.borrowerSelection(route.id).path;
  } else if (route is LenderDetailRoute) {
    return AppRoute.lenderSelection(route.id).path;
  } else if (route is RecordDetailRoute) {
    return AppRoute.ledgerSelection(route.id).path;
  }
  return null;
}

String? _listBasePathFor(AppRoute route) {
  if (route is BorrowerDetailRoute) {
    return AppRoute.borrowers.path;
  } else if (route is LenderDetailRoute) {
    return AppRoute.borrowersLendersSegment.path;
  } else if (route is RecordDetailRoute) {
    return AppRoute.ledger.path;
  }
  return null;
}
