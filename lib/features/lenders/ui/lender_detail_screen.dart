import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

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
import '../../../core/ui/app_text.dart';
import '../../../core/ui/app_ui.dart';
import '../../../core/ui/pdf_export_helper.dart';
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
      builder: (dialogCtx) => ShadDialog.alert(
        title: const Text(AppText.actionDeleteLender),
        description: Text(
          AppText.formatConfirmDeleteParty(lender.name, lender.displayId),
        ),
        actions: [
          ShadButton.ghost(
            key: const Key('delete_party_cancel_btn'),
            onPressed: () => closeAppModal<bool>(dialogCtx, false),
            child: const Text(AppText.actionCancel),
          ),
          ShadButton.destructive(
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
        builder: (dialogCtx) => ShadDialog.alert(
          title: const Text('Cannot delete lender'),
          description: Text(AppText.formatLenderHasRecords(e.recordCount)),
          actions: [
            ShadButton(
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
    final theme = ShadTheme.of(context);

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
      int activeDuePaise = 0;
      for (final r in data.records) {
        if (r.status.isActive) {
          activeCount++;
          activePrincipalPaise += r.principalAmount.paise;
          activeDuePaise += calculateRecordFinancials(r, today).totalDue.paise;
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
              Row(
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
                                  style: theme.textTheme.h3.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                ShadBadge.secondary(child: Text(typeLabel)),
                              ],
                            ),
                            Text(
                              l.displayId,
                              style: theme.textTheme.muted,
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
                            ShadButton(
                              key: ValueKey('lender_detail_edit_${l.id}'),
                              size: ShadButtonSize.sm,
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
              const Gap(AppTokens.space16),

              ShadCard(
                backgroundColor: theme.colorScheme.muted,
                padding: const EdgeInsets.all(AppTokens.space12),
                child: Wrap(
                  spacing: AppTokens.space16,
                  runSpacing: AppTokens.space4,
                  children: [
                    Text('Active records: $activeCount'),
                    Text(
                      'Principal borrowed: ${formatCurrency(Money(activePrincipalPaise))}',
                    ),
                    Text(
                      'Total due to lender today: ${formatCurrency(Money(activeDuePaise))}',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
              const Gap(AppTokens.space16),

              Text(
                'Records (${data.records.length})',
                style: theme.textTheme.p.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const Gap(AppTokens.space8),
              if (data.records.isEmpty)
                const Text(AppText.emptyLedger)
              else
                for (final rec in data.records) ...[
                  Builder(
                    builder: (context) {
                      final labels = RecordLabels.forType(rec.type);
                      final fin = calculateRecordFinancials(rec, today);
                      final profitState =
                          data.profitByRecordId[rec.id] ?? const NoProfit();
                      final isActive = rec.status == RecordStatus.active;
                      return ShadCard(
                        backgroundColor: theme.colorScheme.card,
                        padding: EdgeInsets.zero,
                        child: AppListTile(
                          key: ValueKey('lender_record_row_${rec.id}'),
                          title: Wrap(
                            spacing: AppTokens.space8,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                rec.transactionId,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              if (isActive)
                                const ShadBadge.outline(child: Text('Active'))
                              else
                                const ShadBadge.secondary(
                                  child: Text('Settled'),
                                ),
                            ],
                          ),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${formatDate(rec.startDate)} · Principal ${formatCurrency(rec.principalAmount)}',
                              ),
                              Text(
                                '${labels.totalDueLabel}: ${formatCurrency(fin.totalDue)}',
                              ),
                              if (fin.overpaymentAmount > Money.zero)
                                Text(
                                  '${labels.refundBannerLabel}: ${formatCurrency(fin.overpaymentAmount)}',
                                  style: const TextStyle(
                                    color: AppTokens.semanticRed,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              // Profit label rendered solely from ProfitState (R66-9)
                              switch (profitState) {
                                InterimProfit(:final amount) => Text(
                                    '${AppText.profitInterim}: ${formatCurrency(amount)}',
                                    key: ValueKey('lender_profit_${rec.id}'),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                NetProfit(:final amount) => Text(
                                    '${AppText.profitNet}: ${formatCurrency(amount)}',
                                    key: ValueKey('lender_profit_${rec.id}'),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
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
            color: theme.colorScheme.border,
          ),
        ),
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: buildBody(),
      ),
    );
  }
}
