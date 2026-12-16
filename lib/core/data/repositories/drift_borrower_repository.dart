import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:synchronized/synchronized.dart';

import '../../clock/clock.dart';
import '../../domain/date_only.dart';
import '../../domain/enums.dart';
import '../../domain/exceptions.dart';
import '../../domain/party.dart' as domain;
import '../../domain/photo_store.dart';
import '../../domain/repositories.dart';
import '../../domain/retired_id.dart';
import '../../engine/ledger_engine.dart';
import '../audit_chain.dart';
import '../database/database.dart';
import 'drift_mappers.dart';

/// Drift implementation of [BorrowerRepository] (Step 4, D27, D63, D88, D91).
class DriftBorrowerRepository implements BorrowerRepository {
  DriftBorrowerRepository(
    this.db, {
    this.photoStore,
    Lock? insertLock,
  }) : _insertLock = insertLock ?? Lock();

  final AppDatabase db;
  final PhotoStore? photoStore;
  final Lock _insertLock;

  @override
  Stream<List<domain.Borrower>> watchAllBorrowers() {
    return (db.select(db.borrowers)
          ..orderBy([
            (b) => OrderingTerm.asc(b.createdAt),
            (b) => OrderingTerm.asc(b.id),
          ]))
        .watch()
        .map((rows) => rows.map(borrowerFromRow).toList());
  }

  @override
  Future<List<domain.Borrower>> getAllBorrowersOnce() async {
    final rows = await (db.select(db.borrowers)
          ..orderBy([
            (b) => OrderingTerm.asc(b.createdAt),
            (b) => OrderingTerm.asc(b.id),
          ]))
        .get();
    return rows.map(borrowerFromRow).toList();
  }

  @override
  Stream<domain.Borrower?> watchBorrowerById(String id) {
    return (db.select(db.borrowers)..where((b) => b.id.equals(id)))
        .watchSingleOrNull()
        .map((row) => row == null ? null : borrowerFromRow(row));
  }

  @override
  Future<domain.Borrower?> getBorrowerById(String id) async {
    final row = await (db.select(db.borrowers)..where((b) => b.id.equals(id)))
        .getSingleOrNull();
    return row == null ? null : borrowerFromRow(row);
  }

  @override
  Future<domain.Borrower> insertBorrowerWithSequence({
    required String name,
    String? phone,
    String address = '',
    SavedPhoto? photo,
    DateOnly? createdDate,
  }) async {
    final trimmedName = name.trim();
    final normalizedPhone = normalizeOptionalText(phone);
    final trimmedAddress = address.trim();
    if (trimmedName.isEmpty) {
      if (photo != null) await photoStore?.delete(photo.relativePath);
      throw const DomainValidationException(
        'borrower_name_empty',
        field: 'name',
      );
    }

    try {
      return await _insertLock.synchronized(() {
        return guardSqliteConstraints(
          () => db.transactionWithDataRevisionRetry(() async {
            final refDate = (createdDate ?? Clock.today()).toLocalMidnight();
            final prefix = borrowerIdPrefix(refDate);
            final upperBound = '$prefix~';

            // D88(5): Range seek on unique index (no LIKE scan, no MAX/ORDER BY on ID text)
            final liveRows = await (db.selectOnly(db.borrowers)
                  ..addColumns([db.borrowers.displayId])
                  ..where(
                    db.borrowers.displayId.isBiggerOrEqualValue(prefix) &
                        db.borrowers.displayId.isSmallerThanValue(upperBound),
                  ))
                .map((row) => row.read(db.borrowers.displayId)!)
                .get();
            final retiredRows = await (db.selectOnly(db.retiredIds)
                  ..addColumns([db.retiredIds.displayId])
                  ..where(
                    db.retiredIds.kind.equalsValue(IdKind.borrower) &
                        db.retiredIds.displayId.isBiggerOrEqualValue(prefix) &
                        db.retiredIds.displayId.isSmallerThanValue(upperBound),
                  ))
                .map((row) => row.read(db.retiredIds.displayId)!)
                .get();

            final nextSeq = nextSequence(prefix, liveRows, retiredRows);
            final displayId = formatDisplayId(prefix, nextSeq);

            final id = AppDatabase.newId();
            final now = Clock.nowUtcEpoch();

            await db.into(db.borrowers).insert(
                  BorrowersCompanion(
                    id: Value(id),
                    displayId: Value(displayId),
                    name: Value(trimmedName),
                    phone: Value(normalizedPhone),
                    address: Value(trimmedAddress),
                    photoFile: Value(photo?.relativePath),
                    createdAt: Value(now),
                    updatedAt: Value(now),
                  ),
                );

            await appendChainedAuditEntry(
              db,
              entityKind: AuditEntityKind.borrower,
              entityId: id,
              recordDisplayId: displayId,
              action: AuditAction.party_create,
              changedAt: now,
              newValue: jsonEncode({
                'name': trimmedName,
                'phone': normalizedPhone,
                'address': trimmedAddress,
                if (photo != null) 'photoId': photo.fileName,
                'photoCount': photo != null ? 1 : 0,
              }),
            );

            return domain.Borrower(
              id: id,
              displayId: displayId,
              name: trimmedName,
              phone: normalizedPhone,
              address: trimmedAddress,
              photoFile: photo?.relativePath,
              createdAt: now,
              updatedAt: now,
            );
          }),
        );
      });
    } on Object {
      if (photo != null) {
        await photoStore?.delete(photo.relativePath);
      }
      rethrow;
    }
  }

  @override
  Future<domain.Borrower> updateBorrower(
    domain.Borrower borrower, {
    SavedPhoto? photo,
    bool removePhoto = false,
  }) async {
    final trimmedName = borrower.name.trim();
    final normalizedPhone = normalizeOptionalText(borrower.phone);
    if (trimmedName.isEmpty) {
      if (photo != null) await photoStore?.delete(photo.relativePath);
      throw const DomainValidationException(
        'borrower_name_empty',
        field: 'name',
      );
    }

    String? oldPhotoToDeleteAfterCommit;

    try {
      final updated = await guardSqliteConstraints(
        () => db.transactionWithDataRevision(() async {
          final existing = await (db.select(db.borrowers)
                ..where((b) => b.id.equals(borrower.id)))
              .getSingleOrNull();
          if (existing == null) {
            throw RecordNotFoundException('borrower', borrower.id);
          }

          final String? newPhotoFile;
          if (photo != null) {
            newPhotoFile = photo.relativePath;
          } else if (removePhoto) {
            newPhotoFile = null;
          } else if (borrower.photoFile != existing.photoFile) {
            newPhotoFile = borrower.photoFile;
          } else {
            newPhotoFile = existing.photoFile;
          }

          final trimmedAddress = (borrower.address ?? '').trim();
          final now = Clock.nowUtcEpoch();

          final oldChanged = <String, dynamic>{};
          final newChanged = <String, dynamic>{};

          if (existing.name != trimmedName) {
            oldChanged['name'] = existing.name;
            newChanged['name'] = trimmedName;
          }
          if (existing.phone != normalizedPhone) {
            oldChanged['phone'] = existing.phone;
            newChanged['phone'] = normalizedPhone;
          }
          if (existing.address != trimmedAddress) {
            oldChanged['address'] = existing.address;
            newChanged['address'] = trimmedAddress;
          }
          if (existing.photoFile != newPhotoFile) {
            oldChanged['photoId'] = existing.photoFile != null
                ? SavedPhoto.fileNameOf(existing.photoFile!)
                : null;
            oldChanged['photoCount'] = existing.photoFile != null ? 1 : 0;
            newChanged['photoId'] = newPhotoFile != null
                ? SavedPhoto.fileNameOf(newPhotoFile)
                : null;
            newChanged['photoCount'] = newPhotoFile != null ? 1 : 0;
            if (existing.photoFile != null) {
              oldPhotoToDeleteAfterCommit = existing.photoFile;
            }
          }

          await (db.update(db.borrowers)..where((b) => b.id.equals(borrower.id)))
              .write(
            BorrowersCompanion(
              name: Value(trimmedName),
              phone: Value(normalizedPhone),
              address: Value(trimmedAddress),
              photoFile: Value(newPhotoFile),
              updatedAt: Value(now),
            ),
          );

          await appendChainedAuditEntry(
            db,
            entityKind: AuditEntityKind.borrower,
            entityId: existing.id,
            recordDisplayId: existing.displayId,
            action: AuditAction.party_edit,
            changedAt: now,
            oldValue: jsonEncode(oldChanged),
            newValue: jsonEncode(newChanged),
          );

          return domain.Borrower(
            id: existing.id,
            displayId: existing.displayId,
            name: trimmedName,
            phone: normalizedPhone,
            address: trimmedAddress,
            photoFile: newPhotoFile,
            createdAt: existing.createdAt,
            updatedAt: now,
          );
        }),
      );

      if (oldPhotoToDeleteAfterCommit != null) {
        await photoStore?.delete(oldPhotoToDeleteAfterCommit!);
      }

      return updated;
    } on Object {
      if (photo != null) {
        await photoStore?.delete(photo.relativePath);
      }
      rethrow;
    }
  }

  @override
  Future<void> deleteBorrower(String id) async {
    String? photoToDeleteAfterCommit;

    await guardSqliteConstraints(
      () => db.transactionWithDataRevision(() async {
        final existing = await (db.select(db.borrowers)
              ..where((b) => b.id.equals(id)))
            .getSingleOrNull();
        if (existing == null) {
          throw RecordNotFoundException('borrower', id);
        }

        final linkedRecords = await (db.select(db.records)
              ..where((r) => r.borrowerId.equals(id)))
            .get();
        if (linkedRecords.isNotEmpty) {
          throw BorrowerHasRecordsException(
            borrowerId: id,
            recordCount: linkedRecords.length,
          );
        }

        photoToDeleteAfterCommit = existing.photoFile;
        final now = Clock.nowUtcEpoch();

        await appendChainedAuditEntry(
          db,
          entityKind: AuditEntityKind.borrower,
          entityId: existing.id,
          recordDisplayId: existing.displayId,
          action: AuditAction.party_delete,
          changedAt: now,
        );

        // Unlinked delete does NOT write retired_ids (D27).
        await (db.delete(db.borrowers)..where((b) => b.id.equals(id))).go();
      }),
    );

    if (photoToDeleteAfterCommit != null) {
      await photoStore?.delete(photoToDeleteAfterCommit!);
    }
  }
}
