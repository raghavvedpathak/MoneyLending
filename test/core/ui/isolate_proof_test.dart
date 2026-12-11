import 'dart:isolate';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_lending/core/domain/record_type.dart';
import 'package:money_lending/core/engine/ledger_engine.dart';
import 'package:money_lending/core/ui/app_text.dart';

/// Top-level function executed inside compute() and headless Isolate.run() (D61).
String _isolateTextRunner(String ignored) {
  final buffer = StringBuffer();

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

  for (final message in AppText.messageTable) {
    buffer.writeln(message);
  }

  for (final type in [RecordType.borrower, RecordType.lender]) {
    final labels = RecordLabels.forType(type);
    buffer
      ..writeln(labels.typeLabel)
      ..writeln(labels.dateLabel)
      ..writeln(labels.totalDueLabel)
      ..writeln(labels.amountLabel)
      ..writeln(labels.receivedLabel)
      ..writeln(labels.interestLabel)
      ..writeln(labels.refundBannerLabel)
      ..writeln(labels.refundToggleLabel)
      ..writeln(labels.settleRefundLabel);
  }

  buffer
    ..writeln(RecordLabels.formattedMoney(const Money(15432)))
    ..writeln(RecordLabels.formattedMoney(const Money(24500000)));

  return buffer.toString();
}

void main() {
  void assertValidOutput(String result) {
    expect(result, isNotEmpty);
    expect(result, contains(AppText.appName));
    expect(result, contains(AppText.errorPhotoTooLarge));
    expect(result, contains('lent'));
    expect(result, contains('borrowed'));
    expect(result, contains('₹154.32'));
    expect(result, contains('₹2,45,000.00'));
  }

  test('Isolate proof (D61): AppText and RecordLabels run inside compute()', () async {
    final result = await compute(_isolateTextRunner, 'compute');
    assertValidOutput(result);
  });

  test('Isolate proof (D61): AppText and RecordLabels run inside headless Isolate.run()', () async {
    final result = await Isolate.run(() => _isolateTextRunner('headless'));
    assertValidOutput(result);
  });
}