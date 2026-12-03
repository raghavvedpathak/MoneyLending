import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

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
// DESIGN TOKENS & EXPRESSIVE MATERIAL 3 PALETTE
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

  // Radii (Expressive Material 3 rounded hierarchy)
  static const double radius8 = 12.0;
  static const double radius12 = 18.0;
  static const double radius16 = 24.0;
  static const double radius24 = 28.0;

  // Elevations
  static const double elevation0 = 0.0;
  static const double elevation1 = 1.0;
  static const double elevation2 = 3.0;

  // Soft Ambient Card Shadows (lightweight for 60fps scrolling)
  static const List<BoxShadow> cardShadows = [
    BoxShadow(
      color: Color(0x080F172A),
      blurRadius: 6,
      offset: Offset(0, 2),
    ),
  ];
  static const List<BoxShadow> cardShadowsDark = [
    BoxShadow(
      color: Color(0x26000000),
      blurRadius: 6,
      offset: Offset(0, 2),
    ),
  ];
  static const List<BoxShadow> navDockShadows = [
    BoxShadow(
      color: Color(0x0D0F172A),
      blurRadius: 16,
      offset: Offset(0, -3),
    ),
  ];
  static const List<BoxShadow> navDockShadowsDark = [
    BoxShadow(
      color: Color(0x40000000),
      blurRadius: 16,
      offset: Offset(0, -3),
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

  // Fonts & Brand Assets
  static const String brandLogoAsset = 'assets/branding/app_logo.png';
  static const String fontSans = 'Noto Sans';
  static const String fontDevanagari = 'Noto Sans Devanagari';
  static const List<String> fontFallbacks = [fontDevanagari];
  static const List<FontFeature> tabularFigures = [
    FontFeature.tabularFigures(),
  ];

  // Charcoal + Warm Gold/Saffron on Crisp Pure White Palette
  static const Color primaryNavy = Color(0xFF1E293B); // Deep Slate Charcoal
  static const Color primaryNavyLight = Color(0xFF334155);
  static const Color primaryTint = Color(0xFFE2E8F0); // Crisp Charcoal Slate Tint
  static const Color brandSaffron = Color(0xFFFF671F); // Brand Icon Saffron
  static const Color brandSaffronLight = Color(0xFFFFF4EB);
  static const Color accentGold = Color(0xFFB45309); // Burnished Gold
  static const Color accentGoldLight = Color(0xFFFEF3C7);
  static const Color surfaceLight = Color(0xFFF8FAFC);
  static const Color surfaceWhite = Color(0xFFFFFFFF);
  static const Color surfaceSubtle = Color(0xFFFFFFFF); // Pure White Page Canvas
  static const Color surfaceTonal = Color(0xFFF1F5F9); // Cool Slate Tonal Inset
  static const Color borderSubtle = Color(0xFFE2E8F0);
  static const Color borderStrong = Color(0xFFCBD5E1);
  static const Color textPrimary = Color(0xFF0F172A);
  static const Color textMuted = Color(0xFF64748B);

  // Dark Surface Palette (Rich Charcoal & Warm Metal)
  static const Color surfaceDark = Color(0xFF111317);
  static const Color cardDark = Color(0xFF1A1D23);
  static const Color cardDarkElevated = Color(0xFF22262E);
  static const Color borderDark = Color(0xFF2E3440);
  static const Color textMutedDark = Color(0xFF9CA3AF);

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
// ICONS (AppIcons: Native Material 3 Rounded Iconography)
// ============================================================================

abstract final class AppIcons {
  static const IconData dashboard = Icons.space_dashboard_rounded;
  static const IconData ledger = Icons.receipt_long_rounded;
  static const IconData borrowers = Icons.people_alt_rounded;
  static const IconData lenders = Icons.account_balance_rounded;
  static const IconData reports = Icons.insights_rounded;
  static const IconData settings = Icons.tune_rounded;

  static const IconData add = Icons.add_rounded;
  static const IconData edit = Icons.edit_rounded;
  static const IconData delete = Icons.delete_outline_rounded;
  static const IconData close = Icons.close_rounded;
  static const IconData check = Icons.check_rounded;
  static const IconData search = Icons.search_rounded;
  static const IconData calendar = Icons.calendar_today_rounded;
  static const IconData pdf = Icons.picture_as_pdf_rounded;
  static const IconData share = Icons.share_rounded;
  static const IconData download = Icons.download_rounded;
  static const IconData warning = Icons.warning_amber_rounded;
  static const IconData lock = Icons.lock_outline_rounded;
  static const IconData camera = Icons.photo_camera_rounded;
  static const IconData photo = Icons.photo_library_rounded;
  static const IconData person = Icons.person_rounded;
  static const IconData arrowForward = Icons.chevron_right_rounded;
  static const IconData arrowBack = Icons.arrow_back_rounded;
  static const IconData category = Icons.category_rounded;
  static const IconData trendingUp = Icons.trending_up_rounded;
  static const IconData trendingDown = Icons.trending_down_rounded;
  static const IconData errorOutline = Icons.error_outline_rounded;
  static const IconData history = Icons.history_rounded;
  static const IconData openInNew = Icons.open_in_new_rounded;
  static const IconData link = Icons.link_rounded;
  static const IconData folder = Icons.folder_open_rounded;
  static const IconData backup = Icons.cloud_upload_rounded;
  static const IconData restore = Icons.restore_rounded;
  static const IconData fileUpload = Icons.upload_file_rounded;
  static const IconData notifications = Icons.notifications_none_rounded;
  static const IconData fingerprint = Icons.fingerprint_rounded;
  static const IconData visibility = Icons.visibility_rounded;
  static const IconData visibilityOff = Icons.visibility_off_rounded;
  static const IconData security = Icons.verified_user_rounded;
  static const IconData moreVert = Icons.more_vert_rounded;
  static const IconData chevronDown = Icons.keyboard_arrow_down_rounded;
}

// ============================================================================
// MATERIAL 3 EXPRESSIVE THEME & SEMANTIC THEME EXTENSION
// ============================================================================

@immutable
class AppSemanticColors extends ThemeExtension<AppSemanticColors> {
  final Color green;
  final Color greenContainer;
  final Color red;
  final Color redContainer;
  final Color amber;
  final Color amberContainer;
  final Color tonalSurface;
  final Color borderSubtle;

  const AppSemanticColors({
    required this.green,
    required this.greenContainer,
    required this.red,
    required this.redContainer,
    required this.amber,
    required this.amberContainer,
    required this.tonalSurface,
    required this.borderSubtle,
  });

  static const AppSemanticColors light = AppSemanticColors(
    green: AppTokens.semanticGreen,
    greenContainer: AppTokens.semanticGreenContainer,
    red: AppTokens.semanticRed,
    redContainer: AppTokens.semanticRedContainer,
    amber: AppTokens.accentGold,
    amberContainer: AppTokens.accentGoldLight,
    tonalSurface: AppTokens.surfaceTonal,
    borderSubtle: AppTokens.borderSubtle,
  );

  static const AppSemanticColors dark = AppSemanticColors(
    green: Color(0xFF34D399),
    greenContainer: Color(0xFF064E3B),
    red: Color(0xFFF87171),
    redContainer: Color(0xFF450A0A),
    amber: Color(0xFFFBBF24),
    amberContainer: Color(0xFF451A03),
    tonalSurface: AppTokens.cardDarkElevated,
    borderSubtle: AppTokens.borderDark,
  );

  @override
  AppSemanticColors copyWith({
    Color? green,
    Color? greenContainer,
    Color? red,
    Color? redContainer,
    Color? amber,
    Color? amberContainer,
    Color? tonalSurface,
    Color? borderSubtle,
  }) {
    return AppSemanticColors(
      green: green ?? this.green,
      greenContainer: greenContainer ?? this.greenContainer,
      red: red ?? this.red,
      redContainer: redContainer ?? this.redContainer,
      amber: amber ?? this.amber,
      amberContainer: amberContainer ?? this.amberContainer,
      tonalSurface: tonalSurface ?? this.tonalSurface,
      borderSubtle: borderSubtle ?? this.borderSubtle,
    );
  }

  @override
  AppSemanticColors lerp(covariant ThemeExtension<AppSemanticColors>? other, double t) {
    if (other is! AppSemanticColors) return this;
    return AppSemanticColors(
      green: Color.lerp(green, other.green, t) ?? green,
      greenContainer: Color.lerp(greenContainer, other.greenContainer, t) ?? greenContainer,
      red: Color.lerp(red, other.red, t) ?? red,
      redContainer: Color.lerp(redContainer, other.redContainer, t) ?? redContainer,
      amber: Color.lerp(amber, other.amber, t) ?? amber,
      amberContainer: Color.lerp(amberContainer, other.amberContainer, t) ?? amberContainer,
      tonalSurface: Color.lerp(tonalSurface, other.tonalSurface, t) ?? tonalSurface,
      borderSubtle: Color.lerp(borderSubtle, other.borderSubtle, t) ?? borderSubtle,
    );
  }
}

extension AppThemeBuildContextX on BuildContext {
  AppSemanticColors get appColors =>
      Theme.of(this).extension<AppSemanticColors>() ?? AppSemanticColors.light;
}

abstract final class AppTheme {
  static const ColorScheme _lightColorScheme = ColorScheme(
    brightness: Brightness.light,
    primary: AppTokens.primaryNavy,
    onPrimary: Colors.white,
    primaryContainer: AppTokens.primaryTint,
    onPrimaryContainer: Color(0xFF0F172A),
    secondary: Color(0xFFC2590A),
    onSecondary: Colors.white,
    secondaryContainer: AppTokens.brandSaffronLight,
    onSecondaryContainer: Color(0xFF7C2D12),
    tertiary: AppTokens.accentGold,
    onTertiary: Colors.white,
    tertiaryContainer: AppTokens.accentGoldLight,
    onTertiaryContainer: Color(0xFF78350F),
    error: AppTokens.semanticRed,
    onError: Colors.white,
    errorContainer: AppTokens.semanticRedContainer,
    onErrorContainer: Color(0xFF7F1D1D),
    surface: AppTokens.surfaceSubtle,
    onSurface: AppTokens.textPrimary,
    onSurfaceVariant: AppTokens.textMuted,
    outline: AppTokens.borderStrong,
    outlineVariant: AppTokens.borderSubtle,
    shadow: Color(0x140F172A),
    scrim: Color(0x730F172A),
    surfaceContainerLowest: AppTokens.surfaceWhite,
    surfaceContainerLow: Color(0xFFF8FAFC),
    surfaceContainer: AppTokens.surfaceTonal,
    surfaceContainerHigh: Color(0xFFE2E8F0),
    surfaceContainerHighest: Color(0xFFCBD5E1),
    inverseSurface: AppTokens.textPrimary,
    onInverseSurface: Colors.white,
    inversePrimary: Color(0xFFCBD5E1),
  );

  static const ColorScheme _darkColorScheme = ColorScheme(
    brightness: Brightness.dark,
    primary: Color(0xFFE2E8F0),
    onPrimary: Color(0xFF0F172A),
    primaryContainer: Color(0xFF273244),
    onPrimaryContainer: Color(0xFFF1F5F9),
    secondary: Color(0xFFFF8A50),
    onSecondary: Color(0xFF331100),
    secondaryContainer: Color(0xFF431A05),
    onSecondaryContainer: Color(0xFFFFE4D1),
    tertiary: Color(0xFFFBBF24),
    onTertiary: Color(0xFF451A03),
    tertiaryContainer: Color(0xFF451A03),
    onTertiaryContainer: Color(0xFFFEF3C7),
    error: Color(0xFFF87171),
    onError: Color(0xFF450A0A),
    errorContainer: Color(0xFF450A0A),
    onErrorContainer: Color(0xFFFEE2E2),
    surface: AppTokens.surfaceDark,
    onSurface: Color(0xFFF5F3EF),
    onSurfaceVariant: AppTokens.textMutedDark,
    outline: Color(0xFF3D4452),
    outlineVariant: AppTokens.borderDark,
    shadow: Color(0x66000000),
    scrim: Color(0x99000000),
    surfaceContainerLowest: Color(0xFF0C0E12),
    surfaceContainerLow: AppTokens.cardDark,
    surfaceContainer: AppTokens.cardDarkElevated,
    surfaceContainerHigh: Color(0xFF282D37),
    surfaceContainerHighest: Color(0xFF323844),
    inverseSurface: Color(0xFFF5F3EF),
    onInverseSurface: AppTokens.textPrimary,
    inversePrimary: AppTokens.primaryNavy,
  );

  static TextTheme _buildTextTheme(ColorScheme colors) {
    const baseStyle = TextStyle(
      fontFamily: AppTokens.fontSans,
      fontFamilyFallback: AppTokens.fontFallbacks,
      fontFeatures: AppTokens.tabularFigures,
    );
    return TextTheme(
      displaySmall: baseStyle.copyWith(
        fontSize: 30,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.6,
        color: colors.onSurface,
      ),
      headlineMedium: baseStyle.copyWith(
        fontSize: 24,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.4,
        color: colors.onSurface,
      ),
      headlineSmall: baseStyle.copyWith(
        fontSize: 20,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.3,
        color: colors.onSurface,
      ),
      titleLarge: baseStyle.copyWith(
        fontSize: 18,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.2,
        color: colors.onSurface,
      ),
      titleMedium: baseStyle.copyWith(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        color: colors.onSurface,
      ),
      titleSmall: baseStyle.copyWith(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: colors.onSurface,
      ),
      bodyLarge: baseStyle.copyWith(
        fontSize: 15,
        fontWeight: FontWeight.w400,
        height: 1.45,
        color: colors.onSurface,
      ),
      bodyMedium: baseStyle.copyWith(
        fontSize: 14,
        fontWeight: FontWeight.w400,
        height: 1.45,
        color: colors.onSurface,
      ),
      bodySmall: baseStyle.copyWith(
        fontSize: 12,
        fontWeight: FontWeight.w400,
        color: colors.onSurfaceVariant,
      ),
      labelLarge: baseStyle.copyWith(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: colors.onSurface,
      ),
      labelMedium: baseStyle.copyWith(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: colors.onSurface,
      ),
      labelSmall: baseStyle.copyWith(
        fontSize: 11,
        fontWeight: FontWeight.w500,
        color: colors.onSurfaceVariant,
      ),
    );
  }

  static ThemeData _buildTheme(
    ColorScheme colorScheme,
    AppSemanticColors semantic,
  ) {
    final textTheme = _buildTextTheme(colorScheme);
    final isDark = colorScheme.brightness == Brightness.dark;
    final inputFill = isDark
        ? colorScheme.surfaceContainerHigh
        : colorScheme.surfaceContainer;

    return ThemeData(
      useMaterial3: true,
      brightness: colorScheme.brightness,
      colorScheme: colorScheme,
      splashFactory: InkRipple.splashFactory,
      fontFamily: AppTokens.fontSans,
      fontFamilyFallback: AppTokens.fontFallbacks,
      textTheme: textTheme,
      scaffoldBackgroundColor: colorScheme.surface,
      canvasColor: colorScheme.surfaceContainerLowest,
      cardColor: colorScheme.surfaceContainerLowest,
      dividerColor: colorScheme.outlineVariant,
      pageTransitionsTheme: PageTransitionsTheme(
        builders: {
          for (final platform in TargetPlatform.values)
            platform: const AppSlideFadePageTransitionsBuilder(),
        },
      ),
      extensions: [semantic],
      appBarTheme: AppBarTheme(
        backgroundColor: colorScheme.surface,
        foregroundColor: colorScheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 1,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        titleTextStyle: textTheme.titleLarge?.copyWith(
          fontSize: 20,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
      ),
      dividerTheme: DividerThemeData(
        color: colorScheme.outlineVariant,
        thickness: 1,
        space: 1,
      ),
      cardTheme: CardThemeData(
        color: isDark
            ? colorScheme.surfaceContainerLow
            : colorScheme.surfaceContainerLowest,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTokens.radius12),
          side: BorderSide(color: colorScheme.outlineVariant),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          shape: const StadiumBorder(),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          minimumSize: const Size(0, 44),
          textStyle: textTheme.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          shape: const StadiumBorder(),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          minimumSize: const Size(0, 44),
          side: BorderSide(color: colorScheme.outlineVariant),
          textStyle: textTheme.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          shape: const StadiumBorder(),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          minimumSize: const Size(0, 40),
          textStyle: textTheme.labelLarge,
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: colorScheme.primary,
        foregroundColor: colorScheme.onPrimary,
        elevation: 3,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: inputFill,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        hintStyle: textTheme.bodyMedium?.copyWith(
          color: colorScheme.onSurfaceVariant,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: colorScheme.outlineVariant),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: colorScheme.outlineVariant),
        ),
        disabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(
            color: colorScheme.outlineVariant.withValues(alpha: 0.6),
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: colorScheme.primary, width: 1.8),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: colorScheme.error, width: 1.5),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: colorScheme.error, width: 1.8),
        ),
      ),
      chipTheme: ChipThemeData(
        shape: const StadiumBorder(),
        side: BorderSide(color: colorScheme.outlineVariant),
        backgroundColor: colorScheme.surfaceContainerLowest,
        selectedColor: colorScheme.primaryContainer,
        labelStyle: textTheme.labelMedium,
        secondaryLabelStyle: textTheme.labelMedium?.copyWith(
          color: colorScheme.onPrimaryContainer,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: isDark
            ? colorScheme.surfaceContainerLow
            : colorScheme.surfaceContainerLowest,
        surfaceTintColor: Colors.transparent,
        elevation: 6,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTokens.radius24),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: isDark
            ? colorScheme.surfaceContainerLow
            : colorScheme.surfaceContainerLowest,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppTokens.radius24),
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return colorScheme.onPrimary;
          }
          return colorScheme.outline;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return colorScheme.primary;
          }
          return colorScheme.surfaceContainerHighest;
        }),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: isDark
            ? colorScheme.surfaceContainerLow
            : colorScheme.surfaceContainerLowest,
        surfaceTintColor: Colors.transparent,
        indicatorColor: colorScheme.primaryContainer,
        indicatorShape: const StadiumBorder(),
        elevation: 0,
        height: 72,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 22,
            color: selected
                ? colorScheme.onPrimaryContainer
                : colorScheme.onSurfaceVariant,
          );
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return textTheme.labelSmall?.copyWith(
            fontSize: 11.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected
                ? colorScheme.primary
                : colorScheme.onSurfaceVariant,
          );
        }),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: isDark
            ? colorScheme.surfaceContainerLow
            : colorScheme.surfaceContainerLowest,
        indicatorColor: colorScheme.primaryContainer,
        indicatorShape: const StadiumBorder(),
        selectedIconTheme: IconThemeData(
          color: colorScheme.onPrimaryContainer,
          size: 22,
        ),
        unselectedIconTheme: IconThemeData(
          color: colorScheme.onSurfaceVariant,
          size: 22,
        ),
        selectedLabelTextStyle: textTheme.labelSmall?.copyWith(
          fontWeight: FontWeight.w700,
          color: colorScheme.primary,
        ),
        unselectedLabelTextStyle: textTheme.labelSmall?.copyWith(
          color: colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }

  static ThemeData get lightTheme =>
      _buildTheme(_lightColorScheme, AppSemanticColors.light);

  static ThemeData get darkTheme =>
      _buildTheme(_darkColorScheme, AppSemanticColors.dark);
}

// ============================================================================
// EXPRESSIVE MATERIAL 3 SHARED UI COMPONENTS
// ============================================================================

/// Tonal / soft-elevated Material 3 surface card without rigid desktop borders.
class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final Color? backgroundColor;
  final Color? borderColor;
  final BorderRadius? borderRadius;
  final Clip clipBehavior;
  final bool tonal;
  final VoidCallback? onTap;

  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppTokens.space16),
    this.backgroundColor,
    this.borderColor,
    this.borderRadius,
    this.clipBehavior = Clip.none,
    this.tonal = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final radius = borderRadius ?? BorderRadius.circular(AppTokens.radius12);
    final bg = backgroundColor ??
        (tonal
            ? colors.surfaceContainer
            : (isDark
                ? colors.surfaceContainerLow
                : colors.surfaceContainerLowest));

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
      clipBehavior: clipBehavior,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: radius,
        border: borderColor != null
            ? Border.all(color: borderColor!, width: 1)
            : (isDark
                ? Border.all(color: colors.outlineVariant.withValues(alpha: 0.7))
                : Border.all(color: colors.outlineVariant)),
        boxShadow: (backgroundColor != null || tonal)
            ? null
            : (isDark ? AppTokens.cardShadowsDark : AppTokens.cardShadows),
      ),
      child: content,
    );
  }
}

enum AppButtonVariant { primary, tonal, outline, ghost, destructive }

enum AppButtonSize { sm, regular, lg }

/// Expressive Material 3 pill button supporting primary, tonal, outline, ghost & destructive styles.
class AppButton extends StatelessWidget {
  final Widget child;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onPressed;
  final bool enabled;
  final AppButtonVariant variant;
  final AppButtonSize size;
  final Color? foregroundColor;
  final Color? backgroundColor;
  final MainAxisAlignment mainAxisAlignment;

  const AppButton({
    super.key,
    required this.child,
    this.leading,
    this.trailing,
    this.onPressed,
    this.enabled = true,
    this.variant = AppButtonVariant.primary,
    this.size = AppButtonSize.regular,
    this.foregroundColor,
    this.backgroundColor,
    this.mainAxisAlignment = MainAxisAlignment.center,
  });

  const AppButton.tonal({
    super.key,
    required this.child,
    this.leading,
    this.trailing,
    this.onPressed,
    this.enabled = true,
    this.size = AppButtonSize.regular,
    this.foregroundColor,
    this.backgroundColor,
    this.mainAxisAlignment = MainAxisAlignment.center,
  }) : variant = AppButtonVariant.tonal;

  const AppButton.outline({
    super.key,
    required this.child,
    this.leading,
    this.trailing,
    this.onPressed,
    this.enabled = true,
    this.size = AppButtonSize.regular,
    this.foregroundColor,
    this.backgroundColor,
    this.mainAxisAlignment = MainAxisAlignment.center,
  }) : variant = AppButtonVariant.outline;

  const AppButton.ghost({
    super.key,
    required this.child,
    this.leading,
    this.trailing,
    this.onPressed,
    this.enabled = true,
    this.size = AppButtonSize.regular,
    this.foregroundColor,
    this.backgroundColor,
    this.mainAxisAlignment = MainAxisAlignment.center,
  }) : variant = AppButtonVariant.ghost;

  const AppButton.destructive({
    super.key,
    required this.child,
    this.leading,
    this.trailing,
    this.onPressed,
    this.enabled = true,
    this.size = AppButtonSize.regular,
    this.foregroundColor,
    this.backgroundColor,
    this.mainAxisAlignment = MainAxisAlignment.center,
  }) : variant = AppButtonVariant.destructive;

  bool get isEnabled => enabled && onPressed != null;

  EdgeInsetsGeometry get _padding => switch (size) {
        AppButtonSize.sm =>
          const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        AppButtonSize.regular =>
          const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
        AppButtonSize.lg =>
          const EdgeInsets.symmetric(horizontal: 22, vertical: 13),
      };

  double get _minHeight => switch (size) {
        AppButtonSize.sm => 36,
        AppButtonSize.regular => 44,
        AppButtonSize.lg => 50,
      };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final effectivePressed = enabled ? onPressed : null;

    final inner = Row(
      mainAxisSize: mainAxisAlignment == MainAxisAlignment.start
          ? MainAxisSize.max
          : MainAxisSize.min,
      mainAxisAlignment: mainAxisAlignment,
      children: [
        if (leading != null) ...[
          leading!,
          const Gap(AppTokens.space8),
        ],
        Flexible(child: child),
        if (trailing != null) ...[
          const Gap(AppTokens.space8),
          trailing!,
        ],
      ],
    );

    final baseShape = const StadiumBorder();

    return switch (variant) {
      AppButtonVariant.primary => FilledButton(
          onPressed: effectivePressed,
          style: FilledButton.styleFrom(
            shape: baseShape,
            padding: _padding,
            minimumSize: Size(0, _minHeight),
            backgroundColor: backgroundColor ?? colors.primary,
            foregroundColor: foregroundColor ?? colors.onPrimary,
          ),
          child: inner,
        ),
      AppButtonVariant.tonal => FilledButton.tonal(
          onPressed: effectivePressed,
          style: FilledButton.styleFrom(
            shape: baseShape,
            padding: _padding,
            minimumSize: Size(0, _minHeight),
            backgroundColor: backgroundColor ?? colors.primaryContainer,
            foregroundColor: foregroundColor ?? colors.onPrimaryContainer,
          ),
          child: inner,
        ),
      AppButtonVariant.destructive => FilledButton(
          onPressed: effectivePressed,
          style: FilledButton.styleFrom(
            shape: baseShape,
            padding: _padding,
            minimumSize: Size(0, _minHeight),
            backgroundColor: backgroundColor ?? colors.error,
            foregroundColor: foregroundColor ?? colors.onError,
          ),
          child: inner,
        ),
      AppButtonVariant.outline => OutlinedButton(
          onPressed: effectivePressed,
          style: OutlinedButton.styleFrom(
            shape: baseShape,
            padding: _padding,
            minimumSize: Size(0, _minHeight),
            backgroundColor: backgroundColor,
            foregroundColor: foregroundColor ?? colors.onSurface,
            side: BorderSide(color: colors.outlineVariant),
          ),
          child: inner,
        ),
      AppButtonVariant.ghost => TextButton(
          onPressed: effectivePressed,
          style: TextButton.styleFrom(
            shape: baseShape,
            padding: _padding,
            minimumSize: Size(0, _minHeight),
            backgroundColor: backgroundColor,
            foregroundColor: foregroundColor ?? colors.onSurface,
          ),
          child: inner,
        ),
    };
  }
}

enum _AppIconButtonVariant { ghost, tonal, outline }

/// Expressive Material 3 icon button supporting ghost, tonal, and outline variants.
class AppIconButton extends StatelessWidget {
  final Widget icon;
  final VoidCallback? onPressed;
  final bool enabled;
  final String? tooltip;
  final double? width;
  final double? height;
  final EdgeInsetsGeometry? padding;
  final _AppIconButtonVariant _variant;

  const AppIconButton.ghost({
    super.key,
    required this.icon,
    this.onPressed,
    this.enabled = true,
    this.tooltip,
    this.width,
    this.height,
    this.padding,
  }) : _variant = _AppIconButtonVariant.ghost;

  const AppIconButton.tonal({
    super.key,
    required this.icon,
    this.onPressed,
    this.enabled = true,
    this.tooltip,
    this.width,
    this.height,
    this.padding,
  }) : _variant = _AppIconButtonVariant.tonal;

  const AppIconButton.outline({
    super.key,
    required this.icon,
    this.onPressed,
    this.enabled = true,
    this.tooltip,
    this.width,
    this.height,
    this.padding,
  }) : _variant = _AppIconButtonVariant.outline;

  @override
  Widget build(BuildContext context) {
    final effectivePressed = enabled ? onPressed : null;
    final colors = Theme.of(context).colorScheme;
    final sizeConstraints = (width != null || height != null)
        ? BoxConstraints.tightFor(width: width ?? 40, height: height ?? 40)
        : const BoxConstraints(minWidth: 40, minHeight: 40);

    final style = IconButton.styleFrom(
      padding: padding ?? const EdgeInsets.all(6),
      minimumSize: Size(width ?? 36, height ?? 36),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );

    final Widget btn = switch (_variant) {
      _AppIconButtonVariant.ghost => IconButton(
          onPressed: effectivePressed,
          icon: icon,
          tooltip: tooltip,
          style: style,
          constraints: sizeConstraints,
        ),
      _AppIconButtonVariant.tonal => IconButton.filledTonal(
          onPressed: effectivePressed,
          icon: icon,
          tooltip: tooltip,
          style: style.copyWith(
            backgroundColor: WidgetStatePropertyAll(colors.primaryContainer),
            foregroundColor: WidgetStatePropertyAll(colors.onPrimaryContainer),
          ),
          constraints: sizeConstraints,
        ),
      _AppIconButtonVariant.outline => IconButton.outlined(
          onPressed: effectivePressed,
          icon: icon,
          tooltip: tooltip,
          style: style,
          constraints: sizeConstraints,
        ),
    };
    return btn;
  }
}

/// Filled rounded Material 3 text input with optional leading & trailing slots.
class AppInput extends StatelessWidget {
  final TextEditingController? controller;
  final FocusNode? focusNode;
  final Widget? placeholder;
  final Widget? leading;
  final Widget? trailing;
  final bool enabled;
  final bool readOnly;
  final bool obscureText;
  final bool autofocus;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final TextCapitalization textCapitalization;
  final List<TextInputFormatter>? inputFormatters;
  final int? maxLines;
  final int? minLines;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry? padding;

  const AppInput({
    super.key,
    this.controller,
    this.focusNode,
    this.placeholder,
    this.leading,
    this.trailing,
    this.enabled = true,
    this.readOnly = false,
    this.obscureText = false,
    this.autofocus = false,
    this.keyboardType,
    this.textInputAction,
    this.textCapitalization = TextCapitalization.none,
    this.inputFormatters,
    this.maxLines = 1,
    this.minLines,
    this.onChanged,
    this.onSubmitted,
    this.onTap,
    this.padding,
  });

  String? _extractHintText() {
    final p = placeholder;
    if (p is Text) return p.data;
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hintText = _extractHintText();
    return TextField(
      controller: controller,
      focusNode: focusNode,
      enabled: enabled,
      readOnly: readOnly,
      obscureText: obscureText,
      autofocus: autofocus,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      textCapitalization: textCapitalization,
      inputFormatters: inputFormatters,
      maxLines: obscureText ? 1 : maxLines,
      minLines: minLines,
      onChanged: onChanged,
      onSubmitted: onSubmitted ??
          ((maxLines == 1)
              ? (_) => FocusManager.instance.primaryFocus?.unfocus()
              : null),
      onTap: onTap,
      style: theme.textTheme.bodyMedium?.copyWith(
        color: enabled
            ? theme.colorScheme.onSurface
            : theme.colorScheme.onSurfaceVariant,
      ),
      decoration: InputDecoration(
        hintText: hintText,
        hint: hintText == null ? placeholder : null,
        contentPadding: padding,
        prefixIcon: leading != null
            ? Padding(
                padding: const EdgeInsets.only(left: 12, right: 8),
                child: leading,
              )
            : null,
        prefixIconConstraints: const BoxConstraints(minWidth: 36, minHeight: 36),
        suffixIcon: trailing != null
            ? Padding(
                padding: const EdgeInsets.only(right: 6),
                child: trailing,
              )
            : null,
        suffixIconConstraints: const BoxConstraints(minWidth: 36, minHeight: 36),
      ),
    );
  }
}

/// Material 3 Switch wrapper preserving clean styling and accessibility.
class AppSwitch extends StatelessWidget {
  final bool value;
  final ValueChanged<bool>? onChanged;
  final bool enabled;

  const AppSwitch({
    super.key,
    required this.value,
    required this.onChanged,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    return Switch(
      value: value,
      onChanged: enabled ? onChanged : null,
    );
  }
}

/// Material 3 Checkbox wrapper preserving clean tap target and optional label.
class AppCheckbox extends StatelessWidget {
  final bool value;
  final ValueChanged<bool>? onChanged;
  final bool enabled;
  final Widget? label;

  const AppCheckbox({
    super.key,
    required this.value,
    required this.onChanged,
    this.enabled = true,
    this.label,
  });

  @override
  Widget build(BuildContext context) {
    final cb = Checkbox(
      value: value,
      onChanged: enabled && onChanged != null
          ? (v) => onChanged!(v ?? false)
          : null,
      visualDensity: VisualDensity.compact,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
    );
    if (label == null) return cb;
    return InkWell(
      onTap: enabled && onChanged != null ? () => onChanged!(!value) : null,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            cb,
            const Gap(6),
            Flexible(child: label!),
          ],
        ),
      ),
    );
  }
}

enum _AppBadgeVariant { tonal, outline, secondary }

/// Expressive Material 3 pill badge for statuses, counts, and categories.
class AppBadge extends StatelessWidget {
  final Widget child;
  final Color? backgroundColor;
  final Color? foregroundColor;
  final _AppBadgeVariant _variant;

  const AppBadge({
    super.key,
    required this.child,
    this.backgroundColor,
    this.foregroundColor,
  }) : _variant = _AppBadgeVariant.tonal;

  const AppBadge.secondary({
    super.key,
    required this.child,
    this.backgroundColor,
    this.foregroundColor,
  }) : _variant = _AppBadgeVariant.secondary;

  const AppBadge.outline({
    super.key,
    required this.child,
    this.backgroundColor,
    this.foregroundColor,
  }) : _variant = _AppBadgeVariant.outline;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final Color bg = backgroundColor ??
        switch (_variant) {
          _AppBadgeVariant.tonal => colors.primaryContainer,
          _AppBadgeVariant.secondary => colors.surfaceContainer,
          _AppBadgeVariant.outline => Colors.transparent,
        };
    final Color fg = foregroundColor ??
        switch (_variant) {
          _AppBadgeVariant.tonal => colors.onPrimaryContainer,
          _AppBadgeVariant.secondary => colors.onSurfaceVariant,
          _AppBadgeVariant.outline => colors.onSurface,
        };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999.0),
        border: _variant == _AppBadgeVariant.outline
            ? Border.all(color: colors.outlineVariant)
            : null,
      ),
      child: DefaultTextStyle.merge(
        style: theme.textTheme.labelSmall?.copyWith(
          color: fg,
          fontWeight: FontWeight.w600,
        ),
        child: IconTheme(
          data: IconThemeData(color: fg, size: 14),
          child: child,
        ),
      ),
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
    final semantic = context.appColors;
    if (!isActive) {
      return AppBadge.secondary(child: Text(settledLabel));
    }
    return AppBadge(
      backgroundColor: semantic.greenContainer,
      foregroundColor: semantic.green,
      child: Text(activeLabel),
    );
  }
}

/// Material 3 Tooltip wrapper.
class AppTooltip extends StatelessWidget {
  final WidgetBuilder builder;
  final Widget child;

  const AppTooltip({
    super.key,
    required this.builder,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final built = builder(context);
    final msg = built is Text ? (built.data ?? '') : '';
    if (msg.isEmpty) return child;
    return Tooltip(message: msg, child: child);
  }
}

/// Tab descriptor for [AppTabs].
class AppTab<T> {
  final T value;
  final Widget child;
  final Widget? leading;
  final EdgeInsetsGeometry? padding;
  final Key? key;

  const AppTab({
    this.key,
    required this.value,
    required this.child,
    this.leading,
    this.padding,
  });
}

/// Expressive Material 3 pill segmented tab bar with smooth horizontal scroll on mobile.
class AppTabs<T> extends StatelessWidget {
  final T value;
  final List<AppTab<T>> tabs;
  final ValueChanged<T> onChanged;
  final bool scrollable;
  final EdgeInsetsGeometry? padding;

  const AppTabs({
    super.key,
    required this.value,
    required this.tabs,
    required this.onChanged,
    this.scrollable = false,
    this.padding,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final row = Row(
      mainAxisSize: scrollable ? MainAxisSize.min : MainAxisSize.max,
      children: [
        for (int i = 0; i < tabs.length; i++) ...[
          if (i > 0) const Gap(AppTokens.space6),
          Builder(
            builder: (ctx) {
              final tab = tabs[i];
              final selected = tab.value == value;
              final fg = selected
                  ? colors.onPrimaryContainer
                  : colors.onSurfaceVariant;
              final item = InkWell(
                key: tab.key,
                borderRadius: BorderRadius.circular(999),
                onTap: () => onChanged(tab.value),
                child: AnimatedContainer(
                  duration: AppTokens.durationShort,
                  padding: tab.padding ??
                      const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                  decoration: ShapeDecoration(
                    color: selected
                        ? colors.primaryContainer
                        : colors.surfaceContainer,
                    shape: const StadiumBorder(),
                  ),
                  child: DefaultTextStyle.merge(
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: fg,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    ),
                    child: IconTheme(
                      data: IconThemeData(color: fg, size: 16),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (tab.leading != null) ...[
                            tab.leading!,
                            const Gap(AppTokens.space6),
                          ],
                          Flexible(child: tab.child),
                        ],
                      ),
                    ),
                  ),
                ),
              );
              return scrollable ? item : Expanded(child: item);
            },
          ),
        ],
      ],
    );

    final padded = Padding(
      padding: padding ?? EdgeInsets.zero,
      child: scrollable
          ? SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: row,
            )
          : row,
    );
    return padded;
  }
}

/// Material 3 rounded Dialog / AlertDialog wrapper with Wrap-safe actions.
class AppDialog extends StatelessWidget {
  final Widget? title;
  final Widget? description;
  final Widget? child;
  final List<Widget> actions;
  final BoxConstraints? constraints;
  final bool isAlert;

  const AppDialog({
    super.key,
    this.title,
    this.description,
    this.child,
    this.actions = const [],
    this.constraints,
  }) : isAlert = false;

  const AppDialog.alert({
    super.key,
    this.title,
    this.description,
    this.child,
    this.actions = const [],
    this.constraints,
  }) : isAlert = true;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final maxW = constraints?.maxWidth ??
        (isAlert ? 460.0 : LayoutBreakpoints.maxDialogWidth);

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTokens.radius24),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: maxW,
          maxHeight: MediaQuery.sizeOf(context).height * 0.90,
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppTokens.space24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (title != null) ...[
                DefaultTextStyle.merge(
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                  child: title!,
                ),
                const Gap(AppTokens.space8),
              ],
              if (description != null) ...[
                DefaultTextStyle.merge(
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  child: description!,
                ),
                const Gap(AppTokens.space12),
              ],
              if (child != null)
                Flexible(child: child!),
              if (actions.isNotEmpty) ...[
                const Gap(AppTokens.space16),
                Wrap(
                  alignment: WrapAlignment.end,
                  spacing: AppTokens.space8,
                  runSpacing: AppTokens.space8,
                  children: actions,
                ),
              ],
            ],
          ),
        ),
      ),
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
    this.size = 40,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final bg = backgroundColor ?? colors.primaryContainer;
    final fg = foregroundColor ?? colors.onPrimaryContainer;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppTokens.radius8),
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
    final theme = Theme.of(context);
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
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    letterSpacing: 0.2,
                  ),
                ),
                if (subtitle != null) ...[
                  const Gap(2),
                  Text(
                    subtitle!,
                    style: theme.textTheme.bodySmall,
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

/// Clean labeled form field container with optional helper & validation error.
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
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final hasError = errorText != null && errorText!.trim().isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (label != null && label!.trim().isNotEmpty) ...[
          Text(
            label!,
            style: theme.textTheme.labelMedium?.copyWith(
              color: hasError ? colors.error : colors.onSurface,
            ),
          ),
          const Gap(6),
        ],
        child,
        if (hasError) ...[
          const Gap(4),
          Text(
            errorText!,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.error,
              fontWeight: FontWeight.w500,
            ),
          ),
        ] else if (helperText != null && helperText!.trim().isNotEmpty) ...[
          const Gap(4),
          Text(
            helperText!,
            style: theme.textTheme.bodySmall,
          ),
        ],
      ],
    );
  }
}

/// Clean Material 3 interactive row for lists, menus, and settings.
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
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final radius = BorderRadius.circular(AppTokens.radius12);
    return Material(
      color: selected ? colors.primaryContainer.withValues(alpha: 0.45) : Colors.transparent,
      borderRadius: radius,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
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
                        style: theme.textTheme.bodyLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: colors.onSurface,
                        ),
                        child: title,
                      ),
                      if (subtitle != null) ...[
                        const Gap(2),
                        DefaultTextStyle.merge(
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontSize: 13,
                            color: colors.onSurfaceVariant,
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

/// Accessible back button meeting >= 48px touch target guidelines.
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
    return AppIconButton.ghost(
      width: AppTokens.minTouchTarget,
      height: AppTokens.minTouchTarget,
      tooltip: tooltip,
      onPressed: onPressed ?? () => Navigator.of(context).maybePop(),
      icon: const Icon(AppIcons.arrowBack, size: AppTokens.iconSizeMedium),
    );
  }
}

/// Clean circular avatar pill using Material 3 tonal colors.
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
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final bg = backgroundColor ?? colors.primaryContainer;
    final fg = foregroundColor ?? colors.onPrimaryContainer;
    return Container(
      width: radius * 2,
      height: radius * 2,
      decoration: BoxDecoration(
        color: bg,
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: DefaultTextStyle.merge(
        style: theme.textTheme.titleSmall?.copyWith(
          color: fg,
          fontWeight: FontWeight.w700,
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
  final DialogRoute<T?> _route;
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

/// Opens a centered Material 3 dialog overlay and returns its handle for programmatic closing.
AppDialogHandle<T> openAppDialogOverlay<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
  bool useRootNavigator = true,
}) {
  final navigator = Navigator.of(context, rootNavigator: useRootNavigator);
  final route = DialogRoute<T?>(
    context: context,
    barrierDismissible: barrierDismissible,
    barrierColor: const Color(0x730F172A),
    builder: (dialogCtx) => builder(dialogCtx),
  );
  navigator.push<T?>(route);
  return AppDialogHandle<T>._(navigator, route);
}

/// Shows a centered Material 3 modal dialog.
Future<T?> showAppDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
  bool useRootNavigator = true,
}) {
  return showDialog<T>(
    context: context,
    barrierDismissible: barrierDismissible,
    useRootNavigator: useRootNavigator,
    barrierColor: const Color(0x730F172A),
    builder: builder,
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
    return showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      isDismissible: isDismissible,
      enableDrag: enableDrag,
      showDragHandle: true,
      sheetAnimationStyle: const AnimationStyle(
        duration: Duration(milliseconds: 240),
        reverseDuration: Duration(milliseconds: 180),
      ),
      backgroundColor: backgroundColor,
      barrierColor: const Color(0x730F172A),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppTokens.radius24),
        ),
      ),
      builder: (modalContext) {
        final maxH = MediaQuery.sizeOf(modalContext).height * 0.90;
        return ConstrainedBox(
          key: const Key('adaptive_modal_sheet_surface'),
          constraints: BoxConstraints(maxHeight: maxH),
          child: SafeArea(
            top: false,
            child: builder(modalContext),
          ),
        );
      },
    );
  } else {
    return showAppDialog<T>(
      context: context,
      barrierDismissible: isDismissible,
      builder: (dialogContext) {
        final maxH = MediaQuery.sizeOf(dialogContext).height * 0.90;
        final theme = Theme.of(dialogContext);
        final surfaceColor = backgroundColor ??
            theme.dialogTheme.backgroundColor ??
            theme.colorScheme.surfaceContainerLowest;
        return Dialog(
          backgroundColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: LayoutBreakpoints.maxDialogWidth,
              maxHeight: maxH,
            ),
            child: Material(
              key: const Key('adaptive_modal_dialog_surface'),
              color: surfaceColor,
              elevation: 6,
              clipBehavior: Clip.antiAlias,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppTokens.radius24),
              ),
              child: builder(dialogContext),
            ),
          ),
        );
      },
    );
  }
}

/// Displays a sleek floating Material 3 SnackBar toast notification.
void showAppToast(
  BuildContext context, {
  required String message,
  bool isError = false,
  Key? key,
  Duration duration = const Duration(seconds: 4),
}) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  final theme = Theme.of(context);
  final semantic = context.appColors;

  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      key: key,
      duration: duration,
      behavior: SnackBarBehavior.floating,
      backgroundColor: isError
          ? theme.colorScheme.errorContainer
          : theme.colorScheme.inverseSurface,
      content: Row(
        children: [
          Icon(
            isError ? AppIcons.errorOutline : AppIcons.check,
            size: AppTokens.iconSizeSmall,
            color: isError
                ? theme.colorScheme.onErrorContainer
                : semantic.green,
          ),
          const Gap(AppTokens.space8),
          Expanded(
            child: Text(
              message,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: isError
                    ? theme.colorScheme.onErrorContainer
                    : theme.colorScheme.onInverseSurface,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Opens native Material 3 calendar date picker dialog.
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

  return showDatePicker(
    context: context,
    initialDate: selected,
    firstDate: firstDay,
    lastDate: lastDay,
    cancelText: AppText.actionCancel,
    confirmText: 'Confirm',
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
  final String? subtitle;
  final String? badgeLabel;
  final Color? badgeBackgroundColor;
  final Color? badgeForegroundColor;
  final String? searchTerms;
  final bool enabled;

  const AppSelectOption({
    required this.value,
    required this.label,
    this.subtitle,
    this.badgeLabel,
    this.badgeBackgroundColor,
    this.badgeForegroundColor,
    this.searchTerms,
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

/// Native Material 3 overflow menu for AppBar / detail pane actions.
class AppOverflowMenu extends StatelessWidget {
  final Key? buttonKey;
  final List<AppOverflowItem> items;

  const AppOverflowMenu({
    super.key,
    this.buttonKey,
    required this.items,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return PopupMenuButton<int>(
      key: buttonKey,
      icon: const Icon(AppIcons.moreVert, size: AppTokens.iconSizeMedium),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTokens.radius12),
      ),
      onSelected: (index) => items[index].onPressed(),
      itemBuilder: (ctx) => [
        for (int i = 0; i < items.length; i++)
          PopupMenuItem<int>(
            key: items[i].key,
            value: i,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (items[i].icon != null) ...[
                  Icon(
                    items[i].icon,
                    size: 18,
                    color: items[i].destructive
                        ? colors.error
                        : colors.onSurfaceVariant,
                  ),
                  const Gap(AppTokens.space12),
                ],
                Flexible(
                  child: Text(
                    items[i].label,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: items[i].destructive
                          ? colors.error
                          : colors.onSurface,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Safe, modal-friendly Material 3 selector using an adaptive picker modal.
class AppSelect<T> extends StatelessWidget {
  final T? value;
  final List<AppSelectOption<T>> options;
  final String placeholder;
  final ValueChanged<T?>? onChanged;
  final bool enabled;
  final bool searchable;
  final String? searchHint;
  final FocusNode? focusNode;

  const AppSelect({
    super.key,
    required this.value,
    required this.options,
    required this.onChanged,
    this.placeholder = 'Select an option',
    this.enabled = true,
    this.searchable = false,
    this.searchHint,
    this.focusNode,
  });

  Future<void> _openPicker(BuildContext context) async {
    final enabledOptions = options.where((o) => o.enabled).toList();
    if (enabledOptions.isEmpty) return;

    final chosen = await showAdaptiveModal<T>(
      context: context,
      builder: (_) => _AppSelectPickerModal<T>(
        title: placeholder,
        selectedValue: value,
        options: enabledOptions,
        searchable: searchable,
        searchHint: searchHint ?? 'Search options',
      ),
    );

    if (chosen != null) {
      onChanged?.call(chosen);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isEnabled = enabled && onChanged != null;
    final isDark = theme.brightness == Brightness.dark;
    final selectedLabel = options
        .where((o) => o.value == value)
        .map((o) => o.label)
        .firstOrNull;

    return InkWell(
      focusNode: focusNode,
      onTap: isEnabled ? () => _openPicker(context) : null,
      borderRadius: BorderRadius.circular(14),
      child: InputDecorator(
        decoration: InputDecoration(
          enabled: isEnabled,
          fillColor: isDark
              ? colors.surfaceContainerHigh
              : colors.surfaceContainer,
          suffixIcon: Icon(
            AppIcons.chevronDown,
            size: AppTokens.iconSizeMedium,
            color: isEnabled
                ? colors.onSurfaceVariant
                : colors.onSurfaceVariant.withValues(alpha: 0.5),
          ),
        ),
        child: Text(
          selectedLabel ?? placeholder,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: selectedLabel == null
                ? colors.onSurfaceVariant
                : (isEnabled
                    ? colors.onSurface
                    : colors.onSurfaceVariant),
          ),
        ),
      ),
    );
  }
}

class _AppSelectPickerModal<T> extends StatefulWidget {
  final String title;
  final T? selectedValue;
  final List<AppSelectOption<T>> options;
  final bool searchable;
  final String searchHint;

  const _AppSelectPickerModal({
    required this.title,
    required this.selectedValue,
    required this.options,
    required this.searchable,
    required this.searchHint,
  });

  @override
  State<_AppSelectPickerModal<T>> createState() =>
      _AppSelectPickerModalState<T>();
}

class _AppSelectPickerModalState<T> extends State<_AppSelectPickerModal<T>> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<AppSelectOption<T>> _filteredOptions() {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return widget.options;
    return widget.options.where((opt) {
      return opt.label.toLowerCase().contains(q) ||
          (opt.subtitle?.toLowerCase().contains(q) ?? false) ||
          (opt.badgeLabel?.toLowerCase().contains(q) ?? false) ||
          (opt.searchTerms?.toLowerCase().contains(q) ?? false);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final filtered = _filteredOptions();
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppTokens.space24,
              AppTokens.space16,
              AppTokens.space24,
              AppTokens.space8,
            ),
            child: Text(
              widget.title,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          if (widget.searchable)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppTokens.space16,
                0,
                AppTokens.space16,
                AppTokens.space8,
              ),
              child: AppInput(
                key: const Key('select_picker_search_field'),
                controller: _searchController,
                placeholder: Text(widget.searchHint),
                leading: const Icon(
                  AppIcons.search,
                  size: AppTokens.iconSizeSmall,
                ),
                trailing: _query.isNotEmpty
                    ? ExcludeFocus(
                        child: AppIconButton.ghost(
                          width: 28,
                          height: 28,
                          padding: EdgeInsets.zero,
                          icon: const Icon(AppIcons.close, size: 16),
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _query = '');
                          },
                        ),
                      )
                    : null,
                onChanged: (v) => setState(() => _query = v),
              ),
            ),
          Flexible(
            child: filtered.isEmpty
                ? Padding(
                    padding: const EdgeInsets.all(AppTokens.space24),
                    child: Text(
                      'No matching options found.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  )
                : SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(
                      AppTokens.space16,
                      0,
                      AppTokens.space16,
                      AppTokens.space16,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final opt in filtered)
                          AppListTile(
                            selected: opt.value == widget.selectedValue,
                            title: opt.badgeLabel == null
                                ? Text(opt.label)
                                : Row(
                                    children: [
                                      Expanded(child: Text(opt.label)),
                                      const Gap(AppTokens.space8),
                                      AppBadge(
                                        backgroundColor:
                                            opt.badgeBackgroundColor,
                                        foregroundColor:
                                            opt.badgeForegroundColor,
                                        child: Text(opt.badgeLabel!),
                                      ),
                                    ],
                                  ),
                            subtitle: opt.subtitle != null
                                ? Text(opt.subtitle!)
                                : null,
                            trailing: opt.value == widget.selectedValue
                                ? Icon(
                                    AppIcons.check,
                                    size: 18,
                                    color: colors.primary,
                                  )
                                : null,
                            onTap: () => closeAppModal<T>(context, opt.value),
                          ),
                      ],
                    ),
                  ),
          ),
        ],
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
    return AppDialog.alert(
      title: Text(widget.title),
      actions: [
        AppButton.ghost(
          onPressed: () => closeAppModal<bool>(context, false),
          child: const Text(AppText.actionCancel),
        ),
        AppButton.destructive(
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
              child: AppInput(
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

/// Central branded Money Lending emblem sourced from [AppTokens.brandLogoAsset].
class AppBrandLogo extends StatelessWidget {
  final double size;
  final BorderRadius? borderRadius;

  const AppBrandLogo({
    super.key,
    this.size = 36,
    this.borderRadius,
  });

  @override
  Widget build(BuildContext context) {
    final radius = borderRadius ?? BorderRadius.circular(size * 0.26);
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: radius,
        border: Border.all(
          color: colors.outlineVariant.withValues(alpha: 0.45),
          width: 0.75,
        ),
      ),
      child: Image.asset(
        AppTokens.brandLogoAsset,
        width: size,
        height: size,
        fit: BoxFit.cover,
        filterQuality: FilterQuality.medium,
        errorBuilder: (_, _, _) => AppIconBadge(
          icon: AppIcons.lenders,
          size: size,
        ),
      ),
    );
  }
}

/// Friendly Material 3 Expressive empty state with tonal icon, headline, optional subtitle, and CTA.
class AppEmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? action;
  final EdgeInsetsGeometry padding;

  const AppEmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.action,
    this.padding = const EdgeInsets.all(AppTokens.space24),
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Center(
      child: Padding(
        padding: padding,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: colors.primaryContainer.withValues(alpha: 0.6),
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Icon(
                  icon,
                  size: 30,
                  color: colors.onPrimaryContainer,
                ),
              ),
              const Gap(AppTokens.space16),
              Text(
                title,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (subtitle != null && subtitle!.isNotEmpty) ...[
                const Gap(AppTokens.space6),
                Text(
                  subtitle!,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
              if (action != null) ...[
                const Gap(AppTokens.space16),
                action!,
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Compact fintech metric cell pairing a muted label with a bold tabular-figure value.
class AppMetricCell extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;
  final CrossAxisAlignment alignment;

  const AppMetricCell({
    super.key,
    required this.label,
    required this.value,
    this.valueColor,
    this.alignment = CrossAxisAlignment.start,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: alignment,
      children: [
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
        const Gap(2),
        Text(
          value,
          style: theme.textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w700,
            color: valueColor ?? colors.onSurface,
            fontFeatures: AppTokens.tabularFigures,
          ),
        ),
      ],
    );
  }
}

// ============================================================================
// GLASSMORPHISM & MODERN READABILITY PRIMITIVES
// ============================================================================

/// Places soft ambient saffron & slate radial glows over the clean canvas so
/// frosted glass cards and sticky bars refract subtle depth behind text.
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
/// and ambient shadow) safe across all Impeller GLES & desktop GPUs.
class AppGlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final BorderRadius? borderRadius;
  final Color? tintColor;
  final Color? borderColor;
  final VoidCallback? onTap;
  final double blurSigma;

  const AppGlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppTokens.space16),
    this.borderRadius,
    this.tintColor,
    this.borderColor,
    this.onTap,
    this.blurSigma = 16.0,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final radius = borderRadius ?? BorderRadius.circular(AppTokens.radius16);

    final Color baseFill = tintColor ??
        (isDark
            ? AppTokens.cardDarkElevated
            : Colors.white);
    final Color secondaryFill = tintColor != null
        ? Color.alphaBlend(
            tintColor!.withValues(alpha: isDark ? 0.25 : 0.45),
            isDark ? AppTokens.cardDark : Colors.white,
          )
        : (isDark
            ? AppTokens.cardDark
            : colors.surfaceContainerLow);
    final Color resolvedBorder = borderColor ??
        (isDark
            ? Colors.white.withValues(alpha: 0.14)
            : colors.outlineVariant);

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
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [baseFill, secondaryFill],
        ),
        border: Border.all(color: resolvedBorder, width: 1),
        boxShadow: isDark ? AppTokens.cardShadowsDark : AppTokens.cardShadows,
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
    final colors = theme.colorScheme;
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
        color: isDark ? colors.surfaceContainerLow : Colors.white,
        border: border,
        boxShadow: boxShadow,
      ),
      child: content,
    );
  }
}

/// Compact plain-English badge with optional icon for directional/status cues.
class AppFlowPill extends StatelessWidget {
  final String label;
  final IconData? icon;
  final Color backgroundColor;
  final Color foregroundColor;

  const AppFlowPill({
    super.key,
    required this.label,
    this.icon,
    required this.backgroundColor,
    required this.foregroundColor,
  });

  @override
  Widget build(BuildContext context) {
    return AppBadge(
      backgroundColor: backgroundColor,
      foregroundColor: foregroundColor,
      child: Text.rich(
        TextSpan(
          children: [
            if (icon != null)
              WidgetSpan(
                alignment: PlaceholderAlignment.middle,
                child: Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: Icon(icon, size: 12, color: foregroundColor),
                ),
              ),
            TextSpan(text: label),
          ],
        ),
        softWrap: true,
      ),
    );
  }
}

/// Responsive metric grid rendering 2 tiles per row on regular widths and
/// collapsing cleanly to 1 column on tight viewports or >= 1.5x text scale.
class AppKpiTileData {
  final String label;
  final String value;
  final Color? valueColor;
  final Key? tileKey;

  const AppKpiTileData({
    required this.label,
    required this.value,
    this.valueColor,
    this.tileKey,
  });
}

class AppKpiGrid extends StatelessWidget {
  final List<AppKpiTileData> items;
  final double spacing;

  const AppKpiGrid({
    super.key,
    required this.items,
    this.spacing = AppTokens.space8,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final singleCol = items.length <= 1 || screenWidth < 340 || textScale >= 1.55;

    Widget buildTile(AppKpiTileData item) {
      return Container(
        key: item.tileKey,
        width: double.infinity,
        padding: const EdgeInsets.symmetric(
          horizontal: AppTokens.space12,
          vertical: AppTokens.space12,
        ),
        decoration: BoxDecoration(
          color: colors.surfaceContainerLow,
          borderRadius: BorderRadius.circular(AppTokens.radius12),
          border: Border.all(
            color: colors.outlineVariant.withValues(alpha: 0.75),
          ),
        ),
        child: AppMetricCell(
          label: item.label,
          value: item.value,
          valueColor: item.valueColor,
        ),
      );
    }

    if (singleCol) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (int i = 0; i < items.length; i++) ...[
            if (i > 0) Gap(spacing),
            buildTile(items[i]),
          ],
        ],
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (int i = 0; i < items.length; i += 2) ...[
          if (i > 0) Gap(spacing),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: buildTile(items[i])),
              if (i + 1 < items.length) ...[
                Gap(spacing),
                Expanded(child: buildTile(items[i + 1])),
              ] else
                const Spacer(),
            ],
          ),
        ],
      ],
    );
  }
}

/// Pure-GPU horizontal slide + fade route transition (zero offscreen snapshotting).
class AppSlideFadePageTransitionsBuilder extends PageTransitionsBuilder {
  const AppSlideFadePageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return buildSmoothRouteTransition(
      context,
      animation,
      secondaryAnimation,
      child,
    );
  }
}

final Animatable<Offset> _smoothSlideTween = Tween<Offset>(
  begin: const Offset(0.06, 0.0),
  end: Offset.zero,
).chain(CurveTween(curve: Curves.easeOutCubic));

final Animatable<double> _smoothFadeTween = Tween<double>(
  begin: 0.0,
  end: 1.0,
).chain(CurveTween(curve: Curves.easeOut));

/// Shared GPU slide + fade transition builder for routes and pages.
Widget buildSmoothRouteTransition(
  BuildContext context,
  Animation<double> animation,
  Animation<double> secondaryAnimation,
  Widget child,
) {
  return SlideTransition(
    position: animation.drive(_smoothSlideTween),
    child: FadeTransition(
      opacity: animation.drive(_smoothFadeTween),
      child: child,
    ),
  );
}
