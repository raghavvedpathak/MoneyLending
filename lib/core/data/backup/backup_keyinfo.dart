import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

import '../../clock/clock.dart';
import '../../domain/exceptions.dart';
import '../../platform/platform_interfaces.dart';

/// Normative 25-symbol recovery code generator, normalizer, and check-symbol validator (D83).
abstract final class RecoveryCodeCodec {
  /// 32-symbol alphabet (excludes I, L, O, U).
  static const String alphabet = '0123456789ABCDEFGHJKMNPQRSTVWXYZ';
  static const int payloadLength = 24;
  static const int totalLength = 25;

  /// Generates a fresh 25-symbol recovery code formatted as `XXXXX-XXXXX-XXXXX-XXXXX-XXXXX`.
  static String generate() {
    final rng = Random.secure();
    final chars = <String>[];
    for (var i = 0; i < payloadLength; i++) {
      chars.add(alphabet[rng.nextInt(alphabet.length)]);
    }
    final checkIdx = _computeCheckValue(chars);
    chars.add(alphabet[checkIdx]);
    return formatGrouped(chars.join());
  }

  /// Formats a normalized 25-symbol string into 5 groups of 5 separated by dashes.
  static String formatGrouped(String normalized25) {
    final buf = StringBuffer();
    for (var i = 0; i < normalized25.length; i++) {
      if (i > 0 && i % 5 == 0) buf.write('-');
      buf.write(normalized25[i]);
    }
    return buf.toString();
  }

  /// Normalizes user input (uppercase, removes spaces/dashes, maps O->0 and I/L->1)
  /// and verifies the check symbol BEFORE any unwrap attempt.
  /// Returns the normalized 25-char uppercase string, or `null` if invalid.
  static String? normalizeAndValidate(String raw) {
    final stripped = raw
        .toUpperCase()
        .replaceAll(' ', '')
        .replaceAll('-', '')
        .replaceAll('O', '0')
        .replaceAll('I', '1')
        .replaceAll('L', '1');
    if (stripped.length != totalLength) return null;

    final chars = <String>[];
    for (var i = 0; i < totalLength; i++) {
      final ch = stripped[i];
      if (!alphabet.contains(ch)) return null;
      chars.add(ch);
    }

    final expectedCheck = _computeCheckValue(chars.sublist(0, payloadLength));
    final actualCheck = alphabet.indexOf(chars[payloadLength]);
    if (expectedCheck != actualCheck) return null;

    return stripped;
  }

  /// Normative check symbol: `sum(value(symbol_i) * i for i = 1..24) mod 31`.
  static int _computeCheckValue(List<String> first24) {
    var sum = 0;
    for (var i = 0; i < payloadLength; i++) {
      final val = alphabet.indexOf(first24[i]);
      sum += val * (i + 1);
    }
    return sum % 31;
  }
}

/// Wrapped recovery-code slot inside a `keyinfo.mlkey` entry (D83).
class KeyInfoRecoveryWrap {
  const KeyInfoRecoveryWrap({
    required this.hkdfSaltB64,
    required this.nonceB64,
    required this.wrappedB64,
  });

  final String hkdfSaltB64;
  final String nonceB64;
  final String wrappedB64;

  Map<String, Object?> toJson() => <String, Object?>{
        'hkdfSalt': hkdfSaltB64,
        'nonce': nonceB64,
        'wrapped': wrappedB64,
      };

  factory KeyInfoRecoveryWrap.fromJson(Map<String, Object?> json) {
    return KeyInfoRecoveryWrap(
      hkdfSaltB64: json['hkdfSalt']! as String,
      nonceB64: json['nonce']! as String,
      wrappedB64: json['wrapped']! as String,
    );
  }
}

/// Optional password-wrapped slot inside a `keyinfo.mlkey` entry (D83).
class KeyInfoPasswordWrap {
  const KeyInfoPasswordWrap({
    required this.kdf,
    required this.iterations,
    required this.saltB64,
    required this.nonceB64,
    required this.wrappedB64,
  });

  static const String pbkdf2Sha256Name = 'pbkdf2-hmac-sha256';
  static const int minPbkdf2Iterations = 600000;

  final String kdf;
  final int iterations;
  final String saltB64;
  final String nonceB64;
  final String wrappedB64;

  Map<String, Object?> toJson() => <String, Object?>{
        'kdf': kdf,
        'iterations': iterations,
        'salt': saltB64,
        'nonce': nonceB64,
        'wrapped': wrappedB64,
      };

  factory KeyInfoPasswordWrap.fromJson(Map<String, Object?> json) {
    return KeyInfoPasswordWrap(
      kdf: json['kdf']! as String,
      iterations: (json['iterations']! as num).toInt(),
      saltB64: json['salt']! as String,
      nonceB64: json['nonce']! as String,
      wrappedB64: json['wrapped']! as String,
    );
  }
}

/// One master-key entry in `Backups/keyinfo.mlkey` (D83).
class BackupKeyInfoEntry {
  const BackupKeyInfoEntry({
    required this.keyIdHex,
    required this.createdAtUtcMs,
    required this.recovery,
    required this.keyCheckHex,
    this.password,
  });

  final String keyIdHex; // 32 lowercase hex chars (16 bytes)
  final int createdAtUtcMs;
  final KeyInfoRecoveryWrap recovery;
  final KeyInfoPasswordWrap? password;
  final String keyCheckHex; // 64 lowercase hex chars

  bool get hasPassword => password != null;

  Uint8List get keyIdBytes => _hexToBytes(keyIdHex);

  BackupKeyInfoEntry copyWith({
    KeyInfoRecoveryWrap? recovery,
    KeyInfoPasswordWrap? password,
    bool clearPassword = false,
  }) {
    return BackupKeyInfoEntry(
      keyIdHex: keyIdHex,
      createdAtUtcMs: createdAtUtcMs,
      recovery: recovery ?? this.recovery,
      password: clearPassword ? null : (password ?? this.password),
      keyCheckHex: keyCheckHex,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'keyId': keyIdHex,
        'createdAt': createdAtUtcMs,
        'recovery': recovery.toJson(),
        if (password != null) 'password': password!.toJson(),
        'keyCheck': keyCheckHex,
      };

  factory BackupKeyInfoEntry.fromJson(Map<String, Object?> json) {
    return BackupKeyInfoEntry(
      keyIdHex: (json['keyId']! as String).toLowerCase(),
      createdAtUtcMs: (json['createdAt']! as num).toInt(),
      recovery: KeyInfoRecoveryWrap.fromJson(
        json['recovery']! as Map<String, Object?>,
      ),
      password: json['password'] is Map<String, Object?>
          ? KeyInfoPasswordWrap.fromJson(
              json['password']! as Map<String, Object?>,
            )
          : null,
      keyCheckHex: (json['keyCheck']! as String).toLowerCase(),
    );
  }
}

/// Complete `Backups/keyinfo.mlkey` file model (keys ordered newest first, D83).
class BackupKeyInfoFile {
  const BackupKeyInfoFile({
    this.formatVersion = currentFormatVersion,
    required this.keys,
  });

  static const int currentFormatVersion = 1;
  static const String fileName = 'keyinfo.mlkey';
  static const String partFileName = 'keyinfo.mlkey.part';
  static const String oldFileName = 'keyinfo.mlkey.old';

  final int formatVersion;
  final List<BackupKeyInfoEntry> keys; // newest first

  BackupKeyInfoEntry? get newestKey => keys.isEmpty ? null : keys.first;

  BackupKeyInfoEntry? findByKeyId(String keyIdHex) {
    final target = keyIdHex.toLowerCase();
    for (final k in keys) {
      if (k.keyIdHex == target) return k;
    }
    return null;
  }

  Uint8List toUtf8Bytes() {
    return Uint8List.fromList(
      utf8.encode(
        jsonEncode(<String, Object?>{
          'formatVersion': formatVersion,
          'keys': [for (final k in keys) k.toJson()],
        }),
      ),
    );
  }

  factory BackupKeyInfoFile.fromUtf8Bytes(Uint8List bytes) {
    final Object? decoded;
    try {
      decoded = jsonDecode(utf8.decode(bytes));
    } on Object catch (e) {
      throw BackupDamagedException('keyinfo_parse_failed: $e');
    }
    if (decoded is! Map<String, Object?>) {
      throw const BackupDamagedException('keyinfo_not_object');
    }
    final version = (decoded['formatVersion'] as num?)?.toInt() ?? 0;
    if (version > currentFormatVersion) {
      throw BackupEnvelopeVersionException(version);
    }
    if (version != currentFormatVersion) {
      throw const BackupDamagedException('keyinfo_bad_version');
    }
    final rawKeys = decoded['keys'];
    if (rawKeys is! List) {
      throw const BackupDamagedException('keyinfo_missing_keys');
    }
    return BackupKeyInfoFile(
      formatVersion: version,
      keys: [
        for (final item in rawKeys)
          if (item is Map<String, Object?>) BackupKeyInfoEntry.fromJson(item),
      ],
    );
  }
}

/// Unlocked backup master key held in device secure storage (never written to logs/audit).
class UnlockedBackupMasterKey {
  const UnlockedBackupMasterKey({
    required this.keyIdHex,
    required this.masterKeyBytes,
  });

  final String keyIdHex; // 32 hex chars
  final Uint8List masterKeyBytes; // 32 bytes

  Uint8List get keyIdBytes => _hexToBytes(keyIdHex);

  String encodeForSecureStorage() => jsonEncode(<String, Object?>{
        'keyId': keyIdHex,
        'key': base64Encode(masterKeyBytes),
      });

  static UnlockedBackupMasterKey? decodeFromSecureStorage(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    try {
      final m = jsonDecode(raw) as Map<String, Object?>;
      final keyId = (m['keyId'] as String?)?.toLowerCase();
      final keyB64 = m['key'] as String?;
      if (keyId == null || keyId.length != 32 || keyB64 == null) return null;
      final bytes = Uint8List.fromList(base64Decode(keyB64));
      if (bytes.length != 32) return null;
      return UnlockedBackupMasterKey(keyIdHex: keyId, masterKeyBytes: bytes);
    } on Object {
      return null;
    }
  }
}

/// Cryptographic & atomic-swap operations for `Backups/keyinfo.mlkey` (D83).
abstract final class BackupKeyInfoCodec {
  static final AesGcm _aesGcm = AesGcm.with256bits();
  static final Hkdf _hkdf = Hkdf(hmac: Hmac.sha256(), outputLength: 32);
  static final Hmac _hmacSha256 = Hmac.sha256();
  static final List<int> _recoveryHkdfInfo =
      utf8.encode('MoneyLending recovery v1');
  static final List<int> _keyCheckMessage =
      utf8.encode('MoneyLending key check v1');

  static Uint8List _randomBytes(int length) {
    final rng = Random.secure();
    final out = Uint8List(length);
    for (var i = 0; i < length; i++) {
      out[i] = rng.nextInt(256);
    }
    return out;
  }

  static List<int> _wrapAad(int formatVersion, String keyIdHex) =>
      utf8.encode('$formatVersion:${keyIdHex.toLowerCase()}');

  static Future<String> _computeKeyCheckHex(Uint8List masterKeyBytes) async {
    final mac = await _hmacSha256.calculateMac(
      _keyCheckMessage,
      secretKey: SecretKey(masterKeyBytes),
    );
    return _bytesToHex(mac.bytes);
  }

  static Future<KeyInfoRecoveryWrap> _wrapWithRecoveryCode({
    required Uint8List masterKeyBytes,
    required String normalizedCode25,
    required int formatVersion,
    required String keyIdHex,
  }) async {
    final salt = _randomBytes(32);
    final derived = await _hkdf.deriveKey(
      secretKey: SecretKey(utf8.encode(normalizedCode25)),
      nonce: salt,
      info: _recoveryHkdfInfo,
    );
    final nonce = _randomBytes(12);
    final box = await _aesGcm.encrypt(
      masterKeyBytes,
      secretKey: derived,
      nonce: nonce,
      aad: _wrapAad(formatVersion, keyIdHex),
    );
    return KeyInfoRecoveryWrap(
      hkdfSaltB64: base64Encode(salt),
      nonceB64: base64Encode(nonce),
      wrappedB64: base64Encode([...box.cipherText, ...box.mac.bytes]),
    );
  }

  static Future<KeyInfoPasswordWrap> _wrapWithPassword({
    required Uint8List masterKeyBytes,
    required String password,
    required int formatVersion,
    required String keyIdHex,
    int iterations = KeyInfoPasswordWrap.minPbkdf2Iterations,
  }) async {
    final salt = _randomBytes(16);
    final pbkdf2 = Pbkdf2(
      macAlgorithm: Hmac.sha256(),
      iterations: iterations,
      bits: 256,
    );
    final derived = await pbkdf2.deriveKey(
      secretKey: SecretKey(utf8.encode(password)),
      nonce: salt,
    );
    final nonce = _randomBytes(12);
    final box = await _aesGcm.encrypt(
      masterKeyBytes,
      secretKey: derived,
      nonce: nonce,
      aad: _wrapAad(formatVersion, keyIdHex),
    );
    return KeyInfoPasswordWrap(
      kdf: KeyInfoPasswordWrap.pbkdf2Sha256Name,
      iterations: iterations,
      saltB64: base64Encode(salt),
      nonceB64: base64Encode(nonce),
      wrappedB64: base64Encode([...box.cipherText, ...box.mac.bytes]),
    );
  }

  /// Creates a brand-new 32-byte master key, 16-byte keyId, 25-symbol recovery code,
  /// and wrapped [BackupKeyInfoEntry] (with optional [password]).
  static Future<({
    UnlockedBackupMasterKey unlockedKey,
    BackupKeyInfoEntry entry,
    String recoveryCodeGrouped,
  })> createNewKeyEntry({
    String? password,
    int? createdAtUtcMs,
    int pbkdf2Iterations = KeyInfoPasswordWrap.minPbkdf2Iterations,
  }) async {
    final masterKey = _randomBytes(32);
    final keyId = _randomBytes(16);
    final keyIdHex = _bytesToHex(keyId);
    final recoveryCodeGrouped = RecoveryCodeCodec.generate();
    final normalizedCode =
        RecoveryCodeCodec.normalizeAndValidate(recoveryCodeGrouped)!;

    final recoveryWrap = await _wrapWithRecoveryCode(
      masterKeyBytes: masterKey,
      normalizedCode25: normalizedCode,
      formatVersion: BackupKeyInfoFile.currentFormatVersion,
      keyIdHex: keyIdHex,
    );

    KeyInfoPasswordWrap? passwordWrap;
    if (password != null && password.isNotEmpty) {
      passwordWrap = await _wrapWithPassword(
        masterKeyBytes: masterKey,
        password: password,
        formatVersion: BackupKeyInfoFile.currentFormatVersion,
        keyIdHex: keyIdHex,
        iterations: pbkdf2Iterations,
      );
    }

    final keyCheck = await _computeKeyCheckHex(masterKey);
    final entry = BackupKeyInfoEntry(
      keyIdHex: keyIdHex,
      createdAtUtcMs: createdAtUtcMs ?? Clock.nowUtcEpoch(),
      recovery: recoveryWrap,
      password: passwordWrap,
      keyCheckHex: keyCheck,
    );

    return (
      unlockedKey: UnlockedBackupMasterKey(
        keyIdHex: keyIdHex,
        masterKeyBytes: masterKey,
      ),
      entry: entry,
      recoveryCodeGrouped: recoveryCodeGrouped,
    );
  }

  /// Re-wraps an existing master key with a new password (or clears password when null/empty).
  static Future<BackupKeyInfoEntry> rewrapPassword({
    required BackupKeyInfoEntry entry,
    required Uint8List masterKeyBytes,
    required String? newPassword,
    int formatVersion = BackupKeyInfoFile.currentFormatVersion,
    int pbkdf2Iterations = KeyInfoPasswordWrap.minPbkdf2Iterations,
  }) async {
    if (newPassword == null || newPassword.isEmpty) {
      return entry.copyWith(clearPassword: true);
    }
    final pwdWrap = await _wrapWithPassword(
      masterKeyBytes: masterKeyBytes,
      password: newPassword,
      formatVersion: formatVersion,
      keyIdHex: entry.keyIdHex,
      iterations: pbkdf2Iterations,
    );
    return entry.copyWith(password: pwdWrap);
  }

  /// Replaces the recovery-code wrap on an existing entry with a fresh 25-symbol recovery code.
  static Future<({BackupKeyInfoEntry entry, String newRecoveryCodeGrouped})>
      rotateRecoveryCode({
    required BackupKeyInfoEntry entry,
    required Uint8List masterKeyBytes,
    int formatVersion = BackupKeyInfoFile.currentFormatVersion,
  }) async {
    final grouped = RecoveryCodeCodec.generate();
    final normalized = RecoveryCodeCodec.normalizeAndValidate(grouped)!;
    final recWrap = await _wrapWithRecoveryCode(
      masterKeyBytes: masterKeyBytes,
      normalizedCode25: normalized,
      formatVersion: formatVersion,
      keyIdHex: entry.keyIdHex,
    );
    return (
      entry: entry.copyWith(recovery: recWrap),
      newRecoveryCodeGrouped: grouped,
    );
  }

  /// Unwraps [entry] using a user-supplied recovery code (validating check symbol first).
  static Future<UnlockedBackupMasterKey> unwrapWithRecoveryCode({
    required BackupKeyInfoEntry entry,
    required String rawRecoveryCode,
    int formatVersion = BackupKeyInfoFile.currentFormatVersion,
  }) async {
    final normalized = RecoveryCodeCodec.normalizeAndValidate(rawRecoveryCode);
    if (normalized == null) {
      throw const BackupEncryptionException('invalid_recovery_code_checksum');
    }
    final salt = base64Decode(entry.recovery.hkdfSaltB64);
    final nonce = base64Decode(entry.recovery.nonceB64);
    final combined = base64Decode(entry.recovery.wrappedB64);
    if (combined.length <= 16) {
      throw const BackupDamagedException('keyinfo_wrapped_key_truncated');
    }

    final derived = await _hkdf.deriveKey(
      secretKey: SecretKey(utf8.encode(normalized)),
      nonce: salt,
      info: _recoveryHkdfInfo,
    );
    return _decryptAndVerifyMasterKey(
      entry: entry,
      wrappingKey: derived,
      nonce: nonce,
      combinedCipherAndMac: combined,
      formatVersion: formatVersion,
    );
  }

  /// Unwraps [entry] using its optional backup password.
  static Future<UnlockedBackupMasterKey> unwrapWithPassword({
    required BackupKeyInfoEntry entry,
    required String password,
    int formatVersion = BackupKeyInfoFile.currentFormatVersion,
  }) async {
    final pwd = entry.password;
    if (pwd == null) {
      throw const BackupEncryptionException('no_password_configured');
    }
    if (pwd.kdf != KeyInfoPasswordWrap.pbkdf2Sha256Name) {
      throw BackupEnvelopeVersionException(formatVersion + 1);
    }
    final salt = base64Decode(pwd.saltB64);
    final nonce = base64Decode(pwd.nonceB64);
    final combined = base64Decode(pwd.wrappedB64);
    if (combined.length <= 16) {
      throw const BackupDamagedException('keyinfo_wrapped_key_truncated');
    }

    final pbkdf2 = Pbkdf2(
      macAlgorithm: Hmac.sha256(),
      iterations: pwd.iterations,
      bits: 256,
    );
    final derived = await pbkdf2.deriveKey(
      secretKey: SecretKey(utf8.encode(password)),
      nonce: salt,
    );
    return _decryptAndVerifyMasterKey(
      entry: entry,
      wrappingKey: derived,
      nonce: nonce,
      combinedCipherAndMac: combined,
      formatVersion: formatVersion,
    );
  }

  static Future<UnlockedBackupMasterKey> _decryptAndVerifyMasterKey({
    required BackupKeyInfoEntry entry,
    required SecretKey wrappingKey,
    required List<int> nonce,
    required List<int> combinedCipherAndMac,
    required int formatVersion,
  }) async {
    final cipher =
        combinedCipherAndMac.sublist(0, combinedCipherAndMac.length - 16);
    final mac = combinedCipherAndMac.sublist(combinedCipherAndMac.length - 16);

    final List<int> plain;
    try {
      plain = await _aesGcm.decrypt(
        SecretBox(cipher, nonce: nonce, mac: Mac(mac)),
        secretKey: wrappingKey,
        aad: _wrapAad(formatVersion, entry.keyIdHex),
      );
    } on SecretBoxAuthenticationError {
      throw const BackupEncryptionException('wrong_secret');
    }

    final masterBytes = Uint8List.fromList(plain);
    final expectedCheck = await _computeKeyCheckHex(masterBytes);
    if (expectedCheck != entry.keyCheckHex) {
      throw const BackupEncryptionException('key_check_failed');
    }

    return UnlockedBackupMasterKey(
      keyIdHex: entry.keyIdHex,
      masterKeyBytes: masterBytes,
    );
  }

  /// Reads `Backups/keyinfo.mlkey`, automatically recovering `keyinfo.mlkey.old`
  /// if `keyinfo.mlkey` is missing after an interrupted swap (D83).
  static Future<BackupKeyInfoFile?> readKeyInfoWithRecovery(
    FileExchangeService fileExchange,
    BackupFolderRef folder,
  ) async {
    final entries = await fileExchange.listFiles(folder, 'Backups');
    final names = {for (final e in entries) e.name};

    if (!names.contains(BackupKeyInfoFile.fileName) &&
        names.contains(BackupKeyInfoFile.oldFileName)) {
      await fileExchange.rename(
        folder,
        'Backups',
        BackupKeyInfoFile.oldFileName,
        BackupKeyInfoFile.fileName,
      );
      names.add(BackupKeyInfoFile.fileName);
    }

    if (!names.contains(BackupKeyInfoFile.fileName)) {
      return null;
    }

    final bytes = await fileExchange.readBytes(
      folder,
      'Backups',
      BackupKeyInfoFile.fileName,
    );
    return BackupKeyInfoFile.fromUtf8Bytes(bytes);
  }

  /// Normative crash-safe `Backups/keyinfo.mlkey` update (D83 Step 10):
  /// 1. Delete stale `.part`.
  /// 2. Write `keyinfo.mlkey.part`, read back, parse, and verify unwrap with [verifyUnwrap].
  /// 3. Swap current `keyinfo.mlkey` -> `.old` (deleting any previous `.old` first),
  ///    then rename `.part` -> `keyinfo.mlkey`.
  /// 4. If SAF refuses rename, copy current -> `.old`, write final name, read back & verify,
  ///    then delete `.part` and `.old`.
  static Future<void> writeKeyInfoAtomically({
    required FileExchangeService fileExchange,
    required BackupFolderRef folder,
    required BackupKeyInfoFile keyInfo,
    required Future<void> Function(BackupKeyInfoFile parsed) verifyUnwrap,
  }) async {
    final existing = {
      for (final e in await fileExchange.listFiles(folder, 'Backups')) e.name,
    };

    // 1. Delete any stale .part before starting
    if (existing.contains(BackupKeyInfoFile.partFileName)) {
      await fileExchange.delete(
        folder,
        'Backups',
        BackupKeyInfoFile.partFileName,
      );
    }

    final newBytes = keyInfo.toUtf8Bytes();

    // 2. Write .part, read back, parse, and unwrap with the secret in use
    final partName = await fileExchange.writeBytes(
      folder,
      'Backups',
      BackupKeyInfoFile.partFileName,
      newBytes,
    );
    try {
      final readBack = await fileExchange.readBytes(folder, 'Backups', partName);
      final parsed = BackupKeyInfoFile.fromUtf8Bytes(readBack);
      await verifyUnwrap(parsed);
    } on Object {
      try {
        await fileExchange.delete(folder, 'Backups', partName);
      } on Object {
        // Best-effort partial keyinfo cleanup.
      }
      rethrow;
    }

    // 3. Remove any previous .old from an earlier completed change
    if (existing.contains(BackupKeyInfoFile.oldFileName)) {
      await fileExchange.delete(
        folder,
        'Backups',
        BackupKeyInfoFile.oldFileName,
      );
    }

    // 4. Move current keyinfo.mlkey -> keyinfo.mlkey.old (if present)
    if (existing.contains(BackupKeyInfoFile.fileName)) {
      await fileExchange.rename(
        folder,
        'Backups',
        BackupKeyInfoFile.fileName,
        BackupKeyInfoFile.oldFileName,
      );
    }

    // 5. Swap .part -> keyinfo.mlkey (B-SPIKE-1 fallback handled inside rename)
    final res = await fileExchange.rename(
      folder,
      'Backups',
      partName,
      BackupKeyInfoFile.fileName,
    );
    if (res.usedFallback) {
      // Read back final file after direct-write fallback and remove .old only on success
      final verified = await fileExchange.readBytes(
        folder,
        'Backups',
        BackupKeyInfoFile.fileName,
      );
      await verifyUnwrap(BackupKeyInfoFile.fromUtf8Bytes(verified));
      try {
        await fileExchange.delete(
          folder,
          'Backups',
          BackupKeyInfoFile.oldFileName,
        );
      } on Object {
        // Best-effort old keyinfo cleanup.
      }
    }
  }
}

String _bytesToHex(List<int> bytes) {
  final buf = StringBuffer();
  for (final b in bytes) {
    buf.write(b.toRadixString(16).padLeft(2, '0'));
  }
  return buf.toString();
}

Uint8List _hexToBytes(String hex) {
  final clean = hex.trim();
  if (clean.length.isOdd) {
    throw const BackupDamagedException('invalid_hex_length');
  }
  final out = Uint8List(clean.length ~/ 2);
  for (var i = 0; i < out.length; i++) {
    out[i] = int.parse(clean.substring(i * 2, i * 2 + 2), radix: 16);
  }
  return out;
}
