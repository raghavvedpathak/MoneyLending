import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

import '../../domain/exceptions.dart';

/// Leading-byte format detection for backup files (Rev 6.32 Step 10 Legacy & format matrix).
enum BackupWireFormat {
  envelopeV1, // "MLB1"
  gzipJson, // 0x1F 0x8B
  plainJson, // '{' or '[' (ignoring leading UTF-8 whitespace)
  unknown,
}

/// Parsed 33-byte header of a Backup Envelope v1 (`MLB1`) file (D83, D86).
class BackupEnvelopeHeader {
  const BackupEnvelopeHeader({
    required this.envelopeVersion,
    required this.keyIdBytes,
    required this.noncePrefix,
    required this.chunkSize,
    required this.rawHeaderBytes,
  });

  final int envelopeVersion;
  final Uint8List keyIdBytes; // 16 bytes
  final Uint8List noncePrefix; // 8 bytes
  final int chunkSize; // 1,048,576 in v1
  final Uint8List rawHeaderBytes; // 33 bytes

  String get keyIdHex {
    final buf = StringBuffer();
    for (final b in keyIdBytes) {
      buf.write(b.toRadixString(16).padLeft(2, '0'));
    }
    return buf.toString();
  }
}

/// Normative Backup Envelope v1 (`MLB1`) encoder/decoder (D83, D86).
///
/// Binary layout (all integers big-endian):
/// - Header (33 bytes): `"MLB1"` (4) + `envelopeVersion` (1, value 1) +
///   `keyId` (16) + `noncePrefix` (8) + `chunkSize` (4, default 1,048,576).
/// - Chunks (1 or more, never empty): `cipherLength` (4, ciphertext + 16-byte tag) +
///   AES-256-GCM ciphertext + 16-byte MAC.
///   - Chunk `i` (0-based): 12-byte nonce = `noncePrefix || uint32(i)`;
///     AAD = `header (33) || uint32(i) || uint8(isFinal ? 1 : 0)`.
///   - Every non-final chunk holds exactly `chunkSize` plaintext bytes;
///     the final chunk holds `1..chunkSize` plaintext bytes.
abstract final class BackupEnvelopeCodec {
  static const List<int> magicBytes = <int>[0x4D, 0x4C, 0x42, 0x31]; // "MLB1"
  static const int currentEnvelopeVersion = 1;
  static const int headerLength = 33;
  static const int keyIdLength = 16;
  static const int noncePrefixLength = 8;
  static const int macLength = 16;
  static const int defaultChunkSize = 1048576; // 1 MiB
  static const int maxSupportedChunkSize = 16 * 1024 * 1024; // safety cap

  static final AesGcm _aesGcm = AesGcm.with256bits();

  /// Identifies wire format strictly from leading bytes (Step 10 Legacy & format matrix).
  static BackupWireFormat detectFormat(Uint8List bytes) {
    if (bytes.length >= 4 &&
        bytes[0] == magicBytes[0] &&
        bytes[1] == magicBytes[1] &&
        bytes[2] == magicBytes[2] &&
        bytes[3] == magicBytes[3]) {
      return BackupWireFormat.envelopeV1;
    }
    if (bytes.length >= 2 && bytes[0] == 0x1F && bytes[1] == 0x8B) {
      return BackupWireFormat.gzipJson;
    }
    var idx = 0;
    // Skip optional UTF-8 BOM or ASCII whitespace before checking '{' or '['.
    if (bytes.length >= 3 &&
        bytes[0] == 0xEF &&
        bytes[1] == 0xBB &&
        bytes[2] == 0xBF) {
      idx = 3;
    }
    while (idx < bytes.length &&
        (bytes[idx] == 0x20 ||
            bytes[idx] == 0x09 ||
            bytes[idx] == 0x0A ||
            bytes[idx] == 0x0D)) {
      idx++;
    }
    if (idx < bytes.length && (bytes[idx] == 0x7B || bytes[idx] == 0x5B)) {
      return BackupWireFormat.plainJson;
    }
    return BackupWireFormat.unknown;
  }

  /// Reads and validates the 33-byte header without decrypting chunks.
  /// Throws [BackupEnvelopeVersionException] if `envelopeVersion > 1`.
  static BackupEnvelopeHeader parseHeader(Uint8List bytes) {
    if (bytes.length < headerLength) {
      throw const BackupDamagedException('envelope_header_truncated');
    }
    for (var i = 0; i < 4; i++) {
      if (bytes[i] != magicBytes[i]) {
        throw const BackupDamagedException('envelope_magic_invalid');
      }
    }
    final version = bytes[4];
    if (version > currentEnvelopeVersion) {
      throw BackupEnvelopeVersionException(version);
    }
    if (version != currentEnvelopeVersion) {
      throw const BackupDamagedException('envelope_version_zero');
    }

    final keyId = Uint8List.fromList(bytes.sublist(5, 21));
    final noncePrefix = Uint8List.fromList(bytes.sublist(21, 29));
    final view = ByteData.sublistView(bytes, 29, 33);
    final chunkSize = view.getUint32(0, Endian.big);
    if (chunkSize <= 0 || chunkSize > maxSupportedChunkSize) {
      throw const BackupDamagedException('envelope_chunk_size_invalid');
    }

    return BackupEnvelopeHeader(
      envelopeVersion: version,
      keyIdBytes: keyId,
      noncePrefix: noncePrefix,
      chunkSize: chunkSize,
      rawHeaderBytes: Uint8List.fromList(bytes.sublist(0, headerLength)),
    );
  }

  static Uint8List _buildHeader({
    required Uint8List keyIdBytes,
    required Uint8List noncePrefix,
    required int chunkSize,
  }) {
    if (keyIdBytes.length != keyIdLength) {
      throw ArgumentError('keyId must be exactly $keyIdLength bytes');
    }
    if (noncePrefix.length != noncePrefixLength) {
      throw ArgumentError('noncePrefix must be exactly $noncePrefixLength bytes');
    }
    if (chunkSize <= 0 || chunkSize > maxSupportedChunkSize) {
      throw ArgumentError('Invalid chunkSize: $chunkSize');
    }

    final header = Uint8List(headerLength);
    header.setRange(0, 4, magicBytes);
    header[4] = currentEnvelopeVersion;
    header.setRange(5, 21, keyIdBytes);
    header.setRange(21, 29, noncePrefix);
    ByteData.sublistView(header, 29, 33).setUint32(0, chunkSize, Endian.big);
    return header;
  }

  static Uint8List _chunkNonce(Uint8List noncePrefix, int chunkIndex) {
    final nonce = Uint8List(12);
    nonce.setRange(0, 8, noncePrefix);
    ByteData.sublistView(nonce, 8, 12).setUint32(0, chunkIndex, Endian.big);
    return nonce;
  }

  static Uint8List _chunkAad(
    Uint8List headerBytes,
    int chunkIndex, {
    required bool isFinal,
  }) {
    final aad = Uint8List(headerLength + 5);
    aad.setRange(0, headerLength, headerBytes);
    ByteData.sublistView(aad, headerLength, headerLength + 4)
        .setUint32(0, chunkIndex, Endian.big);
    aad[headerLength + 4] = isFinal ? 1 : 0;
    return aad;
  }

  static Uint8List _randomBytes(int length) {
    final rng = Random.secure();
    final out = Uint8List(length);
    for (var i = 0; i < length; i++) {
      out[i] = rng.nextInt(256);
    }
    return out;
  }

  /// Encrypts raw [plaintextBytes] (e.g. a JPEG photo or gzipped backup bytes)
  /// into Backup Envelope v1 bytes in chunks of [chunkSize].
  static Future<Uint8List> encryptRawBytes({
    required Uint8List plaintextBytes,
    required Uint8List masterKeyBytes,
    required Uint8List keyIdBytes,
    int chunkSize = defaultChunkSize,
    Uint8List? noncePrefixOverride,
  }) async {
    if (masterKeyBytes.length != 32) {
      throw ArgumentError('masterKeyBytes must be 32 bytes');
    }
    if (plaintextBytes.isEmpty) {
      throw ArgumentError('Envelope plaintext cannot be empty');
    }

    final noncePrefix = noncePrefixOverride ?? _randomBytes(noncePrefixLength);
    final header = _buildHeader(
      keyIdBytes: keyIdBytes,
      noncePrefix: noncePrefix,
      chunkSize: chunkSize,
    );
    final secretKey = SecretKey(masterKeyBytes);
    final out = BytesBuilder(copy: false)..add(header);
    final lenBuf = Uint8List(4);
    final lenView = ByteData.sublistView(lenBuf);

    var offset = 0;
    var chunkIndex = 0;
    while (offset < plaintextBytes.length) {
      final end = offset + chunkSize < plaintextBytes.length
          ? offset + chunkSize
          : plaintextBytes.length;
      final isFinal = end >= plaintextBytes.length;
      final plainChunk = Uint8List.sublistView(plaintextBytes, offset, end);

      final box = await _aesGcm.encrypt(
        plainChunk,
        secretKey: secretKey,
        nonce: _chunkNonce(noncePrefix, chunkIndex),
        aad: _chunkAad(header, chunkIndex, isFinal: isFinal),
      );
      final cipherAndMacLen = box.cipherText.length + box.mac.bytes.length;
      lenView.setUint32(0, cipherAndMacLen, Endian.big);
      out
        ..add(Uint8List.fromList(lenBuf))
        ..add(box.cipherText)
        ..add(box.mac.bytes);

      offset = end;
      chunkIndex++;
    }

    return out.takeBytes();
  }

  /// Decrypts Backup Envelope v1 [envelopeBytes] back to raw plaintext bytes.
  /// Rejects flipped bytes, reordered/swapped chunks, missing final chunk,
  /// truncated non-final chunks, extra trailing bytes, or wrong key with
  /// [BackupDamagedException] (or [BackupEnvelopeVersionException] for version > 1).
  static Future<Uint8List> decryptRawBytes({
    required Uint8List envelopeBytes,
    required Uint8List masterKeyBytes,
  }) async {
    if (masterKeyBytes.length != 32) {
      throw const BackupEncryptionException('invalid_master_key_length');
    }
    final header = parseHeader(envelopeBytes);
    final secretKey = SecretKey(masterKeyBytes);
    final out = BytesBuilder(copy: false);

    var offset = headerLength;
    var chunkIndex = 0;

    if (offset >= envelopeBytes.length) {
      throw const BackupDamagedException('envelope_missing_chunks');
    }

    while (offset < envelopeBytes.length) {
      if (offset + 4 > envelopeBytes.length) {
        throw const BackupDamagedException('envelope_truncated_chunk_length');
      }
      final cipherLen =
          ByteData.sublistView(envelopeBytes, offset, offset + 4)
              .getUint32(0, Endian.big);
      offset += 4;

      if (cipherLen <= macLength ||
          cipherLen > header.chunkSize + macLength ||
          offset + cipherLen > envelopeBytes.length) {
        throw const BackupDamagedException('envelope_invalid_chunk_bounds');
      }

      final cipherEnd = offset + cipherLen - macLength;
      final macEnd = offset + cipherLen;
      final isFinal = macEnd == envelopeBytes.length;

      final cipherText = Uint8List.sublistView(envelopeBytes, offset, cipherEnd);
      final macBytes = Uint8List.sublistView(envelopeBytes, cipherEnd, macEnd);
      final nonce = _chunkNonce(header.noncePrefix, chunkIndex);
      final aad = _chunkAad(header.rawHeaderBytes, chunkIndex, isFinal: isFinal);

      final List<int> plainChunk;
      try {
        plainChunk = await _aesGcm.decrypt(
          SecretBox(cipherText, nonce: nonce, mac: Mac(macBytes)),
          secretKey: secretKey,
          aad: aad,
        );
      } on SecretBoxAuthenticationError {
        throw const BackupDamagedException('envelope_authentication_failed');
      }

      if (plainChunk.isEmpty ||
          (!isFinal && plainChunk.length != header.chunkSize)) {
        throw const BackupDamagedException('envelope_unexpected_chunk_size');
      }

      out.add(plainChunk);
      offset = macEnd;
      chunkIndex++;
    }

    return out.takeBytes();
  }

  /// Encrypts UTF-8 backup JSON bytes by gzip-compressing then wrapping in Backup Envelope v1.
  static Future<Uint8List> encryptBackupJsonBytes({
    required Uint8List utf8JsonBytes,
    required Uint8List masterKeyBytes,
    required Uint8List keyIdBytes,
    int chunkSize = defaultChunkSize,
  }) async {
    final gzipped = Uint8List.fromList(gzip.encode(utf8JsonBytes));
    return encryptRawBytes(
      plaintextBytes: gzipped,
      masterKeyBytes: masterKeyBytes,
      keyIdBytes: keyIdBytes,
      chunkSize: chunkSize,
    );
  }

  /// Decrypts Backup Envelope v1 bytes and gunzips back to UTF-8 JSON bytes.
  static Future<Uint8List> decryptBackupJsonBytes({
    required Uint8List envelopeBytes,
    required Uint8List masterKeyBytes,
  }) async {
    final gzipped = await decryptRawBytes(
      envelopeBytes: envelopeBytes,
      masterKeyBytes: masterKeyBytes,
    );
    try {
      return Uint8List.fromList(gzip.decode(gzipped));
    } on Object catch (e) {
      throw BackupDamagedException('envelope_gzip_corrupt: $e');
    }
  }

  /// Streams a local file through 1 MiB chunked Backup Envelope v1 encryption to [destFile],
  /// holding at most one 1 MiB chunk in memory at a time (D83, D86).
  static Future<void> encryptFileStreaming({
    required File sourceFile,
    required File destFile,
    required Uint8List masterKeyBytes,
    required Uint8List keyIdBytes,
    bool gzipInput = false,
    int chunkSize = defaultChunkSize,
  }) async {
    if (masterKeyBytes.length != 32) {
      throw ArgumentError('masterKeyBytes must be 32 bytes');
    }
    final noncePrefix = _randomBytes(noncePrefixLength);
    final header = _buildHeader(
      keyIdBytes: keyIdBytes,
      noncePrefix: noncePrefix,
      chunkSize: chunkSize,
    );
    final secretKey = SecretKey(masterKeyBytes);
    await destFile.parent.create(recursive: true);
    final sink = destFile.openWrite();
    final lenBuf = Uint8List(4);
    final lenView = ByteData.sublistView(lenBuf);

    var chunkIndex = 0;
    final pending = BytesBuilder(copy: false);
    Uint8List? heldFullChunk;

    Future<void> writeEncryptedChunk(
      Uint8List plain, {
      required bool isFinal,
    }) async {
      final box = await _aesGcm.encrypt(
        plain,
        secretKey: secretKey,
        nonce: _chunkNonce(noncePrefix, chunkIndex),
        aad: _chunkAad(header, chunkIndex, isFinal: isFinal),
      );
      lenView.setUint32(
        0,
        box.cipherText.length + box.mac.bytes.length,
        Endian.big,
      );
      sink
        ..add(Uint8List.fromList(lenBuf))
        ..add(box.cipherText)
        ..add(box.mac.bytes);
      chunkIndex++;
    }

    try {
      sink.add(header);
      final Stream<List<int>> inputStream = gzipInput
          ? sourceFile.openRead().transform(gzip.encoder)
          : sourceFile.openRead();

      await for (final piece in inputStream) {
        if (piece.isEmpty) continue;
        pending.add(piece);

        while (pending.length >= chunkSize) {
          final all = pending.takeBytes();
          final nextChunk = Uint8List.sublistView(all, 0, chunkSize);
          if (all.length > chunkSize) {
            pending.add(Uint8List.sublistView(all, chunkSize));
          }
          // Hold one full chunk back so we always know which chunk is final (D83/Step 10).
          if (heldFullChunk != null) {
            await writeEncryptedChunk(heldFullChunk, isFinal: false);
          }
          heldFullChunk = Uint8List.fromList(nextChunk);
        }
      }

      final tail = pending.takeBytes();
      if (tail.isNotEmpty) {
        if (heldFullChunk != null) {
          await writeEncryptedChunk(heldFullChunk, isFinal: false);
        }
        await writeEncryptedChunk(tail, isFinal: true);
      } else if (heldFullChunk != null) {
        await writeEncryptedChunk(heldFullChunk, isFinal: true);
      } else {
        throw const BackupDamagedException('empty_stream_for_envelope');
      }

      await sink.flush();
    } finally {
      await sink.close();
    }
  }

  /// Streams Backup Envelope v1 decryption from [sourceFile] to [destFile] in bounded
  /// chunk memory, optionally gunzipping the decrypted stream (D83, D86).
  static Future<BackupEnvelopeHeader> decryptFileStreaming({
    required File sourceFile,
    required File destFile,
    required Uint8List masterKeyBytes,
    bool gunzipOutput = false,
  }) async {
    if (masterKeyBytes.length != 32) {
      throw const BackupEncryptionException('invalid_master_key_length');
    }
    final raf = await sourceFile.open();
    final totalLength = await raf.length();
    if (totalLength < headerLength) {
      await raf.close();
      throw const BackupDamagedException('envelope_header_truncated');
    }

    final headerBytes = await raf.read(headerLength);
    final header = parseHeader(headerBytes);
    final secretKey = SecretKey(masterKeyBytes);
    await destFile.parent.create(recursive: true);

    Stream<List<int>> decryptedChunks() async* {
      try {
        var offset = headerLength;
        var chunkIndex = 0;
        if (offset >= totalLength) {
          throw const BackupDamagedException('envelope_missing_chunks');
        }
        while (offset < totalLength) {
          if (offset + 4 > totalLength) {
            throw const BackupDamagedException('envelope_truncated_chunk_length');
          }
          final lenBytes = await raf.read(4);
          final cipherLen =
              ByteData.sublistView(lenBytes).getUint32(0, Endian.big);
          offset += 4;

          if (cipherLen <= macLength ||
              cipherLen > header.chunkSize + macLength ||
              offset + cipherLen > totalLength) {
            throw const BackupDamagedException('envelope_invalid_chunk_bounds');
          }

          final payload = await raf.read(cipherLen);
          offset += cipherLen;
          final isFinal = offset == totalLength;
          final cipherText =
              Uint8List.sublistView(payload, 0, cipherLen - macLength);
          final macBytes =
              Uint8List.sublistView(payload, cipherLen - macLength, cipherLen);

          final List<int> plainChunk;
          try {
            plainChunk = await _aesGcm.decrypt(
              SecretBox(
                cipherText,
                nonce: _chunkNonce(header.noncePrefix, chunkIndex),
                mac: Mac(macBytes),
              ),
              secretKey: secretKey,
              aad: _chunkAad(
                header.rawHeaderBytes,
                chunkIndex,
                isFinal: isFinal,
              ),
            );
          } on SecretBoxAuthenticationError {
            throw const BackupDamagedException('envelope_authentication_failed');
          }

          if (plainChunk.isEmpty ||
              (!isFinal && plainChunk.length != header.chunkSize)) {
            throw const BackupDamagedException('envelope_unexpected_chunk_size');
          }

          yield plainChunk;
          chunkIndex++;
        }
      } finally {
        await raf.close();
      }
    }

    final sink = destFile.openWrite();
    try {
      final outStream = gunzipOutput
          ? decryptedChunks().transform(gzip.decoder)
          : decryptedChunks();
      await sink.addStream(outStream);
      await sink.flush();
    } on BackupDamagedException {
      rethrow;
    } on BackupEnvelopeVersionException {
      rethrow;
    } on Object catch (e) {
      throw BackupDamagedException('envelope_stream_failed: $e');
    } finally {
      await sink.close();
    }
    return header;
  }
}
