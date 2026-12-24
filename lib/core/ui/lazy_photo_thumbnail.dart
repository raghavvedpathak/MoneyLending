import 'dart:io';

import 'package:flutter/material.dart';

import '../domain/photo_store.dart';

/// Displays a cached 256 px thumbnail from `images/thumbs/<fileName>` with
/// non-blocking on-demand background `compute()` generation if missing after restore (§Step 6.2).
///
/// Shows [placeholder] cleanly when the thumbnail does not exist yet or cannot
/// be decoded; generating a missing thumbnail never touches the DB or `dataRevision`.
class LazyPhotoThumbnail extends StatefulWidget {
  final String relativePath;
  final PhotoStore photoStore;
  final double width;
  final double height;
  final Widget placeholder;
  final bool isCircular;
  final BorderRadius? borderRadius;
  final Key? imageKey;

  const LazyPhotoThumbnail({
    super.key,
    required this.relativePath,
    required this.photoStore,
    required this.width,
    required this.height,
    required this.placeholder,
    this.isCircular = false,
    this.borderRadius,
    this.imageKey,
  });

  @override
  State<LazyPhotoThumbnail> createState() => _LazyPhotoThumbnailState();
}

class _LazyPhotoThumbnailState extends State<LazyPhotoThumbnail> {
  bool _thumbReady = false;
  bool _generating = false;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _syncOrSchedule();
  }

  @override
  void didUpdateWidget(covariant LazyPhotoThumbnail oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.relativePath != widget.relativePath ||
        oldWidget.photoStore != widget.photoStore) {
      _generation++;
      _generating = false;
      _syncOrSchedule();
    }
  }

  void _syncOrSchedule() {
    if (widget.relativePath.trim().isEmpty) {
      _thumbReady = false;
      return;
    }
    try {
      final thumbPath = widget.photoStore.resolveThumbPath(widget.relativePath);
      final file = File(thumbPath);
      if (file.existsSync() && file.lengthSync() > 0) {
        _thumbReady = true;
        return;
      }
    } catch (_) {
      _thumbReady = false;
      return;
    }

    _thumbReady = false;
    if (_generating) return;
    _generating = true;
    final currentGen = _generation;

    widget.photoStore.ensureThumbnail(widget.relativePath).then((bytes) {
      if (!mounted || currentGen != _generation) return;
      _generating = false;
      if (bytes != null && bytes.isNotEmpty) {
        final thumbPath =
            widget.photoStore.resolveThumbPath(widget.relativePath);
        PaintingBinding.instance.imageCache.evict(
          ResizeImage(FileImage(File(thumbPath)), width: 256, height: 256),
        );
        setState(() {
          _thumbReady = true;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!_thumbReady) {
      return widget.placeholder;
    }

    final thumbFile = File(widget.photoStore.resolveThumbPath(widget.relativePath));
    final imgWidget = Image(
      image: ResizeImage(
        FileImage(thumbFile),
        width: 256,
        height: 256,
      ),
      width: widget.width,
      height: widget.height,
      fit: BoxFit.cover,
      filterQuality: FilterQuality.medium,
      errorBuilder: (_, _, _) => widget.placeholder,
    );

    if (widget.isCircular) {
      return ClipOval(key: widget.imageKey, child: imgWidget);
    }
    return ClipRRect(
      key: widget.imageKey,
      borderRadius: widget.borderRadius ?? BorderRadius.zero,
      child: imgWidget,
    );
  }
}
