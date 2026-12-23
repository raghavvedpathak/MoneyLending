import 'package:flutter/material.dart';

import '../../domain/enums.dart';
import '../../domain/party_option.dart';
import '../app_text.dart';
import '../app_ui.dart';

/// Shared searchable party picker widget used by [BorrowerPicker] and [LenderPicker]
/// in `core/ui/party/` (Step 6, D63, D82).
///
/// Imports zero state, data, or feature code: all rows, search changes, and "+ New"
/// dialog callbacks are supplied by the caller.
class PartyPickerField extends StatefulWidget {
  final String label;
  final String? selectPrompt;
  final String searchHint;
  final String emptyText;
  final String newActionLabel;
  final List<PartyOption> options;
  final String? selectedId;
  final String searchQuery;
  final ValueChanged<String> onSearchChanged;
  final ValueChanged<PartyOption?> onSelected;
  final VoidCallback? onCreateNew;
  final String? errorText;
  final Key? searchFieldKey;
  final Key? newButtonKey;
  final Key? selectorKey;

  const PartyPickerField({
    super.key,
    required this.label,
    this.selectPrompt,
    required this.searchHint,
    required this.emptyText,
    required this.newActionLabel,
    required this.options,
    required this.selectedId,
    required this.searchQuery,
    required this.onSearchChanged,
    required this.onSelected,
    this.onCreateNew,
    this.errorText,
    this.searchFieldKey,
    this.newButtonKey,
    this.selectorKey,
  });

  @override
  State<PartyPickerField> createState() => _PartyPickerFieldState();
}

class _PartyPickerFieldState extends State<PartyPickerField> {
  late final TextEditingController _searchController;
  bool _isExpanded = false;
  bool _syncingSearchController = false;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(text: widget.searchQuery);
    _isExpanded = widget.selectedId == null;
  }

  @override
  void didUpdateWidget(covariant PartyPickerField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.searchQuery != oldWidget.searchQuery &&
        widget.searchQuery != _searchController.text) {
      _syncingSearchController = true;
      try {
        _searchController.text = widget.searchQuery;
      } finally {
        _syncingSearchController = false;
      }
    }
    if (widget.selectedId != null && oldWidget.selectedId != widget.selectedId) {
      _isExpanded = false;
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  PartyOption? _findSelected() {
    final id = widget.selectedId;
    if (id == null || id.isEmpty) return null;
    for (final opt in widget.options) {
      if (opt.id == id) return opt;
    }
    return null;
  }

  List<PartyOption> _filteredOptions() {
    final q = widget.searchQuery.trim().toLowerCase();
    if (q.isEmpty) return widget.options;
    return widget.options.where((o) {
      return o.name.toLowerCase().contains(q) ||
          o.displayId.toLowerCase().contains(q) ||
          o.subtitle.toLowerCase().contains(q);
    }).toList();
  }

  String _initialsOf(String name) {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return AppText.emptyValueDash;
    if (parts.length == 1) {
      return parts.first.substring(0, 1).toUpperCase();
    }
    return '${parts.first.substring(0, 1)}${parts.last.substring(0, 1)}'
        .toUpperCase();
  }

  String _metaLine(PartyOption opt) {
    final parts = <String>[opt.displayId];
    if (opt.lenderType != null) {
      parts.add(
        opt.lenderType == LenderType.institution
            ? AppText.lenderTypeInstitution
            : AppText.lenderTypeIndividual,
      );
    }
    if (opt.subtitle.trim().isNotEmpty) {
      parts.add(opt.subtitle.trim());
    }
    return parts.join(' · ');
  }

  Widget _buildAvatar(
    BuildContext context,
    PartyOption opt, {
    required bool isSelected,
  }) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final semantic = context.appColors;
    final isBorrower = opt.partyType == PartyType.borrower;
    final bg = isSelected
        ? colors.primary
        : semantic.partyContainer(isBorrower: isBorrower);
    final fg = isSelected
        ? colors.onPrimary
        : semantic.partyAccent(isBorrower: isBorrower);

    if (opt.lenderType == LenderType.institution) {
      return CircleAvatar(
        radius: AppTokens.space20 - AppTokens.space2,
        backgroundColor: bg,
        foregroundColor: fg,
        child: const Icon(
          AppIcons.lenders,
          size: AppTokens.iconSizeSmall,
        ),
      );
    }
    return CircleAvatar(
      radius: AppTokens.space20 - AppTokens.space2,
      backgroundColor: bg,
      foregroundColor: fg,
      child: Text(
        _initialsOf(opt.name),
        style: theme.textTheme.labelMedium?.copyWith(color: fg),
      ),
    );
  }

  Widget _buildOptionTile(BuildContext context, PartyOption opt) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isSelected = opt.id == widget.selectedId;

    return Material(
      color: isSelected
          ? colors.primaryContainer.withValues(alpha: 0.45)
          : colors.surfaceContainerLowest,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTokens.radius12),
        side: BorderSide(
          color: isSelected
              ? colors.primary
              : colors.outlineVariant.withValues(alpha: 0.8),
        ),
      ),
      child: InkWell(
        key: ValueKey('party_option_${opt.id}'),
        borderRadius: BorderRadius.circular(AppTokens.radius12),
        onTap: () {
          widget.onSelected(opt);
          setState(() => _isExpanded = false);
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppTokens.space12,
            vertical: AppTokens.space10,
          ),
          child: Row(
            children: [
              _buildAvatar(context, opt, isSelected: isSelected),
              const Gap(AppTokens.space12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      opt.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall,
                    ),
                    const Gap(AppTokens.space2),
                    Text(
                      _metaLine(opt),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              if (opt.activeRecordCount > 0) ...[
                const Gap(AppTokens.space8),
                AppBadge.secondary(
                  child: Text(
                    AppText.formatActiveCountShort(opt.activeRecordCount),
                  ),
                ),
              ],
              if (isSelected) ...[
                const Gap(AppTokens.space8),
                Icon(
                  AppIcons.check,
                  size: AppTokens.iconSizeSmall,
                  color: colors.primary,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final selected = _findSelected();
    final filtered = _filteredOptions();
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final hasError = widget.errorText != null && widget.errorText!.isNotEmpty;
    final hasQuery = widget.searchQuery.trim().isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: AppTokens.space8,
          runSpacing: AppTokens.space8,
          crossAxisAlignment: WrapCrossAlignment.center,
          alignment: WrapAlignment.spaceBetween,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  widget.label,
                  style: theme.textTheme.labelMedium,
                ),
                if (widget.options.isNotEmpty) ...[
                  const Gap(AppTokens.space8),
                  Text(
                    AppText.formatPartyOptionCount(
                      filtered.length,
                      widget.options.length,
                    ),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
            if (widget.onCreateNew != null)
              AppButton.tonal(
                key: widget.newButtonKey ?? const Key('party_picker_new_btn'),
                size: AppButtonSize.sm,
                leading: const Icon(
                  AppIcons.add,
                  size: AppTokens.iconSizeSmall,
                ),
                onPressed: widget.onCreateNew,
                child: Text(
                  widget.newActionLabel,
                  softWrap: true,
                  textAlign: TextAlign.center,
                ),
              ),
          ],
        ),
        const Gap(AppTokens.space8),
        AppFormField(
          errorText: widget.errorText,
          child: Material(
            color: selected != null
                ? colors.primaryContainer.withValues(alpha: 0.35)
                : colors.surfaceContainerLow,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppTokens.radius12),
              side: BorderSide(
                color: hasError
                    ? colors.error
                    : (selected != null
                        ? colors.primary.withValues(alpha: 0.55)
                        : colors.outline),
              ),
            ),
            child: InkWell(
              key: widget.selectorKey ?? const Key('party_picker_selector'),
              borderRadius: BorderRadius.circular(AppTokens.radius12),
              onTap: () => setState(() => _isExpanded = !_isExpanded),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppTokens.space12,
                  vertical: AppTokens.space12,
                ),
                child: Row(
                  children: [
                    if (selected != null)
                      _buildAvatar(context, selected, isSelected: true)
                    else
                      AppIconBadge(
                        icon: AppIcons.person,
                        size: AppTokens.space32,
                        backgroundColor: colors.surfaceContainer,
                        foregroundColor: colors.onSurfaceVariant,
                      ),
                    const Gap(AppTokens.space12),
                    Expanded(
                      child: selected != null
                          ? Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  selected.name,
                                  style: theme.textTheme.titleSmall,
                                ),
                                Text(
                                  selected.activeRecordCount > 0
                                      ? '${_metaLine(selected)} · ${AppText.formatActiveCountShort(selected.activeRecordCount)}'
                                      : _metaLine(selected),
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: colors.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            )
                          : Text(
                              widget.selectPrompt ?? widget.searchHint,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                    ),
                    const Gap(AppTokens.space8),
                    AppBadge(
                      backgroundColor: colors.surfaceContainerLowest,
                      foregroundColor: colors.primary,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _isExpanded
                                ? AppText.actionHide
                                : (selected != null
                                    ? AppText.actionChange
                                    : AppText.actionSelect),
                          ),
                          const Gap(AppTokens.space2),
                          Icon(
                            _isExpanded
                                ? AppIcons.close
                                : AppIcons.chevronDown,
                            size: AppTokens.iconSizeSmall,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (_isExpanded) ...[
          const Gap(AppTokens.space8),
          AppGlassCard(
            tonal: true,
            padding: const EdgeInsets.all(AppTokens.space10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (widget.options.isNotEmpty || hasQuery) ...[
                  AppTextField(
                    key: widget.searchFieldKey ??
                        const Key('party_picker_search'),
                    controller: _searchController,
                    hintText: widget.searchHint,
                    isLastField: true,
                    leading: const Icon(
                      AppIcons.search,
                      size: AppTokens.iconSizeSmall,
                    ),
                    trailing: hasQuery
                        ? ExcludeFocus(
                            child: AppIconButton.ghost(
                              width: AppTokens.space32,
                              height: AppTokens.space32,
                              padding: EdgeInsets.zero,
                              icon: const Icon(
                                AppIcons.close,
                                size: AppTokens.iconSizeSmall,
                              ),
                              onPressed: () {
                                _searchController.clear();
                                widget.onSearchChanged('');
                              },
                            ),
                          )
                        : null,
                    onChanged: (v) {
                      if (_syncingSearchController) return;
                      widget.onSearchChanged(v);
                    },
                  ),
                  const Gap(AppTokens.space8),
                ],
                if (filtered.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppTokens.space12,
                      vertical: AppTokens.space12,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          hasQuery
                              ? AppText.pickerNoMatchingParties
                              : widget.emptyText,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                        if (widget.onCreateNew != null && hasQuery) ...[
                          const Gap(AppTokens.space8),
                          AppButton.tonal(
                            size: AppButtonSize.sm,
                            leading: const Icon(
                              AppIcons.add,
                              size: AppTokens.iconSizeSmall,
                            ),
                            onPressed: widget.onCreateNew,
                            child: const Text(AppText.actionCreateNew),
                          ),
                        ],
                      ],
                    ),
                  )
                else if (filtered.length <= 4)
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var i = 0; i < filtered.length; i++) ...[
                        if (i > 0) const Gap(AppTokens.space6),
                        _buildOptionTile(context, filtered[i]),
                      ],
                    ],
                  )
                else
                  ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxHeight: AppTokens.space48 * 5 + AppTokens.space16,
                    ),
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: filtered.length,
                      separatorBuilder: (_, _) => const Gap(AppTokens.space6),
                      itemBuilder: (context, index) =>
                          _buildOptionTile(context, filtered[index]),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
