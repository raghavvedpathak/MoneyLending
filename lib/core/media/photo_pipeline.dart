import 'dart:math' as math;
import 'dart:typed_data';
import 'package:image/image.dart' as img;

import '../domain/caps.dart';
import '../domain/exceptions.dart';
import '../ui/app_text.dart';
import 'image_header_parser.dart';

/// Processed photo result holding the full-sized JPEG and thumbnail JPEG.
typedef ProcessedPhoto = ({
  Uint8List fullJpeg,
  Uint8List thumbJpeg,
});

img.Image _resizeMaxEdge(img.Image source, int maxEdgeLimit) {
  final maxEdge = math.max(source.width, source.height);
  if (maxEdge <= maxEdgeLimit) return source;
  if (source.width >= source.height) {
    return img.copyResize(source, width: maxEdgeLimit);
  }
  return img.copyResize(source, height: maxEdgeLimit);
}

img.Image _decodeAndBake(Uint8List bytes) {
  ImageHeaderParser.validatePickedImage(
    bytes: bytes,
    fileSizeBytes: bytes.length,
  );
  final decoded = img.decodeImage(bytes);
  if (decoded == null) {
    throw const ImageValidationException(
      'decode_failed',
      AppText.errorUnsupportedPhotoFormat,
    );
  }
  final baked = img.bakeOrientation(decoded);
  baked.exif.clear();
  return baked;
}

/// Pure Dart photo pipeline (§1.1, §3, D32, D40).
///
/// Can run in `compute()` or a background isolate:
/// 1. Rejects files over 25 MB.
/// 2. Checks header without decoding pixels: rejects unsupported formats (HEIC, TIFF)
///    and images over 40 megapixels (40,000,000 px).
/// 3. Decodes pixels and applies EXIF orientation (upright).
/// 4. Resizes full image so max long edge is 1,600 px.
/// 5. Resizes thumbnail so max long edge is 256 px.
/// 6. Re-encodes as JPEG at ~80% quality, which strips all EXIF and GPS blocks.
ProcessedPhoto processPhoto(Uint8List bytes) {
  final upright = _decodeAndBake(bytes);
  final full = _resizeMaxEdge(upright, PhotoCaps.maxStoredImageLongEdge);
  final thumb = _resizeMaxEdge(upright, PhotoCaps.thumbnailSize);

  final fullJpeg = Uint8List.fromList(img.encodeJpg(full, quality: 80));
  final thumbJpeg = Uint8List.fromList(img.encodeJpg(thumb, quality: 80));

  return (fullJpeg: fullJpeg, thumbJpeg: thumbJpeg);
}

/// Generates only the 256 px thumbnail JPEG from an existing stored photo
/// (lazy post-restore thumbnail cache generation in `compute()`, Step 6.2).
Uint8List generateThumbnailJpeg(Uint8List fullImageBytes) {
  final upright = _decodeAndBake(fullImageBytes);
  final thumb = _resizeMaxEdge(upright, PhotoCaps.thumbnailSize);
  return Uint8List.fromList(img.encodeJpg(thumb, quality: 80));
}
