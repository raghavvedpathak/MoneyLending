import 'dart:math' as math;
import 'dart:typed_data';

import '../domain/caps.dart';
import '../domain/exceptions.dart';
import '../ui/app_text.dart';

enum SupportedImageFormat {
  jpeg,
  png,
  webp,
  bmp,
  gif,
}

/// Metadata extracted purely from the image file header without decoding any pixels.
class ImageHeaderInfo {
  const ImageHeaderInfo({
    required this.format,
    required this.width,
    required this.height,
  });

  final SupportedImageFormat format;
  final int width;
  final int height;

  int get pixelCount => width * height;
  int get longEdge => math.max(width, height);
}

/// Header-only image parser and validator guarding against OOM and enforcing §1.1 / D40 caps.
abstract final class ImageHeaderParser {
  static ImageValidationException _unsupportedFormat() =>
      const ImageValidationException(
        'unsupported_format',
        AppText.errorUnsupportedPhotoFormat,
      );

  /// Parses the image header to determine format, width, and height without decoding pixels.
  static ImageHeaderInfo parseHeader(Uint8List bytes) {
    if (bytes.length < 10) {
      throw _unsupportedFormat();
    }

    final ImageHeaderInfo info;

    // 1. PNG
    if (bytes.length >= 24 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47 &&
        bytes[4] == 0x0D &&
        bytes[5] == 0x0A &&
        bytes[6] == 0x1A &&
        bytes[7] == 0x0A) {
      info = _parsePng(bytes);
    }
    // 2. JPEG
    else if (bytes[0] == 0xFF && bytes[1] == 0xD8) {
      info = _parseJpeg(bytes);
    }
    // 3. GIF
    else if (bytes[0] == 0x47 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x38 &&
        (bytes[4] == 0x37 || bytes[4] == 0x39) &&
        bytes[5] == 0x61) {
      info = _parseGif(bytes);
    }
    // 4. BMP
    else if (bytes[0] == 0x42 && bytes[1] == 0x4D) {
      info = _parseBmp(bytes);
    }
    // 5. WebP
    else if (bytes.length >= 16 &&
        bytes[0] == 0x52 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x46 &&
        bytes[8] == 0x57 &&
        bytes[9] == 0x45 &&
        bytes[10] == 0x42 &&
        bytes[11] == 0x50) {
      info = _parseWebP(bytes);
    } else {
      throw _unsupportedFormat();
    }

    if (info.width <= 0 || info.height <= 0) {
      throw _unsupportedFormat();
    }
    return info;
  }

  /// Validates a picked image against §1.1 / D32 / D40 caps:
  /// - <= 25 MB
  /// - Accepted formats: JPEG, PNG, WebP, BMP, GIF (HEIC rejected)
  /// - Header-only <= 40 megapixels (40,000,000 px)
  static ImageHeaderInfo validatePickedImage({
    required Uint8List bytes,
    required int fileSizeBytes,
  }) {
    if (fileSizeBytes > PhotoCaps.maxFileSizeBytes) {
      throw const ImageValidationException(
        'file_too_large',
        AppText.errorPhotoSizeLimit,
      );
    }

    final info = parseHeader(bytes);

    if (info.pixelCount > PhotoCaps.maxPixelCount) {
      throw const ImageValidationException(
        'pixel_cap_exceeded',
        AppText.errorPhotoTooLarge,
      );
    }

    return info;
  }

  /// Header-only validation for restored backup photos (D40, Step 10):
  /// - <= 25 MB
  /// - JPEG signature only (`0xFF 0xD8`)
  /// - Long edge <= 2,048 px (never decodes pixels)
  static ImageHeaderInfo? validateRestoredBackupPhoto(Uint8List bytes) {
    if (bytes.length < 10 || bytes.length > PhotoCaps.maxFileSizeBytes) {
      return null;
    }
    if (bytes[0] != 0xFF || bytes[1] != 0xD8) {
      return null;
    }
    try {
      final info = _parseJpeg(bytes);
      if (info.width <= 0 || info.height <= 0) return null;
      if (info.longEdge > PhotoCaps.maxRestoredImageLongEdge) return null;
      return info;
    } on ImageValidationException {
      return null;
    }
  }

  static ImageHeaderInfo _parsePng(Uint8List bytes) {
    if (bytes.length < 24) throw _unsupportedFormat();
    final width =
        (bytes[16] << 24) | (bytes[17] << 16) | (bytes[18] << 8) | bytes[19];
    final height =
        (bytes[20] << 24) | (bytes[21] << 16) | (bytes[22] << 8) | bytes[23];
    return ImageHeaderInfo(
      format: SupportedImageFormat.png,
      width: width,
      height: height,
    );
  }

  static ImageHeaderInfo _parseGif(Uint8List bytes) {
    if (bytes.length < 10) throw _unsupportedFormat();
    final width = bytes[6] | (bytes[7] << 8);
    final height = bytes[8] | (bytes[9] << 8);
    return ImageHeaderInfo(
      format: SupportedImageFormat.gif,
      width: width,
      height: height,
    );
  }

  static ImageHeaderInfo _parseBmp(Uint8List bytes) {
    if (bytes.length < 26) throw _unsupportedFormat();
    final width =
        bytes[18] | (bytes[19] << 8) | (bytes[20] << 16) | (bytes[21] << 24);
    final rawHeight =
        bytes[22] | (bytes[23] << 8) | (bytes[24] << 16) | (bytes[25] << 24);
    return ImageHeaderInfo(
      format: SupportedImageFormat.bmp,
      width: width,
      height: rawHeight.toSigned(32).abs(),
    );
  }

  static ImageHeaderInfo _parseWebP(Uint8List bytes) {
    if (bytes.length < 30) throw _unsupportedFormat();

    final chunkFourCC = String.fromCharCodes(bytes.sublist(12, 16));
    if (chunkFourCC == 'VP8 ') {
      final width = (bytes[26] | (bytes[27] << 8)) & 0x3FFF;
      final height = (bytes[28] | (bytes[29] << 8)) & 0x3FFF;
      return ImageHeaderInfo(
        format: SupportedImageFormat.webp,
        width: width,
        height: height,
      );
    }
    if (chunkFourCC == 'VP8L') {
      final bits =
          bytes[21] | (bytes[22] << 8) | (bytes[23] << 16) | (bytes[24] << 24);
      return ImageHeaderInfo(
        format: SupportedImageFormat.webp,
        width: (bits & 0x3FFF) + 1,
        height: ((bits >> 14) & 0x3FFF) + 1,
      );
    }
    if (chunkFourCC == 'VP8X') {
      final width = (bytes[24] | (bytes[25] << 8) | (bytes[26] << 16)) + 1;
      final height = (bytes[27] | (bytes[28] << 8) | (bytes[29] << 16)) + 1;
      return ImageHeaderInfo(
        format: SupportedImageFormat.webp,
        width: width,
        height: height,
      );
    }
    throw _unsupportedFormat();
  }

  static ImageHeaderInfo _parseJpeg(Uint8List bytes) {
    var offset = 2;
    final length = bytes.length;

    while (offset < length - 1) {
      if (bytes[offset] != 0xFF) {
        offset++;
        continue;
      }
      while (offset < length && bytes[offset] == 0xFF) {
        offset++;
      }
      if (offset >= length) break;

      final marker = bytes[offset++];
      // Standalone markers with no length field: SOI (0xD8), TEM (0x01), RST0-7 (0xD0-0xD7)
      if (marker == 0xD8 ||
          marker == 0x01 ||
          (marker >= 0xD0 && marker <= 0xD7)) {
        continue;
      }
      if (marker == 0xD9 || marker == 0xDA) break; // EOI or SOS

      if (offset + 2 > length) break;
      final segmentLength = (bytes[offset] << 8) | bytes[offset + 1];
      if (segmentLength < 2) break; // Guard against corrupt 0-length loop

      final isSof = marker >= 0xC0 &&
          marker <= 0xCF &&
          marker != 0xC4 &&
          marker != 0xC8 &&
          marker != 0xCC;

      if (isSof && offset + 7 <= length) {
        final height = (bytes[offset + 3] << 8) | bytes[offset + 4];
        final width = (bytes[offset + 5] << 8) | bytes[offset + 6];
        return ImageHeaderInfo(
          format: SupportedImageFormat.jpeg,
          width: width,
          height: height,
        );
      }

      offset += segmentLength;
    }

    throw _unsupportedFormat();
  }
}
