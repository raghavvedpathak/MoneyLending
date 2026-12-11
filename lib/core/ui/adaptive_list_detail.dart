import 'package:flutter/services.dart';
import 'package:flutter/material.dart';

import 'app_ui.dart';

/// Shared two-pane adaptive list + detail container (D47, Step 5).
///
/// - Expanded / Large (`>= 840 dp`): fixed 380 dp left pane + detail right pane
///   (or [emptyDetailMessage]). Pressing `Esc` clears selection when [onClearSelection] is wired.
/// - Compact / Medium (`< 840 dp`): full-width list; invokes [onShrinkWithSelection]
///   when shrinking below 840 dp while a selection is active.
class AdaptiveListDetail extends StatefulWidget {
  const AdaptiveListDetail({
    super.key,
    required this.selectedId,
    required this.listBuilder,
    required this.detailBuilder,
    this.onShrinkWithSelection,
    this.onClearSelection,
    this.emptyDetailMessage = AppText.selectARecord,
  });

  final String? selectedId;
  final WidgetBuilder listBuilder;
  final Widget Function(BuildContext context, String id) detailBuilder;
  final ValueChanged<String>? onShrinkWithSelection;
  final VoidCallback? onClearSelection;
  final String emptyDetailMessage;

  @override
  State<AdaptiveListDetail> createState() => _AdaptiveListDetailState();
}

class _AdaptiveListDetailState extends State<AdaptiveListDetail> {
  String? _lastShrinkHandledKey;

  void _checkShrinkTransition(bool isTwoPane) {
    final selectedId = widget.selectedId;
    if (!isTwoPane &&
        selectedId != null &&
        widget.onShrinkWithSelection != null) {
      if (_lastShrinkHandledKey == selectedId) return;
      _lastShrinkHandledKey = selectedId;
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

    final theme = Theme.of(context);
    final selectedId = widget.selectedId;

    final twoPane = Row(
      children: [
        SizedBox(
          width: LayoutBreakpoints.listPaneWidth,
          child: widget.listBuilder(context),
        ),
        VerticalDivider(
          thickness: 1,
          width: 1,
          color: theme.colorScheme.outlineVariant,
        ),
        Expanded(
          child: selectedId == null
              ? Center(
                  child: Text(
                    widget.emptyDetailMessage,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                )
              : widget.detailBuilder(context, selectedId),
        ),
      ],
    );

    return CallbackShortcuts(
      bindings: selectedId != null && widget.onClearSelection != null
          ? {
              const SingleActivator(LogicalKeyboardKey.escape):
                  widget.onClearSelection!,
            }
          : const <ShortcutActivator, VoidCallback>{},
      child: Focus(
        autofocus: true,
        child: twoPane,
      ),
    );
  }
}
