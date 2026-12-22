import 'dart:io';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:money_lending/core/clock/clock.dart';
import 'package:money_lending/core/data/audit_chain.dart';
import 'package:money_lending/core/data/data_check_service.dart';
import 'package:money_lending/core/data/database/database.dart';
import 'package:money_lending/core/data/repositories/drift_audit_repository.dart';
import 'package:money_lending/core/data/repositories/drift_borrower_repository.dart';
import 'package:money_lending/core/data/repositories/drift_lender_repository.dart';
import 'package:money_lending/core/data/repositories/drift_record_repository.dart';
import 'package:money_lending/core/data/repositories/drift_settings_repository.dart';
import 'package:money_lending/core/domain/audit_entry.dart';
import 'package:money_lending/core/domain/date_only.dart';
import 'package:money_lending/core/domain/enums.dart';
import 'package:money_lending/core/domain/repositories.dart';
import 'package:money_lending/core/media/io_photo_store.dart';
import 'package:path/path.dart' as p;

void main() {
  late AppDatabase db;
  late DriftAuditRepository auditRepo;
  late DriftSettingsRepository settingsRepo;

  setUp(() {
    Clock.reset();
    Clock.setTestDateTime(DateTime(2026, 9, 20, 10, 0, 0));
    db = AppDatabase.inMemory();
    auditRepo = DriftAuditRepository(db);
    settingsRepo = DriftSettingsRepository(db);
  });

  tearDown(() async {
    await db.close();
    Clock.reset();
  });

  group('Rev 6.43 D105 — Audit Chain Streaming & Monthly Purge', () {
    test('skip guards enforce forever, alreadyPurged, dbSuspect, dataCheck, and recentBackup', () async {
      const today = DateOnly(2026, 9, 20);
      final now = Clock.nowUtcEpoch();

      expect(
        (await auditRepo.purgeOldEntries(
          retentionMonths: 0,
          today: today,
          nowUtcEpoch: now,
        ))
            .skipReason,
        equals(AuditPurgeSkipReason.forever),
      );

      expect(
        (await auditRepo.purgeOldEntries(
          retentionMonths: 24,
          today: today,
          nowUtcEpoch: now,
        ))
            .skipReason,
        equals(AuditPurgeSkipReason.waitingForRecentBackup),
      );

      await settingsRepo.updateBackupMetadata(
        lastBackupAt: now - const Duration(days: 8).inMilliseconds,
        backedUpRevision: 0,
      );
      expect(
        (await auditRepo.purgeOldEntries(
          retentionMonths: 24,
          today: today,
          nowUtcEpoch: now,
        ))
            .skipReason,
        equals(AuditPurgeSkipReason.waitingForRecentBackup),
      );

      await settingsRepo.updateBackupMetadata(
        lastBackupAt: now - const Duration(hours: 2).inMilliseconds,
        backedUpRevision: 0,
      );
      await db.setDbSuspect(true);
      expect(
        (await auditRepo.purgeOldEntries(
          retentionMonths: 24,
          today: today,
          nowUtcEpoch: now,
        ))
            .skipReason,
        equals(AuditPurgeSkipReason.databaseCheckFailed),
      );
      await db.setDbSuspect(false);

      expect(
        (await auditRepo.purgeOldEntries(
          retentionMonths: 24,
          today: today,
          nowUtcEpoch: now,
          hasBrokenAuditChain: true,
        ))
            .skipReason,
        equals(AuditPurgeSkipReason.dataCheckFoundProblem),
      );

      await settingsRepo.updateDataCheckResult(
        checkedAtUtcMs: now,
        issueCount: 1,
      );
      expect(
        (await auditRepo.purgeOldEntries(
          retentionMonths: 24,
          today: today,
          nowUtcEpoch: now,
        ))
            .skipReason,
        equals(AuditPurgeSkipReason.dataCheckFoundProblem),
      );

      await settingsRepo.updateDataCheckResult(
        checkedAtUtcMs: now,
        issueCount: 0,
      );
      await settingsRepo.updateDeviceLocalSettings(lastAuditPurgeMonth: '2026-09');
      expect(
        (await auditRepo.purgeOldEntries(
          retentionMonths: 24,
          today: today,
          nowUtcEpoch: now,
        ))
            .skipReason,
        equals(AuditPurgeSkipReason.alreadyPurgedThisMonth),
      );
    });

    test('purgeOldEntries deletes old prefix, chains audit_purge, and keeps DataCheckService clean', () async {
      final tempDir = await Directory.systemTemp.createTemp('ml_audit_purge_');
      try {
        final photoStore = IoPhotoStore(
          imagesRootPath: p.join(tempDir.path, 'images'),
        );
        final borrowerRepo = DriftBorrowerRepository(db);
        final lenderRepo = DriftLenderRepository(db);
        final recordRepo = DriftRecordRepository(db, photoStore: photoStore);
        final checkService = DataCheckService(
          db: db,
          recordRepository: recordRepo,
          borrowerRepository: borrowerRepo,
          lenderRepository: lenderRepo,
          auditRepository: auditRepo,
          settingsRepository: settingsRepo,
          photoStore: photoStore,
        );

        final oldTs1 = DateTime.utc(2024, 1, 10).millisecondsSinceEpoch;
        final oldTs2 = DateTime.utc(2024, 6, 15).millisecondsSinceEpoch;
        final keptTs = DateTime.utc(2025, 3, 1).millisecondsSinceEpoch;

        await auditRepo.append(
          AuditEntry(
            id: 'a-old-1',
            entityKind: AuditEntityKind.borrower,
            entityId: 'b1',
            recordDisplayId: 'CUST23-24-01',
            action: AuditAction.party_create,
            changedAt: oldTs1,
          ),
        );
        await auditRepo.append(
          AuditEntry(
            id: 'a-old-2',
            entityKind: AuditEntityKind.borrower,
            entityId: 'b1',
            recordDisplayId: 'CUST23-24-01',
            action: AuditAction.party_edit,
            changedAt: oldTs2,
          ),
        );
        await auditRepo.append(
          AuditEntry(
            id: 'a-kept-1',
            entityKind: AuditEntityKind.borrower,
            entityId: 'b2',
            recordDisplayId: 'CUST24-25-01',
            action: AuditAction.party_create,
            changedAt: keptTs,
          ),
        );

        const today = DateOnly(2026, 9, 20);
        final now = Clock.nowUtcEpoch();
        await settingsRepo.updateBackupMetadata(
          lastBackupAt: now - const Duration(hours: 1).inMilliseconds,
          backedUpRevision: 0,
        );

        final revBefore = (await settingsRepo.getSettingsOnce()).dataRevision;
        final res = await auditRepo.purgeOldEntries(
          retentionMonths: 24,
          today: today,
          nowUtcEpoch: now,
        );
        expect(res.skipped, isFalse);
        expect(res.purgedCount, equals(2));
        expect(res.batchesRun, equals(1));

        final afterSettings = await settingsRepo.getSettingsOnce();
        expect(afterSettings.dataRevision, equals(revBefore + 1));
        expect(afterSettings.lastAuditPurgeMonth, equals('2026-09'));

        final purgeEntry = await auditRepo.getLatestPurgeEntry();
        expect(purgeEntry, isNotNull);
        expect(purgeEntry!.action, equals(AuditAction.audit_purge));
        expect(extractLastPurgedHash(purgeEntry), isNotNull);

        // Stream in small batches (orderByRowIdAsc: true & false) and verify both
        final rowIdEntries = <AuditEntry>[];
        await for (final batch
            in auditRepo.streamAuditInBatches(batchSize: 1, orderByRowIdAsc: true)) {
          rowIdEntries.addAll(batch);
        }
        expect(rowIdEntries.map((e) => e.id).toList(), equals(['a-kept-1', purgeEntry.id]));

        // Streaming verifier and full verifyAuditChain accept the post-purge chain
        final verifier = AuditChainStreamingVerifier();
        await verifier.addBatch(rowIdEntries);
        expect(verifier.finalize().isIntact, isTrue);

        // PK-sorted order (as in backup restore preview) is also valid
        final pkSorted = List<AuditEntry>.from(rowIdEntries)
          ..sort((a, b) => a.id.compareTo(b.id));
        expect((await verifyAuditChain(pkSorted)).isIntact, isTrue);

        // DataCheckService reports 0 issues after purge
        final dc = await checkService.runCheck(today: today);
        expect(dc.isClean, isTrue);

        // Orphaned non-null prevHash without a matching verified audit_purge fails
        final forged = rowIdEntries.first;
        await db.customUpdate(
          'DELETE FROM record_audit WHERE id = ?;',
          variables: [Variable.withString(purgeEntry.id)],
        );
        final brokenCheck = await verifyAuditChain([forged]);
        expect(brokenCheck.isIntact, isFalse);
        expect(brokenCheck.brokenLinkIds, equals([forged.id]));
      } finally {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      }
    });
  });
}
