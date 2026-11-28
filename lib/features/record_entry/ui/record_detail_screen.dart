import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart';

import '../../../core/clock/today_provider.dart';
import '../../../core/data/providers/repository_providers.dart';
import '../../../core/domain/audit_entry.dart';
import '../../../core/domain/custody.dart';
import '../../../core/domain/date_only.dart';
import '../../../core/domain/enums.dart';
import '../../../core/domain/ledger_record.dart';
import '../../../core/domain/party.dart';
import '../../../core/domain/risk.dart';
import '../../../core/engine/ledger_engine.dart';
import '../../../core/format/format.dart';
import '../../../core/navigation/app_route.dart';
import '../../../core/navigation/navigation_helpers.dart';
import '../../../core/ui/app_text.dart';
import '../../../core/ui/app_ui.dart';
import '../../../core/ui/lazy_photo_thumbnail.dart';
import '../providers/record_detail_provider.dart';
import 'add_edit_record_sheet.dart';
import 'full_screen_photo_viewer.dart';
import 'payment_delete_helper.dart';
import 'payment_modal.dart';
import 'settle_dialog.dart';

/// Full Record Detail screen (§Step 7, R67-2, R68-1, R67-1, R66-1, R617-1).
class RecordDetailScreen extends ConsumerWidget {
  final String recordId;
  final bool showAppBar;

  const RecordDetailScreen({
    super.key,
    required this.recordId,
    this.showAppBar = true,
  });

  Future<void> _showMessageDialog(
    BuildContext context, {
    required String title,
    required String message,
  }) {
    return showAppDialog<void>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          PrimaryButton(
            onPressed: () => closeAppModal<void>(dialogCtx),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  Future<void> _handleReopen(
    BuildContext context,
    WidgetRef ref,
    LedgerRecord record,
  ) async {
    final confirmed = await showAppDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text(AppText.actionReopen),
        content: Text(AppText.formatReopenRecordDialog(record.transactionId)),
        actions: [
          GhostButton(
            key: const Key('reopen_cancel_btn'),
            onPressed: () => closeAppModal<bool>(dialogCtx, false),
            child: const Text(AppText.actionCancel),
          ),
          PrimaryButton(
            key: const Key('reopen_confirm_btn'),
            onPressed: () => closeAppModal<bool>(dialogCtx, true),
            child: const Text(AppText.actionReopen),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    final err = await ref
        .read(recordDetailNotifierProvider(record.id).notifier)
        .reopen(record);
    if (err != null && context.mounted) {
      await _showMessageDialog(
        context,
        title: 'Cannot reopen record',
        message: err,
      );
    }
  }

  Future<void> _handleDeleteRecord(
    BuildContext context,
    WidgetRef ref,
    LedgerRecord record,
  ) async {
    final notifier =
        ref.read(recordDetailNotifierProvider(record.id).notifier);
    final attempt = await notifier.requestDelete(record);
    if (!context.mounted) return;

    switch (attempt) {
      case RecordDeleteSuccess():
        _navigateAfterDelete(context);
      case RecordDeleteFailure(:final message):
        await _showMessageDialog(
          context,
          title: 'Cannot delete record',
          message: message,
        );
      case RecordDeleteNeedsConfirmation(:final confirmation):
        final confirmed = await showAppDialog<bool>(
          context: context,
          builder: (dialogCtx) => AlertDialog(
            title: const Text(AppText.dialogDeleteRecordTitle),
            content: Text(
              AppText.formatDeleteRecordConfirmation(
                confirmation.paymentCount,
                confirmation.linkedCount,
              ),
            ),
            actions: [
              GhostButton(
                key: const Key('force_delete_record_cancel_btn'),
                onPressed: () => closeAppModal<bool>(dialogCtx, false),
                child: const Text(AppText.actionCancel),
              ),
              DestructiveButton(
                key: const Key('force_delete_record_confirm_btn'),
                onPressed: () => closeAppModal<bool>(dialogCtx, true),
                child: const Text(AppText.actionDelete),
              ),
            ],
          ),
        );
        if (confirmed != true || !context.mounted) {
          notifier.clearDeleteConfirmation();
          return;
        }
        final forceRes = await notifier.confirmForceDelete(record);
        if (!context.mounted) return;
        switch (forceRes) {
          case RecordDeleteSuccess():
            _navigateAfterDelete(context);
          case RecordDeleteFailure(:final message):
            await _showMessageDialog(
              context,
              title: 'Cannot delete record',
              message: message,
            );
          case RecordDeleteNeedsConfirmation():
            break;
        }
    }
  }

  void _navigateAfterDelete(BuildContext context) {
    if (showAppBar && Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    } else {
      GoRouter.of(context).go(AppRoute.ledger.path);
    }
  }

  Widget _buildOverflowMenu(
    BuildContext context,
    WidgetRef ref,
    LedgerRecord record,
    DateOnly today,
  ) {
    final isActive = record.status == RecordStatus.active;
    return Builder(
      builder: (btnCtx) => IconButton.ghost(
        key: const Key('record_detail_overflow_btn'),
        icon: const Icon(AppIcons.moreVert),
        onPressed: () {
          showDropdown(
            context: btnCtx,
            builder: (_) => DropdownMenu(
              children: [
                if (isActive) ...[
                  MenuButton(
                    key: const Key('record_detail_payment_menu_item'),
                    onPressed: (_) =>
                        PaymentModal.show(context, record: record, today: today),
                    child: const Text(AppText.actionAddPayment),
                  ),
                  MenuButton(
                    key: const Key('record_detail_settle_menu_item'),
                    onPressed: (_) =>
                        SettleDialog.show(context, record: record, today: today),
                    child: const Text(AppText.actionSettle),
                  ),
                ] else
                  MenuButton(
                    key: const Key('record_detail_reopen_menu_item'),
                    onPressed: (_) => _handleReopen(context, ref, record),
                    child: const Text(AppText.actionReopen),
                  ),
                MenuButton(
                  key: const Key('record_detail_delete_menu_item'),
                  onPressed: (_) => _handleDeleteRecord(context, ref, record),
                  child: const Text(AppText.actionDelete),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Keep autoDispose action notifier mounted for the lifetime of this screen.
    ref.watch(recordDetailNotifierProvider(recordId));
    final recordAsync = ref.watch(recordByIdProvider(recordId));
    final auditAsync = ref.watch(auditForRecordProvider(recordId));
    final borrowersAsync = ref.watch(borrowersProvider);
    final lendersAsync = ref.watch(lendersProvider);
    final ratesAsync = ref.watch(currentRatesProvider);
    final photoStore = ref.watch(photoStoreProvider);
    final custodyAsync = ref.watch(recordCustodyProvider(recordId));
    final today = ref.watch(todayProvider);
    final theme = Theme.of(context);

    final record = recordAsync.asData?.value;
    final custody = custodyAsync.asData?.value ?? RecordCustodyInfo.empty;
    final currentRates = ratesAsync.asData?.value ?? const <ItemRate>[];
    final canEdit = record != null && record.status == RecordStatus.active;

    Widget buildBody() {
      if (recordAsync.isLoading) {
        return const Center(child: CircularProgressIndicator());
      }
      if (recordAsync.hasError) {
        return Center(child: Text(recordAsync.error.toString()));
      }
      if (record == null) {
        return Center(child: Text('Record: $recordId'));
      }

      final labels = RecordLabels.forType(record.type);
      final fin = calculateRecordFinancials(record, today);
      final monthlyInterest = calculateInterestForPeriod(
        record.principalAmount,
        record.interestRate,
        2,
      );
      final lifetimeTotal = record.principalAmount + fin.totalInterest;

      final borrowers = {
        for (final b in (borrowersAsync.asData?.value ?? const <Borrower>[]))
          b.id: b,
      };
      final lenders = {
        for (final l in (lendersAsync.asData?.value ?? const <Lender>[]))
          l.id: l,
      };

      String partyLabel = AppText.emptyValueDash;
      if (record.type.isBorrower && record.borrowerId != null) {
        final b = borrowers[record.borrowerId!];
        if (b != null) partyLabel = '${b.name} (${b.displayId})';
      } else if (record.type.isLender && record.lenderId != null) {
        final l = lenders[record.lenderId!];
        if (l != null) partyLabel = '${l.name} (${l.displayId})';
      }

      // Compute live collateral item values at today's usable rates
      final liveItemValues = <String, Money?>{};
      int liveTotalPaise = 0;
      bool allItemsHaveRate = record.items.isNotEmpty;
      for (final item in record.items) {
        final rate = usableRate(currentRates, item.itemCategory);
        if (rate != null) {
          final val = liveItemValue(item, rate);
          liveItemValues[item.id] = val;
          liveTotalPaise += val.paise;
        } else {
          liveItemValues[item.id] = null;
          allItemsHaveRate = false;
        }
      }
      final Money? totalCollateralToday =
          allItemsHaveRate ? Money(liveTotalPaise) : null;

      final audits = auditAsync.asData?.value ?? const <AuditEntry>[];
      final isActive = record.status == RecordStatus.active;

      return SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          AppTokens.space16,
          AppTokens.space12,
          AppTokens.space16,
          MediaQuery.paddingOf(context).bottom + AppTokens.space24,
        ),
        child: ContentFrame(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Inline header for two-pane right pane (when showAppBar is false)
              if (!showAppBar)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppTokens.space12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${record.transactionId} · $partyLabel',
                          style: theme.typography.large.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      if (canEdit)
                        OutlineButton(
                          key: const Key('record_detail_edit_btn'),
                          size: ButtonSize.small,
                          onPressed: () => AddEditRecordBottomSheet.show(
                            context,
                            recordId: record.id,
                          ),
                          leading: const Icon(AppIcons.edit, size: 16),
                          child: const Text('Edit'),
                        ),
                      _buildOverflowMenu(context, ref, record, today),
                    ],
                  ),
                ),

              // Summary header card
              Card(
                filled: true,
                fillColor: theme.colorScheme.card,
                borderColor: theme.colorScheme.border,
                padding: const EdgeInsets.all(AppTokens.space16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: AppTokens.space8,
                      runSpacing: AppTokens.space4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          record.transactionId,
                          style: theme.typography.base.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (isActive)
                          const OutlineBadge(child: Text('Active'))
                        else
                          const SecondaryBadge(child: Text('Settled')),
                        Text(partyLabel),
                      ],
                    ),
                    const Gap(AppTokens.space8),
                    Text('${labels.dateLabel}: ${formatDate(record.startDate)}'),
                    if (record.endDate != null)
                      Text(
                        AppText.formatInterestStopsOn(record.endDate!),
                        key: const Key('record_detail_end_date_text'),
                      ),
                    if (record.status.isSettled && record.settledDate != null)
                      Text(
                        'Settled on ${formatDate(record.settledDate!)}',
                        key: const Key('record_detail_settled_date_text'),
                      ),
                    const Gap(AppTokens.space4),
                    Text(
                      'Record: ${record.id}',
                      style: theme.typography.xSmall.copyWith(
                        color: theme.colorScheme.mutedForeground,
                      ),
                    ),
                  ],
                ),
              ),

              if (fin.overpaymentAmount > Money.zero) ...[
                const Gap(AppTokens.space8),
                Card(
                  key: const Key('record_detail_refund_banner'),
                  filled: true,
                  fillColor: AppTokens.semanticRedContainer,
                  borderColor: AppTokens.semanticRed,
                  padding: const EdgeInsets.all(AppTokens.space12),
                  child: Row(
                    children: [
                      const Icon(
                        AppIcons.warning,
                        color: AppTokens.semanticRed,
                        size: AppTokens.iconSizeSmall,
                      ),
                      const Gap(AppTokens.space8),
                      Expanded(
                        child: Text(
                          '${labels.refundBannerLabel}: ${formatCurrency(fin.overpaymentAmount)}',
                          style: const TextStyle(
                            color: AppTokens.semanticRed,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ] else if (record.status.isActive &&
                  fin.totalDue == Money.zero) ...[
                const Gap(AppTokens.space8),
                Card(
                  key: const Key('record_detail_fully_settled_banner'),
                  filled: true,
                  fillColor: AppTokens.semanticGreenContainer,
                  borderColor: AppTokens.semanticGreen,
                  padding: const EdgeInsets.all(AppTokens.space12),
                  child: const Text(
                    AppText.bannerFullySettled,
                    style: TextStyle(
                      color: AppTokens.semanticGreen,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],

              const Gap(AppTokens.space12),

              // Financials Summary Block (above collateral items; R67-2, R68-1, FIX-FINANCIALS-BREAKDOWN-1)
              Card(
                key: const Key('record_detail_financials_summary'),
                filled: true,
                fillColor: theme.colorScheme.card,
                borderColor: theme.colorScheme.border,
                padding: const EdgeInsets.all(AppTokens.space16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Financials Summary',
                      style: theme.typography.base.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const Gap(AppTokens.space8),
                    _SummaryRow(
                      label: labels.amountLabel,
                      value: formatCurrency(record.principalAmount),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Text(
                        AppText.formatInterestPerMonth(
                          record.interestRate,
                          monthlyInterest,
                        ),
                        style: theme.typography.small,
                      ),
                    ),
                    _SummaryRow(
                      label: labels.interestLabel,
                      value: formatCurrency(fin.totalInterest),
                    ),
                    _SummaryRow(
                      label: labels.receivedLabel,
                      value: formatCurrency(fin.totalPaid),
                      subtitle:
                          'Interest ${formatCurrency(fin.interestPaid)} · Principal ${formatCurrency(fin.principalPaid)}',
                    ),
                    _SummaryRow(
                      label: labels.totalDueLabel,
                      value: formatCurrency(fin.totalDue),
                      subtitle:
                          'Interest ${formatCurrency(fin.outstandingInterest)} · Principal ${formatCurrency(fin.outstandingPrincipal)}',
                      emphasize: true,
                    ),
                    _SummaryRow(
                      label: AppText.financialsTotalLifetime,
                      value: formatCurrency(lifetimeTotal),
                    ),
                    if (record.status == RecordStatus.settled &&
                        fin.totalDue > Money.zero)
                      _SummaryRow(
                        label: AppText.badgeWrittenOffAtSettlement,
                        value: formatCurrency(fin.totalDue),
                      ),
                  ],
                ),
              ),
              const Gap(AppTokens.space12),

              // Quick Action Buttons (Add Payment & Settle when ACTIVE; Reopen when SETTLED)
              Wrap(
                spacing: AppTokens.space8,
                runSpacing: AppTokens.space8,
                children: [
                  if (record.status.isActive) ...[
                    PrimaryButton(
                      key: const Key('record_detail_add_payment_btn'),
                      size: ButtonSize.small,
                      onPressed: () => PaymentModal.show(
                        context,
                        record: record,
                        today: today,
                      ),
                      leading: const Icon(AppIcons.add, size: 16),
                      child: const Text(AppText.actionAddPayment),
                    ),
                    OutlineButton(
                      key: const Key('record_detail_settle_btn'),
                      size: ButtonSize.small,
                      onPressed: () => SettleDialog.show(
                        context,
                        record: record,
                        today: today,
                      ),
                      leading: const Icon(AppIcons.check, size: 16),
                      child: const Text(AppText.actionSettle),
                    ),
                  ] else
                    OutlineButton(
                      key: const Key('record_detail_reopen_btn'),
                      size: ButtonSize.small,
                      onPressed: () => _handleReopen(context, ref, record),
                      leading: const Icon(AppIcons.history, size: 16),
                      child: const Text(AppText.actionReopen),
                    ),
                ],
              ),
              const Gap(AppTokens.space16),

              // Collateral Items (with live Value today & Total collateral value today)
              if (record.items.isNotEmpty) ...[
                Text(
                  'Collateral Items (${record.items.length})',
                  style: theme.typography.base.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const Gap(AppTokens.space8),
                for (final item in record.items) ...[
                  Card(
                    filled: true,
                    fillColor: theme.colorScheme.card,
                    borderColor: theme.colorScheme.border,
                    padding: const EdgeInsets.all(AppTokens.space12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${item.name} (${item.itemCategory})',
                          style: theme.typography.small.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (item.description != null &&
                            item.description!.isNotEmpty)
                          Text(item.description!),
                        Text(
                          '${formatWeight(item.weightMg)} g · ${formatRate(item.purityBp)}% · ${formatCurrency(item.itemValue)} · Lendable ${formatCurrency(item.lendableAmount)}',
                        ),
                        const Gap(AppTokens.space4),
                        Text(
                          'Value today: ${liveItemValues[item.id] != null ? formatCurrency(liveItemValues[item.id]!) : AppText.emptyValueDash}',
                          key: ValueKey('item_live_value_${item.id}'),
                          style: theme.typography.small.copyWith(
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        if (liveItemValues[item.id] == null)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              AppText.formatRateMissingChip(item.itemCategory),
                              style: const TextStyle(
                                color: AppTokens.semanticRed,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        if (custody.activeHoldingsByItemId[item.id]
                            case final holding?) ...[
                          const Gap(AppTokens.space8),
                          Chip(
                            key: ValueKey('out_on_pledge_${item.id}'),
                            style: ButtonVariance.outline,
                            leading: const Icon(AppIcons.lock, size: 16),
                            onPressed: () {
                              final target = AppRoute.recordDetail(
                                holding.holdingRecordId,
                              );
                              if (showAppBar) {
                                openPush(context, target);
                              } else {
                                openDetail(context, target);
                              }
                            },
                            child: const Text(AppText.chipOutOnPledge),
                          ),
                        ],
                        if (custody.repledgedSourcesByItemId[item.id]
                            case final source?) ...[
                          const Gap(AppTokens.space8),
                          Chip(
                            key: ValueKey('repledged_from_${item.id}'),
                            style: ButtonVariance.outline,
                            leading: const Icon(AppIcons.link, size: 16),
                            onPressed: () {
                              final target = AppRoute.recordDetail(
                                source.sourceRecordId,
                              );
                              if (showAppBar) {
                                openPush(context, target);
                              } else {
                                openDetail(context, target);
                              }
                            },
                            child: Text(
                              AppText.formatRepledgedFrom(
                                source.sourceTransactionId,
                                source.borrowerName,
                              ),
                            ),
                          ),
                        ],
                        if (item.images.isNotEmpty) ...[
                          const Gap(AppTokens.space8),
                          Wrap(
                            spacing: AppTokens.space8,
                            children: [
                              for (int idx = 0; idx < item.images.length; idx++)
                                Clickable(
                                  key: ValueKey(
                                    'record_detail_item_thumb_${item.id}_$idx',
                                  ),
                                  mouseCursor: const WidgetStatePropertyAll(
                                    SystemMouseCursors.click,
                                  ),
                                  onPressed: () => FullScreenPhotoViewer.show(
                                    context,
                                    relativePaths: [
                                      for (final img in item.images) img.file,
                                    ],
                                    initialIndex: idx,
                                    title: item.name,
                                  ),
                                  child: LazyPhotoThumbnail(
                                    relativePath: item.images[idx].file,
                                    photoStore: photoStore,
                                    width: 48,
                                    height: 48,
                                    borderRadius: BorderRadius.circular(
                                      AppTokens.radius8,
                                    ),
                                    placeholder: Container(
                                      width: 48,
                                      height: 48,
                                      color: theme.colorScheme.muted,
                                      child: const Icon(AppIcons.photo),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  const Gap(AppTokens.space8),
                ],
                Text(
                  '${AppText.financialsTotalCollateralToday}: ${totalCollateralToday != null ? formatCurrency(totalCollateralToday) : AppText.emptyValueDash}',
                  key: const Key('record_detail_total_collateral_today'),
                  style: theme.typography.small.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const Gap(AppTokens.space16),
              ],

              // Payments List
              Text(
                'Payments (${record.payments.length})',
                style: theme.typography.base.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const Gap(AppTokens.space8),
              if (record.payments.isEmpty)
                const Text('No payments recorded yet')
              else
                for (final p in record.payments) ...[
                  Card(
                    key: ValueKey('payment_row_${p.id}'),
                    filled: true,
                    fillColor: theme.colorScheme.card,
                    borderColor: theme.colorScheme.border,
                    padding: EdgeInsets.zero,
                    child: AppListTile(
                      title: Text(
                        '${p.paymentId} · ${formatDate(p.date)} · ${formatCurrency(p.amount)}',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        [
                          'Interest ${formatCurrency(p.interestPaid)} · Principal ${formatCurrency(p.principalPaid)}',
                          if (p.notes != null && p.notes!.isNotEmpty) p.notes!,
                        ].join('\n'),
                      ),
                      trailing: record.status.isActive
                          ? Tooltip(
                              tooltip: const TooltipContainer(
                                child: Text('Delete payment'),
                              ).call,
                              child: IconButton.ghost(
                                key: ValueKey('delete_payment_btn_${p.id}'),
                                icon: const Icon(AppIcons.delete, size: 18),
                                onPressed: () => confirmAndDeletePayment(
                                  context: context,
                                  ref: ref,
                                  record: record,
                                  payment: p,
                                  loadedUpdatedAt: record.updatedAt,
                                ),
                              ),
                            )
                          : null,
                    ),
                  ),
                  const Gap(AppTokens.space6),
                ],
              const Gap(AppTokens.space16),

              // Audit History (newest first)
              Text(
                'History (${audits.length})',
                style: theme.typography.base.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const Gap(AppTokens.space8),
              if (audits.isEmpty)
                const Text('No history entries yet')
              else
                for (final entry in audits) ...[
                  Card(
                    filled: true,
                    fillColor: theme.colorScheme.card,
                    borderColor: theme.colorScheme.border,
                    padding: EdgeInsets.zero,
                    child: AppListTile(
                      leading: const Icon(AppIcons.history, size: 18),
                      title: Text(
                        '${entry.action.name} · ${formatDate(DateOnly.fromDateTime(DateTime.fromMillisecondsSinceEpoch(entry.changedAt, isUtc: true).toLocal()))}',
                      ),
                      subtitle: Text(_formatAuditSummary(entry)),
                    ),
                  ),
                  const Gap(AppTokens.space6),
                ],
            ],
          ),
        ),
      );
    }

    if (!showAppBar) {
      return buildBody();
    }

    return Scaffold(
      headers: [
        AppBar(
          leading: const [AppBackButton()],
          title: const Text('Record Detail'),
          trailing: [
            if (canEdit)
              Tooltip(
                tooltip: const TooltipContainer(child: Text('Edit')).call,
                child: IconButton.ghost(
                  key: const Key('record_detail_edit_btn'),
                  onPressed: () => AddEditRecordBottomSheet.show(
                    context,
                    recordId: record.id,
                  ),
                  icon: const Icon(AppIcons.edit),
                ),
              ),
            if (record != null) _buildOverflowMenu(context, ref, record, today),
          ],
        ),
        Divider(height: 1, thickness: 1, color: theme.colorScheme.border),
      ],
      child: SafeArea(
        top: false,
        bottom: false,
        child: buildBody(),
      ),
    );
  }

  String _formatAuditSummary(AuditEntry entry) {
    final parts = <String>[entry.recordDisplayId];
    if (entry.oldValue != null && entry.oldValue!.isNotEmpty) {
      parts.add('Old: ${_compactJson(entry.oldValue!)}');
    }
    if (entry.newValue != null && entry.newValue!.isNotEmpty) {
      parts.add('New: ${_compactJson(entry.newValue!)}');
    }
    return parts.join(' · ');
  }

  String _compactJson(String raw) {
    try {
      final decoded = jsonDecode(raw);
      return jsonEncode(decoded);
    } catch (_) {
      return raw;
    }
  }
}

class _SummaryRow extends StatelessWidget {
  final String label;
  final String value;
  final String? subtitle;
  final bool emphasize;

  const _SummaryRow({
    required this.label,
    required this.value,
    this.subtitle,
    this.emphasize = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final valueStyle = emphasize
        ? theme.typography.small.copyWith(fontWeight: FontWeight.w700)
        : theme.typography.small.copyWith(fontWeight: FontWeight.w600);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(label)),
              Text(value, style: valueStyle),
            ],
          ),
          if (subtitle != null)
            Text(
              subtitle!,
              style: theme.typography.xSmall.copyWith(
                color: theme.colorScheme.mutedForeground,
              ),
            ),
        ],
      ),
    );
  }
}
