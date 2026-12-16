import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/providers/repository_providers.dart';
import '../../../core/domain/data_check.dart';
import '../../../core/ui/ui_state.dart';

/// Runs read-only `DataCheckService.runCheck()` and exposes the latest result (D90).
class DataCheckNotifier extends Notifier<UiState<DataCheckResult>> {
  @override
  UiState<DataCheckResult> build() {
    Future<void>.microtask(runCheck);
    return const UiState.loading();
  }

  Future<void> runCheck() async {
    state = const UiState.loading();
    try {
      final service = ref.read(dataCheckServiceProvider);
      final result = await service.runCheck();
      if (!ref.mounted) return;
      state = UiState.success(result);
    } on Object catch (e) {
      if (!ref.mounted) return;
      state = UiState.error(e.toString());
    }
  }
}

final dataCheckNotifierProvider =
    NotifierProvider<DataCheckNotifier, UiState<DataCheckResult>>(
  DataCheckNotifier.new,
);
