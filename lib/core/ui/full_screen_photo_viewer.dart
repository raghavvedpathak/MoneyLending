import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/photo_store.dart';
import 'app_text.dart';
import 'app_ui.dart';

/// Full-screen pinch/pan and multi-photo swipe viewer for item & borrower photos
/// (Step 1, Step 6.2, D57). Pure `core/ui` widget — zero `core/data` or `platform` imports.
class FullScreenPhotoViewer extends ConsumerStatefulWidget {
  FullScreenPhotoViewer({
    super.key,
    required this.photoStore,
    String? relativePath,
    List<String>? relativePaths,
    this.initialIndex = 0,
    this.title = 'Collateral Photo',
    this.isLocked = false,
    this.lockedProvider,
    this.onEnforceSecure,
  })  : relativePaths = relativePaths ??
            (relativePath != null && relativePath.isNotEmpty
                ? [relativePath]
                : const []),
        assert(
          (relativePaths != null && relativePaths.isNotEmpty) ||
              (relativePath != null && relativePath.isNotEmpty),
        );

  final PhotoStore photoStore;
  final List<String> relativePaths;
  final int initialIndex;
  final String title;
  final bool isLocked;
  final Provider<bool>? lockedProvider;
  final VoidCallback? onEnforceSecure;

  static Future<void> show(
    BuildContext context, {
    required PhotoStore photoStore,
    String? relativePath,
    List<String>? relativePaths,
    int initialIndex = 0,
    String title = 'Collateral Photo',
    bool isLocked = false,
    Provider<bool>? lockedProvider,
    VoidCallback? onEnforceSecure,
  }) {
    final paths = relativePaths ??
        (relativePath != null && relativePath.isNotEmpty
            ? [relativePath]
            : const <String>[]);
    return Navigator.of(context, rootNavigator: true).push<void>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => FullScreenPhotoViewer(
          photoStore: photoStore,
          relativePaths: paths,
          initialIndex: initialIndex,
          title: title,
          isLocked: isLocked,
          lockedProvider: lockedProvider,
          onEnforceSecure: onEnforceSecure,
        ),
      ),
    );
  }

  @override
  ConsumerState<FullScreenPhotoViewer> createState() =>
      _FullScreenPhotoViewerState();
}

class _FullScreenPhotoViewerState extends ConsumerState<FullScreenPhotoViewer> {
  late final PageController _pageController;
  late int _currentIndex;

  @override
  void initState() {
    super.initState();
    final safeInitial =
        widget.initialIndex.clamp(0, widget.relativePaths.length - 1);
    _currentIndex = safeInitial;
    _pageController = PageController(initialPage: safeInitial);
    widget.onEnforceSecure?.call();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final locked = widget.isLocked ||
        (widget.lockedProvider != null && ref.watch(widget.lockedProvider!));
    final total = widget.relativePaths.length;
    final headerTitle = total > 1
        ? '${widget.title} (${_currentIndex + 1}/$total)'
        : widget.title;

    return AppShortcuts(
      onClose: () => Navigator.of(context).maybePop(),
      child: ColoredBox(
        color: AppTokens.mediaBackdrop,
        child: Scaffold(
          backgroundColor: AppTokens.mediaBackdrop,
          appBar: AppBar(
            backgroundColor: AppTokens.mediaBackdrop,
            leading: AppIconButton.ghost(
              icon: const Icon(
                AppIcons.close,
                color: AppTokens.mediaForeground,
              ),
              onPressed: () => Navigator.of(context).pop(),
            ),
            title: Text(
              headerTitle,
              style: theme.textTheme.titleMedium?.copyWith(
                color: AppTokens.mediaForeground,
              ),
            ),
          ),
          body: ColoredBox(
            color: AppTokens.mediaBackdrop,
            child: SafeArea(
              child: locked
                  ? Center(
                      key: const Key('photo_viewer_locked_view'),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            AppIcons.lock,
                            color: AppTokens.mediaForegroundMuted,
                            size: 56,
                          ),
                          const Gap(AppTokens.space12),
                          Text(
                            AppText.photoViewerLockedMessage,
                            style: theme.textTheme.bodyLarge?.copyWith(
                              color: AppTokens.mediaForegroundMuted,
                            ),
                          ),
                        ],
                      ),
                    )
                  : PageView.builder(
                      key: const Key('full_screen_photo_pageview'),
                      controller: _pageController,
                      itemCount: total,
                      onPageChanged: (index) {
                        setState(() => _currentIndex = index);
                      },
                      itemBuilder: (context, index) {
                        final fullFile = File(
                          widget.photoStore
                              .resolveFullPath(widget.relativePaths[index]),
                        );
                        return RepaintBoundary(
                          child: Center(
                            child: InteractiveViewer(
                              minScale: 0.5,
                              maxScale: 4,
                              child: Image.file(
                                fullFile,
                                fit: BoxFit.contain,
                                filterQuality: FilterQuality.high,
                                errorBuilder: (_, _, _) => Column(
                                  key: const Key('photo_viewer_error_placeholder'),
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      AppIcons.photo,
                                      color: AppTokens.mediaForegroundSubtle,
                                      size: 64,
                                    ),
                                    const Gap(AppTokens.space12),
                                    Text(
                                      AppText.photoCannotBeShown,
                                      style: theme.textTheme.bodyMedium?.copyWith(
                                        color: AppTokens.mediaForegroundMuted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
