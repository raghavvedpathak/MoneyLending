import 'package:shadcn_flutter/shadcn_flutter.dart'
    show MaterialPageRoute, Navigator;

import '../core/domain/party_option.dart';
import '../core/navigation/entry_callbacks.dart';
import '../features/borrowers/ui/add_edit_borrower_dialog.dart';
import '../features/lenders/ui/add_edit_lender_dialog.dart';
import '../features/record_entry/ui/add_edit_record_sheet.dart';
import '../features/settings/ui/item_rates_screen.dart';
import 'platform_services.dart';

bool _launchersRegistered = false;

/// Wires app-wide entry modal callbacks inside `lib/app/` so `core/` and isolated
/// feature modules can launch record entry, borrower/lender creation dialogs, and
/// item market rates without cross-feature imports.
void ensureAppLaunchersRegistered() {
  ensurePlatformServicesRegistered();
  if (_launchersRegistered) return;
  _launchersRegistered = true;

  AppEntryCallbacks.openRecordSheet = (context, {recordId, initialType}) =>
      AddEditRecordBottomSheet.show(
        context,
        recordId: recordId,
        initialType: initialType,
      );

  AppEntryCallbacks.createBorrower = (context) async {
    final created = await AddEditBorrowerDialog.show(context);
    if (created == null) return null;
    return PartyOption(
      id: created.id,
      displayId: created.displayId,
      name: created.name,
      partyType: PartyType.borrower,
      subtitle: created.phone,
      activeRecordCount: 0,
    );
  };

  AppEntryCallbacks.createLender = (context) async {
    final created = await AddEditLenderDialog.show(context);
    if (created == null) return null;
    return PartyOption(
      id: created.id,
      displayId: created.displayId,
      name: created.name,
      partyType: PartyType.lender,
      lenderType: created.lenderType,
      subtitle: created.phone,
      activeRecordCount: 0,
    );
  };

  AppEntryCallbacks.openItemRates = (context) =>
      Navigator.of(context).push<void>(
        MaterialPageRoute(builder: (_) => const ItemRatesScreen()),
      );
}
