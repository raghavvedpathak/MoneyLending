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
import '../../../core/domain/record_type.dart';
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
  bool _activeOnly = false;

  Future<void> _exportStatementPdf(
    BuildContext context, {
    required Borrower borrower,
    required List<LedgerRecord> records,
    required AppSettings businessInfo,
    required DateOnly today,
  }) async {
    final actions = ref.read(borrowerDetailActionsProvider);
    await runGuardedPdfExport(
      context: context,
      isExporting: () => _isExportingPdf,
      setExporting: (busy) {
        if (mounted) setState(() => _isExportingPdf = busy);
      },
      exportTask: () => actions.exportStatement(
        borrower: borrower,
        records: records,
        businessInfo: businessInfo,
        generatedDate: today,
      ),
      onOpenSavedPdf: actions.openSavedPdf,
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
    final baseRows =
        _newestFirst ? data.rows : data.rows.reversed.toList();
    final visibleRows = _activeOnly
        ? [for (final r in baseRows) if (r.record.status.isActive) r]
        : baseRows;
    const avatarDiameter = AppTokens.space40 + AppTokens.space32;
    const avatarRadius = avatarDiameter / 2;
    final targetAvatarPx =
        (avatarDiameter * MediaQuery.devicePixelRatioOf(context)).round().clamp(
              AppTokens.detailAvatarMinDecodePx,
              AppTokens.detailAvatarMaxDecodePx,
            );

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
                        relativePath: borrower.photoFile,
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
                            width: targetAvatarPx,
                            height: targetAvatarPx,
                          ),
                          width: avatarDiameter,
                          height: avatarDiameter,
                          fit: BoxFit.cover,
                          filterQuality: FilterQuality.high,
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
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                            if (borrower.phone != null &&
                                borrower.phone!.trim().isNotEmpty) ...[
                              const Gap(AppTokens.space4),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    AppIcons.phone,
                                    size: AppTokens.iconSizeSmall,
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                  const Gap(AppTokens.space6),
                                  Flexible(child: Text(borrower.phone!)),
                                ],
                              ),
                            ],
                            if (borrower.address != null &&
                                borrower.address!.trim().isNotEmpty) ...[
                              const Gap(AppTokens.space2),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    AppIcons.location,
                                    size: AppTokens.iconSizeSmall,
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                  const Gap(AppTokens.space6),
                                  Flexible(child: Text(borrower.address!)),
                                ],
                              ),
                            ],
                          ],
                        ),
                        Wrap(
                          spacing: AppTokens.space8,
                          runSpacing: AppTokens.space8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            AppButton(
                              key: const Key('borrower_detail_new_record_btn'),
                              size: AppButtonSize.sm,
                              leading: const Icon(
                                AppIcons.add,
                                size: AppTokens.iconSizeSmall,
                              ),
                              onPressed: () => showNewRecordFixedTypeSheet(
                                context,
                                fixedType: RecordType.borrower,
                                initialPartyId: borrower.id,
                              ),
                              child: const Text(AppText.actionLendMoney),
                            ),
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
                  AppText.formatRecordsHeading(visibleRows.length),
                  style: theme.textTheme.titleMedium,
                ),
                Wrap(
                  spacing: AppTokens.space6,
                  runSpacing: AppTokens.space4,
                  children: [
                    if (data.rows.length > 1)
                      FilterChip(
                        key: const Key('borrower_detail_sort_chip'),
                        avatar: const Icon(
                          AppIcons.sort,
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
                        materialTapTargetSize:
                            MaterialTapTargetSize.shrinkWrap,
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppTokens.space6,
                          vertical: AppTokens.space2,
                        ),
                        labelPadding: const EdgeInsets.symmetric(
                          horizontal: AppTokens.space4,
                        ),
                      ),
                    if (data.rows.isNotEmpty)
                      FilterChip(
                        key: const Key('borrower_detail_active_only_chip'),
                        label: const Text(AppText.filterActiveOnly),
                        selected: _activeOnly,
                        onSelected: (_) =>
                            setState(() => _activeOnly = !_activeOnly),
                        showCheckmark: false,
                        visualDensity: VisualDensity.compact,
                        materialTapTargetSize:
                            MaterialTapTargetSize.shrinkWrap,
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
              ],
            ),
            const Gap(AppTokens.space8),
            if (visibleRows.isEmpty)
              AppGlassCard(
                tonal: true,
                padding: const EdgeInsets.all(AppTokens.space16),
                child: Column(
                  children: [
                    Text(
                      _activeOnly
                          ? AppText.emptyDashboard
                          : AppText.emptyLedger,
                    ),
                    if (_activeOnly) ...[
                      const Gap(AppTokens.space8),
                      AppButton.tonal(
                        size: AppButtonSize.sm,
                        onPressed: () => setState(() => _activeOnly = false),
                        child: const Text(AppText.actionClearFilters),
                      ),
                    ],
                  ],
                ),
              )
            else
              for (final row in visibleRows) ...[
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
    final colors = theme.colorScheme;
    final highScale =
        MediaQuery.textScalerOf(context).scale(AppTokens.space12) >
            AppTokens.space16 + AppTokens.space2;

    final String endSpanText;
    if (!isActive) {
      endSpanText = rec.settledDate != null && rec.settledDate != rec.startDate
          ? AppText.formatLedgerSpanDate(rec.settledDate!)
          : AppText.ledgerSpanSettled;
    } else if (rec.endDate != null) {
      endSpanText = AppText.formatLedgerSpanEnds(rec.endDate!);
    } else {
      endSpanText = AppText.ledgerSpanOngoing;
    }

    final dueColumn = Column(
      crossAxisAlignment:
          highScale ? CrossAxisAlignment.start : CrossAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: [
        AppMetricCell(
          alignment:
              highScale ? CrossAxisAlignment.start : CrossAxisAlignment.end,
          label: labels.totalDueLabel,
          value: formatCurrency(fin.totalDue),
          valueColor: semantic.borrowerAccent,
        ),
      ],
    );

    return RepaintBoundary(
      child: AppGlassCard(
        padding: EdgeInsets.zero,
        borderColor: row.isPastEndDate
            ? colors.error.withValues(alpha: 0.4)
            : semantic.partyBorder(
                isBorrower: true,
                alpha: isActive ? 0.28 : 0.16,
              ),
        onTap: () => openPush(context, AppRoute.recordDetail(rec.id)),
        child: Padding(
          key: ValueKey('borrower_record_row_${rec.id}'),
          padding: const EdgeInsets.all(AppTokens.space12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          AppText.formatPartyAndTransactionId(
                            borrower.name,
                            rec.transactionId,
                          ),
                          style: theme.textTheme.titleSmall,
                        ),
                        const Gap(AppTokens.space4),
                        Wrap(
                          spacing: AppTokens.space6,
                          runSpacing: AppTokens.space4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            AppStatusBadge(isActive: isActive),
                            if (row.isPastEndDate)
                              AppBadge(
                                key: ValueKey(
                                  'borrower_record_overdue_${rec.id}',
                                ),
                                backgroundColor: colors.errorContainer,
                                foregroundColor: colors.error,
                                child: const Text(
                                  AppText.badgePastEndDateShort,
                                ),
                              ),
                            if (!isActive && row.openLinkedLenderCount > 0)
                              AppBadge(
                                key: ValueKey(
                                  'borrower_record_lender_open_${rec.id}',
                                ),
                                backgroundColor: semantic.amberContainer,
                                foregroundColor: semantic.amber,
                                child: const Text(AppText.badgeLenderOpen),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  if (!highScale) ...[
                    const Gap(AppTokens.space12),
                    dueColumn,
                  ],
                ],
              ),
              if (highScale) ...[
                const Gap(AppTokens.space8),
                dueColumn,
              ],
              if (row.linkedLenderSummary != null) ...[
                const Gap(AppTokens.space8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppTokens.space10,
                    vertical: AppTokens.space6,
                  ),
                  decoration: BoxDecoration(
                    color: semantic.amberContainer.withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(AppTokens.radius8),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        AppIcons.link,
                        size: AppTokens.iconSizeSmall,
                        color: semantic.amber,
                      ),
                      const Gap(AppTokens.space6),
                      Expanded(
                        child: Text(
                          AppText.formatLinkedLenderLine(
                            row.linkedLenderSummary!,
                          ),
                          key: ValueKey('borrower_record_linked_lender_${rec.id}'),
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: semantic.amber,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const Gap(AppTokens.space8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppTokens.space12,
                  vertical: AppTokens.space10,
                ),
                decoration: BoxDecoration(
                  color: colors.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(AppTokens.radius12),
                  border: Border.all(
                    color: colors.outlineVariant.withValues(alpha: 0.45),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: AppTokens.space12,
                      runSpacing: AppTokens.space4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              AppIcons.calendar,
                              size: AppTokens.iconSizeSmall,
                              color: colors.onSurfaceVariant,
                            ),
                            const Gap(AppTokens.space4),
                            Flexible(
                              child: Text(
                                formatDate(rec.startDate),
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: colors.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ],
                        ),
                        Text(
                          endSpanText,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: row.isPastEndDate
                                ? colors.error
                                : colors.onSurfaceVariant,
                          ),
                        ),
                        if (row.period != null)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                AppIcons.schedule,
                                size: AppTokens.iconSizeSmall,
                                color: colors.primary,
                              ),
                              const Gap(AppTokens.space4),
                              Flexible(
                                child: Text(
                                  AppText.formatLedgerPeriodSummary(
                                    row.period!,
                                  ),
                                  key: ValueKey(
                                    'borrower_record_period_${rec.id}',
                                  ),
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    color: colors.primary,
                                    fontFeatures: AppTokens.tabularFigures,
                                  ),
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                    const Gap(AppTokens.space6),
                    Wrap(
                      spacing: AppTokens.space16,
                      runSpacing: AppTokens.space4,
                      children: [
                        Text(
                          AppText.formatPrincipalSummary(row.totalPrincipal),
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: colors.onSurface,
                            fontFeatures: AppTokens.tabularFigures,
                          ),
                        ),
                        if (row.hasPaid)
                          Text(
                            AppText.formatPaidSummary(row.totalPaid),
                            key: ValueKey('borrower_record_paid_${rec.id}'),
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: semantic.green,
                              fontFeatures: AppTokens.tabularFigures,
                            ),
                          ),
                      ],
                    ),
                    const Gap(AppTokens.space4),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            AppText.formatRecordInterestSummary(
                              interestRateBp: rec.interestRate,
                              monthlyInterest: row.monthlyInterest,
                              interestLabel: labels.interestLabel,
                              totalInterest: fin.totalInterest,
                            ),
                            key: ValueKey('borrower_record_interest_${rec.id}'),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colors.onSurfaceVariant,
                              fontFeatures: AppTokens.tabularFigures,
                            ),
                          ),
                        ),
                        const Gap(AppTokens.space8),
                        Icon(
                          AppIcons.arrowForward,
                          size: AppTokens.iconSizeSmall,
                          color: colors.onSurfaceVariant,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (row.showRefundBanner) ...[
                const Gap(AppTokens.space8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppTokens.space12,
                    vertical: AppTokens.space6,
                  ),
                  decoration: BoxDecoration(
                    color: semantic.redContainer,
                    borderRadius: BorderRadius.circular(AppTokens.radius8),
                  ),
                  child: Text(
                    AppText.formatLabelAmount(
                      labels.refundBannerLabel,
                      fin.overpaymentAmount,
                    ),
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: semantic.red,
                    ),
                  ),
                ),
              ] else if (row.showFullySettledBanner) ...[
                const Gap(AppTokens.space8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppTokens.space12,
                    vertical: AppTokens.space6,
                  ),
                  decoration: BoxDecoration(
                    color: semantic.greenContainer,
                    borderRadius: BorderRadius.circular(AppTokens.radius8),
                  ),
                  child: Text(
                    AppText.bannerFullySettled,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: semantic.green,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
