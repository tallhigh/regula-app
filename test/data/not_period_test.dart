import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:regula/data/database_failure.dart';
import 'package:regula/data/regula_database.dart';
import 'package:regula/domain/cycle.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/period_rules.dart';
import 'package:regula/domain/prediction.dart';
import 'package:regula/domain/records.dart';

import 'support.dart';

const none = Bleeding.none;
const spotting = Bleeding.spotting;
const light = Bleeding.light;
const medium = Bleeding.medium;
const heavy = Bleeding.heavy;

/// Shows how much was tested. It holds no user data.
// ignore: avoid_print
void report(String message) => print(message);

/// Bleeding marked as "not a period", see [DayLog.notPeriod].
void main() {
  late RegulaDatabase database;
  Day day(int number) => Day(2026, 12, 1).addDays(number - 1);
  int number(Day d) => d.difference(day(1)) + 1;

  Future<RegulaDatabase> open() async {
    final opened = await RegulaDatabase.open(tempDatabaseFile(), testKey());
    addTearDown(opened.close);
    return opened;
  }

  setUp(() async => database = await open());

  /// Periods as `first..last note`, with an `X` for the exclusion.
  Future<List<String>> shown() async => [
    for (final p in await database.readPeriods())
      [
        '${number(p.start)}..${number(p.end)}',
        if (p.excludedFromPrediction) 'X',
        ?p.note,
      ].join(' '),
  ];

  Future<List<String>> everything() async => [
    for (final table in [
      'day_logs',
      'period_entries',
      'period_days',
      'periods',
      'long_cycle_answers',
    ])
      for (final row
          in await database.customSelect('SELECT * FROM $table').get())
        row.data.toString(),
  ];

  Future<PeriodResult> bleed(
    int number,
    Bleeding? level, {
    bool flag = false,
    bool confirmed = false,
  }) => database.saveDayLog(
    DayLog(day: day(number), bleeding: level, notPeriod: flag),
    confirmed: confirmed,
  );

  /// Bleeding that is not a period.
  Future<PeriodResult> between(
    int number,
    Bleeding level, {
    bool confirmed = false,
  }) => bleed(number, level, flag: true, confirmed: confirmed);

  Future<void> bleedAll(int first, int last) async {
    for (var i = first; i <= last; i++) {
      await bleed(i, medium);
    }
  }

  Future<int> idOf(int start) async => (await database.readPeriods())
      .singleWhere((p) => p.start == day(start))
      .id;

  Future<void> details(int start, {String? note, bool excluded = false}) async {
    await database.savePeriodDetails(
      await idOf(start),
      note: note,
      excludedFromPrediction: excluded,
    );
  }

  /// Level and mark of a day in the store.
  Future<(Bleeding?, bool)?> stored(int number) async {
    final log = await (database.select(
      database.dayLogs,
    )..where((t) => t.day.equalsValue(day(number)))).getSingleOrNull();
    return log == null ? null : (log.bleeding, log.notPeriod);
  }

  Future<ConfirmationNeeded> expectQuestion(
    Future<PeriodResult> Function() call,
  ) async {
    final before = await everything();
    final result = await call();
    expect(result, isA<ConfirmationNeeded>());
    expect(await everything(), before);
    return result as ConfirmationNeeded;
  }

  group('stored', () {
    for (final level in [spotting, light, medium, heavy]) {
      test('${level.name} keeps its level and starts no period', () async {
        final result = await between(3, level) as PeriodsSaved;
        expect(result.periods, isEmpty);
        expect(await shown(), isEmpty);
        final log = (await database.readMonth(2026, 12)).dayLogs.single;
        expect((log.bleeding, log.notPeriod), (level, true));
      });
    }

    test('a day without the mark reads as false', () async {
      await bleed(3, light);
      final log = (await database.readMonth(2026, 12)).dayLogs.single;
      expect(log.notPeriod, isFalse);
      expect(await shown(), ['3..3']);
    });

    for (final level in [null, none]) {
      test('the mark is not stored with ${level?.name}', () async {
        await database.saveDayLog(
          DayLog(day: day(3), bleeding: level, notPeriod: true, pain: 0),
        );
        expect(await stored(3), (level, false));
      });

      test('the table refuses the mark with ${level?.name}', () async {
        await expectLater(
          database.transaction(
            () => database.customStatement(
              'INSERT INTO day_logs ("day", bleeding, not_period) '
              "VALUES ('2026-12-03', ${level?.index ?? 'NULL'}, 1)",
            ),
          ),
          throwsFailure(DatabaseFailureKind.operation),
        );
      });
    }

    test('it is a record of the user', () async {
      expect(await database.hasRecords(), isFalse);
      await database.openToWelcome();
      expect(await database.isWelcomeOpen(), isTrue);
      await between(3, light);
      expect(await database.hasRecords(), isTrue);
      expect(await database.isWelcomeOpen(), isFalse);
    });

    test('another value changes and the mark stays with copyWith', () async {
      await between(3, light);
      final log = (await database.readMonth(2026, 12)).dayLogs.single;
      await database.saveDayLog(log.copyWith(pain: () => 2));
      expect(await stored(3), (light, true));
      expect(await shown(), isEmpty);
      // A new record without the mark drops it.
      await database.saveDayLog(DayLog(day: day(3), bleeding: light, pain: 2));
      expect(await shown(), ['3..3']);
    });
  });

  group('next to a period', () {
    test('spotting makes a period longer, marked spotting does not', () async {
      await bleedAll(1, 2);
      await between(3, spotting);
      expect(await shown(), ['1..2']);
      await bleed(3, spotting);
      expect(await shown(), ['1..3']);
    });

    test('it does not make a period longer or move its start', () async {
      await bleedAll(4, 6);
      await between(3, heavy);
      await between(7, heavy);
      expect(await shown(), ['4..6']);
    });

    test('it does not join two periods', () async {
      await bleed(1, medium);
      await bleed(5, medium);
      await between(3, medium);
      expect(await shown(), ['1..1', '5..5']);
      final question = await expectQuestion(() => bleed(3, medium));
      expect(question.merged.single, hasLength(2));
      await bleed(3, medium, confirmed: true);
      expect(await shown(), ['1..5']);
    });

    test('a single one in the middle does not split, like "none"', () async {
      await bleedAll(1, 5);
      await between(3, medium);
      expect(await shown(), ['1..5']);
    });

    test('two in a row split the period', () async {
      await bleedAll(1, 6);
      await between(3, medium);
      await between(4, medium);
      expect(await shown(), ['1..2', '5..6']);
    });

    test('one next to an empty day splits the period', () async {
      await bleed(1, medium);
      await bleed(2, medium);
      await bleed(4, medium);
      expect(await shown(), ['1..4']);
      await between(2, medium);
      expect(await shown(), ['1..1', '4..4']);
    });

    test('on the first and the last day it shortens the period', () async {
      await bleedAll(1, 5);
      await between(1, medium);
      await between(5, medium);
      expect(await shown(), ['2..4']);
    });

    test('taking the mark away brings the period back', () async {
      await bleedAll(1, 3);
      await between(3, medium);
      expect(await shown(), ['1..2']);
      await bleed(3, medium);
      expect(await shown(), ['1..3']);
      await between(10, light);
      await bleed(10, light);
      expect(await shown(), ['1..3', '10..10']);
    });

    test('it hides a day entered by hand, and gives it back', () async {
      await database.addPeriod(day(1), day(5));
      await between(5, light);
      expect(await shown(), ['1..4']);
      await bleed(5, null);
      expect(await shown(), ['1..5']);
    });

    test('across the new year and a leap day', () async {
      for (final last in [Day(2026, 12, 31), Day(2028, 2, 29)]) {
        await database.saveDayLog(DayLog(day: last, bleeding: medium));
        await database.saveDayLog(
          DayLog(day: last.addDays(1), bleeding: medium, notPeriod: true),
        );
        expect((await database.readPeriods()).last.end, last);
      }
    });
  });

  group('asks before something is lost', () {
    test('a period with a note that would disappear', () async {
      await bleed(1, medium);
      await details(1, note: 'N', excluded: true);
      final question = await expectQuestion(() => between(1, medium));
      expect(question.removed.single.note, 'N');
      expect(question.unflaggedDays, isEmpty);
      await between(1, medium, confirmed: true);
      expect(await shown(), isEmpty);
      expect(await stored(1), (medium, true));
    });

    test('taking the mark away joins two periods with notes', () async {
      await bleed(1, medium);
      await bleed(5, medium);
      await between(3, medium);
      await details(1, note: 'A');
      await details(5, note: 'B', excluded: true);
      final question = await expectQuestion(() => bleed(3, medium));
      expect(question.merged.single.map((p) => p.note), ['A', 'B']);
      await bleed(3, medium, confirmed: true);
      expect(await shown(), ['1..5 X A\nB']);
    });

    test('a split does not ask: note first, exclusion on both', () async {
      await bleedAll(1, 6);
      await details(1, note: 'N', excluded: true);
      await between(3, medium);
      expect(await between(4, medium), isA<PeriodsSaved>());
      expect(await shown(), ['1..2 X N', '5..6 X']);
    });
  });

  group('entering a period over marked days', () {
    test('asks, then takes the mark and keeps the level', () async {
      await database.saveDayLog(
        DayLog(day: day(5), bleeding: heavy, notPeriod: true, pain: 2),
      );
      final question = await expectQuestion(
        () => database.addPeriod(day(1), day(5)),
      );
      expect(question.unflaggedDays, [day(5)]);
      expect(question.clearedDays, isEmpty);
      await database.addPeriod(day(1), day(5), confirmed: true);
      expect(await shown(), ['1..5']);
      expect(await stored(5), (heavy, false));
      final log = (await database.readMonth(2026, 12)).dayLogs.single;
      expect(log.pain, 2);
    });

    test('a single one inside stays marked and does not ask', () async {
      await between(3, light);
      expect(await database.addPeriod(day(1), day(5)), isA<PeriodsSaved>());
      expect(await shown(), ['1..5']);
      expect(await stored(3), (light, true));
    });

    test('next to a "none" both are named, each in its own list', () async {
      await bleed(3, none);
      await between(4, light);
      final question = await expectQuestion(
        () => database.addPeriod(day(1), day(6)),
      );
      expect(question.clearedDays, [day(3)]);
      expect(question.unflaggedDays, [day(4)]);
      await database.addPeriod(day(1), day(6), confirmed: true);
      expect(await shown(), ['1..6']);
      expect(await stored(3), isNull);
      expect(await stored(4), (light, false));
    });

    test('spotting on the first day still starts the period', () async {
      await between(1, spotting);
      await database.addPeriod(day(1), day(3), confirmed: true);
      expect(await shown(), ['1..3']);
      expect(await stored(1), (spotting, false));
    });

    test('making a period longer over one asks too', () async {
      await bleedAll(1, 3);
      await between(4, light);
      final id = await idOf(1);
      final question = await expectQuestion(
        () => database.editPeriod(id, day(1), day(4)),
      );
      expect(question.unflaggedDays, [day(4)]);
      await database.editPeriod(id, day(1), day(4), confirmed: true);
      expect(await shown(), ['1..4']);
      expect(await idOf(1), id);
    });

    test('deleting or shortening a period leaves the marked day', () async {
      for (final delete in [true, false]) {
        await bleedAll(1, 5);
        await between(3, light);
        final id = await idOf(1);
        final question = await expectQuestion(
          () => delete
              ? database.deletePeriod(id)
              : database.editPeriod(id, day(1), day(2)),
        );
        expect(question.clearedDays, [
          if (delete) ...[day(1), day(2)],
          day(4),
          day(5),
        ]);
        expect(question.unflaggedDays, isEmpty);
        delete
            ? await database.deletePeriod(id, confirmed: true)
            : await database.editPeriod(id, day(1), day(2), confirmed: true);
        expect(await shown(), [if (!delete) '1..2']);
        expect(await stored(3), (light, true));
      }
    });
  });

  group('cycles and predictions', () {
    // 34, 41, 29, 47, 36 and 38 days.
    final starts = [
      Day(2026, 4, 13),
      Day(2026, 5, 17),
      Day(2026, 6, 27),
      Day(2026, 7, 26),
      Day(2026, 9, 11),
      Day(2026, 10, 17),
      Day(2026, 11, 24),
    ];

    test('the example range does not move', () async {
      for (final start in starts) {
        await database.addPeriod(start, start.addDays(4));
      }
      final today = Day(2026, 12, 22);
      Future<void> check() async {
        final periods = await database.readPeriods();
        final result =
            predictIfEnabled(enabled: true, periods: periods, today: today)!
                as ExpectedRange;
        expect((result.minDays, result.maxDays), (34, 41));
        expect(result.range.start, Day(2026, 12, 28));
        expect(result.range.end, Day(2027, 1, 4));
        expect(cycleDay(periods, today), 29);
      }

      await check();
      for (final d in [
        Day(2026, 6, 10),
        Day(2026, 11, 26),
        Day(2026, 12, 10),
        Day(2026, 12, 11),
        today,
      ]) {
        await database.saveDayLog(
          DayLog(day: d, bleeding: heavy, notPeriod: true),
        );
        await check();
      }
      // Without the mark the same day is a new first day.
      await database.saveDayLog(DayLog(day: today, bleeding: heavy));
      expect(cycleDay(await database.readPeriods(), today), 1);
    });

    test('a long cycle keeps its answer until the mark goes', () async {
      await bleed(1, medium);
      await bleed(101, medium);
      final cycle = completedCycles(await database.readPeriods()).single;
      await database.saveLongCycleAnswer(cycle, LongCycleAnswer.include);
      await between(50, heavy);
      expect(await database.readLongCycleAnswers(), {
        cycle: LongCycleAnswer.include,
      });
      final question = await expectQuestion(() => bleed(50, heavy));
      expect(question.endedCycles, [cycle]);
      await bleed(50, heavy, confirmed: true);
      expect(await database.readLongCycleAnswers(), isEmpty);
      expect(await database.select(database.longCycleAnswers).get(), isEmpty);
    });

    test('marking the first day of a cycle drops its answer', () async {
      await bleed(1, medium);
      await bleed(101, medium);
      final cycle = completedCycles(await database.readPeriods()).single;
      await database.saveLongCycleAnswer(cycle, LongCycleAnswer.include);
      final question = await expectQuestion(() => between(101, medium));
      expect(question.endedCycles, [cycle]);
      await between(101, medium, confirmed: true);
      expect(await database.select(database.longCycleAnswers).get(), isEmpty);
    });
  });

  group('random diaries', () {
    const days = 24;
    // Every write goes through the database isolate, see periods_test.dart.
    const slow = Timeout(Duration(minutes: 3));

    Future<void> clear(RegulaDatabase db) => db.transaction(() async {
      await db.delete(db.dayLogs).go();
      await db.delete(db.periodEntries).go();
      await db.delete(db.periods).go();
    });

    Future<List<DayLog>> logs() => database.select(database.dayLogs).get();

    Future<Set<Day>> marks() async => {
      for (final row in await database.select(database.periodDays).get())
        row.day,
    };

    List<(int, int)> spans(Iterable<DayRange> ranges) => [
      for (final r in ranges) (number(r.start), number(r.end)),
    ];

    Future<List<(int, int)>> periods(RegulaDatabase db) async =>
        spans((await db.readPeriods()).map((p) => p.range));

    /// The records with "none" in place of every marked day.
    Future<Map<Day, Bleeding>> withNone() async => {
      for (final log in await logs())
        if (log.bleeding case final level?)
          log.day: log.notPeriod ? none : level,
    };

    Bleeding? level(Random random) =>
        [null, ...Bleeding.values][random.nextInt(Bleeding.values.length + 1)];

    test('periods are those of the diary with "none" instead', () async {
      final other = await open();
      var checks = 0;
      var questions = 0;
      var inside = 0;
      var outside = 0;
      for (var seed = 0; seed < 60; seed++) {
        final random = Random(seed);
        await clear(database);
        for (var step = 0; step < 30; step++) {
          final reason = 'seed $seed, step $step';
          final all = await database.readPeriods();
          final some = all.isEmpty ? null : all[random.nextInt(all.length)];
          final first = random.nextInt(days) + 1;
          final last = day(first + random.nextInt(5));
          final before = await logs();
          final contents = await everything();
          final Future<PeriodResult> Function({bool confirmed}) call;
          var entered = false;
          switch (random.nextInt(10)) {
            case 0:
              call = ({confirmed = false}) =>
                  database.addPeriod(day(first), last, confirmed: confirmed);
              entered = true;
            case 1 when some != null:
              call = ({confirmed = false}) => database.editPeriod(
                some.id,
                day(first),
                last,
                confirmed: confirmed,
              );
              entered = true;
            case 2 when some != null:
              call = ({confirmed = false}) =>
                  database.deletePeriod(some.id, confirmed: confirmed);
              entered = true;
            default:
              final value = level(random);
              final flag = random.nextBool();
              call = ({confirmed = false}) =>
                  bleed(first, value, flag: flag, confirmed: confirmed);
          }
          final result = await call();
          var unflagged = const <Day>[];
          if (result is ConfirmationNeeded) {
            questions++;
            unflagged = result.unflaggedDays;
            expect(await everything(), contents, reason: reason);
            await call(confirmed: true);
          }

          final after = {for (final log in await logs()) log.day: log};
          if (entered) {
            // Periods never change the level of a marked day, and take the
            // mark only from the days that the question named.
            for (final log in before.where((l) => l.notPeriod)) {
              expect(after[log.day]?.bleeding, log.bleeding, reason: reason);
              expect(
                after[log.day]?.notPeriod,
                !unflagged.contains(log.day),
                reason: reason,
              );
            }
          }

          final ranges = periodRanges(
            bleeding: await withNone(),
            marked: await marks(),
          );
          expect(await periods(database), spans(ranges), reason: reason);
          checks++;
          for (final log in after.values.where((l) => l.notPeriod)) {
            final around = ranges.where((r) => r.contains(log.day)).firstOrNull;
            if (around == null) {
              outside++;
              continue;
            }
            inside++;
            expect(around.start, isNot(log.day), reason: reason);
            expect(around.end, isNot(log.day), reason: reason);
            for (final next in [-1, 1]) {
              final neighbour = after[log.day.addDays(next)];
              expect(neighbour?.notPeriod ?? false, isFalse, reason: reason);
              expect(neighbour?.bleeding, isNot(none), reason: reason);
            }
          }
        }

        // The same diary written from scratch, with "none" on marked days.
        await clear(other);
        for (final d in await marks()) {
          await other.addPeriod(d, d, confirmed: true);
        }
        for (final MapEntry(key: d, value: level)
            in (await withNone()).entries) {
          await other.saveDayLog(
            DayLog(day: d, bleeding: level),
            confirmed: true,
          );
        }
        expect(
          await periods(other),
          await periods(database),
          reason: 'seed $seed',
        );
      }
      report(
        '60 diaries, $checks changes, $questions questions, marked days '
        'checked: $outside outside a period, $inside inside one',
      );
      expect(questions, greaterThan(50));
      expect(outside, greaterThan(500));
      expect(inside, greaterThan(50));
    }, timeout: slow);

    test('setting and taking back the mark changes nothing', () async {
      for (var seed = 0; seed < 30; seed++) {
        final random = Random(seed);
        await clear(database);
        for (var i = 1; i <= days; i++) {
          if (random.nextInt(4) == 0) {
            await database.addPeriod(day(i), day(i), confirmed: true);
          }
          await bleed(
            i,
            level(random),
            flag: random.nextInt(4) == 0,
            confirmed: true,
          );
        }
        for (var step = 0; step < 15; step++) {
          final some = random.nextInt(days) + 1;
          final old = await stored(some);
          if (old == null) continue;
          final before = await periods(database);
          await bleed(some, old.$1, flag: !old.$2, confirmed: true);
          await bleed(some, old.$1, flag: old.$2, confirmed: true);
          expect(
            await periods(database),
            before,
            reason: 'seed $seed, step $step',
          );
        }
      }
    }, timeout: slow);
  });
}
