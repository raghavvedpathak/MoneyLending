import 'package:flutter/material.dart';

import '../../domain/party_option.dart';
import '../app_text.dart';
import 'party_picker_base.dart';

/// Searchable borrower selector receiving [PartyOption] rows and callbacks (Step 6, D63).
/// Displays `+ New borrower` and selects the newly created borrower when returned.
class BorrowerPicker extends StatelessWidget {
  final List<PartyOption> borrowers;
  final String? selectedBorrowerId;
  final String searchQuery;
  final ValueChanged<String> onSearchChanged;
  final ValueChanged<PartyOption?> onSelected;
  final VoidCallback? onCreateNewBorrower;
  final String? errorText;

  const BorrowerPicker({
    super.key,
    required this.borrowers,
    required this.selectedBorrowerId,
    required this.searchQuery,
    required this.onSearchChanged,
    required this.onSelected,
    this.onCreateNewBorrower,
    this.errorText,
  });

  @override
  Widget build(BuildContext context) {
    return PartyPickerField(
      label: AppText.pickerBorrowerLabel,
      selectPrompt: AppText.pickerSelectBorrowerPrompt,
      searchHint: AppText.pickerBorrowerSearchHint,
      emptyText: AppText.emptyBorrowers,
      newActionLabel: AppText.actionNewBorrower,
      options: borrowers,
      selectedId: selectedBorrowerId,
      searchQuery: searchQuery,
      onSearchChanged: onSearchChanged,
      onSelected: onSelected,
      onCreateNew: onCreateNewBorrower,
      errorText: errorText,
      searchFieldKey: const Key('borrower_picker_search'),
      newButtonKey: const Key('picker_new_borrower_btn'),
      selectorKey: const Key('borrower_picker_selector'),
    );
  }
}
