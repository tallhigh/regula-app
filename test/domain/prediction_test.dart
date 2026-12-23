import 'package:flutter_test/flutter_test.dart';
import 'package:regula/domain/cycle.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/prediction.dart';
import 'package:regula/domain/records.dart';

import 'periods.dart';

const _example = [34, 41, 29, 47, 36, 38];

void main() {
  final last = Day(2026, 11, 24);

  Prediction run(
    List<int> lengths, {
    Day? start,
    Day? today,
    Set<int> excluded = const {},
    Map<Cycle, LongCycleAnswer> answers = const {},
  }) => predict(
    periods: periodsFrom(
      startsBefore(start ?? last, lengths),
      excluded: excluded,
    ),
    today: today ?? start ?? last,
    longCycleAnswers: answers,
  );

  ExpectedRange range(
    List<int> lengths, {
    Day? start,
    Day? today,
    Set<int> excluded = const {},
    Map<Cycle, LongCycleAnswer> answers = const {},
  }) => run(
    lengths,
    start: start,
    today: today,
    excluded: excluded,
    answers: answers,
  ) as ExpectedRange;

  void expectDays(ExpectedRange result, Day start, Day end) {
    expect(result.range.start, start);
    expect(result.range.end, end);
  }

  test('the example of the task', () {
    final today = Day(2026, 12, 22);
    final result = range(_example, today: today);
    expect((result.minDays, result.maxDays), (34, 41));
    expectDays(result, Day(2026, 12, 28), Day(2027, 1, 4));
    expect(result.lastStart, last);
    expect(result.usedCycles.map((c) => c.length), _example);
    expect(result.unansweredLongCycles, isEmpty);
    // The widget in the design says "in 6 to 13 days".
    final status = result.status as RangeAhead;
    expect((status.daysUntilStart, status.daysUntilEnd), (6, 13));
    expect(cycleDay(periodsFrom([last]), today), 29);
  });

  group('percentiles', () {
    test('are exact for the example', () {
      final sorted = [..._example]..sort();
      expect(sorted, [29, 34, 36, 38, 41, 47]);
      expect(percentileHundredths(sorted, 20), 3400);
      expect(percentileHundredths(sorted, 80), 4100);
    });

    test('are interpolated, then rounded down and up', () {
      expect(percentileHundredths([20, 24, 31], 20), 2160);
      expect(percentileHundredths([20, 24, 31], 80), 2820);
      expect(lengthRange([31, 20, 24]), (min: 21, max: 29));
    });

    test('hit the ends and a single value', () {
      expect(percentileHundredths([20, 24, 31], 0), 2000);
      expect(percentileHundredths([20, 24, 31], 100), 3100);
      expect(percentileHundredths([33], 80), 3300);
    });
  });

  group('the range covers at least 3 days', () {
    test('equal lengths get one day on both sides', () {
      expect(lengthRange([30, 30, 30]), (min: 29, max: 31));
      final result = range([30, 30, 30]);
      expect(result.range.days, hasLength(3));
    });

    test('two days get one day on both sides', () {
      expect(lengthRange([30, 30, 31]), (min: 29, max: 32));
    });

    test('three days stay as they are', () {
      expect(lengthRange([30, 31, 32]), (min: 30, max: 32));
    });
  });

  group('too few cycles', () {
    void expectTooFew(Prediction result, int available) {
      expect(result, isA<NotEnoughCycles>());
      result as NotEnoughCycles;
      expect((result.available, result.required), (available, 3));
    }

    test('no period, one period, two cycles', () {
      expectTooFew(predict(periods: [], today: last), 0);
      expectTooFew(run([]), 0);
      expectTooFew(run([34, 41]), 2);
    });

    test('three cycles are enough', () {
      expect(run([34, 41, 29]), isA<ExpectedRange>());
    });

    test('excluded cycles do not count', () {
      expectTooFew(run([34, 41, 29, 47], excluded: {0, 2}), 2);
    });
  });

  group('periods marked as excluded', () {
    test('take out the cycle they start, not the one they end', () {
      final result = range([30, 31, 60, 70, 32, 33], excluded: {3});
      expect(result.usedCycles.map((c) => c.length), [30, 31, 60, 32, 33]);
    });

    test('the last period is still where the count starts', () {
      final result = range([30, 31, 32, 60], excluded: {4});
      expect(result.usedCycles.map((c) => c.length), [30, 31, 32, 60]);
      expect(result.lastStart, last);
      // 30.6 and 43.2 days.
      expectDays(result, last.addDays(30), last.addDays(44));
    });
  });

  group('the last 12 cycles', () {
    test('older ones are not used', () {
      final result = range([80, 80, 80, ...List.filled(12, 30)]);
      expect(result.usedCycles, hasLength(12));
      expect((result.minDays, result.maxDays), (29, 31));
    });

    test('are counted after the excluded ones are out', () {
      final result = range(
        [
          40, 41, 42, //
          ...List.filled(12, 30),
        ],
        excluded: {8},
      );
      expect(result.usedCycles.map((c) => c.length), [
        42,
        ...List.filled(11, 30),
      ]);
    });
  });

  group('cycles over 90 days', () {
    const lengths = [30, 91, 31, 32];
    final long = completedCycles(periodsFrom(startsBefore(last, lengths)))[1];

    test('are reported and stay out until there is an answer', () {
      final result = range(lengths);
      expect(result.unansweredLongCycles, [long]);
      expect(result.unansweredLongCycles.single.length, 91);
      expect(result.usedCycles.map((c) => c.length), [30, 31, 32]);
    });

    test('are reported when there is no range too', () {
      final result = run([30, 91, 31]);
      expect((result as NotEnoughCycles).available, 2);
      expect(result.unansweredLongCycles.single.length, 91);
    });

    test('count after the answer "include"', () {
      final result = range(lengths, answers: {long: LongCycleAnswer.include});
      expect(result.unansweredLongCycles, isEmpty);
      expect(result.usedCycles.map((c) => c.length), lengths);
    });

    test('stay out after the answer "exclude"', () {
      final result = range(lengths, answers: {long: LongCycleAnswer.exclude});
      expect(result.unansweredLongCycles, isEmpty);
      expect(result.usedCycles.map((c) => c.length), [30, 31, 32]);
    });

    test('an answer does not hold for other dates', () {
      final result = range(
        [30, 92, 31, 32],
        answers: {long: LongCycleAnswer.include},
      );
      expect(result.unansweredLongCycles.single.length, 92);
    });

    test('90 days is not over 90 days', () {
      final result = range([30, 90, 31]);
      expect(result.unansweredLongCycles, isEmpty);
      expect(result.usedCycles, hasLength(3));
    });

    test('there is no question if the period that starts it is excluded', () {
      final result = range([...lengths, 33], excluded: {1});
      expect(result.unansweredLongCycles, isEmpty);
      expect(result.usedCycles.map((c) => c.length), [30, 31, 32, 33]);
      final answered = range(
        [...lengths, 33],
        excluded: {1},
        answers: {
          completedCycles(periodsFrom(startsBefore(last, [...lengths, 33])))[1]:
              LongCycleAnswer.include,
        },
      );
      expect(answered.usedCycles.map((c) => c.length), [30, 31, 32, 33]);
    });

    test('there is a question if only the period that ends it is excluded', () {
      final result = range([...lengths, 33], excluded: {2});
      expect(result.unansweredLongCycles.single.length, 91);
      expect(result.usedCycles.map((c) => c.length), [30, 32, 33]);
    });

    test('there is no question if the answer cannot change the range', () {
      expect(range([91, ...List.filled(12, 30)]).unansweredLongCycles, isEmpty);
      expect(
        range([91, ...List.filled(11, 30)]).unansweredLongCycles,
        hasLength(1),
      );
    });

    test('the running cycle is not one of them', () {
      final result = range([30, 31, 32], today: last.addDays(200));
      expect(result.unansweredLongCycles, isEmpty);
    });
  });

  group('status', () {
    RangeStatus on(Day today) => range(_example, today: today).status;

    test('before the range', () {
      expect((on(last) as RangeAhead).daysUntilStart, 34);
      expect((on(last) as RangeAhead).daysUntilEnd, 41);
      expect((on(Day(2026, 12, 27)) as RangeAhead).daysUntilStart, 1);
      expect((on(Day(2026, 12, 27)) as RangeAhead).daysUntilEnd, 8);
    });

    test('first and last day are inside', () {
      expect(on(Day(2026, 12, 28)), isA<RangeOpen>());
      expect(on(Day(2027, 1, 4)), isA<RangeOpen>());
    });

    test('after the range', () {
      expect((on(Day(2027, 1, 5)) as RangeEnded).daysSinceEnd, 1);
      expect((on(Day(2027, 1, 7)) as RangeEnded).daysSinceEnd, 3);
    });
  });

  group('calendar', () {
    test('clock changes in spring and autumn', () {
      expectDays(
        range([30, 30, 30], start: Day(2026, 3, 15)),
        Day(2026, 4, 13),
        Day(2026, 4, 15),
      );
      expectDays(
        range([30, 30, 30], start: Day(2026, 10, 10)),
        Day(2026, 11, 8),
        Day(2026, 11, 10),
      );
      final spring = range(
        [30, 30, 30],
        start: Day(2026, 3, 1),
        today: Day(2026, 3, 29),
      );
      expect((spring.status as RangeAhead).daysUntilStart, 1);
    });

    test('leap years', () {
      expectDays(
        range([30, 31, 32], start: Day(2028, 1, 30)),
        Day(2028, 2, 29),
        Day(2028, 3, 2),
      );
      expectDays(
        range([30, 31, 32], start: Day(2027, 1, 30)),
        Day(2027, 3, 1),
        Day(2027, 3, 3),
      );
    });

    test('year change', () {
      expectDays(
        range([30, 31, 32], start: Day(2026, 12, 1)),
        Day(2026, 12, 31),
        Day(2027, 1, 2),
      );
    });
  });

  test('the order of the input does not matter', () {
    final periods = periodsFrom(startsBefore(last, _example));
    final result = predict(periods: periods.reversed.toList(), today: last);
    expectDays(result as ExpectedRange, Day(2026, 12, 28), Day(2027, 1, 4));
  });

  test('periods that start after today are ignored', () {
    final periods = periodsFrom([
      ...startsBefore(last, _example),
      Day(2027, 2, 1),
    ]);
    final result =
        predict(periods: periods, today: Day(2026, 12, 22)) as ExpectedRange;
    expect(result.lastStart, last);
    expect(result.usedCycles, hasLength(6));
  });

  group('the setting', () {
    final periods = periodsFrom(startsBefore(last, _example));
    var calls = 0;
    Prediction counting({
      required List<Period> periods,
      required Day today,
      Map<Cycle, LongCycleAnswer> longCycleAnswers = const {},
    }) {
      calls++;
      return predict(
        periods: periods,
        today: today,
        longCycleAnswers: longCycleAnswers,
      );
    }

    setUp(() => calls = 0);

    test('off: the engine is not called and there is nothing to show', () {
      final result = predictIfEnabled(
        enabled: false,
        periods: periods,
        today: last,
        engine: counting,
      );
      expect(result, isNull);
      expect(calls, 0);
    });

    test('on: the engine is called once with everything', () {
      final long = periodsFrom(startsBefore(last, [30, 91, 31, 32]));
      final result = predictIfEnabled(
        enabled: true,
        periods: long,
        today: last,
        longCycleAnswers: {completedCycles(long)[1]: LongCycleAnswer.include},
        engine: counting,
      );
      expect((result! as ExpectedRange).usedCycles, hasLength(4));
      expect(calls, 1);
    });
  });
}
