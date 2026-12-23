import 'package:flutter_test/flutter_test.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/period_rules.dart';
import 'package:regula/domain/records.dart';

/// Applies bleeding entries one by one, the way the store does.
class _Diary {
  _Diary(this.origin);

  /// Day number 1 of the test.
  final Day origin;
  final Map<Day, Bleeding> bleeding = {};
  List<Period> periods = [];
  int _nextId = 1;

  Day day(int number) => origin.addDays(number - 1);

  void addPeriod(int start, int? end, {bool excluded = false, String? note}) {
    periods.add(
      Period(
        id: _nextId++,
        start: day(start),
        end: end == null ? null : day(end),
        excludedFromPrediction: excluded,
        note: note,
      ),
    );
  }

  PeriodChanges set(int number, Bleeding? level) {
    final changes = updatePeriods(
      periods: periods,
      bleeding: bleeding,
      day: day(number),
      level: level,
    );
    if (level == null) {
      bleeding.remove(day(number));
    } else {
      bleeding[day(number)] = level;
    }
    final updated = {for (final p in changes.updated) p.id: p};
    periods = [
      for (final p in periods)
        if (!changes.deletedIds.contains(p.id)) updated[p.id] ?? p,
      for (final n in changes.inserted)
        Period(
          id: _nextId++,
          start: n.start,
          end: n.end,
          excludedFromPrediction: n.excludedFromPrediction,
          note: n.note,
        ),
    ]..sort((a, b) => a.start.compareTo(b.start));
    return changes;
  }

  void setAll(Map<int, Bleeding?> levels) => levels.forEach(set);

  /// Periods as day numbers.
  List<(int, int?)> get spans => [
    for (final p in periods)
      (
        p.start.difference(origin) + 1,
        p.end == null ? null : p.end!.difference(origin) + 1,
      ),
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
        ..addPeriod(1, 2, excluded: true, note: 'n')
        ..setAll({3: medium, 1: none});
      expect(diary.spans, [(2, 3)]);
      expect(diary.periods.single.id, 1);
      expect(diary.periods.single.excludedFromPrediction, isTrue);
      expect(diary.periods.single.note, 'n');
    });

    test('are combined when two periods join', () {
      diary
        ..addPeriod(1, 2, note: 'a')
        ..addPeriod(6, 7, excluded: true, note: 'b')
        ..set(4, medium);
      expect(diary.spans, [(1, 7)]);
      expect(diary.periods.single.id, 1);
      expect(diary.periods.single.excludedFromPrediction, isTrue);
      expect(diary.periods.single.note, 'a\nb');
    });

    test('on a split the note stays with the first, exclusion with both', () {
      diary
        ..addPeriod(1, 6, excluded: true, note: 'n')
        ..setAll({3: none, 4: none});
      expect(diary.spans, [(1, 2), (5, 6)]);
      expect(diary.periods.map((p) => p.note), ['n', null]);
      expect(diary.periods.map((p) => p.excludedFromPrediction), [true, true]);
      expect(diary.periods.first.id, 1);
    });
  });

  group('periods entered by hand, without day records', () {
    test('are not touched by bleeding far away', () {
      diary.addPeriod(1, 5);
      final changes = diary.set(40, medium);
      expect(diary.spans, [(1, 5), (40, 40)]);
      expect(changes.updated, isEmpty);
      expect(changes.deletedIds, isEmpty);
    });

    test('do not change when a day inside is recorded', () {
      diary.addPeriod(1, 5);
      expect(diary.set(3, heavy).isEmpty, isTrue);
      expect(diary.set(1, spotting).isEmpty, isTrue);
      expect(diary.set(5, spotting).isEmpty, isTrue);
      expect(diary.spans, [(1, 5)]);
    });

    test('recording none on separate inner days does not split them', () {
      diary
        ..addPeriod(1, 5)
        ..setAll({2: none, 4: none});
      expect(diary.spans, [(1, 5)]);
    });

    test('recording none on the last day shortens them', () {
      diary
        ..addPeriod(1, 5)
        ..set(5, none);
      expect(diary.spans, [(1, 4)]);
    });

    test('without an end, bleeding next to the start sets the end', () {
      diary
        ..addPeriod(1, null)
        ..set(2, medium);
      expect(diary.spans, [(1, 2)]);
    });

    test('without an end, recording the start day leaves the end empty', () {
      diary.addPeriod(1, null);
      expect(diary.set(1, medium).isEmpty, isTrue);
      expect(diary.spans, [(1, null)]);
    });
  });

  test('saving the same level again changes nothing', () {
    diary.setAll({1: medium, 2: medium});
    expect(diary.set(2, medium).isEmpty, isTrue);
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
