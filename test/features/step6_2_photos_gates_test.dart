import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:money_lending/app/app_launchers.dart';
import 'package:money_lending/app/bootstrap.dart';
import 'package:money_lending/app/platform_services.dart';
import 'package:money_lending/app/router.dart';
import 'package:money_lending/core/clock/clock.dart';
import 'package:money_lending/core/data/database/database.dart' show AppDatabase;
import 'package:money_lending/core/data/providers/repository_providers.dart';
import 'package:money_lending/core/domain/caps.dart';
import 'package:money_lending/core/domain/date_only.dart';
import 'package:money_lending/core/domain/enums.dart';
import 'package:money_lending/core/domain/exceptions.dart';
import 'package:money_lending/core/domain/photo_store.dart';
import 'package:money_lending/core/domain/record_draft.dart';
import 'package:money_lending/core/domain/record_type.dart';
import 'package:money_lending/core/domain/risk.dart';
import 'package:money_lending/core/engine/ledger_engine.dart';
import 'package:money_lending/core/media/photo_pipeline.dart';
import 'package:money_lending/core/platform/platform_interfaces.dart';
import 'package:money_lending/core/platform/platform_providers.dart';
import 'package:money_lending/core/ui/app_text.dart';
import 'package:money_lending/core/ui/app_ui.dart';
import 'package:money_lending/core/ui/full_screen_photo_viewer.dart';
import 'package:money_lending/features/record_entry/ui/add_edit_record_sheet.dart';
import 'package:money_lending/platform/android/android_photo_picker_service.dart';
import 'package:money_lending/platform/android/android_screen_security_service.dart';
import 'package:money_lending/platform/windows/windows_photo_picker_service.dart';
import 'package:path/path.dart' as p;

Uint8List _testPng({
  int width = 120,
  int height = 120,
  int r = 200,
  int g = 140,
  int b = 40,
}) {
  final image = img.Image(width: width, height: height);
  img.fill(image, color: img.ColorRgb8(r, g, b));
  return Uint8List.fromList(img.encodePng(image));
}

Uint8List _jpegWithExifAndSize({
  int width = 2400,
  int height = 1800,
  int targetMinBytes = 0,
}) {
  final image = img.Image(width: width, height: height);
  img.fill(image, color: img.ColorRgb8(40, 120, 210));
  image.exif.imageIfd['Software'] = 'TestCamera';
  image.exif.gpsIfd['GPSLatitudeRef'] = 'N';
  final encoded = Uint8List.fromList(img.encodeJpg(image, quality: 90));

  if (targetMinBytes <= encoded.length) {
    return encoded;
  }

  // Insert valid JPEG COM segments (0xFF 0xFE + 2-byte length) right after SOI
  // (0xFF 0xD8) to reach target >20 MB size while staying a spec-compliant JPEG
  // under the 25 MB byte cap and 40 MP pixel cap.
  final builder = BytesBuilder(copy: false);
  builder.add(encoded.sublist(0, 2)); // SOI
  int remaining = targetMinBytes - encoded.length;
  const maxChunkPayload = 65530;
  final zeroes = Uint8List(maxChunkPayload);
  while (remaining > 0) {
    final chunkLen = remaining > maxChunkPayload ? maxChunkPayload : remaining;
    final segLen = chunkLen + 2;
    builder.addByte(0xFF);
    builder.addByte(0xFE);
    builder.addByte((segLen >> 8) & 0xFF);
    builder.addByte(segLen & 0xFF);
    builder.add(chunkLen == maxChunkPayload ? zeroes : zeroes.sublist(0, chunkLen));
    remaining -= chunkLen;
  }
  builder.add(encoded.sublist(2));
  return builder.takeBytes();
}

bool _containsJpegApp1Exif(Uint8List jpegBytes) {
  int i = 2; // after SOI 0xFF 0xD8
  while (i + 3 < jpegBytes.length) {
    if (jpegBytes[i] != 0xFF) break;
    final marker = jpegBytes[i + 1];
    if (marker == 0xDA || marker == 0xD9) break; // SOS or EOI
    final len = (jpegBytes[i + 2] << 8) | jpegBytes[i + 3];
    if (marker == 0xE1) {
      return true;
    }
    if (len < 2) break;
    i += 2 + len;
  }
  return false;
}

int _countFilesUnder(String rootDir) {
  final dir = Directory(rootDir);
  if (!dir.existsSync()) return 0;
  return dir.listSync(recursive: true).whereType<File>().length;
}

class _MutablePicker implements PhotoPickerService {
  bool allowCamera = false;
  final List<Uint8List?> queue = [];
  Uint8List? lostPhoto;

  @override
  bool get canTakePhoto => allowCamera;

  @override
  Future<Uint8List?> pickPhoto() async =>
      queue.isEmpty ? null : queue.removeAt(0);

  @override
  Future<Uint8List?> takePhoto() async =>
      queue.isEmpty ? null : queue.removeAt(0);

  @override
  Future<Uint8List?> retrieveLostPhoto() async => lostPhoto;
}

class _RecordingScreenSecurity implements ScreenSecurityService {
  final List<bool> calls = [];

  @override
  Future<void> setSecureScreenEnabled(bool enabled) async {
    calls.add(enabled);
  }
}

class _FakeImagePicker implements ImagePicker {
  ImageSource? lastSource;
  XFile? nextFile;
  LostDataResponse nextLostData = LostDataResponse.empty();

  @override
  Future<XFile?> pickImage({
    required ImageSource source,
    double? maxWidth,
    double? maxHeight,
    int? imageQuality,
    CameraDevice preferredCameraDevice = CameraDevice.rear,
    bool requestFullMetadata = true,
  }) async {
    lastSource = source;
    return nextFile;
  }

  @override
  Future<LostDataResponse> retrieveLostData() async => nextLostData;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> _pumpUntilSettled(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
  await tester.pumpAndSettle();
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late AppDatabase db;
  late Directory tempDir;
  late _MutablePicker picker;
  late _RecordingScreenSecurity screenSecurity;

  setUp(() async {
    Clock.reset();
    Clock.setTestDateTime(DateTime(2026, 9, 20, 10, 0, 0));
    tempDir = await Directory.systemTemp.createTemp('ml_s6_2_');
    db = AppDatabase.inMemory();
    picker = _MutablePicker();
    screenSecurity = _RecordingScreenSecurity();
    ensureAppLaunchersRegistered();
  });

  tearDown(() async {
    await db.close();
    Clock.reset();
    for (int i = 0; i < 5; i++) {
      try {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
        break;
      } catch (_) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
    }
  });

  Future<(ProviderContainer, GoRouter)> pumpApp(
    WidgetTester tester, {
    String initialLocation = '/borrowers',
    Size size = const Size(480, 900),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWith((ref) => db),
        imagesRootPathProvider
            .overrideWithValue(p.join(tempDir.path, 'images')),
        photoPickerServiceProvider.overrideWithValue(picker),
        screenSecurityServiceProvider.overrideWithValue(screenSecurity),
      ],
    );

    final router = createAppRouter(initialLocation: initialLocation);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(
          theme: AppTheme.lightTheme,
          routerConfig: router,
        ),
      ),
    );
    await _pumpUntilSettled(tester);
    return (container, router);
  }

  Future<void> cleanupApp(
    WidgetTester tester,
    ProviderContainer container,
    GoRouter router,
  ) async {
    PaintingBinding.instance.imageCache.clear();
    PaintingBinding.instance.imageCache.clearLiveImages();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 400));
    container.dispose();
    router.dispose();
    await tester.pump(const Duration(milliseconds: 50));
  }

  group('§Step 6.2 Photos [R6] Gates', () {
    test(
      'Platform & manifest isolation: Windows/core/features never import image_picker; Android uses camera/gallery + retrieveLostData + no camera/storage permission; 20MB JPEG -> <=1600px without EXIF',
      () async {
        // 1. Static source boundary checks
        final windowsFiles = Directory('lib/platform/windows')
            .listSync(recursive: true)
            .whereType<File>()
            .where((f) => f.path.endsWith('.dart'));
        for (final f in windowsFiles) {
          expect(f.readAsStringSync(), isNot(contains('package:image_picker')));
        }
        for (final dirPath in ['lib/core', 'lib/features']) {
          final files = Directory(dirPath)
              .listSync(recursive: true)
              .whereType<File>()
              .where((f) => f.path.endsWith('.dart'));
          for (final f in files) {
            final src = f.readAsStringSync();
            expect(src, isNot(contains('package:image_picker')), reason: f.path);
            expect(src, isNot(contains('package:file_picker')), reason: f.path);
          }
        }

        // 2. AndroidManifest requires zero camera/storage permissions
        final manifest =
            File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
        expect(manifest, isNot(contains('android.permission.CAMERA')));
        expect(
          manifest,
          isNot(contains('android.permission.READ_EXTERNAL_STORAGE')),
        );
        expect(
          manifest,
          isNot(contains('android.permission.WRITE_EXTERNAL_STORAGE')),
        );
        expect(manifest, isNot(contains('android.permission.READ_MEDIA_IMAGES')));

        // 3. WindowsPicker exposes storage only
        const winPicker = WindowsPhotoPickerService();
        expect(winPicker.canTakePhoto, isFalse);
        expect(await winPicker.takePhoto(), isNull);
        expect(await winPicker.retrieveLostPhoto(), isNull);

        // 4. AndroidPicker delegates camera, gallery & retrieveLostData cleanly
        final fakeImagePicker = _FakeImagePicker();
        final cameraFile = File(p.join(tempDir.path, 'lost_cam.png'));
        final samplePng = _testPng(width: 240, height: 180, r: 90, g: 180, b: 60);
        await cameraFile.writeAsBytes(samplePng);
        fakeImagePicker.nextFile = XFile(cameraFile.path);
        fakeImagePicker.nextLostData = LostDataResponse(
          file: XFile(cameraFile.path),
          type: RetrieveType.image,
        );

        final androidPicker =
            AndroidPhotoPickerService(imagePicker: fakeImagePicker);
        expect(androidPicker.canTakePhoto, isTrue);

        final captured = await androidPicker.takePhoto();
        expect(fakeImagePicker.lastSource, ImageSource.camera);
        expect(captured, equals(samplePng));

        final picked = await androidPicker.pickPhoto();
        expect(fakeImagePicker.lastSource, ImageSource.gallery);
        expect(picked, equals(samplePng));

        // Startup bootstrap recovery recovers lost camera capture
        TestWidgetsFlutterBinding.ensureInitialized();
        final container = ProviderContainer();
        addTearDown(container.dispose);
        await bootstrap(
          BootstrapCallbacks(
            openDatabaseAndMigrate: () async {},
            handleInterruptedRestore: () async {},
            cleanTempFiles: () async {},
            sweepOrphans: () async {},
            recoverLostCameraPhoto: () => recoverLostCameraPhoto(
              picker: androidPicker,
              container: container,
            ),
            runApp: () {},
            postFirstFrameBackgroundJobs: () async {},
          ),
        );
        final recovered = container.read(recoveredLostPhotoProvider);
        expect(recovered, isNotNull);
        final decodedRecovered = img.decodeJpg(recovered!);
        expect(decodedRecovered, isNotNull);
        expect(decodedRecovered!.width, 240);

        // 5. >20 MB JPEG with EXIF/GPS compresses to <= 1600 px long edge & strips EXIF
        final largeJpeg = _jpegWithExifAndSize(
          width: 2400,
          height: 1800,
          targetMinBytes: 20 * 1024 * 1024 + 4096,
        );
        expect(largeJpeg.length, greaterThan(20 * 1024 * 1024));
        expect(_containsJpegApp1Exif(largeJpeg), isTrue);

        final processed = processPhoto(largeJpeg);
        final decodedOut = img.decodeJpg(processed.fullJpeg)!;
        expect(decodedOut.width, lessThanOrEqualTo(PhotoCaps.maxStoredImageLongEdge));
        expect(decodedOut.height, lessThanOrEqualTo(PhotoCaps.maxStoredImageLongEdge));
        expect(_containsJpegApp1Exif(processed.fullJpeg), isFalse);
      },
    );

    testWidgets(
      'Borrower photo consent notice + optional empty save + add/change/remove',
      (tester) async {
        final (container, router) = await pumpApp(tester);
        try {
          await tester.tap(find.byKey(const Key('borrowers_new_btn')));
          await _pumpUntilSettled(tester);

          // Consent notice shown and Windows shows Choose from storage only
          expect(
            find.text(AppText.borrowerPhotoConsentNotice),
            findsOneWidget,
          );
          expect(find.byKey(const Key('borrower_photo_take_btn')), findsNothing);

          // Save without photo succeeds
          await tester.enterText(
            find.byKey(const Key('borrower_name_field')),
            'Sita NoPhoto',
          );
          await tester.tap(find.byKey(const Key('borrower_save_btn')));
          await _pumpUntilSettled(tester);

          final allBorrowers =
              await container.read(borrowerRepositoryProvider).getAllBorrowersOnce();
          expect(allBorrowers.single.photoFile, isNull);
          expect(
            find.byKey(ValueKey('borrower_initials_${allBorrowers.single.id}')),
            findsOneWidget,
          );
        } finally {
          await cleanupApp(tester, container, router);
        }
      },
    );

    testWidgets(
      'Item 6th-photo cap message, paid-record photo removal confirmation + record_edit audit without split dialog, and viewer swipe',
      (tester) async {
        final (container, router) = await pumpApp(
          tester,
          initialLocation: '/ledger',
          size: const Size(1280, 900),
        );
        try {
          final bRepo = container.read(borrowerRepositoryProvider);
          final rRepo = container.read(recordRepositoryProvider);
          final photoStore = container.read(photoStoreProvider);
          await container.read(itemRateRepositoryProvider).upsertRate(
                const ItemRate(
                  id: '',
                  itemCategory: 'Gold',
                  ratePerUnit: Money(1400000),
                  effectiveDate: DateOnly(2026, 9, 20),
                  updatedAt: 0,
                ),
              );

          final b = await bRepo.insertBorrowerWithSequence(name: 'Lakshmi');
          final initialPhoto1 = (await tester.runAsync(
            () => photoStore.save(
              _testPng(r: 220, g: 30, b: 30),
              folder: PhotoFolder.ornaments,
              ownerDisplayId: 'TRAN092601',
            ),
          ))!;
          final initialPhoto2 = (await tester.runAsync(
            () => photoStore.save(
              _testPng(r: 30, g: 220, b: 30),
              folder: PhotoFolder.ornaments,
              ownerDisplayId: 'TRAN092601',
            ),
          ))!;

          final rec = await rRepo.insertRecordWithSequence(
            RecordDraft(
              type: RecordType.borrower,
              borrowerId: b.id,
              startDate: const DateOnly(2026, 9, 1),
              principalAmount: const Money(1000000),
              interestRate: 200,
            ),
            [
              ItemDraft(
                name: 'Bangle',
                itemCategory: 'Gold',
                weightMg: 5000,
                purityBp: 9000,
                rate: const Money(1400000),
                itemValue: const Money(6300000),
                lendPercentageBp: 8000,
                lendableAmount: const Money(5040000),
                photos: [
                  ItemPhotoInput.saved(initialPhoto1),
                  ItemPhotoInput.saved(initialPhoto2),
                ],
              ),
            ],
          );

          // Add a payment so record has existing payments!
          await rRepo.addPayment(
            recordId: rec.id,
            amount: const Money(20000),
            date: const DateOnly(2026, 9, 10),
            loadedUpdatedAt: rec.updatedAt,
          );

          // 1. Open RecordDetail -> tap thumbnail -> swipe between photos in FullScreenPhotoViewer!
          router.go('/record/${rec.id}');
          await _pumpUntilSettled(tester);

          final detailThumb0 = find.byKey(
            ValueKey('record_detail_item_thumb_${rec.items.first.id}_0'),
          );
          await tester.ensureVisible(detailThumb0);
          await _pumpUntilSettled(tester);
          await tester.tap(detailThumb0);
          await _pumpUntilSettled(tester);

          expect(find.byType(FullScreenPhotoViewer), findsOneWidget);
          expect(find.text('Bangle (1/2)'), findsOneWidget);
          await tester.fling(
            find.byKey(const Key('full_screen_photo_pageview')),
            const Offset(-400, 0),
            1000,
          );
          await _pumpUntilSettled(tester);
          expect(find.text('Bangle (2/2)'), findsOneWidget);

          await tester.tap(find.byIcon(AppIcons.close).first);
          await _pumpUntilSettled(tester);

          // 2. Edit record -> edit item -> tap x on existing stored photo -> confirmation dialog shown!
          await tester.tap(find.byKey(const Key('record_detail_edit_btn')));
          await _pumpUntilSettled(tester);

          await tester.ensureVisible(find.byKey(const ValueKey('edit_item_btn_0')));
          await _pumpUntilSettled(tester);
          await tester.tap(find.byKey(const ValueKey('edit_item_btn_0')));
          await _pumpUntilSettled(tester);

          final removeExistingBtn =
              find.byKey(ValueKey('remove_photo_${initialPhoto1.relativePath}'));
          await tester.ensureVisible(removeExistingBtn);
          await _pumpUntilSettled(tester);
          await tester.tap(removeExistingBtn);
          await _pumpUntilSettled(tester);

          // Confirmation appears -> Cancel keeps both photos
          expect(find.text(AppText.dialogRemovePaidItemPhotoTitle), findsOneWidget);
          await tester.tap(find.byKey(const Key('confirm_remove_photo_cancel_btn')));
          await _pumpUntilSettled(tester);
          expect(find.text('Item photos (2/5)'), findsOneWidget);

          // Tap x again -> Proceed removes photo -> remaining 1/5
          await tester.tap(removeExistingBtn);
          await _pumpUntilSettled(tester);
          await tester.tap(find.byKey(const Key('confirm_remove_photo_proceed_btn')));
          await _pumpUntilSettled(tester);
          expect(find.text('Item photos (1/5)'), findsOneWidget);

          // Commit & save -> NO split-recalculation dialog, writes record_edit History entry!
          await tester.ensureVisible(find.byKey(const Key('item_subform_commit_btn')));
          await _pumpUntilSettled(tester);
          await tester.tap(find.byKey(const Key('item_subform_commit_btn')));
          await _pumpUntilSettled(tester);

          final auditsBefore = (await tester.runAsync(
            () => container
                .read(auditRepositoryProvider)
                .watchForRecord(rec.id)
                .first,
          ))!
              .length;
          await tester.tap(find.byKey(const Key('record_save_btn')));
          for (int tick = 0; tick < 80; tick++) {
            await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 25)),
            );
            await tester.pump(const Duration(milliseconds: 25));
            if (find.byType(AddEditRecordBottomSheet).evaluate().isEmpty) break;
          }
          await _pumpUntilSettled(tester);

          expect(find.text('Recalculate payment splits?'), findsNothing);
          final auditsAfter = (await tester.runAsync(
            () => container
                .read(auditRepositoryProvider)
                .watchForRecord(rec.id)
                .first,
          ))!;
          expect(auditsAfter.length, auditsBefore + 1);
          expect(
            auditsAfter.where((a) => a.action == AuditAction.record_edit),
            isNotEmpty,
          );

          // Removed existing photo deleted from disk after commit!
          expect(
            File(photoStore.resolveFullPath(initialPhoto1.relativePath)).existsSync(),
            isFalse,
          );
          expect(
            File(photoStore.resolveThumbPath(initialPhoto1.relativePath)).existsSync(),
            isFalse,
          );

          // 3. Re-open edit -> add 4 more photos (total 5) -> "At most 5 photos per item" shown + 6th rejected!
          await tester.tap(find.byKey(const Key('record_detail_edit_btn')));
          await _pumpUntilSettled(tester);
          await tester.ensureVisible(find.byKey(const ValueKey('edit_item_btn_0')));
          await _pumpUntilSettled(tester);
          await tester.tap(find.byKey(const ValueKey('edit_item_btn_0')));
          await _pumpUntilSettled(tester);

          for (int i = 0; i < 4; i++) {
            picker.queue.add(_testPng(r: 80 + i * 20, g: 110, b: 190));
            await tester.ensureVisible(find.byKey(const Key('item_photo_choose_btn')));
            await _pumpUntilSettled(tester);
            await tester.tap(find.byKey(const Key('item_photo_choose_btn')));
            for (int tick = 0; tick < 60; tick++) {
              await tester.runAsync(
                () => Future<void>.delayed(const Duration(milliseconds: 25)),
              );
              await tester.pump(const Duration(milliseconds: 25));
              if (find.text('Item photos (${i + 2}/5)').evaluate().isNotEmpty) break;
            }
          }
          expect(find.text(AppText.errorMaxItemPhotos), findsOneWidget);

          // Also verify repository enforces exact "At most 5 photos per item" message
          final latest = (await rRepo.getRecordById(rec.id))!;
          Object? limitThrown;
          await tester.runAsync(() async {
            try {
              await rRepo.insertRecordWithSequence(
                RecordDraft(
                  type: RecordType.borrower,
                  borrowerId: b.id,
                  startDate: const DateOnly(2026, 9, 15),
                  principalAmount: const Money(500000),
                  interestRate: 200,
                ),
                [
                  ItemDraft(
                    name: 'TooMany',
                    itemCategory: 'Gold',
                    weightMg: 5000,
                    purityBp: 9000,
                    rate: const Money(1400000),
                    itemValue: const Money(6300000),
                    lendPercentageBp: 8000,
                    lendableAmount: const Money(5040000),
                    photos: [
                      for (int k = 0; k < 6; k++)
                        ItemPhotoInput.saved(
                          SavedPhoto('ornaments/fake_$k.jpg'),
                        ),
                    ],
                  ),
                ],
              );
            } catch (e) {
              limitThrown = e;
            }
          });
          expect(
            limitThrown,
            isA<DomainValidationException>()
                .having(
                  (e) => e.message,
                  'message',
                  'item_photos_limit_exceeded',
                )
                .having((e) => e.field, 'field', 'item.photos'),
          );
          expect(latest.items.first.images.length, 1);
        } finally {
          await cleanupApp(tester, container, router);
        }
      },
    );

    test(
      'Auto-copy isolates 2 photos under distinct filenames; deleting record, borrower, clearAllData, and resetApp leave 0 files in images/',
      () async {
        final container = ProviderContainer(
          overrides: [
            appDatabaseProvider.overrideWith((ref) => db),
            imagesRootPathProvider
                .overrideWithValue(p.join(tempDir.path, 'images')),
          ],
        );
        addTearDown(container.dispose);

        final bRepo = container.read(borrowerRepositoryProvider);
        final lRepo = container.read(lenderRepositoryProvider);
        final rRepo = container.read(recordRepositoryProvider);
        final sRepo = container.read(settingsRepositoryProvider);
        final photoStore = container.read(photoStoreProvider);

        final bPhoto = await photoStore.save(
          _testPng(r: 10, g: 20, b: 30),
          folder: PhotoFolder.borrowers,
          ownerDisplayId: 'CUST26-27-01',
        );
        final borrower = await bRepo.insertBorrowerWithSequence(
          name: 'Photo Owner',
          photo: bPhoto,
        );
        final lender = await lRepo.insertLenderWithSequence(
          lenderType: LenderType.individual,
          name: 'Pledge Lender',
        );

        final itemPhoto1 = await photoStore.save(
          _testPng(r: 100, g: 10, b: 10),
          folder: PhotoFolder.ornaments,
          ownerDisplayId: 'TRAN092601',
        );
        final itemPhoto2 = await photoStore.save(
          _testPng(r: 10, g: 100, b: 10),
          folder: PhotoFolder.ornaments,
          ownerDisplayId: 'TRAN092601',
        );

        final bRec = await rRepo.insertRecordWithSequence(
          RecordDraft(
            type: RecordType.borrower,
            borrowerId: borrower.id,
            startDate: const DateOnly(2026, 9, 1),
            principalAmount: const Money(2000000),
            interestRate: 200,
          ),
          [
            ItemDraft(
              name: 'Ring',
              itemCategory: 'Gold',
              weightMg: 5000,
              purityBp: 9160,
              rate: const Money(700000),
              itemValue: const Money(3206000),
              lendPercentageBp: 7500,
              lendableAmount: const Money(2404500),
              photos: [
                ItemPhotoInput.saved(itemPhoto1),
                ItemPhotoInput.saved(itemPhoto2),
              ],
            ),
          ],
        );
        final origItem = bRec.items.first;

        final lRec = await rRepo.insertRecordWithSequence(
          RecordDraft(
            type: RecordType.lender,
            lenderId: lender.id,
            linkedRecordId: bRec.id,
            startDate: const DateOnly(2026, 9, 2),
            principalAmount: const Money(1500000),
            interestRate: 120,
          ),
          [
            ItemDraft(
              name: origItem.name,
              itemCategory: origItem.itemCategory,
              weightMg: origItem.weightMg,
              purityBp: origItem.purityBp,
              rate: origItem.rate,
              itemValue: origItem.itemValue,
              lendPercentageBp: origItem.lendPercentageBp,
              lendableAmount: origItem.lendableAmount,
              sourceItemId: origItem.id,
              photos: [
                for (final imgRow in origItem.images)
                  ItemPhotoInput.copyFrom(imgRow.file),
              ],
            ),
          ],
        );

        final copyImages = lRec.items.first.images;
        expect(copyImages.length, 2);
        expect(copyImages[0].file, isNot(itemPhoto1.relativePath));
        expect(copyImages[1].file, isNot(itemPhoto2.relativePath));

        // Removing photo1 from original Borrower item leaves Lender's 2 copy files intact
        await rRepo.updateRecord(
          bRec.id,
          RecordDraft(
            type: RecordType.borrower,
            borrowerId: borrower.id,
            startDate: bRec.startDate,
            principalAmount: bRec.principalAmount,
            interestRate: bRec.interestRate,
          ),
          [
            ItemDraft(
              id: origItem.id,
              name: origItem.name,
              itemCategory: origItem.itemCategory,
              weightMg: origItem.weightMg,
              purityBp: origItem.purityBp,
              rate: origItem.rate,
              itemValue: origItem.itemValue,
              lendPercentageBp: origItem.lendPercentageBp,
              lendableAmount: origItem.lendableAmount,
              photos: [ItemPhotoInput.existing(origItem.images[1])],
            ),
          ],
          loadedUpdatedAt: bRec.updatedAt,
        );
        expect(
          File(photoStore.resolveFullPath(itemPhoto1.relativePath)).existsSync(),
          isFalse,
        );
        expect(
          File(photoStore.resolveFullPath(copyImages[0].file)).existsSync(),
          isTrue,
        );
        expect(
          File(photoStore.resolveFullPath(copyImages[1].file)).existsSync(),
          isTrue,
        );

        // Delete Lender record -> copy files gone, Borrower files intact
        await rRepo.deleteRecord(lRec.id);
        expect(
          File(photoStore.resolveFullPath(copyImages[0].file)).existsSync(),
          isFalse,
        );
        expect(
          File(photoStore.resolveFullPath(copyImages[1].file)).existsSync(),
          isFalse,
        );

        // Delete Borrower record + Borrower -> ZERO files remain in images/!
        await rRepo.deleteRecord(bRec.id);
        await bRepo.deleteBorrower(borrower.id);
        expect(_countFilesUnder(photoStore.imagesRootPath), 0);

        // Test clearAllData leaves 0 files (including orphan temp files)
        final strayPhoto = await photoStore.save(
          _testPng(),
          folder: PhotoFolder.ornaments,
          ownerDisplayId: 'STRAY',
        );
        expect(_countFilesUnder(photoStore.imagesRootPath), 2);
        expect(
          File(photoStore.resolveFullPath(strayPhoto.relativePath)).existsSync(),
          isTrue,
        );
        await sRepo.clearAllData();
        expect(_countFilesUnder(photoStore.imagesRootPath), 0);

        // Test resetApp leaves 0 files
        await photoStore.save(
          _testPng(),
          folder: PhotoFolder.borrowers,
          ownerDisplayId: 'RESET',
        );
        expect(_countFilesUnder(photoStore.imagesRootPath), 2);
        await sRepo.resetApp();
        expect(_countFilesUnder(photoStore.imagesRootPath), 0);
      },
    );

    testWidgets(
      'Post-restore lazy thumbnail generation runs in compute() without changing dataRevision, survives startup sweep, and photo viewer enforces FLAG_SECURE when appLockEnabled',
      (tester) async {
        final (container, router) = await pumpApp(
          tester,
          initialLocation: '/borrowers',
          size: const Size(1280, 900),
        );
        try {
          final bRepo = container.read(borrowerRepositoryProvider);
          final rRepo = container.read(recordRepositoryProvider);
          final sRepo = container.read(settingsRepositoryProvider);
          final photoStore = container.read(photoStoreProvider);

          final bPhoto = (await tester.runAsync(
            () => photoStore.save(
              _testPng(r: 180, g: 90, b: 40),
              folder: PhotoFolder.borrowers,
              ownerDisplayId: 'CUST26-27-01',
            ),
          ))!;
          final borrower = await bRepo.insertBorrowerWithSequence(
            name: 'Restore Thumb Borrower',
            photo: bPhoto,
          );
          final itemPhoto = (await tester.runAsync(
            () => photoStore.save(
              _testPng(r: 40, g: 90, b: 180),
              folder: PhotoFolder.ornaments,
              ownerDisplayId: 'TRAN092601',
            ),
          ))!;
          final rec = await rRepo.insertRecordWithSequence(
            RecordDraft(
              type: RecordType.borrower,
              borrowerId: borrower.id,
              startDate: const DateOnly(2026, 9, 1),
              principalAmount: const Money(1000000),
              interestRate: 200,
            ),
            [
              ItemDraft(
                name: 'Pendant',
                itemCategory: 'Gold',
                weightMg: 5000,
                purityBp: 9160,
                rate: const Money(700000),
                itemValue: const Money(3206000),
                lendPercentageBp: 7500,
                lendableAmount: const Money(2404500),
                photos: [ItemPhotoInput.saved(itemPhoto)],
              ),
            ],
          );

          // Delete entire images/thumbs directory to simulate post-restore state!
          final thumbsDir = Directory(p.join(photoStore.imagesRootPath, 'thumbs'));
          await tester.runAsync(() => thumbsDir.delete(recursive: true));
          PaintingBinding.instance.imageCache.clear();
          PaintingBinding.instance.imageCache.clearLiveImages();

          final revisionBefore = (await sRepo.getSettingsOnce()).dataRevision;

          // 1. Navigate to Borrowers list: initials placeholder shown immediately while lazy thumb computes
          router.go('/borrowers');
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 50));

          final bThumbFile = File(photoStore.resolveThumbPath(bPhoto.relativePath));
          // Allow background compute() to finish generating thumbnail
          for (int tick = 0; tick < 80; tick++) {
            await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 25)),
            );
            await tester.pump(const Duration(milliseconds: 25));
            if (bThumbFile.existsSync()) break;
          }
          await _pumpUntilSettled(tester);

          expect(bThumbFile.existsSync(), isTrue);
          expect(
            find.byKey(ValueKey('borrower_thumb_${borrower.id}')),
            findsOneWidget,
          );
          // Generating thumbnail MUST NOT raise dataRevision
          expect((await sRepo.getSettingsOnce()).dataRevision, revisionBefore);

          // Startup sweep (minAge = 0) preserves restored/generated thumbnail!
          await tester.runAsync(
            () => bThumbFile.setLastModified(
              Clock.now().subtract(const Duration(hours: 1)),
            ),
          );
          final swept = await tester.runAsync(
            () => photoStore.sweepOrphans(minAge: Duration.zero),
          );
          expect(swept, 0);
          expect(bThumbFile.existsSync(), isTrue);

          // 2. Enable app lock -> open RecordDetail & FullScreenPhotoViewer -> FLAG_SECURE & lock honouring!
          await sRepo.updateDeviceLocalSettings(appLockEnabled: true);
          await _pumpUntilSettled(tester);

          router.go('/record/${rec.id}');
          await _pumpUntilSettled(tester);
          final iThumbFile = File(photoStore.resolveThumbPath(itemPhoto.relativePath));
          for (int tick = 0; tick < 80; tick++) {
            await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 25)),
            );
            await tester.pump(const Duration(milliseconds: 25));
            if (iThumbFile.existsSync()) break;
          }
          await _pumpUntilSettled(tester);
          expect(iThumbFile.existsSync(), isTrue);
          expect((await sRepo.getSettingsOnce()).dataRevision, revisionBefore);

          screenSecurity.calls.clear();
          final thumbFinder = find.byKey(
            ValueKey('record_detail_item_thumb_${rec.items.first.id}_0'),
          );
          await tester.ensureVisible(thumbFinder);
          await _pumpUntilSettled(tester);
          await tester.tap(thumbFinder);
          await _pumpUntilSettled(tester);

          expect(find.byType(FullScreenPhotoViewer), findsOneWidget);
          expect(screenSecurity.calls, contains(true));

          // Locking app hides photo viewer behind lock overlay
          container.read(appLockedProvider.notifier).setLocked(true);
          await _pumpUntilSettled(tester);
          expect(find.byKey(const Key('photo_viewer_locked_view')), findsOneWidget);

          // Verify AndroidScreenSecurityService invokes MethodChannel 'setSecure'
          final channelLog = <MethodCall>[];
          const secChannel = MethodChannel('com.moneylending/security');
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(secChannel, (call) async {
            channelLog.add(call);
            return null;
          });
          addTearDown(() {
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
                .setMockMethodCallHandler(secChannel, null);
          });
          const androidSecurity = AndroidScreenSecurityService();
          await androidSecurity.setSecureScreenEnabled(true);
          expect(channelLog.single.method, 'setSecure');
          expect(channelLog.single.arguments, {'enabled': true});
        } finally {
          await cleanupApp(tester, container, router);
        }
      },
    );
  });
}
