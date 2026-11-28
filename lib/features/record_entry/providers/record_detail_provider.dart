import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/providers/repository_providers.dart';
import '../../../core/domain/delete_confirmation.dart';
import '../../../core/domain/exceptions.dart';
import '../../../core/domain/ledger_record.dart';

/// Outcome of requesting record deletion (§Step 7, R66-1, R621-2).
sealed class RecordDeleteAttemptResult {
  const RecordDeleteAttemptResult();
}

class RecordDeleteSuccess extends RecordDeleteAttemptResult {
  const RecordDeleteSuccess();
}

class RecordDeleteNeedsConfirmation extends RecordDeleteAttemptResult {
  final DeleteConfirmationState confirmation;
  const RecordDeleteNeedsConfirmation(this.confirmation);
}

class RecordDeleteFailure extends RecordDeleteAttemptResult {
  final String message;
  final bool staleOrStatusMismatch;
  const RecordDeleteFailure(this.message, {this.staleOrStatusMismatch = false});
}

/// Coordinates mutating actions for one [RecordDetailScreen] (delete confirmation,
/// force delete, payment delete, reopen) with R63-11 concurrency & status reloads.
class RecordDetailActionState {
  final bool isBusy;
  final DeleteConfirmationState? deleteConfirmation;
  final String? errorMessage;

  const RecordDetailActionState({
    this.isBusy = false,
    this.deleteConfirmation,
    this.errorMessage,
  });

  RecordDetailActionState copyWith({
    bool? isBusy,
    DeleteConfirmationState? deleteConfirmation,
    bool clearDeleteConfirmation = false,
    String? errorMessage,
    bool clearError = false,
  }) {
    return RecordDetailActionState(
      isBusy: isBusy ?? this.isBusy,
      deleteConfirmation: clearDeleteConfirmation
          ? null
          : (deleteConfirmation ?? this.deleteConfirmation),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class RecordDetailNotifier extends Notifier<RecordDetailActionState> {
  final String recordId;
  RecordDetailNotifier(this.recordId);

  @override
  RecordDetailActionState build() => const RecordDetailActionState();

  void clearDeleteConfirmation() {
    state = state.copyWith(clearDeleteConfirmation: true);
  }

  Future<RecordDeleteAttemptResult> requestDelete(LedgerRecord record) async {
    final container = ref.container;
    state = state.copyWith(isBusy: true, clearError: true);
    try {
      await ref.read(recordRepositoryProvider).deleteRecord(
            record.id,
            loadedUpdatedAt: record.updatedAt,
          );
      if (!ref.mounted) return const RecordDeleteSuccess();
      state = state.copyWith(isBusy: false, clearDeleteConfirmation: true);
      return const RecordDeleteSuccess();
    } on ItemPledgedException catch (e) {
      final msg = e.toString();
      if (ref.mounted) {
        state = state.copyWith(isBusy: false, errorMessage: msg);
      }
      return RecordDeleteFailure(msg);
    } on RecordLinkedLenderRecordException catch (e) {
      final confirmation = DeleteConfirmationState(
        recordId: record.id,
        linkedCount: e.linkedCount,
        paymentCount: e.paymentCount,
        displayId: record.transactionId,
      );
      if (ref.mounted) {
        state = state.copyWith(
          isBusy: false,
          deleteConfirmation: confirmation,
        );
      }
      return RecordDeleteNeedsConfirmation(confirmation);
    } on StaleRecordException catch (e) {
      container.invalidate(recordByIdProvider(record.id));
      final msg = e.toString();
      if (ref.mounted) {
        state = state.copyWith(isBusy: false, errorMessage: msg);
      }
      return RecordDeleteFailure(msg, staleOrStatusMismatch: true);
    } catch (e) {
      final msg = e.toString();
      if (ref.mounted) {
        state = state.copyWith(isBusy: false, errorMessage: msg);
      }
      return RecordDeleteFailure(msg);
    }
  }

  Future<RecordDeleteAttemptResult> confirmForceDelete(
    LedgerRecord record,
  ) async {
    final container = ref.container;
    state = state.copyWith(isBusy: true, clearError: true);
    try {
      await ref.read(recordRepositoryProvider).forceDeleteRecord(
            record.id,
            loadedUpdatedAt: record.updatedAt,
          );
      if (!ref.mounted) return const RecordDeleteSuccess();
      state = state.copyWith(isBusy: false, clearDeleteConfirmation: true);
      return const RecordDeleteSuccess();
    } on ItemPledgedException catch (e) {
      final msg = e.toString();
      if (ref.mounted) {
        state = state.copyWith(
          isBusy: false,
          clearDeleteConfirmation: true,
          errorMessage: msg,
        );
      }
      return RecordDeleteFailure(msg);
    } on StaleRecordException catch (e) {
      container.invalidate(recordByIdProvider(record.id));
      final msg = e.toString();
      if (ref.mounted) {
        state = state.copyWith(
          isBusy: false,
          clearDeleteConfirmation: true,
          errorMessage: msg,
        );
      }
      return RecordDeleteFailure(msg, staleOrStatusMismatch: true);
    } catch (e) {
      final msg = e.toString();
      if (ref.mounted) {
        state = state.copyWith(
          isBusy: false,
          clearDeleteConfirmation: true,
          errorMessage: msg,
        );
      }
      return RecordDeleteFailure(msg);
    }
  }

  Future<String?> reopen(LedgerRecord record) async {
    final container = ref.container;
    state = state.copyWith(isBusy: true, clearError: true);
    try {
      await ref.read(recordRepositoryProvider).reopenRecord(
            record.id,
            loadedUpdatedAt: record.updatedAt,
          );
      container.invalidate(recordByIdProvider(record.id));
      if (ref.mounted) {
        state = state.copyWith(isBusy: false);
      }
      return null;
    } on StaleRecordException catch (e) {
      container.invalidate(recordByIdProvider(record.id));
      if (ref.mounted) state = state.copyWith(isBusy: false);
      return e.toString();
    } on RecordStatusException catch (e) {
      container.invalidate(recordByIdProvider(record.id));
      if (ref.mounted) state = state.copyWith(isBusy: false);
      return e.toString();
    } on ItemPledgedException catch (e) {
      if (ref.mounted) state = state.copyWith(isBusy: false);
      return e.toString();
    } catch (e) {
      if (ref.mounted) state = state.copyWith(isBusy: false);
      return e.toString();
    }
  }

  Future<String?> deletePayment(
    LedgerRecord record,
    String paymentId,
  ) async {
    final container = ref.container;
    state = state.copyWith(isBusy: true, clearError: true);
    try {
      await ref.read(recordRepositoryProvider).deletePayment(
            paymentId,
            loadedUpdatedAt: record.updatedAt,
          );
      container.invalidate(recordByIdProvider(record.id));
      if (ref.mounted) state = state.copyWith(isBusy: false);
      return null;
    } on StaleRecordException catch (e) {
      container.invalidate(recordByIdProvider(record.id));
      if (ref.mounted) state = state.copyWith(isBusy: false);
      return e.toString();
    } on RecordStatusException catch (e) {
      container.invalidate(recordByIdProvider(record.id));
      if (ref.mounted) state = state.copyWith(isBusy: false);
      return e.toString();
    } catch (e) {
      if (ref.mounted) state = state.copyWith(isBusy: false);
      return e.toString();
    }
  }
}

final recordDetailNotifierProvider = NotifierProvider.autoDispose
    .family<RecordDetailNotifier, RecordDetailActionState, String>(
  RecordDetailNotifier.new,
);
