import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/app/routes.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/period_rules.dart';
import 'package:regula/domain/records.dart';
import 'package:regula/domain/reminder_schedule.dart';
import 'package:regula/domain/ruler/ruler_data.dart';
import 'package:regula/features/period/period_edit_screen.dart';
import 'package:regula/ui/components/month_picker.dart';
import 'package:regula/ui/components/regula_button.dart';
import 'package:regula/ui/components/regula_switch.dart';
import 'package:regula/ui/ruler/cycle_ruler.dart';

import '../../support/golden.dart';
import '../../support/overflow.dart';
import '../calendar/support.dart';

void main() {
  setUpAll(loadAppFonts);

  setUp(() {
    final view =
        TestWidgetsFlutterBinding.instance.platformDispatcher.views.single
          ..physicalSize = const Size(390, 1400) * goldenPixelRatio
          ..devicePixelRatio = goldenPixelRatio;
    addTearDown(view.reset);
  });

  bool canPress(WidgetTester tester, String label) =>
      tester
          .widgetList<RegulaButton>(find.byType(RegulaButton))
          .singleWhere((button) => button.label == label)
          .onPressed !=
      null;

  Future<TodayApp> openNew(
    WidgetTester tester, {
    Future<void> Function(TestDiary diary)? prepare,
  }) async {
    final app = await pumpCalendar(tester, prepare: prepare);
    await openPath(tester, AppRoute.periodNew.path);
    return app;
  }

  Future<TodayApp> openLast(WidgetTester tester) async {
    final app = await pumpCalendar(tester, prepare: addExample);
    await openLastPeriod(tester, app.diary);
    return app;
  }

  group('a new period', () {
    testWidgets('two days and a tap, nothing is chosen before', (tester) async {
      final app = await openNew(tester);
      expect(find.text(tr.periodPickDay), findsNWidgets(2));
      expect(canPress(tester, tr.save), isFalse);
      await pickDays(tester, Day(2026, 12, 7), Day(2026, 12, 11));
      await app.press(tr.save);
      expect(find.byType(PeriodEditScreen), findsNothing);
      final period = (await app.diary.readPeriods()).single;
      expect((period.start, period.end), (Day(2026, 12, 7), Day(2026, 12, 11)));
      // No level is made up.
      expect((await app.diary.readMonth(2026, 12)).dayLogs, isEmpty);
    });

    testWidgets('that started today asks for no last day', (tester) async {
      final app = await openNew(tester);
      final noted = app.reminders.noted;
      await tapField(tester, 0);
      await tapDay(tester, designDay);
      expect(find.byType(PeriodDayPicker), findsNothing);
      await app.press(tr.save);
      expect((await app.diary.readPeriods()).single.end, designDay);
      expect(app.reminders.noted, noted + 1);
    });

    testWidgets('several in a row, three taps each', (tester) async {
      final app = await openNew(tester);
      await pickDays(tester, Day(2026, 12, 7), Day(2026, 12, 11));
      await app.press(tr.periodSaveAndNext);
      expect(find.text(tr.periodAdded('7-11 Aralık')), findsOneWidget);
      // The calendar is open again, in the month of the last one.
      await previousMonth(tester);
      await pickDays(tester, Day(2026, 11, 2), Day(2026, 11, 6));
      await app.press(tr.periodSaveAndNext);
      await previousMonth(tester);
      await pickDays(tester, Day(2026, 10, 1), Day(2026, 10, 3));
      await app.press(tr.periodSaveAndNext);
      expect(
        [
          for (final period in await app.diary.readPeriods())
            (period.start, period.end),
        ],
        [
          (Day(2026, 10, 1), Day(2026, 10, 3)),
          (Day(2026, 11, 2), Day(2026, 11, 6)),
          (Day(2026, 12, 7), Day(2026, 12, 11)),
        ],
      );
      await app.press(tr.cancel);
      await app.press(tr.done);
      expect(find.byType(PeriodEditScreen), findsNothing);
      await openTab(tester, 0);
      expect(find.text('Son regl 7-11 Aralık'), findsOneWidget);
    });
  });

  testWidgets('a new period with "none" on every day is not one', (
    tester,
  ) async {
    final app = await openNew(tester);
    await pickDays(tester, Day(2026, 12, 7), Day(2026, 12, 8));
    for (final i in [0, 1]) {
      await tapRow(tester, i);
      await tapLevel(tester, tr.flowNone);
    }
    expect(canPress(tester, tr.save), isFalse);
    expect(find.text(tr.periodSaveAndNext), findsNothing);
    expect(
      find.text('Bütün günler Yok. Regl eklemek için en az bir günü değiştir.'),
      findsOneWidget,
    );
    await tapRow(tester, 1);
    await tapLevel(tester, tr.flowLight);
    await app.press(tr.periodSaveAndNext);
    // What is stored, not what was chosen: the first day has no bleeding.
    expect(find.text(tr.periodAdded('8 Aralık')), findsOneWidget);
  });

  testWidgets('"none" on every day does not delete a period', (tester) async {
    final app = await pumpCalendar(tester, prepare: addExample);
    // From the calendar, which offers the way back.
    await showDay(tester, Day(2026, 11, 25));
    await tester.longPress(dayCell(Day(2026, 11, 25)));
    await tester.pumpAndSettle();
    for (var i = 0; i < 5; i++) {
      expect(canPress(tester, tr.save), isTrue);
      await tapRow(tester, i);
      await tapLevel(tester, tr.flowNone);
    }
    expect(canPress(tester, tr.save), isFalse);
    expect(
      find.text(
        'Hiçbir günde kanama yok. Regli silmek için "Bu regli sil" düğmesini kullan.',
      ),
      findsOneWidget,
    );
    expect(await app.diary.readPeriods(), hasLength(7));
    // The way that can be undone is open.
    await app.press(tr.periodDelete);
    expect(await app.diary.readPeriods(), hasLength(6));
    expect(find.text(tr.undo), findsOneWidget);
  });

  testWidgets('bleeding in between does not keep a period', (tester) async {
    final middle = Day(2026, 12, 2);
    final app = await pumpCalendar(
      tester,
      prepare: (diary) async {
        await addPeriodOn(diary, Day(2026, 12, 1), const [Bleeding.medium]);
        await addPeriodOn(diary, Day(2026, 12, 3), const [Bleeding.medium]);
        await diary.saveDayLog(
          DayLog(day: middle, bleeding: Bleeding.spotting, notPeriod: true),
        );
      },
    );
    expect(await app.diary.readPeriods(), hasLength(1));
    await openLastPeriod(tester, app.diary);
    for (final i in [0, 2]) {
      expect(canPress(tester, tr.save), isTrue);
      await tapRow(tester, i);
      await tapLevel(tester, tr.flowNone);
    }
    expect(canPress(tester, tr.save), isFalse);
    expect(find.text(tr.periodAllNoneStored), findsOneWidget);
    expect(await app.diary.readPeriods(), hasLength(1));
  });

  testWidgets('a day whose level is taken away keeps the period', (
    tester,
  ) async {
    final day = Day(2026, 12, 1);
    final app = await pumpCalendar(
      tester,
      prepare: (diary) =>
          addPeriodOn(diary, day, const [Bleeding.medium, Bleeding.medium]),
    );
    await openLastPeriod(tester, app.diary);
    await tapRow(tester, 0);
    // The chosen level again takes it away.
    await tapLevel(tester, tr.flowMedium);
    await tapRow(tester, 1);
    await tapLevel(tester, tr.flowNone);
    expect(canPress(tester, tr.save), isTrue);
    await app.press(tr.save);
    final period = (await app.diary.readPeriods()).single;
    expect((period.start, period.end), (day, day));
  });

  testWidgets('an empty day in the middle does not keep a period', (
    tester,
  ) async {
    final app = await pumpCalendar(
      tester,
      prepare: (diary) async {
        await addPeriodOn(diary, Day(2026, 12, 1), const [Bleeding.medium]);
        await addPeriodOn(diary, Day(2026, 12, 3), const [Bleeding.medium]);
      },
    );
    await openLastPeriod(tester, app.diary);
    await tapRow(tester, 0);
    await tapLevel(tester, tr.flowNone);
    expect(canPress(tester, tr.save), isTrue);
    await tapRow(tester, 2);
    await tapLevel(tester, tr.flowNone);
    expect(canPress(tester, tr.save), isFalse);
    expect(await app.diary.readPeriods(), hasLength(1));
  });

  group('dates', () {
    testWidgets('that overlap another period cannot be saved', (tester) async {
      final app = await openNew(tester, prepare: addExample);
      await pickDays(tester, Day(2026, 12, 1), Day(2026, 12, 3));
      expect(canPress(tester, tr.save), isTrue);
      await tapField(tester, 0);
      await previousMonth(tester);
      await tapDay(tester, Day(2026, 11, 28));
      expect(find.text(tr.periodOverlap('24-28 Kasım')), findsOneWidget);
      expect(canPress(tester, tr.save), isFalse);
      expect(find.text(tr.periodSaveAndNext), findsNothing);
      expect(await app.diary.readPeriods(), hasLength(7));
    });

    testWidgets('after today cannot be chosen', (tester) async {
      await openNew(tester);
      await tapField(tester, 0);
      expect(
        tester.widget<PeriodDayPicker>(find.byType(PeriodDayPicker)).lastDay,
        designDay,
      );
      await tapDay(tester, Day(2026, 12, 23));
      expect(find.byType(PeriodDayPicker), findsOneWidget);
    });

    testWidgets('are checked again when they are saved', (tester) async {
      final app = await openNew(tester);
      await tapField(tester, 0);
      await tapDay(tester, designDay);
      // The clock of the phone was set back.
      app.now = LocalMoment(Day(2026, 12, 20), const ClockTime(9, 0));
      await app.press(tr.save);
      expect(find.text(tr.periodInFuture), findsOneWidget);
      expect(await app.diary.readPeriods(), isEmpty);
    });

    testWidgets('one day apart: joined only after a question', (tester) async {
      final app = await openNew(tester, prepare: addExample);
      await pickDays(tester, Day(2026, 12, 1), Day(2026, 12, 3));
      await tapField(tester, 0);
      await previousMonth(tester);
      await tapDay(tester, Day(2026, 11, 30));
      await app.press(tr.save);
      expect(find.text(tr.periodMergeTitle), findsOneWidget);
      await app.press(tr.periodMergeNo);
      expect(find.byType(PeriodEditScreen), findsOneWidget);
      expect((await app.diary.readPeriods()).last.end, Day(2026, 11, 28));
      await app.press(tr.save);
      await app.press(tr.periodMerge);
      expect(await app.diary.readPeriods(), hasLength(7));
      expect((await app.diary.readPeriods()).last.end, Day(2026, 12, 3));
    });

    testWidgets('a shorter period names the days that lose bleeding', (
      tester,
    ) async {
      final app = await openLast(tester);
      await tapField(tester, 1);
      await tapDay(tester, Day(2026, 11, 26));
      await app.press(tr.save);
      expect(
        find.textContaining(tr.periodLevelsCleared('27-28 Kasım')),
        findsOneWidget,
      );
      await app.press(tr.todayPeriodChange);
      expect((await app.diary.readPeriods()).last.end, Day(2026, 11, 26));
    });
  });

  testWidgets('a level and the exclusion are saved together', (tester) async {
    final app = await openLast(tester);
    await tapRow(tester, 0);
    await tapLevel(tester, tr.flowHeavy);
    await tester.tap(find.byType(RegulaSwitch));
    await tester.pumpAndSettle();
    // Not before the button.
    expect((await app.log(Day(2026, 11, 24)))!.bleeding, Bleeding.light);
    await app.press(tr.save);
    expect((await app.log(Day(2026, 11, 24)))!.bleeding, Bleeding.heavy);
    expect((await app.diary.readPeriods()).last.excludedFromPrediction, isTrue);
  });

  testWidgets('the ruler follows the changes', (tester) async {
    await openLast(tester);
    CycleRulerData ruler() =>
        tester.widget<CycleRuler>(find.byType(CycleRuler)).data;
    expect((ruler().today, ruler().dayCount), (29, 42));
    expect(ruler().expectedRange, isNull);
    await tapRow(tester, 0);
    await tapLevel(tester, tr.flowHeavy);
    expect(ruler().bleedingOn(1), RulerBleeding.heavy);
    await tapField(tester, 1);
    await tapDay(tester, Day(2026, 11, 26));
    expect(ruler().bleedingOn(3), RulerBleeding.medium);
    expect(ruler().bleedingOn(4), isNull);
  });

  testWidgets('a period that is not there', (tester) async {
    await pumpCalendar(tester);
    await openPath(tester, AppRoute.periodOf(12));
    expect(find.text(tr.periodNotFound), findsOneWidget);
    expect(find.textContaining('12'), findsNothing);
    expect(find.byType(RegulaButton), findsNothing);
  });

  testWidgets('the screen reader hears fields, rows and the switch', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await openLast(tester);
    for (final label in [
      '${tr.periodStart}\n24 Kasım',
      '${tr.periodEnd}\n28 Kasım',
      '25 Kasım\n${tr.flowHeavy}',
    ]) {
      final data = tester
          .getSemantics(find.bySemanticsLabel(label))
          .getSemanticsData();
      expect(data.flagsCollection.isButton, isTrue, reason: label);
      expect(data.hasAction(SemanticsAction.tap), isTrue, reason: label);
    }
    expect(find.bySemanticsLabel(RegExp(tr.periodExclude)), findsOneWidget);
    expect(find.bySemanticsLabel(tr.back), findsOneWidget);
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
      final app = await pumpCalendar(tester, prepare: addExample);
      await openLastPeriod(tester, app.diary);
      expect(clippedTexts(tester), isEmpty);
      await tapField(tester, 0);
      expect(clippedTexts(tester), isEmpty);
      Navigator.of(tester.element(find.byType(PeriodDayPicker))).pop();
      await tester.pumpAndSettle();
      await tapRow(tester, 0);
      expect(clippedTexts(tester), isEmpty);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    }
  });

  test('the reach of a period is the one the texts name', () {
    // "At most one day" in `periodMergeBody`.
    expect(periodReach - 1, 1);
  });
}
