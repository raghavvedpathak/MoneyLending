import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite3;
import 'package:uuid/uuid.dart';

import '../../domain/date_only.dart';
import '../../domain/enums.dart';
import '../../domain/exceptions.dart';
import '../../domain/money.dart';
import '../../domain/record_type.dart';
import '../../domain/retired_id.dart';
import 'converters.dart';
import 'schema_versions.dart';
import 'tables.dart';

part 'database.g.dart';

/// Top-level callback setting required SQLite PRAGMAs on EVERY connection
/// (UI isolate, background isolate, tests) — Step 2 & FIX-SQLITE3-1.
void setupSqlitePragmas(sqlite3.Database rawDb) {
  rawDb
    ..execute('PRAGMA foreign_keys = ON;')
    ..execute('PRAGMA journal_mode = WAL;')
    ..execute('PRAGMA busy_timeout = 5000;');
}

/// Public shared connection opener used by the UI isolate and Android background
/// alarm isolate (Step 4, D69).
///
/// Always stores the live database inside `getApplicationSupportDirectory()`
/// on both Android and Windows (D69) — never in the user's Documents folder.
LazyDatabase openAppConnection({
  bool inBackgroundIsolate = false,
  String dbName = 'moneylending.sqlite',
}) {
  return LazyDatabase(() async {
    final dbFolder = await getApplicationSupportDirectory();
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

/// Creates an in-memory [NativeDatabase] connection for testing.
NativeDatabase openInMemoryConnection() {
  return NativeDatabase.memory(
    setup: setupSqlitePragmas,
  );
}

/// Returns true when [error] is a transient SQLite unique-index violation or
/// `SQLITE_BUSY` / `SQLITE_BUSY_SNAPSHOT` contention eligible for retry (Step 4).
bool isRetryableSqliteConflict(Object error) {
  if (error is sqlite3.SqliteException) {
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

/// Executes [action], translating raw SQLite CHECK and FOREIGN KEY violations
/// into typed domain exceptions (§4.2 Item 9).
Future<T> guardSqliteConstraints<T>(Future<T> Function() action) async {
  try {
    return await action();
  } on sqlite3.SqliteException catch (e) {
    final upper = e.message.toUpperCase();
    if (e.extendedResultCode == 787 ||
        upper.contains('FOREIGN KEY CONSTRAINT FAILED')) {
      throw ForeignKeyViolationException(e.message);
    }
    if (e.extendedResultCode == 275 ||
        upper.contains('CHECK CONSTRAINT FAILED')) {
      throw CheckConstraintViolationException(e.message);
    }
    rethrow;
  } on Object catch (e) {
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

  /// Generates a new UUID v4 string for internal table IDs (D44).
  static String newId() => _uuid.v4();

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await m.createAll();
          await into(settings).insert(
            const SettingsCompanion(
              id: Value(1),
              name: Value(''),
              phone: Value(null),
              address: Value(''),
              defaultInterestRate: Value(0),
              dataRevision: Value(0),
              backedUpRevision: Value(0),
              autoBackupEnabled: Value(true),
              appLockEnabled: Value(false),
              lockTimeoutMinutes: Value(5),
              notificationDetail: Value(false),
            ),
          );
        },
        onUpgrade: stepByStep(),
      );

  /// Central data revision transaction helper (D48).
  /// Atomically executes [action] and raises `settings.data_revision` by 1.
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

  /// Executes [action] inside an atomic transaction that raises `settings.data_revision`,
  /// retrying up to [maxRetries] times (default 3) on unique-index or busy conflicts (Step 4).
  Future<T> transactionWithDataRevisionRetry<T>(
    Future<T> Function() action, {
    int maxRetries = 3,
  }) async {
    var attempt = 0;
    while (true) {
      try {
        return await transactionWithDataRevision(action);
      } on Object catch (e) {
        if (attempt >= maxRetries || !isRetryableSqliteConflict(e)) {
          rethrow;
        }
        attempt++;
        await Future<void>.delayed(Duration(milliseconds: 5 * attempt));
      }
    }
  }

  /// Collects all currently referenced photo relative paths for orphan sweeping (Step 4).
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
