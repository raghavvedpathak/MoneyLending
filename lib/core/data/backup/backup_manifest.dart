import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

import '../../domain/exceptions.dart';
import '../../domain/ledger_record.dart';
import '../../engine/ledger_engine.dart';
import 'backup_dtos.dart';
import 'backup_serializer.dart';

final Sha256 _manifestSha256 = Sha256();
final List<int> _manifestMarkerBytes = utf8.encode(',"manifest":{');

String _bytesToLowerHex(List<int> bytes) {
  final buf = StringBuffer();
  for (final b in bytes) {
    buf.write(b.toRadixString(16).padLeft(2, '0'));
  }
  return buf.toString();
}

/// Result of inspecting UTF-8 JSON bytes for a trailing D84 integrity manifest.
class ManifestHashCheckResult {
  const ManifestHashCheckResult({
    required this.hasManifest,
    this.manifest,
    this.computedPayloadSha256,
  });

  final bool hasManifest;
  final BackupManifest? manifest;
  final String? computedPayloadSha256;
}

/// Normative D84 backup manifest builder, payload hasher, and verifier.
abstract final class BackupManifestCodec {
  static ({
    int itemCount,
    int itemImageCount,
    int paymentCount,
    int principalSumPaise,
    int paymentAmountSumPaise,
    int interestPaidSumPaise,
  }) _tallyRecords(Iterable<LedgerRecord> records) {
    var itemCount = 0;
    var imageCount = 0;
    var paymentCount = 0;
    var principalSum = 0;
    var paymentAmountSum = 0;
    var interestPaidSum = 0;

    for (final r in records) {
      principalSum = safeAdd(principalSum, r.principalAmount.paise);
      itemCount += r.items.length;
      for (final item in r.items) {
        imageCount += item.images.length;
      }
      paymentCount += r.payments.length;
      for (final p in r.payments) {
        paymentAmountSum = safeAdd(paymentAmountSum, p.amount.paise);
        interestPaidSum = safeAdd(interestPaidSum, p.interestPaid.paise);
      }
    }

    return (
      itemCount: itemCount,
      itemImageCount: imageCount,
      paymentCount: paymentCount,
      principalSumPaise: principalSum,
      paymentAmountSumPaise: paymentAmountSum,
      interestPaidSumPaise: interestPaidSum,
    );
  }

  /// Builds a [BackupManifest] from a live [DatabaseBackupSnapshot] and [payloadSha256].
  static BackupManifest buildFromSnapshot(
    DatabaseBackupSnapshot snapshot, {
    required String payloadSha256,
  }) {
    final t = _tallyRecords(snapshot.records);
    return BackupManifest(
      borrowerCount: snapshot.borrowers.length,
      lenderCount: snapshot.lenders.length,
      recordCount: snapshot.records.length,
      itemCount: t.itemCount,
      itemImageCount: t.itemImageCount,
      paymentCount: t.paymentCount,
      auditCount: snapshot.auditEntries.length,
      retiredIdCount: snapshot.retiredIds.length,
      principalSumPaise: t.principalSumPaise,
      paymentAmountSumPaise: t.paymentAmountSumPaise,
      interestPaidSumPaise: t.interestPaidSumPaise,
      dataRevision: snapshot.dataRevision,
      payloadSha256: payloadSha256,
    );
  }

  /// Computes the 64-char lowercase hex SHA-256 of [payloadBytes].
  static Future<String> computePayloadSha256(List<int> payloadBytes) async {
    final digest = await _manifestSha256.hash(payloadBytes);
    return _bytesToLowerHex(digest.bytes);
  }

  /// Finds the last occurrence of ASCII `,"manifest":{` in [utf8Bytes], returning
  /// its start byte index or `-1` when absent (D84 normative).
  static int findLastManifestMarkerIndex(Uint8List utf8Bytes) {
    final marker = _manifestMarkerBytes;
    final mLen = marker.length;
    if (utf8Bytes.length < mLen) return -1;

    for (var i = utf8Bytes.length - mLen; i >= 0; i--) {
      var matched = true;
      for (var j = 0; j < mLen; j++) {
        if (utf8Bytes[i + j] != marker[j]) {
          matched = false;
          break;
        }
      }
      if (matched) return i;
    }
    return -1;
  }

  /// Verifies the trailing `manifest` SHA-256 over exact UTF-8 bytes before `,"manifest":{` (D84).
  ///
  /// - If no manifest is present, returns `hasManifest: false` (accepted with note).
  /// - If a manifest is present but malformed or `payloadSha256` differs, throws
  ///   [BackupDamagedException].
  static Future<ManifestHashCheckResult> verifyPayloadHash(
    Uint8List utf8Bytes,
  ) async {
    final markerIdx = findLastManifestMarkerIndex(utf8Bytes);
    if (markerIdx == -1) {
      return const ManifestHashCheckResult(hasManifest: false);
    }

    // Bytes from index 0 up to, and not including, the comma preceding "manifest".
    final prefixView = Uint8List.sublistView(utf8Bytes, 0, markerIdx);
    final computedSha = await computePayloadSha256(prefixView);

    // Extract the JSON object starting at `{` (last byte of marker) through before final `}`.
    final manifestStart = markerIdx + _manifestMarkerBytes.length - 1;
    var closingBraceIdx = utf8Bytes.length - 1;
    while (closingBraceIdx > manifestStart &&
        (utf8Bytes[closingBraceIdx] == 0x20 ||
            utf8Bytes[closingBraceIdx] == 0x0A ||
            utf8Bytes[closingBraceIdx] == 0x0D ||
            utf8Bytes[closingBraceIdx] == 0x09)) {
      closingBraceIdx--;
    }
    if (closingBraceIdx <= manifestStart || utf8Bytes[closingBraceIdx] != 0x7D) {
      throw const BackupDamagedException('manifest_framing_invalid');
    }

    final BackupManifest manifest;
    try {
      final manifestJsonStr = utf8.decode(
        Uint8List.sublistView(utf8Bytes, manifestStart, closingBraceIdx),
      );
      final decoded = jsonDecode(manifestJsonStr);
      if (decoded is! Map<String, Object?>) {
        throw const BackupDamagedException('manifest_not_object');
      }
      manifest = BackupManifest.fromJson(decoded);
    } on BackupDamagedException {
      rethrow;
    } on Object catch (e) {
      throw BackupDamagedException('manifest_parse_failed: $e');
    }

    if (manifest.payloadSha256.toLowerCase() != computedSha) {
      throw const BackupDamagedException('manifest_sha256_mismatch');
    }

    return ManifestHashCheckResult(
      hasManifest: true,
      manifest: manifest,
      computedPayloadSha256: computedSha,
    );
  }

  /// Recounts [imported] against [manifest] counts and paise sums (D84).
  /// When [expectedSnapshot] is supplied (export read-back), also checks exact equality
  /// with live-database figures including `dataRevision`.
  static void verifyImportMatchesManifest(
    ValidatedBackupImport imported,
    BackupManifest manifest, {
    DatabaseBackupSnapshot? expectedSnapshot,
  }) {
    final t = _tallyRecords(imported.records);
    final auditCount = imported.auditEntries?.length ?? 0;

    final matchesImport = imported.borrowers.length == manifest.borrowerCount &&
        imported.lenders.length == manifest.lenderCount &&
        imported.records.length == manifest.recordCount &&
        t.itemCount == manifest.itemCount &&
        t.itemImageCount == manifest.itemImageCount &&
        t.paymentCount == manifest.paymentCount &&
        auditCount == manifest.auditCount &&
        imported.retiredIds.length == manifest.retiredIdCount &&
        t.principalSumPaise == manifest.principalSumPaise &&
        t.paymentAmountSumPaise == manifest.paymentAmountSumPaise &&
        t.interestPaidSumPaise == manifest.interestPaidSumPaise;

    if (!matchesImport) {
      throw const BackupDamagedException('manifest_recount_mismatch');
    }

    if (expectedSnapshot != null) {
      final live = buildFromSnapshot(
        expectedSnapshot,
        payloadSha256: manifest.payloadSha256,
      );
      if (live != manifest) {
        throw const BackupDamagedException('manifest_live_snapshot_mismatch');
      }
    }
  }
}
