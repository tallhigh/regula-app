import 'package:flutter_test/flutter_test.dart';
import 'package:regula/data/database_failure.dart';
import 'package:regula/data/regula_database.dart';
import 'package:regula/domain/cycle.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/period_rules.dart';
import 'package:regula/domain/prediction.dart';

import 'support.dart';

void main() {
  late RegulaDatabase database;

  setUp(() async {
    database = await RegulaDatabase.open(tempDatabaseFile(), testKey());
    addTearDown(database.close);
  });

  /// Enters a period of five days and returns its id.
  Future<int> add(Day start) async {
    final result = await database.addPeriod(start, start.addDays(4));
    return (result as PeriodsSaved).periods.single.id;
  }

  test('an empty diary has no periods', () async {
    expect(await database.readPeriods(), isEmpty);
  });

  test('one period, without a note and without a mark', () async {
    final id = await add(Day(2026, 11, 24));
    final period = (await database.readPeriods()).single;
    expect(period.id, id);
    expect(period.start, Day(2026, 11, 24));
    expect(period.end, Day(2026, 11, 28));
    expect(period.excludedFromPrediction, isFalse);
    expect(period.note, isNull);
  });

  test('all years, oldest first, whatever was entered first', () async {
    final starts = [Day(2027, 1, 4), Day(2016, 2, 29), Day(2026, 12, 1)];
    for (final start in starts) {
      await add(start);
    }
    expect((await database.readPeriods()).map((p) => p.start), [
      starts[1],
      starts[2],
      starts[0],
    ]);
  });

  test('the mark is on its own period only', () async {
    await add(Day(2026, 10, 17));
    final marked = await add(Day(2026, 11, 24));
    await add(Day(2026, 12, 28));
    await database.savePeriodDetails(
      marked,
      note: null,
      excludedFromPrediction: true,
    );
    expect(
      (await database.readPeriods()).map((p) => p.excludedFromPrediction),
      [false, true, false],
    );
  });

  test('only DatabaseFailure leaves', () async {
    await database.close();
    await expectLater(
      database.readPeriods(),
      throwsFailure(DatabaseFailureKind.operation),
    );
  });

  test('periods, answers and engine together', () async {
    final ids = <Day, int>{
      for (final start in [
        // 100, 34, 41, 29, 47, 36 and 38 days.
        Day(2026, 1, 3),
        Day(2026, 4, 13),
        Day(2026, 5, 17),
        Day(2026, 6, 27),
        Day(2026, 7, 26),
        Day(2026, 9, 11),
        Day(2026, 10, 17),
        Day(2026, 11, 24),
      ])
        start: await add(start),
    };
    Future<ExpectedRange> prediction() async =>
        predictIfEnabled(
              enabled: true,
              periods: await database.readPeriods(),
              today: Day(2026, 12, 22),
              longCycleAnswers: await database.readLongCycleAnswers(),
            )!
            as ExpectedRange;

    final before = await prediction();
    expect(before.range.start, Day(2026, 12, 28));
    expect(before.range.end, Day(2027, 1, 4));
    final long = before.unansweredLongCycles.single;
    expect(long.length, 100);

    await database.saveLongCycleAnswer(long, LongCycleAnswer.include);
    final answered = await prediction();
    expect(answered.unansweredLongCycles, isEmpty);
    expect(answered.usedCycles, hasLength(7));

    await database.savePeriodDetails(
      ids[Day(2026, 7, 26)]!,
      note: null,
      excludedFromPrediction: true,
    );
    expect((await prediction()).usedCycles.map((c) => c.length), [
      100,
      34,
      41,
      29,
      36,
      38,
    ]);
    expect(completedCycles(await database.readPeriods()), hasLength(7));
  });
}
