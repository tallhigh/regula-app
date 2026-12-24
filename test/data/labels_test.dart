import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:regula/data/database_failure.dart';
import 'package:regula/data/regula_database.dart';
import 'package:regula/domain/custom_labels.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/label_catalog.dart';
import 'package:regula/domain/records.dart';

import 'support.dart';

void main() {
  // The last test opens a file next to the diary in memory.
  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);

  late RegulaDatabase database;
  final today = Day(2026, 12, 22);

  setUp(() {
    database = RegulaDatabase.withExecutor(NativeDatabase.memory());
    addTearDown(database.close);
  });

  Future<Label> builtIn(BuiltInLabel label) async =>
      (await database.readLabels()).singleWhere((l) => l.key == label.name);

  Future<Label> custom(String name, [LabelKind kind = LabelKind.presence]) =>
      database
          .insertCustomLabel(
            name,
            kind,
            maxCustom: null,
            reservedNames: const [],
          )
          .then((result) => (result as CustomLabelSaved).label);

  Future<List<(int, String?, String?, bool, int)>> snapshot() async => [
    for (final l in await database.readLabels())
      (l.id, l.key, l.customName, l.enabled, l.position),
  ];

  group('setup', () {
    test('writes the whole catalog, open for the chosen topics', () async {
      const topics = {TrackingTopic.migraine, TrackingTopic.pcos};
      expect(await database.readTrackingTopics(), isNull);
      await database.setUpLabels(topics);
      expect(await database.readTrackingTopics(), topics);

      final labels = await database.readLabels();
      expect(
        [for (final l in labels) (l.key, l.group, l.kind)],
        [for (final l in BuiltInLabel.values) (l.name, l.group.name, l.kind)],
      );
      expect(
        {
          for (final l in labels)
            if (l.enabled) l.key,
        },
        {for (final l in labelsOpenAtStart(topics)) l.name},
      );
      expect(labels.where((l) => l.enabled), hasLength(14));
    });

    test('a second call changes nothing the user chose', () async {
      await database.setUpLabels({});
      expect(await database.readTrackingTopics(), isEmpty);
      final cramps = await builtIn(BuiltInLabel.cramps);
      await database.setLabelEnabled(cramps.id, enabled: false);
      await custom('x');
      final before = await snapshot();

      await database.setUpLabels({TrackingTopic.pmdd});
      await database.updateLabelCatalog();
      expect(await snapshot(), before);
      expect(await database.readTrackingTopics(), isEmpty);
    });

    test('an update before the setup writes nothing', () async {
      await database.updateLabelCatalog();
      expect(await database.readLabels(), isEmpty);
    });

    test('a label new in this version is added, closed', () async {
      await database.setUpLabels({});
      final mine = await custom('x');
      // As if the diary came from a version without the first label.
      final old = await builtIn(BuiltInLabel.cramps);
      await database.customStatement('DELETE FROM labels WHERE id = ${old.id}');
      await database.customStatement(
        'UPDATE labels SET position = position - 1 WHERE "key" IS NOT NULL',
      );
      final fatigue = await builtIn(BuiltInLabel.fatigue);
      await database.setLabelEnabled(fatigue.id, enabled: false);

      await database.updateLabelCatalog();
      final labels = await database.readLabels();
      expect(labels.map((l) => l.key), [
        for (final l in BuiltInLabel.values) l.name,
        null,
      ]);
      expect(labels.first.enabled, isFalse);
      expect((await builtIn(BuiltInLabel.fatigue)).enabled, isFalse);
      expect((await builtIn(BuiltInLabel.headache)).enabled, isTrue);
      expect(labels.last.id, mine.id);
    });

    test('a label that is no longer built in keeps its records', () async {
      await database.setUpLabels({});
      final id = await database
          .into(database.labels)
          .insert(
            LabelsCompanion.insert(
              key: const Value('gone'),
              group: 'gone',
              kind: LabelKind.severity,
              position: 3,
            ),
          );
      await database.saveDayLabel(
        DayLabel(day: today, labelId: id, severity: 2),
      );
      await database.updateLabelCatalog();
      expect(
        (await database.readLabels()).where((l) => l.key == 'gone').single.id,
        id,
      );
      expect((await database.readDayLabels(today)).single.severity, 2);
      expect(
        (await database.readQuickLabels(today)).map((l) => l.id),
        isNot(contains(id)),
      );
    });

    test('an unknown topic from a newer version is ignored', () async {
      await database.setUpLabels({TrackingTopic.pcos});
      await database.writeSetting('tracking_topics', 'pcos,other');
      expect(await database.readTrackingTopics(), {TrackingTopic.pcos});
    });
  });

  group('custom labels', () {
    test('are open, in the order they were added, after the others', () async {
      await database.setUpLabels({});
      await custom(' Soğuk  hava ');
      await custom('Ofis günü', LabelKind.severityAndDuration);
      final last = (await database.readLabels()).sublist(
        BuiltInLabel.values.length,
      );
      expect(
        [for (final l in last) (l.customName, l.key, l.kind, l.enabled)],
        [
          ('Soğuk hava', null, LabelKind.presence, true),
          ('Ofis günü', null, LabelKind.severityAndDuration, true),
        ],
      );
      expect(last.map((l) => l.group).toSet(), {LabelGroup.custom.name});
    });

    test('a bad or a taken name writes nothing', () async {
      final label = await custom('Işık');
      final other = await custom('b');
      await database.setLabelEnabled(label.id, enabled: false);
      final before = await snapshot();
      for (final (name, problem) in [
        (' ', LabelNameProblem.empty),
        ('a' * 31, LabelNameProblem.tooLong),
      ]) {
        for (final result in [
          await database.insertCustomLabel(
            name,
            LabelKind.presence,
            maxCustom: null,
            reservedNames: const [],
          ),
          await database.updateCustomLabelName(
            other.id,
            name,
            reservedNames: const [],
          ),
        ]) {
          expect((result as CustomLabelNameInvalid).problem, problem);
        }
      }
      expect(
        await database.insertCustomLabel(
          ' IŞIK',
          LabelKind.severity,
          maxCustom: null,
          reservedNames: const [],
        ),
        isA<CustomLabelNameTaken>(),
      );
      expect(
        await database.updateCustomLabelName(
          other.id,
          'ışık',
          reservedNames: const [],
        ),
        isA<CustomLabelNameTaken>(),
      );
      expect(await snapshot(), before);
    });

    test('a new name keeps the records and can differ only in case', () async {
      final label = await custom('ofis');
      await database.saveDayLabel(DayLabel(day: today, labelId: label.id));
      final result = await database.updateCustomLabelName(
        label.id,
        ' Ofis ',
        reservedNames: const [],
      );
      expect((result as CustomLabelSaved).label.customName, 'Ofis');
      expect((await database.readDayLabels(today)).single.labelId, label.id);
    });

    test('a built-in or a missing label cannot be renamed', () async {
      await database.setUpLabels({});
      final cramps = await builtIn(BuiltInLabel.cramps);
      for (final id in [cramps.id, 9999]) {
        await expectLater(
          database.updateCustomLabelName(id, 'x', reservedNames: const []),
          throwsFailure(DatabaseFailureKind.invalidInput),
        );
      }
    });
  });

  group('deleting a custom label', () {
    test('without records removes only that label', () async {
      await database.setUpLabels({});
      final keep = await custom('a');
      final label = await custom('b');
      final cramps = await builtIn(BuiltInLabel.cramps);
      await database.saveDayLabel(
        DayLabel(day: today, labelId: cramps.id, severity: 1),
      );
      final before = await snapshot();
      expect(await database.deleteCustomLabel(label.id), isA<LabelDeleted>());
      expect(await snapshot(), before..removeLast());
      expect((await database.readLabels()).last.id, keep.id);
      expect(await database.readDayLabels(today), hasLength(1));
    });

    test('with a record writes nothing, closed or not', () async {
      final label = await custom('a');
      await database.saveDayLabel(DayLabel(day: today, labelId: label.id));
      for (final enabled in [true, false]) {
        await database.setLabelEnabled(label.id, enabled: enabled);
        final before = await snapshot();
        expect(
          await database.deleteCustomLabel(label.id),
          isA<LabelHasRecords>(),
        );
        expect(await snapshot(), before);
        expect(await database.readDayLabels(today), hasLength(1));
      }
      // Without its last record it is an unused label again.
      await database.removeDayLabel(today, label.id);
      expect(await database.deleteCustomLabel(label.id), isA<LabelDeleted>());
    });

    test('with the agreed number of days takes its records along', () async {
      await database.setUpLabels({});
      final label = await custom('a');
      final other = await custom('b');
      for (final id in [label.id, other.id]) {
        await database.saveDayLabel(DayLabel(day: today, labelId: id));
      }
      await database.saveDayLabel(
        DayLabel(day: today.addDays(-1), labelId: label.id),
      );
      expect(await database.countLabelDays(label.id), 2);
      expect(
        await database.deleteCustomLabel(label.id, recordedDays: 1),
        isA<LabelHasRecords>(),
      );
      expect(await database.countLabelDays(label.id), 2);
      expect(
        await database.deleteCustomLabel(label.id, recordedDays: 2),
        isA<LabelDeleted>(),
      );
      expect(await database.countLabelDays(label.id), 0);
      expect(await database.countLabelDays(other.id), 1);
    });

    test('refuses a built-in and a missing label', () async {
      await database.setUpLabels({});
      final before = await snapshot();
      for (final id in [before.first.$1, 9999]) {
        await expectLater(
          database.deleteCustomLabel(id),
          throwsFailure(DatabaseFailureKind.invalidInput),
        );
      }
      expect(await snapshot(), before);
    });

    test('at the same time as a record: one of them wins', () async {
      final file = tempDatabaseFile();
      final onDisk = await RegulaDatabase.open(file, testKey());
      addTearDown(onDisk.close);
      for (final deleteFirst in [true, false]) {
        final label = (await onDisk.insertCustomLabel(
          'a',
          LabelKind.presence,
          maxCustom: null,
          reservedNames: const [],
        ) as CustomLabelSaved).label;
        Object? saveError;
        LabelDeletion? deletion;
        Future<void> delete() async =>
            deletion = await onDisk.deleteCustomLabel(label.id);
        Future<void> save() async {
          try {
            await onDisk.saveDayLabel(DayLabel(day: today, labelId: label.id));
          } on DatabaseFailure catch (error) {
            saveError = error.kind;
          }
        }

        await Future.wait(
          deleteFirst ? [delete(), save()] : [save(), delete()],
        );
        final deleted = deletion is LabelDeleted;
        expect(saveError, deleted ? DatabaseFailureKind.invalidInput : null);
        expect(await onDisk.readLabels(), hasLength(deleted ? 0 : 1));
        expect(await onDisk.readDayLabels(today), hasLength(deleted ? 0 : 1));
        expect(deleted, deleteFirst);
      }
    });
  });

  group('arranging', () {
    Future<List<String?>> keysOf(LabelGroup group) async => [
      for (final label in await database.readLabels())
        if (label.group == group.name) label.key ?? label.customName,
    ];

    test('stays after an update of the catalog, other groups too', () async {
      await database.setUpLabels({});
      final before = await database.readLabels();
      final skin = [
        for (final label in before)
          if (label.group == LabelGroup.skin.name) label.id,
      ];
      await database.arrangeLabels([...skin.reversed]);
      final cramps = await builtIn(BuiltInLabel.cramps);
      final legs = await builtIn(BuiltInLabel.legPain);
      // Those that are not named follow.
      await database.arrangeLabels([legs.id, cramps.id]);
      for (var i = 0; i < 2; i++) {
        expect(await keysOf(LabelGroup.skin), [
          'itching',
          'drySkin',
          'oilySkin',
        ]);
        expect(await keysOf(LabelGroup.pain), [
          ...['legPain', 'cramps', 'lowerBackPain', 'headache'],
        ]);
        final now = await database.readLabels();
        expect(now.map((l) => l.group), before.map((l) => l.group));
        expect(now.map((l) => l.position), before.map((l) => l.position));
        await database.updateLabelCatalog();
      }
    });

    test('a label new in this version comes last in its group', () async {
      await database.setUpLabels({});
      final skin = [
        for (final label in await database.readLabels())
          if (label.group == LabelGroup.skin.name) label.id,
      ];
      await database.arrangeLabels([...skin.reversed]);
      await database.writeSetting('label_order', 'itching,oilySkin');
      await database.customStatement(
        "DELETE FROM labels WHERE \"key\" = 'drySkin'",
      );
      await database.updateLabelCatalog();
      expect(await keysOf(LabelGroup.skin), ['itching', 'oilySkin', 'drySkin']);
    });

    test('own labels, and a new one comes last', () async {
      await database.setUpLabels({});
      final [a, b, c] = [
        for (final name in ['a', 'b', 'c']) await custom(name),
      ];
      await database.arrangeLabels([c.id, a.id, b.id]);
      await custom('d');
      expect(await keysOf(LabelGroup.custom), ['c', 'a', 'b', 'd']);
    });

    test('refuses two groups, a missing and a repeated label', () async {
      await database.setUpLabels({});
      final cramps = await builtIn(BuiltInLabel.cramps);
      final stress = await builtIn(BuiltInLabel.stress);
      final before = await snapshot();
      for (final ids in [
        [cramps.id, stress.id],
        [cramps.id, 9999],
        [cramps.id, cramps.id],
        <int>[],
      ]) {
        await expectLater(
          database.arrangeLabels(ids),
          throwsFailure(DatabaseFailureKind.invalidInput),
        );
      }
      expect(await snapshot(), before);
    });
  });

  group('changing the topics', () {
    Future<Set<String?>> open() async => {
      for (final l in await database.readLabels())
        if (l.enabled) l.key,
    };
    Set<String> names(Iterable<BuiltInLabel> labels) => {
      for (final l in labels) l.name,
    };

    test('opens all defaults of a new topic, also above 14', () async {
      await database.setUpLabels({TrackingTopic.pmdd});
      final before = await open();
      await database.changeTrackingTopics({
        TrackingTopic.pmdd,
        TrackingTopic.migraine,
      });
      expect(
        await open(),
        before.union(names(TrackingTopic.migraine.defaults)),
      );
      expect((await open()).length, greaterThan(maxOpenAtStart));
      expect(await database.readTrackingTopics(), {
        TrackingTopic.pmdd,
        TrackingTopic.migraine,
      });
    });

    test('removing topics closes nothing and keeps the records', () async {
      await database.setUpLabels({TrackingTopic.pcos});
      final acne = await builtIn(BuiltInLabel.acne);
      await database.saveDayLabel(
        DayLabel(day: today, labelId: acne.id, severity: 2),
      );
      final before = await snapshot();
      await database.changeTrackingTopics({});
      expect(await snapshot(), before);
      expect((await database.readDayLabels(today)).single.severity, 2);
      expect(await database.readTrackingTopics(), isEmpty);
    });

    test('a repeated call does not open what the user closed', () async {
      const topics = {TrackingTopic.pcos, TrackingTopic.migraine};
      await database.setUpLabels({TrackingTopic.pcos});
      await database.changeTrackingTopics(topics);
      for (final label in [BuiltInLabel.acne, BuiltInLabel.aura]) {
        await database.setLabelEnabled(
          (await builtIn(label)).id,
          enabled: false,
        );
      }
      final before = await snapshot();
      await database.changeTrackingTopics(topics);
      expect(await snapshot(), before);
    });

    test('a new topic opens its label again, but no other', () async {
      await database.setUpLabels({TrackingTopic.irregularCycle});
      for (final label in [BuiltInLabel.headache, BuiltInLabel.cramps]) {
        await database.setLabelEnabled(
          (await builtIn(label)).id,
          enabled: false,
        );
      }
      await database.changeTrackingTopics({
        TrackingTopic.irregularCycle,
        TrackingTopic.migraine,
      });
      expect((await builtIn(BuiltInLabel.headache)).enabled, isTrue);
      expect((await builtIn(BuiltInLabel.cramps)).enabled, isFalse);
    });

    test('before the setup it is the setup', () async {
      await database.changeTrackingTopics({TrackingTopic.migraine});
      expect(await open(), names(TrackingTopic.migraine.defaults));
      expect(await database.readTrackingTopics(), {TrackingTopic.migraine});
    });
  });

  test('no error shows a label name or a day', () async {
    await database.setUpLabels({});
    final label = await custom('secret');
    final record = DayLabel(day: today, labelId: label.id, severity: 1);
    Future<void> expectClean(Future<Object?> Function() call) async {
      Object? error;
      try {
        await call();
      } on Object catch (e) {
        error = e;
      }
      expect(error, isA<DatabaseFailure>());
      expect('$error', isNot(contains('secret')));
      expect('$error', isNot(contains('2026')));
    }

    expect('$record', isNot(contains('2026')));
    await expectClean(() => database.saveDayLabel(record));
    // SQLite puts the values into its own error text.
    await database.customStatement(
      'CREATE TRIGGER a BEFORE INSERT ON day_labels '
      "BEGIN SELECT RAISE(ABORT, 'secret 2026'); END",
    );
    await database.customStatement(
      'CREATE TRIGGER b BEFORE UPDATE ON labels '
      "BEGIN SELECT RAISE(ABORT, 'secret 2026'); END",
    );
    await database.customStatement(
      'CREATE TRIGGER c BEFORE DELETE ON labels '
      "BEGIN SELECT RAISE(ABORT, 'secret 2026'); END",
    );
    await expectClean(
      () => database.saveDayLabel(DayLabel(day: today, labelId: label.id)),
    );
    await expectClean(
      () => database.updateCustomLabelName(
        label.id,
        'secret 2',
        reservedNames: const [],
      ),
    );
    await expectClean(() => database.setLabelEnabled(label.id, enabled: false));
    await expectClean(() => database.deleteCustomLabel(label.id));
    await expectClean(
      () => database.changeTrackingTopics({TrackingTopic.migraine}),
    );
    await database.customStatement('DROP TABLE day_labels');
    await expectClean(() => database.removeDayLabel(today, label.id));
    await expectClean(() => database.readDayLabels(today));
    await expectClean(() => database.readQuickLabels(today));
  });

  group('day records', () {
    test('are written, replaced and removed', () async {
      await database.setUpLabels({});
      final headache = await builtIn(BuiltInLabel.headache);
      final acne = await builtIn(BuiltInLabel.acne);
      await database.saveDayLabel(
        DayLabel(
          day: today,
          labelId: headache.id,
          severity: 3,
          durationMinutes: 90,
        ),
      );
      await database.saveDayLabel(
        DayLabel(day: today, labelId: acne.id, severity: 1),
      );
      // The duration goes back to "not recorded", not to zero.
      await database.saveDayLabel(
        DayLabel(day: today, labelId: headache.id, severity: 2),
      );
      expect(
        [
          for (final r in await database.readDayLabels(today))
            (r.labelId, r.severity, r.durationMinutes),
        ],
        [(headache.id, 2, null), (acne.id, 1, null)],
      );
      await database.removeDayLabel(today, headache.id);
      await database.removeDayLabel(today, headache.id);
      expect((await database.readDayLabels(today)).single.labelId, acne.id);
      expect(await database.readDayLabels(today.addDays(1)), isEmpty);
    });

    test('that do not fit the kind are refused', () async {
      await database.setUpLabels({});
      final cramps = await builtIn(BuiltInLabel.cramps);
      final stress = await builtIn(BuiltInLabel.stress);
      for (final record in [
        DayLabel(day: today, labelId: cramps.id),
        DayLabel(day: today, labelId: cramps.id, severity: 4),
        DayLabel(
          day: today,
          labelId: cramps.id,
          severity: 1,
          durationMinutes: 5,
        ),
        DayLabel(day: today, labelId: stress.id, severity: 1),
        DayLabel(day: today, labelId: 9999),
      ]) {
        await expectLater(
          database.saveDayLabel(record),
          throwsFailure(DatabaseFailureKind.invalidInput),
        );
      }
      expect(await database.readDayLabels(today), isEmpty);
    });

    test('of a closed label stay readable and editable', () async {
      await database.setUpLabels({});
      final cramps = await builtIn(BuiltInLabel.cramps);
      await database.saveDayLabel(
        DayLabel(day: today, labelId: cramps.id, severity: 2),
      );
      await database.setLabelEnabled(cramps.id, enabled: false);
      expect((await database.readDayLabels(today)).single.severity, 2);
      expect(
        (await database.readMonth(2026, 12)).dayLabels.single.labelId,
        cramps.id,
      );
      await database.saveDayLabel(
        DayLabel(day: today, labelId: cramps.id, severity: 3),
      );
      await database.setLabelEnabled(cramps.id, enabled: true);
      expect((await database.readDayLabels(today)).single.severity, 3);
    });

    test('opening a label that does not exist fails', () async {
      await expectLater(
        database.setLabelEnabled(1, enabled: true),
        throwsFailure(DatabaseFailureKind.invalidInput),
      );
    });
  });

  group('quick labels', () {
    Future<List<String?>> quick() async => [
      for (final l in await database.readQuickLabels(today))
        l.key ?? l.customName,
    ];

    test('count the last 30 days with today, not the days around', () async {
      await database.setUpLabels({});
      expect(await quick(), ['cramps', 'fatigue', 'headache']);

      Future<void> record(BuiltInLabel label, Iterable<Day> days) async {
        final id = (await builtIn(label)).id;
        for (final day in days) {
          await database.saveDayLabel(
            DayLabel(day: day, labelId: id, severity: 1),
          );
        }
      }

      final first = today.addDays(-29);
      // Two days inside, on both edges.
      await record(BuiltInLabel.acne, [first, today]);
      // Many days, one inside.
      await record(BuiltInLabel.bloating, [
        for (var i = 0; i < 10; i++) first.addDays(-i),
        today.addDays(1),
        today.addDays(2),
      ]);
      // Only outside.
      await record(BuiltInLabel.lowerBackPain, [
        first.addDays(-1),
        today.addDays(1),
      ]);
      expect(await quick(), ['acne', 'bloating', 'cramps']);

      await database.setLabelEnabled(
        (await builtIn(BuiltInLabel.acne)).id,
        enabled: false,
      );
      expect(await quick(), ['bloating', 'cramps', 'fatigue']);
    });

    test('use the stored topics', () async {
      await database.setUpLabels({TrackingTopic.endometriosis});
      expect(await quick(), ['pelvicPain', 'cramps', 'lowerBackPain']);
    });

    test('are empty before the setup', () async {
      expect(await quick(), isEmpty);
    });
  });

  test('labels and records survive closing the encrypted file', () async {
    final file = tempDatabaseFile();
    final first = await RegulaDatabase.open(file, testKey());
    await first.setUpLabels({TrackingTopic.migraine});
    final saved = await first.insertCustomLabel(
      'x',
      LabelKind.severityAndDuration,
      maxCustom: null,
      reservedNames: const [],
    ) as CustomLabelSaved;
    await first.saveDayLabel(
      DayLabel(
        day: today,
        labelId: saved.label.id,
        severity: 1,
        durationMinutes: 0,
      ),
    );
    await first.close();

    final again = await RegulaDatabase.open(file, testKey());
    addTearDown(again.close);
    expect((await again.readLabels()).last.customName, 'x');
    expect((await again.readDayLabels(today)).single.durationMinutes, 0);
    expect(await again.readTrackingTopics(), {TrackingTopic.migraine});
  });
}
