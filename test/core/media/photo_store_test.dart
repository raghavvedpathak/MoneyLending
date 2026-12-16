import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:money_lending/core/clock/clock.dart';
import 'package:money_lending/core/data/database/database.dart';
import 'package:money_lending/core/data/repositories/drift_borrower_repository.dart';
import 'package:money_lending/core/data/repositories/drift_record_repository.dart';
import 'package:money_lending/core/domain/date_only.dart';
import 'package:money_lending/core/domain/exceptions.dart';
import 'package:money_lending/core/domain/photo_store.dart';
import 'package:money_lending/core/domain/record_draft.dart';
import 'package:money_lending/core/domain/record_type.dart';
import 'package:money_lending/core/engine/ledger_engine.dart';
import 'package:money_lending/core/media/io_photo_store.dart';
import 'package:path/path.dart' as p;

Uint8List _createValidTestPng({int r = 200, int g = 100, int b = 50}) {
  final image = img.Image(width: 400, height: 300);
  img.fill(image, color: img.ColorRgb8(r, g, b));
  return Uint8List.fromList(img.encodePng(image));
}

void main() {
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

  group('§4 PhotoStore D30 / D37 / R614-10 Gates', () {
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

      // Failing borrower insert (empty name -> throws DomainValidationException / rolls back)
      await expectLater(
        borrowerRepo.insertBorrowerWithSequence(
          name: '   ',
          phone: '9999999999',
          photo: savedBorrowerPhoto,
        ),
        throwsA(isA<DomainValidationException>()),
      );

      // No row in DB and BOTH full & thumb files deleted!
      expect(await borrowerRepo.getAllBorrowersOnce(), isEmpty);
      expect(fullFile.existsSync(), isFalse);
      expect(thumbFile.existsSync(), isFalse);

      // Also verify record insert failure (missing borrower FK / invalid principal) cleans up item photos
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
            borrowerId: 'non-existent-borrower-id', // FK constraint failure inside tx!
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

      // 1. Failing update with new photo must keep old files AND clean up new photo
      final badPhoto = await photoStore.save(
        png2,
        folder: PhotoFolder.borrowers,
        ownerDisplayId: 'CUST26-27-01',
      );
      await expectLater(
        borrowerRepo.updateBorrower(
          b.copyWith(name: ''), // empty name throws -> fails update!
          photo: badPhoto,
        ),
        throwsA(isA<DomainValidationException>()),
      );
      expect(oldFull.existsSync(), isTrue); // OLD photo preserved!
      expect(File(photoStore.resolveFullPath(badPhoto.relativePath)).existsSync(), isFalse);

      // 2. Valid update replacing photo deletes old files ONLY AFTER commit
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

      // Referenced borrower photo (even if old -> KEPT)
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

      // Old unreferenced ornament photo (15 minutes ago -> DELETED, along with its orphan thumb)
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

      // Old referenced photo mtime -> must still be KEPT!
      final refFull = File(photoStore.resolveFullPath(refPhoto.relativePath));
      final refThumb = File(photoStore.resolveThumbPath(refPhoto.relativePath));
      await refFull.setLastModified(oldTime);
      await refThumb.setLastModified(oldTime);

      // Young unreferenced ornament photo (2 minutes ago -> KEPT!)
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
      expect(deleted, equals(2)); // oldOrphan full + thumb deleted

      // Referenced kept
      expect(refFull.existsSync(), isTrue);
      expect(refThumb.existsSync(), isTrue);

      // Old unreferenced deleted
      expect(oldOrphanFull.existsSync(), isFalse);
      expect(oldOrphanThumb.existsSync(), isFalse);

      // Young unreferenced kept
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

      // Copy item via ItemPhotoInput.copyFrom(sourcePath) onto another record (e.g. re-pledge / copied)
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

      // Delete r2 -> only copied files disappear; original files remain intact!
      await recordRepo.deleteRecord(r2.id);
      expect(copyFull.existsSync(), isFalse);
      expect(copyThumb.existsSync(), isFalse);
      expect(origFull.existsSync(), isTrue);
      expect(origThumb.existsSync(), isTrue);

      // Delete r1 -> original files now disappear
      await recordRepo.deleteRecord(r1.id);
      expect(origFull.existsSync(), isFalse);
      expect(origThumb.existsSync(), isFalse);
    });
  });
}
