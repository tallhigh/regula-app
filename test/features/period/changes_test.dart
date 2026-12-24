import 'package:flutter_test/flutter_test.dart';
import 'package:regula/domain/cycle.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/period_rules.dart';
import 'package:regula/domain/prediction.dart';
import 'package:regula/domain/records.dart';
import 'package:regula/features/period/period_changes.dart';

import '../calendar/support.dart';

Future<bool> _never(ConfirmationNeeded needed) async =>
    fail('no question expected');

Future<bool> _yes(ConfirmationNeeded needed) async => true;

void main() {
  late TestDiary diary;
  setUp(() => diary = TestDiary());
  tearDown(() => diary.close());

  final start = Day(2026, 11, 24);
  final range = DayRange(start, Day(2026, 11, 28));
  Future<Period> last() async => (await diary.readPeriods()).last;
  Future<DayLog?> logOf(Day day) async => (await diary.readMonth(
    day.year,
    day.month,
  )).dayLogs.where((log) => log.day == day).firstOrNull;

  group('undo brings back', () {
    final kinds = <String, Future<void> Function()>{
      'levels only': () => addPeriodOn(diary, start),
      'marks only': () => diary.addPeriod(range.start, range.end),
      'marks and levels, spotting first': () async {
        await diary.addPeriod(range.start, range.end);
        await diary.saveDayLog(DayLog(day: start, bleeding: Bleeding.spotting));
        await diary.saveDayLog(
          DayLog(day: start.addDays(2), bleeding: Bleeding.heavy, pain: 4),
        );
      },
      'an empty day in the middle': () => addPeriodOn(diary, start, const [
        Bleeding.medium,
        Bleeding.none,
        Bleeding.light,
      ]),
      'bleeding in between in the middle': () async {
        await addPeriodOn(diary, start, const [Bleeding.medium]);
        await addPeriodOn(diary, start.addDays(2), const [Bleeding.light]);
        await diary.saveDayLog(
          DayLog(
            day: start.addDays(1),
            bleeding: Bleeding.spotting,
            notPeriod: true,
          ),
        );
      },
      'the other values of the days': () async {
        await addPeriodOn(diary, start);
        await diary.saveDayLog(
          (await logOf(start))!.copyWith(
            pain: () => 0,
            mood: () => 2,
            sleepMinutes: () => 400,
            note: () => 'note',
          ),
        );
      },
    };
    for (final MapEntry(key: name, value: prepare) in kinds.entries) {
      test(name, () async {
        // 100 days before, with an answer about the long cycle between.
        await addPeriodOn(diary, start.addDays(-100));
        await prepare();
        await diary.savePeriodDetails(
          (await last()).id,
          note: 'period note',
          excludedFromPrediction: true,
        );
        final cycle = completedCycles(await diary.readPeriods()).single;
        await diary.saveLongCycleAnswer(cycle, LongCycleAnswer.include);
        final before = await diaryState(diary);

        final deleted = (await PeriodUndo.delete(
          diary,
          (await last()).id,
          agree: _yes,
        ))!;
        expect(await diary.readPeriods(), hasLength(1));
        expect(await diary.readLongCycleAnswers(), isEmpty);
        await deleted.restore(diary);
        expect(await diaryState(diary), before);
      });
    }

    test(
      'nothing if a level was recorded since then, and loses none',
      () async {
        await addPeriodOn(diary, start);
        final deleted = (await PeriodUndo.delete(
          diary,
          (await last()).id,
          agree: _yes,
        ))!;
        await diary.saveDayLog(
          DayLog(day: start, bleeding: Bleeding.heavy, pain: 3),
        );
        final now = await diaryState(diary);
        await deleted.restore(diary);
        expect(await diaryState(diary), now);
      },
    );

    test('and other values recorded since then stay', () async {
      await addPeriodOn(diary, start);
      final deleted = (await PeriodUndo.delete(
        diary,
        (await last()).id,
        agree: _yes,
      ))!;
      await diary.saveDayLog(DayLog(day: start, pain: 3));
      await deleted.restore(diary);
      final log = (await logOf(start))!;
      expect((log.bleeding, log.pain), (designLevels.first, 3));
      expect((await last()).end, range.end);
    });
  });

  group('save', () {
    test('a level keeps the other values of the day', () async {
      await addPeriodOn(diary, start);
      await diary.saveDayLog(
        (await logOf(start))!.copyWith(pain: () => 3, note: () => 'note'),
      );
      final id = (await last()).id;
      await savePeriod(
        diary,
        id: id,
        range: range,
        levels: {start: Bleeding.heavy},
        excluded: null,
        agree: _never,
      );
      final log = (await logOf(start))!;
      expect((log.bleeding, log.pain, log.note), (Bleeding.heavy, 3, 'note'));
      expect((await last()).id, id);
    });

    for (final (name, level) in [
      ('no level', null),
      ('spotting', Bleeding.spotting),
    ]) {
      test('$name on the first day keeps the dates and the details', () async {
        for (final length in [1, 5]) {
          await addPeriodOn(diary, start, designLevels.take(length).toList());
          final old = await last();
          await diary.savePeriodDetails(
            old.id,
            note: 'note',
            excludedFromPrediction: true,
          );
          await savePeriod(
            diary,
            id: old.id,
            range: old.range,
            levels: {start: level},
            excluded: null,
            agree: _never,
          );
          final period = (await diary.readPeriods()).single;
          expect(period.start, start);
          expect(period.end, old.end);
          expect((period.note, period.excludedFromPrediction), ('note', true));
          expect((await logOf(start))?.bleeding, level);
          await diary.deletePeriod(period.id, confirmed: true);
        }
      });
    }

    test('a chosen level replaces "none" without a question', () async {
      await diary.saveDayLog(DayLog(day: start, bleeding: Bleeding.none));
      await savePeriod(
        diary,
        id: null,
        range: range,
        levels: {start: Bleeding.light},
        excluded: true,
        agree: _never,
      );
      final period = await last();
      expect((period.start, period.end), (range.start, range.end));
      expect(period.excludedFromPrediction, isTrue);
    });

    for (final (name, level) in [
      ('spotting', Bleeding.spotting),
      ('no level', null),
    ]) {
      test('$name on the first day keeps the long cycle answers', () async {
        await addPeriodOn(diary, Day(2026, 1, 1), designLevels.sublist(0, 4));
        await addPeriodOn(diary, Day(2026, 6, 1));
        await addPeriodOn(diary, Day(2026, 10, 1), designLevels.sublist(0, 3));
        for (final cycle in completedCycles(await diary.readPeriods())) {
          await diary.saveLongCycleAnswer(cycle, LongCycleAnswer.include);
        }
        final before = await diary.readLongCycleAnswers();
        expect(before, hasLength(2));
        final june = (await diary.readPeriods())[1];
        await savePeriod(
          diary,
          id: june.id,
          range: june.range,
          levels: {june.start: level},
          excluded: null,
          agree: _never,
        );
        expect(await diary.readLongCycleAnswers(), before);
      });
    }

    test('"none" before spotting moves the period, it does not go', () async {
      await addPeriodOn(diary, start, const [
        Bleeding.medium,
        Bleeding.spotting,
        Bleeding.spotting,
      ]);
      final old = await last();
      await diary.savePeriodDetails(
        old.id,
        note: 'note',
        excludedFromPrediction: true,
      );
      await savePeriod(
        diary,
        id: old.id,
        range: old.range,
        levels: {start: Bleeding.none},
        excluded: null,
        agree: _never,
      );
      final period = (await diary.readPeriods()).single;
      expect((period.start, period.end), (start.addDays(1), old.end));
      expect((period.note, period.excludedFromPrediction), ('note', true));
      expect((await logOf(start))!.bleeding, Bleeding.none);
      expect((await logOf(period.start))!.bleeding, Bleeding.spotting);
    });

    for (final (name, first, last) in <(String, Bleeding?, Bleeding?)>[
      ('"none" in the middle, bleeding last', Bleeding.medium, Bleeding.medium),
      ('"none" in the middle, no level last', Bleeding.medium, null),
      ('"none" in the middle, no level first', null, Bleeding.medium),
    ]) {
      test('$name: every part stays excluded', () async {
        await addPeriodOn(diary, start, const [
          Bleeding.medium,
          Bleeding.medium,
          Bleeding.medium,
          Bleeding.spotting,
        ]);
        final old = (await diary.readPeriods()).last;
        await diary.savePeriodDetails(
          old.id,
          note: 'note',
          excludedFromPrediction: true,
        );
        await savePeriod(
          diary,
          id: old.id,
          range: old.range,
          levels: {
            if (first == null) start: null,
            start.addDays(1): Bleeding.none,
            start.addDays(2): Bleeding.none,
            old.end: last,
          },
          excluded: null,
          agree: _never,
        );
        expect(
          [
            for (final p in await diary.readPeriods())
              (p.start, p.end, p.note, p.excludedFromPrediction),
          ],
          [(start, start, 'note', true), (old.end, old.end, null, true)],
        );
      });
    }

    test('a choice made while it is split counts for every part', () async {
      await addPeriodOn(diary, start, const [
        Bleeding.medium,
        Bleeding.medium,
        Bleeding.medium,
        Bleeding.medium,
      ]);
      final old = await last();
      await diary.savePeriodDetails(
        old.id,
        note: null,
        excludedFromPrediction: true,
      );
      await savePeriod(
        diary,
        id: old.id,
        range: old.range,
        levels: {
          start.addDays(1): Bleeding.none,
          start.addDays(2): Bleeding.none,
        },
        excluded: false,
        agree: _never,
      );
      expect(
        [for (final p in await diary.readPeriods()) p.excludedFromPrediction],
        [false, false],
      );
    });

    test('a first day that loses its level stays the first by hand', () async {
      await addPeriodOn(diary, start, const [
        Bleeding.medium,
        Bleeding.spotting,
      ]);
      final old = await last();
      await savePeriod(
        diary,
        id: old.id,
        range: old.range,
        levels: {start: null},
        excluded: null,
        agree: _never,
      );
      final period = (await diary.readPeriods()).single;
      expect((period.start, period.end), (old.start, old.end));
      // Spotting on the second day needs no mark of its own.
      final month = await diary.readMonth(start.year, start.month);
      expect(month.markedDays, {start});
    });

    test('also with an empty day between them', () async {
      await addPeriodOn(diary, start, const [Bleeding.medium]);
      await diary.saveDayLog(
        DayLog(day: start.addDays(2), bleeding: Bleeding.spotting),
      );
      final old = await last();
      expect(old.end, start.addDays(2));
      await savePeriod(
        diary,
        id: old.id,
        range: old.range,
        levels: {start: Bleeding.none},
        excluded: null,
        agree: _never,
      );
      final period = (await diary.readPeriods()).single;
      expect((period.start, period.end), (old.end, old.end));
    });

    test('also with spotting written on that empty day', () async {
      await addPeriodOn(diary, start, const [Bleeding.heavy]);
      await addPeriodOn(diary, start.addDays(2), const [Bleeding.heavy]);
      final old = await last();
      await savePeriod(
        diary,
        id: old.id,
        range: old.range,
        levels: {
          start: Bleeding.none,
          start.addDays(1): Bleeding.spotting,
          start.addDays(2): Bleeding.none,
        },
        excluded: null,
        agree: _never,
      );
      final period = (await diary.readPeriods()).single;
      expect(period.start, start.addDays(1));
      expect(period.end, start.addDays(1));
    });

    test('also with "no level" on that empty day', () async {
      await addPeriodOn(diary, start, const [Bleeding.heavy]);
      await diary.saveDayLog(
        DayLog(day: start.addDays(2), bleeding: Bleeding.spotting),
      );
      final old = await last();
      await savePeriod(
        diary,
        id: old.id,
        range: old.range,
        levels: {start: Bleeding.none, start.addDays(1): null},
        excluded: null,
        agree: _never,
      );
      final period = (await diary.readPeriods()).single;
      expect((period.start, period.end), (old.end, old.end));
    });

    test('an answer goes with a date that really changes', () async {
      for (final day in [Day(2026, 1, 1), Day(2026, 6, 1), Day(2026, 10, 1)]) {
        await addPeriodOn(diary, day);
      }
      final cycles = completedCycles(await diary.readPeriods());
      for (final cycle in cycles) {
        await diary.saveLongCycleAnswer(cycle, LongCycleAnswer.include);
      }
      final october = (await diary.readPeriods()).last;
      await savePeriod(
        diary,
        id: october.id,
        range: DayRange(october.start.addDays(-1), october.end),
        levels: {october.start.addDays(-1): Bleeding.spotting},
        excluded: null,
        agree: (needed) async {
          expect(needed.endedCycles, [cycles.last]);
          return true;
        },
      );
      expect((await diary.readLongCycleAnswers()).keys, [cycles.first]);
    });

    test('no level leaves the other values of the day', () async {
      await addPeriodOn(diary, start);
      for (final day in [start, start.addDays(2)]) {
        await diary.saveDayLog(
          (await logOf(day))!.copyWith(
            pain: () => 3,
            mood: () => 2,
            sleepMinutes: () => 400,
            note: () => 'note',
          ),
        );
        await savePeriod(
          diary,
          id: (await last()).id,
          range: range,
          levels: {day: null},
          excluded: null,
          agree: _never,
        );
        final log = (await logOf(day))!;
        expect(log.bleeding, isNull);
        expect(
          (log.pain, log.mood, log.sleepMinutes, log.note),
          (3, 2, 400, 'note'),
        );
      }
    });

    test('a "none" that hides a day by hand between two periods', () async {
      await diary.addPeriod(start.addDays(-1), start.addDays(-1));
      await diary.saveDayLog(
        DayLog(day: start.addDays(-1), bleeding: Bleeding.none),
      );
      await addPeriodOn(diary, start.addDays(-4), const [
        Bleeding.medium,
        Bleeding.medium,
      ]);
      await addPeriodOn(diary, start);
      expect(await diary.readPeriods(), hasLength(2));
      await savePeriod(
        diary,
        id: (await last()).id,
        range: DayRange(start.addDays(-1), range.end),
        levels: {start.addDays(-1): Bleeding.light},
        excluded: null,
        agree: (needed) async {
          // The chosen level replaces the "none", so only the join is asked.
          expect(needed.merged.single, hasLength(2));
          expect(needed.clearedDays, isEmpty);
          return true;
        },
      );
      final period = (await diary.readPeriods()).single;
      expect((period.start, period.end), (start.addDays(-4), range.end));
    });

    test('nothing at all is written without agreement', () async {
      await addPeriodOn(diary, start);
      final before = await diaryState(diary);
      var asked = 0;
      final saved = await savePeriod(
        diary,
        id: (await last()).id,
        range: DayRange(range.start, start.addDays(2)),
        levels: {start: Bleeding.heavy},
        excluded: true,
        agree: (needed) async {
          asked++;
          expect(needed.clearedDays, [start.addDays(3), start.addDays(4)]);
          return false;
        },
      );
      expect((saved, asked), (null, 1));
      expect(await diaryState(diary), before);
    });

    test('a failure in the middle leaves the diary as it was', () async {
      await addPeriodOn(diary, start);
      final before = await diaryState(diary);
      final id = (await last()).id;
      diary.writeBroken = true;
      await expectLater(
        savePeriod(
          diary,
          id: id,
          range: DayRange(start.addDays(-1), range.end),
          levels: {start: Bleeding.heavy},
          excluded: true,
          agree: _never,
        ),
        throwsA(failure),
      );
      expect(await diaryState(diary), before);
    });
  });

  group('a day keeps the period', () {
    final days = DayRange(start, start.addDays(2));
    DayLog between(Day day) =>
        DayLog(day: day, bleeding: Bleeding.spotting, notPeriod: true);

    bool keeps({
      DayRange? range,
      required Map<Day, Bleeding?> levels,
      Map<Day, DayLog> logs = const {},
      Set<Day> marks = const {},
    }) => hasPeriodDay(
      range: range ?? days,
      stored: days,
      levels: levels,
      logOf: (day) => logs[day],
      isMarked: marks.contains,
    );

    final ends = {start: Bleeding.none, days.end: Bleeding.none};
    final middle = start.addDays(1);

    test('not if it is bleeding in between', () {
      expect(keeps(levels: ends, logs: {middle: between(middle)}), isFalse);
      expect(
        keeps(
          levels: ends,
          logs: {middle: DayLog(day: middle, bleeding: Bleeding.spotting)},
        ),
        isTrue,
      );
    });

    test('if new dates begin with bleeding in between', () {
      expect(
        keeps(
          range: DayRange(middle, days.end),
          levels: {days.end: Bleeding.none},
          logs: {middle: between(middle)},
        ),
        isTrue,
      );
    });

    test('if its recorded level is taken away, not if it was empty', () {
      final levels = {...ends, middle: null};
      expect(
        keeps(
          levels: levels,
          logs: {middle: DayLog(day: middle, bleeding: Bleeding.medium)},
        ),
        isTrue,
      );
      expect(keeps(levels: levels), isFalse);
      expect(keeps(levels: levels, marks: {middle}), isTrue);
    });
  });

  test('near and overlapping periods', () async {
    await addPeriodOn(diary, start);
    final all = await diary.readPeriods();
    DayRange at(int from, int to) =>
        DayRange(start.addDays(from), start.addDays(to));
    for (final (range, overlaps, near) in [
      (at(-5, -3), 0, 0),
      (at(-5, -2), 0, 1),
      (at(-5, -1), 0, 1),
      (at(-5, 0), 1, 0),
      (at(4, 9), 1, 0),
      (at(5, 9), 0, 1),
      (at(6, 9), 0, 1),
      (at(7, 9), 0, 0),
    ]) {
      expect(periodsIn(all, range), hasLength(overlaps));
      expect(periodsNear(all, range), hasLength(near));
    }
  });
}
