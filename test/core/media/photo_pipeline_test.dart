import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:money_lending/core/domain/caps.dart';
import 'package:money_lending/core/domain/exceptions.dart';
import 'package:money_lending/core/media/photo_pipeline.dart';
import 'package:money_lending/core/ui/app_text.dart';

void main() {
  group('§1.1 & §3 processPhoto pure Dart media pipeline', () {
    test('Converts PNG to JPEG, resizes to <=1600px long edge and 256px thumbnail', () {
      // Create a test image of 2000 x 1000 pixels
      final testImg = img.Image(width: 2000, height: 1000);
      img.fill(testImg, color: img.ColorRgb8(255, 0, 0));
      final pngBytes = Uint8List.fromList(img.encodePng(testImg));

      final result = processPhoto(pngBytes);

      // Verify full image is JPEG and long edge is 1,600 px
      final decodedFull = img.decodeJpg(result.fullJpeg);
      expect(decodedFull, isNotNull);
      expect(decodedFull!.width, equals(PhotoCaps.maxStoredImageLongEdge)); // 1600
      expect(decodedFull.height, equals(800)); // aspect ratio maintained

      // Verify thumbnail is JPEG and long edge is 256 px
      final decodedThumb = img.decodeJpg(result.thumbJpeg);
      expect(decodedThumb, isNotNull);
      expect(decodedThumb!.width, equals(PhotoCaps.thumbnailSize)); // 256
      expect(decodedThumb.height, equals(128));
    });

    test('Refuses unsupported format (e.g. HEIC / TIFF / text) with exact message', () {
      final bogusBytes = Uint8List.fromList(List.filled(100, 42)); // not a valid image
      expect(
        () => processPhoto(bogusBytes),
        throwsA(isA<ImageValidationException>().having(
          (e) => e.detail,
          'detail',
          AppText.errorUnsupportedPhotoFormat,
        )),
      );
    });

    test('Header reporting > 40 megapixels is refused with megapixel message without decoding', () {
      // Craft a PNG IHDR reporting 8000 x 6000 (48 MP)
      final header = Uint8List(33);
      // PNG Signature
      header.setRange(0, 8, [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]);
      // IHDR length: 13
      header[11] = 13;
      // 'IHDR'
      header.setRange(12, 16, [0x49, 0x48, 0x44, 0x52]);
      // Width: 8000 = 0x00001F40
      header[16] = 0x00;
      header[17] = 0x00;
      header[18] = 0x1F;
      header[19] = 0x40;
      // Height: 6000 = 0x00001770
      header[20] = 0x00;
      header[21] = 0x00;
      header[22] = 0x17;
      header[23] = 0x70;

      expect(
        () => processPhoto(header),
        throwsA(isA<ImageValidationException>().having(
          (e) => e.detail,
          'detail',
          AppText.errorPhotoTooLarge,
        )),
      );
    });

    test('File over 25 MB is rejected with byte cap error', () {
      // Allocate bytes representing 25 MB + 1 byte
      // (Using a custom sub-classed Uint8List or large buffer)
      final oversizeBytes = Uint8List(PhotoCaps.maxFileSizeBytes + 10);
      expect(
        () => processPhoto(oversizeBytes),
        throwsA(isA<ImageValidationException>().having(
          (e) => e.detail,
          'detail',
          contains('25 MB limit'),
        )),
      );
    });
  });
}
