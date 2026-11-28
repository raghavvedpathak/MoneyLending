import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_lending/core/clock/clock.dart';
import 'package:money_lending/core/clock/today_provider.dart';
import 'package:money_lending/core/domain/date_only.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    Clock.reset();
  });

  tearDown(() {
    Clock.reset();
  });

  group('§1.3 Clock and UTC epoch timestamps', () {
    test('Clock.now() returns test time when mocked', () {
      final mock = DateTime(2026, 9, 20, 14, 30);
      Clock.setTestDateTime(mock);

      expect(Clock.now(), mock);
      expect(Clock.today(), const DateOnly(2026, 9, 20));
      expect(Clock.nowUtcEpoch(), mock.toUtc().millisecondsSinceEpoch);
    });
  });

  group('§1.3 todayProvider reactivity and midnight rollover', () {
    test('todayProvider supplies initial local date', () {
      Clock.setTestDateTime(DateTime(2026, 9, 20, 22, 0));
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final today = container.read(todayProvider);
      expect(today, const DateOnly(2026, 9, 20));
    });

    test('todayProvider updates across midnight and notifies listeners', () {
      Clock.setTestDateTime(DateTime(2026, 9, 20, 23, 59, 50));
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final emissions = <DateOnly>[];
      container.listen(
        todayProvider,
        (previous, next) => emissions.add(next),
        fireImmediately: true,
      );

      expect(emissions, [const DateOnly(2026, 9, 20)]);

      // Advance time past midnight to next day
      Clock.setTestDateTime(DateTime(2026, 9, 21, 0, 0, 10));

      // Trigger refresh (as the midnight timer does)
      container.read(todayProvider.notifier).refresh();

      expect(emissions, [
        const DateOnly(2026, 9, 20),
        const DateOnly(2026, 9, 21),
      ]);
      expect(container.read(todayProvider), const DateOnly(2026, 9, 21));
    });

    test('todayProvider updates on AppLifecycleState.resumed', () {
      Clock.setTestDateTime(DateTime(2026, 9, 20, 10, 0));
      final container = ProviderContainer();
      addTearDown(container.dispose);

      expect(container.read(todayProvider), const DateOnly(2026, 9, 20));

      // Simulate device being paused overnight and resumed next day
      Clock.setTestDateTime(DateTime(2026, 9, 21, 8, 30));
      container.read(todayProvider.notifier).didChangeAppLifecycleState(AppLifecycleState.resumed);

      expect(container.read(todayProvider), const DateOnly(2026, 9, 21));
    });
  });
}
