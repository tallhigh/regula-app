import 'dart:math';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:regula/data/database_failure.dart';
import 'package:regula/data/regula_database.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/period_rules.dart';
import 'package:regula/domain/records.dart';

import 'support.dart';

const none = Bleeding.none;
const spotting = Bleeding.spotting;
const medium = Bleeding.medium;

/// Shows how much was tested. It holds no user data.
// ignore: avoid_print
void report(String message) => print(message);

void main() {
  late RegulaDatabase database;
  Day day(int number) => Day(2026, 12, 1).addDays(number - 1);

  setUp(() async {
    database = await RegulaDatabase.open(tempDatabaseFile(), testKey());
    addTearDown(database.close);
  });

  Future<List<Period>> periods() => (database.select(
    database.periods,
  )..orderBy([(t) => OrderingTerm(expression: t.start)])).get();

  /// Periods as `first..last note`, with an `X` for the exclusion.
  Future<List<String>> shown() async => [
    for (final p in await periods())
      [
        '${p.start.difference(day(1)) + 1}..${p.end.difference(day(1)) + 1}',
        if (p.excludedFromPrediction) 'X',
        ?p.note,
      ].join(' '),
  ];

  /// Every stored byte of the diary, to show that nothing was written.
  Future<List<Object?>> everything() async => [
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
    bool confirmed = false,
  }) => database.saveDayLog(
    DayLog(day: day(number), bleeding: level),
    confirmed: confirmed,
  );

  Future<void> details(int start, {String? note, bool excluded = false}) async {
    final period = (await periods()).singleWhere((p) => p.start == day(start));
    await database.savePeriodDetails(
      period.id,
      note: note,
      excludedFromPrediction: excluded,
    );
  }

  Future<int> idOf(int start) async =>
      (await periods()).singleWhere((p) => p.start == day(start)).id;

  /// Runs [call], expects a question and an unchanged diary.
  Future<ConfirmationNeeded> expectQuestion(
    Future<PeriodResult> Function() call,
  ) async {
    final before = await everything();
    final result = await call();
    expect(result, isA<ConfirmationNeeded>());
    expect(await everything(), before);
    return result as ConfirmationNeeded;
  }

  group('A1: a correction does not drop the note and the exclusion', () {
    for (final level in [none, spotting, null]) {
      test('when the only day becomes ${level?.name}', () async {
        await bleed(1, medium);
        await details(1, note: 'N', excluded: true);

        final question = await expectQuestion(() => bleed(1, level));
        expect(question.removed.single.note, 'N');
        expect(question.merged, isEmpty);

        await bleed(1, medium);
        expect(await shown(), ['1..1 X N']);
      });
    }

    test('only a confirmed change removes them', () async {
      await bleed(1, medium);
      await details(1, note: 'N');
      expect(await bleed(1, none, confirmed: true), isA<PeriodsSaved>());
      expect(await shown(), isEmpty);
    });

    test('a period without them is removed without a question', () async {
      await bleed(1, medium);
      expect(await bleed(1, none), isA<PeriodsSaved>());
      expect(await shown(), isEmpty);
    });
  });

  group('A2: writing and removing a record restores a period by hand', () {
    for (final number in [1, 3, 5]) {
      for (final level in Bleeding.values) {
        test('day $number, ${level.name}', () async {
          await database.addPeriod(day(1), day(5));
          await details(1, note: 'N', excluded: true);
          await bleed(number, level);
          await bleed(number, null);
          expect(await shown(), ['1..5 X N']);
        });
      }
    }

    test('two inner days', () async {
      await database.addPeriod(day(1), day(5));
      await bleed(2, none);
      await bleed(3, none);
      expect(await shown(), ['1..1', '4..5']);
      await bleed(2, null);
      // Now the two parts become one again.
      await bleed(3, null, confirmed: true);
      expect(await shown(), ['1..5']);
    });

    test('next to a period with only its start entered', () async {
      await database.addPeriod(day(1), day(1));
      await bleed(2, medium);
      expect(await shown(), ['1..2']);
      await bleed(2, null);
      expect(await shown(), ['1..1']);
    });

    test('no level is made up, and the day is not a day record', () async {
      await database.addPeriod(day(1), day(5));
      expect((await database.readMonth(2026, 12)).dayLogs, isEmpty);
    });
  });

  group('A3: joining periods', () {
    setUp(() async {
      await bleed(1, medium);
      await bleed(5, medium);
      await details(1, note: 'A');
      await details(5, note: 'B', excluded: true);
    });

    test('asks first and writes nothing', () async {
      final question = await expectQuestion(() => bleed(3, medium));
      expect(question.removed, isEmpty);
      expect(question.merged.single.map((p) => p.note), ['A', 'B']);
      await bleed(3, null);
      expect(await shown(), ['1..1 A', '5..5 X B']);
    });

    test('after a yes keeps both notes', () async {
      final result = await bleed(3, medium, confirmed: true) as PeriodsSaved;
      expect(result.periods.single.note, 'A\nB');
      expect(await shown(), ['1..5 X A\nB']);
      // Taking it back is a split: note with the first, exclusion with both.
      expect(await bleed(3, null), isA<PeriodsSaved>());
      expect(await shown(), ['1..1 X A\nB', '5..5 X']);
    });

    test('asks too when only one of them has something', () async {
      await details(1);
      final question = await expectQuestion(() => bleed(3, medium));
      expect(question.merged.single, hasLength(2));
    });

    test('asks too when none of them has something', () async {
      await details(1);
      await details(5);
      final question = await expectQuestion(() => bleed(3, medium));
      expect(question.merged.single, hasLength(2));
      await bleed(3, medium, confirmed: true);
      expect(await shown(), ['1..5']);
    });
  });

  test('a split keeps the note first and the exclusion everywhere', () async {
    await database.addPeriod(day(1), day(6));
    await details(1, note: 'N', excluded: true);
    await bleed(3, none);
    expect(await bleed(4, none), isA<PeriodsSaved>());
    expect(await shown(), ['1..2 X N', '5..6 X']);
    // Closing the gap joins two excluded periods again, so it asks.
    await expectQuestion(() => bleed(4, null));
    await bleed(4, null, confirmed: true);
    expect(await shown(), ['1..6 X N']);
  });

  group('periods by hand', () {
    test('an entered range is kept as it is', () async {
      final result = await database.addPeriod(day(1), day(5)) as PeriodsSaved;
      expect(result.periods.single.range.end, day(5));
      expect(await shown(), ['1..5']);
    });

    test('a day recorded as none that contradicts the range asks', () async {
      await database.saveDayLog(DayLog(day: day(5), bleeding: none, pain: 2));
      await bleed(3, none);
      final question = await expectQuestion(
        () => database.addPeriod(day(1), day(5)),
      );
      // Day 3 alone does not cut the range.
      expect(question.clearedDays, [day(5)]);
      await database.addPeriod(day(1), day(5), confirmed: true);
      expect(await shown(), ['1..5']);
      final logs = (await database.readMonth(2026, 12)).dayLogs;
      expect(logs.map((l) => l.bleeding), [none, null]);
      expect(logs.last.pain, 2);
    });

    test('moving a period keeps its id, note and exclusion', () async {
      await database.addPeriod(day(1), day(5));
      await details(1, note: 'N', excluded: true);
      final id = await idOf(1);
      expect(
        await database.editPeriod(id, day(10), day(12)),
        isA<PeriodsSaved>(),
      );
      expect(await shown(), ['10..12 X N']);
      expect(await idOf(10), id);
    });

    test('shortening asks before a recorded level is cleared', () async {
      for (var i = 1; i <= 5; i++) {
        await bleed(i, medium);
      }
      final id = await idOf(1);
      final question = await expectQuestion(
        () => database.editPeriod(id, day(1), day(3)),
      );
      expect(question.clearedDays, [day(4), day(5)]);
      await database.editPeriod(id, day(1), day(3), confirmed: true);
      expect(await shown(), ['1..3']);
      // A later record nearby does not bring the removed days back.
      await bleed(5, medium);
      expect(await shown(), ['1..5']);
      expect((await database.readMonth(2026, 12)).dayLogs, hasLength(4));
    });

    test('shortening a period without records does not ask', () async {
      await database.addPeriod(day(1), day(5));
      final id = await idOf(1);
      expect(
        await database.editPeriod(id, day(2), day(4)),
        isA<PeriodsSaved>(),
      );
      expect(await shown(), ['2..4']);
    });

    test('moving a period onto another one with a note asks', () async {
      await database.addPeriod(day(1), day(2));
      await database.addPeriod(day(10), day(12));
      await details(10, note: 'N');
      final id = await idOf(1);
      final question = await expectQuestion(
        () => database.editPeriod(id, day(8), day(9)),
      );
      expect(question.merged.single, hasLength(2));
    });

    test('deleting asks about notes and levels, then removes both', () async {
      await database.addPeriod(day(1), day(3));
      await database.saveDayLog(DayLog(day: day(2), bleeding: medium, pain: 1));
      await details(1, note: 'N');
      final id = await idOf(1);
      final question = await expectQuestion(() => database.deletePeriod(id));
      expect(question.removed.single.note, 'N');
      expect(question.clearedDays, [day(2)]);
      await database.deletePeriod(id, confirmed: true);
      expect(await shown(), isEmpty);
      final log = (await database.readMonth(2026, 12)).dayLogs.single;
      expect((log.bleeding, log.pain), (null, 1));
      // It does not come back with the next record nearby.
      await bleed(4, spotting);
      expect(await shown(), isEmpty);
    });
  });

  Future<List<int>> marks() async => [
    for (final row in await database.select(database.periodDays).get())
      row.day.difference(day(1)) + 1,
  ]..sort();

  /// The ranges of all entries, as day numbers.
  Future<List<(int, int)>> ranges() async => [
    for (final entry in await (database.select(
      database.periodEntries,
    )..orderBy([(t) => OrderingTerm(expression: t.start)])).get())
      (entry.start.difference(day(1)) + 1, entry.end.difference(day(1)) + 1),
  ];

  group('a deleted or moved period does not come back', () {
    for (final note in [null, 'N']) {
      test('deleted, with a "none" on its last day, note $note', () async {
        await database.addPeriod(day(1), day(5));
        await details(1, note: note);
        await bleed(5, none);
        expect(await shown(), ['1..4${note == null ? '' : ' N'}']);
        await database.deletePeriod(await idOf(1), confirmed: true);
        await bleed(5, null);
        expect(await shown(), isEmpty);
      });
    }

    test('moved, with a "none" on its first day', () async {
      await database.addPeriod(day(1), day(5));
      await bleed(1, none);
      await database.editPeriod(await idOf(2), day(20), day(24));
      await bleed(1, null);
      expect(await shown(), ['20..24']);
    });

    test('shortened, with a "none" after the old end', () async {
      await database.addPeriod(day(1), day(5));
      await bleed(5, none);
      await database.editPeriod(await idOf(1), day(1), day(2));
      await bleed(5, null);
      expect(await shown(), ['1..2']);
    });

    test('one part of a split period, the other part stays', () async {
      await database.addPeriod(day(1), day(8));
      await bleed(4, none);
      await bleed(5, none);
      expect(await shown(), ['1..3', '6..8']);
      await database.deletePeriod(await idOf(1));
      expect(await shown(), ['6..8']);
      expect(await marks(), [6, 7, 8]);
      await bleed(4, null);
      await bleed(5, null);
      expect(await shown(), ['6..8']);
    });

    test('hidden marks on both sides', () async {
      await database.addPeriod(day(1), day(3));
      for (final number in [1, 2, 3]) {
        await bleed(number, none);
      }
      expect(await shown(), isEmpty);
      // Taking one "none" back is an undo, so the entered day returns.
      await bleed(2, null);
      expect(await shown(), ['2..2']);
      await database.deletePeriod(await idOf(2));
      await bleed(1, null);
      await bleed(3, null);
      expect(await shown(), isEmpty);
    });

    test('more hidden days than the first loaded window', () async {
      await database.addPeriod(day(1), day(100));
      for (var number = 2; number <= 100; number++) {
        await bleed(number, none);
      }
      expect(await shown(), ['1..1']);
      await database.deletePeriod(await idOf(1));
      expect(await marks(), isEmpty);
    });
  });

  group('marks belong to the entry that made them', () {
    // Records of days 2 and 3 that were there before the entry of 1..6.
    final earlier = {
      'spotting, then none': [
        (2, [spotting]),
        (3, [none]),
      ],
      'spotting twice': [
        (2, [spotting]),
        (3, [spotting]),
      ],
      'medium changed to none': [
        (2, [medium, none]),
        (3, [medium, none]),
      ],
      'none twice': [
        (2, [none]),
        (3, [none]),
      ],
    };
    for (final MapEntry(key: name, value: records) in earlier.entries) {
      for (final move in [false, true]) {
        test('${move ? 'moving' : 'deleting'} leaves nothing behind over '
            'older records: $name', () async {
          for (final (number, levels) in records) {
            await bleed(number, levels.first);
          }
          await database.addPeriod(day(1), day(6), confirmed: true);
          for (final (number, levels) in records) {
            await bleed(number, levels.last);
          }
          await bleed(1, none);
          final id = (await periods()).last.id;
          move
              ? await database.editPeriod(id, day(20), day(22), confirmed: true)
              : await database.deletePeriod(id, confirmed: true);
          for (final number in [1, 2, 3]) {
            final log = (await database.readMonth(
              2026,
              12,
            )).dayLogs.where((l) => l.day == day(number)).firstOrNull;
            if (log?.bleeding == none) await bleed(number, null);
          }
          expect(await shown(), [if (move) '20..22']);
        });
      }
    }

    for (final move in [false, true]) {
      test('${move ? 'moving' : 'deleting'} a period keeps the hidden mark '
          'of its neighbour', () async {
        await database.addPeriod(day(6), day(10));
        await bleed(6, none);
        await database.addPeriod(day(1), day(4));
        final id = await idOf(1);
        move
            ? await database.editPeriod(id, day(20), day(22))
            : await database.deletePeriod(id);
        await bleed(6, null);
        expect(await shown(), ['6..10', if (move) '20..22']);
      });
    }

    for (final edit in [false, true]) {
      for (final move in [false, true]) {
        test(
          '${edit ? 'lengthening' : 'entering'} over recorded days, then '
          '${move ? 'moving' : 'deleting'} what is left without a mark',
          () async {
            for (final number in [1, 2, 3]) {
              await bleed(number, medium);
            }
            edit
                ? await database.editPeriod(await idOf(1), day(1), day(5))
                : await database.addPeriod(day(1), day(5));
            await bleed(4, none);
            await bleed(5, none);
            expect(await shown(), ['1..3']);
            final id = await idOf(1);
            move
                ? await database.editPeriod(
                    id,
                    day(20),
                    day(22),
                    confirmed: true,
                  )
                : await database.deletePeriod(id, confirmed: true);
            await bleed(4, null);
            await bleed(5, null);
            expect(await shown(), [if (move) '20..22']);
          },
        );
      }
    }

    test('entering next to and over a recorded period covers it', () async {
      for (final number in [1, 2, 3]) {
        await bleed(number, medium);
      }
      await database.addPeriod(day(3), day(5));
      for (final number in [3, 4, 5]) {
        await bleed(number, none);
      }
      await database.deletePeriod(await idOf(1), confirmed: true);
      expect(await marks(), isEmpty);
    });

    test('a joined period takes the marks of both entries along', () async {
      await database.addPeriod(day(1), day(5));
      await database.addPeriod(day(7), day(12), confirmed: true);
      expect(await shown(), ['1..12']);
      await bleed(1, none);
      await bleed(12, none);
      await database.deletePeriod(await idOf(2));
      expect(await marks(), isEmpty);
    });

    test('entries that are apart again are deleted apart', () async {
      await database.addPeriod(day(1), day(3));
      await database.addPeriod(day(5), day(7), confirmed: true);
      for (final number in [3, 4, 5]) {
        await bleed(number, none);
      }
      await database.deletePeriod(await idOf(1));
      expect(await marks(), [5, 6, 7]);
      await bleed(5, null);
      expect(await shown(), ['5..7']);
    });

    test('entering the visible days again takes over the hidden one', () async {
      await database.addPeriod(day(1), day(5));
      await bleed(5, none);
      await database.addPeriod(day(1), day(4));
      await database.deletePeriod(await idOf(1));
      expect(await marks(), isEmpty);
    });

    test('entering a longer period takes over the shorter one', () async {
      await database.addPeriod(day(1), day(2));
      await database.addPeriod(day(1), day(5));
      for (final number in [3, 4, 5]) {
        await bleed(number, none);
      }
      await database.deletePeriod(await idOf(1));
      expect(await marks(), isEmpty);
    });

    test('entering over hidden days joins the older entry', () async {
      await database.addPeriod(day(1), day(10));
      for (var number = 1; number <= 5; number++) {
        await bleed(number, none);
      }
      await database.addPeriod(day(1), day(2), confirmed: true);
      expect(await shown(), ['1..2', '6..10']);
      expect(await ranges(), [(1, 10)]);
      // An undo still works while nothing is deleted.
      await bleed(5, null);
      expect(await shown(), ['1..2', '5..10']);
      await bleed(5, none);
      await database.deletePeriod(await idOf(1));
      expect(await marks(), [6, 7, 8, 9, 10]);
      expect(await ranges(), [(6, 10)]);
    });

    test('a neighbour that does not overlap is an entry of its own', () async {
      await database.addPeriod(day(1), day(3));
      await database.addPeriod(day(4), day(6), confirmed: true);
      expect(await shown(), ['1..6']);
      expect(await ranges(), [(1, 3), (4, 6)]);
      await database.addPeriod(day(3), day(4));
      expect(await ranges(), [(1, 6)]);
    });

    test('an entry is dropped once nothing is left of it', () async {
      for (final number in [1, 2, 3]) {
        await bleed(number, medium);
      }
      await database.addPeriod(day(1), day(3));
      expect(await ranges(), [(1, 3)]);
      await bleed(1, none);
      await bleed(2, none);
      expect(await ranges(), [(1, 3)]);
      await bleed(3, none);
      expect(await ranges(), isEmpty);
      // Hidden marks keep an entry, so an undo is possible.
      await database.addPeriod(day(10), day(10));
      await bleed(10, none);
      expect(await ranges(), [(10, 10)]);
    });

    test('a moved part of a split period is an entry of its own', () async {
      await database.addPeriod(day(1), day(8));
      await bleed(4, none);
      await bleed(5, none);
      await database.editPeriod(await idOf(1), day(20), day(22));
      expect(await marks(), [6, 7, 8, 20, 21, 22]);
      await bleed(20, none);
      await database.deletePeriod(await idOf(6));
      await bleed(20, null);
      expect(await shown(), ['20..22']);
    });

    test('a period without marks leaves all marks alone', () async {
      await database.addPeriod(day(5), day(8));
      await bleed(5, none);
      await bleed(1, medium);
      await bleed(2, medium);
      await database.deletePeriod(await idOf(1), confirmed: true);
      expect(await marks(), [5, 6, 7, 8]);
    });
  });

  group('only days without a level are marked', () {
    test('saving a recorded period with the same dates', () async {
      for (final number in [1, 2, 3]) {
        await bleed(number, medium);
      }
      await database.editPeriod(await idOf(1), day(1), day(3));
      expect(await marks(), isEmpty);
      await bleed(3, null);
      expect(await shown(), ['1..2']);
    });

    test('making a recorded period longer', () async {
      for (final number in [1, 2, 3]) {
        await bleed(number, medium);
      }
      await database.editPeriod(await idOf(1), day(1), day(5));
      expect(await marks(), [4, 5]);
    });

    test('entering a period over recorded days', () async {
      await bleed(2, medium);
      await database.addPeriod(day(1), day(3));
      expect(await marks(), [1, 3]);
      expect(await shown(), ['1..3']);
    });

    test('a first day with spotting is marked, or it would not start '
        'the period', () async {
      await bleed(1, spotting);
      await bleed(3, spotting);
      await database.addPeriod(day(1), day(3));
      expect(await marks(), [1, 2]);
      expect(await shown(), ['1..3']);
    });

    test('an edit keeps marks that lie under a level', () async {
      await database.addPeriod(day(1), day(5));
      await bleed(1, medium);
      await database.editPeriod(await idOf(1), day(1), day(6));
      await bleed(1, null);
      expect(await shown(), ['1..6']);
    });
  });

  test('a month shows which days were entered by hand', () async {
    await database.addPeriod(day(1), day(3));
    await database.addPeriod(day(31), day(32));
    await bleed(6, medium);
    await bleed(8, medium);
    expect(await shown(), ['1..3', '6..8', '31..32']);
    final december = await database.readMonth(2026, 12);
    expect(december.markedDays, {day(1), day(2), day(3), day(31)});
    expect((await database.readMonth(2027, 1)).markedDays, {day(32)});
  });

  test('across the new year, and part of both months', () async {
    await database.saveDayLog(DayLog(day: Day(2026, 12, 30), bleeding: medium));
    await database.saveDayLog(DayLog(day: Day(2027, 1, 1), bleeding: medium));
    expect((await periods()).single.end, Day(2027, 1, 1));
    expect((await database.readMonth(2026, 12)).periods, hasLength(1));
    expect((await database.readMonth(2027, 1)).periods, hasLength(1));
    expect((await database.readMonth(2027, 2)).periods, isEmpty);
  });

  test('a stretch longer than the first loaded window', () async {
    await database.batch((batch) {
      for (var i = 2; i <= 200; i++) {
        batch.insert(
          database.dayLogs,
          DayLogsCompanion.insert(day: day(i), bleeding: const Value(spotting)),
        );
      }
    });
    await bleed(1, medium);
    expect(await shown(), ['1..200']);
    await bleed(1, null);
    expect(await shown(), isEmpty);
  });

  test('a rejected record leaves the periods as they were', () async {
    await expectLater(
      database.saveDayLog(DayLog(day: day(1), bleeding: medium, pain: 9)),
      throwsFailure(DatabaseFailureKind.operation),
    );
    expect(await everything(), isEmpty);
  });

  group('random diaries', () {
    const days = 24;
    // Hundreds of diaries, thousands of writes, each through the database
    // isolate. On the CI runner this needs more than the default 30 s.
    const slow = Timeout(Duration(minutes: 3));

    /// The periods the rules give for all stored day records together.
    Future<List<(Day, Day)>> expected() async => [
      for (final range in periodRanges(
        bleeding: {
          for (final log in await database.select(database.dayLogs).get())
            log.day: ?log.bleeding,
        },
        marked: {
          for (final row in await database.select(database.periodDays).get())
            row.day,
        },
      ))
        (range.start, range.end),
    ];

    Future<List<(Day, Day)>> stored() async => [
      for (final p in await periods()) (p.start, p.end),
    ];

    Future<void> clear() => database.transaction(() async {
      await database.delete(database.dayLogs).go();
      await database.delete(database.periodEntries).go();
      await database.delete(database.periods).go();
    });

    Bleeding? level(Random random) =>
        [null, ...Bleeding.values][random.nextInt(Bleeding.values.length + 1)];

    test('the same records in any order give the same periods', () async {
      for (var seed = 0; seed < 60; seed++) {
        final random = Random(seed);
        // Mark first, level second, so each day ends with the same records.
        final marked = [for (var i = 0; i < days; i++) random.nextInt(4) == 0];
        final levels = [for (var i = 0; i < days; i++) level(random)];
        final results = <List<(Day, Day)>>[];
        for (var order = 0; order < 3; order++) {
          await clear();
          final numbers = [for (var i = 1; i <= days; i++) i]..shuffle(random);
          for (final number in numbers) {
            if (marked[number - 1]) {
              await database.addPeriod(
                day(number),
                day(number),
                confirmed: true,
              );
            }
            await bleed(number, levels[number - 1], confirmed: true);
          }
          results.add(await stored());
          expect(results.last, await expected(), reason: 'seed $seed');
        }
        expect(results[1], results[0], reason: 'seed $seed');
        expect(results[2], results[0], reason: 'seed $seed');
      }
    }, timeout: slow);

    test('writing and undoing a level changes nothing', () async {
      for (var seed = 0; seed < 40; seed++) {
        final random = Random(seed);
        await clear();
        for (var i = 1; i <= days; i++) {
          if (random.nextInt(4) == 0) {
            await database.addPeriod(day(i), day(i), confirmed: true);
          }
          await bleed(i, level(random), confirmed: true);
        }
        for (var step = 0; step < 15; step++) {
          final number = random.nextInt(days) + 1;
          final row = await (database.select(
            database.dayLogs,
          )..where((t) => t.day.equalsValue(day(number)))).getSingleOrNull();
          final before = await stored();
          await bleed(number, level(random), confirmed: true);
          await bleed(number, row?.bleeding, confirmed: true);
          expect(await stored(), before, reason: 'seed $seed, step $step');
        }
      }
    }, timeout: slow);

    test('no call without a yes loses a note or an exclusion', () async {
      var questions = 0;
      for (var seed = 0; seed < 40; seed++) {
        final random = Random(seed);
        await clear();
        var notes = 0;
        for (var step = 0; step < 40; step++) {
          final before = await periods();
          final number = random.nextInt(days) + 1;
          final last = day(number + random.nextInt(4));
          final some = before.isEmpty
              ? null
              : before[random.nextInt(before.length)];
          final contents = await everything();
          final PeriodResult result;
          switch (random.nextInt(8)) {
            case 0:
              result = await database.addPeriod(day(number), last);
            case 1 when some != null:
              result = await database.editPeriod(some.id, day(number), last);
            case 2 when some != null:
              result = await database.deletePeriod(some.id);
            case 3 when some != null:
              await database.savePeriodDetails(
                some.id,
                note: some.note ?? 'note ${notes++}',
                excludedFromPrediction: some.excludedFromPrediction,
              );
              continue;
            default:
              result = await bleed(number, level(random));
          }
          final reason = 'seed $seed, step $step';
          if (result is ConfirmationNeeded) {
            questions++;
            expect(await everything(), contents, reason: reason);
          }
          Set<(int, String)> noted(List<Period> list) => {
            for (final p in list)
              if (p.note case final note?) (p.id, note),
          };
          expect(noted(await periods()), noted(before), reason: reason);
          expect(await stored(), await expected(), reason: reason);
        }
      }
      expect(questions, greaterThan(50));
    }, timeout: slow);

    test('clearing every "none" never brings a removed period back, and '
        'other entries stay as they were', () async {
      Future<Map<Day, int>> marked() async => {
        for (final row in await database.select(database.periodDays).get())
          row.day: row.entry,
      };
      Future<List<PeriodEntry>> entries() =>
          database.select(database.periodEntries).get();
      Future<Map<Day, Bleeding?>> levels() async => {
        for (final log in await database.select(database.dayLogs).get())
          log.day: log.bleeding,
      };

      var diaries = 0;
      var moves = 0;
      var withHidden = 0;
      var withOthers = 0;
      var withoutMark = 0;
      for (var seed = 0; seed < 600; seed++) {
        final random = Random(seed);
        int anyDay() => random.nextInt(days) + 1;
        await clear();
        // Records from before the first entry, half of the time with a period
        // made of records alone.
        for (var i = 0; i < 8; i++) {
          await bleed(anyDay(), [none, spotting, medium][random.nextInt(3)]);
        }
        final run = seed.isEven ? anyDay() : null;
        final length = random.nextInt(3) + 1;
        if (run != null) {
          for (var i = 0; i <= length; i++) {
            await bleed(run + i, medium);
          }
        }
        for (var step = 0; step < 3; step++) {
          // The first entry lies over the run or next to it.
          final near = run != null && step == 0;
          final first = near ? run + random.nextInt(length + 2) : anyDay();
          final last = first + random.nextInt(near ? 5 : 9);
          final under = (await periods())
              .where((p) => p.range.contains(day(first)))
              .firstOrNull;
          if (near && under != null && random.nextBool()) {
            await database.editPeriod(
              under.id,
              under.start,
              day(last),
              confirmed: true,
            );
          } else {
            await database.addPeriod(day(first), day(last), confirmed: true);
          }
          if (near) {
            // Leaves the records and hides the marks.
            for (final d in (await marked()).keys.toList()) {
              if (random.nextInt(5) > 0) {
                await bleed(d.difference(day(1)) + 1, none, confirmed: true);
              }
            }
          }
          for (var i = 0; i < 3; i++) {
            await bleed(
              anyDay(),
              random.nextInt(4) == 0 ? level(random) : none,
            );
          }
        }
        final before = await periods();
        if (before.isEmpty) continue;
        diaries++;
        final marksBefore = await marked();
        final entriesBefore = await entries();
        final reason = 'seed $seed';
        for (final a in entriesBefore) {
          for (final b in entriesBefore) {
            expect(a.id != b.id && a.range.overlaps(b.range), isFalse);
          }
        }

        bool hasOwnMark(Period p) => p.range.days.any(marksBefore.containsKey);
        bool hasEntry(Period p) =>
            entriesBefore.any((e) => e.range.overlaps(p.range));
        // Prefer a period whose entry left no mark on its days.
        final bare = before.where((p) => hasEntry(p) && !hasOwnMark(p));
        final old = bare.firstOrNull ?? before[random.nextInt(before.length)];
        if (bare.isNotEmpty) withoutMark++;

        // What belongs to the period, straight from the stored ranges.
        final own = entriesBefore
            .where((e) => e.range.overlaps(old.range))
            .toList();
        final ownIds = {for (final e in own) e.id};
        bool inOther(Day d) =>
            before.any((p) => p.id != old.id && p.range.contains(d));
        final gone = {
          ...old.range.days,
          for (final e in own) ...e.range.days.where((d) => !inOther(d)),
        };
        if (marksBefore.keys.any(
          (d) => gone.contains(d) && !old.range.contains(d),
        )) {
          withHidden++;
        }

        DayRange? target;
        final start = anyDay();
        final range = DayRange(day(start), day(start + random.nextInt(4)));
        final same = range.start == old.start && range.end == old.end;
        if (random.nextBool() && !same) {
          moves++;
          target = range;
          await database.editPeriod(
            old.id,
            range.start,
            range.end,
            confirmed: true,
          );
          gone.removeAll(range.days);
        } else {
          await database.deletePeriod(old.id, confirmed: true);
        }

        // Entries that neither the old nor the new place touches.
        final covered = [
          ?target,
          for (final p in before)
            if (p.id != old.id && (target?.overlaps(p.range) ?? false)) p.range,
        ];
        final foreign = entriesBefore.where(
          (e) => !ownIds.contains(e.id) && !covered.any(e.range.overlaps),
        );
        if (foreign.isNotEmpty) withOthers++;
        final marksAfter = await marked();
        final entriesAfter = {for (final e in await entries()) e.id: e.range};
        for (final e in foreign) {
          expect(entriesAfter[e.id]?.start, e.start, reason: reason);
          expect(entriesAfter[e.id]?.end, e.end, reason: reason);
          expect(
            marksAfter.keys.where((d) => marksAfter[d] == e.id).toSet(),
            marksBefore.keys.where((d) => marksBefore[d] == e.id).toSet(),
            reason: reason,
          );
        }
        // Everything else that had a mark still has one.
        expect(
          marksAfter.keys.toSet().difference({...?target?.days}),
          marksBefore.keys.toSet().difference(gone).difference({
            ...?target?.days,
          }),
          reason: reason,
        );

        final nones = [
          for (final MapEntry(key: d, value: level) in (await levels()).entries)
            if (level == none) d,
        ]..shuffle(random);
        for (final d in nones) {
          await database.saveDayLog(DayLog(day: d), confirmed: true);
          final recorded = await levels();
          expect(
            (await marked()).keys.toSet().intersection(gone),
            isEmpty,
            reason: reason,
          );
          for (final p in await periods()) {
            expect(gone, isNot(contains(p.start)), reason: reason);
            // Older spotting may still follow the period of another entry.
            if (recorded[p.end] != spotting) {
              expect(gone, isNot(contains(p.end)), reason: reason);
            }
          }
        }
        // Nothing hides the others any more, so all their days are back.
        final last = await periods();
        for (final e in foreign) {
          for (final d in marksBefore.keys.where(
            (d) => marksBefore[d] == e.id,
          )) {
            expect(
              last.any((p) => p.range.contains(d)),
              isTrue,
              reason: reason,
            );
          }
        }
      }
      report(
        '$diaries diaries, $moves moved, $withHidden with hidden marks, '
        '$withoutMark without a mark on the days of the period, '
        '$withOthers with other entries',
      );
      expect(diaries, greaterThan(500));
      expect(withHidden, greaterThan(100));
      expect(withoutMark, greaterThan(100));
      expect(withOthers, greaterThan(100));
    }, timeout: slow);
  });
}
