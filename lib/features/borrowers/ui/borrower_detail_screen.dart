import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/domain/app_settings.dart';
import '../../../core/domain/date_only.dart';
import '../../../core/domain/enums.dart';
import '../../../core/domain/exceptions.dart';
import '../../../core/domain/ledger_record.dart';
import '../../../core/domain/party.dart';
import '../../../core/domain/photo_store.dart';
import '../../../core/format/format.dart';
import '../../../core/navigation/app_route.dart';
import '../../../core/navigation/navigation_helpers.dart';
import '../../../core/ui/app_text.dart';
import '../../../core/ui/app_ui.dart';
import '../providers/borrower_detail_provider.dart';
import '../providers/borrower_list_provider.dart';
import 'add_edit_borrower_dialog.dart';
import 'borrower_list_screen.dart';

/// Borrower Detail screen showing photo header, Borrower-record-only history,
/// overflow "Export statement (PDF)" and "Delete borrower" (Step 7, Step 9, D56).
class BorrowerDetailScreen extends ConsumerStatefulWidget {
  const BorrowerDetailScreen({
    super.key,
    required this.borrowerId,
    this.showAppBar = true,
  });

  final String borrowerId;
  final bool showAppBar;

  @override
  ConsumerState<BorrowerDetailScreen> createState() =>
      _BorrowerDetailScreenState();
}

class _BorrowerDetailScreenState extends ConsumerState<BorrowerDetailScreen> {
  bool _isExportingPdf = false;
  bool _newestFirst = true;

  Future<void> _exportStatementPdf(
    BuildContext context, {
    required Borrower borrower,
    required List<LedgerRecord> records,
    required AppSettings businessInfo,
    required DateOnly today,
  }) async {
    await runGuardedPdfExport(
      context: context,
      ref: ref,
      isExporting: () => _isExportingPdf,
      setExporting: (busy) {
        if (mounted) setState(() => _isExportingPdf = busy);
      },
      businessInfo: businessInfo,
      today: today,
      exportTask: (service, bizInfo, date) {
        return service.exportBorrowerStatement(
          borrower: borrower,
          records: records,
          businessInfo: bizInfo,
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
      await ref.read(borrowerDetailActionsProvider).deleteBorrower(borrower.id);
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
          title: const Text(AppText.cannotDeleteBorrowerTitle),
          description: Text(AppText.formatBorrowerHasRecords(e.recordCount)),
          actions: [
            AppButton(
              onPressed: () => closeAppModal<void>(dialogCtx),
              child: const Text(AppText.actionOk),
            ),
          ],
        ),
      );
    } on Object catch (e) {
      if (!context.mounted) return;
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
    }
  }

  Widget _buildOverflow(
    BuildContext context,
    WidgetRef ref,
    BorrowerDetailViewData data,
    Borrower borrower,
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
              _exportStatementPdf(
                context,
                borrower: borrower,
                records: data.records,
                businessInfo: data.businessInfo,
                today: data.today,
              );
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
    final viewState = ref.watch(borrowerDetailViewProvider(widget.borrowerId));
    final photoStore = ref.watch(borrowerPhotoStoreProvider);
    final theme = Theme.of(context);
    final semantic = context.appColors;

    final loadedData = switch (viewState) {
      UiSuccess<BorrowerDetailViewData>(:final data) => data,
      _ => null,
    };
    final borrower = loadedData?.borrower;

    Widget buildBody() {
      return switch (viewState) {
        UiLoading<BorrowerDetailViewData>() => const Center(
            child: CircularProgressIndicator(),
          ),
        UiError<BorrowerDetailViewData>(:final message) => Center(
            child: Text(message),
          ),
        UiSuccess<BorrowerDetailViewData>(:final data) => data.borrower == null
            ? Center(
                child: Text(
                  AppText.formatBorrowerPlaceholder(widget.borrowerId),
                ),
              )
            : _buildLoadedContent(
                context,
                data: data,
                borrower: data.borrower!,
                photoStore: photoStore,
                theme: theme,
                semantic: semantic,
              ),
      };
    }

    if (!widget.showAppBar) {
      return buildBody();
    }

    return Scaffold(
      appBar: AppBar(
        leading: const AppBackButton(),
        title: const Text(AppText.borrowerDetailTitle),
        actions: [
          if (loadedData != null && borrower != null)
            _buildOverflow(context, ref, loadedData, borrower),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(AppTokens.elevation1),
          child: Divider(
            height: AppTokens.elevation1,
            thickness: AppTokens.elevation1,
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

  Widget _buildLoadedContent(
    BuildContext context, {
    required BorrowerDetailViewData data,
    required Borrower borrower,
    required PhotoStore photoStore,
    required ThemeData theme,
    required AppSemanticColors semantic,
  }) {
    final fullPath =
        borrower.photoFile != null && borrower.photoFile!.isNotEmpty
            ? photoStore.resolveFullPath(borrower.photoFile!)
            : null;
    final fullFile = fullPath != null ? File(fullPath) : null;
    final hasFullPhoto = fullFile != null && fullFile.existsSync();
    final orderedRows =
        _newestFirst ? data.rows : data.rows.reversed.toList();
    final avatarDiameter = AppTokens.space40 + AppTokens.space32;
    final avatarRadius = avatarDiameter / 2;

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
                    InkWell(
                      borderRadius: BorderRadius.circular(AppTokens.radiusFull),
                      onTap: () => FullScreenPhotoViewer.show(
                        context,
                        photoStore: photoStore,
                        relativePath: borrower.photoFile!,
                        title: borrower.name,
                        lockedProvider: photoViewerLockedProvider,
                        onEnforceSecure:
                            ref.read(enforcePhotoViewerSecureProvider),
                      ),
                      child: ClipOval(
                        key: ValueKey('borrower_detail_photo_${borrower.id}'),
                        child: Image(
                          image: ResizeImage(
                            FileImage(fullFile),
                            width: 256,
                            height: 256,
                          ),
                          width: avatarDiameter,
                          height: avatarDiameter,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => BorrowerThumbnailAvatar(
                            borrower: borrower,
                            photoStore: photoStore,
                            radius: avatarRadius,
                          ),
                        ),
                      ),
                    )
                  else
                    BorrowerThumbnailAvatar(
                      borrower: borrower,
                      photoStore: photoStore,
                      radius: avatarRadius,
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
                            if (borrower.phone != null &&
                                borrower.phone!.trim().isNotEmpty)
                              Text(borrower.phone!),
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
                              leading: const Icon(
                                AppIcons.edit,
                                size: AppTokens.iconSizeSmall,
                              ),
                              onPressed: () => AddEditBorrowerDialog.show(
                                context,
                                borrower: borrower,
                              ),
                              child: const Text(AppText.actionEdit),
                            ),
                            if (!widget.showAppBar)
                              _buildOverflow(context, ref, data, borrower),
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
                      label: AppText.flowMoneyLent,
                      icon: AppIcons.trendingUp,
                      backgroundColor: semantic.borrowerContainer,
                      foregroundColor: semantic.borrowerAccent,
                    ),
                  ),
                  const Gap(AppTokens.space12),
                  Text(
                    AppText.dashboardTotalDueLabel,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const Gap(AppTokens.space2),
                  Text(
                    formatCurrency(data.activeTotalDue),
                    style: theme.textTheme.headlineSmall?.copyWith(
                      color: semantic.borrowerAccent,
                      fontFeatures: AppTokens.tabularFigures,
                    ),
                  ),
                  const Gap(AppTokens.space12),
                  AppKpiGrid(
                    items: [
                      AppKpiTileData(
                        label: AppText.pdfFooterActiveRecordsLabel,
                        value: data.activeCount.toString(),
                      ),
                      AppKpiTileData(
                        label: AppText.dashboardPrincipalLentLabel,
                        value: formatCurrency(data.activePrincipal),
                      ),
                      AppKpiTileData(
                        tileKey: const Key('borrower_detail_total_interest'),
                        label: AppText.dashboardInterestAccruedLabel,
                        value: formatCurrency(data.activeInterest),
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
                  AppText.formatRecordsHeading(data.rows.length),
                  style: theme.textTheme.titleMedium,
                ),
                if (data.rows.length > 1)
                  FilterChip(
                    key: const Key('borrower_detail_sort_chip'),
                    avatar: const Icon(
                      AppIcons.history,
                      size: AppTokens.iconSizeSmall,
                    ),
                    label: Text(
                      _newestFirst
                          ? AppText.sortNewestToOldest
                          : AppText.sortOldestToNewest,
                    ),
                    selected: false,
                    onSelected: (_) =>
                        setState(() => _newestFirst = !_newestFirst),
                    showCheckmark: false,
                    visualDensity: VisualDensity.compact,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppTokens.space6,
                      vertical: AppTokens.space2,
                    ),
                    labelPadding: const EdgeInsets.symmetric(
                      horizontal: AppTokens.space4,
                    ),
                  ),
              ],
            ),
            const Gap(AppTokens.space8),
            if (orderedRows.isEmpty)
              const Text(AppText.emptyLedger)
            else
              for (final row in orderedRows) ...[
                _buildRecordRowCard(
                  context,
                  borrower: borrower,
                  row: row,
                  theme: theme,
                  semantic: semantic,
                ),
                const Gap(AppTokens.space8),
              ],
          ],
        ),
      ),
    );
  }

  Widget _buildRecordRowCard(
    BuildContext context, {
    required Borrower borrower,
    required BorrowerRecordRowData row,
    required ThemeData theme,
    required AppSemanticColors semantic,
  }) {
    final rec = row.record;
    final fin = row.financials;
    final labels = RecordLabels.forType(rec.type);
    final isActive = rec.status == RecordStatus.active;

    return RepaintBoundary(
      child: AppGlassCard(
        padding: EdgeInsets.zero,
        child: AppListTile(
          key: ValueKey('borrower_record_row_${rec.id}'),
          title: Wrap(
            spacing: AppTokens.space8,
            runSpacing: AppTokens.space4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                AppText.formatPartyAndTransactionId(
                  borrower.name,
                  rec.transactionId,
                ),
                style: theme.textTheme.titleSmall,
              ),
              AppStatusBadge(isActive: isActive),
            ],
          ),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (row.linkedLenderSummary != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppTokens.space2),
                  child: Text(
                    AppText.formatLinkedLenderLine(row.linkedLenderSummary!),
                    key: ValueKey('borrower_record_linked_lender_${rec.id}'),
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: semantic.amber,
                    ),
                  ),
                ),
              Text(
                AppText.formatRecordDateSpanPrincipal(
                  startDate: rec.startDate,
                  isActive: isActive,
                  settledDate: rec.settledDate,
                  endDate: rec.endDate,
                  principal: rec.principalAmount,
                ),
              ),
              Text(
                AppText.formatRecordInterestSummary(
                  interestRateBp: rec.interestRate,
                  monthlyInterest: row.monthlyInterest,
                  interestLabel: labels.interestLabel,
                  totalInterest: fin.totalInterest,
                ),
                key: ValueKey('borrower_record_interest_${rec.id}'),
              ),
              Text(
                AppText.formatLabelAmount(labels.totalDueLabel, fin.totalDue),
              ),
              if (row.showRefundBanner)
                Text(
                  AppText.formatLabelAmount(
                    labels.refundBannerLabel,
                    fin.overpaymentAmount,
                  ),
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: semantic.red,
                  ),
                )
              else if (row.showFullySettledBanner)
                Text(
                  AppText.bannerFullySettled,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: semantic.green,
                  ),
                ),
            ],
          ),
          trailing: const Icon(
            AppIcons.arrowForward,
            size: AppTokens.iconSizeSmall,
          ),
          onTap: () => openPush(context, AppRoute.recordDetail(rec.id)),
        ),
      ),
    );
  }
}
