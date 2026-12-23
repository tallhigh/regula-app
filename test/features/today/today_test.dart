import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/data/regula_database.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/label_catalog.dart';
import 'package:regula/domain/period_rules.dart';
import 'package:regula/domain/records.dart';
import 'package:regula/domain/reminder_schedule.dart';
import 'package:regula/domain/ruler/ruler_data.dart';
import 'package:regula/features/lock/lock_screen.dart';
import 'package:regula/features/log/log_screen.dart';
import 'package:regula/features/period/period_edit_screen.dart';
import 'package:regula/features/privacy/app_lock_screen.dart';
import 'package:regula/features/today/today_data.dart';
import 'package:regula/ui/components/flow_picker.dart';
import 'package:regula/ui/components/severity_chip.dart';
import 'package:regula/ui/ruler/cycle_ruler.dart';
import 'package:regula/ui/theme/regula_metrics.dart';

import '../../data/month_read_benchmark_test.dart' show fillTenYears;
import '../../data/support.dart';
import '../../support/golden.dart';
import 'support.dart';

LocalMoment _at(Day day, [int hour = 9, int minute = 0]) =>
    LocalMoment(day, ClockTime(hour, minute));

int? _shownLevel(WidgetTester tester) =>
    tester.widget<FlowPicker>(find.byType(FlowPicker)).value;

SeverityChip _chip(WidgetTester tester, String label) => tester
    .widgetList<SeverityChip>(find.byType(SeverityChip))
    .singleWhere((chip) => chip.label == label);

void main() {
  setUpAll(loadAppFonts);

  setUp(() {
    final view =
        TestWidgetsFlutterBinding.instance.platformDispatcher.views.single
          ..physicalSize = goldenSize * goldenPixelRatio
          ..devicePixelRatio = goldenPixelRatio;
    addTearDown(view.reset);
  });

  testWidgets('the example of RG-11: day 29, 28 December to 4 January', (
    tester,
  ) async {
    await pumpToday(tester, prepare: addMain);
    for (final text in [
      '22 Aralık Salı',
      '29',
      'döngü günü',
      'Son regl 24-28 Kasım',
      '28 Aralık ile 4 Ocak arasında başlayabilir',
      'Son 6 döngün 29 ile 47 gün sürdü, bu yüzden tek tarih yerine aralık '
          'veriyoruz.',
      'Günün tamamını kaydet',
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    final ruler = tester.widget<CycleRuler>(find.byType(CycleRuler)).data;
    expect((ruler.dayCount, ruler.today), (42, 29));
    expect(ruler.expectedRange!.startDay, 35);
    expect(ruler.expectedRange!.endDay, 42);
  });

  group('bleeding', () {
    testWidgets('one tap in a period stores it, the rest of the day stays', (
      tester,
    ) async {
      final app = await pumpToday(
        tester,
        prepare: (diary) async {
          await addPeriodOn(diary, designDay.addDays(-1), [Bleeding.light]);
          await diary.saveDayLog(
            DayLog(day: designDay, pain: 0, mood: 3, note: 'note'),
          );
        },
      );
      expect(_shownLevel(tester), isNull);
      await app.press(tr.flowMedium);
      final log = (await app.log(designDay))!;
      expect(log.bleeding, Bleeding.medium);
      expect((log.pain, log.mood, log.note), (0, 3, 'note'));
      expect(_shownLevel(tester), Bleeding.medium.index);
      expect(find.text(tr.todayPeriodDay(2)), findsOneWidget);
      expect(find.text(tr.todayNewPeriodTitle), findsNothing);
      expect((await app.diary.readPeriods()).single.end, designDay);
    });

    testWidgets('"none" is stored, tapping it again takes the record away', (
      tester,
    ) async {
      final app = await pumpToday(tester);
      expect(_shownLevel(tester), isNull);
      await app.press(tr.flowNone);
      expect((await app.log(designDay))!.bleeding, Bleeding.none);
      await app.wait();
      await app.press(tr.flowNone);
      expect(await app.log(designDay), isNull);
      expect(_shownLevel(tester), isNull);
    });

    testWidgets('spotting asks nothing and starts no period', (tester) async {
      final app = await pumpToday(tester, prepare: addExample);
      await app.press(tr.flowSpotting);
      expect(find.text(tr.todayNewPeriodTitle), findsNothing);
      expect((await app.log(designDay))!.bleeding, Bleeding.spotting);
      expect(await app.diary.readPeriods(), hasLength(7));
      expect(find.text('29'), findsOneWidget);
    });

    for (final level in [Bleeding.light, Bleeding.medium, Bleeding.heavy]) {
      testWidgets('outside a period: a new one, ${level.name}', (tester) async {
        final app = await pumpToday(tester, prepare: addExample);
        await app.press(
          {
            Bleeding.light: tr.flowLight,
            Bleeding.medium: tr.flowMedium,
            Bleeding.heavy: tr.flowHeavy,
          }[level]!,
        );
        expect(app.diary.logs, isEmpty);
        await app.press(tr.todayNewPeriodYes);
        expect((await app.log(designDay))!.bleeding, level);
        final periods = await app.diary.readPeriods();
        expect(periods, hasLength(8));
        expect(periods.last.start, designDay);
        expect(find.text(tr.todayPeriodDay(1)), findsOneWidget);
      });
    }

    testWidgets('outside a period: in between keeps its level', (tester) async {
      final app = await pumpToday(
        tester,
        prepare: (diary) async {
          await addExample(diary);
          await diary.saveDayLog(
            DayLog(day: designDay, pain: 2, mood: 3, note: 'note'),
          );
        },
      );
      await app.press(tr.flowHeavy);
      expect(find.text(tr.todayInBetweenDetail), findsOneWidget);
      await app.press(tr.todayNewPeriodNo);
      final log = (await app.log(designDay))!;
      expect((log.bleeding, log.notPeriod), (Bleeding.heavy, true));
      expect((log.pain, log.mood, log.note), (2, 3, 'note'));
      expect(_shownLevel(tester), Bleeding.heavy.index);

      // No period, the same cycle day, the same range.
      expect(await app.diary.readPeriods(), hasLength(7));
      expect(find.text('29'), findsOneWidget);
      expect(find.text('Son regl 24-28 Kasım'), findsOneWidget);
      expect(find.text(tr.todayPeriodDay(1)), findsNothing);
      expect(
        find.text('28 Aralık ile 4 Ocak arasında başlayabilir'),
        findsOneWidget,
      );
      // A bar on the ruler all the same.
      final ruler = tester.widget<CycleRuler>(find.byType(CycleRuler)).data;
      expect(ruler.bleedingOn(29), RulerBleeding.heavy);
      expect(ruler.today, 29);
      expect(ruler.summary.bleedingDays, 6);
    });

    Future<void> addInBetween(RegulaDatabase diary) async {
      await addExample(diary);
      await diary.saveDayLog(
        DayLog(
          day: designDay,
          bleeding: Bleeding.light,
          notPeriod: true,
          pain: 2,
          note: 'note',
        ),
      );
    }

    testWidgets('in between: another level keeps the answer', (tester) async {
      final app = await pumpToday(tester, prepare: addInBetween);
      for (final (text, level) in [
        (tr.flowHeavy, Bleeding.heavy),
        (tr.flowSpotting, Bleeding.spotting),
        (tr.flowMedium, Bleeding.medium),
      ]) {
        await app.press(text);
        await app.wait();
        expect(find.text(tr.todayNewPeriodTitle), findsNothing);
        final log = (await app.log(designDay))!;
        expect((log.bleeding, log.notPeriod), (level, true));
        expect((log.pain, log.note), (2, 'note'));
        expect(await app.diary.readPeriods(), hasLength(7));
      }
    });

    for (final (how, text) in [
      ('"none"', tr.flowNone),
      ('the same level', tr.flowLight),
    ]) {
      testWidgets('in between: $how ends it, then it is asked again', (
        tester,
      ) async {
        final app = await pumpToday(tester, prepare: addInBetween);
        await app.press(text);
        await app.wait();
        final log = (await app.log(designDay))!;
        expect(log.notPeriod, isFalse);
        expect(log.bleeding, text == tr.flowNone ? Bleeding.none : null);
        expect((log.pain, log.note), (2, 'note'));
        await app.press(tr.flowMedium);
        expect(find.text(tr.todayNewPeriodTitle), findsOneWidget);
        await app.press(tr.todayNewPeriodYes);
        final after = (await app.log(designDay))!;
        expect((after.bleeding, after.notPeriod), (Bleeding.medium, false));
        expect(await app.diary.readPeriods(), hasLength(8));
      });
    }

    testWidgets('in between: a label leaves the day record alone', (
      tester,
    ) async {
      final app = await pumpToday(tester, prepare: addInBetween);
      await app.press(tr.labelCramps);
      expect(app.diary.logs, isEmpty);
      expect((await app.log(designDay))!.notPeriod, isTrue);
    });

    test('a changed day never asks about unflagged or cleared days', () async {
      // Only entering or moving a period can do that, see `_changePeriods`.
      final diary = TestDiary();
      addTearDown(diary.close);
      await addPeriodWithNote(diary);
      await diary.saveDayLog(
        DayLog(
          day: designDay.addDays(-2),
          bleeding: Bleeding.heavy,
          notPeriod: true,
        ),
      );
      final log = await readDayLog(diary, designDay);
      final result = await diary.saveDayLog(
        log.copyWith(bleeding: () => Bleeding.none),
      );
      final needed = result as ConfirmationNeeded;
      expect(needed.removed, isNotEmpty);
      expect(needed.unflaggedDays, isEmpty);
      expect(needed.clearedDays, isEmpty);
    });

    testWidgets('outside a period: leaving the question writes nothing', (
      tester,
    ) async {
      final app = await pumpToday(tester, prepare: addMain);
      await app.press(tr.flowHeavy);
      await app.press(tr.cancel);
      expect(app.diary.logs, isEmpty);
      await app.wait();
      await app.press(tr.flowHeavy);
      // Beside the sheet.
      await tester.tapAt(const Offset(200, 60));
      await tester.pumpAndSettle();
      expect(find.text(tr.todayNewPeriodTitle), findsNothing);
      expect(app.diary.logs, isEmpty);
      expect((await app.log(designDay))!.bleeding, Bleeding.none);
      expect(_shownLevel(tester), Bleeding.none.index);
      // Only the record that was there from the start.
      expect(app.reminders.noted, 1);
    });

    testWidgets('one day apart still belongs to the period', (tester) async {
      final app = await pumpToday(
        tester,
        prepare: (diary) =>
            addPeriodOn(diary, designDay.addDays(-2), [Bleeding.light]),
      );
      await app.press(tr.flowLight);
      expect(find.text(tr.todayNewPeriodTitle), findsNothing);
      expect(await app.diary.readPeriods(), hasLength(1));
    });

    testWidgets('losing a note is asked first', (tester) async {
      final app = await pumpToday(tester, prepare: addPeriodWithNote);
      await app.press(tr.flowNone);
      expect(find.text(tr.todayPeriodRemoved), findsOneWidget);
      await app.press(tr.cancel);
      expect(await app.diary.readPeriods(), hasLength(8));
      expect((await app.log(designDay))!.bleeding, Bleeding.medium);
      await app.press(tr.flowNone);
      await app.press(tr.todayPeriodChange);
      expect(await app.diary.readPeriods(), hasLength(7));
      expect((await app.log(designDay))!.bleeding, Bleeding.none);
    });

    testWidgets('a write that fails: a text, nothing else changes', (
      tester,
    ) async {
      final app = await pumpToday(tester, prepare: addMain);
      app.diary.writeBroken = true;
      await app.press(tr.flowSpotting);
      expect(find.text(tr.saveFailed), findsOneWidget);
      expect(_shownLevel(tester), Bleeding.none.index);
      app.diary.writeBroken = false;
      await app.wait();
      await app.press(tr.flowSpotting);
      expect(find.text(tr.saveFailed), findsNothing);
      expect(_shownLevel(tester), Bleeding.spotting.index);
    });

    testWidgets('a double tap writes once', (tester) async {
      final app = await pumpToday(tester);
      final spotting = find.text(tr.flowSpotting);
      await tester.ensureVisible(spotting);
      await tester.pumpAndSettle();
      // While the first one is being written.
      app.diary.writeGate = Completer<void>();
      await tester.tap(spotting);
      await tester.pump();
      await tester.tap(spotting);
      await tester.pump();
      app.diary.writeGate!.complete();
      app.diary.writeGate = null;
      await tester.pump(const Duration(milliseconds: 100));
      // Right after it.
      await tester.tap(spotting);
      await tester.pumpAndSettle();
      expect(app.diary.logs, hasLength(1));
      expect((await app.log(designDay))!.bleeding, Bleeding.spotting);
    });

    testWidgets('three quick levels: the last one stays', (tester) async {
      final app = await pumpToday(
        tester,
        prepare: (diary) =>
            addPeriodOn(diary, designDay.addDays(-1), [Bleeding.light]),
      );
      await tester.ensureVisible(find.text(tr.flowHeavy));
      await tester.pumpAndSettle();
      for (final text in [tr.flowHeavy, tr.flowLight, tr.flowMedium]) {
        await tester.tap(find.text(text));
        await tester.pump(const Duration(milliseconds: 150));
      }
      await tester.pumpAndSettle();
      expect((await app.log(designDay))!.bleeding, Bleeding.medium);
      expect(_shownLevel(tester), Bleeding.medium.index);
    });

    for (var seed = 0; seed < 20; seed++) {
      testWidgets('quick taps, the last one wins: $seed', (tester) async {
        final random = Random(seed);
        final app = await pumpToday(
          tester,
          prepare: (diary) =>
              addPeriodOn(diary, designDay.addDays(-1), [Bleeding.light]),
        );
        app.diary.writeTime = Duration(milliseconds: random.nextInt(500));
        await tester.ensureVisible(find.text(tr.flowHeavy));
        await tester.pumpAndSettle();
        final texts = [
          tr.flowNone,
          tr.flowSpotting,
          tr.flowLight,
          tr.flowMedium,
          tr.flowHeavy,
        ];
        var tapped = 0;
        for (var n = 2 + random.nextInt(8); n > 0; n--) {
          tapped = random.nextInt(5);
          await tester.tap(find.text(texts[tapped]));
          await tester.pump(Duration(milliseconds: random.nextInt(250)));
        }
        for (var i = 0; i < 20; i++) {
          await tester.pump(const Duration(milliseconds: 500));
        }
        await tester.pumpAndSettle();
        expect(find.text(tr.todayNewPeriodTitle), findsNothing);
        expect((await app.log(designDay))!.bleeding!.index, tapped);
        expect(_shownLevel(tester), tapped);
      });
    }

    testWidgets('only the last of quick taps is asked about', (tester) async {
      final app = await pumpToday(tester, prepare: addExample);
      await tester.ensureVisible(find.text(tr.flowHeavy));
      await tester.pumpAndSettle();
      app.diary.writeTime = const Duration(milliseconds: 400);
      for (final text in [tr.flowSpotting, tr.flowHeavy, tr.flowLight]) {
        await tester.tap(find.text(text));
        await tester.pump(const Duration(milliseconds: 50));
      }
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(find.text(tr.todayNewPeriodTitle), findsOneWidget);
      app.diary.writeTime = Duration.zero;
      await app.press(tr.todayNewPeriodYes);
      expect(find.text(tr.todayNewPeriodTitle), findsNothing);
      expect(
        [for (final log in app.diary.logs) log.bleeding],
        [Bleeding.spotting, Bleeding.light],
      );
      expect(_shownLevel(tester), Bleeding.light.index);
    });

    testWidgets('a double tap on an answer closes only the question', (
      tester,
    ) async {
      final app = await pumpToday(tester, prepare: addExample);
      await app.press(tr.flowHeavy);
      final yes = find.text(tr.todayNewPeriodYes);
      await tester.tap(yes);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(yes, warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(app.diary.logs, hasLength(1));
      expect(find.byType(FlowPicker), findsOneWidget);
    });
  });

  group('quick labels', () {
    testWidgets('each tap is stored at once, quick ones in order', (
      tester,
    ) async {
      final app = await pumpToday(tester, prepare: addMain);
      final acne = find.text(tr.labelAcne);
      await tester.ensureVisible(acne);
      await tester.pumpAndSettle();
      for (var i = 0; i < 2; i++) {
        await tester.tap(acne);
        await tester.pump();
      }
      await tester.pumpAndSettle();
      expect(app.diary.labelWrites, [1, 2]);
      expect(_chip(tester, tr.labelAcne).severity, 2);
      final records = await app.diary.readDayLabels(designDay);
      expect(records, hasLength(3));

      // The third is "strong", the fourth takes the record away.
      await app.press(tr.labelAcne);
      await app.press(tr.labelAcne);
      expect(await app.diary.readDayLabels(designDay), hasLength(2));
      expect(_chip(tester, tr.labelAcne).severity, isNull);
    });

    testWidgets('they keep their places while they are used', (tester) async {
      final app = await pumpToday(
        tester,
        prepare: (diary) => diary.setUpLabels({TrackingTopic.irregularCycle}),
      );
      List<String> names() => [
        for (final chip in tester.widgetList<SeverityChip>(
          find.byType(SeverityChip),
        ))
          chip.label,
      ];
      final before = names();
      expect(before, [tr.labelCramps, tr.labelFatigue, tr.labelHeadache]);
      await app.press(tr.labelHeadache);
      expect(names(), before);
    });

    testWidgets('a label without a severity, and a kept duration', (
      tester,
    ) async {
      final app = await pumpToday(
        tester,
        prepare: (diary) async {
          await diary.setUpLabels({TrackingTopic.irregularCycle});
          for (final label in await diary.readLabels()) {
            await diary.setLabelEnabled(
              label.id,
              enabled: {
                BuiltInLabel.stress.name,
                BuiltInLabel.headache.name,
              }.contains(label.key),
            );
            if (label.key == BuiltInLabel.headache.name) {
              await diary.saveDayLabel(
                DayLabel(
                  day: designDay,
                  labelId: label.id,
                  severity: 1,
                  durationMinutes: 90,
                ),
              );
            }
          }
        },
      );
      await app.press(tr.labelHeadache);
      final headache = (await app.diary.readDayLabels(designDay)).single;
      expect((headache.severity, headache.durationMinutes), (2, 90));
      await app.press(tr.labelStress);
      final records = await app.diary.readDayLabels(designDay);
      expect(records, hasLength(2));
      await app.press(tr.labelStress);
      expect(await app.diary.readDayLabels(designDay), hasLength(1));
    });

    testWidgets('a write that fails takes the chip back', (tester) async {
      final app = await pumpToday(tester, prepare: addMain);
      app.diary.writeBroken = true;
      await app.press(tr.labelAcne);
      expect(find.text(tr.saveFailed), findsOneWidget);
      expect(_chip(tester, tr.labelAcne).severity, isNull);
    });
  });

  group('the day', () {
    testWidgets('changes at midnight and when the clock is set back', (
      tester,
    ) async {
      final app = await pumpToday(tester, prepare: addMain);
      app.now = _at(designDay, 23, 59);
      final reads = app.diary.reads;
      await tester.pump(const Duration(minutes: 1));
      await tester.pumpAndSettle();
      expect(app.diary.reads, reads);
      expect(find.text('29'), findsOneWidget);

      app.now = _at(designDay.addDays(1), 0, 0);
      await tester.pump(const Duration(minutes: 1));
      await tester.pumpAndSettle();
      expect(find.text('23 Aralık Çarşamba'), findsOneWidget);
      expect(find.text('30'), findsOneWidget);
      expect(_shownLevel(tester), isNull);
      expect(_chip(tester, tr.labelCramps).severity, isNull);

      app.now = _at(designDay.addDays(-1));
      await tester.pump(const Duration(minutes: 1));
      await tester.pumpAndSettle();
      expect(find.text('28'), findsNWidgets(1));
      expect(find.text('21 Aralık Pazartesi'), findsOneWidget);

      // Before every period.
      app.now = _at(Day(2020, 1, 1));
      await tester.pump(const Duration(minutes: 1));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text(tr.todayEmptyTitle), findsOneWidget);
    });

    testWidgets('changes at once when the app comes back', (tester) async {
      final app = await pumpToday(tester, prepare: addMain);
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      app.now = _at(designDay.addDays(3));
      // No timer runs in the background.
      await tester.pump(const Duration(hours: 1));
      expect(app.diary.reads, 1);
      for (final state in [
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pumpAndSettle();
      expect(find.text('32'), findsOneWidget);
      expect(find.text('25 Aralık Cuma'), findsOneWidget);
    });

    /// Ten seconds after midnight, before the screen has looked at the clock.
    Future<void> passMidnight(WidgetTester tester, TodayApp app) async {
      app.now = _at(designDay.addDays(1), 0, 0);
      await tester.pump(const Duration(seconds: 10));
    }

    final nextDay = find.text('23 Aralık Çarşamba');

    Future<void> expectNothingWritten(TodayApp app) async {
      expect(app.diary.logs, isEmpty);
      expect(app.diary.labelWrites, isEmpty);
      expect(await app.log(designDay.addDays(1)), isNull);
      expect(nextDay, findsOneWidget);
    }

    testWidgets('after midnight a bleeding tap only shows the new day', (
      tester,
    ) async {
      final app = await pumpToday(tester);
      await passMidnight(tester, app);
      await app.press(tr.flowSpotting);
      await expectNothingWritten(app);
      expect(await app.log(designDay), isNull);
      // The next tap counts, for the new day.
      await app.wait();
      await app.press(tr.flowSpotting);
      expect(await app.log(designDay), isNull);
      expect(
        (await app.log(designDay.addDays(1)))!.bleeding,
        Bleeding.spotting,
      );
    });

    testWidgets('after midnight a label tap only shows the new day', (
      tester,
    ) async {
      final app = await pumpToday(tester, prepare: addMain);
      await passMidnight(tester, app);
      await app.press(tr.labelAcne);
      await expectNothingWritten(app);
      expect(await app.diary.readDayLabels(designDay), hasLength(2));
      expect(_chip(tester, tr.labelAcne).severity, isNull);
    });

    for (final answer in [tr.todayNewPeriodYes, tr.todayNewPeriodNo]) {
      testWidgets('after midnight an answer writes nothing: $answer', (
        tester,
      ) async {
        final app = await pumpToday(tester, prepare: addExample);
        await app.press(tr.flowHeavy);
        await passMidnight(tester, app);
        await app.press(answer);
        await expectNothingWritten(app);
        expect(await app.diary.readPeriods(), hasLength(7));
      });
    }

    testWidgets('after midnight agreeing to a loss writes nothing', (
      tester,
    ) async {
      final app = await pumpToday(tester, prepare: addPeriodWithNote);
      await app.press(tr.flowNone);
      await passMidnight(tester, app);
      await app.press(tr.todayPeriodChange);
      expect((await app.log(designDay))!.bleeding, Bleeding.medium);
      expect(await app.diary.readPeriods(), hasLength(8));
      expect(nextDay, findsOneWidget);
    });

    testWidgets('an open question closes when the day changes', (tester) async {
      for (final (prepare, level, question) in [
        (addExample, tr.flowHeavy, tr.todayNewPeriodTitle),
        (addPeriodWithNote, tr.flowNone, tr.todayPeriodChangeTitle),
      ]) {
        final app = await pumpToday(tester, prepare: prepare);
        final before = (await app.log(designDay))?.bleeding;
        await app.press(level);
        expect(find.text(question), findsOneWidget);
        app.now = _at(designDay.addDays(1), 0, 0);
        await tester.pump(const Duration(minutes: 1));
        await tester.pumpAndSettle();
        expect(find.text(question), findsNothing);
        expect(nextDay, findsOneWidget);
        expect((await app.log(designDay))?.bleeding, before);
        expect(await app.log(designDay.addDays(1)), isNull);
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('after midnight the log opens on the new day', (tester) async {
      final app = await pumpToday(tester);
      await passMidnight(tester, app);
      await app.press(tr.todayLogWholeDay);
      expect(
        tester.widget<LogScreen>(find.byType(LogScreen)).day,
        designDay.addDays(1),
      );
    });

    testWidgets('a failed write is not told on the next day', (tester) async {
      final app = await pumpToday(tester);
      app.diary.writeBroken = true;
      await app.press(tr.flowNone);
      expect(find.text(tr.saveFailed), findsOneWidget);
      app.now = _at(designDay.addDays(1));
      await tester.pump(const Duration(minutes: 1));
      await tester.pumpAndSettle();
      expect(nextDay, findsOneWidget);
      expect(find.text(tr.saveFailed), findsNothing);
    });

    testWidgets('a failed write is not told after coming back', (tester) async {
      final app = await pumpToday(tester);
      app.diary.writeBroken = true;
      await app.press(tr.flowNone);
      await app.press(tr.tabCalendar);
      await app.press(tr.tabToday);
      expect(find.text(tr.saveFailed), findsNothing);
    });
  });

  group('reminder', () {
    testWidgets('knows about a record that is already there', (tester) async {
      final app = await pumpToday(tester, prepare: addMain);
      expect(app.reminders.noted, 1);
    });

    testWidgets('knows about a new record, not about a removed one', (
      tester,
    ) async {
      final app = await pumpToday(tester);
      expect(app.reminders.noted, 0);
      await app.press(tr.flowNone);
      expect(app.reminders.noted, greaterThan(0));
      final noted = app.reminders.noted;
      await app.wait();
      await app.press(tr.flowNone);
      expect(app.reminders.noted, noted);
      expect(app.reminders.asked, 0);
    });
  });

  group('ways out', () {
    testWidgets('a double tap opens one screen', (tester) async {
      await pumpToday(tester);
      for (final (text, screen) in [
        (tr.todayAddPeriod, PeriodEditScreen),
        (tr.todayLogWholeDay, LogScreen),
      ]) {
        await tester.ensureVisible(find.text(text));
        await tester.pumpAndSettle();
        await tester.tap(find.text(text));
        await tester.tap(find.text(text));
        await tester.pumpAndSettle();
        expect(find.byType(screen), findsOneWidget);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.byType(screen, skipOffstage: false), findsNothing);
      }
    });

    testWidgets('coming back reads the diary again', (tester) async {
      final app = await pumpToday(tester);
      await app.press(tr.todayAddPeriod);
      await app.diary.addPeriod(designDay.addDays(-9), designDay.addDays(-5));
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('10'), findsOneWidget);
      // From another tab as well.
      await app.press(tr.tabCalendar);
      await app.diary.addPeriod(designDay, designDay);
      await app.press(tr.tabToday);
      expect(find.text('1'), findsOneWidget);
    });

    testWidgets('the lock locks with a PIN', (tester) async {
      final app = await pumpToday(tester, prepare: addMain);
      await tester.tap(find.bySemanticsLabel(tr.lockDiary));
      await tester.pumpAndSettle();
      expect(app.session.locks, 1);
      expect(find.byType(LockScreen), findsOneWidget);
    });

    testWidgets('without a PIN it leads to the screen for one', (tester) async {
      await pumpToday(tester, hasPin: false);
      await tester.tap(find.bySemanticsLabel(tr.lockDiary));
      await tester.pumpAndSettle();
      expect(find.byType(AppLockScreen), findsOneWidget);
    });

    testWidgets('predictions can be turned on here', (tester) async {
      final app = await pumpToday(
        tester,
        prepare: (diary) async {
          await addMain(diary);
          await diary.writeShowPredictions(false);
        },
      );
      expect(find.textContaining('Ocak'), findsNothing);
      await app.press(tr.todayPredictionsOn);
      expect(await app.diary.readShowPredictions(), isTrue);
      expect(find.textContaining('4 Ocak'), findsOneWidget);
    });
  });

  testWidgets('a diary that cannot be read can be tried again', (tester) async {
    final app = await pumpToday(
      tester,
      prepare: (diary) async => diary.readBroken = true,
    );
    expect(find.text(tr.loadFailed), findsOneWidget);
    app.diary.readBroken = false;
    await app.press(tr.tryAgain);
    expect(find.text(tr.todayEmptyTitle), findsOneWidget);
  });

  group('ruler', () {
    Future<CycleRulerData?> ruler(
      Future<void> Function(TestDiary) prepare,
    ) async {
      final diary = TestDiary();
      addTearDown(diary.close);
      await prepare(diary);
      return (await readToday(diary, designDay)).ruler;
    }

    test(
      'days entered by hand get the lowest bar, a level comes first',
      () async {
        final data = (await ruler((diary) async {
          await diary.addPeriod(Day(2026, 11, 28), Day(2026, 12, 2));
          await diary.saveDayLog(
            DayLog(day: Day(2026, 12, 1), bleeding: Bleeding.heavy),
          );
          await diary.saveDayLog(
            DayLog(day: Day(2026, 11, 30), bleeding: Bleeding.none),
          );
        }))!;
        expect(data.bleeding.take(6), [
          RulerBleeding.spotting,
          RulerBleeding.spotting,
          RulerBleeding.none,
          RulerBleeding.heavy,
          RulerBleeding.spotting,
          null,
        ]);
        expect((data.today, data.dayCount), (25, 42));
      },
    );

    test('grows with a long cycle, up to a limit', () async {
      Future<CycleRulerData?> after(int days) => ruler(
        (diary) => diary.addPeriod(
          designDay.addDays(1 - days),
          designDay.addDays(1 - days),
        ),
      );
      expect((await after(43))!.dayCount, 49);
      expect((await after(maxRulerDays))!.dayCount, maxRulerDays);
      expect(await after(maxRulerDays + 1), isNull);
    });
  });

  testWidgets('a very long cycle fits without a ruler', (tester) async {
    await pumpToday(
      tester,
      prepare: (diary) => diary.addPeriod(Day(2022, 1, 1), Day(2022, 1, 5)),
    );
    expect(find.byType(CycleRuler), findsNothing);
    expect(find.text('1.817'), findsOneWidget);
  });

  group('screen reader', () {
    testWidgets('reads day, range and card in this order', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpToday(tester, prepare: addMain);
      final labels = [
        for (final node in tester.semantics.simulatedAccessibilityTraversal())
          node.label,
      ];
      final order = [
        '22 Aralık Salı',
        'Günlüğü kilitle',
        'Döngünün 29. günü',
        'Son regl 24-28 Kasım',
        'Döngünün 29. günü, 5 gün kanama, beklenen aralık 35. ile 42. gün '
            'arası.',
        '28 Aralık ile 4 Ocak arasında başlayabilir',
        'Bugün kanama var mı?',
        'Yok',
        'Kramp',
        'Günün tamamını kaydet',
      ];
      expect(labels.where(order.contains).toList(), order);
      expect(
        tester.getSemantics(find.text(tr.flowNone)),
        isSemantics(isChecked: true, isInMutuallyExclusiveGroup: true),
      );
      expect(
        tester.getSemantics(find.text(tr.flowHeavy)),
        isSemantics(isChecked: false),
      );
      handle.dispose();
    });

    for (final days in [1, 7, 8, 40]) {
      testWidgets('the ruler expects nothing $days days after the range', (
        tester,
      ) async {
        final handle = tester.ensureSemantics();
        await pumpToday(
          tester,
          day: Day(2027, 1, 4).addDays(days),
          prepare: addExample,
        );
        expect(
          find.bySemanticsLabel(tr.rulerRunning(42 + days, 5)),
          findsOneWidget,
        );
        handle.dispose();
      });
    }

    testWidgets('names the empty ruler', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpToday(tester);
      expect(find.bySemanticsLabel(tr.todayEmptyRuler), findsOneWidget);
      handle.dispose();
    });
  });

  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets('touch targets', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpToday(
        tester,
        prepare: (diary) async {
          await addMain(diary);
          await diary.writeShowPredictions(false);
        },
      );
      void check(SemanticsNode node) {
        if (node.getSemanticsData().hasAction(SemanticsAction.tap)) {
          final size = MatrixUtils.transformRect(
            node.transform ?? Matrix4.identity(),
            node.rect,
          ).size;
          expect(
            size.shortestSide,
            greaterThanOrEqualTo(RegulaSpace.touchTarget - 0.01),
            reason: node.label,
          );
        }
        node.visitChildren((child) {
          check(child);
          return true;
        });
      }

      check(tester.semantics.find(find.byType(Scaffold).first));
      handle.dispose();
    }, variant: TargetPlatformVariant.only(platform));
  }

  test('ten years of an encrypted diary are read in under a second', () async {
    final diary = await RegulaDatabase.open(tempDatabaseFile(), testKey());
    addTearDown(diary.close);
    await fillTenYears(diary);
    final watch = Stopwatch()..start();
    final data = await readToday(diary, designDay);
    watch.stop();
    // ignore: avoid_print
    print('readToday, ten years: ${watch.elapsedMicroseconds / 1000} ms');
    expect(data.cycleDay, isNotNull);
    expect(watch.elapsed, lessThan(const Duration(seconds: 1)));
  });

  test('knows nothing about plans or permissions', () {
    for (final file in Directory('lib/features/today').listSync()) {
      final source = (file as File).readAsStringSync();
      expect(source, isNot(contains('services/purchases')));
      expect(source, isNot(contains('domain/entitlement')));
      expect(source, isNot(contains('enableDailyReminder')));
      expect(source, isNot(contains('requestAccess')));
    }
  });
}
