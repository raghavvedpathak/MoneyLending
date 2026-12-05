import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/clock/today_provider.dart';
import '../../../core/data/providers/repository_providers.dart';
import '../../../core/domain/app_settings.dart';
import '../../../core/domain/enums.dart';
import '../../../core/domain/exceptions.dart';
import '../../../core/domain/ledger_record.dart';
import '../../../core/domain/party.dart';
import '../../../core/domain/risk.dart';
import '../../../core/engine/ledger_engine.dart';
import '../../../core/format/format.dart';
import '../../../core/navigation/app_route.dart';
import '../../../core/navigation/navigation_helpers.dart';
import '../../../core/ui/app_ui.dart';
import '../providers/lender_detail_provider.dart';
import 'add_edit_lender_dialog.dart';

/// Lender Detail screen displaying Lender-record-only history, `ProfitState`
/// label (`Interim Profit` / `Net Profit` / none), overflow "Export statement (PDF)"
/// and "Delete lender" (§Step 7, Step 9, R66-9, R66-1).
class LenderDetailScreen extends ConsumerStatefulWidget {
  final String lenderId;
  final bool showAppBar;

  const LenderDetailScreen({
    super.key,
    required this.lenderId,
    this.showAppBar = true,
  });

  @override
  ConsumerState<LenderDetailScreen> createState() => _LenderDetailScreenState();
}

class _LenderDetailScreenState extends ConsumerState<LenderDetailScreen> {
  bool _isExportingPdf = false;
  bool _newestFirst = true;

  Future<void> _exportStatementPdf(
    BuildContext context,
    Lender lender,
    List<LedgerRecord> records,
  ) async {
    final settings =
        ref.read(appSettingsProvider).asData?.value ??
        const AppSettings.defaults();
    final today = ref.read(todayProvider);
    await runGuardedPdfExport(
      context: context,
      ref: ref,
      isExporting: () => _isExportingPdf,
      setExporting: (busy) {
        if (mounted) setState(() => _isExportingPdf = busy);
      },
      businessInfo: settings,
      today: today,
      exportTask: (service, businessInfo, date) {
        return service.exportLenderStatement(
          lender: lender,
          records: records,
          businessInfo: businessInfo,
          generatedDate: date,
        );
      },
    );
  }

  Future<void> _handleDeleteLender(
    BuildContext context,
    WidgetRef ref,
    Lender lender,
  ) async {
    final confirmed = await showAppDialog<bool>(
      context: context,
      builder: (dialogCtx) => AppDialog.alert(
        title: const Text(AppText.actionDeleteLender),
        description: Text(
          AppText.formatConfirmDeleteParty(lender.name, lender.displayId),
        ),
        actions: [
          AppButton.ghost(
            key: const Key('delete_party_cancel_btn'),
            onPressed: () => closeAppModal<bool>(dialogCtx, false),
            child: const Text(AppText.actionCancel),
          ),
          AppButton.destructive(
            key: const Key('delete_party_confirm_btn'),
            onPressed: () => closeAppModal<bool>(dialogCtx, true),
            child: const Text(AppText.actionDelete),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    try {
      await ref.read(lenderRepositoryProvider).deleteLender(lender.id);
      if (!context.mounted) return;
      if (widget.showAppBar && Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      } else {
        GoRouter.of(context).go(AppRoute.borrowersLendersSegment.path);
      }
    } on LenderHasRecordsException catch (e) {
      if (!context.mounted) return;
      await showAppDialog<void>(
        context: context,
        builder: (dialogCtx) => AppDialog.alert(
          title: const Text('Cannot delete lender'),
          description: Text(AppText.formatLenderHasRecords(e.recordCount)),
          actions: [
            AppButton(
              onPressed: () => closeAppModal<void>(dialogCtx),
              child: const Text('OK'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (!context.mounted) return;
      await showAppDialog<void>(
        context: context,
        builder: (dialogCtx) => AppDialog.alert(
          title: const Text('Error'),
          description: Text(e.toString()),
          actions: [
            AppButton(
              onPressed: () => closeAppModal<void>(dialogCtx),
              child: const Text('OK'),
            ),
          ],
        ),
      );
    }
  }

  Widget _buildOverflow(
    BuildContext context,
    WidgetRef ref,
    Lender lender,
    List<LedgerRecord> records,
  ) {
    return AppOverflowMenu(
      buttonKey: const Key('lender_detail_overflow_btn'),
      items: [
        AppOverflowItem(
          key: const Key('lender_detail_export_pdf_menu_item'),
          label: AppText.exportStatementPdf,
          icon: AppIcons.pdf,
          onPressed: () {
            if (!_isExportingPdf) {
              _exportStatementPdf(context, lender, records);
            }
          },
        ),
        AppOverflowItem(
          key: const Key('lender_detail_delete_menu_item'),
          label: AppText.actionDeleteLender,
          icon: AppIcons.delete,
          destructive: true,
          onPressed: () => _handleDeleteLender(context, ref, lender),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final detailAsync = ref.watch(lenderDetailDataProvider(widget.lenderId));
    final today = ref.watch(todayProvider);
    final theme = Theme.of(context);
    final semantic = context.appColors;

    final lender = detailAsync.asData?.value.lender;
    final partyRecords =
        detailAsync.asData?.value.records ?? const <LedgerRecord>[];

    Widget buildBody() {
      if (detailAsync.isLoading) {
        return const Center(child: CircularProgressIndicator());
      }
      if (detailAsync.hasError) {
        return Center(child: Text(detailAsync.error.toString()));
      }
      final data = detailAsync.asData?.value;
      if (data == null || data.lender == null) {
        return Center(child: Text('Lender: ${widget.lenderId}'));
      }

      final l = data.lender!;
      final typeLabel =
          l.lenderType == LenderType.institution ? 'Institution' : 'Individual';

      int activeCount = 0;
      int activePrincipalPaise = 0;
      int activeInterestPaise = 0;
      int activeDuePaise = 0;
      for (final r in data.records) {
        if (r.status.isActive) {
          activeCount++;
          activePrincipalPaise += r.principalAmount.paise;
          final fin = calculateRecordFinancials(r, today);
          activeInterestPaise += fin.totalInterest.paise;
          activeDuePaise += fin.totalDue.paise;
        }
      }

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
              AppGlassCard(
                padding: const EdgeInsets.all(AppTokens.space16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppCircleAvatar(
                      radius: 28,
                      child: Icon(
                        l.lenderType == LenderType.institution
                            ? AppIcons.lenders
                            : AppIcons.person,
                      ),
                    ),
                    const Gap(AppTokens.space16),
                    Expanded(
                      child: Wrap(
                        spacing: AppTokens.space12,
                        runSpacing: AppTokens.space8,
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Wrap(
                                spacing: AppTokens.space8,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                    l.name,
                                    style: theme.textTheme.headlineSmall,
                                  ),
                                  AppBadge.secondary(child: Text(typeLabel)),
                                ],
                              ),
                              Text(
                                l.displayId,
                                style: theme.textTheme.bodySmall,
                              ),
                              if (l.institutionDetails != null &&
                                  l.institutionDetails!.trim().isNotEmpty)
                                Text(l.institutionDetails!),
                              if (l.phone.trim().isNotEmpty) Text(l.phone),
                              if (l.notes != null && l.notes!.trim().isNotEmpty)
                                Text(l.notes!),
                            ],
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              AppButton.tonal(
                                key: ValueKey('lender_detail_edit_${l.id}'),
                                size: AppButtonSize.sm,
                                leading: const Icon(AppIcons.edit, size: 16),
                                onPressed: () =>
                                    AddEditLenderDialog.show(context, lender: l),
                                child: const Text('Edit'),
                              ),
                              if (!widget.showAppBar)
                                _buildOverflow(context, ref, l, partyRecords),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const Gap(AppTokens.space16),

              AppGlassCard(
                padding: const EdgeInsets.all(AppTokens.space16),
                borderColor: semantic.partyBorder(isBorrower: false),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: AppFlowPill(
                        label: 'MONEY BORROWED · TO PAY',
                        icon: AppIcons.trendingDown,
                        backgroundColor: semantic.lenderContainer,
                        foregroundColor: semantic.lenderAccent,
                      ),
                    ),
                    const Gap(AppTokens.space12),
                    Text(
                      'Total due to lender today',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const Gap(2),
                    Text(
                      formatCurrency(Money(activeDuePaise)),
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: semantic.lenderAccent,
                        fontFeatures: AppTokens.tabularFigures,
                      ),
                    ),
                    const Gap(AppTokens.space12),
                    AppKpiGrid(
                      items: [
                        AppKpiTileData(
                          label: 'Active records',
                          value: '$activeCount',
                        ),
                        AppKpiTileData(
                          label: 'Principal borrowed',
                          value: formatCurrency(Money(activePrincipalPaise)),
                        ),
                        AppKpiTileData(
                          tileKey: const Key('lender_detail_total_interest'),
                          label: 'Interest payable',
                          value: formatCurrency(Money(activeInterestPaise)),
                          valueColor: semantic.amber,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const Gap(AppTokens.space16),

              Wrap(
                spacing: AppTokens.space8,
                runSpacing: AppTokens.space4,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    'Records (${data.records.length})',
                    style: theme.textTheme.titleMedium,
                  ),
                  if (data.records.length > 1)
                    FilterChip(
                      key: const Key('lender_detail_sort_chip'),
                      avatar: const Icon(AppIcons.history, size: 14),
                      label: Text(
                        _newestFirst ? 'Newest → Oldest' : 'Oldest → Newest',
                      ),
                      selected: false,
                      onSelected: (_) =>
                          setState(() => _newestFirst = !_newestFirst),
                      showCheckmark: false,
                      visualDensity: VisualDensity.compact,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      labelPadding: const EdgeInsets.symmetric(horizontal: 4),
                    ),
                ],
              ),
              const Gap(AppTokens.space8),
              if (data.records.isEmpty)
                const Text(AppText.emptyLedger)
              else
                for (final rec in (_newestFirst
                    ? data.records
                    : data.records.reversed.toList())) ...[
                  Builder(
                    builder: (context) {
                      final labels = RecordLabels.forType(rec.type);
                      final fin = calculateRecordFinancials(rec, today);
                      final monthlyInterest = calculateInterestForPeriod(
                        rec.principalAmount,
                        rec.interestRate,
                        2,
                      );
                      final profitState =
                          data.profitByRecordId[rec.id] ?? const NoProfit();
                      final linkedBorrowerLabel =
                          data.linkedBorrowerLabelByRecordId[rec.id];
                      final isActive = rec.status == RecordStatus.active;
                      final String dateSpanSuffix;
                      if (!isActive) {
                        dateSpanSuffix = rec.settledDate != null
                            ? ' → Settled ${formatDate(rec.settledDate!)}'
                            : ' → Settled';
                      } else if (rec.endDate != null) {
                        dateSpanSuffix = ' → Ends ${formatDate(rec.endDate!)}';
                      } else {
                        dateSpanSuffix = ' → Ongoing';
                      }
                      return RepaintBoundary(
                        child: AppGlassCard(
                          padding: EdgeInsets.zero,
                          borderColor: semantic.amber.withValues(alpha: 0.22),
                          child: AppListTile(
                            key: ValueKey('lender_record_row_${rec.id}'),
                            title: Wrap(
                              spacing: AppTokens.space8,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  '${l.name} · ${rec.transactionId}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                AppStatusBadge(isActive: isActive),
                              ],
                            ),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (linkedBorrowerLabel != null)
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 2),
                                    child: Text(
                                      'Linked borrower: $linkedBorrowerLabel',
                                      key: ValueKey(
                                        'lender_record_linked_borrower_${rec.id}',
                                      ),
                                      style: theme.textTheme.bodySmall?.copyWith(
                                        color: theme.colorScheme.primary,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                Text(
                                  '${formatDate(rec.startDate)}$dateSpanSuffix · Principal ${formatCurrency(rec.principalAmount)}',
                                ),
                              Text(
                                AppText.formatRecordInterestSummary(
                                  interestRateBp: rec.interestRate,
                                  monthlyInterest: monthlyInterest,
                                  interestLabel: labels.interestLabel,
                                  totalInterest: fin.totalInterest,
                                ),
                                key: ValueKey('lender_record_interest_${rec.id}'),
                              ),
                              Text(
                                '${labels.totalDueLabel}: ${formatCurrency(fin.totalDue)}',
                              ),
                              if (fin.overpaymentAmount > Money.zero)
                                Text(
                                  '${labels.refundBannerLabel}: ${formatCurrency(fin.overpaymentAmount)}',
                                  style: TextStyle(
                                    color: semantic.red,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              // Profit label rendered solely from ProfitState (R66-9)
                              switch (profitState) {
                                InterimProfit(:final amount) => Padding(
                                    padding: const EdgeInsets.only(top: 4),
                                    child: AppBadge(
                                      backgroundColor: semantic.greenContainer,
                                      foregroundColor: semantic.green,
                                      child: Text(
                                        '${AppText.profitInterim}: ${formatCurrency(amount)}',
                                        key: ValueKey('lender_profit_${rec.id}'),
                                      ),
                                    ),
                                  ),
                                NetProfit(:final amount) => Padding(
                                    padding: const EdgeInsets.only(top: 4),
                                    child: AppBadge(
                                      backgroundColor: semantic.greenContainer,
                                      foregroundColor: semantic.green,
                                      child: Text(
                                        '${AppText.profitNet}: ${formatCurrency(amount)}',
                                        key: ValueKey('lender_profit_${rec.id}'),
                                      ),
                                    ),
                                  ),
                                NoProfit() => const SizedBox.shrink(),
                              },
                            ],
                          ),
                          trailing: const Icon(AppIcons.arrowForward, size: 18),
                          onTap: () =>
                              openPush(context, AppRoute.recordDetail(rec.id)),
                        ),
                      ),
                      );
                    },
                  ),
                  const Gap(AppTokens.space8),
                ],
            ],
          ),
        ),
      );
    }

    if (!widget.showAppBar) {
      return buildBody();
    }

    return Scaffold(
      appBar: AppBar(
        leading: const AppBackButton(),
        title: const Text('Lender Detail'),
        actions: [
          if (lender != null)
            _buildOverflow(context, ref, lender, partyRecords),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(
            height: 1,
            thickness: 1,
            color: theme.colorScheme.outlineVariant,
          ),
        ),
      ),
      body: AppCanvasBackdrop(
        child: SafeArea(
          top: false,
          bottom: false,
          child: buildBody(),
        ),
      ),
    );
  }
}
