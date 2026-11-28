import 'dart:io';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import '../../domain/date_only.dart';
import '../../domain/enums.dart';
import '../../domain/exceptions.dart';
import '../../domain/record_type.dart';
import '../../domain/retired_id.dart';
import '../../engine/ledger_engine.dart';
import 'converters.dart';
import 'tables.dart';

part 'database.g.dart';

/// Top-level callback setting required SQLite PRAGMAs on EVERY connection.
///
/// RULE: PRAGMA foreign_keys = ON, journal_mode = WAL, busy_timeout = 5000
/// must be set in the connection setup callback of EVERY connection
/// (UI isolate, background isolate, tests). foreign_keys cannot change inside
/// a transaction, so it is never set later.
void setupSqlitePragmas(dynamic rawDb) {
  rawDb.execute('PRAGMA foreign_keys = ON;');
  rawDb.execute('PRAGMA journal_mode = WAL;');
  rawDb.execute('PRAGMA busy_timeout = 5000;');
}

/// Public shared connection opener used by the UI isolate and Android background alarm isolate (§4).
///
/// Applies all Step 2 SQLite PRAGMAs (`foreign_keys`, `journal_mode = WAL`, `busy_timeout = 5000`).
/// Uses app support directory on Windows and app documents directory on Android (§1.4).
LazyDatabase openAppConnection({
  bool inBackgroundIsolate = false,
  String dbName = 'moneylending.sqlite',
}) {
  return LazyDatabase(() async {
    final Directory dbFolder;
    if (Platform.isWindows) {
      dbFolder = await getApplicationSupportDirectory();
    } else {
      dbFolder = await getApplicationDocumentsDirectory();
    }
    final file = File(p.join(dbFolder.path, dbName));
    if (inBackgroundIsolate) {
      return NativeDatabase(
        file,
        setup: setupSqlitePragmas,
      );
    }
    return NativeDatabase.createInBackground(
      file,
      setup: setupSqlitePragmas,
    );
  });
}

/// Opens a connection pointing to an explicit filesystem [file], applying Step 2 PRAGMAs.
NativeDatabase openFileConnection(File file) {
  return NativeDatabase(
    file,
    setup: setupSqlitePragmas,
  );
}

/// Legacy alias delegating to [openAppConnection].
LazyDatabase openConnection({String dbName = 'moneylending.sqlite'}) {
  return openAppConnection(dbName: dbName);
}

/// Creates an in-memory [NativeDatabase] connection for testing.
NativeDatabase openInMemoryConnection() {
  return NativeDatabase.memory(
    setup: setupSqlitePragmas,
  );
}

/// Returns true when [error] is a transient SQLite unique-index violation or
/// `SQLITE_BUSY` / `SQLITE_BUSY_SNAPSHOT` contention eligible for retry (§4).
bool isRetryableSqliteConflict(Object error) {
  if (error is SqliteException) {
    final primary = error.resultCode;
    final extended = error.extendedResultCode;
    // SQLITE_BUSY (5), SQLITE_BUSY_RECOVERY (261), SQLITE_BUSY_SNAPSHOT (517)
    if (primary == 5 || extended == 517 || extended == 261) {
      return true;
    }
    // SQLITE_CONSTRAINT_UNIQUE (2067), SQLITE_CONSTRAINT_PRIMARYKEY (1555)
    if (extended == 2067 || extended == 1555) {
      return true;
    }
    if (primary == 19 &&
        error.message.toUpperCase().contains('UNIQUE CONSTRAINT FAILED')) {
      return true;
    }
  }
  final msg = error.toString().toUpperCase();
  return msg.contains('SQLITE_BUSY_SNAPSHOT') ||
      msg.contains('SQLITE_BUSY') ||
      msg.contains('UNIQUE CONSTRAINT FAILED');
}

/// Executes [action] translating raw SQLite CHECK and FOREIGN KEY violations
/// into typed domain exceptions (§4.2 Item 9).
Future<T> guardSqliteConstraints<T>(Future<T> Function() action) async {
  try {
    return await action();
  } catch (e) {
    if (e is SqliteException) {
      final upper = e.message.toUpperCase();
      if (e.extendedResultCode == 787 ||
          upper.contains('FOREIGN KEY CONSTRAINT FAILED')) {
        throw ForeignKeyViolationException(e.message);
      }
      if (e.extendedResultCode == 275 ||
          upper.contains('CHECK CONSTRAINT FAILED')) {
        throw CheckConstraintViolationException(e.message);
      }
    }
    final str = e.toString().toUpperCase();
    if (str.contains('FOREIGN KEY CONSTRAINT FAILED')) {
      throw ForeignKeyViolationException(e.toString());
    }
    if (str.contains('CHECK CONSTRAINT FAILED')) {
      throw CheckConstraintViolationException(e.toString());
    }
    rethrow;
  }
}

@DriftDatabase(
  tables: [
    Borrowers,
    Lenders,
    Records,
    LedgerItems,
    ItemImages,
    Payments,
    Settings,
    ItemRates,
    RetiredIds,
    RecordAudit,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(openAppConnection());
  AppDatabase.inMemory() : super(openInMemoryConnection());
  AppDatabase.forTesting(super.e);

  @override
  int get schemaVersion => 1;

  static const _uuid = Uuid();

  /// Generates a new UUID v4 string for internal table IDs (R63-1, D44).
  static String newId() => _uuid.v4();

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await m.createAll();
          // Seed initial single settings row (id = 1)
          await into(settings).insert(
            const SettingsCompanion(
              id: Value(1),
              name: Value(''),
              phone: Value(''),
              address: Value(''),
              defaultInterestRate: Value(200),
              dataRevision: Value(0),
              backedUpRevision: Value(0),
              autoBackupEnabled: Value(true),
              appLockEnabled: Value(false),
              lockTimeoutMinutes: Value(5),
              notificationDetail: Value(true),
            ),
          );
        },
        onUpgrade: (m, from, to) async {
          // Schema migrations will be handled here per released schemaVersion
        },
      );

  /// Central data revision transaction helper (R65-1, D48).
  ///
  /// Atomically executes [action] and raises [settings.dataRevision] by 1
  /// inside the transaction. If the transaction fails or rolls back,
  /// dataRevision is also rolled back.
  Future<T> transactionWithDataRevision<T>(Future<T> Function() action) {
    return transaction(() async {
      final result = await action();
      await customUpdate(
        'UPDATE settings SET data_revision = data_revision + 1 WHERE id = 1;',
        updates: {settings},
      );
      return result;
    });
  }

  /// Executes [action] inside an atomic transaction that raises [settings.dataRevision],
  /// retrying up to [maxRetries] times (default 3) on unique-index violations or
  /// `SQLITE_BUSY_SNAPSHOT` (§4).
  Future<T> transactionWithDataRevisionRetry<T>(
    Future<T> Function() action, {
    int maxRetries = 3,
  }) async {
    int attempt = 0;
    while (true) {
      try {
        return await transactionWithDataRevision(action);
      } catch (e) {
        if (attempt >= maxRetries || !isRetryableSqliteConflict(e)) {
          rethrow;
        }
        attempt++;
        await Future<void>.delayed(Duration(milliseconds: 5 * attempt));
      }
    }
  }

  /// Collects all currently referenced photo relative paths from `borrowers.photo_file`
  /// and `item_images.file` for orphan sweeping (§4, R614-10).
  Future<Set<String>> getReferencedPhotoPaths() async {
    final borrowerRows =
        await (select(borrowers)..where((b) => b.photoFile.isNotNull())).get();
    final imageRows = await select(itemImages).get();

    return {
      for (final b in borrowerRows)
        if (b.photoFile != null && b.photoFile!.isNotEmpty) b.photoFile!,
      for (final img in imageRows)
        if (img.file.isNotEmpty) img.file,
    };
  }
}
