import 'dart:isolate';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_lending/core/domain/record_type.dart';
import 'package:money_lending/core/engine/ledger_engine.dart';
import 'package:money_lending/core/ui/app_text.dart';
import 'package:money_lending/core/ui/ui_state.dart';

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
  group('§1.7 UiState<T> sealed class contracts', () {
    test('UiState.loading creates UiLoading instance', () {
      const state = UiState<int>.loading();
      expect(state, isA<UiLoading<int>>());
      expect(state.isLoading, isTrue);
      expect(state.isSuccess, isFalse);
      expect(state.isError, isFalse);
      expect(state.dataOrNull, isNull);

      final result = switch (state) {
        UiLoading() => 'loading',
        UiSuccess(:final data) => 'success $data',
        UiError(:final message) => 'error $message',
      };
      expect(result, 'loading');
    });

    test('UiState.success creates UiSuccess instance with data', () {
      const state = UiState<String>.success('test payload');
      expect(state, isA<UiSuccess<String>>());
      expect(state.isLoading, isFalse);
      expect(state.isSuccess, isTrue);
      expect(state.isError, isFalse);
      expect(state.dataOrNull, 'test payload');

      final result = switch (state) {
        UiLoading() => 'loading',
        UiSuccess(:final data) => 'success $data',
        UiError(:final message) => 'error $message',
      };
      expect(result, 'success test payload');
    });

    test('UiState.error creates UiError instance with message', () {
      const state = UiState<double>.error('network failed');
      expect(state, isA<UiError<double>>());
      expect(state.isLoading, isFalse);
      expect(state.isSuccess, isFalse);
      expect(state.isError, isTrue);
      expect(state.dataOrNull, isNull);

      final result = switch (state) {
        UiLoading() => 'loading',
        UiSuccess(:final data) => 'success $data',
        UiError(:final message) => 'error $message',
      };
      expect(result, 'error network failed');
    });

    test('UiState.when executes appropriate branch', () {
      const UiState<int> loadingState = UiState.loading();
      final loadingRes = loadingState.when(
        loading: () => 1,
        success: (d) => 2,
        error: (m) => 3,
      );
      expect(loadingRes, 1);

      const UiState<int> successState = UiState.success(42);
      final successRes = successState.when(
        loading: () => 1,
        success: (d) => d * 2,
        error: (m) => 3,
      );
      expect(successRes, 84);

      const UiState<int> errorState = UiState.error('err');
      final errorRes = errorState.when(
        loading: () => 1,
        success: (d) => 2,
        error: (m) => m.length,
      );
      expect(errorRes, 3);
    });

    test('UiState equality and hashCode contracts', () {
      expect(const UiState<int>.loading(), equals(const UiState<int>.loading()));
      expect(const UiState<int>.loading().hashCode, equals(const UiState<int>.loading().hashCode));

      expect(const UiState<int>.success(10), equals(const UiState<int>.success(10)));
      expect(const UiState<int>.success(10), isNot(equals(const UiState<int>.success(20))));

      expect(const UiState<int>.error('err'), equals(const UiState<int>.error('err')));
      expect(const UiState<int>.error('err'), isNot(equals(const UiState<int>.error('err2'))));
    });
  });

  group('D61 Isolate Text Contracts', () {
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
  });
}
