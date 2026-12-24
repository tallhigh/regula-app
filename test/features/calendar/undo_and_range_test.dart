import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/app/routes.dart';
import 'package:regula/data/regula_database.dart';
import 'package:regula/domain/cycle.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/prediction.dart';
import 'package:regula/domain/records.dart';
import 'package:regula/features/calendar/calendar_month.dart';
import 'package:regula/features/log/log_screen.dart';
import 'package:regula/features/period/period_edit_screen.dart';
import 'package:regula/services/session/session.dart';
import 'package:regula/ui/components/message_bar.dart';
import 'package:regula/ui/components/regula_tab_bar.dart';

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

  Future<void> leave(WidgetTester tester, Type screen) async {
    Navigator.of(tester.element(find.byType(screen))).pop();
    await tester.pumpAndSettle();
  }

  void useScreenReader(WidgetTester tester) {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(accessibleNavigation: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
  }

  group('undo of a start', () {
    final day = Day(2026, 11, 30);
    Future<void> details(RegulaDatabase diary, int index, String? note) async =>
        diary.savePeriodDetails(
          (await diary.readPeriods())[index].id,
          note: note,
          excludedFromPrediction: true,
        );

    final kinds =
        <
          String,
          ({
            Future<void> Function(TestDiary diary) prepare,
            List<String> questions,
          })
        >{
          'in an empty diary': (prepare: (_) async {}, questions: []),
          'on a day with other values': (
            prepare: (diary) =>
                diary.saveDayLog(DayLog(day: day, pain: 0, note: 'note')),
            questions: [],
          ),
          'on a day without bleeding': (
            prepare: (diary) =>
                diary.saveDayLog(DayLog(day: day, bleeding: Bleeding.none)),
            questions: [tr.todayPeriodChange],
          ),
          'on bleeding in between': (
            prepare: (diary) => diary.saveDayLog(
              DayLog(
                day: day,
                bleeding: Bleeding.light,
                notPeriod: true,
                pain: 2,
              ),
            ),
            questions: [tr.todayPeriodChange],
          ),
          'that joined a period': (
            prepare: (diary) async {
              await addExample(diary);
              await details(diary, 6, 'note');
            },
            questions: [tr.periodMerge],
          ),
          'that joined two periods, with their notes, days by hand and answer':
              (
                prepare: (diary) async {
                  await addPeriodOn(diary, Day(2026, 8, 1));
                  await diary.addPeriod(Day(2026, 11, 25), Day(2026, 11, 28));
                  await addPeriodOn(diary, Day(2026, 12, 2), const [
                    Bleeding.medium,
                    Bleeding.none,
                    Bleeding.light,
                  ]);
                  await details(diary, 1, 'first');
                  await details(diary, 2, 'second');
                  await diary.saveLongCycleAnswer(
                    completedCycles(await diary.readPeriods()).first,
                    LongCycleAnswer.include,
                  );
                },
                questions: [tr.periodMerge],
              ),
        };
    for (final MapEntry(key: name, value: kind) in kinds.entries) {
      testWidgets(name, (tester) async {
        final app = await pumpCalendar(tester, prepare: kind.prepare);
        final before = await diaryState(app.diary);
        await longPress(tester, day);
        for (final question in kind.questions) {
          await app.press(question);
        }
        expect(await diaryState(app.diary), isNot(before));
        expect(find.text(tr.edit), findsOneWidget);
        await app.press(tr.undo);
        expect(await diaryState(app.diary), before);
        expect(find.byType(RegulaMessageBar), findsNothing);
      });
    }

    testWidgets('that spotting made longer joined no period', (tester) async {
      final app = await pumpCalendar(
        tester,
        prepare: (diary) => diary.saveDayLog(
          DayLog(day: Day(2026, 12, 3), bleeding: Bleeding.spotting),
        ),
      );
      final before = await diaryState(app.diary);
      await longPress(tester, Day(2026, 12, 1));
      expect((await app.diary.readPeriods()).single.end, Day(2026, 12, 3));
      expect(find.text(tr.calendarStartAdded('1 Aralık')), findsOneWidget);
      await app.press(tr.undo);
      expect(await diaryState(app.diary), before);
    });

    testWidgets('that spotting joined to a period further on', (tester) async {
      final app = await pumpCalendar(tester, prepare: addSpottingChain);
      final before = await diaryState(app.diary);
      await longPress(tester, Day(2026, 11, 4));
      await app.press(tr.periodMerge);
      expect(find.text('Regl birleştirildi: 4-12 Kasım'), findsOneWidget);
      await app.press(tr.undo);
      expect(await diaryState(app.diary), before);
    });

    testWidgets('is gone once the period was changed', (tester) async {
      final app = await pumpCalendar(tester);
      await longPress(tester, day);
      expect(find.text(tr.undo), findsOneWidget);
      await app.diary.saveDayLog(DayLog(day: day, bleeding: Bleeding.heavy));
      await openTab(tester, 0);
      await openTab(tester, 1);
      expect(find.text(tr.undo), findsNothing);
      expect((await app.log(day))!.bleeding, Bleeding.heavy);
    });
  });

  testWidgets('the message names the period that was joined', (tester) async {
    final app = await pumpCalendar(tester, prepare: addExample);
    await longPress(tester, Day(2026, 11, 30));
    await app.press(tr.periodMerge);
    expect(find.text('Regl birleştirildi: 24-30 Kasım'), findsOneWidget);
    expect(find.text(tr.calendarStartAdded('30 Kasım')), findsNothing);
  });

  group('five seconds', () {
    Future<TodayApp> delete(WidgetTester tester) async {
      final app = await pumpCalendar(tester, prepare: addExample);
      await longPress(tester, Day(2026, 11, 25));
      await app.press(tr.periodDelete);
      expect(find.text(tr.undo), findsOneWidget);
      return app;
    }

    testWidgets('go on while a day is looked at', (tester) async {
      final app = await delete(tester);
      await tester.tap(dayCell(Day(2026, 11, 26)));
      await tester.pumpAndSettle();
      await leave(tester, LogScreen);
      await app.press(tr.undo);
      expect(await app.diary.readPeriods(), hasLength(7));
    });

    testWidgets('go on while a period is looked at', (tester) async {
      await delete(tester);
      await openPath(tester, AppRoute.periodOf(1));
      await leave(tester, PeriodEditScreen);
      await longPress(tester, Day(2026, 10, 18));
      await leave(tester, PeriodEditScreen);
      expect(find.text(tr.undo), findsOneWidget);
    });

    testWidgets('end behind another screen too', (tester) async {
      await delete(tester);
      await tester.tap(dayCell(Day(2026, 11, 26)));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 5));
      await leave(tester, LogScreen);
      expect(find.text(tr.undo), findsNothing);
    });

    testWidgets('belong to the newest deletion', (tester) async {
      final app = await delete(tester);
      await longPress(tester, Day(2026, 10, 18));
      await app.press(tr.periodDelete);
      expect(await app.diary.readPeriods(), hasLength(5));
      await app.press(tr.undo);
      expect((await app.diary.readPeriods()).last.start, Day(2026, 10, 17));
      expect(await app.diary.readPeriods(), hasLength(6));
      expect(find.text(tr.undo), findsNothing);
    });
  });

  for (final hasReader in [false, true]) {
    testWidgets('no undo of a deletion once another period is written, '
        'screen reader: $hasReader', (tester) async {
      if (hasReader) useScreenReader(tester);
      final app = await pumpCalendar(tester, prepare: addExample);
      await longPress(tester, Day(2026, 11, 25));
      await app.press(tr.periodDelete);
      expect(find.text(tr.undo), findsOneWidget);
      await openPath(tester, AppRoute.periodNew.path);
      await app.diary.addPeriod(Day(2026, 11, 27), Day(2026, 11, 30));
      await leave(tester, PeriodEditScreen);
      expect(find.text(tr.undo), findsNothing);
      expect((await app.diary.readPeriods()).last.start, Day(2026, 11, 27));
    });
  }

  testWidgets('nothing of the message goes into another diary', (tester) async {
    final app = await pumpCalendar(tester, prepare: addExample);
    await longPress(tester, Day(2026, 11, 25));
    await app.press(tr.periodDelete);
    expect(find.text(tr.undo), findsOneWidget);

    final other = TestDiary();
    final before = await diaryState(other);
    app.session.lock();
    await tester.pumpAndSettle();
    app.session.state = SessionOpen(other);
    await tester.pumpAndSettle();
    if (find.text('Aralık 2026').evaluate().isEmpty) await openTab(tester, 1);
    expect(find.text('Aralık 2026'), findsOneWidget);
    expect(find.byType(RegulaMessageBar), findsNothing);
    expect(find.text(tr.undo, skipOffstage: false), findsNothing);
    expect(find.text(tr.periodDeleted, skipOffstage: false), findsNothing);
    await tester.pump(const Duration(seconds: 6));
    expect(await diaryState(other), before);
    expect(other.logs, isEmpty);
  });

  group('expected range', () {
    testWidgets('stays whole where there is bleeding in it', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpCalendar(
        tester,
        day: Day(2027, 1, 2),
        prepare: (diary) async {
          await addExample(diary);
          for (final day in [Day(2026, 12, 29), Day(2026, 12, 31)]) {
            await diary.saveDayLog(
              DayLog(day: day, bleeding: Bleeding.light, notPeriod: true),
            );
          }
        },
      );
      DayMarkPainter painterOf(Day day) =>
          tester
                  .widget<CustomPaint>(
                    find.descendant(
                      of: dayCell(day),
                      matching: find.byWidgetPredicate(
                        (w) => w is CustomPaint && w.painter is DayMarkPainter,
                      ),
                    ),
                  )
                  .painter!
              as DayMarkPainter;
      final range = DayRange(Day(2026, 12, 28), Day(2027, 1, 4));
      for (final day in range.days) {
        await showDay(tester, day);
        expect(painterOf(day).stripe, isNotNull, reason: day.iso);
      }
      await showDay(tester, Day(2026, 12, 29));
      expect(
        _spoken(tester, Day(2026, 12, 29)),
        '29 Aralık 2026 Salı, kanama: Hafif, beklenen aralıkta',
      );
      semantics.dispose();
    });

    testWidgets('is drawn but not spoken after its last day', (tester) async {
      final semantics = tester.ensureSemantics();
      for (final (today, spoken) in [
        (Day(2027, 1, 4), true),
        (Day(2027, 1, 5), false),
      ]) {
        await pumpCalendar(tester, day: today, prepare: addExample);
        await showDay(tester, Day(2026, 12, 30));
        expect(
          _spoken(tester, Day(2026, 12, 30)).contains('beklenen'),
          spoken,
          reason: today.iso,
        );
        expect(find.text(tr.calendarExpectedRange), findsOneWidget);
        await tester.pumpWidget(const SizedBox());
      }
      semantics.dispose();
    });
  });

  group('message bar', () {
    testWidgets('has a button to close it with a screen reader', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      useScreenReader(tester);
      await pumpCalendar(tester);
      await longPress(tester, Day(2026, 12, 9));
      await tester.pump(const Duration(minutes: 1));
      expect(find.byType(RegulaMessageBar), findsOneWidget);
      await tester.tap(find.bySemanticsLabel(tr.close));
      await tester.pumpAndSettle();
      expect(find.byType(RegulaMessageBar), findsNothing);
      semantics.dispose();
    });

    testWidgets('leaves room below the last week', (tester) async {
      for (final scale in [1.0, 2.0]) {
        useGoldenDevice(tester, locale: const Locale('tr', 'TR'));
        tester.view.physicalSize = const Size(320, 568) * goldenPixelRatio;
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        useScreenReader(tester);
        await pumpCalendar(tester);
        await longPress(tester, Day(2026, 12, 9));
        final last = dayCell(Day(2026, 12, 31));
        final bar = tester.getRect(find.byType(RegulaMessageBar));
        for (
          var i = 0;
          last.evaluate().isEmpty || tester.getRect(last).bottom > bar.top;
          i++
        ) {
          expect(i, lessThan(20), reason: '$scale');
          // Above the bar, which covers most of the list with large text.
          final list = tester.getRect(find.byType(CustomScrollView));
          await tester.dragFrom(
            list.topCenter + const Offset(0, 8),
            const Offset(0, -60),
          );
          await tester.pumpAndSettle();
        }
        expect(
          tester.getRect(last).top,
          greaterThanOrEqualTo(
            tester.getRect(find.byType(CustomScrollView)).top - 60,
          ),
        );
        expect(clippedTexts(tester), isEmpty);
        await tester.pumpWidget(const SizedBox());
      }
    });
  });

  testWidgets('a screen that go() takes away leaves no dead calendar', (
    tester,
  ) async {
    await pumpCalendar(tester, prepare: addExample);
    final router = GoRouter.of(tester.element(find.byType(RegulaTabBar)));
    await tester.tap(dayCell(Day(2026, 12, 9)));
    await tester.pumpAndSettle();
    expect(find.byType(LogScreen), findsOneWidget);
    router.go(AppRoute.calendar.path);
    await tester.pumpAndSettle();
    expect(find.byType(LogScreen), findsNothing);
    await tester.tap(dayCell(Day(2026, 12, 10)));
    await tester.pumpAndSettle();
    expect(find.byType(LogScreen), findsOneWidget);
  });

  testWidgets('a second tap in the next frame opens nothing more', (
    tester,
  ) async {
    await pumpCalendar(tester);
    final place = tester.getCenter(dayCell(Day(2026, 12, 9)));
    await tester.tapAt(place);
    await tester.pump();
    await tester.tapAt(place);
    await tester.pumpAndSettle();
    await leave(tester, LogScreen);
    expect(find.byType(LogScreen, skipOffstage: false), findsNothing);
  });

  testWidgets('records after today are shown if the clock was set back', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    for (final (last, prepare) in [
      (
        Day(2027, 3, 9),
        (TestDiary diary) => diary.saveDayLog(
          DayLog(day: Day(2027, 3, 9), bleeding: Bleeding.none),
        ),
      ),
      (
        Day(2027, 2, 6),
        (TestDiary diary) => addPeriodOn(diary, Day(2027, 2, 2)),
      ),
    ]) {
      final app = await pumpCalendar(tester, prepare: prepare);
      final before = await diaryState(app.diary);
      for (var i = 0; dayCell(last).evaluate().isEmpty; i++) {
        expect(i, lessThan(20), reason: last.iso);
        await tester.drag(find.byType(CustomScrollView), const Offset(0, -300));
        await tester.pumpAndSettle();
      }
      await tester.ensureVisible(dayCell(last));
      await tester.pumpAndSettle();
      expect(_spoken(tester, last), contains('kanama'));
      await tester.tap(dayCell(last));
      await tester.longPress(dayCell(last));
      await tester.pumpAndSettle();
      expect(find.byType(LogScreen), findsNothing);
      expect(find.byType(PeriodEditScreen), findsNothing);
      expect(await diaryState(app.diary), before);
      await tester.pumpWidget(const SizedBox());
    }
    semantics.dispose();
  });

  testWidgets('on a day of a period the action says that it opens it', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await pumpCalendar(tester, prepare: addExample);
    List<String?> actions(Day day) => [
      for (final id
          in tester
                  .getSemantics(dayCell(day))
                  .getSemanticsData()
                  .customSemanticsActionIds ??
              const <int>[])
        CustomSemanticsAction.getAction(id)!.label,
    ];
    expect(actions(Day(2026, 11, 26)), ['Regli düzenle']);
    expect(actions(Day(2026, 12, 9)), [tr.todayAddPeriod]);
    semantics.dispose();
  });
}
