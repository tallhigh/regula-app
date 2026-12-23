import 'package:flutter_test/flutter_test.dart';
import 'package:regula/domain/label_catalog.dart';
import 'package:regula/domain/records.dart';

/// Keys and kinds that are stored in diaries. A new label gets a new line. An
/// existing line never changes.
const _stored = {
  'cramps': 'severity',
  'lowerBackPain': 'severity',
  'headache': 'severityAndDuration',
  'legPain': 'severity',
  'irritability': 'severity',
  'moodSwings': 'severity',
  'lowMood': 'severity',
  'anxiety': 'severity',
  'tearfulness': 'severity',
  'fatigue': 'severity',
  'breastTenderness': 'severity',
  'troubleSleeping': 'severity',
  'dizziness': 'severity',
  'hotFlashes': 'severity',
  'bloating': 'severity',
  'nausea': 'severity',
  'constipation': 'severity',
  'diarrhea': 'severity',
  'foodCravings': 'severity',
  'oilySkin': 'presence',
  'drySkin': 'presence',
  'itching': 'severity',
  'acne': 'severity',
  'hairGrowth': 'presence',
  'hairThinning': 'presence',
  'skinDarkening': 'presence',
  'tension': 'severity',
  'hopelessness': 'severity',
  'overwhelm': 'severity',
  'troubleConcentrating': 'severity',
  'lessInterest': 'severity',
  'pelvicPain': 'severity',
  'bowelMovementPain': 'severity',
  'urinationPain': 'severity',
  'painDuringSex': 'severity',
  'migraineAttack': 'severityAndDuration',
  'aura': 'presence',
  'lightSensitivity': 'severity',
  'soundSensitivity': 'severity',
  'stress': 'presence',
  'shortSleep': 'presence',
  'skippedMeal': 'presence',
  'alcohol': 'presence',
  'caffeine': 'presence',
  'weatherChange': 'presence',
  'travel': 'presence',
  'intenseExercise': 'presence',
};

Iterable<Set<TrackingTopic>> _allSelections() sync* {
  const topics = TrackingTopic.values;
  for (var bits = 0; bits < 1 << topics.length; bits++) {
    yield {
      for (final topic in topics)
        if (bits & 1 << topic.index != 0) topic,
    };
  }
}

void main() {
  group('the catalog', () {
    test('has the stored keys and kinds', () {
      expect({
        for (final label in BuiltInLabel.values) label.name: label.kind.name,
      }, _stored);
    });

    test('has labels in every group, and none in the custom group', () {
      expect({
        for (final label in BuiltInLabel.values) label.group,
      }, LabelGroup.values.toSet()..remove(LabelGroup.custom));
    });

    test('keeps a group together, in the order of the groups', () {
      final groups = [for (final l in BuiltInLabel.values) l.group.index];
      expect(groups, [...groups]..sort());
    });

    test('finds a label by its key', () {
      expect(BuiltInLabel.byKey('acne'), BuiltInLabel.acne);
      expect(BuiltInLabel.byKey('unknown'), isNull);
      expect(BuiltInLabel.byKey(null), isNull);
    });
  });

  group('labels open at the start', () {
    test('never more than 14, no repeats, the same on every call', () {
      final selections = _allSelections().toList();
      expect(selections, hasLength(64));
      for (final topics in selections) {
        final open = labelsOpenAtStart(topics);
        expect(open.length, inInclusiveRange(3, 14), reason: '$topics');
        expect(open.toSet(), hasLength(open.length), reason: '$topics');
        // The order in which the topics were tapped does not matter.
        expect(labelsOpenAtStart(topics.toList().reversed.toSet()), open);
      }
    });

    test('one topic opens its whole list', () {
      for (final topic in TrackingTopic.values) {
        if (topic.defaults.isEmpty) continue;
        expect(labelsOpenAtStart({topic}), topic.defaults);
      }
    });

    test('a topic opens the whole group with its name', () {
      for (final (topic, group) in [
        (TrackingTopic.pcos, LabelGroup.pcos),
        (TrackingTopic.pmdd, LabelGroup.pmdd),
        (TrackingTopic.endometriosis, LabelGroup.endometriosis),
        (TrackingTopic.migraine, LabelGroup.migraine),
      ]) {
        expect(
          topic.defaults,
          containsAll(BuiltInLabel.values.where((l) => l.group == group)),
        );
      }
    });

    test('several topics take turns, a shared label takes no turn', () {
      // The selection on the welcome screen of the design.
      expect(
        labelsOpenAtStart({
          TrackingTopic.irregularCycle,
          TrackingTopic.pcos,
          TrackingTopic.migraine,
        }),
        [
          BuiltInLabel.cramps,
          BuiltInLabel.fatigue,
          BuiltInLabel.headache,
          BuiltInLabel.bloating,
          BuiltInLabel.acne,
          BuiltInLabel.migraineAttack,
          BuiltInLabel.breastTenderness,
          BuiltInLabel.hairGrowth,
          BuiltInLabel.aura,
          BuiltInLabel.lowerBackPain,
          BuiltInLabel.hairThinning,
          BuiltInLabel.lightSensitivity,
          BuiltInLabel.skinDarkening,
          BuiltInLabel.soundSensitivity,
        ],
      );
    });

    test('every chosen topic gets at least two labels', () {
      for (final topics in _allSelections()) {
        final open = labelsOpenAtStart(topics);
        for (final topic in topics) {
          if (topic.defaults.isEmpty) continue;
          expect(
            open.where(topic.defaults.contains).length,
            greaterThanOrEqualTo(2),
            reason: '$topics',
          );
        }
      }
    });

    test('without a topic that has labels: the general list', () {
      final general = TrackingTopic.irregularCycle.defaults;
      expect(labelsOpenAtStart({}), general);
      expect(labelsOpenAtStart({TrackingTopic.medication}), general);
    });
  });

  test('a kind allows only its own values', () {
    const none = (null, null);
    const severity = (2, null);
    const duration = (null, 30);
    const both = (2, 30);
    bool allows(LabelKind kind, (int?, int?) values) =>
        kind.allows(severity: values.$1, durationMinutes: values.$2);
    const expected = {
      LabelKind.presence: [none],
      LabelKind.severity: [severity],
      LabelKind.duration: [none, duration],
      LabelKind.severityAndDuration: [severity, both],
    };
    for (final kind in LabelKind.values) {
      for (final values in [none, severity, duration, both]) {
        expect(
          allows(kind, values),
          expected[kind]!.contains(values),
          reason: '$kind $values',
        );
      }
    }
    for (final bad in [(0, null), (4, null), (1, -1), (1, 1441)]) {
      expect(allows(LabelKind.severityAndDuration, bad), isFalse);
    }
    expect(allows(LabelKind.severityAndDuration, (1, 1440)), isTrue);
  });
}
