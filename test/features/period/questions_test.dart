import 'dart:math';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:regula/data/regula_database.dart';
import 'package:regula/domain/cycle.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/period_rules.dart';
import 'package:regula/domain/prediction.dart';
import 'package:regula/domain/records.dart';
import 'package:regula/features/log/log_changes.dart';
import 'package:regula/features/log/log_data.dart';
import 'package:regula/features/period/period_changes.dart';
import 'package:regula/features/today/today_changes.dart';
import 'package:regula/features/today/today_data.dart';

import '../calendar/support.dart';

/// Every row of every table, with its number.
Future<List<String>> _dump(RegulaDatabase diary) async => [
  for (final table in diary.allTables)
    for (final row
        in await diary
            .customSelect(
              'SELECT * FROM "${table.actualTableName}" ORDER BY rowid',
            )
            .get())
      '${table.actualTableName} ${row.data}',
];

/// Answers every question with [yes] and keeps the last one.
class _User {
  bool yes = true;
  int asked = 0;
  ConfirmationNeeded? question;

  Future<bool> call(ConfirmationNeeded needed) async {
    asked++;
    question = needed;
    return yes;
  }

  /// The way of Today and the record screen: ask, then write.
  Future<bool> confirm(
    Future<ConfirmationNeeded?> Function({required bool confirmed}) write,
  ) async {
    final needed = await write(confirmed: false);
    if (needed == null) return true;
    if (!await call(needed)) return false;
    expect(await write(confirmed: true), isNull);
    return true;
  }
}

void main() {
  late TestDiary diary;
  late _User user;
  setUp(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    diary = TestDiary();
    user = _User();
  });
  tearDown(() => diary.close());

  Future<void> answerAll() async {
    for (final cycle in completedCycles(await diary.readPeriods())) {
      if (cycle.length <= longCycleDays) continue;
      await diary.saveLongCycleAnswer(cycle, LongCycleAnswer.include);
    }
  }

  final june = Day(2026, 6, 1);
  DayRange days(Day start, [int length = 1]) =>
      DayRange(start, start.addDays(length - 1));

  Future<PeriodUndo?> save(
    DayRange range, {
    int? id,
    Map<Day, Bleeding?> levels = const {},
  }) => savePeriod(
    diary,
    id: id,
    range: range,
    levels: levels,
    excluded: null,
    agree: user.call,
  );

  group('the answers about both cycles of a period of one day', () {
    late List<String> before;
    late Period middle;
    setUp(() async {
      for (final start in [Day(2026, 1, 1), june, Day(2026, 11, 1)]) {
        await addPeriodOn(diary, start, const [Bleeding.medium]);
      }
      await answerAll();
      middle = (await diary.readPeriods())[1];
      before = await _dump(diary);
      expect(await diary.readLongCycleAnswers(), hasLength(2));
    });

    final ways = <String, Future<bool> Function()>{
      'record screen': () => user.confirm(
        ({required confirmed}) => saveLogChanges(
          diary,
          june,
          const LogChanges(values: {LogField.bleeding: 'none'}),
          inBetween: false,
          confirmed: confirmed,
        ),
      ),
      'Today': () => user.confirm(({required confirmed}) async {
        final result = await diary.saveDayLog(
          DayLog(day: june, bleeding: Bleeding.none),
          confirmed: confirmed,
        );
        return result is ConfirmationNeeded ? result : null;
      }),
      'bleeding in between': () => user.confirm(({required confirmed}) async {
        final result = await saveBleedingInBetween(
          diary,
          DayLog(day: june),
          Bleeding.medium,
          confirmed: confirmed,
        );
        return result is ConfirmationNeeded ? result : null;
      }),
      'other dates': () async =>
          await save(days(june.addDays(9)), id: middle.id) != null,
      'deletion': () async =>
          await PeriodUndo.delete(diary, middle.id, agree: user.call) != null,
    };
    for (final MapEntry(key: name, value: change) in ways.entries) {
      test('$name: asks once, no writes nothing, yes ends both', () async {
        user.yes = false;
        expect(await change(), isFalse);
        expect(user.asked, 1);
        expect(user.question!.endedCycles, hasLength(2));
        expect(await _dump(diary), before);

        user.yes = true;
        expect(await change(), isTrue);
        expect(user.asked, 2);
        expect(await diary.readLongCycleAnswers(), isEmpty);
      });
    }

    test('undo of the deletion brings both back', () async {
      final undo = await PeriodUndo.delete(diary, middle.id, agree: user.call);
      expect(await diary.readLongCycleAnswers(), isEmpty);
      await undo!.restore(diary);
      expect(await diary.readLongCycleAnswers(), hasLength(2));
      expect((await diary.readPeriods())[1].start, june);
    });

    test('undo of a start between them brings one back', () async {
      final undo = await save(days(Day(2026, 3, 1)));
      expect(user.question!.endedCycles, hasLength(1));
      expect(await diary.readLongCycleAnswers(), hasLength(1));
      await undo!.restore(diary);
      expect(await diary.readLongCycleAnswers(), hasLength(2));
    });
  });

  test('deletion without an answer does not ask, also with a note', () async {
    await addPeriodOn(diary, june);
    final id = (await diary.readPeriods()).single.id;
    await diary.savePeriodDetails(
      id,
      note: 'note',
      excludedFromPrediction: true,
    );
    expect(await PeriodUndo.delete(diary, id, agree: user.call), isNotNull);
    expect(user.asked, 0);
  });

  test('a period with a note that levels would take away is named', () async {
    await addPeriodOn(diary, june, const [Bleeding.medium]);
    final id = (await diary.readPeriods()).single.id;
    await diary.savePeriodDetails(
      id,
      note: 'note',
      excludedFromPrediction: false,
    );
    final before = await _dump(diary);
    user.yes = false;
    await save(days(june), id: id, levels: {june: Bleeding.none});
    expect(user.question!.removed.single.note, 'note');
    expect(await _dump(diary), before);
  });

  test('note, exclusion, answer and join are one question', () async {
    for (final start in [Day(2026, 1, 1), june, june.addDays(8)]) {
      await addPeriodOn(diary, start, const [Bleeding.medium, Bleeding.medium]);
    }
    await answerAll();
    final [_, first, second] = await diary.readPeriods();
    for (final period in [first, second]) {
      await diary.savePeriodDetails(
        period.id,
        note: 'note',
        excludedFromPrediction: true,
      );
    }
    final before = await _dump(diary);
    user.yes = false;
    // Starts a day earlier, reaches the next period and takes a "none" along.
    await diary.saveDayLog(
      DayLog(day: june.addDays(-1), bleeding: Bleeding.none),
    );
    final withNone = await _dump(diary);
    expect(withNone, isNot(before));
    await save(
      DayRange(june.addDays(-1), june.addDays(6)),
      id: first.id,
      levels: {june: Bleeding.heavy},
    );
    expect(user.asked, 1);
    final question = user.question!;
    expect(question.merged.single.map((p) => p.id), [first.id, second.id]);
    expect(question.endedCycles, hasLength(1));
    expect(question.clearedDays, [june.addDays(-1)]);
    expect(await _dump(diary), withNone);
  });

  group('two periods that become one', () {
    /// Bleeding from the 10th to the 12th, spotting on the 6th and the 8th.
    setUp(() => addSpottingChain(diary));
    final start = Day(2026, 11, 4);

    test('over spotting: asks about a new start', () async {
      user.yes = false;
      final before = await _dump(diary);
      expect(await save(days(start)), isNull);
      expect(user.question!.merged.single.single.start, Day(2026, 11, 10));
      expect(await _dump(diary), before);
    });

    test('over spotting: asks about a level on one day', () async {
      final result = await diary.saveDayLog(
        DayLog(day: start, bleeding: Bleeding.medium),
      );
      expect((result as ConfirmationNeeded).merged, hasLength(1));
    });

    test('over spotting between two that are stored', () async {
      await diary.saveDayLog(
        DayLog(day: Day(2026, 11, 2), bleeding: Bleeding.medium),
      );
      final result = await diary.saveDayLog(
        DayLog(day: start, bleeding: Bleeding.spotting),
      );
      expect((result as ConfirmationNeeded).merged.single, hasLength(2));
    });

    test('a period that grows over its spotting does not ask', () async {
      for (final day in [13, 14, 16]) {
        expect(
          await diary.saveDayLog(
            DayLog(day: Day(2026, 11, day), bleeding: Bleeding.spotting),
          ),
          isA<PeriodsSaved>(),
        );
      }
      expect(
        await diary.saveDayLog(
          DayLog(day: Day(2026, 11, 8), bleeding: Bleeding.medium),
        ),
        isA<PeriodsSaved>(),
      );
      expect((await diary.readPeriods()).single.end, Day(2026, 11, 16));
    });

    test('a join that a level prevents is not asked about', () async {
      final last = Day(2026, 11, 30);
      await addPeriodOn(diary, last, const [Bleeding.medium]);
      await diary.savePeriodDetails(
        (await diary.readPeriods()).last.id,
        note: 'note',
        excludedFromPrediction: true,
      );
      expect(
        await save(
          DayRange(last.addDays(-5), last.addDays(-2)),
          levels: {
            last.addDays(-3): Bleeding.none,
            last.addDays(-2): Bleeding.none,
          },
        ),
        isNotNull,
      );
      expect(user.asked, 0);
      // The note and the exclusion stay where they were.
      expect(
        [
          for (final period in await diary.readPeriods())
            (period.start, period.note, period.excludedFromPrediction),
        ],
        [
          (Day(2026, 11, 10), null, false),
          (last.addDays(-5), null, false),
          (last, 'note', true),
        ],
      );
    });

    test('bleeding in between that becomes a period', () async {
      final range = DayRange(Day(2026, 11, 20), Day(2026, 11, 21));
      for (final day in range.days) {
        await diary.saveDayLog(
          DayLog(day: day, bleeding: Bleeding.light, notPeriod: true),
        );
      }
      await addPeriodOn(diary, Day(2026, 11, 23), const [Bleeding.medium]);
      final before = await _dump(diary);
      final needed = await makePeriodOf(diary, range, confirmed: false);
      expect(needed!.merged.single.single.start, Day(2026, 11, 23));
      expect(await _dump(diary), before);
      expect(await makePeriodOf(diary, range, confirmed: true), isNull);
      expect((await diary.readPeriods()).last.start, range.start);
    });
  });

  test('random changes from every screen lose nothing in silence', () async {
    final counts = <String, int>{};
    void count(String what, [int by = 1]) =>
        counts.update(what, (n) => n + by, ifAbsent: () => by);

    for (var seed = 0; seed < 8; seed++) {
      final random = Random(seed);
      // Four groups of days, far enough apart for long cycles.
      Day anyDay() =>
          Day(2026, 1, 1).addDays(random.nextInt(4) * 110 + random.nextInt(16));
      final own = TestDiary();
      for (var step = 0; step < 150; step++) {
        final periods = await own.readPeriods();
        // Records that the questions are about.
        if (random.nextInt(3) == 0) {
          for (final cycle in completedCycles(periods)) {
            if (cycle.length <= longCycleDays) continue;
            await own.saveLongCycleAnswer(
              cycle,
              LongCycleAnswer.values[random.nextInt(2)],
            );
          }
        }
        if (random.nextInt(4) == 0) {
          final first = anyDay();
          for (final day in [first, first.addDays(1)]) {
            if (joinsPeriod(periods, day)) continue;
            await own.saveDayLog(
              DayLog(day: day, bleeding: Bleeding.medium, notPeriod: true),
              confirmed: true,
            );
          }
        }
        if (random.nextBool()) {
          final now = await own.readPeriods();
          if (now.isEmpty) continue;
          await own.savePeriodDetails(
            now[random.nextInt(now.length)].id,
            note: 'note$seed-$step.',
            excludedFromPrediction: random.nextBool(),
          );
        }

        final stored = await own.readPeriods();
        final answers = await own.readLongCycleAnswers();
        final before = await _dump(own);
        final logs = {
          for (final log in await own.select(own.dayLogs).get()) log.day: log,
        };
        final user = _User()..yes = random.nextInt(3) > 0;
        var day = anyDay();
        var level = [
          Bleeding.none,
          Bleeding.spotting,
          Bleeding.spotting,
          Bleeding.medium,
          Bleeding.heavy,
        ][random.nextInt(5)];
        final some = stored.isEmpty
            ? null
            : stored[random.nextInt(stored.length)];

        /// The days whose level the user replaces or deletes on purpose.
        final chosen = <Day>{};
        DayRange? entered;
        DayRange? edited;
        int? id;
        final bool done;
        final String kind;
        switch (random.nextInt(7)) {
          case 0:
            kind = 'Today';
            final small = stored
                .where((p) => p.start == p.end && p.hasDetails)
                .firstOrNull;
            if (small != null && random.nextBool()) {
              day = small.start;
              level = Bleeding.none;
            }
            chosen.add(day);
            final log = await readDayLog(own, day);
            final inBetween = random.nextInt(3) == 0 && level != Bleeding.none;
            done = await user.confirm(({required confirmed}) async {
              final result = inBetween
                  ? await saveBleedingInBetween(
                      own,
                      log,
                      level,
                      confirmed: confirmed,
                    )
                  : await own.saveDayLog(
                      log.copyWith(bleeding: () => level),
                      confirmed: confirmed,
                    );
              return result is ConfirmationNeeded ? result : null;
            });
          case 1 || 2:
            kind = 'record screen';
            chosen.add(day);
            done = await user.confirm(
              ({required confirmed}) => saveLogChanges(
                own,
                day,
                LogChanges(
                  values: {LogField.bleeding: level.name, LogField.pain: 1},
                ),
                inBetween: level != Bleeding.none && step % 4 == 0,
                confirmed: confirmed,
              ),
            );
          case 3:
            final flagged = [
              for (final log in logs.values)
                if (log.notPeriod) log.day,
            ];
            if (flagged.isEmpty) continue;
            final range = await inBetweenDays(
              own,
              flagged[random.nextInt(flagged.length)],
            );
            if (range == null) continue;
            kind = 'in between';
            entered = range;
            done = await user.confirm(
              ({required confirmed}) =>
                  makePeriodOf(own, range, confirmed: confirmed),
            );
          case 4 when some != null:
            kind = 'deletion';
            chosen.addAll(some.range.days);
            done =
                await PeriodUndo.delete(own, some.id, agree: user.call) != null;
          default:
            final old = random.nextBool() ? some : null;
            final from = old?.start.addDays(random.nextInt(5) - 2) ?? day;
            final to = from.addDays(random.nextInt(5));
            final range = DayRange(from, to);
            id = old?.id;
            if (periodsIn([
              for (final period in stored)
                if (period.id != id) period,
            ], range).isNotEmpty) {
              continue;
            }
            // One day stays without a chosen level, so a period is left.
            final levels = {
              for (final day in range.days.skip(1))
                if (random.nextInt(3) == 0) day: level,
            };
            if (logs[from]?.bleeding == Bleeding.none ||
                (logs[from]?.notPeriod ?? false)) {
              continue;
            }
            kind = old == null ? 'new period' : 'edit';
            old == null ? entered = range : edited = range;
            chosen.addAll(levels.keys);
            done =
                await savePeriod(
                  own,
                  id: id,
                  range: range,
                  levels: levels,
                  excluded: null,
                  agree: user.call,
                ) !=
                null;
        }

        final reason = 'seed $seed, step $step, $kind';
        final question = user.question;
        count(kind);
        expect(user.asked, lessThan(2), reason: reason);
        expect(done, user.yes || question == null, reason: reason);
        if (!done) {
          count('no');
          expect(await _dump(own), before, reason: reason);
          continue;
        }

        // Answers: exactly those that the question named are gone.
        final ended = {...?question?.endedCycles};
        count('answers gone', ended.length);
        expect(await own.readLongCycleAnswers(), {
          for (final MapEntry(key: cycle, value: answer) in answers.entries)
            if (!ended.contains(cycle)) cycle: answer,
        }, reason: reason);
        expect(
          (await own.select(own.longCycleAnswers).get()).length,
          answers.length - ended.length,
          reason: reason,
        );

        // Joins: worked out here from the dates alone.
        final after = await own.readPeriods();
        final old = [
          for (final period in stored)
            if (period.id != id) period,
        ];
        var joins = false;
        for (final period in after) {
          final touching = periodsIn(old, period.range);
          // The days that were entered lie apart from the only other period.
          final apart =
              touching.length == 1 &&
              switch (kind) {
                'new period' || 'in between' => period.range.overlaps(entered!),
                'Today' || 'record screen' =>
                  period.range.contains(day) &&
                      level.index > Bleeding.spotting.index &&
                      !joinsPeriod(old, day),
                _ => false,
              };
          if (touching.length > 1 ||
              touching.isNotEmpty &&
                  (edited?.overlaps(period.range) ?? false) ||
              apart) {
            joins = true;
          }
        }
        if (joins) {
          count('joined');
          expect(question?.merged, isNotEmpty, reason: '$reason, join');
        }

        // Notes and levels.
        final notes = after.map((period) => period.note ?? '').join('\n');
        for (final period in stored) {
          final note = period.note;
          if (note == null || kind == 'deletion' && period.id == some?.id) {
            continue;
          }
          final isNamed =
              question?.removed.any((p) => p.id == period.id) ?? false;
          expect(
            note.split('\n').every(notes.contains),
            !isNamed,
            reason: '$reason, note',
          );
          if (isNamed) count('note gone');
        }
        if (question?.merged.isEmpty ?? true) {
          // A period that nothing joined keeps its own details.
          for (final period in stored) {
            if (period.id == id) continue;
            final now = periodsIn(after, period.range).firstOrNull;
            if (now == null) continue;
            expect(
              (now.note, now.excludedFromPrediction),
              (period.note, period.excludedFromPrediction),
              reason: '$reason, details',
            );
          }
        }
        final cleared = {...?question?.clearedDays};
        final now = {
          for (final log in await own.select(own.dayLogs).get()) log.day: log,
        };
        for (final MapEntry(key: day, value: log) in logs.entries) {
          if (log.bleeding == null || chosen.contains(day)) continue;
          expect(
            now[day]?.bleeding,
            cleared.contains(day) ? isNull : log.bleeding,
            reason: '$reason, level',
          );
        }
      }
      await own.close();
    }
    // ignore: avoid_print
    print(counts);
    for (final what in [
      'Today',
      'record screen',
      'in between',
      'deletion',
      'new period',
      'edit',
      'no',
      'answers gone',
      'joined',
      'note gone',
    ]) {
      expect(counts[what] ?? 0, greaterThan(9), reason: '$what: $counts');
    }
  }, timeout: const Timeout(Duration(minutes: 3)));
}
