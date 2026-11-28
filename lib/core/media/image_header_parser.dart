import 'dart:typed_data';
import '../domain/caps.dart';
import '../domain/exceptions.dart';

enum SupportedImageFormat {
  jpeg,
  png,
  webp,
  bmp,
  gif,
}

/// Metadata extracted purely from the image file header without decoding any pixels.
class ImageHeaderInfo {
  final SupportedImageFormat format;
  final int width;
  final int height;

  const ImageHeaderInfo({
    required this.format,
    required this.width,
    required this.height,
  });

  int get pixelCount => width * height;
}

/// Fast, header-only image parser and validator that guards against OOM and enforces caps (§1.1).
abstract final class ImageHeaderParser {
  /// Parses the image header to determine format, width, and height.
  /// Throws [ImageValidationException] with "Unsupported photo format. Use JPEG or PNG."
  /// if the format is unsupported or the header is corrupted.
  static ImageHeaderInfo parseHeader(Uint8List bytes) {
    if (bytes.length < 10) {
      throw const ImageValidationException(PhotoCaps.errorUnsupportedFormat);
    }

    // 1. Check PNG
    if (bytes.length >= 24 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47 &&
        bytes[4] == 0x0D &&
        bytes[5] == 0x0A &&
        bytes[6] == 0x1A &&
        bytes[7] == 0x0A) {
      return _parsePng(bytes);
    }

    // 2. Check JPEG
    if (bytes[0] == 0xFF && bytes[1] == 0xD8) {
      return _parseJpeg(bytes);
    }

    // 3. Check GIF
    if (bytes[0] == 0x47 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x38 &&
        (bytes[4] == 0x37 || bytes[4] == 0x39) &&
        bytes[5] == 0x61) {
      return _parseGif(bytes);
    }

    // 4. Check BMP
    if (bytes[0] == 0x42 && bytes[1] == 0x4D) {
      return _parseBmp(bytes);
    }

    // 5. Check WebP
    if (bytes.length >= 16 &&
        bytes[0] == 0x52 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x46 &&
        bytes[8] == 0x57 &&
        bytes[9] == 0x45 &&
        bytes[10] == 0x42 &&
        bytes[11] == 0x50) {
      return _parseWebP(bytes);
    }

    throw const ImageValidationException(PhotoCaps.errorUnsupportedFormat);
  }

  /// Validates picked image bytes and file size against the §1.1 caps:
  /// - 25 MB file size cap
  /// - Accepted formats: JPEG, PNG, WebP, BMP, GIF
  /// - Header-only 40 megapixel cap
  static ImageHeaderInfo validatePickedImage({
    required Uint8List bytes,
    required int fileSizeBytes,
  }) {
    if (fileSizeBytes > PhotoCaps.maxFileSizeBytes) {
      throw const ImageValidationException(
        'Photo is too large (over 25 MB limit). Use a smaller photo.',
      );
    }

    final info = parseHeader(bytes);

    if (info.pixelCount > PhotoCaps.maxPixelCount) {
      throw const ImageValidationException(PhotoCaps.errorPixelCapExceeded);
    }

    return info;
  }

  static ImageHeaderInfo _parsePng(Uint8List bytes) {
    if (bytes.length < 24) {
      throw const ImageValidationException(PhotoCaps.errorUnsupportedFormat);
    }
    final width = (bytes[16] << 24) | (bytes[17] << 16) | (bytes[18] << 8) | bytes[19];
    final height = (bytes[20] << 24) | (bytes[21] << 16) | (bytes[22] << 8) | bytes[23];
    return ImageHeaderInfo(
      format: SupportedImageFormat.png,
      width: width,
      height: height,
    );
  }

  static ImageHeaderInfo _parseGif(Uint8List bytes) {
    if (bytes.length < 10) {
      throw const ImageValidationException(PhotoCaps.errorUnsupportedFormat);
    }
    final width = bytes[6] | (bytes[7] << 8);
    final height = bytes[8] | (bytes[9] << 8);
    return ImageHeaderInfo(
      format: SupportedImageFormat.gif,
      width: width,
      height: height,
    );
  }

  static ImageHeaderInfo _parseBmp(Uint8List bytes) {
    if (bytes.length < 26) {
      throw const ImageValidationException(PhotoCaps.errorUnsupportedFormat);
    }
    final width = bytes[18] | (bytes[19] << 8) | (bytes[20] << 16) | (bytes[21] << 24);
    int rawHeight = bytes[22] | (bytes[23] << 8) | (bytes[24] << 16) | (bytes[25] << 24);
    // BMP height can be negative for top-down orientation
    final height = rawHeight.toSigned(32).abs();
    return ImageHeaderInfo(
      format: SupportedImageFormat.bmp,
      width: width,
      height: height,
    );
  }

  static ImageHeaderInfo _parseWebP(Uint8List bytes) {
    if (bytes.length < 30) {
      throw const ImageValidationException(PhotoCaps.errorUnsupportedFormat);
    }

    final chunkFourCC = String.fromCharCodes(bytes.sublist(12, 16));
    if (chunkFourCC == 'VP8 ') {
      if (bytes.length < 30) {
        throw const ImageValidationException(PhotoCaps.errorUnsupportedFormat);
      }
      final width = (bytes[26] | (bytes[27] << 8)) & 0x3FFF;
      final height = (bytes[28] | (bytes[29] << 8)) & 0x3FFF;
      return ImageHeaderInfo(
        format: SupportedImageFormat.webp,
        width: width,
        height: height,
      );
    } else if (chunkFourCC == 'VP8L') {
      if (bytes.length < 25) {
        throw const ImageValidationException(PhotoCaps.errorUnsupportedFormat);
      }
      final b0 = bytes[21];
      final b1 = bytes[22];
      final b2 = bytes[23];
      final b3 = bytes[24];
      final bits = b0 | (b1 << 8) | (b2 << 16) | (b3 << 24);
      final width = (bits & 0x3FFF) + 1;
      final height = ((bits >> 14) & 0x3FFF) + 1;
      return ImageHeaderInfo(
        format: SupportedImageFormat.webp,
        width: width,
        height: height,
      );
    } else if (chunkFourCC == 'VP8X') {
      if (bytes.length < 30) {
        throw const ImageValidationException(PhotoCaps.errorUnsupportedFormat);
      }
      final width = (bytes[24] | (bytes[25] << 8) | (bytes[26] << 16)) + 1;
      final height = (bytes[27] | (bytes[28] << 8) | (bytes[29] << 16)) + 1;
      return ImageHeaderInfo(
        format: SupportedImageFormat.webp,
        width: width,
        height: height,
      );
    }

    throw const ImageValidationException(PhotoCaps.errorUnsupportedFormat);
  }

  static ImageHeaderInfo _parseJpeg(Uint8List bytes) {
    int offset = 2;
    final length = bytes.length;

    while (offset < length - 1) {
      if (bytes[offset] != 0xFF) {
        offset++;
        continue;
      }

      // Skip padding 0xFF bytes
      while (offset < length && bytes[offset] == 0xFF) {
        offset++;
      }
      if (offset >= length) break;

      final marker = bytes[offset++];
      if (marker == 0xD8) continue; // SOI
      if (marker == 0xD9 || marker == 0xDA) break; // EOI or SOS

      if (offset + 2 > length) break;
      final segmentLength = (bytes[offset] << 8) | bytes[offset + 1];

      // SOF markers: SOF0..SOF15 except DHT(0xC4), JPG(0xC8), DAC(0xCC)
      final isSof = marker >= 0xC0 &&
          marker <= 0xCF &&
          marker != 0xC4 &&
          marker != 0xC8 &&
          marker != 0xCC;

      if (isSof) {
        if (offset + 7 <= length) {
          final height = (bytes[offset + 3] << 8) | bytes[offset + 4];
          final width = (bytes[offset + 5] << 8) | bytes[offset + 6];
          return ImageHeaderInfo(
            format: SupportedImageFormat.jpeg,
            width: width,
            height: height,
          );
        }
      }

      offset += segmentLength;
    }

    throw const ImageValidationException(PhotoCaps.errorUnsupportedFormat);
  }
}
