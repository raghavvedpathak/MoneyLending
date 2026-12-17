import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart';

class _PinKdfJob {
  const _PinKdfJob({
    required this.pin,
    required this.saltBytes,
    required this.iterations,
  });

  final String pin;
  final Uint8List saltBytes;
  final int iterations;
}

Future<Uint8List> _derivePinHashInIsolate(_PinKdfJob job) async {
  final pbkdf2 = Pbkdf2(
    macAlgorithm: Hmac.sha256(),
    iterations: job.iterations,
    bits: 256, // 32-byte hash (D91)
  );
  final key = await pbkdf2.deriveKey(
    secretKey: SecretKey(utf8.encode(job.pin)),
    nonce: job.saltBytes,
  );
  final bytes = await key.extractBytes();
  return Uint8List.fromList(bytes);
}

/// D91 salted PBKDF2-HMAC-SHA256 PIN hasher executed inside `compute()`.
///
/// Stored record (JSON string, never logs or leaks the PIN):
/// `{"v":2,"alg":"pbkdf2-hmac-sha256","iter":210000,"salt":"<b64 16B>","hash":"<b64 32B>"}`.
abstract final class PinHasher {
  static final RegExp validPinRegex = RegExp(r'^\d{4,8}$');

  static const int currentVersion = 2;
  static const String algorithmPbkdf2Sha256 = 'pbkdf2-hmac-sha256';
  static const int minIterations = 210000; // D91 floor
  static const int saltLengthBytes = 16;
  static const int hashLengthBytes = 32;

  static bool isValidPinFormat(String pin) => validPinRegex.hasMatch(pin);

  /// Generates a 16-byte random salt and derives a 32-byte PBKDF2-HMAC-SHA256
  /// hash inside `compute()` (defaults to [minIterations] = 210,000 per D91).
  static Future<String> hashPin(
    String pin, {
    Uint8List? saltBytesOverride,
    int? iterationsOverride,
  }) async {
    if (!isValidPinFormat(pin)) {
      throw ArgumentError('PIN must be 4 to 8 digits');
    }
    final iterations = iterationsOverride ?? minIterations;
    final saltBytes = saltBytesOverride ?? _randomSaltBytes();
    if (saltBytes.length != saltLengthBytes) {
      throw ArgumentError('PIN salt must be exactly $saltLengthBytes bytes');
    }

    final hashBytes = await compute(
      _derivePinHashInIsolate,
      _PinKdfJob(
        pin: pin,
        saltBytes: saltBytes,
        iterations: iterations,
      ),
    );

    return jsonEncode(<String, Object?>{
      'v': currentVersion,
      'alg': algorithmPbkdf2Sha256,
      'iter': iterations,
      'salt': base64Encode(saltBytes),
      'hash': base64Encode(hashBytes),
    });
  }

  /// Constant-time verification of [enteredPin] against a D91 JSON hash record.
  static Future<bool> verifyPin(String enteredPin, String storedHash) async {
    if (!isValidPinFormat(enteredPin)) return false;

    final Map<String, Object?> record;
    try {
      final decoded = jsonDecode(storedHash);
      if (decoded is! Map<String, Object?>) return false;
      record = decoded;
    } on Object {
      return false;
    }

    final version = (record['v'] as num?)?.toInt();
    final alg = record['alg'] as String?;
    final iter = (record['iter'] as num?)?.toInt();
    final saltB64 = record['salt'] as String?;
    final expectedB64 = record['hash'] as String?;

    if (version != currentVersion ||
        alg != algorithmPbkdf2Sha256 ||
        iter == null ||
        iter <= 0 ||
        saltB64 == null ||
        expectedB64 == null) {
      return false;
    }

    final Uint8List saltBytes;
    final Uint8List expectedBytes;
    try {
      saltBytes = Uint8List.fromList(base64Decode(saltB64));
      expectedBytes = Uint8List.fromList(base64Decode(expectedB64));
    } on Object {
      return false;
    }

    if (saltBytes.length != saltLengthBytes ||
        expectedBytes.length != hashLengthBytes) {
      return false;
    }

    final candidateBytes = await compute(
      _derivePinHashInIsolate,
      _PinKdfJob(
        pin: enteredPin,
        saltBytes: saltBytes,
        iterations: iter,
      ),
    );

    if (candidateBytes.length != expectedBytes.length) return false;
    var diff = 0;
    for (var i = 0; i < candidateBytes.length; i++) {
      diff |= candidateBytes[i] ^ expectedBytes[i];
    }
    return diff == 0;
  }

  static Uint8List _randomSaltBytes() {
    final rnd = Random.secure();
    final out = Uint8List(saltLengthBytes);
    for (var i = 0; i < saltLengthBytes; i++) {
      out[i] = rnd.nextInt(256);
    }
    return out;
  }
}
