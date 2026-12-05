part of 'app_ui.dart';

// ============================================================================
// CENTRALIZED GLASSMORPHISM DESIGN PRIMITIVES
// Edit this single file to adjust glass surface fills, gradients, borders,
// highlights, and elevation shadows across the entire application.
// ============================================================================

/// Single central style configuration for all glassmorphic surfaces.
abstract final class AppGlassStyle {
  // Light mode Crisp Pure White + Soft Neutral Glass palette (sourced from AppTokens)
  static const Color lightBaseTop = AppTokens.surfaceWhite;
  static const Color lightBaseBottom = AppTokens.surfaceLight;
  static const Color lightTonalBottom = AppTokens.surfaceTonal;
  static const Color lightBorder = AppTokens.borderSubtle;

  // Dark mode Soft Slate + Champagne Gold glass palette
  static const Color darkBaseTop = AppTokens.cardDarkElevated;
  static const Color darkBaseBottom = AppTokens.cardDark;
  static const Color darkBorder = Color(0x24FFFFFF);

  static LinearGradient cardGradient({
    required bool isDark,
    Color? tintColor,
    bool tonal = false,
  }) {
    if (tintColor != null) {
      final base = isDark ? AppTokens.cardDark : Colors.white;
      return LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color.alphaBlend(
            tintColor.withValues(alpha: isDark ? 0.28 : 0.16),
            base,
          ),
          Color.alphaBlend(
            tintColor.withValues(alpha: isDark ? 0.16 : 0.30),
            isDark ? AppTokens.cardDark : lightBaseBottom,
          ),
        ],
      );
    }

    return LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: isDark
          ? const [darkBaseTop, darkBaseBottom]
          : [
              lightBaseTop,
              tonal ? lightTonalBottom : lightBaseBottom,
            ],
    );
  }

  static Color borderFor({
    required bool isDark,
    Color? overrideColor,
  }) {
    return overrideColor ?? (isDark ? darkBorder : lightBorder);
  }

  static List<BoxShadow> shadowsFor({
    required bool isDark,
    bool subtle = false,
  }) {
    if (subtle) {
      return isDark
          ? const [
              BoxShadow(
                color: Color(0x1F000000),
                blurRadius: 8,
                offset: Offset(0, 2),
              ),
            ]
          : const [
              BoxShadow(
                color: Color(0x06111827),
                blurRadius: 8,
                offset: Offset(0, 2),
              ),
            ];
    }
    return isDark ? AppTokens.cardShadowsDark : AppTokens.cardShadows;
  }
}

/// Centralized page canvas backdrop behind glass cards and navigation docks.
class AppCanvasBackdrop extends StatelessWidget {
  final Widget child;
  final bool showTopGlow;

  const AppCanvasBackdrop({
    super.key,
    required this.child,
    this.showTopGlow = true,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ColoredBox(
      color: colors.surface,
      child: child,
    );
  }
}

/// Crisp layered glass-style card container (specular sheen, hairline border,
/// and ambient shadow) safe across all Skia & desktop/mobile GPUs.
class AppGlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final BorderRadius? borderRadius;
  final Color? tintColor;
  final Color? borderColor;
  final VoidCallback? onTap;
  final bool tonal;
  final double blurSigma;

  const AppGlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppTokens.space16),
    this.borderRadius,
    this.tintColor,
    this.borderColor,
    this.onTap,
    this.tonal = false,
    this.blurSigma = 16.0,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final radius = borderRadius ?? BorderRadius.circular(AppTokens.radius16);

    Widget content = child;
    if (padding != null) {
      content = Padding(padding: padding!, child: content);
    }
    if (onTap != null) {
      content = Material(
        color: Colors.transparent,
        borderRadius: radius,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: content,
        ),
      );
    }

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: radius,
        gradient: AppGlassStyle.cardGradient(
          isDark: isDark,
          tintColor: tintColor,
          tonal: tonal,
        ),
        border: Border.all(
          color: AppGlassStyle.borderFor(
            isDark: isDark,
            overrideColor: borderColor,
          ),
          width: 1,
        ),
        boxShadow: AppGlassStyle.shadowsFor(
          isDark: isDark,
          subtle: tonal,
        ),
      ),
      child: content,
    );
  }
}

/// Elevated glass-sheen bar for navigation docks, sticky headers & action bars.
class AppGlassBar extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final Border? border;
  final BorderRadius? borderRadius;
  final List<BoxShadow>? boxShadow;
  final double blurSigma;

  const AppGlassBar({
    super.key,
    required this.child,
    this.padding,
    this.border,
    this.borderRadius,
    this.boxShadow,
    this.blurSigma = 18.0,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final radius = borderRadius ?? BorderRadius.zero;

    Widget content = child;
    if (padding != null) {
      content = Padding(padding: padding!, child: content);
    }

    return Container(
      clipBehavior: radius == BorderRadius.zero ? Clip.none : Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: radius,
        gradient: AppGlassStyle.cardGradient(isDark: isDark),
        border: border,
        boxShadow: boxShadow,
      ),
      child: content,
    );
  }
}

/// Titled glass section container used across forms and detail views.
class AppGlassSection extends StatelessWidget {
  final String title;
  final String? subtitle;
  final IconData? icon;
  final Color? iconBackgroundColor;
  final Color? iconForegroundColor;
  final Widget? trailing;
  final Widget child;
  final Color? tintColor;
  final Color? borderColor;
  final EdgeInsetsGeometry padding;

  const AppGlassSection({
    super.key,
    required this.title,
    this.subtitle,
    this.icon,
    this.iconBackgroundColor,
    this.iconForegroundColor,
    this.trailing,
    required this.child,
    this.tintColor,
    this.borderColor,
    this.padding = const EdgeInsets.all(AppTokens.space16),
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return AppGlassCard(
      padding: padding,
      tintColor: tintColor,
      borderColor: borderColor,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              if (icon != null) ...[
                AppIconBadge(
                  icon: icon!,
                  size: 34,
                  backgroundColor: iconBackgroundColor,
                  foregroundColor: iconForegroundColor,
                ),
                const Gap(AppTokens.space12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle!,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ),
              if (trailing != null) ...[
                const Gap(AppTokens.space8),
                trailing!,
              ],
            ],
          ),
          const Gap(AppTokens.space12),
          child,
        ],
      ),
    );
  }
}
