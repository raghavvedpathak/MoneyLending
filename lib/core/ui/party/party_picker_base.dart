import 'package:shadcn_flutter/shadcn_flutter.dart';

import '../../domain/enums.dart';
import '../../domain/party_option.dart';
import '../app_ui.dart';

/// Shared searchable party picker widget used by [BorrowerPicker] and [LenderPicker]
/// in `core/ui/party/` (§Step 6).
///
/// Imports zero state, data, or feature code: all rows, search changes, and "+ New"
/// dialog callbacks are supplied by the caller.
class PartyPickerField extends StatefulWidget {
  final String label;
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

  @override
  Widget build(BuildContext context) {
    final selected = _findSelected();
    final filtered = _filteredOptions();
    final theme = Theme.of(context);
    final hasError = widget.errorText != null && widget.errorText!.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: AppTokens.space8,
          runSpacing: AppTokens.space8,
          crossAxisAlignment: WrapCrossAlignment.center,
          alignment: WrapAlignment.spaceBetween,
          children: [
            Text(
              widget.label,
              style: theme.typography.small.copyWith(
                fontWeight: FontWeight.w500,
              ),
            ),
            if (widget.onCreateNew != null)
              OutlineButton(
                key: widget.newButtonKey ?? const Key('party_picker_new_btn'),
                size: ButtonSize.small,
                onPressed: widget.onCreateNew,
                child: Text(widget.newActionLabel),
              ),
          ],
        ),
        const Gap(AppTokens.space8),
        AppFormField(
          errorText: widget.errorText,
          child: Clickable(
            key: widget.selectorKey ?? const Key('party_picker_selector'),
            mouseCursor: const WidgetStatePropertyAll(SystemMouseCursors.click),
            onPressed: () => setState(() => _isExpanded = !_isExpanded),
            decoration: WidgetStatePropertyAll(
              BoxDecoration(
                color: theme.colorScheme.card,
                borderRadius: BorderRadius.circular(AppTokens.radius12),
                border: Border.all(
                  color: hasError
                      ? AppTokens.semanticRed
                      : theme.colorScheme.input,
                ),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppTokens.space12,
                vertical: AppTokens.space12,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: selected != null
                        ? Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                selected.name,
                                style: theme.typography.base.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                _subtitleLine(selected),
                                style: theme.typography.xSmall.copyWith(
                                  color: theme.colorScheme.mutedForeground,
                                ),
                              ),
                            ],
                          )
                        : Text(
                            widget.searchHint,
                            style: theme.typography.small.copyWith(
                              color: theme.colorScheme.mutedForeground,
                            ),
                          ),
                  ),
                  const Gap(AppTokens.space8),
                  Text(
                    _isExpanded
                        ? 'Hide'
                        : (selected != null ? 'Change' : 'Browse'),
                    style: theme.typography.small.copyWith(
                      color: theme.colorScheme.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (_isExpanded) ...[
          const Gap(AppTokens.space8),
          Card(
            filled: true,
            fillColor: theme.colorScheme.card,
            borderColor: theme.colorScheme.border,
            padding: const EdgeInsets.all(AppTokens.space8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  key: widget.searchFieldKey ??
                      const Key('party_picker_search'),
                  controller: _searchController,
                  hintText: widget.searchHint,
                  skipInputFeatureFocusTraversal: true,
                  features: [
                    const InputFeature.leading(
                      Icon(AppIcons.search, size: AppTokens.iconSizeSmall),
                      skipFocusTraversal: true,
                    ),
                    if (widget.searchQuery.isNotEmpty)
                      InputFeature.trailing(
                        IconButton.ghost(
                          density: ButtonDensity.iconDense,
                          icon: const Icon(AppIcons.close, size: 16),
                          onPressed: () {
                            _searchController.clear();
                            widget.onSearchChanged('');
                          },
                        ),
                      ),
                  ],
                  onChanged: (v) {
                    if (_syncingSearchController) return;
                    widget.onSearchChanged(v);
                  },
                ),
                const Gap(AppTokens.space8),
                if (filtered.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(AppTokens.space12),
                    child: Text(
                      widget.emptyText,
                      textAlign: TextAlign.center,
                      style: theme.typography.small.copyWith(
                        color: theme.colorScheme.mutedForeground,
                      ),
                    ),
                  )
                else
                  SizedBox(
                    height: filtered.length == 1 ? 84.0 : 180.0,
                    child: ListView.builder(
                      itemCount: filtered.length,
                      itemBuilder: (context, index) {
                        final opt = filtered[index];
                        final isSelected = opt.id == widget.selectedId;
                        return AppListTile(
                          key: ValueKey('party_option_${opt.id}'),
                          selected: isSelected,
                          title: Text(opt.name),
                          subtitle: Text(_subtitleLine(opt)),
                          trailing: isSelected
                              ? const Icon(
                                  AppIcons.check,
                                  size: AppTokens.iconSizeSmall,
                                )
                              : null,
                          onTap: () {
                            widget.onSelected(opt);
                            setState(() => _isExpanded = false);
                          },
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  String _subtitleLine(PartyOption opt) {
    final parts = <String>[opt.displayId];
    if (opt.lenderType != null) {
      parts.add(
        opt.lenderType == LenderType.institution
            ? 'Institution'
            : 'Individual',
      );
    }
    if (opt.subtitle.trim().isNotEmpty) {
      parts.add(opt.subtitle.trim());
    }
    if (opt.activeRecordCount > 0) {
      parts.add('${opt.activeRecordCount} active');
    }
    return parts.join(' · ');
  }
}
