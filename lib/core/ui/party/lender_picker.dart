import 'package:flutter/material.dart';

import '../../domain/party_option.dart';
import '../app_text.dart';
import 'party_picker_base.dart';

/// Searchable lender selector receiving [PartyOption] rows and callbacks (Step 6, D63).
/// Displays `+ New lender` and selects the newly created lender when returned.
class LenderPicker extends StatelessWidget {
  final List<PartyOption> lenders;
  final String? selectedLenderId;
  final String searchQuery;
  final ValueChanged<String> onSearchChanged;
  final ValueChanged<PartyOption?> onSelected;
  final VoidCallback? onCreateNewLender;
  final String? errorText;

  const LenderPicker({
    super.key,
    required this.lenders,
    required this.selectedLenderId,
    required this.searchQuery,
    required this.onSearchChanged,
    required this.onSelected,
    this.onCreateNewLender,
    this.errorText,
  });

  @override
  Widget build(BuildContext context) {
    return PartyPickerField(
      label: AppText.pickerLenderLabel,
      selectPrompt: AppText.pickerSelectLenderPrompt,
      searchHint: AppText.pickerLenderSearchHint,
      emptyText: AppText.emptyLenders,
      newActionLabel: AppText.actionNewLender,
      options: lenders,
      selectedId: selectedLenderId,
      searchQuery: searchQuery,
      onSearchChanged: onSearchChanged,
      onSelected: onSelected,
      onCreateNew: onCreateNewLender,
      errorText: errorText,
      searchFieldKey: const Key('lender_picker_search'),
      newButtonKey: const Key('picker_new_lender_btn'),
      selectorKey: const Key('lender_picker_selector'),
    );
  }
}
