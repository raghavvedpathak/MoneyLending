import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'app_ui.dart';

/// Computes column count for responsive summary card grids (R64-3, §Step 5):
/// `columns = floor(availableWidth / minCardWidth)`, clamped to `[1, 3]`.
int cardGridColumnCount(
  double availableWidth, {
  double minCardWidth = LayoutBreakpoints.cardWidth,
}) {
  if (availableWidth <= 0 || minCardWidth <= 0) return 1;
  final raw = (availableWidth / minCardWidth).floor();
  return raw.clamp(1, 3);
}

/// Responsive wrap/row grid for Dashboard and Reports summary cards (R64-3).
///
/// Automatically adjusts between 1, 2, or 3 columns with zero horizontal overflow.
class ResponsiveCardGrid extends StatelessWidget {
  final List<Widget> children;
  final double minCardWidth;
  final double spacing;

  const ResponsiveCardGrid({
    super.key,
    required this.children,
    this.minCardWidth = LayoutBreakpoints.cardWidth,
    this.spacing = AppTokens.space12,
  });

  @override
  Widget build(BuildContext context) {
    if (children.isEmpty) return const SizedBox.shrink();

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = cardGridColumnCount(
          constraints.maxWidth,
          minCardWidth: minCardWidth,
        );

        final rows = <Widget>[];
        for (int i = 0; i < children.length; i += columns) {
          final slice = children.sublist(
            i,
            math.min(i + columns, children.length),
          );
          if (columns == 1) {
            rows.add(slice.first);
          } else {
            rows.add(
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (int col = 0; col < columns; col++) ...[
                      if (col > 0) SizedBox(width: spacing),
                      Expanded(
                        child: col < slice.length
                            ? slice[col]
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ],
                ),
              ),
            );
          }
          if (i + columns < children.length) {
            rows.add(SizedBox(height: spacing));
          }
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: rows,
        );
      },
    );
  }
}
