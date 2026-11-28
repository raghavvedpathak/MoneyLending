import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart';

import '../../../core/data/providers/repository_providers.dart';
import '../../../core/platform/platform_providers.dart';
import '../../../core/ui/app_ui.dart';

/// Full-screen pinch/pan and multi-photo swipe viewer for item & borrower photos (§Step 6.2).
///
/// Honours app lock and Android `FLAG_SECURE` screenshot/Recents preview blocking.
class FullScreenPhotoViewer extends ConsumerStatefulWidget {
  final List<String> relativePaths;
  final int initialIndex;
  final String title;

  FullScreenPhotoViewer({
    super.key,
    String? relativePath,
    List<String>? relativePaths,
    this.initialIndex = 0,
    this.title = 'Collateral Photo',
  })  : relativePaths = relativePaths ??
            (relativePath != null && relativePath.isNotEmpty
                ? [relativePath]
                : const []),
        assert(
          (relativePaths != null && relativePaths.isNotEmpty) ||
              (relativePath != null && relativePath.isNotEmpty),
        );

  static Future<void> show(
    BuildContext context, {
    String? relativePath,
    List<String>? relativePaths,
    int initialIndex = 0,
    String title = 'Collateral Photo',
  }) {
    final paths = relativePaths ??
        (relativePath != null && relativePath.isNotEmpty
            ? [relativePath]
            : const <String>[]);
    return Navigator.of(context, rootNavigator: true).push<void>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => FullScreenPhotoViewer(
          relativePaths: paths,
          initialIndex: initialIndex,
          title: title,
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
    _enforceSecurityIfLocked();
  }

  void _enforceSecurityIfLocked() {
    final settings = ref.read(appSettingsProvider).asData?.value;
    if (settings != null && settings.appLockEnabled) {
      ref.read(screenSecurityServiceProvider).setSecureScreenEnabled(true);
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final photoStore = ref.watch(photoStoreProvider);
    final settings = ref.watch(appSettingsProvider).asData?.value;
    final appLockEnabled = settings?.appLockEnabled ?? false;
    final isLocked = ref.watch(appLockedProvider);

    if (appLockEnabled) {
      ref.read(screenSecurityServiceProvider).setSecureScreenEnabled(true);
    }

    final total = widget.relativePaths.length;
    final headerTitle =
        total > 1 ? '${widget.title} (${_currentIndex + 1}/$total)' : widget.title;

    return ColoredBox(
      color: AppTokens.mediaBackdrop,
      child: Scaffold(
        headers: [
          AppBar(
            backgroundColor: AppTokens.mediaBackdrop,
            leading: [
              IconButton.ghost(
                icon: const Icon(
                  AppIcons.close,
                  color: AppTokens.mediaForeground,
                ),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
            title: Text(
              headerTitle,
              style: const TextStyle(color: AppTokens.mediaForeground),
            ),
          ),
        ],
        child: ColoredBox(
          color: AppTokens.mediaBackdrop,
          child: SafeArea(
            child: (appLockEnabled && isLocked)
                ? const Center(
                    key: Key('photo_viewer_locked_view'),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          AppIcons.lock,
                          color: AppTokens.mediaForegroundMuted,
                          size: 56,
                        ),
                        Gap(AppTokens.space12),
                        Text(
                          'App locked — unlock to view photo',
                          style: TextStyle(
                            color: AppTokens.mediaForegroundMuted,
                            fontSize: 16,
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
                        photoStore.resolveFullPath(widget.relativePaths[index]),
                      );
                      return Center(
                        child: InteractiveViewer(
                          minScale: 0.5,
                          maxScale: 4.0,
                          child: Image.file(
                            fullFile,
                            fit: BoxFit.contain,
                            errorBuilder: (_, _, _) => const Icon(
                              AppIcons.photo,
                              color: AppTokens.mediaForegroundSubtle,
                              size: 64,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ),
      ),
    );
  }
}
