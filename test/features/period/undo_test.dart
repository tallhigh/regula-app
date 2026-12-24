import 'dart:math';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:regula/data/regula_database.dart';
import 'package:regula/domain/cycle.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/period_rules.dart';
import 'package:regula/domain/prediction.dart';
import 'package:regula/domain/records.dart';
import 'package:regula/features/period/period_changes.dart';

import '../../data/support.dart' show tempDatabaseFile, testKey;
import '../calendar/support.dart';

/// What the diary holds, by what the user can see of it.
typedef _State = ({
  Map<String, String> logs,
  Set<String> marks,

  /// Marks below a "none" or below bleeding in between.
  Set<String> hidden,
  List<String> periods,
  Map<String, String> answers,
});

final _first = Day(2026, 1, 1);

Future<_State> _read(RegulaDatabase diary) async {
  // The tables at once: month by month this took most of the random test.
  final logs = {
    for (final log in await diary.select(diary.dayLogs).get()) log.day: log,
  };
  final marks = {
    for (final mark in await diary.select(diary.periodDays).get()) mark.day,
  };
  bool isHidden(Day day) => logs[day]?.periodLevel == Bleeding.none;
  return (
    logs: {for (final log in logs.values) log.day.iso: _log(log)},
    marks: {
      for (final day in marks)
        if (!isHidden(day)) day.iso,
    },
    hidden: {
      for (final day in marks)
        if (isHidden(day)) day.iso,
    },
    periods: [
      for (final p in await diary.readPeriods())
        '${p.start.iso} ${p.end.iso} ${p.note} ${p.excludedFromPrediction}',
    ],
    answers: {
      for (final MapEntry(key: cycle, value: answer)
          in (await diary.readLongCycleAnswers()).entries)
        '${cycle.start.iso} ${cycle.nextStart.iso}': '$answer',
    },
  );
}

String _log(DayLog log) =>
    '${log.bleeding} ${log.notPeriod} ${log.pain} ${log.mood} '
    '${log.sleepMinutes} ${log.note}';

String _level(String? log) =>
    (log ?? 'null false').split(' ').take(2).join(' ');

/// A hidden mark may be lost, see `docs/calendar.md`. Nothing else.
void _expectSame(_State now, _State before, String reason) {
  expect(now.logs, before.logs, reason: reason);
  expect(now.marks, before.marks, reason: reason);
  expect(now.periods, before.periods, reason: reason);
  expect(now.answers, before.answers, reason: reason);
  expect(before.hidden.containsAll(now.hidden), isTrue, reason: reason);
}

Future<bool> _yes(ConfirmationNeeded needed) async => true;

Future<PeriodUndo> _add(RegulaDatabase diary, Day day) async =>
    (await savePeriod(
      diary,
      id: null,
      range: DayRange(day, day),
      levels: const {},
      excluded: null,
      agree: _yes,
    ))!;

void main() {
  late RegulaDatabase diary;
  setUp(() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    diary = await RegulaDatabase.open(tempDatabaseFile(), testKey());
  });
  tearDown(() => diary.close());

  group('undo of a start keeps', () {
    final kinds = <String, (Day, Future<void> Function())>{
      'spotting after it': (
        Day(2026, 12, 1),
        () => diary.saveDayLog(
          DayLog(day: Day(2026, 12, 3), bleeding: Bleeding.spotting),
        ),
      ),
      'a period behind spotting': (
        Day(2026, 11, 4),
        () => addSpottingChain(diary),
      ),
      'the note and the exclusion of a period behind spotting': (
        Day(2026, 11, 4),
        () async {
          await addSpottingChain(diary);
          await diary.savePeriodDetails(
            (await diary.readPeriods()).single.id,
            note: 'note',
            excludedFromPrediction: true,
          );
        },
      ),
      'a period by hand behind spotting': (
        Day(2026, 11, 4),
        () async {
          for (final day in [Day(2026, 11, 6), Day(2026, 11, 8)]) {
            await diary.saveDayLog(
              DayLog(day: day, bleeding: Bleeding.spotting),
            );
          }
          await diary.addPeriod(Day(2026, 11, 10), Day(2026, 11, 13));
        },
      ),
      'the answer about the long cycle of a period behind spotting': (
        Day(2026, 11, 4),
        () async {
          await addPeriodOn(diary, Day(2026, 7, 1));
          await addSpottingChain(diary);
          await diary.saveLongCycleAnswer(
            completedCycles(await diary.readPeriods()).single,
            LongCycleAnswer.include,
          );
        },
      ),
    };
    for (final MapEntry(key: name, value: (day, prepare)) in kinds.entries) {
      test(name, () async {
        await prepare();
        final before = await _read(diary);
        final undo = await _add(diary, day);
        expect(await undo.isOutdated(diary), isFalse);
        await undo.restore(diary);
        _expectSame(await _read(diary), before, name);
      });
    }
  });

  test('a newer level far behind the start ends the undo', () async {
    await addSpottingChain(diary);
    final undo = await _add(diary, Day(2026, 11, 4));
    await diary.saveDayLog(
      DayLog(day: Day(2026, 11, 11), bleeding: Bleeding.heavy),
    );
    expect(await undo.isOutdated(diary), isTrue);
    final now = await _read(diary);
    await undo.restore(diary);
    _expectSame(await _read(diary), now, 'nothing is written');
  });

  test('a period written after a deletion ends the undo', () async {
    await addPeriodOn(diary, Day(2026, 11, 24));
    final old = (await diary.readPeriods()).single;
    await diary.savePeriodDetails(
      old.id,
      note: 'note',
      excludedFromPrediction: true,
    );
    final undo = (await PeriodUndo.delete(diary, old.id, agree: _yes))!;
    await diary.addPeriod(Day(2026, 11, 26), Day(2026, 11, 30));
    expect(await undo.isOutdated(diary), isTrue);
    final now = await _read(diary);
    await undo.restore(diary);
    _expectSame(await _read(diary), now, 'nothing is written');
  });

  test('in random diaries an undo is exact, or does nothing', () async {
    final random = Random(18);
    // Three groups of days, far enough apart for long cycles.
    Day anyDay() =>
        _first.addDays(random.nextInt(3) * 110 + random.nextInt(18));
    Bleeding? anyLevel() => [
      null,
      Bleeding.none,
      Bleeding.spotting,
      Bleeding.spotting,
      Bleeding.medium,
      Bleeding.heavy,
    ][random.nextInt(6)];
    Future<DayLog> logOf(Day day) async =>
        (await diary.select(diary.dayLogs).get())
            .where((log) => log.day == day)
            .firstOrNull ??
        DayLog(day: day);

    /// Any write of the other screens.
    Future<void> write() async {
      final periods = await diary.readPeriods();
      switch (random.nextInt(8)) {
        case 0:
          final start = anyDay();
          await diary.addPeriod(
            start,
            start.addDays(random.nextInt(4)),
            confirmed: true,
          );
        case 1 when periods.isNotEmpty:
          await diary.savePeriodDetails(
            periods[random.nextInt(periods.length)].id,
            note: random.nextBool() ? 'note ${random.nextInt(99)}' : null,
            excludedFromPrediction: random.nextBool(),
          );
        case 2:
          for (final cycle in completedCycles(periods)) {
            if (cycle.length <= longCycleDays) continue;
            await diary.saveLongCycleAnswer(
              cycle,
              LongCycleAnswer.values[random.nextInt(
                LongCycleAnswer.values.length,
              )],
            );
          }
        case 3:
          final day = anyDay();
          await diary.saveDayLog(
            (await logOf(day)).copyWith(pain: () => random.nextInt(6)),
            confirmed: true,
          );
        default:
          final day = anyDay();
          final level = anyLevel();
          await diary.saveDayLog(
            (await logOf(day)).copyWith(
              bleeding: () => level,
              notPeriod: random.nextInt(4) == 0,
            ),
            confirmed: true,
          );
      }
    }

    final counts = <String, int>{};
    void count(String what) =>
        counts.update(what, (n) => n + 1, ifAbsent: () => 1);

    for (var step = 0; step < 500; step++) {
      for (var i = random.nextInt(4); i > 0; i--) {
        await write();
      }
      final before = await _read(diary);
      final periods = await diary.readPeriods();
      final PeriodUndo undo;
      final String kind;
      if (random.nextInt(3) == 0) {
        // The edit screen: a new period, or other dates and levels for one.
        final old = periods.isNotEmpty && random.nextInt(4) > 0
            ? periods[random.nextInt(periods.length)]
            : null;
        final start = old?.start.addDays(random.nextInt(4) - 1) ?? anyDay();
        final last = old?.end.addDays(random.nextInt(4) - 2) ?? start;
        final range = random.nextBool() && old != null
            ? old.range
            : DayRange(start, last < start ? start : last);
        final others = [
          for (final period in periods)
            if (period.id != old?.id) period,
        ];
        if (periodsIn(others, range).isNotEmpty) continue;
        final mostlyNone = random.nextBool();
        final levels = {
          for (final day in range.days)
            if (random.nextInt(3) > 0)
              day: mostlyNone && random.nextInt(4) > 0
                  ? Bleeding.none
                  : anyLevel(),
        };
        final logs = {for (final day in range.days) day: await logOf(day)};
        final marked = {...before.marks, ...before.hidden};
        if (levels.isNotEmpty &&
            !hasPeriodDay(
              range: range,
              stored: old?.range,
              levels: levels,
              logOf: (day) => logs[day],
              isMarked: (day) => marked.contains(day.iso),
            )) {
          count('nothing to save');
          continue;
        }
        kind = old == null ? 'new' : 'edit';
        undo = (await savePeriod(
          diary,
          id: old?.id,
          range: range,
          levels: levels,
          excluded: random.nextBool() ? random.nextBool() : null,
          agree: _yes,
        ))!;
        expect(
          periodsIn(await diary.readPeriods(), range),
          isNotEmpty,
          reason: 'step $step, $kind took the period away',
        );
      } else if (periods.isNotEmpty && random.nextInt(3) == 0) {
        kind = 'delete';
        undo = (await PeriodUndo.delete(
          diary,
          periods[random.nextInt(periods.length)].id,
          agree: _yes,
        ))!;
      } else {
        final day = anyDay();
        if (periodsIn(periods, DayRange(day, day)).isNotEmpty) continue;
        kind = 'add';
        undo = await _add(diary, day);
        final joined = periodsIn(
          await diary.readPeriods(),
          DayRange(day, day),
        ).expand((period) => periodsIn(periods, period.range));
        if (joined.isNotEmpty) count('joined');
      }
      count(kind);
      final reason = 'step $step, $kind';
      expect(await undo.isOutdated(diary), isFalse, reason: reason);

      if (random.nextInt(3) == 0) {
        final done = await _read(diary);
        await write();
        final now = await _read(diary);
        final isOutdated = await undo.isOutdated(diary);
        await undo.restore(diary);
        final after = await _read(diary);
        if (isOutdated) {
          count('outdated');
          _expectSame(after, now, '$reason, outdated');
          expect(after.hidden, now.hidden, reason: reason);
        } else {
          count('written elsewhere');
          // The periods are those of before, so only the new record is added.
          final logs = {...before.logs};
          for (final day in {...done.logs.keys, ...now.logs.keys}) {
            if (done.logs[day] == now.logs[day]) continue;
            final log = await logOf(Day.parse(day));
            // A newer level is not taken back.
            if (_level(done.logs[day]) != _level(now.logs[day])) {
              expect(after.logs[day], now.logs[day], reason: reason);
            }
            log.isEmpty ? logs.remove(day) : logs[day] = _log(log);
          }
          expect(after.logs, logs, reason: '$reason, elsewhere');
          expect(after.periods, before.periods, reason: reason);
          expect(after.answers, before.answers, reason: reason);
          // Only the other values of a touched day can differ here.
          for (final MapEntry(key: day, value: log) in now.logs.entries) {
            expect(
              after.logs[day]?.split(' ').skip(2) ?? List.filled(4, 'null'),
              log.split(' ').skip(2),
              reason: reason,
            );
          }
        }
      } else {
        await undo.restore(diary);
        _expectSame(await _read(diary), before, reason);
      }
    }
    // Every kind really came up.
    for (final what in [
      'add',
      'joined',
      'delete',
      'new',
      'edit',
      'nothing to save',
      'outdated',
      'written elsewhere',
    ]) {
      expect(counts[what] ?? 0, greaterThan(3), reason: '$counts');
    }
    // About 10 seconds alone. Under load the usual 30 are not enough.
  }, timeout: const Timeout(Duration(minutes: 2)));
}
