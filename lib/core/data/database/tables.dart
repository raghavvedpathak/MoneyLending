import 'package:drift/drift.dart';

import '../../domain/enums.dart';
import '../../domain/record_type.dart';
import '../../domain/retired_id.dart';
import 'converters.dart';

// ============================================================================
// 1. BORROWERS TABLE
// ============================================================================

/// Step 2 Borrowers table (D30, D63).
/// `phone` is nullable (blank stored as NULL); `photoFile` holds relative path only.
class Borrowers extends Table {
  TextColumn get id => text()(); // UUID v4 PK
  TextColumn get displayId => text().unique()(); // e.g. CUST26-27-01
  TextColumn get name => text()();
  TextColumn get phone => text().nullable()(); // D63
  TextColumn get address => text().withDefault(const Constant(''))();
  TextColumn get photoFile => text().nullable()(); // relative path only (D30)
  IntColumn get createdAt => integer()(); // UTC epoch
  IntColumn get updatedAt => integer()(); // UTC epoch

  @override
  Set<Column> get primaryKey => {id};
}

// ============================================================================
// 2. LENDERS TABLE
// ============================================================================

/// Step 2 Lenders table (D63, D67).
/// No `notes` column (removed in D67); `phone` is nullable (D63).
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

/// Step 2 Records table (`customerName` removed D4).
/// `borrowerId` and `lenderId` use `onDelete: restrict` (DB backstop).
/// `linkedRecordId` uses `onDelete: setNull`.
@TableIndex(name: 'records_status_type_idx', columns: {#status, #type})
@TableIndex(name: 'records_borrower_id_idx', columns: {#borrowerId})
@TableIndex(name: 'records_lender_id_idx', columns: {#lenderId})
@TableIndex(name: 'records_linked_record_id_idx', columns: {#linkedRecordId})
class Records extends Table {
  TextColumn get id => text()(); // UUID v4 PK
  TextColumn get transactionId => text().unique()(); // e.g. TRAN092601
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

/// Step 2 Ledger items table.
/// `sourceItemId` references `LedgerItems(id)` with `onDelete: setNull`.
@TableIndex(name: 'ledger_items_record_id_idx', columns: {#recordId})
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

  @override
  Set<Column> get primaryKey => {id};
}

// ============================================================================
// 5. ITEM_IMAGES TABLE
// ============================================================================

/// Step 2 Item images table (D30).
/// `file` is relative to `images/`, never absolute. Thumbnail path is derived.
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

/// Step 2 Payments table (D67 keeps `notes`).
@TableIndex(name: 'payments_record_id_idx', columns: {#recordId})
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
/// Device-local columns are never exported or imported (D48, D64, D66).
class Settings extends Table {
  IntColumn get id => integer().withDefault(const Constant(1))();

  // Exported business info (D63: phone nullable)
  TextColumn get name => text().withDefault(const Constant(''))();
  TextColumn get phone => text().nullable()();
  TextColumn get address => text().withDefault(const Constant(''))();
  IntColumn get defaultInterestRate =>
      integer().withDefault(const Constant(0))(); // bp (0 = no pre-fill)

  // Device-local columns (never exported or imported)
  IntColumn get lastBackupAt => integer().nullable()();
  IntColumn get dataRevision => integer().withDefault(const Constant(0))();
  IntColumn get backedUpRevision => integer().withDefault(const Constant(0))();
  TextColumn get lastBackupError => text().nullable()();
  BoolColumn get autoBackupEnabled =>
      boolean().withDefault(const Constant(true))();
  TextColumn get restoreToken => text().nullable()();
  TextColumn get lastDataBackupFile => text().nullable()(); // D66
  TextColumn get backupFolder => text().nullable()(); // D38, D64
  BoolColumn get appLockEnabled =>
      boolean().withDefault(const Constant(false))();
  IntColumn get lockTimeoutMinutes =>
      integer().withDefault(const Constant(5))();
  // Step 10 default is "Counts only" (false = counts only)
  BoolColumn get notificationDetail =>
      boolean().withDefault(const Constant(false))();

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

/// Step 2 Record audit table (append-only, no foreign keys).
@TableIndex(name: 'record_audit_entity_idx', columns: {#entityKind, #entityId})
@TableIndex(name: 'record_audit_changed_at_idx', columns: {#changedAt})
class RecordAudit extends Table {
  TextColumn get id => text()(); // UUID v4 PK
  TextColumn get entityKind => textEnum<AuditEntityKind>()();
  TextColumn get entityId => text()();
  TextColumn get recordDisplayId => text()();
  TextColumn get action => textEnum<AuditAction>()();
  IntColumn get changedAt => integer()(); // UTC epoch
  TextColumn get oldValue => text().nullable()(); // JSON text
  TextColumn get newValue => text().nullable()(); // JSON text

  @override
  Set<Column> get primaryKey => {id};
}
