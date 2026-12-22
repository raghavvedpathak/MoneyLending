import 'date_only.dart';
import 'enums.dart';
import 'money.dart';

/// Dated additional advance on an existing ACTIVE Borrower or Lender record (D92).
class Advance {
  const Advance({
    required this.id,
    required this.recordId,
    required this.advanceId,
    required this.amount,
    required this.date,
    required this.createdAt,
    this.notes,
  });

  factory Advance.draft({
    required String recordId,
    required Money amount,
    required DateOnly date,
    String advanceId = 'DRAFT',
    String? notes,
    int createdAt = 0,
  }) {
    return Advance(
      id: '__draft_advance__',
      recordId: recordId,
      advanceId: advanceId,
      amount: amount,
      date: date,
      notes: notes,
      createdAt: createdAt,
    );
  }

  final String id;
  final String recordId;
  final String advanceId; // e.g. ADV092601
  final Money amount; // integer paise > 0
  final DateOnly date;
  final String? notes; // max 200 chars, blank stored as null
  final int createdAt; // UTC epoch
}

/// Input draft for `RecordRepository.addAdvance` (D92, D94).
class AdvanceDraft {
  const AdvanceDraft({
    required this.amount,
    required this.date,
    this.notes,
    this.overLendableBy = Money.zero,
  });

  final Money amount;
  final DateOnly date;
  final String? notes;
  final Money overLendableBy;
}

/// Validation outcomes for `checkAdvanceInsert` in exact normative order (D92, D98).
enum AdvanceCheck {
  ok,
  notPositive,
  tooManyDecimals,
  tooLarge,
  principalTooLarge,
  beforeStart,
  inFuture,
  afterEnd,
  refundDependency;

  bool get isOk => this == AdvanceCheck.ok;
}

/// Result returned by `checkAdvanceInsert` (D92, D98).
class AdvanceCheckResult {
  const AdvanceCheckResult(
    this.check, {
    this.onDate,
    this.room,
  });

  final AdvanceCheck check;
  final DateOnly? onDate; // refund date for refundDependency (D98)
  final Money? room; // remaining principal room for principalTooLarge (D92)
}

/// Live collateral headroom for Add Advance dialog (D94).
class LendableHeadroom {
  const LendableHeadroom({
    required this.lendableToday,
    required this.owedToday,
    required this.headroom,
  });

  final Money lendableToday;
  final Money owedToday;
  final Money headroom; // may be negative
}

/// One linked Lender record row displayed on a Borrower record's detail screen (D96).
class LinkedLenderRowData {
  const LinkedLenderRowData({
    required this.recordId,
    required this.transactionId,
    required this.lenderId,
    required this.lenderName,
    required this.lenderDisplayId,
    required this.status,
    required this.dueToday,
    required this.writtenOff,
    required this.pledgedItemCount,
    this.settledDate,
  });

  final String recordId;
  final String transactionId;
  final String lenderId;
  final String lenderName;
  final String lenderDisplayId;
  final RecordStatus status;
  final DateOnly? settledDate;
  final Money dueToday; // ACTIVE row totalDue today (zero when settled)
  final Money writtenOff; // SETTLED row totalDue (zero when active or paid in full)
  final int pledgedItemCount; // items with sourceItemId
}

/// Summary of all Lender records linked to one Borrower record (D96, §3.4).
class LinkedLenderState {
  const LinkedLenderState({
    required this.rows,
    required this.linkedCount,
    required this.openCount,
    required this.openDueToday,
  });

  static const LinkedLenderState empty = LinkedLenderState(
    rows: [],
    linkedCount: 0,
    openCount: 0,
    openDueToday: Money.zero,
  );

  final List<LinkedLenderRowData> rows;
  final int linkedCount;
  final int openCount;
  final Money openDueToday;
}

/// Minimal linked Borrower summary displayed on a Lender record (D96, §3.4).
class LinkedBorrowerInfo {
  const LinkedBorrowerInfo({
    required this.recordId,
    required this.transactionId,
    required this.status,
    this.settledDate,
  });

  final String recordId;
  final String transactionId;
  final RecordStatus status;
  final DateOnly? settledDate;
}
