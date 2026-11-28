import 'package:flutter_test/flutter_test.dart';
import 'package:money_lending/core/ui/ui_state.dart';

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
}
