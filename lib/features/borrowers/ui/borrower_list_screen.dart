import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../../../core/data/providers/repository_providers.dart';
import '../../../core/domain/party.dart';
import '../../../core/domain/photo_store.dart';
import '../../../core/navigation/app_route.dart';
import '../../../core/navigation/navigation_helpers.dart';
import '../../../core/ui/app_text.dart';
import '../../../core/ui/app_ui.dart';
import '../../../core/ui/lazy_photo_thumbnail.dart';
import 'add_edit_borrower_dialog.dart';

/// Borrowers list pane (or full screen in Compact/Medium) (§Step 5, D30–D33).
class BorrowerListScreen extends ConsumerStatefulWidget {
  final String? selectedBorrowerId;

  const BorrowerListScreen({
    super.key,
    this.selectedBorrowerId,
  });

  @override
  ConsumerState<BorrowerListScreen> createState() => _BorrowerListScreenState();
}

class _BorrowerListScreenState extends ConsumerState<BorrowerListScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final borrowersAsync = ref.watch(borrowersProvider);
    final photoStore = ref.watch(photoStoreProvider);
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
                  key: const Key('borrower_search_field'),
                  controller: _searchController,
                  placeholder: const Text('Search borrowers or CUST ID'),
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
                key: const Key('borrowers_new_btn'),
                size: ShadButtonSize.sm,
                leading: const Icon(AppIcons.add, size: 16),
                onPressed: () => AddEditBorrowerDialog.show(context),
                child: const Text('New'),
              ),
            ],
          ),
        ),
        Divider(height: 1, thickness: 1, color: theme.colorScheme.border),
        Expanded(
          child: borrowersAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (err, _) => Center(child: Text(err.toString())),
            data: (borrowers) {
              final query = _searchQuery.trim().toLowerCase();
              final filtered = borrowers.where((b) {
                if (query.isEmpty) return true;
                return b.name.toLowerCase().contains(query) ||
                    b.displayId.toLowerCase().contains(query) ||
                    b.phone.toLowerCase().contains(query);
              }).toList();

              if (filtered.isEmpty) {
                return const Center(child: Text(AppText.emptyBorrowers));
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
                  final b = filtered[index];
                  final isSelected = b.id == widget.selectedBorrowerId;

                  return AppListTile(
                    key: ValueKey('borrower_row_${b.id}'),
                    selected: isSelected,
                    leading: BorrowerThumbnailAvatar(
                      borrower: b,
                      photoStore: photoStore,
                    ),
                    title: Text(b.name),
                    subtitle: Text(
                      b.phone.trim().isEmpty
                          ? b.displayId
                          : '${b.displayId} · ${b.phone}',
                    ),
                    trailing: ShadTooltip(
                      builder: (_) => const Text('Edit Borrower'),
                      child: ShadIconButton.ghost(
                        key: ValueKey('borrower_edit_${b.id}'),
                        icon: const Icon(AppIcons.edit, size: 18),
                        onPressed: () =>
                            AddEditBorrowerDialog.show(context, borrower: b),
                      ),
                    ),
                    onTap: () =>
                        openDetail(context, AppRoute.borrowerDetail(b.id)),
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

/// Renders only the 256 px thumbnail from `images/thumbs/` (never the full image)
/// with an initials circle fallback (§4.3, D30–D33).
class BorrowerThumbnailAvatar extends StatelessWidget {
  final Borrower borrower;
  final PhotoStore photoStore;
  final double radius;

  const BorrowerThumbnailAvatar({
    super.key,
    required this.borrower,
    required this.photoStore,
    this.radius = 22,
  });

  @override
  Widget build(BuildContext context) {
    final trimmed = borrower.name.trim();
    final initial = trimmed.isNotEmpty ? trimmed[0].toUpperCase() : 'B';
    final path = borrower.photoFile;

    final initialsFallback = AppCircleAvatar(
      key: ValueKey('borrower_initials_${borrower.id}'),
      radius: radius,
      child: Text(initial),
    );

    if (path != null && path.isNotEmpty) {
      final diameter = radius * 2;
      return LazyPhotoThumbnail(
        relativePath: path,
        photoStore: photoStore,
        width: diameter,
        height: diameter,
        isCircular: true,
        imageKey: ValueKey('borrower_thumb_${borrower.id}'),
        placeholder: initialsFallback,
      );
    }

    return initialsFallback;
  }
}
