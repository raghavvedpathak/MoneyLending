import 'package:flutter/widgets.dart';

import '../domain/ledger_record.dart';
import '../domain/party_option.dart';
import '../domain/record_type.dart';

/// Shared application modal callbacks wired at app startup (lib/app/) so
/// core/ui and isolated features can open entry dialogs without cross-feature imports.
abstract final class AppEntryCallbacks {
  static Future<LedgerRecord?> Function(
    BuildContext context, {
    String? recordId,
    RecordType? initialType,
    String? initialPartyId,
  })? openRecordSheet;

  static Future<PartyOption?> Function(BuildContext context)? createBorrower;
  static Future<PartyOption?> Function(BuildContext context)? createLender;
  static Future<void> Function(BuildContext context)? openItemRates;
}
