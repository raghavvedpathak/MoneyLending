import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/domain/exceptions.dart';
import '../../../core/domain/ledger_record.dart';
import '../../../core/domain/payment.dart';
import '../../../core/ui/app_text.dart';
import '../../../core/ui/app_ui.dart';
import '../providers/record_detail_provider.dart';

/// Shared D58 payment deletion confirmation & execution helper.
Future<bool> confirmAndDeletePayment({
  required BuildContext context,
  required WidgetRef ref,
  required LedgerRecord record,
  required Payment payment,
  required int loadedUpdatedAt,
}) async {
  final actions = ref.read(recordActionControllerProvider);

  // 1. Pure engine dry-run check via controller (D58)
  final dryRun = actions.checkPaymentDeleteDryRun(
    record: record,
    paymentId: payment.id,
  );
  if (!dryRun.check.isOk) {
    final msg = AppText.formatPaymentRefundDependency(
      dryRun.onDate ?? payment.date,
    );
    await showAppDialog<void>(
      context: context,
      builder: (dialogCtx) => AppDialog.alert(
        title: const Text(AppText.cannotDeletePaymentTitle),
        description: Text(msg),
        actions: [
          AppButton(
            key: const Key('payment_delete_blocked_ok_btn'),
            onPressed: () => closeAppModal<void>(dialogCtx),
            child: const Text(AppText.actionOk),
          ),
        ],
      ),
    );
    return false;
  }

  // 2. Ask user confirmation
  final confirmed = await showAppDialog<bool>(
    context: context,
    builder: (dialogCtx) => AppDialog.alert(
      title: Text(AppText.formatDeletePaymentConfirmTitle(payment.paymentId)),
      description: Text(
        AppText.formatDeletePaymentConfirmMessage(
          payment.amount,
          payment.date,
        ),
      ),
      actions: [
        AppButton.ghost(
          key: const Key('payment_delete_cancel_btn'),
          onPressed: () => closeAppModal<bool>(dialogCtx, false),
          child: const Text(AppText.actionCancel),
        ),
        AppButton.destructive(
          key: const Key('payment_delete_confirm_btn'),
          onPressed: () => closeAppModal<bool>(dialogCtx, true),
          child: const Text(AppText.actionDelete),
        ),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) return false;

  // 3. Atomic delete guarded by loadedUpdatedAt
  try {
    await actions.deletePayment(
      recordId: record.id,
      paymentId: payment.id,
      loadedUpdatedAt: loadedUpdatedAt,
    );
    return true;
  } on PaymentRefundDependencyException catch (e) {
    if (!context.mounted) return false;
    await showAppDialog<void>(
      context: context,
      builder: (dialogCtx) => AppDialog.alert(
        title: const Text(AppText.cannotDeletePaymentTitle),
        description: Text(AppText.formatPaymentRefundDependency(e.onDate)),
        actions: [
          AppButton(
            onPressed: () => closeAppModal<void>(dialogCtx),
            child: const Text(AppText.actionOk),
          ),
        ],
      ),
    );
    return false;
  } on StaleRecordException {
    if (!context.mounted) return false;
    await showAppDialog<void>(
      context: context,
      builder: (dialogCtx) => AppDialog.alert(
        title: const Text(AppText.recordChangedTitle),
        description: const Text(AppText.errorRecordChangedConcurrently),
        actions: [
          AppButton(
            onPressed: () => closeAppModal<void>(dialogCtx),
            child: const Text(AppText.actionOk),
          ),
        ],
      ),
    );
    return false;
  } on RecordStatusException catch (e) {
    if (!context.mounted) return false;
    await showAppDialog<void>(
      context: context,
      builder: (dialogCtx) => AppDialog.alert(
        title: const Text(AppText.actionNotAllowedTitle),
        description: Text(e.toString()),
        actions: [
          AppButton(
            onPressed: () => closeAppModal<void>(dialogCtx),
            child: const Text(AppText.actionOk),
          ),
        ],
      ),
    );
    return false;
  } on Object catch (e) {
    if (!context.mounted) return false;
    await showAppDialog<void>(
      context: context,
      builder: (dialogCtx) => AppDialog.alert(
        title: const Text(AppText.errorGenericTitle),
        description: Text(e.toString()),
        actions: [
          AppButton(
            onPressed: () => closeAppModal<void>(dialogCtx),
            child: const Text(AppText.actionOk),
          ),
        ],
      ),
    );
    return false;
  }
}
