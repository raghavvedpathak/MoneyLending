import 'package:flutter/foundation.dart';

/// §1.7 `UiState<T>` (v1-37 §2.5): Sealed class representing async UI state.
///
/// Exhaustive matching with `switch (state)` ensures all states (Loading, Success, UiError)
/// are handled at compile time.
@immutable
sealed class UiState<T> {
  const UiState();

  const factory UiState.loading() = UiLoading<T>;
  const factory UiState.success(T data) = UiSuccess<T>;
  const factory UiState.error(String message) = UiError<T>;

  bool get isLoading => this is UiLoading<T>;
  bool get isSuccess => this is UiSuccess<T>;
  bool get isError => this is UiError<T>;

  T? get dataOrNull => switch (this) {
        UiSuccess(:final data) => data,
        _ => null,
      };

  R when<R>({
    required R Function() loading,
    required R Function(T data) success,
    required R Function(String message) error,
  }) {
    return switch (this) {
      UiLoading<T>() => loading(),
      UiSuccess<T>(:final data) => success(data),
      UiError<T>(:final message) => error(message),
    };
  }
}

final class UiLoading<T> extends UiState<T> {
  const UiLoading();

  @override
  bool operator ==(Object other) => identical(this, other) || other is UiLoading<T>;

  @override
  int get hashCode => runtimeType.hashCode;
}

final class UiSuccess<T> extends UiState<T> {
  final T data;
  const UiSuccess(this.data);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is UiSuccess<T> && runtimeType == other.runtimeType && data == other.data;

  @override
  int get hashCode => Object.hash(runtimeType, data);
}

final class UiError<T> extends UiState<T> {
  final String message;
  const UiError(this.message);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is UiError<T> && runtimeType == other.runtimeType && message == other.message;

  @override
  int get hashCode => Object.hash(runtimeType, message);
}

