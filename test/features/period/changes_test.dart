import 'package:flutter_test/flutter_test.dart';
import 'package:regula/data/regula_database.dart';
import 'package:regula/domain/cycle.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/period_rules.dart';
import 'package:regula/domain/prediction.dart';
import 'package:regula/domain/records.dart';
import 'package:regula/features/period/period_changes.dart';

import '../today/support.dart';

/// Everything that can change, without the row numbers.
Future<Object> _all(RegulaDatabase diary) async {
  final months = [
    for (final month in [9, 10, 11, 12]) await diary.readMonth(2026, month),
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

Future<bool> _never(ConfirmationNeeded needed) async =>
    fail('no question expected');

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
        final before = await _all(diary);

        final deleted = await DeletedPeriod.delete(diary, (await last()).id);
        expect(await diary.readPeriods(), hasLength(1));
        expect(await diary.readLongCycleAnswers(), isEmpty);
        await deleted.restore(diary);
        expect(await _all(diary), before);
      });
    }

    test('nothing that was recorded since then is lost', () async {
      await addPeriodOn(diary, start);
      final deleted = await DeletedPeriod.delete(diary, (await last()).id);
      await diary.saveDayLog(
        DayLog(day: start, bleeding: Bleeding.heavy, pain: 3),
      );
      await deleted.restore(diary);
      final log = (await logOf(start))!;
      expect((log.bleeding, log.pain), (Bleeding.heavy, 3));
      expect((await last()).range.end, range.end);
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

    test('nothing at all is written without agreement', () async {
      await addPeriodOn(diary, start);
      final before = await _all(diary);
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
      expect((saved, asked), (false, 1));
      expect(await _all(diary), before);
    });

    test('a failure in the middle leaves the diary as it was', () async {
      await addPeriodOn(diary, start);
      final before = await _all(diary);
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
      expect(await _all(diary), before);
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
