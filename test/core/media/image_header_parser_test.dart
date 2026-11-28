import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_lending/core/domain/caps.dart';
import 'package:money_lending/core/domain/exceptions.dart';
import 'package:money_lending/core/media/image_header_parser.dart';

void main() {
  group('ImageHeaderParser header extraction', () {
    test('Parses PNG header correctly', () {
      final bytes = Uint8List(24);
      // Signature: \x89PNG\r\n\x1a\n
      bytes.setRange(0, 8, [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]);
      // IHDR length + type (bytes 8..15)
      bytes.setRange(12, 16, [0x49, 0x48, 0x44, 0x52]);
      // Width = 1920 (0x00000780)
      bytes[16] = 0x00; bytes[17] = 0x00; bytes[18] = 0x07; bytes[19] = 0x80;
      // Height = 1080 (0x00000438)
      bytes[20] = 0x00; bytes[21] = 0x00; bytes[22] = 0x04; bytes[23] = 0x38;

      final info = ImageHeaderParser.parseHeader(bytes);
      expect(info.format, SupportedImageFormat.png);
      expect(info.width, 1920);
      expect(info.height, 1080);
      expect(info.pixelCount, 1920 * 1080);
    });

    test('Parses GIF header correctly', () {
      final bytes = Uint8List(12);
      // GIF89a
      bytes.setRange(0, 6, [0x47, 0x49, 0x46, 0x38, 0x39, 0x61]);
      // Width = 800 (0x0320 little-endian)
      bytes[6] = 0x20; bytes[7] = 0x03;
      // Height = 600 (0x0258 little-endian)
      bytes[8] = 0x58; bytes[9] = 0x02;

      final info = ImageHeaderParser.parseHeader(bytes);
      expect(info.format, SupportedImageFormat.gif);
      expect(info.width, 800);
      expect(info.height, 600);
    });

    test('Parses BMP header correctly', () {
      final bytes = Uint8List(26);
      // BM
      bytes[0] = 0x42; bytes[1] = 0x4D;
      // Width = 1024 at offset 18 (0x00000400 little-endian)
      bytes[18] = 0x00; bytes[19] = 0x04; bytes[20] = 0x00; bytes[21] = 0x00;
      // Height = 768 at offset 22 (0x00000300 little-endian)
      bytes[22] = 0x00; bytes[23] = 0x03; bytes[24] = 0x00; bytes[25] = 0x00;

      final info = ImageHeaderParser.parseHeader(bytes);
      expect(info.format, SupportedImageFormat.bmp);
      expect(info.width, 1024);
      expect(info.height, 768);
    });

    test('Parses JPEG header with SOF0 marker correctly', () {
      final bytes = Uint8List(30);
      // SOI
      bytes[0] = 0xFF; bytes[1] = 0xD8;
      // SOF0 marker
      bytes[2] = 0xFF; bytes[3] = 0xC0;
      // Segment length = 17 (0x0011)
      bytes[4] = 0x00; bytes[5] = 0x11;
      // Precision = 8
      bytes[6] = 0x08;
      // Height = 1080 (0x0438 big-endian)
      bytes[7] = 0x04; bytes[8] = 0x38;
      // Width = 1920 (0x0780 big-endian)
      bytes[9] = 0x07; bytes[10] = 0x80;

      final info = ImageHeaderParser.parseHeader(bytes);
      expect(info.format, SupportedImageFormat.jpeg);
      expect(info.width, 1920);
      expect(info.height, 1080);
    });

    test('Rejects unsupported formats with exact error message', () {
      // HEIC / TIFF / random format
      final bytes = Uint8List.fromList([0x00, 0x00, 0x00, 0x18, 0x66, 0x74, 0x79, 0x70, 0x68, 0x65, 0x69, 0x63]);
      expect(
        () => ImageHeaderParser.parseHeader(bytes),
        throwsA(
          isA<ImageValidationException>().having(
            (e) => e.message,
            'message',
            PhotoCaps.errorUnsupportedFormat,
          ),
        ),
      );
    });
  });

  group('validatePickedImage caps enforcement', () {
    test('Refuses image when pixel count exceeds 40 megapixels with exact error message', () {
      // Create PNG with 8000 x 6000 = 48,000,000 pixels (> 40 MP)
      final bytes = Uint8List(24);
      bytes.setRange(0, 8, [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]);
      bytes.setRange(12, 16, [0x49, 0x48, 0x44, 0x52]);
      // Width = 8000 (0x00001F40)
      bytes[16] = 0x00; bytes[17] = 0x00; bytes[18] = 0x1F; bytes[19] = 0x40;
      // Height = 6000 (0x00001770)
      bytes[20] = 0x00; bytes[21] = 0x00; bytes[22] = 0x17; bytes[23] = 0x70;

      expect(
        () => ImageHeaderParser.validatePickedImage(
          bytes: bytes,
          fileSizeBytes: 10 * 1024 * 1024,
        ),
        throwsA(
          isA<ImageValidationException>().having(
            (e) => e.message,
            'message',
            PhotoCaps.errorPixelCapExceeded,
          ),
        ),
      );
    });

    test('Refuses image when file size exceeds 25 MB byte cap', () {
      final bytes = Uint8List(24);
      bytes.setRange(0, 8, [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]);
      bytes.setRange(12, 16, [0x49, 0x48, 0x44, 0x52]);
      // Width = 1000, Height = 1000 (1 MP)
      bytes[16] = 0x00; bytes[17] = 0x00; bytes[18] = 0x03; bytes[19] = 0xE8;
      bytes[20] = 0x00; bytes[21] = 0x00; bytes[22] = 0x03; bytes[23] = 0xE8;

      expect(
        () => ImageHeaderParser.validatePickedImage(
          bytes: bytes,
          fileSizeBytes: 26 * 1024 * 1024, // 26 MB > 25 MB
        ),
        throwsA(
          isA<ImageValidationException>().having(
            (e) => e.message,
            'message',
            contains('25 MB'),
          ),
        ),
      );
    });

    test('Accepts valid image within all caps', () {
      final bytes = Uint8List(24);
      bytes.setRange(0, 8, [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]);
      bytes.setRange(12, 16, [0x49, 0x48, 0x44, 0x52]);
      // Width = 1920, Height = 1080 (approx 2 MP)
      bytes[16] = 0x00; bytes[17] = 0x00; bytes[18] = 0x07; bytes[19] = 0x80;
      bytes[20] = 0x00; bytes[21] = 0x00; bytes[22] = 0x04; bytes[23] = 0x38;

      final info = ImageHeaderParser.validatePickedImage(
        bytes: bytes,
        fileSizeBytes: 2 * 1024 * 1024,
      );
      expect(info.width, 1920);
      expect(info.height, 1080);
      expect(info.format, SupportedImageFormat.png);
    });
  });
}
