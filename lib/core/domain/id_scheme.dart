import 'retired_id.dart';

abstract final class IdScheme {
  static final RegExp borrowerRegex = RegExp(r'^CUST\d{2}-\d{2}-\d{2,}$');
  static final RegExp legacyBorrowerRegex = RegExp(r'^CUST-\d{4,}$');

  static final RegExp lenderRegex = RegExp(r'^LEND\d{2}-\d{2}-\d{2,}$');

  static final RegExp transactionRegex = RegExp(r'^TRAN(0[1-9]|1[0-2])\d{2}\d{2,}$');
  static final RegExp legacyTransactionRegex = RegExp(r'^TXN-\d{6,}$');

  static final RegExp paymentRegex = RegExp(r'^PAY(0[1-9]|1[0-2])\d{2}\d{2,}$');

  static ({String start2, String end2}) getFinancialYear(DateTime date) {
    final int startYear;
    final int endYear;

    if (date.month >= 4) {
      startYear = date.year;
      endYear = date.year + 1;
    } else {
      startYear = date.year - 1;
      endYear = date.year;
    }

    final start2 = (startYear % 100).toString().padLeft(2, '0');
    final end2 = (endYear % 100).toString().padLeft(2, '0');

    return (start2: start2, end2: end2);
  }

  static String borrowerPrefix(DateTime createdAt) {
    final fy = getFinancialYear(createdAt);
    return 'CUST${fy.start2}-${fy.end2}-';
  }

  static String lenderPrefix(DateTime createdAt) {
    final fy = getFinancialYear(createdAt);
    return 'LEND${fy.start2}-${fy.end2}-';
  }

  static String transactionPrefix(DateTime startDate) {
    final mm = startDate.month.toString().padLeft(2, '0');
    final yy = (startDate.year % 100).toString().padLeft(2, '0');
    return 'TRAN$mm$yy';
  }

  static String paymentPrefix(DateTime paymentDate) {
    final mm = paymentDate.month.toString().padLeft(2, '0');
    final yy = (paymentDate.year % 100).toString().padLeft(2, '0');
    return 'PAY$mm$yy';
  }

  static String formatSequence(int sequence) {
    if (sequence < 1) {
      throw ArgumentError.value(sequence, 'sequence', 'Sequence must be at least 1');
    }
    return sequence.toString().padLeft(2, '0');
  }

  static String generateBorrowerId(DateTime createdAt, int sequence) {
    return '${borrowerPrefix(createdAt)}${formatSequence(sequence)}';
  }

  static String generateLenderId(DateTime createdAt, int sequence) {
    return '${lenderPrefix(createdAt)}${formatSequence(sequence)}';
  }

  static String generateTransactionId(DateTime startDate, int sequence) {
    return '${transactionPrefix(startDate)}${formatSequence(sequence)}';
  }

  static String generatePaymentId(DateTime paymentDate, int sequence) {
    return '${paymentPrefix(paymentDate)}${formatSequence(sequence)}';
  }

  static int? parseSequence(String id, String prefix) {
    if (!id.startsWith(prefix)) return null;
    final seqPart = id.substring(prefix.length);
    return int.tryParse(seqPart);
  }

  static int computeNextSequence(String prefix, Iterable<String> existingIds) {
    int maxSeq = 0;
    for (final id in existingIds) {
      final seq = parseSequence(id, prefix);
      if (seq != null && seq > maxSeq) {
        maxSeq = seq;
      }
    }
    return maxSeq + 1;
  }

  static bool isValidId(String id, IdKind kind) {
    switch (kind) {
      case IdKind.borrower:
        return borrowerRegex.hasMatch(id) || legacyBorrowerRegex.hasMatch(id);
      case IdKind.lender:
        return lenderRegex.hasMatch(id);
      case IdKind.transaction:
        return transactionRegex.hasMatch(id) || legacyTransactionRegex.hasMatch(id);
      case IdKind.payment:
        return paymentRegex.hasMatch(id);
    }
  }

  static bool isLegacyId(String id, IdKind kind) {
    switch (kind) {
      case IdKind.borrower:
        return legacyBorrowerRegex.hasMatch(id);
      case IdKind.transaction:
        return legacyTransactionRegex.hasMatch(id);
      case IdKind.lender:
      case IdKind.payment:
        return false;
    }
  }

  static int compareByDateThenSequence({
    required DateTime dateA,
    required int seqA,
    required DateTime dateB,
    required int seqB,
  }) {
    final dateComp = dateA.compareTo(dateB);
    if (dateComp != 0) return dateComp;
    return seqA.compareTo(seqB);
  }
}
