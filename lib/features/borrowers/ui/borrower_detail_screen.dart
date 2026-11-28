import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart';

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
import '../../../core/ui/app_text.dart';
import '../../../core/ui/app_ui.dart';
import '../../../core/ui/pdf_export_helper.dart';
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
      builder: (dialogCtx) => AlertDialog(
        title: const Text(AppText.actionDeleteBorrower),
        content: Text(
          AppText.formatConfirmDeleteParty(borrower.name, borrower.displayId),
        ),
        actions: [
          GhostButton(
            key: const Key('delete_party_cancel_btn'),
            onPressed: () => closeAppModal<bool>(dialogCtx, false),
            child: const Text(AppText.actionCancel),
          ),
          DestructiveButton(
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
        builder: (dialogCtx) => AlertDialog(
          title: const Text('Cannot delete borrower'),
          content: Text(AppText.formatBorrowerHasRecords(e.recordCount)),
          actions: [
            PrimaryButton(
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
        builder: (dialogCtx) => AlertDialog(
          title: const Text('Error'),
          content: Text(e.toString()),
          actions: [
            PrimaryButton(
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
    return Builder(
      builder: (btnCtx) => IconButton.ghost(
        key: const Key('borrower_detail_overflow_btn'),
        icon: const Icon(AppIcons.moreVert),
        onPressed: () {
          showDropdown(
            context: btnCtx,
            builder: (_) => DropdownMenu(
              children: [
                MenuButton(
                  key: const Key('borrower_detail_export_pdf_menu_item'),
                  onPressed: (_) {
                    if (!_isExportingPdf) {
                      _exportStatementPdf(context, borrower, records);
                    }
                  },
                  child: const Text(AppText.exportStatementPdf),
                ),
                MenuButton(
                  key: const Key('borrower_detail_delete_menu_item'),
                  onPressed: (_) =>
                      _handleDeleteBorrower(context, ref, borrower),
                  child: const Text(AppText.actionDeleteBorrower),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final borrowerAsync = ref.watch(borrowerByIdProvider(widget.borrowerId));
    final recordsAsync = ref.watch(recordsByBorrowerProvider(widget.borrowerId));
    final photoStore = ref.watch(photoStoreProvider);
    final today = ref.watch(todayProvider);
    final theme = Theme.of(context);

    final borrower = borrowerAsync.asData?.value;
    final allPartyRecords = List<LedgerRecord>.from(
      (recordsAsync.asData?.value ?? const <LedgerRecord>[])
          .where((r) => r.type == RecordType.borrower),
    )..sort((a, b) {
        final cmp = b.startDate.compareTo(a.startDate);
        if (cmp != 0) return cmp;
        return parseNumericSequenceFromId(b.transactionId)
            .compareTo(parseNumericSequenceFromId(a.transactionId));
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
      int activeTotalDuePaise = 0;
      for (final r in records) {
        if (r.status.isActive) {
          activeCount++;
          activePrincipalPaise += r.principalAmount.paise;
          activeTotalDuePaise +=
              calculateRecordFinancials(r, today).totalDue.paise;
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
                  if (hasFullPhoto)
                    ClipOval(
                      key: ValueKey('borrower_detail_photo_${borrower.id}'),
                      child: Image.file(
                        fullFile,
                        width: 80,
                        height: 80,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => BorrowerThumbnailAvatar(
                          borrower: borrower,
                          photoStore: photoStore,
                          radius: 40,
                        ),
                      ),
                    )
                  else
                    BorrowerThumbnailAvatar(
                      borrower: borrower,
                      photoStore: photoStore,
                      radius: 40,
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
                              style: theme.typography.x2Large.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              borrower.displayId,
                              style: theme.typography.small.copyWith(
                                color: theme.colorScheme.mutedForeground,
                              ),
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
                            PrimaryButton(
                              key: ValueKey(
                                'borrower_detail_edit_${borrower.id}',
                              ),
                              size: ButtonSize.small,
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
              const Gap(AppTokens.space16),

              Card(
                filled: true,
                fillColor: theme.colorScheme.muted,
                borderColor: theme.colorScheme.border,
                padding: const EdgeInsets.all(AppTokens.space12),
                child: Wrap(
                  spacing: AppTokens.space16,
                  runSpacing: AppTokens.space4,
                  children: [
                    Text('Active records: $activeCount'),
                    Text(
                      'Principal lent: ${formatCurrency(Money(activePrincipalPaise))}',
                    ),
                    Text(
                      'Total due today: ${formatCurrency(Money(activeTotalDuePaise))}',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
              const Gap(AppTokens.space16),

              Text(
                'Records (${records.length})',
                style: theme.typography.base.copyWith(
                  fontWeight: FontWeight.w600,
                ),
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
                      final isActive = rec.status == RecordStatus.active;
                      return Card(
                        filled: true,
                        fillColor: theme.colorScheme.card,
                        borderColor: theme.colorScheme.border,
                        padding: EdgeInsets.zero,
                        child: AppListTile(
                          key: ValueKey('borrower_record_row_${rec.id}'),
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
                                const OutlineBadge(child: Text('Active'))
                              else
                                const SecondaryBadge(child: Text('Settled')),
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
      headers: [
        AppBar(
          leading: const [AppBackButton()],
          title: const Text('Borrower Detail'),
          trailing: [
            if (borrower != null)
              _buildOverflow(context, ref, borrower, allPartyRecords),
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
}
