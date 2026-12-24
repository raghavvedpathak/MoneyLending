import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:money_lending/core/clock/clock.dart';
import 'package:money_lending/core/data/database/database.dart';
import 'package:money_lending/core/data/repositories/drift_borrower_repository.dart';
import 'package:money_lending/core/data/repositories/drift_record_repository.dart';
import 'package:money_lending/core/domain/caps.dart';
import 'package:money_lending/core/domain/date_only.dart';
import 'package:money_lending/core/domain/exceptions.dart';
import 'package:money_lending/core/domain/photo_store.dart';
import 'package:money_lending/core/domain/record_draft.dart';
import 'package:money_lending/core/domain/record_type.dart';
import 'package:money_lending/core/engine/ledger_engine.dart';
import 'package:money_lending/core/media/image_header_parser.dart';
import 'package:money_lending/core/media/io_photo_store.dart';
import 'package:money_lending/core/media/photo_pipeline.dart';
import 'package:money_lending/core/ui/app_text.dart';
import 'package:path/path.dart' as p;

Uint8List _createValidTestPng({int r = 200, int g = 100, int b = 50}) {
  final image = img.Image(width: 400, height: 300);
  img.fill(image, color: img.ColorRgb8(r, g, b));
  return Uint8List.fromList(img.encodePng(image));
}

void main() {
  group('ImageHeaderParser header extraction', () {
    test('Parses PNG header correctly', () {
      final bytes = Uint8List(24);
      bytes.setRange(0, 8, [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]);
      bytes.setRange(12, 16, [0x49, 0x48, 0x44, 0x52]);
      bytes[16] = 0x00; bytes[17] = 0x00; bytes[18] = 0x07; bytes[19] = 0x80;
      bytes[20] = 0x00; bytes[21] = 0x00; bytes[22] = 0x04; bytes[23] = 0x38;

      final info = ImageHeaderParser.parseHeader(bytes);
      expect(info.format, SupportedImageFormat.png);
      expect(info.width, 1920);
      expect(info.height, 1080);
      expect(info.pixelCount, 1920 * 1080);
    });

    test('Parses GIF header correctly', () {
      final bytes = Uint8List(12);
      bytes.setRange(0, 6, [0x47, 0x49, 0x46, 0x38, 0x39, 0x61]);
      bytes[6] = 0x20; bytes[7] = 0x03;
      bytes[8] = 0x58; bytes[9] = 0x02;

      final info = ImageHeaderParser.parseHeader(bytes);
      expect(info.format, SupportedImageFormat.gif);
      expect(info.width, 800);
      expect(info.height, 600);
    });

    test('Parses BMP header correctly', () {
      final bytes = Uint8List(26);
      bytes[0] = 0x42; bytes[1] = 0x4D;
      bytes[18] = 0x00; bytes[19] = 0x04; bytes[20] = 0x00; bytes[21] = 0x00;
      bytes[22] = 0x00; bytes[23] = 0x03; bytes[24] = 0x00; bytes[25] = 0x00;

      final info = ImageHeaderParser.parseHeader(bytes);
      expect(info.format, SupportedImageFormat.bmp);
      expect(info.width, 1024);
      expect(info.height, 768);
    });

    test('Parses JPEG header with SOF0 marker correctly', () {
      final bytes = Uint8List(30);
      bytes[0] = 0xFF; bytes[1] = 0xD8;
      bytes[2] = 0xFF; bytes[3] = 0xC0;
      bytes[4] = 0x00; bytes[5] = 0x11;
      bytes[6] = 0x08;
      bytes[7] = 0x04; bytes[8] = 0x38;
      bytes[9] = 0x07; bytes[10] = 0x80;

      final info = ImageHeaderParser.parseHeader(bytes);
      expect(info.format, SupportedImageFormat.jpeg);
      expect(info.width, 1920);
      expect(info.height, 1080);
    });

    test('Rejects unsupported formats with exact error message', () {
      final bytes = Uint8List.fromList([0x00, 0x00, 0x00, 0x18, 0x66, 0x74, 0x79, 0x70, 0x68, 0x65, 0x69, 0x63]);
      expect(
        () => ImageHeaderParser.parseHeader(bytes),
        throwsA(
          isA<ImageValidationException>().having(
            (e) => e.detail,
            'detail',
            AppText.errorUnsupportedPhotoFormat,
          ),
        ),
      );
    });
  });

  group('validatePickedImage caps enforcement', () {
    test('Refuses image when pixel count exceeds 40 megapixels with exact error message', () {
      final bytes = Uint8List(24);
      bytes.setRange(0, 8, [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]);
      bytes.setRange(12, 16, [0x49, 0x48, 0x44, 0x52]);
      bytes[16] = 0x00; bytes[17] = 0x00; bytes[18] = 0x1F; bytes[19] = 0x40;
      bytes[20] = 0x00; bytes[21] = 0x00; bytes[22] = 0x17; bytes[23] = 0x70;

      expect(
        () => ImageHeaderParser.validatePickedImage(
          bytes: bytes,
          fileSizeBytes: 10 * 1024 * 1024,
        ),
        throwsA(
          isA<ImageValidationException>().having(
            (e) => e.detail,
            'detail',
            AppText.errorPhotoTooLarge,
          ),
        ),
      );
    });

    test('Refuses image when file size exceeds 25 MB byte cap', () {
      final bytes = Uint8List(24);
      bytes.setRange(0, 8, [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]);
      bytes.setRange(12, 16, [0x49, 0x48, 0x44, 0x52]);
      bytes[16] = 0x00; bytes[17] = 0x00; bytes[18] = 0x03; bytes[19] = 0xE8;
      bytes[20] = 0x00; bytes[21] = 0x00; bytes[22] = 0x03; bytes[23] = 0xE8;

      expect(
        () => ImageHeaderParser.validatePickedImage(
          bytes: bytes,
          fileSizeBytes: 26 * 1024 * 1024,
        ),
        throwsA(
          isA<ImageValidationException>().having(
            (e) => e.detail,
            'detail',
            contains('25 MB'),
          ),
        ),
      );
    });

    test('Accepts valid image within all caps', () {
      final bytes = Uint8List(24);
      bytes.setRange(0, 8, [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]);
      bytes.setRange(12, 16, [0x49, 0x48, 0x44, 0x52]);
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

  group('§1.1 & §3 processPhoto pure Dart media pipeline', () {
    test('Converts PNG to JPEG, resizes to <=1600px long edge and 256px thumbnail', () {
      final testImg = img.Image(width: 2000, height: 1000);
      img.fill(testImg, color: img.ColorRgb8(255, 0, 0));
      final pngBytes = Uint8List.fromList(img.encodePng(testImg));

      final result = processPhoto(pngBytes);

      final decodedFull = img.decodeJpg(result.fullJpeg);
      expect(decodedFull, isNotNull);
      expect(decodedFull!.width, equals(PhotoCaps.maxStoredImageLongEdge)); // 1600
      expect(decodedFull.height, equals(800));

      final decodedThumb = img.decodeJpg(result.thumbJpeg);
      expect(decodedThumb, isNotNull);
      expect(decodedThumb!.width, equals(PhotoCaps.thumbnailSize)); // 256
      expect(decodedThumb.height, equals(128));
    });

    test('Refuses unsupported format (e.g. HEIC / TIFF / text) with exact message', () {
      final bogusBytes = Uint8List.fromList(List.filled(100, 42));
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
      final header = Uint8List(33);
      header.setRange(0, 8, [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]);
      header[11] = 13;
      header.setRange(12, 16, [0x49, 0x48, 0x44, 0x52]);
      header[16] = 0x00;
      header[17] = 0x00;
      header[18] = 0x1F;
      header[19] = 0x40;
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

  group('§4 PhotoStore D30 / D37 / R614-10 Gates', () {
    late Directory tempDir;
    late AppDatabase db;
    late IoPhotoStore photoStore;
    late DriftBorrowerRepository borrowerRepo;
    late DriftRecordRepository recordRepo;

    setUp(() async {
      Clock.reset();
      Clock.setTestDateTime(DateTime(2026, 9, 20, 10, 0, 0));
      tempDir = await Directory.systemTemp.createTemp('ml_photostore_');
      db = AppDatabase.inMemory();
      photoStore = IoPhotoStore(
        imagesRootPath: p.join(tempDir.path, 'images'),
        loadReferencedPaths: db.getReferencedPhotoPaths,
      );
      borrowerRepo = DriftBorrowerRepository(db, photoStore: photoStore);
      recordRepo = DriftRecordRepository(db, photoStore: photoStore);
    });

    tearDown(() async {
      await db.close();
      Clock.reset();
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('Folders and D37 naming work cleanly and derive thumbnail via part after last /', () async {
      final png = _createValidTestPng();
      final savedB = await photoStore.save(
        png,
        folder: PhotoFolder.borrowers,
        ownerDisplayId: 'CUST26-27-01',
      );
      final savedI = await photoStore.save(
        png,
        folder: PhotoFolder.ornaments,
        ownerDisplayId: 'TRAN092601',
      );

      expect(savedB.relativePath, startsWith('borrowers/2026-09/CUST26-27-01_'));
      expect(savedB.relativePath, endsWith('.jpg'));
      expect(savedB.shardMonth, equals('2026-09'));
      expect(
        savedB.thumbRelativePath,
        equals('thumbs/2026-09/${savedB.fileName}'),
      );

      expect(savedI.relativePath, startsWith('ornaments/2026-09/TRAN092601_'));
      expect(savedI.relativePath, endsWith('.jpg'));
      expect(savedI.shardMonth, equals('2026-09'));
      expect(
        savedI.thumbRelativePath,
        equals('thumbs/2026-09/${savedI.fileName}'),
      );

      expect(File(photoStore.resolveFullPath(savedB.relativePath)).existsSync(), isTrue);
      expect(File(photoStore.resolveThumbPath(savedB.relativePath)).existsSync(), isTrue);
      expect(File(photoStore.resolveFullPath(savedI.relativePath)).existsSync(), isTrue);
      expect(File(photoStore.resolveThumbPath(savedI.relativePath)).existsSync(), isTrue);
    });

    test('Transaction failure after photo files are written leaves no row and no file', () async {
      final png = _createValidTestPng();
      final savedBorrowerPhoto = await photoStore.save(
        png,
        folder: PhotoFolder.borrowers,
        ownerDisplayId: 'CUST26-27-01',
      );

      final fullFile = File(photoStore.resolveFullPath(savedBorrowerPhoto.relativePath));
      final thumbFile = File(photoStore.resolveThumbPath(savedBorrowerPhoto.relativePath));
      expect(fullFile.existsSync(), isTrue);
      expect(thumbFile.existsSync(), isTrue);

      await expectLater(
        borrowerRepo.insertBorrowerWithSequence(
          name: '   ',
          phone: '9999999999',
          photo: savedBorrowerPhoto,
        ),
        throwsA(isA<DomainValidationException>()),
      );

      expect(await borrowerRepo.getAllBorrowersOnce(), isEmpty);
      expect(fullFile.existsSync(), isFalse);
      expect(thumbFile.existsSync(), isFalse);

      final savedItemPhoto = await photoStore.save(
        png,
        folder: PhotoFolder.ornaments,
        ownerDisplayId: 'TRAN0926',
      );
      final itemFull = File(photoStore.resolveFullPath(savedItemPhoto.relativePath));
      final itemThumb = File(photoStore.resolveThumbPath(savedItemPhoto.relativePath));
      expect(itemFull.existsSync(), isTrue);
      expect(itemThumb.existsSync(), isTrue);

      await expectLater(
        recordRepo.insertRecordWithSequence(
          const RecordDraft(
            type: RecordType.borrower,
            borrowerId: 'non-existent-borrower-id',
            startDate: DateOnly(2026, 9, 20),
            principalAmount: Money(100000),
            interestRate: 200,
          ),
          [
            ItemDraft(
              name: 'Ring',
              itemCategory: 'Gold',
              weightMg: 5000,
              purityBp: 9160,
              rate: const Money(650000),
              itemValue: const Money(2977000),
              lendPercentageBp: 7500,
              lendableAmount: const Money(2232750),
              photos: [ItemPhotoInput.saved(savedItemPhoto)],
            ),
          ],
        ),
        throwsA(anything),
      );

      expect(await recordRepo.getAllRecordsOnce(), isEmpty);
      expect(itemFull.existsSync(), isFalse);
      expect(itemThumb.existsSync(), isFalse);
    });

    test('Removed photo file disappears ONLY AFTER commit (failed update preserves old files)', () async {
      final png1 = _createValidTestPng(r: 255, g: 0, b: 0);
      final png2 = _createValidTestPng(r: 0, g: 255, b: 0);

      final photo1 = await photoStore.save(
        png1,
        folder: PhotoFolder.borrowers,
        ownerDisplayId: 'CUST26-27-01',
      );
      final b = await borrowerRepo.insertBorrowerWithSequence(
        name: 'Photo Borrower',
        phone: '99999',
        photo: photo1,
      );

      final oldFull = File(photoStore.resolveFullPath(photo1.relativePath));
      final oldThumb = File(photoStore.resolveThumbPath(photo1.relativePath));
      expect(oldFull.existsSync(), isTrue);

      final badPhoto = await photoStore.save(
        png2,
        folder: PhotoFolder.borrowers,
        ownerDisplayId: 'CUST26-27-01',
      );
      await expectLater(
        borrowerRepo.updateBorrower(
          b.copyWith(name: ''),
          photo: badPhoto,
        ),
        throwsA(isA<DomainValidationException>()),
      );
      expect(oldFull.existsSync(), isTrue);
      expect(File(photoStore.resolveFullPath(badPhoto.relativePath)).existsSync(), isFalse);

      final photo2 = await photoStore.save(
        png2,
        folder: PhotoFolder.borrowers,
        ownerDisplayId: b.displayId,
      );
      final updated = await borrowerRepo.updateBorrower(b, photo: photo2);
      expect(updated.photoFile, equals(photo2.relativePath));
      expect(oldFull.existsSync(), isFalse);
      expect(oldThumb.existsSync(), isFalse);
      expect(File(photoStore.resolveFullPath(photo2.relativePath)).existsSync(), isTrue);
    });

    test('sweepOrphans deletes unreferenced files older than 10 minutes and keeps younger or referenced ones', () async {
      final png = _createValidTestPng();

      final refPhoto = await photoStore.save(
        png,
        folder: PhotoFolder.borrowers,
        ownerDisplayId: 'CUST26-27-01',
      );
      await borrowerRepo.insertBorrowerWithSequence(
        name: 'Keep Me',
        phone: '99999',
        photo: refPhoto,
      );

      final oldOrphan = await photoStore.save(
        png,
        folder: PhotoFolder.ornaments,
        ownerDisplayId: 'TRAN092699',
      );
      final oldOrphanFull = File(photoStore.resolveFullPath(oldOrphan.relativePath));
      final oldOrphanThumb = File(photoStore.resolveThumbPath(oldOrphan.relativePath));
      final oldTime = Clock.now().subtract(const Duration(minutes: 15));
      await oldOrphanFull.setLastModified(oldTime);
      await oldOrphanThumb.setLastModified(oldTime);

      final refFull = File(photoStore.resolveFullPath(refPhoto.relativePath));
      final refThumb = File(photoStore.resolveThumbPath(refPhoto.relativePath));
      await refFull.setLastModified(oldTime);
      await refThumb.setLastModified(oldTime);

      final youngOrphan = await photoStore.save(
        png,
        folder: PhotoFolder.ornaments,
        ownerDisplayId: 'TRAN092688',
      );
      final youngOrphanFull = File(photoStore.resolveFullPath(youngOrphan.relativePath));
      final youngOrphanThumb = File(photoStore.resolveThumbPath(youngOrphan.relativePath));
      final youngTime = Clock.now().subtract(const Duration(minutes: 2));
      await youngOrphanFull.setLastModified(youngTime);
      await youngOrphanThumb.setLastModified(youngTime);

      final deleted = await photoStore.sweepOrphans();
      expect(deleted, equals(2));

      expect(refFull.existsSync(), isTrue);
      expect(refThumb.existsSync(), isTrue);

      expect(oldOrphanFull.existsSync(), isFalse);
      expect(oldOrphanThumb.existsSync(), isFalse);

      expect(youngOrphanFull.existsSync(), isTrue);
      expect(youngOrphanThumb.existsSync(), isTrue);
    });

    test('Copying an item copies its files so deleting either item never affects the other', () async {
      final b = await borrowerRepo.insertBorrowerWithSequence(name: 'B', phone: '1');
      final png = _createValidTestPng();

      final origPhoto = await photoStore.save(
        png,
        folder: PhotoFolder.ornaments,
        ownerDisplayId: 'TRAN092601',
      );
      final origFull = File(photoStore.resolveFullPath(origPhoto.relativePath));
      final origThumb = File(photoStore.resolveThumbPath(origPhoto.relativePath));

      final r1 = await recordRepo.insertRecordWithSequence(
        RecordDraft(
          type: RecordType.borrower,
          borrowerId: b.id,
          startDate: const DateOnly(2026, 9, 20),
          principalAmount: const Money(100000),
          interestRate: 200,
        ),
        [
          ItemDraft(
            name: 'Gold Coin',
            itemCategory: 'Gold',
            weightMg: 5000,
            purityBp: 9990,
            rate: const Money(700000),
            itemValue: const Money(3496500),
            lendPercentageBp: 7500,
            lendableAmount: const Money(2622375),
            photos: [ItemPhotoInput.saved(origPhoto)],
          ),
        ],
      );

      final b2 = await borrowerRepo.insertBorrowerWithSequence(name: 'B2', phone: '2');
      final r2 = await recordRepo.insertRecordWithSequence(
        RecordDraft(
          type: RecordType.borrower,
          borrowerId: b2.id,
          startDate: const DateOnly(2026, 9, 20),
          principalAmount: const Money(100000),
          interestRate: 200,
        ),
        [
          ItemDraft(
            name: 'Gold Coin (Copied)',
            itemCategory: 'Gold',
            weightMg: 5000,
            purityBp: 9990,
            rate: const Money(700000),
            itemValue: const Money(3496500),
            lendPercentageBp: 7500,
            lendableAmount: const Money(2622375),
            sourceItemId: r1.items.first.id,
            photos: [ItemPhotoInput.copyFrom(origPhoto.relativePath)],
          ),
        ],
      );

      final copiedPath = r2.items.first.images.first.file;
      expect(copiedPath, isNot(equals(origPhoto.relativePath)));
      final copyFull = File(photoStore.resolveFullPath(copiedPath));
      final copyThumb = File(photoStore.resolveThumbPath(copiedPath));
      expect(copyFull.existsSync(), isTrue);
      expect(copyThumb.existsSync(), isTrue);

      await recordRepo.deleteRecord(r2.id);
      expect(copyFull.existsSync(), isFalse);
      expect(copyThumb.existsSync(), isFalse);
      expect(origFull.existsSync(), isTrue);
      expect(origThumb.existsSync(), isTrue);

      await recordRepo.deleteRecord(r1.id);
      expect(origFull.existsSync(), isFalse);
      expect(origThumb.existsSync(), isFalse);
    });
  });
}
