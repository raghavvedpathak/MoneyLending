import 'package:flutter/services.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart';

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
  static const double radius8 = 8.0;
  static const double radius12 = 12.0;
  static const double radius16 = 16.0;
  static const double radius24 = 24.0;

  // Elevations (Clean bordered hierarchy)
  static const double elevation0 = 0.0;
  static const double elevation1 = 0.0;
  static const double elevation2 = 1.0;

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

  // Primary Financial Palette (Modern Crisp Slate + Royal Indigo + Gold)
  static const Color primaryNavy = Color(0xFF0F172A);
  static const Color primaryNavyLight = Color(0xFF1E3A8A);
  static const Color primaryTint = Color(0xFFEFF6FF);
  static const Color accentGold = Color(0xFFB45309);
  static const Color accentGoldLight = Color(0xFFFEF3C7);
  static const Color surfaceLight = Color(0xFFF4F6FA);
  static const Color surfaceWhite = Color(0xFFFFFFFF);
  static const Color surfaceSubtle = Color(0xFFF8FAFC);
  static const Color borderSubtle = Color(0xFFE2E8F0);
  static const Color borderStrong = Color(0xFFCBD5E1);
  static const Color textPrimary = Color(0xFF0F172A);
  static const Color textMuted = Color(0xFF64748B);

  // Dark Surface Palette
  static const Color surfaceDark = Color(0xFF0B1120);
  static const Color cardDark = Color(0xFF1E293B);
  static const Color borderDark = Color(0xFF334155);
  static const Color textMutedDark = Color(0xFF94A3B8);

  // Semantic Colors
  static const Color semanticGreen = Color(0xFF15803D);
  static const Color semanticGreenContainer = Color(0xFFDCFCE7);
  static const Color semanticRed = Color(0xFFB91C1C);
  static const Color semanticRedContainer = Color(0xFFFEE2E2);
  static const Color semanticYellow = Color(0xFFB45309);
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
  static const IconData dashboardFilled = LucideIcons.layoutDashboard;
  static const IconData ledger = LucideIcons.receiptText;
  static const IconData ledgerFilled = LucideIcons.receiptText;
  static const IconData borrowers = LucideIcons.users;
  static const IconData borrowersFilled = LucideIcons.users;
  static const IconData lenders = LucideIcons.landmark;
  static const IconData lendersFilled = LucideIcons.landmark;
  static const IconData reports = LucideIcons.chartColumn;
  static const IconData reportsFilled = LucideIcons.chartColumn;
  static const IconData settings = LucideIcons.settings;
  static const IconData settingsFilled = LucideIcons.settings;
  static const IconData add = LucideIcons.plus;
  static const IconData calendar = LucideIcons.calendar;
  static const IconData search = LucideIcons.search;
  static const IconData filter = LucideIcons.slidersHorizontal;
  static const IconData close = LucideIcons.x;
  static const IconData check = LucideIcons.check;
  static const IconData delete = LucideIcons.trash2;
  static const IconData edit = LucideIcons.squarePen;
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
  static const IconData fingerprint = LucideIcons.fingerprint;
  static const IconData visibility = LucideIcons.eye;
  static const IconData visibilityOff = LucideIcons.eyeOff;
  static const IconData security = LucideIcons.shield;
  static const IconData moreVert = LucideIcons.ellipsisVertical;
  static const IconData chevronDown = LucideIcons.chevronDown;
}

// ============================================================================
// THEME (Central shadcn_flutter ThemeData definitions)
// ============================================================================

abstract final class AppTheme {
  static const TextStyle _sansBase = TextStyle(
    fontFamily: AppTokens.fontSans,
    fontFamilyFallback: AppTokens.fontFallbacks,
    fontFeatures: AppTokens.tabularFigures,
  );

  static const ColorScheme _lightColorScheme = ColorScheme(
    brightness: Brightness.light,
    background: AppTokens.surfaceSubtle,
    foreground: AppTokens.textPrimary,
    card: AppTokens.surfaceWhite,
    cardForeground: AppTokens.textPrimary,
    popover: AppTokens.surfaceWhite,
    popoverForeground: AppTokens.textPrimary,
    primary: AppTokens.primaryNavy,
    primaryForeground: AppTokens.surfaceWhite,
    secondary: Color(0xFFF1F5F9),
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
    chart1: AppTokens.primaryNavyLight,
    chart2: AppTokens.semanticGreen,
    chart3: AppTokens.accentGold,
    chart4: AppTokens.semanticRed,
    chart5: Color(0xFF475569),
  );

  static const ColorScheme _darkColorScheme = ColorScheme(
    brightness: Brightness.dark,
    background: AppTokens.surfaceDark,
    foreground: Color(0xFFF8FAFC),
    card: AppTokens.cardDark,
    cardForeground: Color(0xFFF8FAFC),
    popover: AppTokens.cardDark,
    popoverForeground: Color(0xFFF8FAFC),
    primary: Color(0xFFF8FAFC),
    primaryForeground: AppTokens.primaryNavy,
    secondary: Color(0xFF1E293B),
    secondaryForeground: Color(0xFFF8FAFC),
    muted: Color(0xFF1E293B),
    mutedForeground: AppTokens.textMutedDark,
    accent: Color(0xFF1E293B),
    accentForeground: Color(0xFFF8FAFC),
    destructive: Color(0xFF991B1B),
    destructiveForeground: Color(0xFFF8FAFC),
    border: AppTokens.borderDark,
    input: AppTokens.borderDark,
    ring: Color(0xFFCBD5E1),
    chart1: Color(0xFF3B82F6),
    chart2: Color(0xFF10B981),
    chart3: Color(0xFFF59E0B),
    chart4: Color(0xFFEF4444),
    chart5: Color(0xFF94A3B8),
  );

  static ThemeData get lightTheme {
    return ThemeData(
      colorScheme: _lightColorScheme,
      radius: 0.7,
      scaling: 1.0,
      typography: const Typography.geist(
        sans: _sansBase,
        mono: TextStyle(
          fontFamily: AppTokens.fontSans,
          fontFamilyFallback: AppTokens.fontFallbacks,
          fontFeatures: AppTokens.tabularFigures,
        ),
      ),
    );
  }

  static ThemeData get darkTheme {
    return ThemeData.dark(
      colorScheme: _darkColorScheme,
      radius: 0.7,
      scaling: 1.0,
      typography: const Typography.geist(
        sans: _sansBase,
        mono: TextStyle(
          fontFamily: AppTokens.fontSans,
          fontFamilyFallback: AppTokens.fontFallbacks,
          fontFeatures: AppTokens.tabularFigures,
        ),
      ),
    );
  }
}

// ============================================================================
// SHARED UI BUILDING BLOCKS
// ============================================================================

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
    final bg = backgroundColor ?? AppTokens.primaryTint;
    final fg = foregroundColor ?? AppTokens.primaryNavy;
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
                  style: theme.typography.small.copyWith(
                    color: theme.colorScheme.mutedForeground,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.3,
                  ),
                ),
                if (subtitle != null) ...[
                  const Gap(2),
                  Text(
                    subtitle!,
                    style: theme.typography.xSmall.copyWith(
                      color: theme.colorScheme.mutedForeground,
                    ),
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
    final theme = Theme.of(context);
    final hasError = errorText != null && errorText!.trim().isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (label != null && label!.trim().isNotEmpty) ...[
          Text(
            label!,
            style: theme.typography.small.copyWith(
              fontWeight: FontWeight.w500,
              color: hasError
                  ? AppTokens.semanticRed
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
            style: theme.typography.xSmall.copyWith(
              color: AppTokens.semanticRed,
              fontWeight: FontWeight.w500,
            ),
          ),
        ] else if (helperText != null && helperText!.trim().isNotEmpty) ...[
          const Gap(4),
          Text(
            helperText!,
            style: theme.typography.xSmall.copyWith(
              color: theme.colorScheme.mutedForeground,
            ),
          ),
        ],
      ],
    );
  }
}

/// Clean interactive row for lists, menus, and settings without Material ListTile chrome.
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
    final bg = selected
        ? theme.colorScheme.accent
        : Colors.transparent;
    return Clickable(
      onPressed: onTap,
      enabled: onTap != null,
      mouseCursor: onTap != null
          ? const WidgetStatePropertyAll(SystemMouseCursors.click)
          : const WidgetStatePropertyAll(SystemMouseCursors.basic),
      decoration: WidgetStatePropertyAll(
        BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(AppTokens.radius12),
        ),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Padding(
          padding: padding ??
              const EdgeInsets.symmetric(
                horizontal: AppTokens.space12,
                vertical: AppTokens.space8,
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
                      style: theme.typography.base.copyWith(
                        fontWeight: FontWeight.w500,
                        color: theme.colorScheme.foreground,
                      ),
                      child: title,
                    ),
                    if (subtitle != null) ...[
                      const Gap(2),
                      DefaultTextStyle.merge(
                        style: theme.typography.small.copyWith(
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
    );
  }
}

/// Standard ghost back button for stacked headers / AppBars.
class AppBackButton extends StatelessWidget {
  final VoidCallback? onPressed;

  const AppBackButton({super.key, this.onPressed});

  @override
  Widget build(BuildContext context) {
    return IconButton.ghost(
      onPressed: onPressed ?? () => Navigator.of(context).maybePop(),
      icon: const Icon(AppIcons.arrowBack),
    );
  }
}

/// Clean circular avatar for party initials or icons without Material CircleAvatar.
class AppCircleAvatar extends StatelessWidget {
  final double radius;
  final Widget child;
  final Color? backgroundColor;
  final Color? foregroundColor;

  const AppCircleAvatar({
    super.key,
    this.radius = 20,
    required this.child,
    this.backgroundColor,
    this.foregroundColor,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bg = backgroundColor ?? theme.colorScheme.secondary;
    final fg = foregroundColor ?? theme.colorScheme.secondaryForeground;
    return Container(
      width: radius * 2,
      height: radius * 2,
      decoration: BoxDecoration(
        color: bg,
        shape: BoxShape.circle,
        border: Border.all(color: theme.colorScheme.border),
      ),
      alignment: Alignment.center,
      child: DefaultTextStyle.merge(
        style: theme.typography.small.copyWith(
          color: fg,
          fontWeight: FontWeight.w600,
        ),
        child: IconTheme.merge(
          data: IconThemeData(color: fg, size: radius),
          child: child,
        ),
      ),
    );
  }
}

class ContentFrame extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final double maxWidth;

  const ContentFrame({
    super.key,
    required this.child,
    this.padding,
    this.maxWidth = LayoutBreakpoints.maxContentWidth,
  });

  @override
  Widget build(BuildContext context) {
    Widget content = Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    );

    if (padding != null) {
      content = Padding(padding: padding!, child: content);
    }

    return content;
  }
}

// ============================================================================
// OVERLAYS, DIALOGS, TOASTS & DATE PICKER
// ============================================================================

/// Opens a centered modal dialog and returns its [OverlayCompleter] so callers
/// (e.g. progress dialogs) can close the dialog deterministically.
OverlayCompleter<T?> openAppDialogOverlay<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
  bool useRootNavigator = true,
}) {
  return const DialogOverlayHandler().show<T?>(
    context: context,
    alignment: Alignment.center,
    barrierDismissable: barrierDismissible,
    rootOverlay: useRootNavigator,
    overlayBarrier: const OverlayBarrier(
      barrierColor: Color.fromRGBO(0, 0, 0, 0.55),
    ),
    builder: builder,
  );
}

/// Shows a centered modal dialog via shadcn_flutter's [DialogConfiguration].
Future<T?> showAppDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
  bool useRootNavigator = true,
}) {
  return openAppDialogOverlay<T>(
    context: context,
    builder: builder,
    barrierDismissible: barrierDismissible,
    useRootNavigator: useRootNavigator,
  ).future;
}

/// Closes the currently open adaptive modal/dialog/sheet with an optional result.
Future<void> closeAppModal<T>(BuildContext context, [T? result]) async {
  final completer = Data.maybeFind<OverlayCompleter>(context);
  if (completer != null) {
    await completer.closeWithResult<T>(result);
    return;
  }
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
    return openSheetOverlay<T>(
      context: context,
      position: OverlayPosition.bottom,
      barrierDismissible: isDismissible,
      draggable: enableDrag,
      builder: (modalContext) {
        final theme = Theme.of(modalContext);
        return Container(
          key: const Key('adaptive_modal_sheet_surface'),
          decoration: BoxDecoration(
            color: backgroundColor ?? theme.colorScheme.card,
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(AppTokens.radius24),
            ),
            border: Border(
              top: BorderSide(color: theme.colorScheme.border),
            ),
          ),
          child: SafeArea(
            child: Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.viewInsetsOf(modalContext).bottom,
              ),
              child: builder(modalContext),
            ),
          ),
        );
      },
    ).future;
  } else {
    return showAppDialog<T>(
      context: context,
      barrierDismissible: isDismissible,
      builder: (dialogContext) {
        final theme = Theme.of(dialogContext);
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: LayoutBreakpoints.maxDialogWidth,
            ),
            child: SurfaceCard(
              key: const Key('adaptive_modal_dialog_surface'),
              filled: true,
              fillColor: backgroundColor ?? theme.colorScheme.card,
              padding: EdgeInsets.zero,
              borderRadius: BorderRadius.circular(AppTokens.radius16),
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

/// Displays a sleek shadcn toast notification at the bottom-center of the screen.
void showAppToast(
  BuildContext context, {
  required String message,
  bool isError = false,
  Key? key,
  Duration duration = const Duration(seconds: 4),
}) {
  showToast(
    context: context,
    location: ToastLocation.bottomCenter,
    showDuration: duration,
    builder: (toastContext, overlay) {
      final theme = Theme.of(toastContext);
      return SurfaceCard(
        key: key,
        filled: true,
        fillColor:
            isError ? AppTokens.semanticRedContainer : theme.colorScheme.card,
        borderColor: isError ? AppTokens.semanticRed : theme.colorScheme.border,
        padding: const EdgeInsets.symmetric(
          horizontal: AppTokens.space16,
          vertical: AppTokens.space12,
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                isError ? AppIcons.errorOutline : AppIcons.check,
                size: AppTokens.iconSizeSmall,
                color:
                    isError ? AppTokens.semanticRed : AppTokens.semanticGreen,
              ),
              const Gap(AppTokens.space8),
              Flexible(
                child: Text(
                  message,
                  style: theme.typography.small.copyWith(
                    color: isError
                        ? AppTokens.semanticRed
                        : theme.colorScheme.foreground,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              const Gap(AppTokens.space8),
              IconButton.ghost(
                density: ButtonDensity.iconDense,
                icon: const Icon(AppIcons.close, size: 16),
                onPressed: overlay.close,
              ),
            ],
          ),
        ),
      );
    },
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
          return AlertDialog(
            title: const Text('Select date'),
            content: SingleChildScrollView(
              child: DatePickerDialog(
                initialViewType: CalendarViewType.date,
                selectionMode: CalendarSelectionMode.single,
                initialView: CalendarView(selected.year, selected.month),
                initialValue: CalendarValue.single(selected),
                stateBuilder: (date) {
                  final d = DateTime(date.year, date.month, date.day);
                  if (d.isBefore(firstDay) || d.isAfter(lastDay)) {
                    return DateState.disabled;
                  }
                  return DateState.enabled;
                },
                onChanged: (val) {
                  if (val is SingleCalendarValue) {
                    setState(() => selected = val.date);
                  }
                },
              ),
            ),
            actions: [
              GhostButton(
                onPressed: () => closeAppModal<DateTime?>(ctx),
                child: const Text('Cancel'),
              ),
              PrimaryButton(
                onPressed: () => closeAppModal<DateTime?>(ctx, selected),
                child: const Text('Confirm'),
              ),
            ],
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

/// Safe, modal-friendly dropdown selector built on a non-drawer popover overlay.
///
/// Works identically across Android & Windows inside bottom sheets, dialogs, and
/// scaffolds without triggering [DrawerOverlay] ancestor capture errors.
class AppSelect<T> extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    AppSelectOption<T>? selected;
    for (final opt in options) {
      if (opt.value == value) {
        selected = opt;
        break;
      }
    }

    final isEnabled = enabled && onChanged != null;

    return Builder(
      builder: (triggerCtx) => OutlineButton(
        focusNode: focusNode,
        enabled: isEnabled,
        onPressed: isEnabled
            ? () {
                showOverlay<void>(
                  triggerCtx,
                  PopoverConfiguration<void>(
                    alignment: Alignment.topLeft,
                    anchorAlignment: Alignment.bottomLeft,
                    offset: const Offset(0, 4),
                    widthConstraint: PopoverConstraint.anchorFixedSize,
                    follow: false,
                    handler: const PopoverOverlayHandler(),
                    builder: (popupCtx) {
                      final popTheme = Theme.of(popupCtx);
                      return SurfaceCard(
                        filled: true,
                        fillColor: popTheme.colorScheme.popover,
                        borderColor: popTheme.colorScheme.border,
                        padding: const EdgeInsets.all(AppTokens.space4),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxHeight: 280),
                          child: SingleChildScrollView(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                for (final option in options)
                                  GhostButton(
                                    enabled: option.enabled,
                                    alignment: Alignment.centerLeft,
                                    onPressed: option.enabled
                                        ? () {
                                            closeOverlay(popupCtx);
                                            onChanged?.call(option.value);
                                          }
                                        : null,
                                    trailing: option.value == value
                                        ? const Icon(AppIcons.check, size: 14)
                                        : null,
                                    child: Text(
                                      option.label,
                                      overflow: TextOverflow.ellipsis,
                                      style: option.value == value
                                          ? popTheme.typography.small.copyWith(
                                              fontWeight: FontWeight.w600,
                                            )
                                          : popTheme.typography.small,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                  adaptive: false,
                );
              }
            : null,
        trailing: const Icon(
          AppIcons.chevronDown,
          size: AppTokens.iconSizeSmall,
        ),
        child: Align(
          alignment: Alignment.centerLeft,
          child: Text(
            selected?.label ?? placeholder,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: selected == null
                ? theme.typography.small.copyWith(
                    color: theme.colorScheme.mutedForeground,
                  )
                : theme.typography.small,
          ),
        ),
      ),
    );
  }
}
