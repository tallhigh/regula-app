import 'dart:math';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:regula/data/database_failure.dart';
import 'package:regula/data/regula_database.dart';
import 'package:regula/data/tables.dart';
import 'package:regula/domain/cycle.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/period_rules.dart';
import 'package:regula/domain/prediction.dart';
import 'package:regula/domain/records.dart';

import 'support.dart';

const include = LongCycleAnswer.include;
const exclude = LongCycleAnswer.exclude;

/// Shows how much was tested. It holds no user data.
// ignore: avoid_print
void report(String message) => print(message);

void main() {
  late RegulaDatabase database;
  Day day(int number) => Day(2026, 1, 1).addDays(number - 1);
  Cycle cycle(int start, int next) => Cycle(
    start: day(start),
    nextStart: day(next),
    excludedFromPrediction: false,
  );

  setUp(() async {
    database = await RegulaDatabase.open(tempDatabaseFile(), testKey());
    addTearDown(database.close);
  });

  Future<List<Period>> periods() => (database.select(
    database.periods,
  )..orderBy([(t) => OrderingTerm(expression: t.start)])).get();

  Future<int> idOf(int start) async =>
      (await periods()).singleWhere((p) => p.start == day(start)).id;

  /// What the table holds, without the filter of the read method.
  Future<Map<Cycle, LongCycleAnswer>> stored() async => {
    for (final row in await database.select(database.longCycleAnswers).get())
      Cycle(
        start: row.start,
        nextStart: row.nextStart,
        excludedFromPrediction: false,
      ): row.answer,
  };

  Future<void> expectAnswers(Map<Cycle, LongCycleAnswer> expected) async {
    expect(await stored(), expected);
    expect(await database.readLongCycleAnswers(), expected);
  }

  Future<void> add(int start, [int length = 3]) async => expect(
    await database.addPeriod(day(start), day(start + length - 1)),
    isA<PeriodsSaved>(),
  );

  /// Asks first and keeps the answers until the yes. [ended] is how many the
  /// question names.
  Future<void> confirm(
    Future<PeriodResult> Function({required bool confirmed}) change, {
    int ended = 1,
  }) async {
    final before = await stored();
    final result = await change(confirmed: false);
    expect((result as ConfirmationNeeded).endedCycles, hasLength(ended));
    expect(await stored(), before);
    expect(await change(confirmed: true), isA<PeriodsSaved>());
    expect(await stored(), hasLength(before.length - ended));
  }

  Future<void> addAsked(int start, {int length = 3, int ended = 1}) => confirm(
    ({required confirmed}) => database.addPeriod(
      day(start),
      day(start + length - 1),
      confirmed: confirmed,
    ),
    ended: ended,
  );

  Future<void> move(int from, int to) async => expect(
    await database.editPeriod(
      await idOf(from),
      day(to),
      day(to + 2),
      confirmed: true,
    ),
    isA<PeriodsSaved>(),
  );

  group('writing and reading', () {
    setUp(() async {
      for (final start in [1, 101, 131, 231]) {
        await add(start);
      }
    });

    test('a cycle without an answer is not in the map', () async {
      await expectAnswers({});
      await database.saveLongCycleAnswer(cycle(1, 101), include);
      await expectAnswers({cycle(1, 101): include});
    });

    test('"include" and "exclude" are two values', () async {
      await database.saveLongCycleAnswer(cycle(1, 101), include);
      await database.saveLongCycleAnswer(cycle(131, 231), exclude);
      await expectAnswers({cycle(1, 101): include, cycle(131, 231): exclude});
    });

    test('a new answer replaces the earlier one', () async {
      await database.saveLongCycleAnswer(cycle(1, 101), include);
      await database.saveLongCycleAnswer(cycle(1, 101), exclude);
      await expectAnswers({cycle(1, 101): exclude});
    });

    test('the engine stops asking and follows the answer', () async {
      await add(261);
      Future<Prediction> prediction() async => predictIfEnabled(
        enabled: true,
        periods: await periods(),
        today: day(261),
        longCycleAnswers: await database.readLongCycleAnswers(),
      )!;
      expect((await prediction()).unansweredLongCycles, [
        cycle(1, 101),
        cycle(131, 231),
      ]);
      await database.saveLongCycleAnswer(cycle(1, 101), include);
      await database.saveLongCycleAnswer(cycle(131, 231), exclude);
      final result = await prediction();
      expect(result.unansweredLongCycles, isEmpty);
      expect((result as ExpectedRange).usedCycles, [
        cycle(1, 101),
        cycle(101, 131),
        cycle(231, 261),
      ]);
    });

    test('cycles that are not in the diary are refused', () async {
      for (final wrong in [
        cycle(1, 102), // Other dates.
        cycle(2, 101),
        cycle(1, 131), // Over a period.
        cycle(231, 400), // Still running.
        cycle(101, 131), // Not a long one.
        cycle(101, 1),
      ]) {
        await expectLater(
          database.saveLongCycleAnswer(wrong, include),
          throwsFailure(DatabaseFailureKind.invalidInput),
        );
      }
      await expectAnswers({});
    });
  });

  test('90 days is not a long cycle, 91 days is', () async {
    for (final start in [1, 91, 182]) {
      await add(start);
    }
    await expectLater(
      database.saveLongCycleAnswer(cycle(1, 91), include),
      throwsFailure(DatabaseFailureKind.invalidInput),
    );
    await database.saveLongCycleAnswer(cycle(91, 182), include);
    await expectAnswers({cycle(91, 182): include});
  });

  test('over a leap day, clock changes and the new year', () async {
    final starts = [
      Day(2027, 11, 30),
      Day(2028, 2, 29),
      Day(2028, 9, 15),
      Day(2029, 1, 1),
    ];
    for (final start in starts) {
      await database.addPeriod(start, start);
    }
    final cycles = completedCycles(await periods());
    expect(cycles.map((c) => c.length), [91, 199, 108]);
    for (final long in cycles) {
      await database.saveLongCycleAnswer(long, exclude);
    }
    await expectAnswers({for (final long in cycles) long: exclude});
  });

  test('answers are in the file of their own diary', () async {
    final file = tempDatabaseFile();
    final first = await RegulaDatabase.open(file, testKey());
    for (final start in [1, 101]) {
      await add(start);
      await first.addPeriod(day(start), day(start + 2));
    }
    await first.saveLongCycleAnswer(cycle(1, 101), include);
    await first.close();
    await expectAnswers({});

    final again = await RegulaDatabase.open(file, testKey());
    addTearDown(again.close);
    expect(await again.readLongCycleAnswers(), {cycle(1, 101): include});
  });

  group('an answer goes when its cycle goes:', () {
    final kept = {cycle(301, 401): exclude};

    setUp(() async {
      for (final start in [1, 151, 301, 401]) {
        await add(start);
      }
      await database.saveLongCycleAnswer(cycle(1, 151), include);
      await database.saveLongCycleAnswer(cycle(301, 401), exclude);
    });

    test('the period that starts it is deleted', () async {
      await database.deletePeriod(await idOf(1), confirmed: true);
      await expectAnswers(kept);
    });

    test('the period that ends it is deleted', () async {
      await database.deletePeriod(await idOf(151), confirmed: true);
      await expectAnswers(kept);
    });

    test('the period that starts it moves', () async {
      await move(1, 2);
      await expectAnswers(kept);
    });

    test('the period that ends it moves', () async {
      await move(151, 150);
      await expectAnswers(kept);
    });

    test('a period with an answer moves: asked, then gone', () async {
      // Nothing else is lost, so only the answer is a reason to ask.
      final id = await idOf(151);
      await database.editPeriod(id, day(151), day(160));
      Future<PeriodResult> edit({required bool confirmed}) =>
          database.editPeriod(id, day(153), day(160), confirmed: confirmed);
      final before = await periods();
      final result = await edit(confirmed: false);
      expect((result as ConfirmationNeeded).endedCycles, [cycle(1, 151)]);
      expect(result.merged, isEmpty);
      expect(result.removed, isEmpty);
      expect(result.clearedDays, isEmpty);
      expect(
        [for (final p in await periods()) (p.id, p.start, p.end)],
        [for (final p in before) (p.id, p.start, p.end)],
      );
      await expectAnswers({cycle(1, 151): include, ...kept});
      expect(await edit(confirmed: true), isA<PeriodsSaved>());
      expect((await periods())[1].start, day(153));
      await expectAnswers(kept);
    });

    test('a day before the period moves its start', () async {
      await confirm(
        ({required confirmed}) => database.saveDayLog(
          DayLog(day: day(150), bleeding: Bleeding.light),
          confirmed: confirmed,
        ),
      );
      await expectAnswers(kept);
    });

    test('the first day of the period becomes "none"', () async {
      await confirm(
        ({required confirmed}) => database.saveDayLog(
          DayLog(day: day(151), bleeding: Bleeding.none),
          confirmed: confirmed,
        ),
      );
      await expectAnswers(kept);
    });

    test('a new period cuts it in two', () async {
      await addAsked(75);
      await expectAnswers(kept);
    });

    test('a new period leaves one part that is still long', () async {
      await addAsked(20);
      expect(completedCycles(await periods())[1].length, 131);
      await expectAnswers(kept);
    });

    test('a period splits', () async {
      await add(1, 9);
      await expectAnswers({cycle(1, 151): include, ...kept});
      for (final number in [4, 5]) {
        await database.saveDayLog(
          DayLog(day: day(number), bleeding: Bleeding.none),
          confirmed: true,
        );
      }
      expect((await periods())[1].start, day(6));
      await expectAnswers(kept);
    });

    test('two periods join', () async {
      await addAsked(146);
      await database.saveLongCycleAnswer(cycle(1, 146), include);
      await addAsked(149, length: 2, ended: 0);
      expect(await periods(), hasLength(4));
      await expectAnswers({cycle(1, 146): include, ...kept});
      // Now the first period of the long cycle joins the one before it.
      await add(296);
      await database.saveLongCycleAnswer(cycle(146, 296), include);
      await addAsked(299, length: 2);
      await expectAnswers({cycle(1, 146): include, cycle(146, 296): include});
    });

    test('it does not come back with the old dates', () async {
      await move(151, 152);
      await move(152, 151);
      expect(completedCycles(await periods()).first, cycle(1, 151));
      await expectAnswers(kept);

      await add(75);
      await database.deletePeriod(await idOf(75), confirmed: true);
      expect(completedCycles(await periods()).first, cycle(1, 151));
      await expectAnswers(kept);
    });
  });

  group('an answer stays', () {
    final both = {cycle(1, 151): include, cycle(151, 301): exclude};

    setUp(() async {
      for (final start in [1, 151, 301]) {
        await add(start);
      }
      for (final MapEntry(key: long, value: answer) in both.entries) {
        await database.saveLongCycleAnswer(long, answer);
      }
    });

    test('when only the last day of a period changes', () async {
      await database.editPeriod(await idOf(151), day(151), day(156));
      await expectAnswers(both);
    });

    test('when a later period is entered', () async {
      await add(330);
      await expectAnswers(both);
    });

    test('while a question is open, and goes after the yes', () async {
      final id = await idOf(151);
      await database.savePeriodDetails(
        id,
        note: 'N',
        excludedFromPrediction: false,
      );
      expect(await database.deletePeriod(id), isA<ConfirmationNeeded>());
      await expectAnswers(both);
      await database.deletePeriod(id, confirmed: true);
      await expectAnswers({});
    });

    test('when the write fails', () async {
      await expectLater(
        database.saveDayLog(
          DayLog(day: day(150), bleeding: Bleeding.medium, pain: 9),
          confirmed: true,
        ),
        throwsFailure(DatabaseFailureKind.operation),
      );
      await expectAnswers(both);
    });

    test('under the mark of the period, which comes first', () async {
      final id = await idOf(1);
      for (final marked in [true, false]) {
        await database.savePeriodDetails(
          id,
          note: null,
          excludedFromPrediction: marked,
        );
        await expectAnswers(both);
      }
    });
  });

  group('the table rejects', () {
    for (final (name, values) in [
      ('a start that does not exist', "'2026-02-29', '2026-08-01', 'include'"),
      ('a next start with a time', "'2026-01-01', '2026-08-01T10', 'include'"),
      (
        'a next start before the start',
        "'2026-08-01', '2026-01-01', 'include'",
      ),
      ('an unknown answer', "'2026-01-01', '2026-08-01', 'maybe'"),
      ('a missing answer', "'2026-01-01', '2026-08-01', NULL"),
    ]) {
      test(name, () async {
        await expectLater(
          database.customStatement(
            'INSERT INTO long_cycle_answers (start, next_start, answer) '
            'VALUES ($values)',
          ),
          throwsFailure(DatabaseFailureKind.operation),
        );
      });
    }
  });

  test('no text shows the dates or the answer', () async {
    final row = LongCycleAnswerRow(
      start: day(1),
      nextStart: day(101),
      answer: include,
    );
    Object? error;
    try {
      await database.saveLongCycleAnswer(cycle(1, 101), include);
    } on Object catch (e) {
      error = e;
    }
    expect(error, isA<DatabaseFailure>());
    for (final text in ['$row', '${cycle(1, 101)}', '$error']) {
      expect(text, isNot(contains('2026')));
      expect(text, isNot(contains('include')));
    }
  });

  test('random changes leave no answer without its cycle', () async {
    var steps = 0;
    var answered = 0;
    var dropped = 0;
    var datesBack = 0;
    for (var seed = 0; seed < 12; seed++) {
      final random = Random(seed);
      for (final period in await periods()) {
        await database.deletePeriod(period.id, confirmed: true);
      }
      await expectAnswers({});
      // What must be in the table, kept by hand.
      final model = <Cycle, LongCycleAnswer>{};
      final gone = <Cycle>{};
      ({Day from, Day to})? moved;
      for (var step = 0; step < 250; step++) {
        final before = await periods();
        final some = before.isEmpty
            ? null
            : before[random.nextInt(before.length)];
        final long = [
          for (final c in completedCycles(before))
            if (c.length > longCycleDays) c,
        ];
        final start = day(random.nextInt(900) + 1);
        final end = start.addDays(random.nextInt(5));
        final back = moved;
        moved = null;
        switch (random.nextInt(10)) {
          case _ when back != null && random.nextBool():
            final period = before.where((p) => p.start == back.to).firstOrNull;
            if (period != null) {
              await database.editPeriod(
                period.id,
                back.from,
                back.from,
                confirmed: true,
              );
            }
          case 0 || 1 || 2 || 3 when long.isNotEmpty:
            final picked = long[random.nextInt(long.length)];
            final answer = random.nextBool() ? include : exclude;
            await database.saveLongCycleAnswer(picked, answer);
            model[picked] = answer;
            gone.remove(picked);
            answered++;
          case 4 when some != null:
            // A few days away, often into a neighbour's reach.
            final to = some.start.addDays(random.nextInt(9) - 4);
            await database.editPeriod(some.id, to, to, confirmed: true);
            moved = (from: some.start, to: to);
          case 5 when some != null && before.length > 5:
            await database.deletePeriod(some.id, confirmed: true);
          case 6 when some != null:
            await database.saveDayLog(
              DayLog(
                day: some.start.addDays(random.nextInt(8) - 2),
                bleeding:
                    Bleeding.values[random.nextInt(Bleeding.values.length)],
              ),
              confirmed: true,
            );
          case 7 when before.length > 8:
            await database.deletePeriod(before.first.id, confirmed: true);
          case _ when before.length < 9:
            await database.addPeriod(start, end, confirmed: true);
        }
        steps++;
        final cycles = completedCycles(await periods()).toSet();
        final lost = model.keys.where((c) => !cycles.contains(c)).toList();
        dropped += lost.length;
        gone.addAll(lost);
        lost.forEach(model.remove);
        datesBack += gone.where(cycles.contains).length;
        final reason = 'seed $seed, step $step';
        expect(await stored(), model, reason: reason);
        expect(await database.readLongCycleAnswers(), model, reason: reason);
      }
    }
    report(
      '$steps steps, $answered answers, $dropped dropped, '
      '$datesBack steps with the old dates back and no answer',
    );
    expect(dropped, greaterThan(100));
    expect(datesBack, greaterThan(20));
  }, timeout: const Timeout(Duration(minutes: 3)));
}
