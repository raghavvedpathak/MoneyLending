import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:money_lending/core/clock/clock.dart';
import 'package:money_lending/core/data/backup/backup_coordinator.dart';
import 'package:money_lending/core/data/backup/backup_envelope.dart';
import 'package:money_lending/core/data/backup/backup_restore_service.dart';
import 'package:money_lending/core/data/backup/in_memory_file_exchange_service.dart';
import 'package:money_lending/core/data/database/database.dart' as drift_db;
import 'package:money_lending/core/data/repositories/drift_audit_repository.dart';
import 'package:money_lending/core/data/repositories/drift_borrower_repository.dart';
import 'package:money_lending/core/data/repositories/drift_record_repository.dart';
import 'package:money_lending/core/data/repositories/drift_settings_repository.dart';
import 'package:money_lending/core/data/repositories/photo_backup_ledger.dart';
import 'package:money_lending/core/domain/advance.dart' as domain_adv;
import 'package:money_lending/core/domain/caps.dart';
import 'package:money_lending/core/domain/date_only.dart';
import 'package:money_lending/core/domain/enums.dart';
import 'package:money_lending/core/domain/exceptions.dart';
import 'package:money_lending/core/domain/money.dart';
import 'package:money_lending/core/domain/record_draft.dart';
import 'package:money_lending/core/domain/record_type.dart';
import 'package:money_lending/core/domain/retired_id.dart';
import 'package:money_lending/core/media/io_photo_store.dart';
import 'package:money_lending/core/platform/platform_interfaces.dart';
import 'package:path/path.dart' as p;

class _FakeDiskSpaceService implements DiskSpaceService {
  int? backupFolderBytes;
  int? appVolumeBytes;

  @override
  Future<int?> getBackupFolderFreeSpaceBytes(BackupFolderRef ref) async =>
      backupFolderBytes;

  @override
  Future<int?> getFreeSpaceBytes(String path) async => appVolumeBytes;
}

class _MemoryPinStorage implements PinSecureStorage {
  final Map<String, String> _map = {};

  @override
  Future<String?> read(String key) async => _map[key];

  @override
  Future<void> write(String key, String value) async => _map[key] = value;

  @override
  Future<void> delete(String key) async => _map.remove(key);

  @override
  Future<void> deleteAll() async => _map.clear();
}

Uint8List _minimalJpegBytes() {
  // Valid minimal SOF0 JPEG header (100x100 px) accepted by ImageHeaderParser.validateRestoredBackupPhoto
  return Uint8List.fromList(const [
    0xFF, 0xD8, // SOI
    0xFF, 0xE0, 0x00, 0x10, 0x4A, 0x46, 0x49, 0x46, 0x00, 0x01, 0x01, 0x00,
    0x00, 0x01, 0x00, 0x01, 0x00, 0x00, // APP0
    0xFF, 0xC0, 0x00, 0x0B, 0x08, 0x00, 0x64, 0x00, 0x64, 0x01, 0x01, 0x11,
    0x00, // SOF0: 100x100
    0xFF, 0xDA, 0x00, 0x08, 0x01, 0x01, 0x00, 0x00, 0x3F, 0x00, // SOS
    0xFF, 0xD9, // EOI
  ]);
}

void main() {
  late Directory tempRoot;
  late String appRootPath;
  late String imagesRootPath;
  late drift_db.AppDatabase db;
  late InMemoryFileExchangeService fakeExchange;
  late _MemoryPinStorage secureStorage;
  late _FakeDiskSpaceService diskSpace;
  late IoPhotoStore photoStore;
  late DriftSettingsRepository settingsRepo;
  late DriftBorrowerRepository borrowerRepo;
  late DriftRecordRepository recordRepo;
  late DriftAuditRepository auditRepo;
  late BackupRestoreService restoreService;
  late BackupCoordinator coordinator;

  setUp(() async {
    Clock.reset();
    Clock.setTestDateTime(DateTime(2026, 9, 20, 10, 0, 0));
    tempRoot = await Directory.systemTemp.createTemp('ml_rev643_backup_');
    appRootPath = p.join(tempRoot.path, 'appdata');
    imagesRootPath = p.join(appRootPath, 'images');
    await Directory(imagesRootPath).create(recursive: true);

    db = drift_db.AppDatabase.inMemory();
    fakeExchange = InMemoryFileExchangeService();
    secureStorage = _MemoryPinStorage();
    diskSpace = _FakeDiskSpaceService();
    photoStore = IoPhotoStore(
      imagesRootPath: imagesRootPath,
      loadReferencedPaths: db.getReferencedPhotoPaths,
    );
    settingsRepo = DriftSettingsRepository(db, photoStore: photoStore);
    borrowerRepo = DriftBorrowerRepository(db, photoStore: photoStore);
    recordRepo = DriftRecordRepository(db, photoStore: photoStore);
    auditRepo = DriftAuditRepository(db);
    restoreService = BackupRestoreService(
      db: db,
      fileExchange: fakeExchange,
      imagesRootPath: imagesRootPath,
      keySecureStorage: secureStorage,
    );
    coordinator = BackupCoordinator(
      db: db,
      settingsRepository: settingsRepo,
      fileExchange: fakeExchange,
      photoStore: photoStore,
      restoreService: restoreService,
      photoBackupLedger: PhotoBackupLedger(db),
      keySecureStorage: secureStorage,
      diskSpaceService: diskSpace,
      tempDirectoryProvider: () async => p.join(tempRoot.path, 'cache').let(Directory.new),
    );
  });

  tearDown(() async {
    Clock.reset();
    await db.close();
    if (await tempRoot.exists()) {
      await tempRoot.delete(recursive: true);
    }
  });

  group('Rev 6.43 Batch D Part 2 — Simple Mode (D106), Advances (D95) & Streamed BackupReader (D107)', () {
    test('D106 Simple mode: auto-backup waits until mode chosen; raw .json + plain .jpg + 2x dbSize guard leaves no .part or cache files', () async {
      const folder = BackupFolderRef(uriOrPath: 'mem://d106', displayName: 'd106');
      await coordinator.setBackupFolder(folder);

      final b = await borrowerRepo.insertBorrowerWithSequence(
        name: 'Simple Mode Borrower',
        phone: '9876543210',
      );
      final rec = await recordRepo.insertRecordWithSequence(
        RecordDraft(
          type: RecordType.borrower,
          borrowerId: b.id,
          startDate: const DateOnly(2026, 9, 1),
          principalAmount: const Money(500000),
          interestRate: 200,
        ),
        const [],
      );
      // Save sharded borrower photo directly on disk & reference it
      const photoRel = 'borrowers/2026-09/CUST26-27-01_test1234.jpg';
      final photoFile = File(photoStore.resolveFullPath(photoRel));
      await photoFile.parent.create(recursive: true);
      await photoFile.writeAsBytes(_minimalJpegBytes(), flush: true);
      await (db.update(db.borrowers)..where((row) => row.id.equals(b.id)))
          .write(const drift_db.BorrowersCompanion(photoFile: Value(photoRel)));
      expect(rec.id, isNotEmpty);

      // Before backupModeChosen == true: auto-backup skips cleanly (D106)
      var settings = await settingsRepo.getSettingsOnce();
      expect(settings.backupEncryptionEnabled, isFalse);
      expect(settings.backupModeChosen, isFalse);
      expect(await coordinator.runAutoBackupOnLaunch(), isNull);

      // Choose Simple mode explicitly
      await coordinator.chooseSimpleBackupMode();
      settings = await settingsRepo.getSettingsOnce();
      expect(settings.backupModeChosen, isTrue);
      expect(settings.backupEncryptionEnabled, isFalse);

      // Create dummy sqlite file of 4 MB so 2 * dbSize = 8 MB vs 1 * dbSize = 4 MB
      const fourMb = 4 * 1024 * 1024;
      final dummySqlite = File(p.join(appRootPath, 'moneylending.sqlite'));
      await dummySqlite.parent.create(recursive: true);
      final raf = await dummySqlite.open(mode: FileMode.write);
      await raf.setPosition(fourMb - 1);
      await raf.writeByte(0);
      await raf.close();

      // 5 MB + 50 MB margin passes 1x (54 MB) but fails Simple mode 2x (58 MB)
      const fiftyMb = 50 * 1024 * 1024;
      diskSpace.backupFolderBytes = fiftyMb + (5 * 1024 * 1024);
      diskSpace.appVolumeBytes = fiftyMb + (20 * 1024 * 1024);

      await expectLater(
        coordinator.runFolderBackup(),
        throwsA(isA<InsufficientDiskSpaceException>()),
      );

      // Zero .part or cache files left behind after InsufficientDiskSpaceException
      final backupsAfterFail = await fakeExchange.listFiles(folder, 'Backups');
      expect(backupsAfterFail, isEmpty);
      final stageDir = Directory(p.join(tempRoot.path, 'cache', 'backup_stage'));
      if (await stageDir.exists()) {
        expect(stageDir.listSync(), isEmpty);
      }

      // Grant sufficient free space (>= 58 MB) -> raw .json + plain .jpg + zero keyinfo.mlkey
      diskSpace.backupFolderBytes = fiftyMb + (16 * 1024 * 1024);
      final res = await coordinator.runFolderBackup();
      expect(res.isEncrypted, isFalse);
      expect(res.fileName.endsWith('.json'), isTrue);
      expect(res.copiedPhotos, equals(1));

      final backupEntries = await fakeExchange.listFiles(folder, 'Backups');
      expect(
        backupEntries.any((e) => e.name.startsWith('keyinfo')),
        isFalse,
      );
      final rawBytes =
          await fakeExchange.readBytes(folder, 'Backups', res.fileName);
      expect(BackupEnvelopeCodec.detectFormat(rawBytes), BackupWireFormat.plainJson);
      expect(utf8.decode(rawBytes).startsWith('{"backupVersion":"1.7",'), isTrue);

      final photoEntries =
          await fakeExchange.listFiles(folder, 'Photos/borrowers/2026-09');
      expect(photoEntries.map((e) => e.name), contains('CUST26-27-01_test1234.jpg'));
      expect(
        photoEntries.any((e) => e.name.endsWith('.enc')),
        isFalse,
      );
    });

    test('D95 & D107: Streamed BackupReader Pass 1+2 restores Simple .json and Secure .mlbak, preserves advances & retires lost advanceIds', () async {
      const folder = BackupFolderRef(uriOrPath: 'mem://d107', displayName: 'd107');
      await coordinator.setBackupFolder(folder);
      await coordinator.setupNewBackupKey(folder: folder, pbkdf2Iterations: 1000);

      final b = await borrowerRepo.insertBorrowerWithSequence(
        name: 'Adv Restore Borrower',
        phone: '9876543211',
      );
      final rec = await recordRepo.insertRecordWithSequence(
        RecordDraft(
          type: RecordType.borrower,
          borrowerId: b.id,
          startDate: const DateOnly(2026, 7, 1),
          principalAmount: const Money(1000000),
          interestRate: 200,
        ),
        const [],
      );
      const photoRel = 'borrowers/2026-09/CUST26-27-01_secphoto.jpg';
      final photoFile = File(photoStore.resolveFullPath(photoRel));
      await photoFile.parent.create(recursive: true);
      await photoFile.writeAsBytes(_minimalJpegBytes(), flush: true);
      await (db.update(db.borrowers)..where((row) => row.id.equals(b.id)))
          .write(const drift_db.BorrowersCompanion(photoFile: Value(photoRel)));

      final adv1 = await recordRepo.addAdvance(
        recordId: rec.id,
        draft: const domain_adv.AdvanceDraft(
          amount: Money(500000),
          date: DateOnly(2026, 7, 10),
          notes: 'Top up one',
        ),
        loadedUpdatedAt: rec.updatedAt,
        today: const DateOnly(2026, 9, 20),
      );
      expect(adv1.advanceId, equals('ADV072601'));

      // 1. Secure .mlbak folder backup
      final encBackup = await coordinator.runFolderBackup();
      expect(encBackup.isEncrypted, isTrue);
      expect(encBackup.fileName.endsWith('.mlbak'), isTrue);

      // Mutate device DB AFTER backup: add a second advance (ADV082601) that isn't in encBackup
      final loaded = (await recordRepo.getRecordById(rec.id))!;
      final advLost = await recordRepo.addAdvance(
        recordId: rec.id,
        draft: const domain_adv.AdvanceDraft(
          amount: Money(200000),
          date: DateOnly(2026, 8, 5),
        ),
        loadedUpdatedAt: loaded.updatedAt,
        today: const DateOnly(2026, 9, 20),
      );
      expect(advLost.advanceId, equals('ADV082601'));

      // 2. Restore Secure .mlbak via copyToAppFile + BackupReader Pass 1 + Pass 2
      final restoreCache = Directory(p.join(tempRoot.path, 'restore_cache'));
      final cachedEnc = File(p.join(restoreCache.path, encBackup.fileName));
      await restoreService.copyBackupFileToCache(
        folder,
        encBackup.fileName,
        cachedEnc.path,
      );
      final previewRes = await restoreService.preparePreviewFromFile(
        cachedEnc,
        sourceLabel: encBackup.fileName,
        cacheDir: restoreCache,
        folder: folder,
      );
      expect(previewRes.streamedPass1, isNotNull);
      expect(previewRes.unwrappedV17, isNotNull);
      expect(previewRes.validated, isNull);
      expect(previewRes.preview.hasManifest, isTrue);
      expect(previewRes.preview.incomingPhotoCount, equals(1));

      final outcome = await restoreService.executeStreamedV17Restore(
        unwrappedV17: previewRes.unwrappedV17!,
        pass1: previewRes.streamedPass1!,
        folder: folder,
      );
      expect(outcome.restoredRecords, equals(1));
      expect(outcome.restoredPhotos, equals(1));
      expect(outcome.dataCheckIssuesAfterRestore, isNull);

      final restoredRec = (await recordRepo.getRecordById(rec.id))!;
      expect(restoredRec.advances.length, equals(1));
      expect(restoredRec.advances.single.advanceId, equals('ADV072601'));
      expect(restoredRec.advances.single.amount, equals(const Money(500000)));
      expect(restoredRec.advances.single.notes, equals('Top up one'));

      // Safety copy in Secure mode uses .mlbak
      final safeties = await restoreService.listSafetyCopies();
      expect(safeties.single.fileName.endsWith('.mlbak'), isTrue);

      // Lost advance ADV082601 retired with IdKind.advance
      final retiredAdv = await (db.select(db.retiredIds)
            ..where((r) => r.kind.equalsValue(IdKind.advance)))
          .get();
      expect(retiredAdv.map((r) => r.displayId), contains('ADV082601'));

      // Audit restore entry includes restoredAdvances: 1
      final audits = await auditRepo.getAuditPage(pageSize: 10);
      final restoreAudit =
          audits.firstWhere((e) => e.action == AuditAction.restore);
      final restoreJson =
          jsonDecode(restoreAudit.newValue!) as Map<String, Object?>;
      expect(restoreJson['restoredAdvances'], equals(1));

      // 3. Also test Simple-mode plain safety copy + BackupReader Simple .json restore
      await coordinator.chooseSimpleBackupMode();
      Clock.setTestDateTime(DateTime(2026, 9, 20, 10, 5, 0));
      final plainBackup = await coordinator.runFolderBackup();
      expect(plainBackup.isEncrypted, isFalse);
      expect(plainBackup.fileName.endsWith('.json'), isTrue);

      final cachedPlain = File(p.join(restoreCache.path, plainBackup.fileName));
      await restoreService.copyBackupFileToCache(
        folder,
        plainBackup.fileName,
        cachedPlain.path,
      );
      final plainPrep = await restoreService.preparePreviewFromFile(
        cachedPlain,
        sourceLabel: plainBackup.fileName,
        cacheDir: restoreCache,
        folder: folder,
      );
      expect(plainPrep.streamedPass1, isNotNull);
      Clock.setTestDateTime(DateTime(2026, 9, 20, 10, 6, 0));
      await restoreService.executeStreamedV17Restore(
        unwrappedV17: plainPrep.unwrappedV17!,
        pass1: plainPrep.streamedPass1!,
        folder: folder,
      );
      // In Simple mode, newest safety copy is plain .json (even though stored key exists!)
      final safetiesAfterSimple = await restoreService.listSafetyCopies();
      expect(safetiesAfterSimple.first.fileName.endsWith('.json'), isTrue);
    });

    test('D107 rejects tampered 1.7 manifest/payload and rejects > 32 MB legacy (<= 1.6) files with BackupFileTooLargeException', () async {
      const folder = BackupFolderRef(uriOrPath: 'mem://tamper', displayName: 'tamper');
      await coordinator.setBackupFolder(folder);
      await coordinator.chooseSimpleBackupMode();

      final b = await borrowerRepo.insertBorrowerWithSequence(name: 'Tamper B');
      await recordRepo.insertRecordWithSequence(
        RecordDraft(
          type: RecordType.borrower,
          borrowerId: b.id,
          startDate: const DateOnly(2026, 9, 1),
          principalAmount: const Money(100000),
          interestRate: 100,
        ),
        const [],
      );

      final res = await coordinator.runFolderBackup();
      final bytes = await fakeExchange.readBytes(folder, 'Backups', res.fileName);

      // Tamper one byte inside payload before ,"manifest":{
      final badBytes = Uint8List.fromList(bytes);
      final idx = utf8.decode(badBytes).indexOf('Tamper B');
      expect(idx, greaterThan(0));
      badBytes[idx] = 0x58; // 'X'

      final cacheDir = Directory(p.join(tempRoot.path, 'tamper_cache'));
      await cacheDir.create(recursive: true);
      final tamperedFile = File(p.join(cacheDir.path, 'tampered_17.json'));
      await tamperedFile.writeAsBytes(badBytes, flush: true);

      await expectLater(
        restoreService.preparePreviewFromFile(
          tamperedFile,
          sourceLabel: 'tampered_17.json',
          cacheDir: cacheDir,
        ),
        throwsA(isA<BackupDamagedException>()),
      );

      // Legacy 1.6 file > 32 MB throws BackupFileTooLargeException
      final bigLegacyFile = File(p.join(cacheDir.path, 'legacy_33mb.json'));
      final raf = await bigLegacyFile.open(mode: FileMode.write);
      await raf.writeFrom(utf8.encode('{"backupVersion":"1.6","records":[]}'));
      await raf.setPosition(LedgerCaps.maxLegacyImportFileBytes);
      await raf.writeByte(0x20); // length = 32 MB + 1
      await raf.close();

      await expectLater(
        restoreService.preparePreviewFromFile(
          bigLegacyFile,
          sourceLabel: 'legacy_33mb.json',
          cacheDir: cacheDir,
        ),
        throwsA(isA<BackupFileTooLargeException>()),
      );
    });
  });
}

extension<T> on T {
  R let<R>(R Function(T it) fn) => fn(this);
}
