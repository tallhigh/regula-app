import 'package:flutter_test/flutter_test.dart';
import 'package:regula/data/regula_database.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/records.dart';
import 'package:regula/features/log/log_screen.dart';
import 'package:regula/features/period/period_edit_screen.dart';

import '../../support/golden.dart';
import '../calendar/support.dart';
import '../log/support.dart';

/// Every screen that changes periods, with an answer that would go.
void main() {
  setUpAll(loadAppFonts);

  setUp(() {
    final view =
        TestWidgetsFlutterBinding.instance.platformDispatcher.views.single
          ..physicalSize = goldenSize * goldenPixelRatio
          ..devicePixelRatio = goldenPixelRatio;
    addTearDown(view.reset);
  });

  Future<int> answers(RegulaDatabase diary) async =>
      (await diary.readLongCycleAnswers()).length;

  final answerGoes = tr.periodAnswersRemoved(1);

  testWidgets('Today', (tester) async {
    final app = await pumpToday(tester, prepare: addAnsweredToday);
    final before = await diaryState(app.diary);
    await app.press(tr.flowNone);
    expect(find.text(answerGoes), findsOneWidget);
    await app.press(tr.cancel);
    expect(await diaryState(app.diary), before);
    await app.press(tr.flowNone);
    await app.press(tr.todayPeriodChange);
    expect(await answers(app.diary), 0);
    expect((await app.log(designDay))!.bleeding, Bleeding.none);
  });

  testWidgets('record screen: after a no the form and the draft stay', (
    tester,
  ) async {
    final app = await pumpLog(tester, prepare: addAnsweredToday);
    await app.bleeding(tr.flowNone);
    await app.pain(4);
    await app.draftTime();
    final draft = await app.diary.readLogDraft(designDay);
    expect(draft, isNotNull);
    final before = await diaryState(app.diary);
    await app.save();
    expect(find.text(answerGoes), findsOneWidget);
    await app.press(tr.cancel);
    expect(find.byType(LogScreen), findsOneWidget);
    expect(await diaryState(app.diary), before);
    expect(await app.diary.readLogDraft(designDay), draft);

    await app.save();
    await app.press(tr.todayPeriodChange);
    expect(await answers(app.diary), 0);
    final log = (await app.log(designDay))!;
    expect((log.bleeding, log.pain), (Bleeding.none, 4));
    expect(await app.diary.readLogDraft(designDay), isNull);
  });

  testWidgets('calendar: a start between, and its undo', (tester) async {
    final app = await pumpCalendar(tester, prepare: addAnsweredToday);
    final day = Day(2026, 11, 10);
    final before = await diaryState(app.diary);
    await showDay(tester, day);
    await tester.longPress(dayCell(day));
    await tester.pumpAndSettle();
    expect(find.text(answerGoes), findsOneWidget);
    await app.press(tr.cancel);
    expect(await diaryState(app.diary), before);
    await tester.longPress(dayCell(day));
    await tester.pumpAndSettle();
    await app.press(tr.todayPeriodChange);
    expect(await answers(app.diary), 0);
    await app.press(tr.undo);
    expect(await diaryState(app.diary), before);
    expect(await answers(app.diary), 1);
  });

  testWidgets('calendar: a start that spotting joins to a period', (
    tester,
  ) async {
    final app = await pumpCalendar(tester, prepare: addSpottingChain);
    final before = await diaryState(app.diary);
    await showDay(tester, Day(2026, 11, 4));
    await tester.longPress(dayCell(Day(2026, 11, 4)));
    await tester.pumpAndSettle();
    expect(find.text(tr.periodMergeTitle), findsOneWidget);
    expect(
      find.text(tr.periodMergeSpottingBody('10-12 Kasım')),
      findsOneWidget,
    );
    await app.press(tr.periodMergeNo);
    expect(await diaryState(app.diary), before);
  });

  testWidgets('period editing: another first day', (tester) async {
    final app = await pumpCalendar(tester, prepare: addAnsweredToday);
    await openLastPeriod(tester, app.diary);
    final before = await diaryState(app.diary);
    await tapField(tester, 0);
    await tapDay(tester, designDay.addDays(-1));
    await app.press(tr.save);
    expect(find.text(answerGoes), findsOneWidget);
    await app.press(tr.cancel);
    expect(find.byType(PeriodEditScreen), findsOneWidget);
    expect(await diaryState(app.diary), before);
    await app.press(tr.save);
    await app.press(tr.todayPeriodChange);
    expect(find.byType(PeriodEditScreen), findsNothing);
    expect(find.text(tr.todayPeriodChangeTitle), findsNothing);
    expect(await answers(app.diary), 0);
  });

  testWidgets('deletion, and its undo', (tester) async {
    final app = await pumpCalendar(tester, prepare: addAnsweredToday);
    final before = await diaryState(app.diary);
    // Opened by the calendar, which gets the undo.
    await showDay(tester, designDay);
    await tester.longPress(dayCell(designDay));
    await tester.pumpAndSettle();
    await app.press(tr.periodDelete);
    expect(find.text(answerGoes), findsOneWidget);
    await app.press(tr.cancel);
    expect(find.byType(PeriodEditScreen), findsOneWidget);
    expect(await diaryState(app.diary), before);

    await app.press(tr.periodDelete);
    // The button in the sheet has the same name.
    await tester.tap(find.text(tr.periodDelete).last);
    await tester.pumpAndSettle();
    expect(find.byType(PeriodEditScreen), findsNothing);
    expect(await answers(app.diary), 0);
    await app.press(tr.undo);
    expect(await diaryState(app.diary), before);
    expect(await answers(app.diary), 1);
  });
}
