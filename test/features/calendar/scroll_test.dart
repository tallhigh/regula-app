import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/app/app.dart';
import 'package:regula/app/onboarding.dart';
import 'package:regula/data/regula_database.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/reminder_schedule.dart';
import 'package:regula/features/calendar/calendar_data.dart';
import 'package:regula/features/calendar/calendar_month.dart';
import 'package:regula/services/notifications/reminders.dart';
import 'package:regula/services/session/session_controller.dart';

import '../../data/month_read_benchmark_test.dart' show fillTenYears, report;
import '../../support/golden.dart';
import 'support.dart';

/// Counts how often each month is read.
class _CountingDiary extends TestDiary {
  final months = <(int, int), int>{};

  @override
  Future<MonthRecords> readMonth(int year, int month) {
    months.update((year, month), (count) => count + 1, ifAbsent: () => 1);
    return super.readMonth(year, month);
  }
}

void main() {
  setUpAll(loadAppFonts);

  Future<_CountingDiary> open(WidgetTester tester) async {
    useDesignDevice(tester);
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final diary = _CountingDiary();
    await fillTenYears(diary);
    final container = ProviderContainer(
      overrides: [
        sessionControllerProvider.overrideWith(
          () => TodaySession(diary, hasPin: true),
        ),
        onboardingDoneProvider.overrideWithValue(true),
        remindersProvider.overrideWith(CountingReminders.new),
        localNowProvider.overrideWithValue(
          () => LocalMoment(designDay, const ClockTime(9, 0)),
        ),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const RegulaApp()),
    );
    await tester.pumpAndSettle();
    await openTab(tester, 1);
    return diary;
  }

  testWidgets('months are built and read only when they come near', (
    tester,
  ) async {
    final diary = await open(tester);
    diary.months.clear();
    await openTab(tester, 0);
    diary.months.clear();
    await openTab(tester, 1);
    // Two on the screen, the others in the room that is built ahead.
    expect(diary.months.length, lessThanOrEqualTo(4));
    expect(
      find.byType(CalendarMonth, skipOffstage: false).evaluate().length,
      lessThanOrEqualTo(4),
    );

    await showDay(tester, Day(2017, 1, 10));
    // Before the first record there are still months.
    await showDay(tester, Day(2015, 3, 10));
    expect(diary.months.keys, contains((2017, 1)));
    expect(diary.months.values.toSet(), {1}, reason: 'one read a month');
    expect(
      find.byType(CalendarMonth, skipOffstage: false).evaluate().length,
      lessThanOrEqualTo(6),
    );

    // On the way back nothing is read again.
    final read = diary.months.length;
    for (var i = 0; i < 20; i++) {
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -500));
      await tester.pump();
    }
    await tester.pumpAndSettle();
    expect(diary.months, hasLength(read));
    expect(diary.months.values.toSet(), {1});
  });

  // A measurement on the computer, unoptimized. 60 frames a second on a phone
  // can only be seen there, see `docs/calendar.md`.
  testWidgets('a frame of fast scrolling through ten years', (tester) async {
    await open(tester);
    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(CustomScrollView)),
    );
    final times = <int>[];
    // About 60 pixels a frame, 10 years are some 38000.
    for (var i = 0; i < 640; i++) {
      await gesture.moveBy(const Offset(0, 60));
      final watch = Stopwatch()..start();
      await tester.pump(const Duration(milliseconds: 16));
      times.add(watch.elapsedMicroseconds);
    }
    await gesture.up();
    await tester.pumpAndSettle();
    times.sort();
    report(
      'scroll frame, debug build: median ${times[320]} us, '
      '95% ${times[608]} us, slowest ${times.last} us',
    );
    expect(times[320], lessThan(16000));
  });

  test('looking for the last record in ten years', () async {
    final diary = TestDiary();
    addTearDown(diary.close);
    await fillTenYears(diary);
    final watch = Stopwatch()..start();
    expect(await readLastRecord(diary), Day(2026, 12, 31));
    report('last record of ten years: ${watch.elapsedMilliseconds} ms');
  });
}
