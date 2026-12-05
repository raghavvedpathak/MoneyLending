import 'dart:io';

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
import '../../../core/domain/record_type.dart';
import '../../../core/engine/ledger_engine.dart';
import '../../../core/format/format.dart';
import '../../../core/navigation/app_route.dart';
import '../../../core/navigation/navigation_helpers.dart';
import '../../../core/ui/app_ui.dart';
import 'add_edit_borrower_dialog.dart';
import 'borrower_list_screen.dart';

/// Borrower Detail screen showing photo header, Borrower-record-only history,
/// overflow "Export statement (PDF)" and "Delete borrower" (§Step 7, Step 9, R66-1).
class BorrowerDetailScreen extends ConsumerStatefulWidget {
  final String borrowerId;
  final bool showAppBar;

  const BorrowerDetailScreen({
    super.key,
    required this.borrowerId,
    this.showAppBar = true,
  });

  @override
  ConsumerState<BorrowerDetailScreen> createState() =>
      _BorrowerDetailScreenState();
}

class _BorrowerDetailScreenState extends ConsumerState<BorrowerDetailScreen> {
  bool _isExportingPdf = false;
  bool _newestFirst = true;

  Future<void> _exportStatementPdf(
    BuildContext context,
    Borrower borrower,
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
        return service.exportBorrowerStatement(
          borrower: borrower,
          records: records,
          businessInfo: businessInfo,
          generatedDate: date,
        );
      },
    );
  }

  Future<void> _handleDeleteBorrower(
    BuildContext context,
    WidgetRef ref,
    Borrower borrower,
  ) async {
    final confirmed = await showAppDialog<bool>(
      context: context,
      builder: (dialogCtx) => AppDialog.alert(
        title: const Text(AppText.actionDeleteBorrower),
        description: Text(
          AppText.formatConfirmDeleteParty(borrower.name, borrower.displayId),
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
      await ref.read(borrowerRepositoryProvider).deleteBorrower(borrower.id);
      if (!context.mounted) return;
      if (widget.showAppBar && Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      } else {
        GoRouter.of(context).go(AppRoute.borrowers.path);
      }
    } on BorrowerHasRecordsException catch (e) {
      if (!context.mounted) return;
      await showAppDialog<void>(
        context: context,
        builder: (dialogCtx) => AppDialog.alert(
          title: const Text('Cannot delete borrower'),
          description: Text(AppText.formatBorrowerHasRecords(e.recordCount)),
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
    Borrower borrower,
    List<LedgerRecord> records,
  ) {
    return AppOverflowMenu(
      buttonKey: const Key('borrower_detail_overflow_btn'),
      items: [
        AppOverflowItem(
          key: const Key('borrower_detail_export_pdf_menu_item'),
          label: AppText.exportStatementPdf,
          icon: AppIcons.pdf,
          onPressed: () {
            if (!_isExportingPdf) {
              _exportStatementPdf(context, borrower, records);
            }
          },
        ),
        AppOverflowItem(
          key: const Key('borrower_detail_delete_menu_item'),
          label: AppText.actionDeleteBorrower,
          icon: AppIcons.delete,
          destructive: true,
          onPressed: () => _handleDeleteBorrower(context, ref, borrower),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final borrowerAsync = ref.watch(borrowerByIdProvider(widget.borrowerId));
    final recordsAsync = ref.watch(recordsByBorrowerProvider(widget.borrowerId));
    final allRecordsAsync = ref.watch(allRecordsProvider);
    final lendersAsync = ref.watch(lendersProvider);
    final photoStore = ref.watch(photoStoreProvider);
    final today = ref.watch(todayProvider);
    final theme = Theme.of(context);
    final semantic = context.appColors;

    final lendersById = {
      for (final l in (lendersAsync.asData?.value ?? const <Lender>[])) l.id: l,
    };
    final linkedLendersByBorrowerRecordId = <String, List<LedgerRecord>>{};
    for (final rec
        in (allRecordsAsync.asData?.value ?? const <LedgerRecord>[])) {
      if (rec.type.isLender && rec.linkedRecordId != null) {
        linkedLendersByBorrowerRecordId
            .putIfAbsent(rec.linkedRecordId!, () => <LedgerRecord>[])
            .add(rec);
      }
    }

    final borrower = borrowerAsync.asData?.value;
    final allPartyRecords = List<LedgerRecord>.from(
      (recordsAsync.asData?.value ?? const <LedgerRecord>[])
          .where((r) => r.type == RecordType.borrower),
    )..sort((a, b) {
        final cmp = _newestFirst
            ? b.startDate.compareTo(a.startDate)
            : a.startDate.compareTo(b.startDate);
        if (cmp != 0) return cmp;
        return _newestFirst
            ? parseNumericSequenceFromId(b.transactionId)
                .compareTo(parseNumericSequenceFromId(a.transactionId))
            : parseNumericSequenceFromId(a.transactionId)
                .compareTo(parseNumericSequenceFromId(b.transactionId));
      });

    Widget buildBody() {
      if (borrowerAsync.isLoading) {
        return const Center(child: CircularProgressIndicator());
      }
      if (borrowerAsync.hasError) {
        return Center(child: Text(borrowerAsync.error.toString()));
      }
      if (borrower == null) {
        return Center(child: Text('Borrower: ${widget.borrowerId}'));
      }

      final fullPath =
          borrower.photoFile != null && borrower.photoFile!.isNotEmpty
              ? photoStore.resolveFullPath(borrower.photoFile!)
              : null;
      final fullFile = fullPath != null ? File(fullPath) : null;
      final hasFullPhoto = fullFile != null && fullFile.existsSync();

      final records = allPartyRecords;

      int activeCount = 0;
      int activePrincipalPaise = 0;
      int activeInterestPaise = 0;
      int activeTotalDuePaise = 0;
      for (final r in records) {
        if (r.status.isActive) {
          activeCount++;
          activePrincipalPaise += r.principalAmount.paise;
          final fin = calculateRecordFinancials(r, today);
          activeInterestPaise += fin.totalInterest.paise;
          activeTotalDuePaise += fin.totalDue.paise;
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
                    if (hasFullPhoto)
                      ClipOval(
                        key: ValueKey('borrower_detail_photo_${borrower.id}'),
                        child: Image(
                          image: ResizeImage(
                            FileImage(fullFile),
                            width: 256,
                            height: 256,
                          ),
                          width: 72,
                          height: 72,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => BorrowerThumbnailAvatar(
                            borrower: borrower,
                            photoStore: photoStore,
                            radius: 36,
                          ),
                        ),
                      )
                    else
                      BorrowerThumbnailAvatar(
                        borrower: borrower,
                        photoStore: photoStore,
                        radius: 36,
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
                              Text(
                                borrower.name,
                                style: theme.textTheme.headlineSmall,
                              ),
                              Text(
                                borrower.displayId,
                                style: theme.textTheme.bodySmall,
                              ),
                              if (borrower.phone.trim().isNotEmpty)
                                Text(borrower.phone),
                              if (borrower.address != null &&
                                  borrower.address!.trim().isNotEmpty)
                                Text(borrower.address!),
                            ],
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              AppButton.tonal(
                                key: ValueKey(
                                  'borrower_detail_edit_${borrower.id}',
                                ),
                                size: AppButtonSize.sm,
                                leading: const Icon(AppIcons.edit, size: 16),
                                onPressed: () => AddEditBorrowerDialog.show(
                                  context,
                                  borrower: borrower,
                                ),
                                child: const Text('Edit'),
                              ),
                              if (!widget.showAppBar)
                                _buildOverflow(
                                  context,
                                  ref,
                                  borrower,
                                  allPartyRecords,
                                ),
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
                borderColor: semantic.partyBorder(isBorrower: true),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: AppFlowPill(
                        label: 'MONEY LENT · TO COLLECT',
                        icon: AppIcons.trendingUp,
                        backgroundColor: semantic.borrowerContainer,
                        foregroundColor: semantic.borrowerAccent,
                      ),
                    ),
                    const Gap(AppTokens.space12),
                    Text(
                      'Total due today',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const Gap(2),
                    Text(
                      formatCurrency(Money(activeTotalDuePaise)),
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: semantic.borrowerAccent,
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
                          label: 'Principal lent',
                          value: formatCurrency(Money(activePrincipalPaise)),
                        ),
                        AppKpiTileData(
                          tileKey: const Key('borrower_detail_total_interest'),
                          label: 'Total interest accrued',
                          value: formatCurrency(Money(activeInterestPaise)),
                          valueColor: semantic.green,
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
                    'Records (${records.length})',
                    style: theme.textTheme.titleMedium,
                  ),
                  if (records.length > 1)
                    FilterChip(
                      key: const Key('borrower_detail_sort_chip'),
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
              if (records.isEmpty)
                const Text(AppText.emptyLedger)
              else
                for (final rec in records) ...[
                  Builder(
                    builder: (context) {
                      final labels = RecordLabels.forType(rec.type);
                      final fin = calculateRecordFinancials(rec, today);
                      final monthlyInterest = calculateInterestForPeriod(
                        rec.principalAmount,
                        rec.interestRate,
                        2,
                      );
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
                      final linkedLenders =
                          linkedLendersByBorrowerRecordId[rec.id] ??
                              const <LedgerRecord>[];
                      final linkedLenderSummary = linkedLenders.isEmpty
                          ? null
                          : linkedLenders.map((lr) {
                              final lName = lendersById[lr.lenderId]?.name ??
                                  AppText.emptyValueDash;
                              return '$lName · ${lr.transactionId}';
                            }).join(', ');
                      return RepaintBoundary(
                        child: AppGlassCard(
                          padding: EdgeInsets.zero,
                          child: AppListTile(
                            key: ValueKey('borrower_record_row_${rec.id}'),
                            title: Wrap(
                              spacing: AppTokens.space8,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  '${borrower.name} · ${rec.transactionId}',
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
                                if (linkedLenderSummary != null)
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 2),
                                    child: Text(
                                      'Linked lender: $linkedLenderSummary',
                                      key: ValueKey(
                                        'borrower_record_linked_lender_${rec.id}',
                                      ),
                                      style: theme.textTheme.bodySmall?.copyWith(
                                        color: semantic.amber,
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
                                key: ValueKey('borrower_record_interest_${rec.id}'),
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
        title: const Text('Borrower Detail'),
        actions: [
          if (borrower != null)
            _buildOverflow(context, ref, borrower, allPartyRecords),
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
