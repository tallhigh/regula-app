import 'package:flutter_test/flutter_test.dart';
import 'package:regula/domain/cycle.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/period_rules.dart';
import 'package:regula/domain/records.dart';

/// Day records of a small diary, by day number. Every change goes through the
/// whole rule set, the way the store does it for a part of the diary.
class _Diary {
  _Diary(this.origin);

  /// Day number 1 of the test.
  final Day origin;
  final Map<Day, Bleeding> bleeding = {};
  final Set<Day> marked = {};
  List<Period> periods = [];
  int _nextId = 1;

  Day day(int number) => origin.addDays(number - 1);

  void mark(int start, int end) {
    marked.addAll(DayRange(day(start), day(end)).days);
    _update();
  }

  void details(int start, {String? note, bool excluded = false}) {
    periods = [
      for (final p in periods)
        p.start == day(start)
            ? Period(
                id: p.id,
                start: p.start,
                end: p.end,
                excludedFromPrediction: excluded,
                note: note,
              )
            : p,
    ];
  }

  PeriodPlan set(int number, Bleeding? level) {
    level == null
        ? bleeding.remove(day(number))
        : bleeding[day(number)] = level;
    return _update();
  }

  PeriodPlan _update() {
    final plan = planPeriods(
      periods,
      periodRanges(bleeding: bleeding, marked: marked),
    );
    final updated = {for (final p in plan.updated) p.id: p};
    periods = [
      for (final p in periods)
        if (!plan.deletedIds.contains(p.id)) updated[p.id] ?? p,
      for (final n in plan.inserted)
        Period(
          id: _nextId++,
          start: n.range.start,
          end: n.range.end,
          excludedFromPrediction: n.excludedFromPrediction,
          note: null,
        ),
    ]..sort((a, b) => a.start.compareTo(b.start));
    return plan;
  }

  void setAll(Map<int, Bleeding?> levels) => levels.forEach(set);

  /// Periods as day numbers.
  List<(int, int)> get spans => [
    for (final p in periods)
      (p.start.difference(origin) + 1, p.end.difference(origin) + 1),
  ];
}

const none = Bleeding.none;
const spotting = Bleeding.spotting;
const light = Bleeding.light;
const medium = Bleeding.medium;
const heavy = Bleeding.heavy;

void main() {
  late _Diary diary;
  setUp(() => diary = _Diary(Day(2026, 11, 24)));

  test('stored levels are 0 none, 1 spotting, 2 light, 3 medium, 4 heavy', () {
    expect([none, spotting, light, medium, heavy].map((l) => l.index), [
      0,
      1,
      2,
      3,
      4,
    ]);
  });

  group('same period', () {
    test('the period in the design: 24-28 November', () {
      diary.setAll({1: light, 2: heavy, 3: medium, 4: light, 5: spotting});
      expect(diary.spans, [(1, 5)]);
      expect(diary.periods.single.end, Day(2026, 11, 28));
    });

    test('one empty day between bleeding days keeps one period', () {
      diary.setAll({1: medium, 3: medium});
      expect(diary.spans, [(1, 3)]);
    });

    test('one day recorded as none keeps one period', () {
      diary.setAll({1: medium, 2: none, 3: medium});
      expect(diary.spans, [(1, 3)]);
    });

    test('two days without bleeding make two periods', () {
      diary.setAll({1: medium, 4: medium});
      expect(diary.spans, [(1, 1), (4, 4)]);
    });

    test('filling the gap later joins the two periods', () {
      diary.setAll({1: medium, 5: medium, 3: light});
      expect(diary.spans, [(1, 5)]);
    });
  });

  group('spotting', () {
    test('alone does not start a period', () {
      diary.setAll({1: spotting, 2: spotting, 3: spotting});
      expect(diary.periods, isEmpty);
    });

    test('after a period makes it longer, with at most one empty day', () {
      diary.setAll({1: medium, 3: spotting, 6: spotting});
      expect(diary.spans, [(1, 3)]);
    });

    test('before the first flow day does not move the start', () {
      diary.setAll({1: spotting, 2: spotting, 3: medium});
      expect(diary.spans, [(3, 3)]);
    });

    test('recorded before the flow day still counts as the end', () {
      diary.setAll({2: spotting, 3: spotting, 1: medium});
      expect(diary.spans, [(1, 3)]);
    });

    test('joins two flow days', () {
      diary.setAll({1: medium, 5: medium, 3: spotting});
      expect(diary.spans, [(1, 5)]);
    });
  });

  group('removing bleeding', () {
    test('at the end shortens the period', () {
      diary
        ..setAll({1: medium, 2: medium, 3: medium})
        ..set(3, null);
      expect(diary.spans, [(1, 2)]);
    });

    test('at the end also drops the empty day before it', () {
      diary
        ..setAll({1: medium, 3: medium})
        ..set(3, none);
      expect(diary.spans, [(1, 1)]);
    });

    test('at the start moves the start', () {
      diary
        ..setAll({1: medium, 2: medium})
        ..set(1, null);
      expect(diary.spans, [(2, 2)]);
    });

    test('in the middle keeps one period while the gap is one day', () {
      diary
        ..setAll({1: medium, 2: medium, 3: medium})
        ..set(2, none);
      expect(diary.spans, [(1, 3)]);
    });

    test('of two middle days splits the period', () {
      diary
        ..setAll({1: medium, 2: medium, 3: medium, 4: medium})
        ..setAll({2: null, 3: none});
      expect(diary.spans, [(1, 1), (4, 4)]);
    });

    test('of the only day deletes the period', () {
      diary.set(1, medium);
      final changes = diary.set(1, null);
      expect(changes.deletedIds, [1]);
      expect(diary.periods, isEmpty);
    });

    test('of the only flow day leaves no period made of spotting', () {
      diary
        ..setAll({1: medium, 2: spotting, 3: spotting})
        ..set(1, null);
      expect(diary.periods, isEmpty);
    });

    test('lowering the first day to spotting moves the start', () {
      diary
        ..setAll({1: medium, 2: medium})
        ..set(1, spotting);
      expect(diary.spans, [(2, 2)]);
    });
  });

  group('exclusion and note', () {
    test('stay when the period grows or shrinks', () {
      diary
        ..mark(1, 2)
        ..details(1, note: 'n', excluded: true);
      expect(diary.set(3, medium).mustAsk, isFalse);
      expect(diary.set(1, none).mustAsk, isFalse);
      expect(diary.spans, [(2, 3)]);
      expect(diary.periods.single.id, 1);
      expect(diary.periods.single.excludedFromPrediction, isTrue);
      expect(diary.periods.single.note, 'n');
    });

    test('are combined when two periods join, and the join is reported', () {
      diary
        ..mark(1, 2)
        ..mark(6, 7)
        ..details(1, note: 'a')
        ..details(6, note: 'b', excluded: true);
      final plan = diary.set(4, medium);
      expect(plan.merged.single.map((p) => p.note), ['a', 'b']);
      expect(diary.spans, [(1, 7)]);
      expect(diary.periods.single.id, 1);
      expect(diary.periods.single.excludedFromPrediction, isTrue);
      expect(diary.periods.single.note, 'a\nb');
    });

    test('are reported when the period disappears', () {
      diary
        ..set(1, medium)
        ..details(1, note: 'n');
      expect(diary.set(1, none).removed.single.note, 'n');
    });

    test('without them only a join is reported', () {
      diary.setAll({1: medium, 5: medium});
      expect(diary.set(3, medium).merged.single, hasLength(2));
      diary.setAll({1: null, 3: null});
      expect(diary.set(5, null).mustAsk, isFalse);
      expect(diary.periods, isEmpty);
    });

    test('on a split the note stays with the first, exclusion with both', () {
      diary
        ..mark(1, 6)
        ..details(1, note: 'n', excluded: true);
      expect(diary.set(3, none).mustAsk, isFalse);
      expect(diary.set(4, none).mustAsk, isFalse);
      expect(diary.spans, [(1, 2), (5, 6)]);
      expect(diary.periods.map((p) => p.note), ['n', null]);
      expect(diary.periods.map((p) => p.excludedFromPrediction), [true, true]);
      expect(diary.periods.first.id, 1);
    });
  });

  group('periods that become one', () {
    DayRange range(int start, int end) =>
        DayRange(Day(2026, 12, start), Day(2026, 12, end));
    Period period(int id, int start, int end) => Period(
      id: id,
      start: Day(2026, 12, start),
      end: Day(2026, 12, end),
      excludedFromPrediction: false,
      note: null,
    );
    List<List<int>> ids(List<List<Period>> groups) => [
      for (final group in groups) [for (final p in group) p.id],
    ];
    final before = [period(1, 5, 7), period(2, 15, 17)];

    test('two of the diary', () {
      expect(ids(joinedPeriods(before, [range(5, 17)])), [
        [1, 2],
      ]);
      expect(joinedPeriods(before, [range(5, 9), range(14, 17)]), isEmpty);
    });

    test('one of the diary and the entered one', () {
      final after = [range(1, 7), range(15, 17)];
      expect(ids(joinedPeriods(before, after, entered: range(1, 1))), [
        [1],
      ]);
      // It lies inside the period, or stays apart.
      expect(joinedPeriods(before, after, entered: range(4, 6)), isEmpty);
      expect(
        joinedPeriods(before, [
          range(5, 7),
          range(10, 10),
          range(15, 17),
        ], entered: range(10, 10)),
        isEmpty,
      );
    });
  });

  group('answered cycles that end', () {
    Period period(int id, Day start) => Period(
      id: id,
      start: start,
      end: start,
      excludedFromPrediction: false,
      note: null,
    );
    // Over the new year, a leap day and both clock changes.
    final starts = [Day(2027, 11, 30), Day(2028, 2, 29), Day(2028, 11, 1)];
    final before = [for (final (i, day) in starts.indexed) period(i + 1, day)];
    final cycles = completedCycles(before);

    List<Cycle> ended({
      List<NewPeriod> inserted = const [],
      List<Period> updated = const [],
      List<int> deletedIds = const [],
    }) => cyclesEndedBy(
      PeriodPlan(
        inserted: inserted,
        updated: updated,
        deletedIds: deletedIds,
        removed: const [],
        merged: const [],
      ),
      answered: cycles,
      before: before,
    );

    test('none without a change of a first day', () {
      expect(ended(), isEmpty);
      expect(
        ended(
          updated: [
            Period(
              id: 2,
              start: starts[1],
              end: starts[1].addDays(3),
              excludedFromPrediction: true,
              note: null,
            ),
          ],
        ),
        isEmpty,
      );
    });

    test('both beside a period that goes or moves', () {
      expect(ended(deletedIds: [2]), cycles);
      expect(ended(updated: [period(2, Day(2028, 3, 1))]), cycles);
    });

    test('the one that a new period cuts', () {
      expect(
        ended(
          inserted: [
            NewPeriod(
              range: DayRange(Day(2028, 1, 1), Day(2028, 1, 1)),
              excludedFromPrediction: false,
            ),
          ],
        ),
        [cycles.first],
      );
    });
  });

  group('days entered by hand', () {
    test('count until a level is recorded, spotting included', () {
      diary
        ..mark(1, 5)
        ..setAll({1: spotting, 3: heavy, 5: spotting});
      expect(diary.spans, [(1, 5)]);
    });

    test('recording none on separate inner days does not split them', () {
      diary
        ..mark(1, 5)
        ..setAll({2: none, 4: none});
      expect(diary.spans, [(1, 5)]);
    });

    test('none on the last day shortens, removing the record restores', () {
      diary
        ..mark(1, 5)
        ..set(5, none);
      expect(diary.spans, [(1, 4)]);
      diary.set(5, null);
      expect(diary.spans, [(1, 5)]);
    });
  });

  test('spotting every other day joins two periods', () {
    // Fixed as it is today. Whether the chain needs a limit is still open.
    diary.set(1, medium);
    for (var day = 3; day <= 13; day += 2) {
      diary.set(day, spotting);
    }
    diary.set(15, medium);
    expect(diary.spans, [(1, 15)]);
  });

  test('entry order does not change the result', () {
    final levels = {
      1: spotting,
      2: medium,
      4: light,
      5: spotting,
      7: spotting,
      10: heavy,
      11: none,
      12: spotting,
    };
    final days = levels.keys.toList();
    for (var shift = 0; shift < days.length; shift++) {
      for (final order in [days, days.reversed.toList()]) {
        final other = _Diary(Day(2026, 11, 24));
        for (var i = 0; i < order.length; i++) {
          final number = order[(i + shift) % order.length];
          other.set(number, levels[number]);
        }
        expect(other.spans, [(2, 7), (10, 12)]);
      }
    }
  });

  group('calendar edges', () {
    final cases = {
      'year change': (Day(2026, 12, 30), Day(2027, 1, 2)),
      'leap day': (Day(2028, 2, 27), Day(2028, 3, 1)),
      'February without a leap day': (Day(2026, 2, 26), Day(2026, 3, 1)),
      'clocks go forward': (Day(2026, 3, 27), Day(2026, 3, 30)),
      'clocks go back': (Day(2026, 10, 23), Day(2026, 10, 26)),
    };
    cases.forEach((name, edge) {
      test(name, () {
        final edgeDiary = _Diary(edge.$1)..setAll({1: medium, 2: medium});
        // Day 3 is empty, day 4 is still the same period.
        edgeDiary.set(4, medium);
        expect(edgeDiary.periods.single.end, edge.$2);
        // Two empty days end it.
        edgeDiary.set(7, medium);
        expect(edgeDiary.spans, [(1, 4), (7, 7)]);
      });
    });
  });
}
