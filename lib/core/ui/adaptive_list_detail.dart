import 'package:flutter/material.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import 'app_text.dart';
import 'app_ui.dart';

/// Shared two-pane adaptive list + detail container (R64-5, D47, §Step 5).
///
/// - In Expanded / Large (`>= 840 dp`): shows [listBuilder] in a fixed 380 dp
///   left pane and [detailBuilder] (or [emptyDetailMessage] when [selectedId]
///   is null) in the expanded right pane.
/// - In Compact / Medium (`< 840 dp`): renders [listBuilder] full width, and
///   invokes [onShrinkWithSelection] when transitioning down from two-pane while
///   a [selectedId] is active so the router pushes the full-screen detail over the list.
class AdaptiveListDetail extends StatefulWidget {
  final String? selectedId;
  final WidgetBuilder listBuilder;
  final Widget Function(BuildContext context, String id) detailBuilder;
  final ValueChanged<String>? onShrinkWithSelection;
  final String emptyDetailMessage;

  const AdaptiveListDetail({
    super.key,
    required this.selectedId,
    required this.listBuilder,
    required this.detailBuilder,
    this.onShrinkWithSelection,
    this.emptyDetailMessage = AppText.selectARecord,
  });

  @override
  State<AdaptiveListDetail> createState() => _AdaptiveListDetailState();
}

class _AdaptiveListDetailState extends State<AdaptiveListDetail> {
  String? _lastShrinkHandledKey;

  void _checkShrinkTransition(bool isTwoPane) {
    final selectedId = widget.selectedId;
    if (!isTwoPane && selectedId != null && widget.onShrinkWithSelection != null) {
      final transitionKey = selectedId;
      if (_lastShrinkHandledKey == transitionKey) return;
      _lastShrinkHandledKey = transitionKey;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        widget.onShrinkWithSelection?.call(selectedId);
      });
    } else if (isTwoPane) {
      _lastShrinkHandledKey = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final windowClass = windowClassOf(context);
    final isTwoPane = windowClass.isTwoPane;
    _checkShrinkTransition(isTwoPane);

    if (!isTwoPane) {
      return widget.listBuilder(context);
    }

    final theme = ShadTheme.of(context);
    final selectedId = widget.selectedId;
    return Row(
      children: [
        SizedBox(
          width: LayoutBreakpoints.listPaneWidth,
          child: widget.listBuilder(context),
        ),
        VerticalDivider(thickness: 1, width: 1, color: theme.colorScheme.border),
        Expanded(
          child: selectedId == null
              ? Center(
                  child: Text(
                    widget.emptyDetailMessage,
                    style: theme.textTheme.p.copyWith(
                      color: theme.colorScheme.mutedForeground,
                    ),
                  ),
                )
              : widget.detailBuilder(context, selectedId),
        ),
      ],
    );
  }
}
