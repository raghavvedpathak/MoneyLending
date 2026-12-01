import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import 'app_text.dart';

export 'adaptive_card_grid.dart';
export 'adaptive_list_detail.dart';
export 'app_lock_gate.dart';
export 'app_text.dart';
export 'backup_reminder_banner.dart';
export 'date_input_field.dart';
export 'item_category_picker.dart';
export 'lazy_photo_thumbnail.dart';
export 'money_input_field.dart';
export 'new_record_launcher.dart';
export 'party/borrower_picker.dart';
export 'party/lender_picker.dart';
export 'party/party_picker_base.dart';
export 'pdf_export_helper.dart';
export 'ui_state.dart';

// ============================================================================
// LAYOUT SPACER (Drop-in Gap matching Flex direction)
// ============================================================================

/// Fixed-size spacer along the parent [Flex] main axis (or square outside Flex).
class Gap extends LeafRenderObjectWidget {
  final double mainAxisExtent;

  const Gap(this.mainAxisExtent, {super.key});

  @override
  RenderObject createRenderObject(BuildContext context) {
    return _RenderGap(mainAxisExtent);
  }

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenderGap).mainAxisExtent = mainAxisExtent;
  }
}

class _RenderGap extends RenderBox {
  _RenderGap(this._mainAxisExtent);

  double _mainAxisExtent;

  set mainAxisExtent(double value) {
    if (_mainAxisExtent == value) return;
    _mainAxisExtent = value;
    markNeedsLayout();
  }

  double _intrinsicExtent(Axis axis) {
    final parentNode = parent;
    if (parentNode is RenderFlex) {
      return parentNode.direction == axis ? _mainAxisExtent : 0.0;
    }
    return _mainAxisExtent;
  }

  @override
  double computeMinIntrinsicWidth(double height) =>
      _intrinsicExtent(Axis.horizontal);

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _intrinsicExtent(Axis.horizontal);

  @override
  double computeMinIntrinsicHeight(double width) =>
      _intrinsicExtent(Axis.vertical);

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _intrinsicExtent(Axis.vertical);

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    return constraints.constrain(
      Size(
        _intrinsicExtent(Axis.horizontal),
        _intrinsicExtent(Axis.vertical),
      ),
    );
  }

  @override
  void performLayout() {
    size = computeDryLayout(constraints);
  }
}

// ============================================================================
// DESIGN TOKENS & TYPOGRAPHY
// ============================================================================

abstract final class AppTokens {
  // Spacing
  static const double space4 = 4.0;
  static const double space6 = 6.0;
  static const double space8 = 8.0;
  static const double space12 = 12.0;
  static const double space16 = 16.0;
  static const double space24 = 24.0;
  static const double space32 = 32.0;

  // Radii
  static const double radius8 = 10.0;
  static const double radius12 = 16.0;
  static const double radius16 = 20.0;
  static const double radius24 = 28.0;

  // Elevations
  static const double elevation0 = 0.0;
  static const double elevation1 = 2.0;
  static const double elevation2 = 6.0;

  // Soft Ambient Card Shadows
  static const List<BoxShadow> cardShadows = [
    BoxShadow(
      color: Color(0x0A0F172A),
      blurRadius: 14,
      offset: Offset(0, 4),
    ),
  ];
  static const List<BoxShadow> cardShadowsDark = [
    BoxShadow(
      color: Color(0x33000000),
      blurRadius: 16,
      offset: Offset(0, 6),
    ),
  ];

  // Touch Target & Icons
  static const double minTouchTarget = 48.0;
  static const double iconSizeSmall = 18.0;
  static const double iconSizeMedium = 24.0;
  static const double iconSizeLarge = 32.0;

  // Motion Durations
  static const Duration durationShort = Duration(milliseconds: 150);
  static const Duration durationMedium = Duration(milliseconds: 250);
  static const Duration durationLong = Duration(milliseconds: 350);

  // Fonts
  static const String fontSans = 'Noto Sans';
  static const String fontDevanagari = 'Noto Sans Devanagari';
  static const List<String> fontFallbacks = [fontDevanagari];
  static const List<FontFeature> tabularFigures = [
    FontFeature.tabularFigures(),
  ];

  // Primary Financial Palette (Modern Fintech Royal Indigo + Emerald + Warm Gold)
  static const Color primaryNavy = Color(0xFF3730A3);
  static const Color primaryNavyLight = Color(0xFF4F46E5);
  static const Color primaryTint = Color(0xFFEEF2FF);
  static const Color accentGold = Color(0xFFD97706);
  static const Color accentGoldLight = Color(0xFFFEF3C7);
  static const Color surfaceLight = Color(0xFFF3F6FC);
  static const Color surfaceWhite = Color(0xFFFFFFFF);
  static const Color surfaceSubtle = Color(0xFFF4F6FB);
  static const Color borderSubtle = Color(0xFFE6EAF2);
  static const Color borderStrong = Color(0xFFCBD5E1);
  static const Color textPrimary = Color(0xFF0F172A);
  static const Color textMuted = Color(0xFF64748B);

  // Dark Surface Palette
  static const Color surfaceDark = Color(0xFF0B0F1A);
  static const Color cardDark = Color(0xFF141B2D);
  static const Color borderDark = Color(0xFF232E47);
  static const Color textMutedDark = Color(0xFF94A3B8);

  // Semantic Colors
  static const Color semanticGreen = Color(0xFF059669);
  static const Color semanticGreenContainer = Color(0xFFD1FAE5);
  static const Color semanticRed = Color(0xFFDC2626);
  static const Color semanticRedContainer = Color(0xFFFEE2E2);
  static const Color semanticYellow = Color(0xFFD97706);
  static const Color semanticYellowContainer = Color(0xFFFEF3C7);

  // Media Viewer Lightbox Colors
  static const Color mediaBackdrop = Colors.black;
  static const Color mediaForeground = Colors.white;
  static const Color mediaForegroundMuted = Color(0xB3FFFFFF);
  static const Color mediaForegroundSubtle = Color(0x8AFFFFFF);
}

// ============================================================================
// LAYOUT & BREAKPOINTS
// ============================================================================

enum WindowClass {
  compact,
  medium,
  expanded,
  large;

  bool get isCompact => this == WindowClass.compact;
  bool get isMedium => this == WindowClass.medium;
  bool get isExpanded => this == WindowClass.expanded;
  bool get isLarge => this == WindowClass.large;
  bool get isTwoPane => this == WindowClass.expanded || this == WindowClass.large;
  bool get isExtendedRail => this == WindowClass.large;
}

abstract final class LayoutBreakpoints {
  static const double compactLimit = 600.0;
  static const double mediumLimit = 840.0;
  static const double expandedLimit = 1200.0;

  static const double cardWidth = 320.0;
  static const double listPaneWidth = 380.0;
  static const double maxDialogWidth = 640.0;
  static const double maxContentWidth = 1200.0;
  static const double minWindowWidth = 800.0;
  static const double minWindowHeight = 480.0;
}

WindowClass windowClassForWidth(double width) {
  if (width < LayoutBreakpoints.compactLimit) {
    return WindowClass.compact;
  } else if (width < LayoutBreakpoints.mediumLimit) {
    return WindowClass.medium;
  } else if (width < LayoutBreakpoints.expandedLimit) {
    return WindowClass.expanded;
  } else {
    return WindowClass.large;
  }
}

WindowClass windowClassOf(BuildContext context) {
  return windowClassForWidth(MediaQuery.sizeOf(context).width);
}

// ============================================================================
// ICONS (AppIcons: The only place icons are chosen)
// ============================================================================

abstract final class AppIcons {
  static const IconData dashboard = LucideIcons.layoutDashboard;
  static const IconData ledger = LucideIcons.bookOpen;
  static const IconData borrowers = LucideIcons.users;
  static const IconData lenders = LucideIcons.landmark;
  static const IconData reports = LucideIcons.chartColumn;
  static const IconData settings = LucideIcons.settings;

  static const IconData add = LucideIcons.plus;
  static const IconData edit = LucideIcons.pencil;
  static const IconData delete = LucideIcons.trash2;
  static const IconData close = LucideIcons.x;
  static const IconData check = LucideIcons.check;
  static const IconData search = LucideIcons.search;
  static const IconData calendar = LucideIcons.calendar;
  static const IconData pdf = LucideIcons.fileText;
  static const IconData share = LucideIcons.share2;
  static const IconData download = LucideIcons.download;
  static const IconData warning = LucideIcons.triangleAlert;
  static const IconData lock = LucideIcons.lock;
  static const IconData camera = LucideIcons.camera;
  static const IconData photo = LucideIcons.image;
  static const IconData person = LucideIcons.user;
  static const IconData arrowForward = LucideIcons.chevronRight;
  static const IconData arrowBack = LucideIcons.arrowLeft;
  static const IconData category = LucideIcons.tags;
  static const IconData trendingUp = LucideIcons.trendingUp;
  static const IconData trendingDown = LucideIcons.trendingDown;
  static const IconData errorOutline = LucideIcons.circleAlert;
  static const IconData history = LucideIcons.history;
  static const IconData openInNew = LucideIcons.externalLink;
  static const IconData link = LucideIcons.link;
  static const IconData folder = LucideIcons.folder;
  static const IconData backup = LucideIcons.cloudUpload;
  static const IconData restore = LucideIcons.rotateCcw;
  static const IconData fileUpload = LucideIcons.fileUp;
  static const IconData notifications = LucideIcons.bell;
  static const IconData fingerprint = LucideIcons.fingerprintPattern;
  static const IconData visibility = LucideIcons.eye;
  static const IconData visibilityOff = LucideIcons.eyeOff;
  static const IconData security = LucideIcons.shield;
  static const IconData moreVert = LucideIcons.ellipsisVertical;
  static const IconData chevronDown = LucideIcons.chevronDown;
}

// ============================================================================
// THEME (Central shadcn_ui ThemeData + synced Material ThemeData definitions)
// ============================================================================

abstract final class AppTheme {
  static const ShadSlateColorScheme _lightColorScheme =
      ShadSlateColorScheme.light(
    background: AppTokens.surfaceSubtle,
    foreground: AppTokens.textPrimary,
    card: AppTokens.surfaceWhite,
    cardForeground: AppTokens.textPrimary,
    popover: AppTokens.surfaceWhite,
    popoverForeground: AppTokens.textPrimary,
    primary: AppTokens.primaryNavy,
    primaryForeground: AppTokens.surfaceWhite,
    secondary: Color(0xFFEDF2F9),
    secondaryForeground: AppTokens.textPrimary,
    muted: Color(0xFFF1F5F9),
    mutedForeground: AppTokens.textMuted,
    accent: AppTokens.primaryTint,
    accentForeground: AppTokens.primaryNavy,
    destructive: AppTokens.semanticRed,
    destructiveForeground: AppTokens.surfaceWhite,
    border: AppTokens.borderSubtle,
    input: AppTokens.borderStrong,
    ring: AppTokens.primaryNavyLight,
  );

  static const ShadSlateColorScheme _darkColorScheme =
      ShadSlateColorScheme.dark(
    background: AppTokens.surfaceDark,
    foreground: Color(0xFFF8FAFC),
    card: AppTokens.cardDark,
    cardForeground: Color(0xFFF8FAFC),
    popover: AppTokens.cardDark,
    popoverForeground: Color(0xFFF8FAFC),
    primary: Color(0xFF6366F1),
    primaryForeground: Color(0xFFFFFFFF),
    secondary: Color(0xFF1E2942),
    secondaryForeground: Color(0xFFF8FAFC),
    muted: Color(0xFF1B2438),
    mutedForeground: AppTokens.textMutedDark,
    accent: Color(0xFF1E294A),
    accentForeground: Color(0xFFC7D2FE),
    destructive: Color(0xFFEF4444),
    destructiveForeground: Color(0xFFFFFFFF),
    border: AppTokens.borderDark,
    input: AppTokens.borderDark,
    ring: Color(0xFF818CF8),
  );

  static ShadTextTheme _textTheme(ShadColorScheme colors) {
    return ShadTextTheme(
      family: AppTokens.fontSans,
      h1Large: TextStyle(
        fontFamily: AppTokens.fontSans,
        fontFamilyFallback: AppTokens.fontFallbacks,
        fontFeatures: AppTokens.tabularFigures,
        fontSize: 32,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.6,
        color: colors.foreground,
      ),
      h3: TextStyle(
        fontFamily: AppTokens.fontSans,
        fontFamilyFallback: AppTokens.fontFallbacks,
        fontFeatures: AppTokens.tabularFigures,
        fontSize: 20,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.2,
        color: colors.foreground,
      ),
      h4: TextStyle(
        fontFamily: AppTokens.fontSans,
        fontFamilyFallback: AppTokens.fontFallbacks,
        fontFeatures: AppTokens.tabularFigures,
        fontSize: 17,
        fontWeight: FontWeight.w600,
        color: colors.foreground,
      ),
      large: TextStyle(
        fontFamily: AppTokens.fontSans,
        fontFamilyFallback: AppTokens.fontFallbacks,
        fontFeatures: AppTokens.tabularFigures,
        fontSize: 16,
        fontWeight: FontWeight.w600,
        color: colors.foreground,
      ),
      p: TextStyle(
        fontFamily: AppTokens.fontSans,
        fontFamilyFallback: AppTokens.fontFallbacks,
        fontFeatures: AppTokens.tabularFigures,
        fontSize: 14,
        fontWeight: FontWeight.w400,
        height: 1.45,
        color: colors.foreground,
      ),
      small: TextStyle(
        fontFamily: AppTokens.fontSans,
        fontFamilyFallback: AppTokens.fontFallbacks,
        fontFeatures: AppTokens.tabularFigures,
        fontSize: 13,
        fontWeight: FontWeight.w500,
        color: colors.foreground,
      ),
      muted: TextStyle(
        fontFamily: AppTokens.fontSans,
        fontFamilyFallback: AppTokens.fontFallbacks,
        fontFeatures: AppTokens.tabularFigures,
        fontSize: 12,
        fontWeight: FontWeight.w400,
        color: colors.mutedForeground,
      ),
    );
  }

  static const ShadButtonSizesTheme _buttonSizesTheme = ShadButtonSizesTheme(
    regular: ShadButtonSizeTheme(
      height: 0,
      padding: EdgeInsets.symmetric(horizontal: 16, vertical: 11),
    ),
    sm: ShadButtonSizeTheme(
      height: 0,
      padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    ),
    lg: ShadButtonSizeTheme(
      height: 0,
      padding: EdgeInsets.symmetric(horizontal: 22, vertical: 13),
    ),
    icon: ShadButtonSizeTheme(
      height: 40,
      width: 40,
      padding: EdgeInsets.zero,
    ),
  );

  static ShadThemeData _buildShadTheme(
    Brightness brightness,
    ShadColorScheme colorScheme,
  ) {
    final isDark = brightness == Brightness.dark;
    final cardRadius = BorderRadius.circular(AppTokens.radius12);
    final controlRadius = BorderRadius.circular(12);
    final inputFill = isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);

    return ShadThemeData(
      brightness: brightness,
      colorScheme: colorScheme,
      radius: controlRadius,
      textTheme: _textTheme(colorScheme),
      buttonSizesTheme: _buttonSizesTheme,
      cardTheme: ShadCardTheme(
        backgroundColor: colorScheme.card,
        radius: cardRadius,
        padding: const EdgeInsets.all(AppTokens.space16),
        border: ShadBorder.all(
          color: colorScheme.border,
          width: 1,
        ),
        shadows: isDark ? AppTokens.cardShadowsDark : AppTokens.cardShadows,
      ),
      inputTheme: ShadInputTheme(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        decoration: ShadDecoration(
          color: inputFill,
          border: ShadBorder.all(
            color: colorScheme.border,
            width: 1,
            radius: BorderRadius.circular(AppTokens.radius8),
          ),
          focusedBorder: ShadBorder.all(
            color: colorScheme.ring,
            width: 1.8,
            radius: BorderRadius.circular(AppTokens.radius8),
          ),
        ),
      ),
      primaryDialogTheme: ShadDialogTheme(
        radius: BorderRadius.circular(AppTokens.radius16),
        backgroundColor: colorScheme.card,
        padding: const EdgeInsets.all(AppTokens.space24),
        constraints: const BoxConstraints(
          maxWidth: LayoutBreakpoints.maxDialogWidth,
        ),
      ),
      alertDialogTheme: ShadDialogTheme(
        radius: BorderRadius.circular(AppTokens.radius16),
        backgroundColor: colorScheme.card,
        padding: const EdgeInsets.all(AppTokens.space24),
        constraints: const BoxConstraints(maxWidth: 460),
      ),
      sheetTheme: ShadSheetTheme(
        backgroundColor: colorScheme.card,
        radius: const BorderRadius.vertical(
          top: Radius.circular(AppTokens.radius24),
        ),
      ),
    );
  }

  static ShadThemeData get lightTheme =>
      _buildShadTheme(Brightness.light, _lightColorScheme);

  static ShadThemeData get darkTheme =>
      _buildShadTheme(Brightness.dark, _darkColorScheme);

  static ThemeData buildMaterialTheme(BuildContext context, ThemeData base) {
    final shad = ShadTheme.of(context);
    final colors = shad.colorScheme;
    final baseText = base.textTheme.apply(
      fontFamily: AppTokens.fontSans,
      fontFamilyFallback: AppTokens.fontFallbacks,
      bodyColor: colors.foreground,
      displayColor: colors.foreground,
    );
    return base.copyWith(
      scaffoldBackgroundColor: colors.background,
      canvasColor: colors.card,
      cardColor: colors.card,
      dividerColor: colors.border,
      colorScheme: base.colorScheme.copyWith(
        brightness: shad.brightness,
        primary: colors.primary,
        onPrimary: colors.primaryForeground,
        secondary: colors.accent,
        onSecondary: colors.accentForeground,
        surface: colors.card,
        onSurface: colors.foreground,
        error: colors.destructive,
        onError: colors.destructiveForeground,
        outline: colors.border,
      ),
      textTheme: baseText,
      appBarTheme: AppBarTheme(
        backgroundColor: colors.card,
        foregroundColor: colors.foreground,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        titleTextStyle: shad.textTheme.h3.copyWith(
          fontSize: 19,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
          color: colors.foreground,
        ),
      ),
      dividerTheme: DividerThemeData(
        color: colors.border,
        thickness: 1,
        space: 1,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: colors.card,
        surfaceTintColor: Colors.transparent,
        indicatorColor: colors.accent,
        indicatorShape: const StadiumBorder(),
        elevation: 0,
        height: 70,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 22,
            color: selected ? colors.primary : colors.mutedForeground,
          );
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return shad.textTheme.muted.copyWith(
            fontSize: 11,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? colors.primary : colors.mutedForeground,
          );
        }),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: colors.card,
        indicatorColor: colors.accent,
        selectedIconTheme: IconThemeData(color: colors.primary, size: 20),
        unselectedIconTheme:
            IconThemeData(color: colors.mutedForeground, size: 20),
        selectedLabelTextStyle: shad.textTheme.muted.copyWith(
          fontWeight: FontWeight.w600,
          color: colors.primary,
        ),
        unselectedLabelTextStyle: shad.textTheme.muted.copyWith(
          color: colors.mutedForeground,
        ),
      ),
    );
  }
}

// ============================================================================
// SHARED UI BUILDING BLOCKS
// ============================================================================

/// Direct surface card without nested [Flexible] wrappers so [IntrinsicHeight]
/// grid rows measure wrapped text heights accurately without vertical overflow.
class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final Color? backgroundColor;
  final Color? borderColor;
  final BorderRadius? borderRadius;
  final Clip clipBehavior;

  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppTokens.space16),
    this.backgroundColor,
    this.borderColor,
    this.borderRadius,
    this.clipBehavior = Clip.antiAlias,
  });

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final radius = borderRadius ?? BorderRadius.circular(AppTokens.radius12);
    return Container(
      clipBehavior: clipBehavior,
      padding: padding,
      decoration: BoxDecoration(
        color: backgroundColor ?? theme.colorScheme.card,
        borderRadius: radius,
        border: Border.all(
          color: borderColor ?? theme.colorScheme.border,
          width: 1,
        ),
        boxShadow: isDark ? AppTokens.cardShadowsDark : AppTokens.cardShadows,
      ),
      child: child,
    );
  }
}

/// Tonal square icon container giving cards and headers crisp visual hierarchy.
class AppIconBadge extends StatelessWidget {
  final IconData icon;
  final Color? backgroundColor;
  final Color? foregroundColor;
  final double size;

  const AppIconBadge({
    super.key,
    required this.icon,
    this.backgroundColor,
    this.foregroundColor,
    this.size = 36,
  });

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    final bg = backgroundColor ?? theme.colorScheme.accent;
    final fg = foregroundColor ?? theme.colorScheme.primary;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppTokens.radius12),
      ),
      child: Icon(icon, size: size * 0.52, color: fg),
    );
  }
}

/// Crisp section heading separating logical areas across Settings, Dashboard, and Details.
class AppSectionHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? trailing;

  const AppSectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppTokens.space8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: theme.textTheme.small.copyWith(
                    color: theme.colorScheme.mutedForeground,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.3,
                  ),
                ),
                if (subtitle != null) ...[
                  const Gap(2),
                  Text(
                    subtitle!,
                    style: theme.textTheme.muted,
                  ),
                ],
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// Modern shadcn-style labeled form field container with optional helper & validation error.
class AppFormField extends StatelessWidget {
  final String? label;
  final String? helperText;
  final String? errorText;
  final Widget child;

  const AppFormField({
    super.key,
    this.label,
    this.helperText,
    this.errorText,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    final hasError = errorText != null && errorText!.trim().isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (label != null && label!.trim().isNotEmpty) ...[
          Text(
            label!,
            style: theme.textTheme.small.copyWith(
              fontWeight: FontWeight.w500,
              color: hasError
                  ? theme.colorScheme.destructive
                  : theme.colorScheme.foreground,
            ),
          ),
          const Gap(6),
        ],
        child,
        if (hasError) ...[
          const Gap(4),
          Text(
            errorText!,
            style: theme.textTheme.muted.copyWith(
              color: theme.colorScheme.destructive,
              fontWeight: FontWeight.w500,
            ),
          ),
        ] else if (helperText != null && helperText!.trim().isNotEmpty) ...[
          const Gap(4),
          Text(
            helperText!,
            style: theme.textTheme.muted,
          ),
        ],
      ],
    );
  }
}

/// Clean interactive row for lists, menus, and settings with crisp shadcn selection & ripple.
class AppListTile extends StatelessWidget {
  final Widget? leading;
  final Widget title;
  final Widget? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool selected;
  final EdgeInsetsGeometry? padding;

  const AppListTile({
    super.key,
    this.leading,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.selected = false,
    this.padding,
  });

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    final radius = BorderRadius.circular(AppTokens.radius12);
    return Material(
      color: selected ? theme.colorScheme.accent : Colors.transparent,
      borderRadius: radius,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: Padding(
            padding: padding ??
                const EdgeInsets.symmetric(
                  horizontal: AppTokens.space12,
                  vertical: 10,
                ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                if (leading != null) ...[
                  leading!,
                  const Gap(AppTokens.space12),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      DefaultTextStyle.merge(
                        style: theme.textTheme.p.copyWith(
                          fontWeight: FontWeight.w500,
                          color: theme.colorScheme.foreground,
                        ),
                        child: title,
                      ),
                      if (subtitle != null) ...[
                        const Gap(2),
                        DefaultTextStyle.merge(
                          style: theme.textTheme.small.copyWith(
                            fontWeight: FontWeight.w400,
                            color: theme.colorScheme.mutedForeground,
                          ),
                          child: subtitle!,
                        ),
                      ],
                    ],
                  ),
                ),
                if (trailing != null) ...[
                  const Gap(AppTokens.space8),
                  trailing!,
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Accessible back button meeting >= 44-48px touch target guidelines.
class AppBackButton extends StatelessWidget {
  final VoidCallback? onPressed;
  final String? tooltip;

  const AppBackButton({
    super.key,
    this.onPressed,
    this.tooltip,
  });

  @override
  Widget build(BuildContext context) {
    final btn = ShadIconButton.ghost(
      width: AppTokens.minTouchTarget,
      height: AppTokens.minTouchTarget,
      onPressed: onPressed ?? () => Navigator.of(context).maybePop(),
      icon: const Icon(AppIcons.arrowBack, size: AppTokens.iconSizeSmall),
    );
    if (tooltip != null && tooltip!.isNotEmpty) {
      return ShadTooltip(
        builder: (_) => Text(tooltip!),
        child: btn,
      );
    }
    return btn;
  }
}

/// Clean circular avatar pill replacing Material CircleAvatar cleanly.
class AppCircleAvatar extends StatelessWidget {
  final Widget child;
  final Color? backgroundColor;
  final Color? foregroundColor;
  final double radius;

  const AppCircleAvatar({
    super.key,
    required this.child,
    this.backgroundColor,
    this.foregroundColor,
    this.radius = 20,
  });

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    final bg = backgroundColor ?? theme.colorScheme.accent;
    final fg = foregroundColor ?? theme.colorScheme.primary;
    return Container(
      width: radius * 2,
      height: radius * 2,
      decoration: BoxDecoration(
        color: bg,
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: DefaultTextStyle.merge(
        style: theme.textTheme.small.copyWith(
          color: fg,
          fontWeight: FontWeight.w600,
        ),
        child: IconTheme(
          data: IconThemeData(color: fg, size: radius),
          child: child,
        ),
      ),
    );
  }
}

/// Caps content width on wide screens while centering horizontally (1200 dp).
class ContentFrame extends StatelessWidget {
  final Widget child;
  final double maxWidth;

  const ContentFrame({
    super.key,
    required this.child,
    this.maxWidth = LayoutBreakpoints.maxContentWidth,
  });

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    );
  }
}

// ============================================================================
// MODAL HELPERS (Adaptive BottomSheet on Compact, Centered Dialog on Wider)
// ============================================================================

/// Handle for a programmatically closable modal dialog overlay (e.g. progress spinner).
class AppDialogHandle<T> {
  final NavigatorState _navigator;
  final ShadDialogRoute<T?> _route;
  bool _closed = false;

  AppDialogHandle._(this._navigator, this._route);

  bool get isCompleted => _closed || !_route.isActive;

  Future<void> close([T? result]) async {
    if (_closed) return;
    _closed = true;
    if (_route.isActive && _navigator.mounted) {
      _navigator.removeRoute(_route);
    }
  }
}

/// Opens a centered modal dialog and returns its handle for programmatic closing.
AppDialogHandle<T> openAppDialogOverlay<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
  bool useRootNavigator = true,
}) {
  final navigator = Navigator.of(context, rootNavigator: useRootNavigator);
  final route = ShadDialogRoute<T?>(
    barrierDismissible: barrierDismissible,
    barrierColor: const Color.fromRGBO(0, 0, 0, 0.55),
    pageBuilder: (dialogCtx) => Material(
      type: MaterialType.transparency,
      child: builder(dialogCtx),
    ),
  );
  navigator.push<T?>(route);
  return AppDialogHandle<T>._(navigator, route);
}

/// Shows a centered modal dialog via shadcn_ui's [showShadDialog].
Future<T?> showAppDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
  bool useRootNavigator = true,
}) {
  return showShadDialog<T>(
    context: context,
    barrierDismissible: barrierDismissible,
    useRootNavigator: useRootNavigator,
    barrierColor: const Color.fromRGBO(0, 0, 0, 0.55),
    builder: (dialogCtx) => Material(
      type: MaterialType.transparency,
      child: builder(dialogCtx),
    ),
  );
}

/// Closes the currently open adaptive modal/dialog/sheet with an optional result.
Future<void> closeAppModal<T>(BuildContext context, [T? result]) async {
  if (context.mounted) {
    await Navigator.of(context).maybePop<T>(result);
  }
}

Future<T?> showAdaptiveModal<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isDismissible = true,
  bool enableDrag = true,
  Color? backgroundColor,
}) {
  final windowClass = windowClassOf(context);

  if (windowClass.isCompact) {
    return showShadSheet<T>(
      context: context,
      side: ShadSheetSide.bottom,
      isDismissible: isDismissible,
      barrierColor: const Color.fromRGBO(15, 23, 42, 0.45),
      builder: (modalContext) {
        final theme = ShadTheme.of(modalContext);
        final maxH = MediaQuery.sizeOf(modalContext).height * 0.92;
        return Material(
          type: MaterialType.transparency,
          child: Container(
            key: const Key('adaptive_modal_sheet_surface'),
            width: double.infinity,
            constraints: BoxConstraints(maxHeight: maxH),
            decoration: BoxDecoration(
              color: backgroundColor ?? theme.colorScheme.card,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(AppTokens.radius24),
              ),
              border: Border(
                top: BorderSide(color: theme.colorScheme.border),
              ),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x260F172A),
                  blurRadius: 24,
                  offset: Offset(0, -6),
                ),
              ],
            ),
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: AppTokens.space12),
                    child: Container(
                      width: 44,
                      height: 4,
                      decoration: BoxDecoration(
                        color: theme.colorScheme.mutedForeground
                            .withValues(alpha: 0.35),
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                  ),
                  Flexible(child: builder(modalContext)),
                ],
              ),
            ),
          ),
        );
      },
    );
  } else {
    return showAppDialog<T>(
      context: context,
      barrierDismissible: isDismissible,
      builder: (dialogContext) {
        final theme = ShadTheme.of(dialogContext);
        final maxH = MediaQuery.sizeOf(dialogContext).height * 0.90;
        return Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: LayoutBreakpoints.maxDialogWidth,
              maxHeight: maxH,
            ),
            child: ShadCard(
              key: const Key('adaptive_modal_dialog_surface'),
              backgroundColor: backgroundColor ?? theme.colorScheme.card,
              padding: EdgeInsets.zero,
              radius: BorderRadius.circular(AppTokens.radius16),
              border: ShadBorder.all(
                color: theme.colorScheme.border,
                width: 1,
              ),
              shadows: const [
                BoxShadow(
                  color: Color(0x1F0F172A),
                  blurRadius: 24,
                  offset: Offset(0, 12),
                ),
              ],
              child: ClipRRect(
                borderRadius: BorderRadius.circular(AppTokens.radius16),
                child: builder(dialogContext),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Displays a sleek shadcn toast notification via [ShadToaster].
void showAppToast(
  BuildContext context, {
  required String message,
  bool isError = false,
  Key? key,
  Duration duration = const Duration(seconds: 4),
}) {
  final toaster = ShadToaster.maybeOf(context);
  if (toaster == null) return;
  final theme = ShadTheme.of(context);
  toaster.show(
    isError
        ? ShadToast.destructive(
            key: key,
            duration: duration,
            description: Text(message),
          )
        : ShadToast(
            key: key,
            duration: duration,
            backgroundColor: theme.colorScheme.card,
            description: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  AppIcons.check,
                  size: AppTokens.iconSizeSmall,
                  color: AppTokens.semanticGreen,
                ),
                const Gap(AppTokens.space8),
                Flexible(child: Text(message)),
              ],
            ),
          ),
  );
}

/// Opens a crisp shadcn calendar dialog for selecting a single date.
Future<DateTime?> showAppDatePicker({
  required BuildContext context,
  required DateTime initialDate,
  required DateTime firstDate,
  required DateTime lastDate,
}) {
  final firstDay = DateTime(firstDate.year, firstDate.month, firstDate.day);
  final lastDay = DateTime(lastDate.year, lastDate.month, lastDate.day);
  DateTime selected = DateTime(
    initialDate.year,
    initialDate.month,
    initialDate.day,
  );
  if (selected.isBefore(firstDay)) selected = firstDay;
  if (selected.isAfter(lastDay)) selected = lastDay;

  return showAppDialog<DateTime>(
    context: context,
    builder: (dialogContext) {
      return StatefulBuilder(
        builder: (ctx, setState) {
          return ShadDialog(
            title: const Text('Select date'),
            actions: [
              ShadButton.ghost(
                onPressed: () => closeAppModal<DateTime?>(ctx),
                child: const Text(AppText.actionCancel),
              ),
              ShadButton(
                onPressed: () => closeAppModal<DateTime?>(ctx, selected),
                child: const Text('Confirm'),
              ),
            ],
            child: SingleChildScrollView(
              child: ShadCalendar(
                selected: selected,
                initialMonth: DateTime(selected.year, selected.month),
                fromMonth: DateTime(firstDay.year, firstDay.month),
                toMonth: DateTime(lastDay.year, lastDay.month),
                captionLayout: ShadCalendarCaptionLayout.dropdown,
                selectableDayPredicate: (date) {
                  final d = DateTime(date.year, date.month, date.day);
                  return !d.isBefore(firstDay) && !d.isAfter(lastDay);
                },
                onChanged: (val) {
                  if (val != null) {
                    setState(() => selected = val);
                  }
                },
              ),
            ),
          );
        },
      );
    },
  );
}

// ============================================================================
// KEYBOARD SHORTCUTS
// ============================================================================

/// Intent to trigger the creation of a new record (Ctrl+N / Cmd+N).
class NewRecordIntent extends Intent {
  const NewRecordIntent();
}

/// Intent to submit the active form (Enter).
class SubmitFormIntent extends Intent {
  const SubmitFormIntent();
}

/// Intent to close or dismiss active modal/dialog/search (Esc).
class CloseModalIntent extends Intent {
  const CloseModalIntent();
}

/// Central keyboard shortcuts widget for desktop and web (§1.4).
class AppShortcuts extends StatelessWidget {
  final Widget child;
  final VoidCallback? onNewRecord;
  final VoidCallback? onSubmit;
  final VoidCallback? onClose;

  const AppShortcuts({
    super.key,
    required this.child,
    this.onNewRecord,
    this.onSubmit,
    this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    final shortcuts = <ShortcutActivator, Intent>{
      const SingleActivator(LogicalKeyboardKey.keyN, control: true):
          const NewRecordIntent(),
      const SingleActivator(LogicalKeyboardKey.keyN, meta: true):
          const NewRecordIntent(),
      const SingleActivator(LogicalKeyboardKey.escape):
          const CloseModalIntent(),
    };

    final actions = <Type, Action<Intent>>{
      NewRecordIntent: CallbackAction<NewRecordIntent>(
        onInvoke: (intent) => onNewRecord?.call(),
      ),
      SubmitFormIntent: CallbackAction<SubmitFormIntent>(
        onInvoke: (intent) => onSubmit?.call(),
      ),
      CloseModalIntent: CallbackAction<CloseModalIntent>(
        onInvoke: (intent) => onClose?.call(),
      ),
    };

    return Shortcuts(
      shortcuts: shortcuts,
      child: Actions(
        actions: actions,
        child: FocusScope(
          autofocus: true,
          child: child,
        ),
      ),
    );
  }
}

/// Option descriptor for [AppSelect].
class AppSelectOption<T> {
  final T value;
  final String label;
  final bool enabled;

  const AppSelectOption({
    required this.value,
    required this.label,
    this.enabled = true,
  });
}

/// Item descriptor for [AppOverflowMenu].
class AppOverflowItem {
  final Key? key;
  final String label;
  final IconData? icon;
  final VoidCallback onPressed;
  final bool destructive;

  const AppOverflowItem({
    this.key,
    required this.label,
    this.icon,
    required this.onPressed,
    this.destructive = false,
  });
}

/// Crisp shadcn popover menu for AppBar / detail pane overflow actions.
class AppOverflowMenu extends StatefulWidget {
  final Key? buttonKey;
  final List<AppOverflowItem> items;

  const AppOverflowMenu({
    super.key,
    this.buttonKey,
    required this.items,
  });

  @override
  State<AppOverflowMenu> createState() => _AppOverflowMenuState();
}

class _AppOverflowMenuState extends State<AppOverflowMenu> {
  final ShadPopoverController _controller = ShadPopoverController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    return ShadPopover(
      controller: _controller,
      padding: const EdgeInsets.all(AppTokens.space4),
      popover: (popCtx) => ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 196, maxWidth: 300),
        child: IntrinsicWidth(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final item in widget.items)
                ShadButton.ghost(
                  key: item.key,
                  mainAxisAlignment: MainAxisAlignment.start,
                  foregroundColor: item.destructive
                      ? theme.colorScheme.destructive
                      : theme.colorScheme.foreground,
                  leading: item.icon != null
                      ? Icon(item.icon, size: 16)
                      : null,
                  onPressed: () {
                    _controller.hide();
                    item.onPressed();
                  },
                  child: Flexible(
                    child: Text(item.label, softWrap: true),
                  ),
                ),
            ],
          ),
        ),
      ),
      child: ShadIconButton.ghost(
        key: widget.buttonKey,
        icon: const Icon(AppIcons.moreVert, size: AppTokens.iconSizeSmall),
        onPressed: _controller.toggle,
      ),
    );
  }
}

/// Safe, modal-friendly dropdown selector powered by [ShadSelect].
class AppSelect<T> extends StatefulWidget {
  final T? value;
  final List<AppSelectOption<T>> options;
  final String placeholder;
  final ValueChanged<T?>? onChanged;
  final bool enabled;
  final FocusNode? focusNode;

  const AppSelect({
    super.key,
    required this.value,
    required this.options,
    required this.onChanged,
    this.placeholder = 'Select an option',
    this.enabled = true,
    this.focusNode,
  });

  @override
  State<AppSelect<T>> createState() => _AppSelectState<T>();
}

class _AppSelectState<T> extends State<AppSelect<T>> {
  late final ShadSelectController<T> _controller;

  @override
  void initState() {
    super.initState();
    _controller = ShadSelectController<T>(
      initialValue: widget.value != null ? {widget.value as T} : <T>{},
    );
  }

  @override
  void didUpdateWidget(covariant AppSelect<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value != oldWidget.value) {
      final desired = widget.value != null ? {widget.value as T} : <T>{};
      if (!_setsEqual(_controller.value, desired)) {
        _controller.value = desired;
      }
    }
  }

  bool _setsEqual(Set<T> a, Set<T> b) {
    return a.length == b.length && a.containsAll(b);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isEnabled = widget.enabled && widget.onChanged != null;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.hasBoundedWidth && constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : null;
        return ShadSelect<T>(
          controller: _controller,
          focusNode: widget.focusNode,
          enabled: isEnabled,
          minWidth: width,
          maxWidth: width ?? double.infinity,
          maxHeight: 280,
          placeholder: Text(
            widget.placeholder,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          selectedOptionBuilder: (ctx, selectedValue) {
            final label = widget.options
                    .where((o) => o.value == selectedValue)
                    .map((o) => o.label)
                    .firstOrNull ??
                selectedValue.toString();
            return Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            );
          },
          options: [
            for (final opt in widget.options)
              if (opt.enabled)
                ShadOption<T>(
                  value: opt.value,
                  child: Text(opt.label, overflow: TextOverflow.ellipsis),
                ),
          ],
          onChanged: isEnabled ? widget.onChanged : null,
        );
      },
    );
  }
}

/// Consistent status badge for Active vs Settled records across lists & detail views.
class AppStatusBadge extends StatelessWidget {
  final bool isActive;
  final String activeLabel;
  final String settledLabel;

  const AppStatusBadge({
    super.key,
    required this.isActive,
    this.activeLabel = 'Active',
    this.settledLabel = 'Settled',
  });

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    if (!isActive) {
      return ShadBadge.secondary(child: Text(settledLabel));
    }
    final isDark = theme.brightness == Brightness.dark;
    return ShadBadge.outline(
      backgroundColor: isDark
          ? const Color(0xFF064E3B)
          : AppTokens.semanticGreenContainer,
      foregroundColor:
          isDark ? const Color(0xFF6EE7B7) : AppTokens.semanticGreen,
      child: Text(
        activeLabel,
        style: TextStyle(
          color: isDark ? const Color(0xFF6EE7B7) : AppTokens.semanticGreen,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

/// Central confirmation dialog requiring an exact typed word (`DELETE` or `RESET`)
/// before executing destructive actions (§Step 10).
Future<bool> showTypedConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String requiredWord,
  required String confirmLabel,
  Key? confirmButtonKey,
  Key? inputFieldKey,
  bool useRootNavigator = true,
}) async {
  final result = await showAppDialog<bool>(
    context: context,
    useRootNavigator: useRootNavigator,
    builder: (dialogCtx) => _TypedConfirmDialog(
      title: title,
      message: message,
      requiredWord: requiredWord,
      confirmLabel: confirmLabel,
      confirmButtonKey: confirmButtonKey,
      inputFieldKey: inputFieldKey,
    ),
  );
  return result == true;
}

class _TypedConfirmDialog extends StatefulWidget {
  final String title;
  final String message;
  final String requiredWord;
  final String confirmLabel;
  final Key? confirmButtonKey;
  final Key? inputFieldKey;

  const _TypedConfirmDialog({
    required this.title,
    required this.message,
    required this.requiredWord,
    required this.confirmLabel,
    this.confirmButtonKey,
    this.inputFieldKey,
  });

  @override
  State<_TypedConfirmDialog> createState() => _TypedConfirmDialogState();
}

class _TypedConfirmDialogState extends State<_TypedConfirmDialog> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final matches = _controller.text.trim() == widget.requiredWord;
    return ShadDialog.alert(
      title: Text(widget.title),
      actions: [
        ShadButton.ghost(
          onPressed: () => closeAppModal<bool>(context, false),
          child: const Text(AppText.actionCancel),
        ),
        ShadButton.destructive(
          key: widget.confirmButtonKey ?? const Key('typed_confirm_button'),
          enabled: matches,
          onPressed: () => closeAppModal<bool>(context, true),
          child: Text(widget.confirmLabel),
        ),
      ],
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.message),
            const Gap(AppTokens.space16),
            AppFormField(
              label: 'Type ${widget.requiredWord} to confirm',
              child: ShadInput(
                key: widget.inputFieldKey ?? const Key('typed_confirm_input'),
                controller: _controller,
                autofocus: true,
                onChanged: (_) => setState(() {}),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
