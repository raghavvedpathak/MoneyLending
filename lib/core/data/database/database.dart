import 'dart:io';
import 'dart:math';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite3;
import 'package:uuid/uuid.dart';

import '../../clock/clock.dart';
import '../../domain/caps.dart';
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

/// Secure-storage key name for the 32-byte SQLCipher database key (Step 2, D71).
const String databaseEncryptionKeyName = 'db.key';

/// Secure-storage key name for the 32-byte encrypted backup master key (D83).
const String backupEncryptionMasterKeyName = 'backup.master_key';

/// Deterministic 64-hex-char key used ONLY for ephemeral in-memory tests.
const String defaultTestDatabaseKeyHex =
    '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef';

final RegExp _hexKeyRegex = RegExp(r'^[0-9a-f]{64}$');

/// Generates 32 cryptographically random bytes formatted as 64 lowercase hex characters (D71).
String generateDatabaseKeyHex() {
  final rng = Random.secure();
  final buf = StringBuffer();
  for (var i = 0; i < 32; i++) {
    buf.write(rng.nextInt(256).toRadixString(16).padLeft(2, '0'));
  }
  return buf.toString();
}

/// Generates 6 random lowercase hex characters for `settings.deviceTag` (D72).
String generateDeviceTag() {
  final rng = Random.secure();
  final buf = StringBuffer();
  for (var i = 0; i < 3; i++) {
    buf.write(rng.nextInt(256).toRadixString(16).padLeft(2, '0'));
  }
  return buf.toString();
}

/// Storage abstraction for `db.key` so tests can inject fake key stores (D71).
abstract interface class DatabaseKeyStore {
  Future<String?> readKey();
  Future<void> writeKey(String hexKey);
  Future<void> deleteKey();
}

/// Production `DatabaseKeyStore` backed by `flutter_secure_storage` under `db.key` (D71).
class SecureStorageDatabaseKeyStore implements DatabaseKeyStore {
  const SecureStorageDatabaseKeyStore([
    this._storage = const FlutterSecureStorage(),
  ]);

  final FlutterSecureStorage _storage;

  @override
  Future<String?> readKey() => _storage.read(key: databaseEncryptionKeyName);

  @override
  Future<void> writeKey(String hexKey) =>
      _storage.write(key: databaseEncryptionKeyName, value: hexKey);

  @override
  Future<void> deleteKey() => _storage.delete(key: databaseEncryptionKeyName);

  /// Removes the D83 backup master key during Reset app.
  Future<void> deleteBackupMasterKey() =>
      _storage.delete(key: backupEncryptionMasterKeyName);
}

/// Resolves the SQLCipher key for [dbFile] (Step 2, D71):
/// - If `db.key` exists and is valid, returns it.
/// - If [dbFile] already exists (non-empty) and `db.key` is missing, throws
///   [DatabaseUnreadableException] without touching the file.
/// - Only when no database file exists does it create and persist a new random key.
Future<String> resolveOrCreateDatabaseKey(
  File dbFile, {
  DatabaseKeyStore? keyStore,
}) async {
  final store = keyStore ?? const SecureStorageDatabaseKeyStore();
  final existingKey = await store.readKey();
  if (existingKey != null && _hexKeyRegex.hasMatch(existingKey)) {
    return existingKey;
  }

  final fileExists = await dbFile.exists() && await dbFile.length() > 0;
  if (fileExists) {
    throw const DatabaseUnreadableException(
      'database_file_exists_without_valid_key',
    );
  }

  final freshKey = generateDatabaseKeyHex();
  await store.writeKey(freshKey);
  return freshKey;
}

/// Applies SQLCipher key, verifies cipher availability and readability, and
/// sets required Step 2 PRAGMAs on EVERY connection (UI, background isolate, tests; D71).
void setupEncryptedSqlite(
  sqlite3.Database rawDb, {
  required String keyHex,
}) {
  // 1. PRAGMA key MUST be the first statement on every connection (D71).
  if (keyHex.isNotEmpty) {
    if (!_hexKeyRegex.hasMatch(keyHex)) {
      throw const DatabaseUnreadableException('malformed_database_key');
    }
    rawDb.execute("PRAGMA key = \"x'$keyHex'\";");
  }

  // 2. Verify SQLCipher is loaded before writing anything (D71).
  final cipherRows = rawDb.select('PRAGMA cipher_version;');
  final cipherVersion = cipherRows.isNotEmpty
      ? (cipherRows.first.values.first?.toString().trim() ?? '')
      : '';
  if (cipherVersion.isEmpty) {
    throw const DatabaseCipherMissingException();
  }

  // 3. Verify database is decryptable by reading sqlite_master (D71).
  try {
    rawDb.select('SELECT count(*) FROM sqlite_master;');
  } on Object catch (e) {
    throw DatabaseUnreadableException(e.toString());
  }

  // 4. Standard Step 2 + D89 PRAGMAs (synchronous = FULL for Windows power-loss safety).
  rawDb
    ..execute('PRAGMA foreign_keys = ON;')
    ..execute('PRAGMA journal_mode = WAL;')
    ..execute('PRAGMA synchronous = FULL;')
    ..execute('PRAGMA busy_timeout = 5000;');
}

/// Top-level isolate-safe setup closure factory (captures only `String keyHex`).
void Function(sqlite3.Database) _makeEncryptedSetup(String keyHex) {
  return (sqlite3.Database rawDb) =>
      setupEncryptedSqlite(rawDb, keyHex: keyHex);
}

/// Backwards-compatible connection setup callback (applies D71 SQLCipher + Step 2 PRAGMAs).
void setupSqlitePragmas(
  sqlite3.Database rawDb, {
  String keyHex = defaultTestDatabaseKeyHex,
}) {
  setupEncryptedSqlite(rawDb, keyHex: keyHex);
}

/// Public shared connection opener used by the UI isolate and Android background
/// alarm isolate (Step 2, Step 4, D69, D71).
///
/// Always stores the live encrypted database inside `getApplicationSupportDirectory()`
/// on both Android and Windows (D69) — never in the user's Documents folder.
LazyDatabase openAppConnection({
  bool inBackgroundIsolate = false,
  String dbName = 'moneylending.sqlite',
  DatabaseKeyStore? keyStore,
}) {
  return LazyDatabase(() async {
    final dbFolder = await getApplicationSupportDirectory();
    final file = File(p.join(dbFolder.path, dbName));
    final keyHex = await resolveOrCreateDatabaseKey(
      file,
      keyStore: keyStore,
    );
    final setup = _makeEncryptedSetup(keyHex);
    if (inBackgroundIsolate) {
      return NativeDatabase(
        file,
        setup: setup,
      );
    }
    return NativeDatabase.createInBackground(
      file,
      setup: setup,
    );
  });
}

/// Opens an encrypted connection pointing to an explicit filesystem [file],
/// applying D71 SQLCipher + Step 2 PRAGMAs. Pass `keyHex: ''` only in tests
/// verifying that opening without a key fails.
NativeDatabase openFileConnection(
  File file, {
  String keyHex = defaultTestDatabaseKeyHex,
}) {
  return NativeDatabase(
    file,
    setup: _makeEncryptedSetup(keyHex),
  );
}

/// Creates an encrypted in-memory [NativeDatabase] connection for testing.
NativeDatabase openInMemoryConnection({
  String keyHex = defaultTestDatabaseKeyHex,
}) {
  return NativeDatabase.memory(
    setup: _makeEncryptedSetup(keyHex),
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
    Advances,
    Settings,
    ItemRates,
    RetiredIds,
    RecordAudit,
    PhotoBackupState,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase({this.onBeforeUpgradeCopy})
      : _databaseFile = null,
        _isInMemory = false,
        super(openAppConnection());
  AppDatabase.inMemory()
      : _databaseFile = null,
        _isInMemory = true,
        onBeforeUpgradeCopy = null,
        super(openInMemoryConnection());
  AppDatabase.forTesting(
    super.e, {
    File? databaseFile,
    this.onBeforeUpgradeCopy,
  })  : _databaseFile = databaseFile,
        _isInMemory = databaseFile == null;

  final File? _databaseFile;
  final bool _isInMemory;

  /// Optional pre-upgrade disk-space guard called with `(dbBytes, safetyDirPath)`
  /// before copying `db-before-v<from>-<stamp>.db` (D89(5)).
  final Future<void> Function(int requiredBytes, String safetyDirPath)?
      onBeforeUpgradeCopy;

  @override
  int get schemaVersion => 1;

  static const _uuid = Uuid();

  /// Generates a new UUID v4 string for internal table IDs (D44).
  static String newId() => _uuid.v4();

  static String _utcUpgradeStamp(DateTime utc) {
    String p2(int v) => v.toString().padLeft(2, '0');
    return '${utc.year.toString().padLeft(4, '0')}'
        '${p2(utc.month)}${p2(utc.day)}-'
        '${p2(utc.hour)}${p2(utc.minute)}${p2(utc.second)}';
  }

  /// Runs `PRAGMA quick_check` (D89 startup check). Returns `true` when result is single `'ok'`.
  Future<bool> runQuickCheck() async {
    final rows = await customSelect('PRAGMA quick_check;').get();
    if (rows.length != 1) return false;
    final val = rows.first.data.values.first?.toString().trim().toLowerCase();
    return val == 'ok';
  }

  /// Returns `SELECT sqlite_version()` for E-SPIKE-1 build verification (Rev 6.42).
  Future<String> getSqliteVersion() async {
    final rows = await customSelect('SELECT sqlite_version() AS v;').get();
    return rows.isEmpty ? '' : (rows.first.readNullable<String>('v') ?? '');
  }

  /// Runs full `PRAGMA integrity_check` (D89 idle monthly, pre-restore, and Settings Check data).
  Future<bool> runIntegrityCheck() async {
    final rows = await customSelect('PRAGMA integrity_check;').get();
    if (rows.length != 1) return false;
    final val = rows.first.data.values.first?.toString().trim().toLowerCase();
    return val == 'ok';
  }

  /// Runs `PRAGMA optimize` after startup check and when entering background (D89).
  Future<void> runOptimize() async {
    try {
      await customStatement('PRAGMA optimize;');
    } on Object {
      // Best-effort query-planner maintenance.
    }
  }

  /// Runs `ANALYZE` after every restore and import (D89).
  Future<void> runAnalyze() async {
    try {
      await customStatement('ANALYZE;');
    } on Object {
      // Best-effort statistics refresh.
    }
  }

  /// Runs `PRAGMA wal_checkpoint(TRUNCATE)` after backup and on background (D89).
  Future<void> runWalCheckpointTruncate() async {
    try {
      await customSelect('PRAGMA wal_checkpoint(TRUNCATE);').get();
    } on Object {
      // Best-effort WAL truncation.
    }
  }

  /// Marks `settings.dbSuspect` without raising `dataRevision` (device-local, D89).
  Future<void> setDbSuspect(bool suspect) async {
    await (update(settings)..where((s) => s.id.equals(1))).write(
      SettingsCompanion(dbSuspect: Value(suspect)),
    );
  }

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await m.createAll();
          await into(settings).insert(
            SettingsCompanion(
              id: const Value(1),
              name: const Value(''),
              phone: const Value(null),
              address: const Value(''),
              defaultInterestRate: const Value(0),
              defaultItemCategory: const Value(defaultBuiltInItemCategory),
              dataRevision: const Value(0),
              backedUpRevision: const Value(0),
              autoBackupEnabled: const Value(true),
              deviceTag: Value(generateDeviceTag()),
              appLockEnabled: const Value(false),
              lockTimeoutMinutes: const Value(5),
              notificationDetail: const Value(false),
              dbSuspect: const Value(false),
              backupEncryptionEnabled: const Value(false), // D106: Simple mode default
              backupModeChosen: const Value(false), // D106
              lockPromptDismissed: const Value(false),
              auditRetentionMonths: const Value(24), // D105
              lastAuditPurgeMonth: const Value(null), // D105
            ),
          );
        },
        onUpgrade: (m, from, to) async {
          File? dbFile;
          File? safetyCopyFile;
          if (from < to && !_isInMemory) {
            dbFile = _databaseFile;
            if (dbFile == null) {
              final supportDir = await getApplicationSupportDirectory();
              dbFile = File(p.join(supportDir.path, 'moneylending.sqlite'));
            }
            if (await dbFile.exists()) {
              await runWalCheckpointTruncate();
              final safetyDir = Directory(p.join(dbFile.parent.path, 'safety'));
              final dbBytes = await dbFile.length();
              await onBeforeUpgradeCopy?.call(dbBytes, safetyDir.path);
              await safetyDir.create(recursive: true);

              final stamp = _utcUpgradeStamp(Clock.nowUtc());
              var targetPath = p.join(
                safetyDir.path,
                'db-before-v$from-$stamp.db',
              );
              var suffix = 2;
              while (await File(targetPath).exists()) {
                targetPath = p.join(
                  safetyDir.path,
                  'db-before-v$from-$stamp-$suffix.db',
                );
                suffix++;
              }
              safetyCopyFile = await dbFile.copy(targetPath);

              final entries = <({File file, int modifiedMs})>[];
              await for (final entity in safetyDir.list()) {
                if (entity is! File) continue;
                final name = p.basename(entity.path);
                if (!name.startsWith('db-before-') || !name.endsWith('.db')) {
                  continue;
                }
                final stat = await entity.stat();
                entries.add((
                  file: entity,
                  modifiedMs: stat.modified.millisecondsSinceEpoch,
                ));
              }
              entries.sort((a, b) => b.modifiedMs.compareTo(a.modifiedMs));
              for (var i = 2; i < entries.length; i++) {
                await entries[i].file.delete();
              }
            }
          }

          try {
            await stepByStep()(m, from, to);
          } catch (e) {
            if (safetyCopyFile != null &&
                dbFile != null &&
                await safetyCopyFile.exists()) {
              try {
                for (final suffix in const ['-wal', '-shm']) {
                  final aux = File('${dbFile.path}$suffix');
                  if (await aux.exists()) {
                    await aux.delete();
                  }
                }
                await safetyCopyFile.copy(dbFile.path);
              } on Object {
                // Preserves original migration error when active handle locks the file.
              }
            }
            rethrow;
          }
        },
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
