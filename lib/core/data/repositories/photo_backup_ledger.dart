import 'package:drift/drift.dart';

import '../../clock/clock.dart';
import '../database/database.dart';

/// Device-local backup ledger over `photo_backup_state` (D87, Step 4).
/// Never raises `dataRevision` and is never exported or imported.
class PhotoBackupLedger {
  const PhotoBackupLedger(this.db);

  final AppDatabase db;

  /// Returns true when [file] (relative path including `yyyy-MM` shard) is recorded as copied.
  Future<bool> isCopied(String file) async {
    final row = await (db.select(db.photoBackupState)
          ..where((t) => t.file.equals(file)))
        .getSingleOrNull();
    return row != null;
  }

  /// Returns the full set of relative paths currently recorded as copied.
  Future<Set<String>> getAllCopiedFiles() async {
    final rows = await db.select(db.photoBackupState).get();
    return {for (final r in rows) r.file};
  }

  /// Marks [file] as copied AFTER its copy to the backup folder succeeded (D87).
  Future<void> markCopied(String file) async {
    await db.into(db.photoBackupState).insertOnConflictUpdate(
          PhotoBackupStateCompanion(
            file: Value(file),
            copiedAt: Value(Clock.nowUtcEpoch()),
          ),
        );
  }

  /// Marks a batch of [files] as copied in one transaction (used when refilling after scan).
  Future<void> markAllCopied(Iterable<String> files) async {
    final list = files.toList();
    if (list.isEmpty) return;
    final now = Clock.nowUtcEpoch();
    await db.batch((batch) {
      batch.insertAllOnConflictUpdate(
        db.photoBackupState,
        [
          for (final file in list)
            PhotoBackupStateCompanion(
              file: Value(file),
              copiedAt: Value(now),
            ),
        ],
      );
    });
  }

  /// Deletes rows for [files] found missing during shard verification (D87).
  Future<void> removeMissing(Iterable<String> files) async {
    final list = files.toList();
    if (list.isEmpty) return;
    const chunkSize = 400;
    for (var i = 0; i < list.length; i += chunkSize) {
      final slice = list.sublist(
        i,
        i + chunkSize > list.length ? list.length : i + chunkSize,
      );
      await (db.delete(db.photoBackupState)
            ..where((t) => t.file.isIn(slice)))
          .go();
    }
  }

  /// Empties the ledger (called on missing backup/Photos folder, lost permission, or Reset app).
  Future<void> clear() async {
    await db.delete(db.photoBackupState).go();
  }
}
