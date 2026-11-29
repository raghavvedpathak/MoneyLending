import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../../../core/data/providers/repository_providers.dart';
import '../../../core/domain/exceptions.dart';
import '../../../core/domain/ledger_record.dart';
import '../../../core/domain/payment.dart';
import '../../../core/engine/ledger_engine.dart';
import '../../../core/format/format.dart';
import '../../../core/ui/app_text.dart';
import '../../../core/ui/app_ui.dart';

/// Shared R619-1 / D58 / R63-11 payment deletion flow used by both
/// [RecordDetailScreen] and [PaymentModal].
Future<bool> confirmAndDeletePayment({
  required BuildContext context,
  required WidgetRef ref,
  required LedgerRecord record,
  required Payment payment,
  required int loadedUpdatedAt,
}) async {
  // 1. Check refund dependency cleanly first via pure engine check
  final dryRun = checkPaymentDelete(
    record: record,
    paymentId: payment.id,
  );
  if (!dryRun.check.isOk) {
    final msg = AppText.formatPaymentRefundDependency(
      dryRun.onDate ?? payment.date,
    );
    await showAppDialog<void>(
      context: context,
      builder: (dialogCtx) => ShadDialog.alert(
        title: const Text('Cannot delete payment'),
        description: Text(msg),
        actions: [
          ShadButton(
            key: const Key('payment_delete_blocked_ok_btn'),
            onPressed: () => closeAppModal<void>(dialogCtx),
            child: const Text('OK'),
          ),
        ],
      ),
    );
    return false;
  }

  // 2. Ask user confirmation
  final confirmed = await showAppDialog<bool>(
    context: context,
    builder: (dialogCtx) => ShadDialog.alert(
      title: Text('Delete ${payment.paymentId}?'),
      description: Text(
        'Remove ${formatCurrency(payment.amount)} on ${formatDate(payment.date)}? Existing payment splits will be recalculated.',
      ),
      actions: [
        ShadButton.ghost(
          key: const Key('payment_delete_cancel_btn'),
          onPressed: () => closeAppModal<bool>(dialogCtx, false),
          child: const Text(AppText.actionCancel),
        ),
        ShadButton.destructive(
          key: const Key('payment_delete_confirm_btn'),
          onPressed: () => closeAppModal<bool>(dialogCtx, true),
          child: const Text(AppText.actionDelete),
        ),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) return false;

  // 3. Execute atomic delete guarded by loadedUpdatedAt
  final container = ProviderScope.containerOf(context, listen: false);
  try {
    await container.read(recordRepositoryProvider).deletePayment(
          payment.id,
          loadedUpdatedAt: loadedUpdatedAt,
        );
    container.invalidate(recordByIdProvider(record.id));
    return true;
  } on PaymentRefundDependencyException catch (e) {
    if (!context.mounted) return false;
    final date = e.onDate;
    final msg = date != null
        ? AppText.formatPaymentRefundDependency(date)
        : e.toString();
    await showAppDialog<void>(
      context: context,
      builder: (dialogCtx) => ShadDialog.alert(
        title: const Text('Cannot delete payment'),
        description: Text(msg),
        actions: [
          ShadButton(
            onPressed: () => closeAppModal<void>(dialogCtx),
            child: const Text('OK'),
          ),
        ],
      ),
    );
    return false;
  } on StaleRecordException {
    container.invalidate(recordByIdProvider(record.id));
    if (!context.mounted) return false;
    await showAppDialog<void>(
      context: context,
      builder: (dialogCtx) => ShadDialog.alert(
        title: const Text('Record changed'),
        description: const Text(AppText.errorRecordChangedConcurrently),
        actions: [
          ShadButton(
            onPressed: () => closeAppModal<void>(dialogCtx),
            child: const Text('OK'),
          ),
        ],
      ),
    );
    return false;
  } on RecordStatusException catch (e) {
    container.invalidate(recordByIdProvider(record.id));
    if (!context.mounted) return false;
    await showAppDialog<void>(
      context: context,
      builder: (dialogCtx) => ShadDialog.alert(
        title: const Text('Action not allowed'),
        description: Text(e.toString()),
        actions: [
          ShadButton(
            onPressed: () => closeAppModal<void>(dialogCtx),
            child: const Text('OK'),
          ),
        ],
      ),
    );
    return false;
  } catch (e) {
    if (!context.mounted) return false;
    await showAppDialog<void>(
      context: context,
      builder: (dialogCtx) => ShadDialog.alert(
        title: const Text('Error'),
        description: Text(e.toString()),
        actions: [
          ShadButton(
            onPressed: () => closeAppModal<void>(dialogCtx),
            child: const Text('OK'),
          ),
        ],
      ),
    );
    return false;
  }
}
