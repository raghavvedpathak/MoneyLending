import '../../domain/backup_models.dart';
import '../../platform/platform_interfaces.dart';

/// Parsed metadata for a dated backup file in `Backups/` (D72, D83, D85).
class ParsedBackupFileName {
  const ParsedBackupFileName({
    required this.fileName,
    required this.stamp,
    required this.utcDateTime,
    required this.collisionSuffix,
    required this.extension,
    this.deviceTag,
  });

  final String fileName;
  final String stamp; // yyyyMMdd-HHmmss (UTC)
  final DateTime utcDateTime;
  final String? deviceTag; // 6 lowercase hex chars, or null for untagged/legacy
  final int collisionSuffix; // 1 when absent, else 2, 3, ...
  final String extension; // 'mlbak' or 'json'

  bool get isEncryptedEnvelope => extension == 'mlbak';

  /// UTC calendar day key `yyyy-MM-dd`.
  String get utcDayKey {
    final y = utcDateTime.year.toString().padLeft(4, '0');
    final m = utcDateTime.month.toString().padLeft(2, '0');
    final d = utcDateTime.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  /// ISO 8601 week key `<isoWeekYear>-W<ww>` (Monday-first, UTC, D85).
  String get isoWeekKey {
    // Move to the Thursday of the same ISO week to resolve ISO week-year accurately.
    final thursday = utcDateTime.add(Duration(days: 4 - utcDateTime.weekday));
    final isoYear = thursday.year;
    final jan1 = DateTime.utc(isoYear, 1, 1);
    final dayOfYear = thursday.difference(jan1).inDays + 1;
    final isoWeek = ((dayOfYear - 1) ~/ 7) + 1;
    return '${isoYear.toString().padLeft(4, '0')}-W${isoWeek.toString().padLeft(2, '0')}';
  }

  /// UTC calendar month key `yyyy-MM`.
  String get utcMonthKey {
    final y = utcDateTime.year.toString().padLeft(4, '0');
    final m = utcDateTime.month.toString().padLeft(2, '0');
    return '$y-$m';
  }

  /// UTC calendar year key `yyyy`.
  String get utcYearKey => utcDateTime.year.toString().padLeft(4, '0');
}

/// Normative D72 / D83 / D85 backup filename parser, sorter, and retention calculator.
abstract final class BackupRetention {
  static final RegExp _backupFileRegex = RegExp(
    r'^backup-(\d{8})-(\d{6})(?:-([0-9a-f]{6}))?(?:-([1-9]\d*))?\.(json|mlbak)$',
  );
  static final RegExp _safetyFileRegex = RegExp(
    r'^safety-(\d{8})-(\d{6})(?:-([1-9]\d*))?\.(json|mlbak)$',
  );

  /// Parses a dated backup filename (`backup-yyyyMMdd-HHmmss[-<6hex>][-n].(json|mlbak)`).
  /// Returns `null` for `keyinfo.mlkey*`, `.part` files, or any non-backup filename.
  static ParsedBackupFileName? parseBackupFileName(String fileName) {
    final m = _backupFileRegex.firstMatch(fileName);
    if (m == null) return null;
    final datePart = m.group(1)!;
    final timePart = m.group(2)!;
    final utcDt = _parseStampUtc(datePart, timePart);
    if (utcDt == null) return null;

    return ParsedBackupFileName(
      fileName: fileName,
      stamp: '$datePart-$timePart',
      utcDateTime: utcDt,
      deviceTag: m.group(3),
      collisionSuffix:
          m.group(4) != null ? (int.tryParse(m.group(4)!) ?? 1) : 1,
      extension: m.group(5)!,
    );
  }

  /// Parses a safety copy filename (`safety-yyyyMMdd-HHmmss[-n].(json|mlbak)`).
  static ParsedBackupFileName? parseSafetyFileName(String fileName) {
    final m = _safetyFileRegex.firstMatch(fileName);
    if (m == null) return null;
    final datePart = m.group(1)!;
    final timePart = m.group(2)!;
    final utcDt = _parseStampUtc(datePart, timePart);
    if (utcDt == null) return null;

    return ParsedBackupFileName(
      fileName: fileName,
      stamp: '$datePart-$timePart',
      utcDateTime: utcDt,
      collisionSuffix:
          m.group(3) != null ? (int.tryParse(m.group(3)!) ?? 1) : 1,
      extension: m.group(4)!,
    );
  }

  /// Returns true when [fileName] is a leftover `.part` file belonging to [deviceTag]
  /// (or an untagged `backup-...part` if [deviceTag] is empty). Never deletes another
  /// device's in-progress `.part` file (D72).
  static bool isOwnBackupPartFile(String fileName, String deviceTag) {
    if (!fileName.endsWith('.part')) return false;
    final stem = fileName.substring(0, fileName.length - '.part'.length);
    final parsed = parseBackupFileName(stem);
    if (parsed == null) return false;
    if (deviceTag.isEmpty) return parsed.deviceTag == null;
    return parsed.deviceTag == deviceTag;
  }

  /// Lists and sorts valid backup files (or safety copies) newest first strictly by
  /// UTC stamp then collision suffix — never by filesystem mtime (Step 10, D83).
  static List<BackupFileListItem> sortNewestFirst(
    Iterable<BackupFolderFileEntry> entries, {
    bool isSafety = false,
  }) {
    final parsed = <BackupFileListItem>[];
    for (final e in entries) {
      final meta = isSafety
          ? parseSafetyFileName(e.name)
          : parseBackupFileName(e.name);
      if (meta == null) continue;
      parsed.add(
        BackupFileListItem(
          fileName: e.name,
          stamp: meta.stamp,
          collisionSuffix: meta.collisionSuffix,
          sizeBytes: e.sizeBytes,
        ),
      );
    }
    parsed.sort((a, b) {
      final stampCmp = b.stamp.compareTo(a.stamp);
      if (stampCmp != 0) return stampCmp;
      final suffixCmp = b.collisionSuffix.compareTo(a.collisionSuffix);
      if (suffixCmp != 0) return suffixCmp;
      return b.fileName.compareTo(a.fileName);
    });
    return parsed;
  }

  /// Computes the exact list of filenames to DELETE under the normative Rev 6.32
  /// D72 + D85 retention algorithm:
  /// - Suspended completely when [pruningSuspended] is true (`dbSuspect` or data-check issues).
  /// - Considers ONLY candidates carrying [deviceTag] (other tags, untagged, or foreign files
  ///   are NEVER deleted).
  /// - Keeps the union of:
  ///   (a) newest 7 candidates
  ///   (b) newest candidate of each of the 7 most recent distinct UTC days
  ///   (c) newest candidate of each of the 8 most recent distinct ISO 8601 weeks
  ///   (d) newest candidate of each of the 12 most recent distinct UTC months
  ///   (e) newest candidate of every distinct UTC year (kept forever)
  ///   (f) [protectedDataBackupFile] (D66)
  static List<String> selectFilesToDelete({
    required Iterable<BackupFolderFileEntry> entries,
    required String deviceTag,
    String? protectedDataBackupFile,
    bool pruningSuspended = false,
  }) {
    if (pruningSuspended || deviceTag.trim().isEmpty) {
      return const <String>[];
    }

    final normalizedTag = deviceTag.trim().toLowerCase();
    final candidates = <ParsedBackupFileName>[];
    for (final e in entries) {
      final parsed = parseBackupFileName(e.name);
      if (parsed == null) continue;
      if (parsed.deviceTag != normalizedTag) continue;
      candidates.add(parsed);
    }

    if (candidates.isEmpty) return const <String>[];

    // Sort candidates newest first: UTC stamp DESC, collisionSuffix DESC, fileName DESC.
    candidates.sort((a, b) {
      final stampCmp = b.stamp.compareTo(a.stamp);
      if (stampCmp != 0) return stampCmp;
      final suffixCmp = b.collisionSuffix.compareTo(a.collisionSuffix);
      if (suffixCmp != 0) return suffixCmp;
      return b.fileName.compareTo(a.fileName);
    });

    final keep = <String>{};
    final keptDays = <String>{};
    final keptWeeks = <String>{};
    final keptMonths = <String>{};
    final keptYears = <String>{};

    for (var i = 0; i < candidates.length; i++) {
      final c = candidates[i];
      var shouldKeep = false;

      // (a) Newest 7 candidates
      if (i < 7) {
        shouldKeep = true;
      }

      // (b) Newest of each of the 7 most recent distinct UTC days
      final dayKey = c.utcDayKey;
      if (keptDays.length < 7 && keptDays.add(dayKey)) {
        shouldKeep = true;
      }

      // (c) Newest of each of the 8 most recent distinct ISO 8601 weeks
      final weekKey = c.isoWeekKey;
      if (keptWeeks.length < 8 && keptWeeks.add(weekKey)) {
        shouldKeep = true;
      }

      // (d) Newest of each of the 12 most recent distinct UTC months
      final monthKey = c.utcMonthKey;
      if (keptMonths.length < 12 && keptMonths.add(monthKey)) {
        shouldKeep = true;
      }

      // (e) Newest of every distinct UTC year (kept forever)
      final yearKey = c.utcYearKey;
      if (keptYears.add(yearKey)) {
        shouldKeep = true;
      }

      // (f) Protected latest backup holding data (D66)
      if (protectedDataBackupFile != null &&
          c.fileName == protectedDataBackupFile) {
        shouldKeep = true;
      }

      if (shouldKeep) {
        keep.add(c.fileName);
      }
    }

    return [
      for (final c in candidates)
        if (!keep.contains(c.fileName)) c.fileName,
    ];
  }

  static DateTime? _parseStampUtc(String yyyymmdd, String hhmmss) {
    final y = int.tryParse(yyyymmdd.substring(0, 4));
    final mo = int.tryParse(yyyymmdd.substring(4, 6));
    final d = int.tryParse(yyyymmdd.substring(6, 8));
    final h = int.tryParse(hhmmss.substring(0, 2));
    final mi = int.tryParse(hhmmss.substring(2, 4));
    final s = int.tryParse(hhmmss.substring(4, 6));
    if (y == null ||
        mo == null ||
        d == null ||
        h == null ||
        mi == null ||
        s == null) {
      return null;
    }
    if (mo < 1 || mo > 12 || d < 1 || d > 31 || h > 23 || mi > 59 || s > 59) {
      return null;
    }
    return DateTime.utc(y, mo, d, h, mi, s);
  }
}
