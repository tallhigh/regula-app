import 'dart:math';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:regula/data/database_failure.dart';
import 'package:regula/data/regula_database.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/label_catalog.dart';
import 'package:regula/domain/records.dart';

import '../services/session/support.dart' show dump;
import 'support.dart';

/// What the welcome screens store in a diary.
void main() {
  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);

  RegulaDatabase open() {
    final database = RegulaDatabase.withExecutor(NativeDatabase.memory());
    addTearDown(database.close);
    return database;
  }

  Future<RegulaDatabase> openToWelcome() async {
    final database = open();
    await database.openToWelcome();
    return database;
  }

  /// Every new setting fails from now on.
  Future<void> failSettings(RegulaDatabase database) =>
      database.customStatement(
        'CREATE TRIGGER fail BEFORE INSERT ON settings '
        "BEGIN SELECT RAISE(ABORT, 'fail'); END",
      );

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
          (
            'only a label of its own',
            (d) => d.insertCustomLabel(
              'x',
              LabelKind.presence,
              maxCustom: null,
              reservedNames: const [],
            ),
          ),
          (
            'only a medication',
            (d) => d.customStatement(
              "INSERT INTO medications (name, kind) VALUES ('x', 'medication')",
            ),
          ),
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
        final database = await openToWelcome();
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
      final database = await openToWelcome();
      await database.chooseWelcomeTopics({TrackingTopic.pcos});
      final travel = (await database.readLabels()).singleWhere(
        (label) => label.key == BuiltInLabel.travel.name,
      );
      await database.setLabelEnabled(travel.id, enabled: true);
      await database.chooseWelcomeTopics({TrackingTopic.migraine});
      expect(await openKeys(database), {
        for (final label in labelsOpenAtStart({TrackingTopic.migraine}))
          label.name,
        BuiltInLabel.travel.name,
      });
    });

    test('keeps a label closed by hand', () async {
      final database = await openToWelcome();
      await database.chooseWelcomeTopics({TrackingTopic.pcos});
      final fatigue = (await database.readLabels()).singleWhere(
        (label) => label.key == BuiltInLabel.fatigue.name,
      );
      await database.setLabelEnabled(fatigue.id, enabled: false);

      // Fatigue belongs to both choices, so it is not opened again.
      await database.chooseWelcomeTopics({TrackingTopic.pmdd});
      final keys = await openKeys(database);
      expect(keys, isNot(contains(BuiltInLabel.fatigue.name)));
      expect(keys, isNot(contains(BuiltInLabel.acne.name)));
    });

    test('changes nothing at all if it fails on the way', () async {
      for (final first in [
        <TrackingTopic>{},
        {TrackingTopic.pcos},
      ]) {
        final database = await openToWelcome();
        if (first.isNotEmpty) await database.chooseWelcomeTopics(first);
        // The topics are written last, after the labels.
        await failSettings(database);
        final before = await dump(database);
        await expectLater(
          database.chooseWelcomeTopics({TrackingTopic.migraine}),
          throwsA(isA<DatabaseFailure>()),
        );
        expect(await dump(database), before);
      }
    });
  });

  group('the last period', () {
    final day = Day(2026, 11, 3);

    test('is replaced by the next answer', () async {
      final database = await openToWelcome();
      for (final start in [day, day.addDays(6), null, null, day]) {
        expect(
          await database.saveWelcomePeriod(start, showPredictions: true),
          isTrue,
        );
        expect(
          [for (final p in await database.readPeriods()) (p.start, p.end)],
          [if (start != null) (start, start)],
        );
      }
    });

    test('changes nothing at all if it fails on the way', () async {
      final database = await openToWelcome();
      await database.saveWelcomePeriod(day, showPredictions: true);
      await failSettings(database);
      final before = await dump(database);
      for (final start in [day.addDays(1), null]) {
        await expectLater(
          database.saveWelcomePeriod(start, showPredictions: false),
          throwsA(isA<DatabaseFailure>()),
        );
        expect(await dump(database), before);
      }
    });
  });

  group('a diary that the welcome may not fill', () {
    final day = Day(2026, 11, 3);
    Future<void> period(RegulaDatabase d, {String? note, bool out = false}) =>
        d.savePeriodDetails(1, note: note, excludedFromPrediction: out);

    for (final (name, write)
        in <(String, Future<void> Function(RegulaDatabase))>[
          ('closed after the end', (d) => d.closeToWelcome()),
          ('a longer period', (d) => d.addPeriod(day, day.addDays(4))),
          ('two periods', (d) => d.addPeriod(day, day)),
          ('a period with a note', (d) => period(d, note: 'x')),
          ('an excluded period', (d) => period(d, out: true)),
          ('a day', (d) => d.saveDayLog(DayLog(day: day, mood: 1))),
          (
            'an own label',
            (d) => d.insertCustomLabel(
              'x',
              LabelKind.presence,
              maxCustom: null,
              reservedNames: const [],
            ),
          ),
          (
            'a medication',
            (d) => d.customStatement(
              "INSERT INTO medications (name, kind) VALUES ('x', 'medication')",
            ),
          ),
        ]) {
      test('$name: refused, nothing changes', () async {
        final database = await openToWelcome();
        await database.chooseWelcomeTopics({TrackingTopic.pcos});
        await database.saveWelcomePeriod(
          Day(2026, 6, 1),
          showPredictions: true,
        );
        expect(await database.isWelcomeOpen(), isTrue);
        await write(database);
        final before = await dump(database);

        expect(await database.isWelcomeOpen(), isFalse);
        expect(await database.chooseWelcomeTopics(const {}), isFalse);
        for (final start in [null, day]) {
          expect(
            await database.saveWelcomePeriod(start, showPredictions: false),
            isFalse,
          );
        }
        expect(await dump(database), before);
      });
    }

    test('a new diary is closed until it is opened', () async {
      final database = open();
      expect(await database.isWelcomeOpen(), isFalse);
      expect(await database.chooseWelcomeTopics(const {}), isFalse);
      await database.openToWelcome();
      expect(await database.isWelcomeOpen(), isTrue);
      expect(await database.hasRecords(), isFalse);
      await database.closeToWelcome();
      // As if the welcome had never been there.
      expect((await dump(database))['settings'], isEmpty);
    });
  });
}
