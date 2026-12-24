import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:regula/domain/custom_labels.dart';
import 'package:regula/domain/cycle.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/diary_content.dart';
import 'package:regula/domain/diary_merge.dart';
import 'package:regula/domain/label_catalog.dart';
import 'package:regula/domain/period_rules.dart';
import 'package:regula/domain/prediction.dart';
import 'package:regula/domain/records.dart';

final _day = Day(2026, 3, 1);

Label _label(
  int id,
  String name, {
  LabelKind kind = LabelKind.presence,
  bool enabled = true,
  int position = 0,
}) => Label(
  id: id,
  key: null,
  customName: name,
  group: LabelGroup.custom.name,
  kind: kind,
  enabled: enabled,
  position: position,
);

Label _builtIn(int id, BuiltInLabel label, {String? group}) => Label(
  id: id,
  key: label.name,
  customName: null,
  group: group ?? label.group.name,
  kind: label.kind,
  enabled: true,
  position: label.index,
);

/// A diary that keeps the rules of the database.
///
/// [levels] and [byHand] count days from [_day]. Every day was changed at
/// [time], unless [times] says something else.
DiaryContent _diary({
  Map<int, Bleeding> levels = const {},
  List<(int, int)> byHand = const [],
  Map<int, String> notes = const {},
  Set<int> excluded = const {},
  int time = 100,
  Map<int, int> times = const {},
}) {
  Day at(int offset) => _day.addDays(offset);
  final entries = [
    for (final (i, (start, end)) in byHand.indexed)
      PeriodEntry(id: i + 1, start: at(start), end: at(end)),
  ];
  final bleeding = {
    for (final MapEntry(:key, :value) in levels.entries) at(key): value,
  };
  final marks = [
    for (final entry in entries)
      for (final day in entry.range.days)
        if (bleeding[day] == null) PeriodDay(day: day, entry: entry.id),
  ];
  final ranges = periodRanges(
    bleeding: bleeding,
    marked: {for (final mark in marks) mark.day},
  );
  return DiaryContent(
    dayLogs: [
      for (final MapEntry(:key, :value) in bleeding.entries)
        DayLog(day: key, bleeding: value),
    ],
    periodEntries: entries,
    periodDays: marks,
    periods: [
      for (final (i, range) in ranges.indexed)
        Period(
          id: i + 1,
          start: range.start,
          end: range.end,
          excludedFromPrediction: excluded.contains(i),
          note: notes[i],
        ),
    ],
    editedAt: {
      for (final day in {...bleeding.keys, for (final m in marks) m.day})
        day: times[day.difference(_day)] ?? time,
    },
  );
}

/// Everything that a merge must give in both directions.
List<Object?> _shape(DiaryContent diary) => [
  for (final log in diary.dayLogs)
    (
      log.day,
      log.bleeding,
      log.notPeriod,
      log.pain,
      log.mood,
      log.sleepMinutes,
      log.noSymptoms,
      log.note,
    ),
  for (final p in diary.periods)
    (p.start, p.end, p.excludedFromPrediction, p.note),
  for (final e in diary.periodEntries) (e.start, e.end),
  ({for (final m in diary.periodDays) m.day}.toList()..sort()).join(','),
  for (final MapEntry(:key, :value) in diary.editedAt.entries) (key, value),
];

DiaryContent _merge(DiaryContent phone, DiaryContent file) =>
    mergeDiaries(phone: phone, file: file);

void main() {
  const heavy = Bleeding.heavy;
  const none = Bleeding.none;

  group('days', () {
    DiaryContent day(int pain, int time) => DiaryContent(
      dayLogs: [DayLog(day: _day, pain: pain)],
      editedAt: {_day: time},
    );

    test('the record that was changed last stays', () {
      for (final (phone, file, pain) in [
        (day(1, 10), day(2, 20), 2),
        (day(1, 20), day(2, 10), 1),
      ]) {
        expect(_merge(phone, file).dayLogs.single.pain, pain);
        expect(_merge(phone, file).editedAt, {_day: 20});
      }
    });

    test('at the same time both directions give the same', () {
      expect(
        _shape(_merge(day(1, 5), day(2, 5))),
        _shape(_merge(day(2, 5), day(1, 5))),
      );
    });

    test('a part that only one side has stays', () {
      final full = DiaryContent(
        labels: [_label(1, 'a')],
        medications: const [
          Medication(
            id: 1,
            name: 'm',
            dose: null,
            kind: MedicationKind.medication,
            enabled: true,
          ),
        ],
        dayLogs: [DayLog(day: _day, pain: 1, note: 'eski')],
        dayLabels: [DayLabel(day: _day, labelId: 1)],
        medicationLogs: [
          MedicationLog(id: 1, day: _day, medicationId: 1, minuteOfDay: 0),
        ],
        editedAt: {_day: 1},
      );
      // The newer value takes the place of the older one, zero too. What only
      // the older log has stays.
      for (final merged in [_merge(full, day(0, 2)), _merge(day(0, 2), full)]) {
        expect(merged.dayLogs.single.pain, 0);
        expect(merged.dayLogs.single.note, 'eski');
        expect(merged.dayLabels, hasLength(1));
        expect(merged.medicationLogs, hasLength(1));
        expect(merged.editedAt, {_day: 2});
      }
      // A newer mark leaves the older log.
      final marked = _diary(byHand: [(0, 0)], time: 2);
      for (final merged in [_merge(full, marked), _merge(marked, full)]) {
        expect(merged.dayLogs.single.note, 'eski');
        expect(merged.periodDays, hasLength(1));
        expect(merged.periods, hasLength(1));
      }
    });

    test('each value of the log is merged by itself', () {
      final older = DiaryContent(
        dayLogs: [
          DayLog(
            day: _day,
            bleeding: heavy,
            notPeriod: true,
            pain: 4,
            sleepMinutes: 0,
            noSymptoms: true,
            note: '',
          ),
        ],
        editedAt: {_day: 1},
      );
      DiaryContent newer(DayLog log) =>
          DiaryContent(dayLogs: [log], editedAt: {_day: 2});
      for (final (log, bleeding, pain, mood, note) in [
        // A new phone on which only the mood was entered.
        (DayLog(day: _day, mood: 2), (heavy, true), 4, 2, ''),
        (DayLog(day: _day, pain: 0, note: 'n'), (heavy, true), 0, null, 'n'),
        // The level and "not a period" are one value.
        (DayLog(day: _day, bleeding: heavy), (heavy, false), 4, null, ''),
        (DayLog(day: _day, bleeding: none), (none, false), 4, null, ''),
      ]) {
        for (final merged in [
          _merge(newer(log), older),
          _merge(older, newer(log)),
        ]) {
          final result = merged.dayLogs.single;
          expect((result.bleeding, result.notPeriod), bleeding);
          expect(result.pain, pain);
          expect(result.mood, mood);
          expect(result.note, note);
          expect(result.sleepMinutes, 0);
          expect(result.noSymptoms, isTrue);
          expect(merged.editedAt, {_day: 2});
        }
      }
    });

    test('a newer mark takes an older "none", also with other values', () {
      final marked = _diary(byHand: [(0, 0)], time: 2);
      final phone = DiaryContent(
        dayLogs: [DayLog(day: _day, mood: 3)],
        periodEntries: marked.periodEntries,
        periodDays: marked.periodDays,
        periods: marked.periods,
        editedAt: marked.editedAt,
      );
      final file = DiaryContent(
        dayLogs: [DayLog(day: _day, bleeding: none, pain: 1)],
        editedAt: {_day: 1},
      );
      for (final merged in [_merge(phone, file), _merge(file, phone)]) {
        final log = merged.dayLogs.single;
        expect((log.bleeding, log.pain, log.mood), (null, 1, 3));
        expect(merged.periods, hasLength(1));
      }
    });

    test('the newer side decides between "no symptoms" and a symptom', () {
      final labels = [
        _builtIn(1, BuiltInLabel.cramps),
        _builtIn(2, BuiltInLabel.stress),
      ];
      DiaryContent without(int time) => DiaryContent(
        labels: labels,
        dayLogs: [DayLog(day: _day, noSymptoms: true, mood: 3)],
        editedAt: {_day: time},
      );
      final symptom = DiaryContent(
        labels: labels,
        dayLabels: [
          DayLabel(day: _day, labelId: 1, severity: 2),
          DayLabel(day: _day, labelId: 2),
        ],
        editedAt: {_day: 5},
      );
      for (final (time, noSymptoms, kept) in [
        (9, true, [2]),
        (1, null, [1, 2]),
        // At the same time the label stays, as in the database.
        (5, null, [1, 2]),
      ]) {
        for (final merged in [
          _merge(without(time), symptom),
          _merge(symptom, without(time)),
        ]) {
          expect(merged.dayLogs.single.mood, 3);
          expect(merged.dayLogs.single.noSymptoms, noSymptoms);
          expect([for (final r in merged.dayLabels) r.labelId], kept);
        }
      }
    });

    test('a trigger that is a symptom now takes "no symptoms" away', () {
      final file = DiaryContent(
        labels: [
          _builtIn(1, BuiltInLabel.cramps, group: LabelGroup.trigger.name),
        ],
        dayLogs: [DayLog(day: _day, noSymptoms: true)],
        dayLabels: [DayLabel(day: _day, labelId: 1, severity: 1)],
        editedAt: {_day: 1},
      );
      final phone = DiaryContent(labels: [_builtIn(7, BuiltInLabel.cramps)]);
      expect(_merge(const DiaryContent(), file).dayLogs, hasLength(1));
      final merged = _merge(phone, file);
      expect(merged.dayLogs, isEmpty);
      expect(merged.dayLabels.single.labelId, merged.labels.single.id);
      expect(merged.editedAt.keys, [_day]);
    });
  });

  group('periods', () {
    test('overlapping periods become one and keep both notes', () {
      final phone = _diary(byHand: [(0, 4)], notes: {0: 'b'});
      final file = _diary(byHand: [(3, 7)], notes: {0: 'a'}, excluded: {0});
      for (final merged in [_merge(phone, file), _merge(file, phone)]) {
        final period = merged.periods.single;
        expect((period.start, period.end), (_day, _day.addDays(7)));
        // The earlier period first, not the alphabet.
        expect(period.note, 'b\na');
        expect(period.excludedFromPrediction, isTrue);
        expect(merged.periodEntries.single.range.days, hasLength(8));
        expect(merged.periodDays, hasLength(8));
      }
    });

    test('a period of the file can join two on the phone', () {
      final phone = _diary(byHand: [(0, 2), (8, 10)], notes: {0: 'x', 1: 'y'});
      final file = _diary(levels: {4: heavy, 6: heavy});
      final merged = _merge(phone, file);
      expect(merged.periods.single.range.days, hasLength(11));
      expect(merged.periods.single.note, 'x\ny');
      // Entries that do not overlap stay two.
      expect(merged.periodEntries, hasLength(2));
    });

    test('a newer "none" splits a period', () {
      final phone = _diary(byHand: [(0, 6)], notes: {0: 'n'}, excluded: {0});
      final file = _diary(levels: {3: none, 4: none}, time: 200);
      final merged = _merge(phone, file);
      expect([for (final p in merged.periods) p.note], ['n', null]);
      expect(merged.periods.every((p) => p.excludedFromPrediction), isTrue);
      expect(merged.periodEntries, hasLength(1));
      // The two marks below "none" stay hidden, as in the diary.
      expect(merged.periodDays, hasLength(7));
      // An older one does not.
      expect(
        _merge(phone, _diary(levels: {3: none, 4: none}, time: 50)).periods,
        hasLength(1),
      );
    });

    test('a newer mark is not hidden by an older "none"', () {
      final phone = _diary(byHand: [(0, 1)], time: 200);
      final file = DiaryContent(
        dayLogs: [
          DayLog(day: _day, bleeding: none, pain: 2),
          DayLog(day: _day.addDays(1), bleeding: heavy, notPeriod: true),
          DayLog(day: _day.addDays(2), bleeding: none),
        ],
        editedAt: {for (var i = 0; i < 3; i++) _day.addDays(i): 100},
      );
      for (final merged in [_merge(phone, file), _merge(file, phone)]) {
        expect(merged.periods.single.range.days, hasLength(2));
        final [first, second, third] = merged.dayLogs;
        expect((first.bleeding, first.pain), (null, 2));
        expect((second.bleeding, second.notPeriod), (heavy, false));
        expect(third.bleeding, none);
      }
    });

    test('an entry without a mark and a period goes away', () {
      final phone = _diary(
        levels: {0: heavy, 1: heavy},
        byHand: [(0, 1)],
        notes: {0: 'n'},
      );
      final file = _diary(levels: {0: none, 1: none}, time: 200);
      final merged = _merge(phone, file);
      expect(merged.periods, isEmpty);
      expect(merged.periodEntries, isEmpty);
      expect(merged.periodDays, isEmpty);
    });

    test('an answer stays only while its cycle does', () {
      final diary = _diary(byHand: [(0, 2), (120, 122)]);
      final cycle = completedCycles(diary.periods).single;
      DiaryContent answered(LongCycleAnswer answer) => DiaryContent(
        periodEntries: diary.periodEntries,
        periodDays: diary.periodDays,
        periods: diary.periods,
        editedAt: diary.editedAt,
        longCycleAnswers: {cycle: answer},
      );
      final phone = answered(LongCycleAnswer.include);
      final file = answered(LongCycleAnswer.exclude);
      expect(_merge(diary, file).longCycleAnswers.values, [
        LongCycleAnswer.exclude,
      ]);
      expect(_merge(phone, file).longCycleAnswers.values, [
        LongCycleAnswer.include,
      ]);
      expect(
        _merge(phone, _diary(byHand: [(60, 62)])).longCycleAnswers,
        isEmpty,
      );
    });

    test('random diaries: order, repetition and the rules', () {
      final random = Random(27);
      DiaryContent make() {
        final levels = {
          for (var i = 0; i < 40; i++)
            if (random.nextInt(3) == 0) i: Bleeding.values[random.nextInt(5)],
        };
        final byHand = <(int, int)>[];
        for (var at = random.nextInt(8); at < 38;) {
          final end = at + random.nextInt(4);
          byHand.add((at, end));
          at = end + 1 + random.nextInt(12);
        }
        return _diary(
          levels: levels,
          byHand: byHand,
          notes: {
            for (var i = 0; i < 12; i++)
              if (random.nextInt(3) == 0) i: 'n${random.nextInt(6)}',
          },
          excluded: {
            for (var i = 0; i < 12; i++)
              if (random.nextInt(6) == 0) i,
          },
          times: {for (var i = 0; i < 45; i++) i: random.nextInt(4)},
        );
      }

      for (var i = 0; i < 1000; i++) {
        final (a, b) = (make(), make());
        final once = _merge(a, b);
        expect(_shape(_merge(b, a)), _shape(once));
        expect(_shape(_merge(once, b)), _shape(once));
        expect(_shape(_merge(once, a)), _shape(once));
        expect(_shape(_merge(once, once)), _shape(once));

        final ranges = periodRanges(
          bleeding: {for (final log in once.dayLogs) log.day: ?log.periodLevel},
          marked: {for (final mark in once.periodDays) mark.day},
        );
        expect(
          [for (final p in once.periods) (p.start, p.end)],
          [for (final range in ranges) (range.start, range.end)],
        );
        final entries = {for (final e in once.periodEntries) e.id: e.range};
        for (final mark in once.periodDays) {
          expect(entries[mark.entry]!.contains(mark.day), isTrue);
        }
        expect(
          once.editedAt.length,
          {
            for (final log in once.dayLogs) log.day,
            for (final mark in once.periodDays) mark.day,
          }.length,
        );
      }
    });
  });

  test('random days: no value is lost, whichever side is on the phone', () {
    final random = Random(72);
    final labels = [
      _builtIn(1, BuiltInLabel.cramps),
      _builtIn(2, BuiltInLabel.stress),
      _label(3, 'a'),
    ];
    const medications = [
      Medication(
        id: 1,
        name: 'm',
        dose: null,
        kind: MedicationKind.medication,
        enabled: true,
      ),
    ];
    DiaryContent make() {
      final logs = <DayLog>[];
      final records = <DayLabel>[];
      final taken = <MedicationLog>[];
      final entries = <PeriodEntry>[];
      final marks = <PeriodDay>[];
      final editedAt = <Day, int>{};
      for (var i = 0; i < 12; i++) {
        final day = _day.addDays(i);
        final kinds = random.nextInt(16);
        final symptoms = random.nextBool();
        if (kinds & 1 != 0) {
          records.addAll([
            if (symptoms) DayLabel(day: day, labelId: 1, severity: 1),
            if (!symptoms || random.nextBool()) DayLabel(day: day, labelId: 2),
            if (symptoms && random.nextBool()) DayLabel(day: day, labelId: 3),
          ]);
        }
        if (kinds & 2 != 0) {
          final log = DayLog(
            day: day,
            bleeding: [null, ...Bleeding.values][random.nextInt(6)],
            notPeriod: random.nextInt(3) == 0,
            pain: random.nextBool() ? random.nextInt(3) : null,
            mood: random.nextInt(3) == 0 ? 1 + random.nextInt(2) : null,
            sleepMinutes: random.nextInt(3) == 0 ? random.nextInt(2) : null,
            note: random.nextInt(3) == 0
                ? ['', 'a', 'b'][random.nextInt(3)]
                : null,
            noSymptoms: kinds & 1 != 0 && symptoms ? null : random.nextBool(),
          );
          if (!log.isEmpty) logs.add(log);
        }
        if (kinds & 4 != 0) {
          taken.add(
            MedicationLog(
              id: taken.length + 1,
              day: day,
              medicationId: 1,
              minuteOfDay: random.nextInt(3),
            ),
          );
        }
        if (kinds & 8 != 0) {
          entries.add(PeriodEntry(id: i + 1, start: day, end: day));
          marks.add(PeriodDay(day: day, entry: i + 1));
        }
        if (kinds & ~2 != 0 || logs.lastOrNull?.day == day) {
          editedAt[day] = random.nextInt(4);
        }
      }
      final ranges = periodRanges(
        bleeding: {for (final log in logs) log.day: ?log.periodLevel},
        marked: {for (final mark in marks) mark.day},
      );
      return DiaryContent(
        labels: labels,
        medications: medications,
        dayLogs: logs,
        dayLabels: records,
        medicationLogs: taken,
        periodEntries: entries,
        periodDays: marks,
        periods: [
          for (final (i, range) in ranges.indexed)
            Period(
              id: i + 1,
              start: range.start,
              end: range.end,
              excludedFromPrediction: false,
              note: null,
            ),
        ],
        editedAt: editedAt,
      );
    }

    /// The values and parts of a day that hold something, as text.
    Map<String, String> parts(DiaryContent diary, Day day) {
      final log = diary.dayLogs.where((l) => l.day == day).firstOrNull;
      final records = [
        for (final r in diary.dayLabels)
          if (r.day == day) '${r.labelId} ${r.severity}',
      ]..sort();
      final taken = [
        for (final l in diary.medicationLogs)
          if (l.day == day) '${l.minuteOfDay}',
      ];
      return {
        if (log?.bleeding != null)
          'bleeding': '${log!.bleeding} ${log.notPeriod}',
        if (log?.pain case final pain?) 'pain': '$pain',
        if (log?.mood case final mood?) 'mood': '$mood',
        if (log?.sleepMinutes case final minutes?) 'sleep': '$minutes',
        'note': ?log?.note,
        if (log?.noSymptoms ?? false) 'none': 'true',
        if (records.isNotEmpty) 'labels': '$records',
        if (taken.isNotEmpty) 'medications': '$taken',
        if (diary.periodDays.any((m) => m.day == day)) 'mark': 'true',
      };
    }

    bool symptomatic(DiaryContent diary, Day day) =>
        diary.dayLabels.any((r) => r.day == day && r.labelId != 2);

    for (var n = 0; n < 1000; n++) {
      final (a, b) = (make(), make());
      final once = _merge(a, b);
      bool periodDay(Day day) =>
          once.periods.any((period) => period.range.contains(day));
      List<Object?> shape(DiaryContent diary) => [
        ..._shape(diary),
        for (var i = 0; i < 12; i++) '${parts(diary, _day.addDays(i))}',
      ];
      expect(shape(_merge(b, a)), shape(once));
      for (final again in [a, b, once]) {
        expect(shape(_merge(once, again)), shape(once));
        expect(shape(_merge(again, once)), shape(once));
      }
      expect(shape(_merge(a, a)), shape(a));

      for (var i = 0; i < 12; i++) {
        final day = _day.addDays(i);
        final result = parts(once, day);
        final hasNone = result.remove('none') != null;
        expect(hasNone && symptomatic(once, day), isFalse);
        for (final (own, other) in [(a, b), (b, a)]) {
          final (mine, theirs) = (parts(own, day), parts(other, day));
          final (time, otherTime) = (own.editedAt[day], other.editedAt[day]);
          final otherIsNewer = (otherTime ?? -1) >= (time ?? -1);
          for (final MapEntry(key: part, :value) in mine.entries) {
            final kept = switch (part) {
              // The two rules that take something away, both for the newer side.
              'none' => hasNone || symptomatic(once, day),
              'labels' when otherIsNewer && theirs['none'] != null =>
                hasNone || result['labels'] != null,
              // A newer mark of the other side stands for the bleeding.
              'bleeding'
                  when otherIsNewer &&
                      theirs['mark'] != null &&
                      theirs['bleeding'] == null =>
                result[part] == value || periodDay(day),
              _ =>
                result[part] == value ||
                    otherIsNewer && result[part] == theirs[part],
            };
            expect(kept, isTrue, reason: '$n $part');
          }
        }
      }
    }
  });

  group('labels', () {
    List<(String?, LabelKind, bool, int)> custom(DiaryContent diary) => [
      for (final l in diary.labels)
        (l.customName, l.kind, l.enabled, l.position),
    ];

    test('the same name is one label, the phone decides how it looks', () {
      final phone = DiaryContent(
        labels: [_label(4, 'IŞIK', enabled: false, position: 3)],
      );
      final file = DiaryContent(
        labels: [_label(1, 'ışık', position: 9)],
        dayLabels: [DayLabel(day: _day, labelId: 1)],
        editedAt: {_day: 1},
      );
      final merged = _merge(phone, file);
      expect(custom(merged), [('IŞIK', LabelKind.presence, false, 3)]);
      expect(merged.dayLabels.single.labelId, merged.labels.single.id);
    });

    test('new labels go to the end, however many there are', () {
      final phone = DiaryContent(labels: [_label(1, 'a', position: 5)]);
      final file = DiaryContent(
        labels: [
          for (final (i, name) in ['b', 'c', 'd', 'e'].indexed)
            _label(i + 1, name, position: 10 - i),
        ],
      );
      final merged = _merge(phone, file);
      expect(
        {for (final l in merged.labels) l.customName: l.position},
        {'a': 5, 'e': 6, 'd': 7, 'c': 8, 'b': 9},
      );
    });

    test('a name of another kind gets a number, once', () {
      final long = 'x' * maxLabelNameLength;
      for (final name in ['a', long]) {
        final phone = DiaryContent(labels: [_label(1, name)]);
        final file = DiaryContent(
          labels: [_label(1, name, kind: LabelKind.severity)],
          dayLabels: [DayLabel(day: _day, labelId: 1, severity: 2)],
          editedAt: {_day: 1},
        );
        final once = _merge(phone, file);
        final added = once.labels.last;
        expect(added.customName, endsWith(' 2'));
        expect(labelNameProblem(added.customName!), isNull);
        expect(once.dayLabels.single.labelId, added.id);
        expect(custom(_merge(once, file)), custom(once));
      }
    });

    test('names that the letter I makes alike never share a label', () {
      // `I` is the same as `ı` and as `i`, but these two differ.
      final phone = DiaryContent(labels: [_label(1, 'I')]);
      final file = DiaryContent(labels: [_label(1, 'ı'), _label(2, 'i')]);
      final merged = _merge(phone, file);
      expect(merged.labels, hasLength(2));
      expect(custom(_merge(merged, file)), custom(merged));
    });

    test('thousands of labels and medications take no time', () {
      DiaryContent many(LabelKind kind) => DiaryContent(
        labels: [
          for (var i = 0; i < 8000; i++)
            _label(i + 1, 'ad$i', kind: kind, position: i),
        ],
        medications: [
          for (var i = 0; i < 8000; i++)
            Medication(
              id: i + 1,
              name: 'm$i',
              dose: null,
              kind: MedicationKind.medication,
              enabled: true,
            ),
        ],
      );
      final watch = Stopwatch()..start();
      final merged = _merge(many(LabelKind.presence), many(LabelKind.severity));
      expect(merged.labels, hasLength(16000));
      expect(merged.medications, hasLength(8000));
      expect(watch.elapsed, lessThan(const Duration(seconds: 3)));
    });

    test('a built-in label is found by its key, an unknown one stays', () {
      const unknown = Label(
        id: 1,
        key: 'fromLater',
        customName: null,
        group: 'later',
        kind: LabelKind.presence,
        enabled: true,
        position: 99,
      );
      final phone = DiaryContent(labels: [_builtIn(8, BuiltInLabel.aura)]);
      final file = DiaryContent(
        labels: [unknown, _builtIn(2, BuiltInLabel.aura)],
      );
      expect(
        [for (final l in _merge(phone, file).labels) l.key],
        ['aura', 'fromLater'],
      );
    });
  });

  test('a medication is the same with the same name, dose and kind', () {
    Medication medication(int id, String? dose, {bool enabled = true}) =>
        Medication(
          id: id,
          name: 'm',
          dose: dose,
          kind: MedicationKind.medication,
          enabled: enabled,
        );
    final phone = DiaryContent(
      medications: [medication(5, '1', enabled: false)],
    );
    final file = DiaryContent(
      medications: [medication(1, null), medication(2, '1')],
      medicationLogs: [
        MedicationLog(id: 1, day: _day, medicationId: 2, minuteOfDay: 9),
      ],
      editedAt: {_day: 1},
    );
    final merged = _merge(phone, file);
    expect(
      [for (final m in merged.medications) (m.dose, m.enabled)],
      [('1', false), (null, true)],
    );
    expect(merged.medicationLogs.single.medicationId, 1);
  });

  test('settings come from the file only before the diary is set up', () {
    const file = DiaryContent(
      settings: {
        DiarySettings.trackingTopics: 'pcos',
        DiarySettings.showPredictions: 'off',
      },
    );
    const phone = DiaryContent(settings: {DiarySettings.trackingTopics: ''});
    expect(_merge(phone, file).settings, phone.settings);
    expect(_merge(const DiaryContent(), file).settings, file.settings);
  });
}
