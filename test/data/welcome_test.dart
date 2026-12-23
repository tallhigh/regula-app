import 'dart:math';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:regula/data/regula_database.dart';
import 'package:regula/domain/custom_labels.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/label_catalog.dart';
import 'package:regula/domain/records.dart';

import 'support.dart';

/// What the welcome screens store in a diary.
void main() {
  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);

  RegulaDatabase open() {
    final database = RegulaDatabase.withExecutor(NativeDatabase.memory());
    addTearDown(database.close);
    return database;
  }

  Future<Set<String>> openKeys(RegulaDatabase database) async => {
    for (final label in await database.readLabels())
      if (label.enabled) label.key ?? label.customName!,
  };

  group('showing predictions', () {
    test('is on without a record, and only "off" is stored', () async {
      final database = open();
      expect(await database.readShowPredictions(), isTrue);
      expect(await database.readSetting('show_predictions'), isNull);

      await database.writeShowPredictions(false);
      expect(await database.readShowPredictions(), isFalse);
      expect(await database.readSetting('show_predictions'), 'off');

      await database.writeShowPredictions(true);
      expect(await database.readShowPredictions(), isTrue);
      expect(await database.readSetting('show_predictions'), isNull);
    });

    test('survives closing the diary', () async {
      final file = tempDatabaseFile();
      final first = await RegulaDatabase.open(file, testKey());
      await first.writeShowPredictions(false);
      await first.close();
      final second = await RegulaDatabase.open(file, testKey());
      addTearDown(second.close);
      expect(await second.readShowPredictions(), isFalse);
    });
  });

  group('a diary that is in use', () {
    test('is not an empty one, nor one with settings only', () async {
      final database = open();
      expect(await database.hasRecords(), isFalse);
      await database.updateLabelCatalog();
      await database.writeShowPredictions(false);
      expect(await database.hasRecords(), isFalse);
    });

    final day = Day(2019, 2, 3);
    for (final (name, write)
        in <(String, Future<void> Function(RegulaDatabase))>[
          ('only pain', (d) => d.saveDayLog(DayLog(day: day, pain: 0))),
          ('only a note', (d) => d.saveDayLog(DayLog(day: day, note: 'x'))),
          ('only a period', (d) => d.addPeriod(day, day)),
          ('chosen topics', (d) => d.setUpLabels({TrackingTopic.pcos})),
          ('the choice of no topic', (d) => d.setUpLabels(const {})),
        ]) {
      test('has $name', () async {
        final database = open();
        await write(database);
        expect(await database.hasRecords(), isTrue);
      });
    }

    test('is empty again when its only record is removed', () async {
      final database = open();
      await database.saveDayLog(DayLog(day: day, pain: 1));
      await database.saveDayLog(DayLog(day: day));
      expect(await database.hasRecords(), isFalse);
    });
  });

  group('choosing the topics again', () {
    test('gives the labels of a new diary, whatever came before', () async {
      final random = Random(15);
      for (var run = 0; run < 25; run++) {
        final database = open();
        var topics = <TrackingTopic>{};
        for (var step = 0; step <= random.nextInt(6); step++) {
          topics = {
            for (final topic in TrackingTopic.values)
              if (random.nextBool()) topic,
          };
          await database.chooseWelcomeTopics(topics);
        }
        final fresh = open();
        await fresh.setUpLabels(topics);
        expect(await openKeys(database), await openKeys(fresh));
        expect(await openKeys(database), hasLength(lessThanOrEqualTo(14)));
        expect(await database.readTrackingTopics(), topics);
        expect(
          [for (final l in await database.readLabels()) (l.key, l.position)],
          [for (final l in await fresh.readLabels()) (l.key, l.position)],
        );
      }
    });

    test('leaves labels alone that no topic opened', () async {
      final database = open();
      await database.chooseWelcomeTopics({TrackingTopic.pcos});
      final travel = (await database.readLabels()).singleWhere(
        (label) => label.key == BuiltInLabel.travel.name,
      );
      await database.setLabelEnabled(travel.id, enabled: true);
      final custom = await database.insertCustomLabel(
        'x',
        LabelKind.presence,
        maxCustom: null,
        reservedNames: const [],
      );
      expect(custom, isA<CustomLabelSaved>());

      await database.chooseWelcomeTopics({TrackingTopic.migraine});
      expect(await openKeys(database), {
        for (final label in labelsOpenAtStart({TrackingTopic.migraine}))
          label.name,
        BuiltInLabel.travel.name,
        'x',
      });
    });

    test('keeps a label closed by hand and every record', () async {
      final database = open();
      final day = Day(2026, 12, 1);
      await database.chooseWelcomeTopics({TrackingTopic.pcos});
      final labels = {
        for (final label in await database.readLabels()) label.key: label,
      };
      final acne = labels[BuiltInLabel.acne.name]!;
      final fatigue = labels[BuiltInLabel.fatigue.name]!;
      await database.saveDayLabel(
        DayLabel(day: day, labelId: acne.id, severity: 2),
      );
      await database.saveDayLog(DayLog(day: day, pain: 3));
      await database.setLabelEnabled(fatigue.id, enabled: false);

      // Fatigue belongs to both choices, so it is not opened again.
      await database.chooseWelcomeTopics({TrackingTopic.pmdd});
      final keys = await openKeys(database);
      expect(keys, isNot(contains(BuiltInLabel.fatigue.name)));
      expect(keys, isNot(contains(BuiltInLabel.acne.name)));
      expect((await database.readDayLabels(day)).single.severity, 2);
      expect((await database.readMonth(2026, 12)).dayLogs.single.pain, 3);
    });
  });
}
