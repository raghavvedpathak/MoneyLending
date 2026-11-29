import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../../../core/data/providers/repository_providers.dart';
import '../../../core/domain/enums.dart';
import '../../../core/navigation/app_route.dart';
import '../../../core/navigation/navigation_helpers.dart';
import '../../../core/ui/app_text.dart';
import '../../../core/ui/app_ui.dart';
import 'add_edit_lender_dialog.dart';

/// Lenders list segment inside Borrowers & Lenders tab (§Step 5, v1-37 tab 2).
class LenderListScreen extends ConsumerStatefulWidget {
  final String? selectedLenderId;

  const LenderListScreen({
    super.key,
    this.selectedLenderId,
  });

  @override
  ConsumerState<LenderListScreen> createState() => _LenderListScreenState();
}

class _LenderListScreenState extends ConsumerState<LenderListScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final lendersAsync = ref.watch(lendersProvider);
    final theme = ShadTheme.of(context);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppTokens.space12,
            AppTokens.space8,
            AppTokens.space12,
            AppTokens.space8,
          ),
          child: Row(
            children: [
              Expanded(
                child: ShadInput(
                  key: const Key('lender_search_field'),
                  controller: _searchController,
                  placeholder: const Text('Search lenders or LEND ID'),
                  leading: const Icon(
                    AppIcons.search,
                    size: AppTokens.iconSizeSmall,
                  ),
                  trailing: _searchQuery.isNotEmpty
                      ? ExcludeFocus(
                          child: ShadIconButton.ghost(
                            width: 28,
                            height: 28,
                            padding: EdgeInsets.zero,
                            icon: const Icon(AppIcons.close, size: 16),
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _searchQuery = '');
                            },
                          ),
                        )
                      : null,
                  onChanged: (value) => setState(() => _searchQuery = value),
                ),
              ),
              const Gap(AppTokens.space8),
              ShadButton(
                key: const Key('lenders_new_btn'),
                size: ShadButtonSize.sm,
                leading: const Icon(AppIcons.add, size: 16),
                onPressed: () => AddEditLenderDialog.show(context),
                child: const Text('New'),
              ),
            ],
          ),
        ),
        Divider(height: 1, thickness: 1, color: theme.colorScheme.border),
        Expanded(
          child: lendersAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (err, _) => Center(child: Text(err.toString())),
            data: (lenders) {
              final query = _searchQuery.trim().toLowerCase();
              final filtered = lenders.where((l) {
                if (query.isEmpty) return true;
                return l.name.toLowerCase().contains(query) ||
                    l.displayId.toLowerCase().contains(query) ||
                    l.phone.toLowerCase().contains(query) ||
                    (l.institutionDetails?.toLowerCase().contains(query) ??
                        false);
              }).toList();

              if (filtered.isEmpty) {
                return const Center(child: Text(AppText.emptyLenders));
              }

              return ListView.separated(
                padding: EdgeInsets.only(
                  bottom:
                      MediaQuery.paddingOf(context).bottom + AppTokens.space16,
                ),
                itemCount: filtered.length,
                separatorBuilder: (_, _) => Divider(
                  height: 1,
                  thickness: 1,
                  color: theme.colorScheme.border,
                ),
                itemBuilder: (context, index) {
                  final l = filtered[index];
                  final isSelected = l.id == widget.selectedLenderId;
                  final typeLabel = l.lenderType == LenderType.institution
                      ? 'Institution'
                      : 'Individual';

                  return AppListTile(
                    key: ValueKey('lender_row_${l.id}'),
                    selected: isSelected,
                    leading: AppCircleAvatar(
                      child: Icon(
                        l.lenderType == LenderType.institution
                            ? AppIcons.lenders
                            : AppIcons.person,
                      ),
                    ),
                    title: Wrap(
                      spacing: AppTokens.space8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(l.name),
                        ShadBadge.secondary(
                          key: ValueKey('lender_type_badge_${l.id}'),
                          child: Text(typeLabel),
                        ),
                      ],
                    ),
                    subtitle: Text(
                      l.phone.trim().isEmpty
                          ? l.displayId
                          : '${l.displayId} · ${l.phone}',
                    ),
                    trailing: ShadTooltip(
                      builder: (_) => const Text('Edit Lender'),
                      child: ShadIconButton.ghost(
                        key: ValueKey('lender_edit_${l.id}'),
                        icon: const Icon(AppIcons.edit, size: 18),
                        onPressed: () =>
                            AddEditLenderDialog.show(context, lender: l),
                      ),
                    ),
                    onTap: () =>
                        openDetail(context, AppRoute.lenderDetail(l.id)),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}
