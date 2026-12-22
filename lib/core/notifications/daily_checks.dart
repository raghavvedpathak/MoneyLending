import 'package:shared_preferences/shared_preferences.dart';

import '../domain/date_only.dart';
import '../domain/ledger_record.dart';
import '../domain/party.dart';
import '../domain/record_type.dart';
import '../domain/repositories.dart';
import '../engine/ledger_engine.dart';
import '../navigation/app_route.dart';
import '../platform/platform_interfaces.dart';
import '../ui/app_text.dart';

/// Persistence abstraction for cross-isolate notification throttle state (Step 11A/11B).
abstract interface class NotificationThrottleStore {
  Future<void> reload();
  Set<String> getKeys();
  String? getString(String key);
  Future<void> setString(String key, String value);
  Future<void> remove(String key);
}

/// `SharedPreferences`-backed throttle store (calls `reload()` for cross-isolate freshness).
class SharedPrefsThrottleStore implements NotificationThrottleStore {
  const SharedPrefsThrottleStore(this._prefs);

  final SharedPreferences _prefs;

  @override
  Future<void> reload() => _prefs.reload();

  @override
  Set<String> getKeys() => _prefs.getKeys();

  @override
  String? getString(String key) => _prefs.getString(key);

  @override
  Future<void> setString(String key, String value) =>
      _prefs.setString(key, value);

  @override
  Future<void> remove(String key) => _prefs.remove(key);
}

/// Summary returned by [runDailyChecks] for diagnostics and gate tests (Step 11, D80).
class DailyCheckSummary {
  const DailyCheckSummary({
    required this.overdueNotificationsPosted,
    required this.overdueGrouped,
    required this.clearedRecoveredKeys,
  });

  final int overdueNotificationsPosted;
  final bool overdueGrouped;
  final int clearedRecoveredKeys;
}

String throttleKey(String channelId, String recordId) =>
    'notified.$channelId.$recordId';

String encodeThrottleValue(DateOnly date, Iterable<String> reasons) {
  final sorted = reasons.toSet().toList()..sort();
  return '${date.toIsoDateString()}|${sorted.join(',')}';
}

({DateOnly date, Set<String> reasons})? decodeThrottleValue(String? raw) {
  if (raw == null || !raw.contains('|')) return null;
  final parts = raw.split('|');
  if (parts.length != 2) return null;
  try {
    final date = DateOnly.parse(parts[0].trim());
    final reasons = parts[1]
        .split(',')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toSet();
    return (date: date, reasons: reasons);
  } on Object {
    return null;
  }
}

/// Shared Step 11A / 11B daily check runner (D80).
///
/// Fetches `getAllActiveRecordsOnce()` ONCE and `getCurrentRatesOnce()` ONCE
/// (zero streams), evaluates merged activity + collateral overdue on
/// `moneylending_alerts` with 7-day throttling, cleans up recovered keys,
/// groups when > 3 candidates pass, and posts via [NotificationService].
Future<DailyCheckSummary> runDailyChecks({
  required RecordRepository recordRepository,
  required ItemRateRepository itemRateRepository,
  required SettingsRepository settingsRepository,
  required BorrowerRepository borrowerRepository,
  required LenderRepository lenderRepository,
  required NotificationService notificationService,
  required NotificationThrottleStore throttleStore,
  required DateOnly today,
}) async {
  await throttleStore.reload();

  // Single snapshot per run (FIX-OVERDUE-COLLATERAL-1)
  final activeRecords = await recordRepository.getAllActiveRecordsOnce();
  final currentRates = await itemRateRepository.getCurrentRatesOnce();
  final settings = await settingsRepository.getSettingsOnce();
  final showDetails = settings.notificationDetail;

  Map<String, Borrower> borrowersById = const {};
  Map<String, Lender> lendersById = const {};
  if (showDetails) {
    final borrowers = await borrowerRepository.getAllBorrowersOnce();
    final lenders = await lenderRepository.getAllLendersOnce();
    borrowersById = {for (final b in borrowers) b.id: b};
    lendersById = {for (final l in lenders) l.id: l};
  }

  String resolvePartyName(LedgerRecord rec) {
    if (rec.type == RecordType.borrower) {
      return borrowersById[rec.borrowerId]?.name ?? AppText.emptyValueDash;
    }
    return lendersById[rec.lenderId]?.name ?? AppText.emptyValueDash;
  }

  var clearedKeys = 0;

  // Channel: moneylending_alerts (merged overdue: Borrower + Lender records, D80, D101, D102)
  final pastEndOverdue = getPastEndDateOverdue(activeRecords, today);
  final collateralOverdue =
      computeCollateralOverdue(activeRecords, currentRates, today);
  final mergedOverdue = mergeOverdueRecords(
    pastEndOverdue,
    collateralOverdue,
    rates: currentRates,
  );
  final flaggedOverdueIds = {for (final o in mergedOverdue) o.record.id};

  // Clear recovered keys on moneylending_alerts
  const alertsPrefix = 'notified.${AppNotificationChannels.alerts}.';
  for (final key in throttleStore.getKeys().toList()) {
    if (!key.startsWith(alertsPrefix)) continue;
    final recId = key.substring(alertsPrefix.length);
    if (!flaggedOverdueIds.contains(recId)) {
      await throttleStore.remove(key);
      clearedKeys++;
    }
  }

  final overdueToNotify =
      <({LedgerRecord record, Set<String> reasons, Money totalDue})>[];
  for (final item in mergedOverdue) {
    final reasons = {for (final r in item.reasons) r.name};
    final prev = decodeThrottleValue(
      throttleStore.getString(
        throttleKey(AppNotificationChannels.alerts, item.record.id),
      ),
    );
    if (shouldNotify(
      reasons: reasons,
      previousReasons: prev?.reasons,
      lastNotifiedDate: prev?.date,
      today: today,
    )) {
      overdueToNotify.add((
        record: item.record,
        reasons: reasons,
        totalDue: item.totalDueToday,
      ));
    }
  }

  var overduePosted = 0;
  var overdueGrouped = false;
  if (overdueToNotify.length > 3) {
    overdueGrouped = true;
    await notificationService.post(
      AppNotificationChannels.alerts,
      AppNotificationIds.overdueGroupSummary,
      AppText.notifOverdueTitle,
      AppText.formatNotifOverdueCountsBody(overdueToNotify.length),
      AppRoute.reportsOverdue.path,
    );
    overduePosted = 1;
    for (final c in overdueToNotify) {
      await throttleStore.setString(
        throttleKey(AppNotificationChannels.alerts, c.record.id),
        encodeThrottleValue(today, c.reasons),
      );
    }
  } else {
    for (var i = 0; i < overdueToNotify.length; i++) {
      final c = overdueToNotify[i];
      final body = showDetails
          ? AppText.formatNotifOverdueDetailBody(
              partyName: resolvePartyName(c.record),
              transactionId: c.record.transactionId,
              totalDue: c.totalDue,
            )
          : AppText.formatNotifOverdueCountsBody(1);
      await notificationService.post(
        AppNotificationChannels.alerts,
        AppNotificationIds.overdueBase + i,
        AppText.notifOverdueTitle,
        body,
        AppRoute.reportsOverdue.path,
      );
      overduePosted++;
      await throttleStore.setString(
        throttleKey(AppNotificationChannels.alerts, c.record.id),
        encodeThrottleValue(today, c.reasons),
      );
    }
  }

  return DailyCheckSummary(
    overdueNotificationsPosted: overduePosted,
    overdueGrouped: overdueGrouped,
    clearedRecoveredKeys: clearedKeys,
  );
}
