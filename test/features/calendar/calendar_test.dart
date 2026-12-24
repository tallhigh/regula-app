import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/label_catalog.dart';
import 'package:regula/domain/records.dart';
import 'package:regula/domain/reminder_schedule.dart';
import 'package:regula/features/lock/lock_screen.dart';
import 'package:regula/features/log/log_screen.dart';
import 'package:regula/features/period/period_edit_screen.dart';
import 'package:regula/ui/components/message_bar.dart';

import '../../support/golden.dart';
import '../../support/overflow.dart';
import 'support.dart';

String _spoken(WidgetTester tester, Day day) =>
    tester.getSemantics(dayCell(day)).getSemanticsData().label;

void main() {
  setUpAll(loadAppFonts);

  setUp(() {
    final view =
        TestWidgetsFlutterBinding.instance.platformDispatcher.views.single
          ..physicalSize = goldenSize * goldenPixelRatio
          ..devicePixelRatio = goldenPixelRatio;
    addTearDown(view.reset);
  });

  Future<void> longPress(WidgetTester tester, Day day) async {
    await showDay(tester, day);
    await tester.longPress(dayCell(day));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }

  group('screen reader', () {
    testWidgets('each day says its date and everything that is drawn', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await pumpCalendar(
        tester,
        prepare: (diary) async {
          await addCalendarDesign(diary);
          final labels = {
            for (final label in await diary.readLabels()) label.key: label.id,
          };
          for (final (day, label) in [
            (Day(2026, 12, 6), BuiltInLabel.oilySkin),
            (Day(2026, 12, 7), BuiltInLabel.alcohol),
          ]) {
            await diary.saveDayLabel(
              DayLabel(day: day, labelId: labels[label.name]!),
            );
          }
          await diary.saveDayLog(DayLog(day: Day(2026, 12, 8), pain: 0));
          await diary.saveDayLog(
            DayLog(day: Day(2026, 12, 10), bleeding: Bleeding.none),
          );
          await diary.saveDayLog(
            DayLog(
              day: Day(2026, 12, 11),
              bleeding: Bleeding.light,
              notPeriod: true,
            ),
          );
        },
      );
      for (final (day, text) in [
        (Day(2026, 12, 22), '22 Aralık 2026 Salı, bugün, belirti: orta'),
        (Day(2026, 12, 1), '1 Aralık 2026 Salı, kayıt yok'),
        (Day(2026, 12, 6), '6 Aralık 2026 Pazar, belirti var'),
        // A trigger is no symptom.
        (Day(2026, 12, 7), '7 Aralık 2026 Pazartesi, kayıt var'),
        (Day(2026, 12, 8), '8 Aralık 2026 Salı, kayıt var'),
        (Day(2026, 12, 10), '10 Aralık 2026 Perşembe, kanama yok'),
        // As on the ruler of Today, with its level.
        (Day(2026, 12, 11), '11 Aralık 2026 Cuma, kanama: Hafif'),
        (Day(2026, 12, 23), '23 Aralık 2026 Çarşamba'),
        (Day(2026, 12, 28), '28 Aralık 2026 Pazartesi, beklenen aralıkta'),
        (
          Day(2026, 11, 24),
          '24 Kasım 2026 Salı, kanama: Hafif, belirti: güçlü',
        ),
        (Day(2026, 11, 28), '28 Kasım 2026 Cumartesi, kanama: Leke'),
      ]) {
        expect(_spoken(tester, day), text);
      }
      semantics.dispose();
    });

    testWidgets('a day entered by hand has no made up level', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpCalendar(
        tester,
        prepare: (diary) => diary.addPeriod(Day(2026, 12, 7), Day(2026, 12, 9)),
      );
      expect(
        _spoken(tester, Day(2026, 12, 8)),
        '8 Aralık 2026 Salı, kanama, düzeyi yazılmadı',
      );
      semantics.dispose();
    });

    testWidgets('a start can be added without a long press', (tester) async {
      final semantics = tester.ensureSemantics();
      final app = await pumpCalendar(tester);
      final node = tester.getSemantics(dayCell(Day(2026, 12, 9)));
      final action = CustomSemanticsAction(label: tr.todayAddPeriod);
      final data = node.getSemanticsData();
      expect(data.hasAction(SemanticsAction.tap), isTrue);
      expect(data.customSemanticsActionIds, [
        CustomSemanticsAction.getIdentifier(action),
      ]);
      tester.semantics.customAction(
        find.semantics.byLabel('9 Aralık 2026 Çarşamba, kayıt yok'),
        action,
      );
      await tester.pumpAndSettle();
      expect((await app.diary.readPeriods()).single.start, Day(2026, 12, 9));
      // A day that has not come offers nothing.
      final future = tester
          .getSemantics(dayCell(Day(2026, 12, 23)))
          .getSemanticsData();
      expect(future.hasAction(SemanticsAction.tap), isFalse);
      expect(future.customSemanticsActionIds ?? const <int>[], isEmpty);
      semantics.dispose();
    });
  });

  testWidgets('predictions off: no range, no legend for it', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpCalendar(
      tester,
      prepare: (diary) async {
        await addExample(diary);
        await diary.writeShowPredictions(false);
      },
    );
    expect(find.text(tr.calendarExpectedRange), findsNothing);
    expect(find.text('Ocak 2027'), findsNothing);
    expect(_spoken(tester, Day(2026, 12, 28)), '28 Aralık 2026 Pazartesi');
    semantics.dispose();
  });

  testWidgets('the week starts as in the region of the phone', (tester) async {
    for (final (locale, first) in [
      (const Locale('tr', 'TR'), tr.weekdayMonday),
      (const Locale('tr', 'US'), tr.weekdaySunday),
    ]) {
      tester.platformDispatcher
        ..localeTestValue = locale
        ..localesTestValue = [locale];
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      await pumpCalendar(tester);
      final edge = tester.getTopLeft(find.text(first)).dx;
      for (final other in [tr.weekdayTuesday, tr.weekdaySaturday]) {
        expect(tester.getTopLeft(find.text(other)).dx, greaterThan(edge));
      }
      await tester.pumpWidget(const SizedBox());
    }
  });

  group('a day', () {
    testWidgets('a tap opens its log, a double tap only once', (tester) async {
      await pumpCalendar(tester);
      final place = tester.getCenter(dayCell(Day(2026, 12, 9)));
      await tester.tapAt(place);
      await tester.tapAt(place);
      await tester.pumpAndSettle();
      expect(
        tester.widget<LogScreen>(find.byType(LogScreen)).day,
        Day(2026, 12, 9),
      );
      Navigator.of(tester.element(find.byType(LogScreen))).pop();
      await tester.pumpAndSettle();
      expect(find.byType(LogScreen, skipOffstage: false), findsNothing);
    });

    testWidgets('after today nothing can be opened or added', (tester) async {
      final app = await pumpCalendar(tester);
      await tester.tap(dayCell(Day(2026, 12, 23)));
      await tester.pumpAndSettle();
      expect(find.byType(LogScreen), findsNothing);
      await longPress(tester, Day(2026, 12, 23));
      expect(await app.diary.readPeriods(), isEmpty);
    });

    testWidgets('a long press adds a start, Today knows it at once', (
      tester,
    ) async {
      final app = await pumpCalendar(tester, prepare: addExample);
      final noted = app.reminders.noted;
      await longPress(tester, designDay);
      final period = (await app.diary.readPeriods()).last;
      expect((period.start, period.end), (designDay, designDay));
      expect(find.text(tr.calendarStartAdded('22 Aralık')), findsOneWidget);
      expect(app.reminders.noted, noted + 1);
      await openTab(tester, 0);
      expect(find.text(tr.todayPeriodDay(1)), findsOneWidget);
    });

    testWidgets('the message leads to the new period', (tester) async {
      await pumpCalendar(tester);
      await longPress(tester, Day(2026, 12, 9));
      await tester.tap(find.text(tr.edit));
      await tester.pumpAndSettle();
      expect(find.byType(PeriodEditScreen), findsOneWidget);
      expect(find.text('9 Aralık'), findsWidgets);
    });

    testWidgets('a long press on a period opens it', (tester) async {
      final app = await pumpCalendar(tester, prepare: addExample);
      await longPress(tester, Day(2026, 11, 25));
      expect(
        tester.widget<PeriodEditScreen>(find.byType(PeriodEditScreen)).period,
        (await app.diary.readPeriods()).last.id,
      );
    });

    testWidgets('one day beside a period: joined only after a question', (
      tester,
    ) async {
      final app = await pumpCalendar(tester, prepare: addExample);
      await longPress(tester, Day(2026, 11, 30));
      expect(find.text(tr.periodMergeTitle), findsOneWidget);
      await app.press(tr.periodMergeNo);
      expect((await app.diary.readPeriods()).last.end, Day(2026, 11, 28));
      await longPress(tester, Day(2026, 11, 30));
      await app.press(tr.periodMerge);
      final periods = await app.diary.readPeriods();
      expect(periods, hasLength(7));
      expect(periods.last.start, Day(2026, 11, 24));
      expect(periods.last.end, Day(2026, 11, 30));
    });

    testWidgets('bleeding in between is not turned into a period silently', (
      tester,
    ) async {
      final day = Day(2026, 12, 9);
      final app = await pumpCalendar(
        tester,
        prepare: (diary) => diary.saveDayLog(
          DayLog(day: day, bleeding: Bleeding.light, notPeriod: true, pain: 2),
        ),
      );
      await longPress(tester, day);
      expect(find.text(tr.periodDaysUnflagged('9 Aralık')), findsOneWidget);
      await app.press(tr.cancel);
      expect(await app.diary.readPeriods(), isEmpty);
      await longPress(tester, day);
      await app.press(tr.todayPeriodChange);
      expect((await app.diary.readPeriods()).single.start, day);
      final log = (await app.log(day))!;
      expect((log.bleeding, log.pain), (Bleeding.light, 2));
    });

    testWidgets('a failed write is said and can be repeated', (tester) async {
      final app = await pumpCalendar(tester);
      app.diary.readBroken = true;
      await longPress(tester, Day(2026, 12, 9));
      expect(find.text(tr.saveFailed), findsOneWidget);
      app.diary.readBroken = false;
      await app.press(tr.tryAgain);
      expect(await app.diary.readPeriods(), hasLength(1));
    });
  });

  group('menu', () {
    testWidgets('adds a period', (tester) async {
      final app = await pumpCalendar(tester);
      await openMenu(tester);
      expect(find.text(tr.calendarMenuPeriods), findsNothing);
      await app.press(tr.todayAddPeriod);
      expect(find.text(tr.screenPeriodNew), findsOneWidget);
    });

    testWidgets('opens any older period, the newest first', (tester) async {
      final app = await pumpCalendar(tester, prepare: addExample);
      await openMenu(tester);
      await app.press('17-21 Ekim');
      final periods = await app.diary.readPeriods();
      expect(
        tester.widget<PeriodEditScreen>(find.byType(PeriodEditScreen)).period,
        periods[periods.length - 2].id,
      );
    });
  });

  group('delete', () {
    Future<TodayApp> delete(WidgetTester tester) async {
      final app = await pumpCalendar(tester, prepare: addExample);
      await longPress(tester, Day(2026, 11, 25));
      await app.press(tr.periodDelete);
      expect(find.byType(PeriodEditScreen), findsNothing);
      expect(await app.diary.readPeriods(), hasLength(6));
      expect(find.text(tr.periodDeleted), findsOneWidget);
      return app;
    }

    testWidgets('undo brings the period back', (tester) async {
      final semantics = tester.ensureSemantics();
      final app = await delete(tester);
      expect(
        _spoken(tester, Day(2026, 11, 25)),
        startsWith('25 Kasım 2026 Çarşamba, kayıt yok'),
      );
      await app.press(tr.undo);
      expect(await app.diary.readPeriods(), hasLength(7));
      expect(
        _spoken(tester, Day(2026, 11, 25)),
        '25 Kasım 2026 Çarşamba, kanama: Yoğun',
      );
      expect(find.byType(RegulaMessageBar), findsNothing);
      semantics.dispose();
    });

    testWidgets('undo is there for five seconds', (tester) async {
      await delete(tester);
      // The way back to the calendar has taken a part of them.
      await tester.pump(const Duration(milliseconds: 4000));
      expect(find.text(tr.undo), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 1000));
      expect(find.text(tr.undo), findsNothing);
    });

    testWidgets('undo stays for a screen reader', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(accessibleNavigation: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await delete(tester);
      await tester.pump(const Duration(minutes: 1));
      expect(find.text(tr.undo), findsOneWidget);
    });

    testWidgets('undo that fails can be repeated', (tester) async {
      final app = await delete(tester);
      app.diary.writeBroken = true;
      await app.press(tr.undo);
      expect(find.text(tr.saveFailed), findsOneWidget);
      expect(await app.diary.readPeriods(), hasLength(6));
      app.diary.writeBroken = false;
      await app.press(tr.undo);
      expect(await app.diary.readPeriods(), hasLength(7));
    });

    testWidgets('the lock takes the message away', (tester) async {
      final app = await delete(tester);
      app.session.lock();
      await tester.pumpAndSettle();
      expect(find.byType(LockScreen), findsOneWidget);
      expect(find.text(tr.periodDeleted, skipOffstage: false), findsNothing);
      await tester.pump(const Duration(seconds: 6));
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('Today is new after a period was deleted here', (tester) async {
    final app = await pumpCalendar(tester, prepare: addExample);
    await longPress(tester, Day(2026, 11, 25));
    await app.press(tr.periodDelete);
    await openTab(tester, 0);
    expect(find.text('Son regl 17-21 Ekim'), findsOneWidget);
  });

  testWidgets('what Today records is on the calendar', (tester) async {
    final semantics = tester.ensureSemantics();
    final app = await pumpCalendar(tester);
    await openTab(tester, 0);
    await app.press(tr.flowSpotting);
    await openTab(tester, 1);
    expect(
      _spoken(tester, designDay),
      '22 Aralık 2026 Salı, bugün, kanama: Leke',
    );
    semantics.dispose();
  });

  testWidgets('a new day moves the outline', (tester) async {
    final semantics = tester.ensureSemantics();
    final app = await pumpCalendar(tester);
    app.now = LocalMoment(Day(2026, 12, 23), const ClockTime(0, 0));
    await tester.pump(const Duration(minutes: 1));
    await tester.pumpAndSettle();
    expect(
      _spoken(tester, Day(2026, 12, 23)),
      '23 Aralık 2026 Çarşamba, bugün, kayıt yok',
    );
    semantics.dispose();
  });

  testWidgets('nothing overflows on a small phone', (tester) async {
    for (final (locale, scale) in [
      (const Locale('tr', 'TR'), 1.0),
      (const Locale('tr', 'TR'), 2.0),
      (const Locale('ar'), 2.0),
    ]) {
      useGoldenDevice(tester, locale: locale);
      tester.view.physicalSize = const Size(320, 568) * goldenPixelRatio;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      await pumpCalendar(tester, prepare: addCalendarDesign);
      expect(clippedTexts(tester), isEmpty);
      // Today is on the screen from the start.
      final list = tester.getRect(find.byType(CustomScrollView));
      final today = tester.getRect(dayCell(designDay));
      expect(today.top, greaterThanOrEqualTo(list.top));
      // A line in the Arabic font is a pixel higher than the metrics say.
      expect(today.bottom, lessThanOrEqualTo(list.bottom + 1));
      await openMenu(tester);
      expect(clippedTexts(tester), isEmpty);
      await tester.pumpWidget(const SizedBox());
    }
  });
}
