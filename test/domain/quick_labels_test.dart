import 'package:flutter_test/flutter_test.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/label_catalog.dart';
import 'package:regula/domain/quick_labels.dart';
import 'package:regula/domain/records.dart';

/// All built-in labels with `id = index`, then one custom label with id 100.
List<Label> _labels({
  Set<TrackingTopic> topics = const {},
  Set<BuiltInLabel> closed = const {},
  bool allClosed = false,
}) => [
  for (final label in BuiltInLabel.values)
    Label(
      id: label.index,
      key: label.name,
      customName: null,
      group: label.group.name,
      kind: label.kind,
      enabled:
          !allClosed &&
          !closed.contains(label) &&
          labelsOpenAtStart(topics).contains(label),
      position: label.index,
    ),
  const Label(
    id: 100,
    key: null,
    customName: 'x',
    group: 'custom',
    kind: LabelKind.presence,
    enabled: true,
    position: 0,
  ),
];

void main() {
  List<String> quick(
    List<Label> labels, {
    Map<BuiltInLabel, int> uses = const {},
    int customUses = 0,
    Set<TrackingTopic> topics = const {},
  }) => [
    for (final label in quickLabels(
      labels: labels,
      uses: {
        for (final e in uses.entries) e.key.index: e.value,
        100: ?(customUses == 0 ? null : customUses),
      },
      topics: topics,
    ))
      label.key ?? label.customName!,
  ];

  test('without records: the first defaults of the chosen topics', () {
    // The first use screen of the design, with the topics chosen there.
    const design = {
      TrackingTopic.irregularCycle,
      TrackingTopic.pcos,
      TrackingTopic.migraine,
    };
    expect(quick(_labels(topics: design), topics: design), [
      'cramps',
      'fatigue',
      'headache',
    ]);
    expect(quick(_labels()), ['cramps', 'fatigue', 'headache']);
    const pmdd = {TrackingTopic.pmdd};
    expect(quick(_labels(topics: pmdd), topics: pmdd), [
      'irritability',
      'moodSwings',
      'lowMood',
    ]);
  });

  test('the most used come first, custom labels count too', () {
    expect(
      quick(
        _labels(),
        uses: {
          BuiltInLabel.acne: 2,
          BuiltInLabel.bloating: 9,
          BuiltInLabel.cramps: 1,
        },
        customUses: 5,
      ),
      ['bloating', 'x', 'acne'],
    );
  });

  test('a tie keeps the screen order, custom labels last', () {
    expect(
      quick(
        _labels(),
        uses: {
          BuiltInLabel.acne: 4,
          BuiltInLabel.fatigue: 4,
          BuiltInLabel.lowerBackPain: 4,
        },
        customUses: 4,
      ),
      ['lowerBackPain', 'fatigue', 'acne'],
    );
  });

  test('fewer than three used: filled with defaults, without repeats', () {
    expect(quick(_labels(), uses: {BuiltInLabel.fatigue: 3}), [
      'fatigue',
      'cramps',
      'headache',
    ]);
  });

  test('a closed label is never shown, used or default', () {
    expect(
      quick(
        _labels(closed: {BuiltInLabel.cramps, BuiltInLabel.fatigue}),
        uses: {BuiltInLabel.cramps: 20},
      ),
      ['headache', 'bloating', 'breastTenderness'],
    );
  });

  test('with all defaults closed: other open labels, or fewer than three', () {
    expect(quick(_labels(allClosed: true)), ['x']);
  });

  test('a label that is no longer built in is left out', () {
    const old = Label(
      id: 200,
      key: 'gone',
      customName: null,
      group: 'gone',
      kind: LabelKind.presence,
      enabled: true,
      position: 0,
    );
    final result = quickLabels(
      labels: [old, ..._labels()],
      uses: {200: 30},
      topics: {},
    );
    expect(result.map((l) => l.key), ['cramps', 'fatigue', 'headache']);
  });

  test('the days: 30 with today, over a leap day and a new year', () {
    for (final (today, first) in [
      (Day(2026, 12, 22), Day(2026, 11, 23)),
      (Day(2027, 1, 10), Day(2026, 12, 12)),
      (Day(2028, 3, 1), Day(2028, 2, 1)),
      (Day(2027, 3, 1), Day(2027, 1, 31)),
      // The clocks change on 29 March 2026.
      (Day(2026, 4, 5), Day(2026, 3, 7)),
    ]) {
      final range = quickLabelDays(today);
      expect((range.start, range.end), (first, today));
      expect(range.days, hasLength(30));
    }
  });
}
