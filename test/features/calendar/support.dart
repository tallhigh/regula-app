import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/app/routes.dart';
import 'package:regula/data/regula_database.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/records.dart';
import 'package:regula/ui/components/flow_picker.dart';
import 'package:regula/ui/components/list_group.dart';
import 'package:regula/ui/components/month_picker.dart';
import 'package:regula/ui/components/regula_date_field.dart';
import 'package:regula/ui/components/regula_icon.dart';
import 'package:regula/ui/components/regula_icon_button.dart';
import 'package:regula/ui/components/regula_tab_bar.dart';

import '../today/support.dart';

export '../today/support.dart';

/// The app with an open diary on the Calendar tab.
Future<TodayApp> pumpCalendar(
  WidgetTester tester, {
  Day? day,
  Future<void> Function(TestDiary diary)? prepare,
}) async {
  final app = await pumpToday(tester, day: day, prepare: prepare);
  await openTab(tester, 1);
  return app;
}

Future<void> openTab(WidgetTester tester, int index) async {
  await tester.tap(find.byType(RegulaTabButton).at(index));
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
}

/// Opens [path] above the tab that is shown.
Future<void> openPath(WidgetTester tester, String path) async {
  // Completes when the screen is left.
  // ignore: unawaited_futures
  GoRouter.of(tester.element(find.byType(RegulaTabBar))).push<void>(path);
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
}

/// The period that starts last, on its screen.
Future<void> openLastPeriod(WidgetTester tester, RegulaDatabase diary) async =>
    openPath(tester, AppRoute.periodOf((await diary.readPeriods()).last.id));

Finder dayCell(Day day) => find.byKey(ValueKey(day));

/// Scrolls until [day] can be pressed.
Future<void> showDay(WidgetTester tester, Day day) async {
  final list = find.byType(CustomScrollView);
  for (var i = 0; dayCell(day).evaluate().isEmpty; i++) {
    expect(i, lessThan(200));
    await tester.drag(list, const Offset(0, 300));
    await tester.pumpAndSettle();
  }
  await tester.ensureVisible(dayCell(day));
  await tester.pumpAndSettle();
}

/// Everything that can change, without the row numbers.
Future<Object> diaryState(RegulaDatabase diary) async {
  final months = [
    for (final month in [9, 10, 11, 12]) await diary.readMonth(2026, month),
    await diary.readMonth(2027, 1),
  ];
  return [
    [
      for (final p in await diary.readPeriods())
        '${p.start.iso} ${p.end.iso} ${p.note} ${p.excludedFromPrediction}',
    ],
    [
      for (final month in months)
        for (final log in month.dayLogs)
          '${log.day.iso} ${log.bleeding} ${log.notPeriod} ${log.pain} '
              '${log.mood} ${log.sleepMinutes} ${log.note}',
    ],
    [
      for (final month in months)
        ...[for (final day in month.markedDays) day.iso]..sort(),
    ],
    [
      for (final MapEntry(key: cycle, value: answer)
          in (await diary.readLongCycleAnswers()).entries)
        '${cycle.start.iso} ${cycle.nextStart.iso} $answer',
    ],
  ];
}

/// The days of `Calendar.png`: symptoms with their strength from 1 to 3.
const _designSymptoms = {
  '2026-11-05': 1,
  '2026-11-06': 2,
  '2026-11-11': 1,
  '2026-11-19': 2,
  '2026-11-20': 3,
  '2026-11-24': 3,
  '2026-11-25': 3,
  '2026-11-26': 2,
  '2026-12-03': 1,
  '2026-12-04': 2,
  '2026-12-09': 1,
  '2026-12-12': 2,
  '2026-12-13': 3,
  '2026-12-17': 1,
  '2026-12-18': 2,
  '2026-12-20': 2,
  '2026-12-21': 3,
  '2026-12-22': 2,
};

Future<void> addCalendarDesign(RegulaDatabase diary) async {
  await addExample(diary);
  final label = (await diary.readLabels()).firstWhere(
    (label) => label.kind == LabelKind.severity,
  );
  for (final MapEntry(key: day, value: severity) in _designSymptoms.entries) {
    await diary.saveDayLabel(
      DayLabel(day: Day.parse(day), labelId: label.id, severity: severity),
    );
  }
}

/// Opens the menu of the pencil button.
Future<void> openMenu(WidgetTester tester) async {
  await tester.tap(
    find.byWidgetPredicate(
      (widget) =>
          widget is RegulaIconButton && widget.glyph == RegulaGlyph.edit,
    ),
  );
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
}

/// Presses the field of the first (0) or the last (1) day.
Future<void> tapField(WidgetTester tester, int index) async {
  await tester.ensureVisible(find.byType(RegulaDateField).at(index));
  await tester.tap(find.byType(RegulaDateField).at(index));
  await tester.pumpAndSettle();
  expect(find.byType(PeriodDayPicker), findsOneWidget);
}

Future<void> previousMonth(WidgetTester tester) async {
  await tester.tap(
    find.descendant(
      of: find.byType(PeriodDayPicker),
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is RegulaIconButton && widget.glyph == RegulaGlyph.back,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// Chooses [day] in the open picker, which must show its month.
Future<void> tapDay(WidgetTester tester, Day day) async {
  final picker = find.byType(PeriodDayPicker);
  final shown = tester.widget<PeriodDayPicker>(picker);
  expect(
    (shown.month.year, shown.month.month),
    (day.year, day.month),
    reason: 'the month in the picker',
  );
  final number = find.descendant(
    of: picker,
    matching: find.text(shown.format.number(day.day)),
  );
  await tester.ensureVisible(number);
  await tester.tap(number);
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
}

/// On the screen of a new period. The sheet for the last day opens by itself,
/// [end] null leaves it without a day.
Future<void> pickDays(WidgetTester tester, Day start, Day? end) async {
  if (find.byType(PeriodDayPicker).evaluate().isEmpty) {
    await tapField(tester, 0);
  }
  await tapDay(tester, start);
  if (end != null) return tapDay(tester, end);
  await tester.tap(find.byType(TextButton).last);
  await tester.pumpAndSettle();
  expect(find.byType(PeriodDayPicker), findsNothing);
}

/// Opens the level of a day of the period.
Future<void> tapRow(WidgetTester tester, int index) async {
  final row = find
      .byWidgetPredicate(
        (widget) => widget is RegulaListRow && widget.onTap != null,
      )
      .at(index);
  await tester.ensureVisible(row);
  await tester.pumpAndSettle();
  await tester.tap(row);
  await tester.pumpAndSettle();
  expect(find.byType(FlowPicker), findsOneWidget);
}

/// Chooses a level in the open sheet.
Future<void> tapLevel(WidgetTester tester, String name) async {
  await tester.tap(
    find.descendant(of: find.byType(FlowPicker), matching: find.text(name)),
  );
  await tester.pumpAndSettle();
  expect(find.byType(FlowPicker), findsNothing);
  expect(tester.takeException(), isNull);
}

/// Spotting on 6 and 8 November, which starts no period, before one from 10 to
/// 12 November. A period on 4 November reaches over all of them.
Future<void> addSpottingChain(RegulaDatabase diary) async {
  for (final day in [Day(2026, 11, 6), Day(2026, 11, 8)]) {
    await diary.saveDayLog(DayLog(day: day, bleeding: Bleeding.spotting));
  }
  await addPeriodOn(diary, Day(2026, 11, 10), const [
    Bleeding.medium,
    Bleeding.medium,
    Bleeding.medium,
  ]);
}
