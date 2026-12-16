import 'package:drift/drift.dart';

import '../../domain/caps.dart';
import '../../domain/enums.dart';
import '../../domain/record_type.dart';
import '../../domain/retired_id.dart';
import 'converters.dart';

// ============================================================================
// 1. BORROWERS TABLE
// ============================================================================

/// Step 2 Borrowers table (D30, D63, D87, D88).
/// `phone` is nullable (blank stored as NULL); `photoFile` holds sharded relative path only.
@TableIndex.sql(
  'CREATE INDEX borrowers_name_nocase_idx ON borrowers (name COLLATE NOCASE)',
)
class Borrowers extends Table {
  TextColumn get id => text()(); // UUID v4 PK
  TextColumn get displayId => text().unique()(); // e.g. CUST26-27-01
  TextColumn get name => text()();
  TextColumn get phone => text().nullable()(); // D63
  TextColumn get address => text().withDefault(const Constant(''))();
  TextColumn get photoFile => text().nullable()(); // sharded relative path (D30, D87)
  IntColumn get createdAt => integer()(); // UTC epoch
  IntColumn get updatedAt => integer()(); // UTC epoch

  @override
  Set<Column> get primaryKey => {id};
}

// ============================================================================
// 2. LENDERS TABLE
// ============================================================================

/// Step 2 Lenders table (D63, D67, D88).
/// No `notes` column (removed in D67); `phone` is nullable (D63).
@TableIndex.sql(
  'CREATE INDEX lenders_name_nocase_idx ON lenders (name COLLATE NOCASE)',
)
class Lenders extends Table {
  TextColumn get id => text()(); // UUID v4 PK
  TextColumn get displayId => text().unique()(); // e.g. LEND26-27-01
  TextColumn get lenderType => textEnum<LenderType>()();
  TextColumn get name => text()();
  TextColumn get phone => text().nullable()(); // D63
  TextColumn get institutionDetails => text().nullable()();
  IntColumn get createdAt => integer()(); // UTC epoch
  IntColumn get updatedAt => integer()(); // UTC epoch

  @override
  Set<Column> get primaryKey => {id};
}

// ============================================================================
// 3. RECORDS TABLE
// ============================================================================

/// Step 2 Records table (`customerName` removed D4; `txnSeq` + composite indexes D88).
/// `borrowerId` and `lenderId` use `onDelete: restrict` (DB backstop).
/// `linkedRecordId` uses `onDelete: setNull`.
@TableIndex.sql(
  'CREATE INDEX records_start_date_txn_seq_idx ON records (start_date DESC, txn_seq DESC)',
)
@TableIndex.sql(
  'CREATE INDEX records_status_start_date_txn_seq_idx ON records (status, start_date DESC, txn_seq DESC)',
)
@TableIndex(name: 'records_borrower_id_start_date_idx', columns: {#borrowerId, #startDate})
@TableIndex(name: 'records_lender_id_start_date_idx', columns: {#lenderId, #startDate})
@TableIndex(name: 'records_linked_record_id_idx', columns: {#linkedRecordId})
class Records extends Table {
  TextColumn get id => text()(); // UUID v4 PK
  TextColumn get transactionId => text().unique()(); // e.g. TRAN092601
  IntColumn get txnSeq => integer().withDefault(const Constant(0))(); // D88: numeric sequence
  TextColumn get type => textEnum<RecordType>()();
  TextColumn get borrowerId => text()
      .nullable()
      .references(Borrowers, #id, onDelete: KeyAction.restrict)();
  TextColumn get lenderId =>
      text().nullable().references(Lenders, #id, onDelete: KeyAction.restrict)();
  TextColumn get startDate => text().map(const DriftDateOnlyConverter())();
  IntColumn get principalAmount => integer().map(const MoneyConverter())();
  IntColumn get interestRate => integer()(); // hundredths of a percent (bp)
  TextColumn get endDate =>
      text().map(const DriftDateOnlyConverter()).nullable()();
  TextColumn get status => textEnum<RecordStatus>()();
  TextColumn get settledDate =>
      text().map(const DriftDateOnlyConverter()).nullable()();
  IntColumn get calculatedInterest =>
      integer().map(const MoneyConverter()).nullable()();
  TextColumn get linkedRecordId =>
      text().nullable().references(Records, #id, onDelete: KeyAction.setNull)();
  IntColumn get createdAt => integer()(); // UTC epoch
  IntColumn get updatedAt => integer()(); // UTC epoch

  @override
  Set<Column> get primaryKey => {id};

  @override
  List<String> get customConstraints => [
        "CHECK ((type = 'borrower' AND borrower_id IS NOT NULL AND lender_id IS NULL) OR "
            "(type = 'lender' AND lender_id IS NOT NULL AND borrower_id IS NULL))",
      ];
}

// ============================================================================
// 4. LEDGER_ITEMS TABLE
// ============================================================================

/// Step 2 Ledger items table (D75 `sortOrder`, D88 composite index).
/// `sourceItemId` references `LedgerItems(id)` with `onDelete: setNull`.
@TableIndex(name: 'ledger_items_record_id_sort_order_idx', columns: {#recordId, #sortOrder})
@TableIndex(name: 'ledger_items_source_item_id_idx', columns: {#sourceItemId})
class LedgerItems extends Table {
  TextColumn get id => text()(); // UUID v4 PK
  TextColumn get recordId =>
      text().references(Records, #id, onDelete: KeyAction.cascade)();
  TextColumn get name => text()();
  TextColumn get itemCategory => text()();
  TextColumn get description => text().nullable()();
  IntColumn get weight => integer()(); // integer milligrams
  IntColumn get purity => integer()(); // hundredths of a percent (bp)
  IntColumn get rate =>
      integer().map(const MoneyConverter())(); // paise per gram
  IntColumn get itemValue => integer().map(const MoneyConverter())(); // paise
  IntColumn get lendPercentage => integer()(); // hundredths of a percent (bp)
  IntColumn get lendableAmount =>
      integer().map(const MoneyConverter())(); // paise
  TextColumn get sourceItemId => text()
      .nullable()
      .references(LedgerItems, #id, onDelete: KeyAction.setNull)();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))(); // D75

  @override
  Set<Column> get primaryKey => {id};
}

// ============================================================================
// 5. ITEM_IMAGES TABLE
// ============================================================================

/// Step 2 Item images table (D30, D87).
/// `file` is relative to `images/` (including `yyyy-MM/` shard), never absolute.
@TableIndex(name: 'item_images_item_id_idx', columns: {#itemId})
class ItemImages extends Table {
  TextColumn get id => text()(); // UUID v4 PK
  TextColumn get itemId =>
      text().references(LedgerItems, #id, onDelete: KeyAction.cascade)();
  TextColumn get file => text()();
  IntColumn get createdAt => integer()(); // UTC epoch
  IntColumn get sortOrder => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

// ============================================================================
// 6. PAYMENTS TABLE
// ============================================================================

/// Step 2 Payments table (D67 keeps `notes`; D88 composite & covering Monthly indexes).
@TableIndex(name: 'payments_record_id_date_idx', columns: {#recordId, #date})
@TableIndex(
  name: 'payments_date_record_id_interest_paid_idx',
  columns: {#date, #recordId, #interestPaid},
)
class Payments extends Table {
  TextColumn get id => text()(); // UUID v4 PK
  TextColumn get recordId =>
      text().references(Records, #id, onDelete: KeyAction.cascade)();
  IntColumn get amount => integer().map(const MoneyConverter())();
  TextColumn get date => text().map(const DriftDateOnlyConverter())();
  TextColumn get notes => text().nullable()();
  IntColumn get interestPaid => integer().map(const MoneyConverter())();
  IntColumn get principalPaid => integer().map(const MoneyConverter())();
  TextColumn get paymentId => text().unique()(); // e.g. PAY092601

  @override
  Set<Column> get primaryKey => {id};
}

// ============================================================================
// 7. SETTINGS TABLE
// ============================================================================

/// Step 2 Settings table (single row, id = 1).
/// Device-local columns are never exported or imported (D48, D64, D66, D72, D81, D83, D89–D91).
class Settings extends Table {
  IntColumn get id => integer().withDefault(const Constant(1))();

  // Exported business info (D63: phone nullable; D81: defaultItemCategory)
  TextColumn get name => text().withDefault(const Constant(''))();
  TextColumn get phone => text().nullable()();
  TextColumn get address => text().withDefault(const Constant(''))();
  IntColumn get defaultInterestRate =>
      integer().withDefault(const Constant(0))(); // bp (0 = no pre-fill)
  TextColumn get defaultItemCategory => text()
      .withDefault(const Constant(defaultBuiltInItemCategory))(); // D81

  // Device-local columns (never exported or imported)
  IntColumn get lastBackupAt => integer().nullable()();
  IntColumn get dataRevision => integer().withDefault(const Constant(0))();
  IntColumn get backedUpRevision => integer().withDefault(const Constant(0))();
  TextColumn get lastBackupError => text().nullable()();
  BoolColumn get autoBackupEnabled =>
      boolean().withDefault(const Constant(true))();
  TextColumn get restoreToken => text().nullable()();
  TextColumn get lastDataBackupFile => text().nullable()(); // D66
  TextColumn get deviceTag =>
      text().withDefault(const Constant(''))(); // D72: 6 random lowercase hex chars
  TextColumn get backupFolder => text().nullable()(); // D38, D64
  BoolColumn get appLockEnabled =>
      boolean().withDefault(const Constant(false))();
  IntColumn get lockTimeoutMinutes =>
      integer().withDefault(const Constant(5))();
  // Step 10 default is "Counts only" (false = counts only)
  BoolColumn get notificationDetail =>
      boolean().withDefault(const Constant(false))();
  BoolColumn get dbSuspect =>
      boolean().withDefault(const Constant(false))(); // D89
  IntColumn get lastDataCheckAt => integer().nullable()(); // D90
  IntColumn get lastDataCheckIssues => integer().nullable()(); // D90
  BoolColumn get backupEncryptionEnabled =>
      boolean().withDefault(const Constant(true))(); // D83
  BoolColumn get lockPromptDismissed =>
      boolean().withDefault(const Constant(false))(); // D91

  @override
  Set<Column> get primaryKey => {id};
}

// ============================================================================
// 8. ITEM_RATES TABLE
// ============================================================================

/// Step 2 Item rates table.
/// Unique on (itemCategory COLLATE NOCASE, effectiveDate).
class ItemRates extends Table {
  TextColumn get id => text()(); // UUID v4 PK
  TextColumn get itemCategory =>
      text().customConstraint('NOT NULL COLLATE NOCASE')();
  IntColumn get ratePerUnit =>
      integer().map(const MoneyConverter())(); // paise per gram
  TextColumn get effectiveDate => text().map(const DriftDateOnlyConverter())();
  IntColumn get updatedAt => integer()(); // UTC epoch

  @override
  Set<Column> get primaryKey => {id};

  @override
  List<String> get customConstraints => [
        'UNIQUE(item_category COLLATE NOCASE, effective_date)',
      ];
}

// ============================================================================
// 9. RETIRED_IDS TABLE
// ============================================================================

/// Step 2 Retired IDs table. Composite PK: (kind, displayId).
class RetiredIds extends Table {
  TextColumn get kind => textEnum<IdKind>()();
  TextColumn get displayId => text()();
  IntColumn get retiredAt => integer()(); // UTC epoch

  @override
  Set<Column> get primaryKey => {kind, displayId};
}

// ============================================================================
// 10. RECORD_AUDIT TABLE
// ============================================================================

/// Step 2 Record audit table (append-only, hash-chained per D91, keyset-indexed per D86/D88).
@TableIndex(name: 'record_audit_entity_idx', columns: {#entityKind, #entityId})
@TableIndex.sql(
  'CREATE INDEX record_audit_changed_at_id_desc_idx ON record_audit (changed_at DESC, id DESC)',
)
class RecordAudit extends Table {
  TextColumn get id => text()(); // UUID v4 PK
  TextColumn get entityKind => textEnum<AuditEntityKind>()();
  TextColumn get entityId => text()();
  TextColumn get recordDisplayId => text()();
  TextColumn get action => textEnum<AuditAction>()();
  IntColumn get changedAt => integer()(); // UTC epoch
  TextColumn get oldValue => text().nullable()(); // JSON text
  TextColumn get newValue => text().nullable()(); // JSON text
  TextColumn get prevHash => text().nullable()(); // D91: previous entry hash (null for first)
  TextColumn get hash => text().withDefault(const Constant(''))(); // D91: SHA-256 chain hash

  @override
  Set<Column> get primaryKey => {id};
}

// ============================================================================
// 11. PHOTO_BACKUP_STATE TABLE (Device-local, D87)
// ============================================================================

/// Device-local backup ledger tracking which photos are already copied to the backup folder (D87).
/// Never exported or imported; cleared on missing Photos/shard or Reset app.
class PhotoBackupState extends Table {
  TextColumn get file => text()(); // relative path e.g. borrowers/2026-12/<name>.jpg
  IntColumn get copiedAt => integer()(); // UTC epoch

  @override
  Set<Column> get primaryKey => {file};
}
