import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_lending/core/domain/record_type.dart';
import 'package:money_lending/core/engine/ledger_engine.dart';
import 'package:money_lending/core/ui/app_text.dart';

/// Top-level function executed inside compute() isolate (D61).
/// Verifies pure Dart compatibility without any Flutter bindings or UI context.
String _isolateTextRunner(String ignored) {
  final buffer = StringBuffer();

  // Exercise static text in AppText
  buffer.writeln(AppText.appName);
  buffer.writeln(AppText.tabDashboard);
  buffer.writeln(AppText.tabLedger);
  buffer.writeln(AppText.tabBorrowers);
  buffer.writeln(AppText.tabLenders);
  buffer.writeln(AppText.tabReports);
  buffer.writeln(AppText.tabSettings);
  buffer.writeln(AppText.actionSave);
  buffer.writeln(AppText.actionCancel);
  buffer.writeln(AppText.actionDelete);
  buffer.writeln(AppText.actionDiscard);
  buffer.writeln(AppText.actionKeepEditing);
  buffer.writeln(AppText.actionSettle);
  buffer.writeln(AppText.actionAddPayment);
  buffer.writeln(AppText.actionNewRecord);
  buffer.writeln(AppText.errorPhotoTooLarge);
  buffer.writeln(AppText.errorPhotoSizeLimit);
  buffer.writeln(AppText.errorInvalidDate);
  buffer.writeln(AppText.errorFutureDate);

  // Exercise canonical messageTable
  for (final message in AppText.messageTable) {
    buffer.writeln(message);
  }

  // Exercise RecordLabels for both record types
  final borrower = RecordLabels.forType(RecordType.borrower);
  final borrowerLabels = [
    borrower.typeLabel,
    borrower.dateLabel,
    borrower.totalDueLabel,
    borrower.amountLabel,
    borrower.receivedLabel,
    borrower.interestLabel,
    borrower.refundBannerLabel,
    borrower.refundToggleLabel,
    borrower.settleRefundLabel,
    RecordLabels.formattedMoney(const Money(15432)),
  ];
  for (final l in borrowerLabels) {
    buffer.writeln(l);
  }

  final lender = RecordLabels.forType(RecordType.lender);
  final lenderLabels = [
    lender.typeLabel,
    lender.dateLabel,
    lender.totalDueLabel,
    lender.amountLabel,
    lender.receivedLabel,
    lender.interestLabel,
    lender.refundBannerLabel,
    lender.refundToggleLabel,
    lender.settleRefundLabel,
    RecordLabels.formattedMoney(const Money(24500000)),
  ];
  for (final l in lenderLabels) {
    buffer.writeln(l);
  }

  return buffer.toString();
}

void main() {
  test('Isolate proof (D61): AppText and RecordLabels run in pure isolate without Flutter binding crashes', () async {
    final result = await compute(_isolateTextRunner, 'init');

    expect(result, isNotEmpty);
    expect(result, contains(AppText.appName));
    expect(result, contains(AppText.errorPhotoTooLarge));
    expect(result, contains('lent'));
    expect(result, contains('borrowed'));
    expect(result, contains('₹154.32'));
    expect(result, contains('₹2,45,000.00'));
  });
}
