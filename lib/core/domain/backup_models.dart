import 'exceptions.dart';
import 'money.dart';

/// Parsed major.minor backup version pair (Step 10).
class BackupSemVer implements Comparable<BackupSemVer> {
  final int major;
  final int minor;

  const BackupSemVer(this.major, this.minor);

  static BackupSemVer? tryParse(String? raw) {
    if (raw == null) return null;
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    final parts = trimmed.split('.');
    if (parts.length != 2) {
      throw BackupValidationException(
        'Invalid backupVersion format: "$raw"',
        field: 'backupVersion',
      );
    }
    final maj = int.tryParse(parts[0]);
    final min = int.tryParse(parts[1]);
    if (maj == null || min == null || maj < 0 || min < 0) {
      throw BackupValidationException(
        'Invalid backupVersion numbers: "$raw"',
        field: 'backupVersion',
      );
    }
    return BackupSemVer(maj, min);
  }

  @override
  int compareTo(BackupSemVer other) {
    final c = major.compareTo(other.major);
    return c != 0 ? c : minor.compareTo(other.minor);
  }

  bool operator >(BackupSemVer other) => compareTo(other) > 0;
  bool operator >=(BackupSemVer other) => compareTo(other) >= 0;
  bool operator <(BackupSemVer other) => compareTo(other) < 0;
  bool operator <=(BackupSemVer other) => compareTo(other) <= 0;

  @override
  bool operator ==(Object other) =>
      other is BackupSemVer && other.major == major && other.minor == minor;

  @override
  int get hashCode => Object.hash(major, minor);

  @override
  String toString() => '$major.$minor';
}

/// Listed backup or safety file metadata sorted newest first by UTC filename stamp.
class BackupFileListItem {
  final String fileName;
  final String stamp;
  final int collisionSuffix;
  final int sizeBytes;
  final bool hasPhotosSubdir;

  const BackupFileListItem({
    required this.fileName,
    required this.stamp,
    required this.collisionSuffix,
    required this.sizeBytes,
    this.hasPhotosSubdir = false,
  });

  bool get isEncryptedEnvelope => fileName.endsWith('.mlbak');
}

/// Detailed confirmation preview computed prior to running replace-all restore
/// (D39, D60, D84, D91).
class RestorePreview {
  final String sourceLabel;
  final BackupSemVer? sourceVersion;
  final String? exportedAt;
  final int incomingBorrowerCount;
  final int incomingLenderCount;
  final int incomingRecordCount;
  final int incomingPaymentCount;
  final int incomingPhotoCount;
  final int existingBorrowerCount;
  final int existingLenderCount;
  final int existingRecordCount;
  final int existingPaymentCount;
  final int lostRecordCount;
  final int lostPaymentCount;
  final bool isLostCountApproximate;
  final int roundedValueCount;
  final int resplitActiveRecordCount;
  final Money beforeTotalDue;
  final Money afterTotalDue;
  final Money deltaTotalDue;
  final int settledSplitMismatchCount;
  final String safetyDirectoryPath;
  final bool hasManifest; // D84: whether backup carries a trailing integrity manifest
  final int auditChainModifiedCount; // D91
  final int auditChainBrokenLinkCount; // D91
  final bool auditChainUnhashedLegacy; // D91

  const RestorePreview({
    required this.sourceLabel,
    required this.sourceVersion,
    required this.exportedAt,
    required this.incomingBorrowerCount,
    required this.incomingLenderCount,
    required this.incomingRecordCount,
    required this.incomingPaymentCount,
    required this.incomingPhotoCount,
    required this.existingBorrowerCount,
    required this.existingLenderCount,
    required this.existingRecordCount,
    required this.existingPaymentCount,
    required this.lostRecordCount,
    required this.lostPaymentCount,
    required this.isLostCountApproximate,
    required this.roundedValueCount,
    required this.resplitActiveRecordCount,
    required this.beforeTotalDue,
    required this.afterTotalDue,
    required this.deltaTotalDue,
    required this.settledSplitMismatchCount,
    required this.safetyDirectoryPath,
    this.hasManifest = false,
    this.auditChainModifiedCount = 0,
    this.auditChainBrokenLinkCount = 0,
    this.auditChainUnhashedLegacy = false,
  });

  int get auditChainIssueCount =>
      auditChainModifiedCount + auditChainBrokenLinkCount;
}

/// Summary returned upon successful completion of a restore / undo restore.
class RestoreOutcome {
  final int restoredBorrowers;
  final int restoredLenders;
  final int restoredRecords;
  final int restoredPayments;
  final int lostRecords;
  final int lostPayments;
  final int linksSetToNull;
  final int resplitActiveRecords;
  final Money beforeTotalDue;
  final Money afterTotalDue;
  final Money deltaTotalDue;
  final int settledSplitMismatches;
  final int restoredPhotos;
  final int skippedInvalidPhotos;
  final int missingPhotos;
  final String? safetyFilePath;
  final int auditChainIssueCount; // D91
  final int? dataCheckIssuesAfterRestore; // D90

  const RestoreOutcome({
    required this.restoredBorrowers,
    required this.restoredLenders,
    required this.restoredRecords,
    required this.restoredPayments,
    required this.lostRecords,
    required this.lostPayments,
    required this.linksSetToNull,
    required this.resplitActiveRecords,
    required this.beforeTotalDue,
    required this.afterTotalDue,
    required this.deltaTotalDue,
    required this.settledSplitMismatches,
    required this.restoredPhotos,
    required this.skippedInvalidPhotos,
    required this.missingPhotos,
    this.safetyFilePath,
    this.auditChainIssueCount = 0,
    this.dataCheckIssuesAfterRestore,
  });
}
