import 'package:flutter_test/flutter_test.dart';
import 'package:money_lending/core/domain/app_settings.dart';
import 'package:money_lending/core/domain/date_only.dart';
import 'package:money_lending/core/domain/enums.dart';
import 'package:money_lending/core/domain/ledger_item.dart';
import 'package:money_lending/core/domain/ledger_record.dart';
import 'package:money_lending/core/domain/money.dart';
import 'package:money_lending/core/domain/party.dart';
import 'package:money_lending/core/domain/payment.dart';
import 'package:money_lending/core/domain/record_type.dart';
import 'package:money_lending/core/domain/repositories.dart';
import 'package:money_lending/core/domain/risk.dart';
import 'package:money_lending/core/notifications/daily_checks.dart';
import 'package:money_lending/core/platform/platform_interfaces.dart';
import 'package:money_lending/core/ui/app_text.dart';

class _InMemoryThrottleStore implements NotificationThrottleStore {
  final Map<String, String> _map = {};
  int reloadCalls = 0;

  @override
  Future<void> reload() async {
    reloadCalls++;
  }

  @override
  Set<String> getKeys() => _map.keys.toSet();

  @override
  String? getString(String key) => _map[key];

  @override
  Future<void> setString(String key, String value) async {
    _map[key] = value;
  }

  @override
  Future<void> remove(String key) async {
    _map.remove(key);
  }
}

class _SpyNotificationService implements NotificationService {
  final List<
      ({
        String channelId,
        int id,
        String title,
        String body,
        String routePayload,
      })> posted = [];

  @override
  Future<void> ensureChannels() async {}

  @override
  Future<bool> requestPermissionIfNeeded() async => true;

  @override
  Future<void> post(
    String channelId,
    int notificationId,
    String title,
    String body,
    String routePayload,
  ) async {
    posted.add((
      channelId: channelId,
      id: notificationId,
      title: title,
      body: body,
      routePayload: routePayload,
    ));
  }

  @override
  Future<void> cancel(int notificationId) async {}

  @override
  Future<String?> getInitialRoutePayload() async => null;

  @override
  void setRoutePayloadHandler(void Function(String payload)? handler) {}
}

class _SpyRecordRepository implements RecordRepository {
  List<LedgerRecord> activeRecords = [];
  int getAllActiveCalls = 0;
  int streamCalls = 0;

  @override
  Future<List<LedgerRecord>> getAllActiveRecordsOnce() async {
    getAllActiveCalls++;
    return activeRecords;
  }

  @override
  Stream<List<LedgerRecord>> watchAllActiveRecords() {
    streamCalls++;
    return const Stream.empty();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _SpyItemRateRepository implements ItemRateRepository {
  List<ItemRate> rates = [];
  int getCurrentRatesCalls = 0;
  int streamCalls = 0;

  @override
  Future<List<ItemRate>> getCurrentRatesOnce() async {
    getCurrentRatesCalls++;
    return rates;
  }

  @override
  Stream<List<ItemRate>> watchCurrentRates() {
    streamCalls++;
    return const Stream.empty();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _StubSettingsRepository implements SettingsRepository {
  AppSettings settings = const AppSettings.defaults();

  @override
  Future<AppSettings> getSettingsOnce() async => settings;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _StubBorrowerRepository implements BorrowerRepository {
  List<Borrower> borrowers = [];

  @override
  Future<List<Borrower>> getAllBorrowersOnce() async => borrowers;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _StubLenderRepository implements LenderRepository {
  List<Lender> lenders = [];

  @override
  Future<List<Lender>> getAllLendersOnce() async => lenders;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

LedgerRecord _makeBorrowerRecord({
  required String id,
  required String txId,
  required DateOnly startDate,
  RecordStatus status = RecordStatus.active,
  DateOnly? settledDate,
  Money principal = const Money(1000000),
  int interestRate = 200,
  List<LedgerItem> items = const [],
  List<Payment> payments = const [],
}) {
  return LedgerRecord(
    id: id,
    transactionId: txId,
    type: RecordType.borrower,
    borrowerId: 'b-1',
    startDate: startDate,
    principalAmount: principal,
    interestRate: interestRate,
    status: status,
    settledDate: settledDate,
    items: items,
    payments: payments,
    createdAt: 1000,
    updatedAt: 1000,
  );
}

void main() {
  group('§Step 11 Daily Checks & Notification Gates', () {
    late _SpyRecordRepository recordRepo;
    late _SpyItemRateRepository rateRepo;
    late _StubSettingsRepository settingsRepo;
    late _StubBorrowerRepository borrowerRepo;
    late _StubLenderRepository lenderRepo;
    late _SpyNotificationService notifications;
    late _InMemoryThrottleStore throttleStore;

    setUp(() {
      recordRepo = _SpyRecordRepository();
      rateRepo = _SpyItemRateRepository();
      settingsRepo = _StubSettingsRepository();
      borrowerRepo = _StubBorrowerRepository()
        ..borrowers = const [
          Borrower(
            id: 'b-1',
            displayId: 'CUST26-27-01',
            name: 'Raghav Rao',
            createdAt: 1000,
            updatedAt: 1000,
          ),
        ];
      lenderRepo = _StubLenderRepository()
        ..lenders = const [
          Lender(
            id: 'l-1',
            displayId: 'LEND26-27-01',
            lenderType: LenderType.individual,
            name: 'Ramesh Shah',
            createdAt: 1000,
            updatedAt: 1000,
          ),
        ];
      notifications = _SpyNotificationService();
      throttleStore = _InMemoryThrottleStore();
    });

    Future<DailyCheckSummary> executeCheck(DateOnly today) {
      return runDailyChecks(
        recordRepository: recordRepo,
        itemRateRepository: rateRepo,
        settingsRepository: settingsRepo,
        borrowerRepository: borrowerRepo,
        lenderRepository: lenderRepo,
        notificationService: notifications,
        throttleStore: throttleStore,
        today: today,
      );
    }

    test('Single snapshot fetch per run (no streams), counts-only vs detailed wording, and zero SETTLED alerts', () async {
      const today = DateOnly(2026, 9, 20);
      // 1 inactive/settled record (never returned by active fetch; also verified settled ignored if ever present)
      recordRepo.activeRecords = [
        _makeBorrowerRecord(
          id: 'r-1',
          txId: 'TRAN012601',
          startDate: const DateOnly(2026, 5, 1), // > 90 days no activity -> overdue
        ),
        _makeBorrowerRecord(
          id: 'r-settled',
          txId: 'TRAN012602',
          startDate: const DateOnly(2026, 1, 1),
          status: RecordStatus.settled,
          settledDate: const DateOnly(2026, 6, 1),
        ),
      ];

      // Default: notificationDetail = false -> counts-only wording from AppText
      final summaryCounts = await executeCheck(today);
      expect(throttleStore.reloadCalls, equals(1));
      expect(recordRepo.getAllActiveCalls, equals(1));
      expect(rateRepo.getCurrentRatesCalls, equals(1));
      expect(recordRepo.streamCalls, equals(0));
      expect(rateRepo.streamCalls, equals(0));
      expect(summaryCounts.overdueNotificationsPosted, equals(1));
      expect(summaryCounts.overdueGrouped, isFalse);

      final postedCounts = notifications.posted.single;
      expect(postedCounts.channelId, equals(AppNotificationChannels.alerts));
      expect(postedCounts.title, equals(AppText.notifOverdueTitle));
      expect(postedCounts.body, equals(AppText.formatNotifOverdueCountsBody(1)));
      expect(postedCounts.body, isNot(contains('Raghav Rao')));

      // Now switch notificationDetail = true with fresh store -> detailed name + amount from AppText
      notifications.posted.clear();
      throttleStore = _InMemoryThrottleStore();
      settingsRepo.settings = const AppSettings.defaults().copyWith(
        notificationDetail: true,
      );
      await executeCheck(today);
      final postedDetailed = notifications.posted.single;
      expect(postedDetailed.body, contains('Raghav Rao'));
      expect(postedDetailed.body, contains('TRAN012601'));
      expect(postedDetailed.body, contains('₹'));
    });

    test('<= 3 candidates post individual notifications; > 3 post 1 grouped summary (alerts & overshoot)', () async {
      const today = DateOnly(2026, 9, 20);
      // Seed 4 overdue borrower records + Gold market rate causing collateral overshoot
      rateRepo.rates = [
        const ItemRate(
          id: 'rate-1',
          itemCategory: 'Gold',
          ratePerUnit: Money(100000), // ₹1,000/g
          effectiveDate: DateOnly(2026, 9, 1),
          updatedAt: 1000,
        ),
      ];
      // Item weight 10g @ 100% purity -> itemValue ₹10,000 (1,000,000p).
      // Principal ₹9,800 @ 5%/mo from 2026-06-01 -> overshoot within +2 months AND >90d no activity!
      LedgerItem makeItem(String recId, String itemId) => LedgerItem(
            id: itemId,
            recordId: recId,
            name: 'Ring',
            itemCategory: 'Gold',
            weightMg: 10000,
            purityBp: 10000,
            rate: const Money(100000),
            lendPercentageBp: 9000,
            itemValue: const Money(1000000),
            lendableAmount: const Money(900000),
          );

      // First run with 3 records -> individual notifications (3 alerts + 3 overshoot)
      recordRepo.activeRecords = [
        for (var i = 1; i <= 3; i++)
          _makeBorrowerRecord(
            id: 'r-$i',
            txId: 'TRAN01260$i',
            startDate: const DateOnly(2026, 6, 1),
            principal: const Money(980000),
            interestRate: 500,
            items: [makeItem('r-$i', 'item-$i')],
          ),
      ];

      final res3 = await executeCheck(today);
      expect(res3.overdueNotificationsPosted, equals(3));
      expect(res3.overdueGrouped, isFalse);
      expect(res3.overshootNotificationsPosted, equals(3));
      expect(res3.overshootGrouped, isFalse);
      expect(notifications.posted.length, equals(6));

      // Fresh throttle store, 4 records -> 1 grouped summary per channel
      notifications.posted.clear();
      throttleStore = _InMemoryThrottleStore();
      recordRepo.activeRecords = [
        for (var i = 1; i <= 4; i++)
          _makeBorrowerRecord(
            id: 'r-$i',
            txId: 'TRAN01260$i',
            startDate: const DateOnly(2026, 6, 1),
            principal: const Money(980000),
            interestRate: 500,
            items: [makeItem('r-$i', 'item-$i')],
          ),
      ];

      final res4 = await executeCheck(today);
      expect(res4.overdueNotificationsPosted, equals(1));
      expect(res4.overdueGrouped, isTrue);
      expect(res4.overshootNotificationsPosted, equals(1));
      expect(res4.overshootGrouped, isTrue);
      expect(notifications.posted.length, equals(2));
      expect(
        notifications.posted
            .where((n) => n.channelId == AppNotificationChannels.alerts)
            .single
            .body,
        equals(AppText.formatNotifOverdueCountsBody(4)),
      );
      expect(
        notifications.posted
            .where((n) => n.channelId == AppNotificationChannels.overshoot)
            .single
            .body,
        equals(AppText.formatNotifOvershootCountsBody(4)),
      );
    });

    test('7-day throttle suppresses repeats, reason-change re-notifies immediately, and recovery clears keys', () async {
      const day0 = DateOnly(2026, 9, 20);
      rateRepo.rates = [
        const ItemRate(
          id: 'rate-1',
          itemCategory: 'Gold',
          ratePerUnit: Money(800000), // High value initially -> no collateral breach
          effectiveDate: DateOnly(2026, 9, 1),
          updatedAt: 1000,
        ),
      ];
      recordRepo.activeRecords = [
        _makeBorrowerRecord(
          id: 'r-1',
          txId: 'TRAN012601',
          startDate: const DateOnly(2026, 6, 1), // >90d noActivity
          principal: const Money(1000000),
          interestRate: 200,
          items: const [
            LedgerItem(
              id: 'item-1',
              recordId: 'r-1',
              name: 'Chain',
              itemCategory: 'Gold',
              weightMg: 10000, // 10g
              purityBp: 10000,
              rate: Money(800000),
              lendPercentageBp: 7500,
              itemValue: Money(8000000),
              lendableAmount: Money(6000000),
            ),
          ],
        ),
      ];

      // Day 0 -> notifies (noActivity)
      final s0 = await executeCheck(day0);
      expect(s0.overdueNotificationsPosted, equals(1));
      expect(
        throttleStore.getString(
          throttleKey(AppNotificationChannels.alerts, 'r-1'),
        ),
        equals('2026-09-20|noActivity'),
      );

      // Day 3 (same reason within 7 days) -> suppressed
      notifications.posted.clear();
      final s3 = await executeCheck(const DateOnly(2026, 9, 23));
      expect(s3.overdueNotificationsPosted, equals(0));
      expect(notifications.posted, isEmpty);

      // Day 4: Gold price drops sharply so collateralBreachedNow is added -> reason changed -> re-notifies immediately!
      rateRepo.rates = [
        const ItemRate(
          id: 'rate-1',
          itemCategory: 'Gold',
          ratePerUnit: Money(50000), // ₹500/g -> 10g = ₹5,000 < ₹10,800 due
          effectiveDate: DateOnly(2026, 9, 24),
          updatedAt: 2000,
        ),
      ];
      final s4 = await executeCheck(const DateOnly(2026, 9, 24));
      expect(s4.overdueNotificationsPosted, equals(1));
      expect(
        throttleStore.getString(
          throttleKey(AppNotificationChannels.alerts, 'r-1'),
        ),
        equals('2026-09-24|collateralBreachedNow,noActivity'),
      );

      // Day 10 (6 days after day 4, <7 days) -> suppressed; Day 11 (7 days after day 4) -> notifies again
      final s10 = await executeCheck(const DateOnly(2026, 9, 30));
      expect(s10.overdueNotificationsPosted, equals(0));
      final s11 = await executeCheck(const DateOnly(2026, 10, 1));
      expect(s11.overdueNotificationsPosted, equals(1));

      // Record recovers (settled / no longer in active list) -> throttle keys cleared!
      recordRepo.activeRecords = const [];
      final sCleared = await executeCheck(const DateOnly(2026, 10, 2));
      expect(sCleared.clearedRecoveredKeys, greaterThanOrEqualTo(1));
      expect(
        throttleStore.getString(
          throttleKey(AppNotificationChannels.alerts, 'r-1'),
        ),
        isNull,
      );
    });
  });
}
