import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:money_lending/core/clock/clock.dart';
import 'package:money_lending/core/data/backup/backup_envelope.dart';
import 'package:money_lending/core/data/backup/backup_keyinfo.dart';
import 'package:money_lending/core/data/backup/backup_retention.dart';
import 'package:money_lending/core/data/backup/in_memory_file_exchange_service.dart';
import 'package:money_lending/core/domain/exceptions.dart';
import 'package:money_lending/core/platform/platform_interfaces.dart';
import 'package:path/path.dart' as p;

void main() {
  tearDown(Clock.reset);

  group('BackupEnvelopeCodec (D83, D86)', () {
    test('detectFormat identifies MLB1, gzip, plain JSON with BOM/whitespace, and unknown', () {
      expect(
        BackupEnvelopeCodec.detectFormat(
          Uint8List.fromList([0x4D, 0x4C, 0x42, 0x31, 0x01]),
        ),
        BackupWireFormat.envelopeV1,
      );
      expect(
        BackupEnvelopeCodec.detectFormat(
          Uint8List.fromList([0x1F, 0x8B, 0x08]),
        ),
        BackupWireFormat.gzipJson,
      );
      expect(
        BackupEnvelopeCodec.detectFormat(
          Uint8List.fromList([0xEF, 0xBB, 0xBF, 0x20, 0x0A, ...utf8.encode('{"a":1}')]),
        ),
        BackupWireFormat.plainJson,
      );
      expect(
        BackupEnvelopeCodec.detectFormat(
          Uint8List.fromList(utf8.encode('[{"a":1}]')),
        ),
        BackupWireFormat.plainJson,
      );
      expect(
        BackupEnvelopeCodec.detectFormat(
          Uint8List.fromList([0x00, 0x01, 0x02, 0x03]),
        ),
        BackupWireFormat.unknown,
      );
    });

    test('multi-chunk encrypt/decrypt round-trip and tamper/version rejections', () async {
      final keyId = Uint8List.fromList(List<int>.generate(16, (i) => i + 1));
      final masterKey =
          Uint8List.fromList(List<int>.generate(32, (i) => 255 - i));
      final plaintext = Uint8List.fromList(
        List<int>.generate(300, (i) => (i * 17 + 3) & 0xFF),
      );

      final envelope = await BackupEnvelopeCodec.encryptRawBytes(
        plaintextBytes: plaintext,
        masterKeyBytes: masterKey,
        keyIdBytes: keyId,
        chunkSize: 128, // 3 chunks: 128, 128, 44
      );
      final header = BackupEnvelopeCodec.parseHeader(envelope);
      expect(header.envelopeVersion, 1);
      expect(header.chunkSize, 128);
      expect(
        header.keyIdHex,
        '0102030405060708090a0b0c0d0e0f10',
      );

      final decoded = await BackupEnvelopeCodec.decryptRawBytes(
        envelopeBytes: envelope,
        masterKeyBytes: masterKey,
      );
      expect(decoded, equals(plaintext));

      // Version > 1 -> BackupEnvelopeVersionException
      final futureEnvelope = Uint8List.fromList(envelope)..[4] = 2;
      expect(
        () => BackupEnvelopeCodec.parseHeader(futureEnvelope),
        throwsA(isA<BackupEnvelopeVersionException>()),
      );

      // Flip a ciphertext byte -> BackupDamagedException
      final tampered = Uint8List.fromList(envelope);
      tampered[45] ^= 0x01;
      await expectLater(
        BackupEnvelopeCodec.decryptRawBytes(
          envelopeBytes: tampered,
          masterKeyBytes: masterKey,
        ),
        throwsA(isA<BackupDamagedException>()),
      );

      // Swap chunks 0 and 1 (each 4 + 128 + 16 = 148 bytes) -> AAD/nonce mismatch
      const chunk0Start = BackupEnvelopeCodec.headerLength;
      const chunk0End = chunk0Start + 4 + 128 + 16;
      const chunk1End = chunk0End + 4 + 128 + 16;
      final swapped = Uint8List.fromList([
        ...envelope.sublist(0, chunk0Start),
        ...envelope.sublist(chunk0End, chunk1End),
        ...envelope.sublist(chunk0Start, chunk0End),
        ...envelope.sublist(chunk1End),
      ]);
      await expectLater(
        BackupEnvelopeCodec.decryptRawBytes(
          envelopeBytes: swapped,
          masterKeyBytes: masterKey,
        ),
        throwsA(isA<BackupDamagedException>()),
      );

      // Drop final chunk -> last full chunk lacks isFinal=1 AAD -> BackupDamagedException
      final truncated = Uint8List.fromList(envelope.sublist(0, chunk1End));
      await expectLater(
        BackupEnvelopeCodec.decryptRawBytes(
          envelopeBytes: truncated,
          masterKeyBytes: masterKey,
        ),
        throwsA(isA<BackupDamagedException>()),
      );

      // Wrong key -> BackupDamagedException
      final wrongKey = Uint8List(32);
      await expectLater(
        BackupEnvelopeCodec.decryptRawBytes(
          envelopeBytes: envelope,
          masterKeyBytes: wrongKey,
        ),
        throwsA(isA<BackupDamagedException>()),
      );
    });

    test('gzip + MLB1 JSON round-trip and file-to-file streaming round-trip', () async {
      final keyId = Uint8List.fromList(List<int>.generate(16, (i) => i + 10));
      final masterKey =
          Uint8List.fromList(List<int>.generate(32, (i) => (i * 7) & 0xFF));
      final bigText = List<String>.generate(
        500,
        (i) => '{"id":"rec-$i","note":"सोने आणि चांदी $i"}',
      ).join(',');
      final jsonBytes = Uint8List.fromList(utf8.encode('[$bigText]'));

      final envelope = await BackupEnvelopeCodec.encryptBackupJsonBytes(
        utf8JsonBytes: jsonBytes,
        masterKeyBytes: masterKey,
        keyIdBytes: keyId,
      );
      expect(
        BackupEnvelopeCodec.detectFormat(envelope),
        BackupWireFormat.envelopeV1,
      );
      final roundTrip = await BackupEnvelopeCodec.decryptBackupJsonBytes(
        envelopeBytes: envelope,
        masterKeyBytes: masterKey,
      );
      expect(roundTrip, equals(jsonBytes));

      final tmp = await Directory.systemTemp.createTemp('ml_env_stream_');
      addTearDown(() async {
        if (tmp.existsSync()) await tmp.delete(recursive: true);
      });
      final srcFile = File(p.join(tmp.path, 'plain.json'))
        ..writeAsBytesSync(jsonBytes);
      final encFile = File(p.join(tmp.path, 'backup.mlbak'));
      final outFile = File(p.join(tmp.path, 'restored.json'));

      await BackupEnvelopeCodec.encryptFileStreaming(
        sourceFile: srcFile,
        destFile: encFile,
        masterKeyBytes: masterKey,
        keyIdBytes: keyId,
        gzipInput: true,
        chunkSize: 1024,
      );
      final parsedHeader = await BackupEnvelopeCodec.decryptFileStreaming(
        sourceFile: encFile,
        destFile: outFile,
        masterKeyBytes: masterKey,
        gunzipOutput: true,
      );
      expect(parsedHeader.chunkSize, 1024);
      expect(outFile.readAsBytesSync(), equals(jsonBytes));
    });
  });

  group('RecoveryCodeCodec & BackupKeyInfoCodec (D83)', () {
    test('recovery code normalization, confusables O->0 / I,L->1, and check symbol', () {
      final generated = RecoveryCodeCodec.generate();
      expect(generated.length, 29); // 5*5 + 4 dashes
      final normalized = RecoveryCodeCodec.normalizeAndValidate(generated);
      expect(normalized, isNotNull);
      expect(normalized!.length, 25);

      // Lowercase + spaces + O/I/L substitution should validate if code had 0/1
      final withConfusables = generated
          .toLowerCase()
          .replaceAll('-', ' ')
          .replaceAll('0', 'o')
          .replaceAll('1', 'l');
      expect(
        RecoveryCodeCodec.normalizeAndValidate(withConfusables),
        equals(normalized),
      );

      // Flipping one payload character fails check symbol before any crypto
      final replacementChar = normalized[0] == '0' ? '1' : '0';
      final typo = '$replacementChar${normalized.substring(1)}';
      expect(RecoveryCodeCodec.normalizeAndValidate(typo), isNull);
    });

    test('createNewKeyEntry, unwrap, password rewrap, recovery rotation, and atomic swap + .old recovery', () async {
      expect(KeyInfoPasswordWrap.minPbkdf2Iterations, 600000);
      Clock.setTestDateTime(DateTime.utc(2026, 9, 20, 12, 0, 0));

      final created = await BackupKeyInfoCodec.createNewKeyEntry(
        password: 'correct-horse-battery',
        pbkdf2Iterations: 1000, // fast unit-test iteration override
      );
      final keyFile = BackupKeyInfoFile(keys: [created.entry]);
      final reparsed = BackupKeyInfoFile.fromUtf8Bytes(keyFile.toUtf8Bytes());
      expect(reparsed.newestKey?.keyIdHex, equals(created.unlockedKey.keyIdHex));

      final unwrappedRec = await BackupKeyInfoCodec.unwrapWithRecoveryCode(
        entry: reparsed.newestKey!,
        rawRecoveryCode: created.recoveryCodeGrouped,
      );
      expect(
        unwrappedRec.masterKeyBytes,
        equals(created.unlockedKey.masterKeyBytes),
      );

      final unwrappedPwd = await BackupKeyInfoCodec.unwrapWithPassword(
        entry: reparsed.newestKey!,
        password: 'correct-horse-battery',
      );
      expect(
        unwrappedPwd.masterKeyBytes,
        equals(created.unlockedKey.masterKeyBytes),
      );

      await expectLater(
        BackupKeyInfoCodec.unwrapWithPassword(
          entry: reparsed.newestKey!,
          password: 'wrong-password',
        ),
        throwsA(isA<BackupEncryptionException>()),
      );

      // Re-wrap with rotated recovery code and cleared password
      final rotated = await BackupKeyInfoCodec.rotateRecoveryCode(
        entry: reparsed.newestKey!,
        masterKeyBytes: created.unlockedKey.masterKeyBytes,
      );
      final clearedPwd = await BackupKeyInfoCodec.rewrapPassword(
        entry: rotated.entry,
        masterKeyBytes: created.unlockedKey.masterKeyBytes,
        newPassword: null,
      );
      expect(clearedPwd.hasPassword, isFalse);

      // Atomic keyinfo write (including rename fallback simulation) & .old recovery
      final fx = InMemoryFileExchangeService();
      const folder = BackupFolderRef(uriOrPath: 'mem://keytest', displayName: 'Backups');
      await fx.ensureLayout(folder);

      final updatedKeyFile = BackupKeyInfoFile(keys: [clearedPwd]);
      await BackupKeyInfoCodec.writeKeyInfoAtomically(
        fileExchange: fx,
        folder: folder,
        keyInfo: updatedKeyFile,
        verifyUnwrap: (parsed) async {
          await BackupKeyInfoCodec.unwrapWithRecoveryCode(
            entry: parsed.newestKey!,
            rawRecoveryCode: rotated.newRecoveryCodeGrouped,
          );
        },
      );

      // Also exercise B-SPIKE-1 rename refusal fallback
      fx.simulateRenameRefusalFallback = true;
      await BackupKeyInfoCodec.writeKeyInfoAtomically(
        fileExchange: fx,
        folder: folder,
        keyInfo: updatedKeyFile,
        verifyUnwrap: (parsed) async {
          await BackupKeyInfoCodec.unwrapWithRecoveryCode(
            entry: parsed.newestKey!,
            rawRecoveryCode: rotated.newRecoveryCodeGrouped,
          );
        },
      );

      // Simulate interrupted swap where keyinfo.mlkey is gone and only .old remains
      await fx.rename(
        folder,
        'Backups',
        BackupKeyInfoFile.fileName,
        BackupKeyInfoFile.oldFileName,
      );
      final recovered =
          await BackupKeyInfoCodec.readKeyInfoWithRecovery(fx, folder);
      expect(recovered?.newestKey?.keyIdHex, equals(clearedPwd.keyIdHex));
    });
  });

  group('BackupRetention (D72, D85)', () {
    test('parseBackupFileName, sortNewestFirst, and isOwnBackupPartFile ignore keyinfo/.part', () {
      expect(BackupRetention.parseBackupFileName('keyinfo.mlkey'), isNull);
      expect(BackupRetention.parseBackupFileName('backup-20260920-100000-a1b2c3.mlbak.part'), isNull);

      final p = BackupRetention.parseBackupFileName('backup-20260920-100000-a1b2c3-2.mlbak');
      expect(p, isNotNull);
      expect(p!.deviceTag, 'a1b2c3');
      expect(p.collisionSuffix, 2);
      expect(p.isEncryptedEnvelope, isTrue);

      expect(
        BackupRetention.isOwnBackupPartFile(
          'backup-20260920-100000-a1b2c3.mlbak.part',
          'a1b2c3',
        ),
        isTrue,
      );
      expect(
        BackupRetention.isOwnBackupPartFile(
          'backup-20260920-100000-ffffff.mlbak.part',
          'a1b2c3',
        ),
        isFalse,
      );

      final sorted = BackupRetention.sortNewestFirst(const [
        BackupFolderFileEntry(name: 'backup-20260920-100000-a1b2c3.mlbak', sizeBytes: 10),
        BackupFolderFileEntry(name: 'backup-20260920-100000-a1b2c3-2.mlbak', sizeBytes: 10),
        BackupFolderFileEntry(name: 'backup-20260921-010000.json', sizeBytes: 10),
        BackupFolderFileEntry(name: 'keyinfo.mlkey', sizeBytes: 10),
      ]);
      expect(
        sorted.map((e) => e.fileName).toList(),
        equals([
          'backup-20260921-010000.json',
          'backup-20260920-100000-a1b2c3-2.mlbak',
          'backup-20260920-100000-a1b2c3.mlbak',
        ]),
      );
    });

    test('D85 keeps union of 7 newest + 7 UTC days + 8 ISO weeks + 12 UTC months + yearly + protected, tag-only', () {
      const myTag = 'a1b2c3';
      const otherTag = 'deadbe';
      final entries = <BackupFolderFileEntry>[];

      // Same day (2026-09-20): 10 timestamps within 2026-09-20 (newest 7 kept by (a), 8..10 pruned unless needed for day/week/month/year)
      for (var s = 0; s < 10; s++) {
        final hh = (10 + s).toString().padLeft(2, '0');
        entries.add(
          BackupFolderFileEntry(
            name: 'backup-20260920-${hh}0000-$myTag.mlbak',
            sizeBytes: 100,
          ),
        );
      }

      // Previous year 2025-05-01 twice: newest stays forever (e), older one pruned
      entries.add(
        const BackupFolderFileEntry(
          name: 'backup-20250501-120000-$myTag.mlbak',
          sizeBytes: 100,
        ),
      );
      entries.add(
        const BackupFolderFileEntry(
          name: 'backup-20250501-080000-$myTag.mlbak',
          sizeBytes: 100,
        ),
      );

      // Foreign tag + untagged + keyinfo must NEVER be deleted
      entries.add(
        const BackupFolderFileEntry(
          name: 'backup-20200101-000000-$otherTag.mlbak',
          sizeBytes: 100,
        ),
      );
      entries.add(
        const BackupFolderFileEntry(
          name: 'backup-20200101-000000.json',
          sizeBytes: 100,
        ),
      );
      entries.add(const BackupFolderFileEntry(name: 'keyinfo.mlkey', sizeBytes: 100));

      // Protect the oldest 2026-09-20 file (hh=10) via D66 protectedDataBackupFile
      const protectedFile = 'backup-20260920-100000-$myTag.mlbak';

      // When pruningSuspended=true -> nothing deleted
      expect(
        BackupRetention.selectFilesToDelete(
          entries: entries,
          deviceTag: myTag,
          protectedDataBackupFile: protectedFile,
          pruningSuspended: true,
        ),
        isEmpty,
      );

      final toDelete = BackupRetention.selectFilesToDelete(
        entries: entries,
        deviceTag: myTag,
        protectedDataBackupFile: protectedFile,
      );
      expect(
        toDelete.toSet(),
        equals({
          // hh=13..19 are newest 7; hh=12 & hh=11 are dropped; hh=10 is protected!
          'backup-20260920-120000-$myTag.mlbak',
          'backup-20260920-110000-$myTag.mlbak',
          // 2025-05-01 12:00 kept as yearly, 08:00 dropped
          'backup-20250501-080000-$myTag.mlbak',
        }),
      );
    });
  });
}
