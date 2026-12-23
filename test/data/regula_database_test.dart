import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:regula/data/database_failure.dart';
import 'package:regula/data/regula_database.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/records.dart';

import 'support.dart';

void main() {
  late RegulaDatabase database;
  final day = Day(2026, 12, 1);

  setUp(() async {
    database = await RegulaDatabase.open(tempDatabaseFile(), testKey());
    addTearDown(database.close);
  });

  Future<List<Object?>> raw(String sql) async => [
    for (final row in await database.customSelect(sql).get())
      ...row.data.values,
  ];

  group('day logs', () {
    test('untouched fields stay null, zero stays zero', () async {
      await database.saveDayLog(DayLog(day: day, pain: 0));
      expect(
        await raw(
          'SELECT day, bleeding, pain, mood, sleep_minutes, note '
          'FROM day_logs',
        ),
        ['2026-12-01', null, 0, null, null, null],
      );
      final log = (await database.readMonth(2026, 12)).dayLogs.single;
      expect(log.pain, 0);
      expect(log.bleeding, isNull);
      expect(log.mood, isNull);
      expect(log.sleepMinutes, isNull);
    });

    test('bleeding none is a record, null is not', () async {
      await database.saveDayLog(DayLog(day: day, bleeding: Bleeding.none));
      expect(await raw('SELECT bleeding FROM day_logs'), [0]);
      await database.saveDayLog(DayLog(day: day));
      expect(await raw('SELECT count(*) FROM day_logs'), [0]);
    });

    test('there is one record per day', () async {
      await database.saveDayLog(DayLog(day: day, mood: 1));
      await database.saveDayLog(DayLog(day: day, mood: 5));
      expect(await raw('SELECT mood FROM day_logs'), [5]);
    });
  });

  group('constraints', () {
    Future<void> insert(String sql) => database.customStatement(sql);

    for (final (name, sql) in [
      (
        'bleeding 5',
        'INSERT INTO day_logs (day, bleeding) VALUES '
            "('2026-12-01', 5)",
      ),
      ('pain 6', "INSERT INTO day_logs (day, pain) VALUES ('2026-12-01', 6)"),
      ('pain -1', "INSERT INTO day_logs (day, pain) VALUES ('2026-12-01', -1)"),
      ('mood 0', "INSERT INTO day_logs (day, mood) VALUES ('2026-12-01', 0)"),
      (
        'negative sleep',
        'INSERT INTO day_logs (day, sleep_minutes) VALUES '
            "('2026-12-01', -1)",
      ),
      (
        'a day that does not exist',
        'INSERT INTO day_logs (day, pain) VALUES '
            "('2026-02-29', 1)",
      ),
      (
        'a day with a time',
        'INSERT INTO day_logs (day, pain) VALUES '
            "('2026-12-01T10:00', 1)",
      ),
      (
        'an end before the start',
        'INSERT INTO periods (start, "end") VALUES '
            "('2026-12-02', '2026-12-01')",
      ),
      (
        'a label with a key and a name',
        'INSERT INTO labels '
            '("key", custom_name, "group", kind, position) '
            "VALUES ('a', 'b', 'g', 'presence', 0)",
      ),
      (
        'a label without a name',
        'INSERT INTO labels '
            "(\"group\", kind, position) VALUES ('g', 'presence', 0)",
      ),
      (
        'a record for an unknown label',
        'INSERT INTO day_labels '
            "(day, label_id) VALUES ('2026-12-01', 99)",
      ),
      (
        'a record for an unknown medication',
        'INSERT INTO medication_logs '
            "(day, medication_id) VALUES ('2026-12-01', 99)",
      ),
    ]) {
      test('rejects $name', () async {
        await expectLater(
          insert(sql),
          throwsFailure(DatabaseFailureKind.operation),
        );
      });
    }

    test('accept a leap day', () async {
      await insert("INSERT INTO day_logs (day, pain) VALUES ('2028-02-29', 1)");
      expect((await database.readMonth(2028, 2)).dayLogs, hasLength(1));
    });

    test('label severity is 1 to 3, and a used label is not deleted', () async {
      final id = await database
          .into(database.labels)
          .insert(
            LabelsCompanion.insert(
              customName: const Value('x'),
              group: 'custom',
              kind: LabelKind.severity,
              position: 0,
            ),
          );
      for (final severity in [0, 4]) {
        await expectLater(
          insert(
            'INSERT INTO day_labels (day, label_id, severity) VALUES '
            "('2026-12-01', $id, $severity)",
          ),
          throwsFailure(DatabaseFailureKind.operation),
        );
      }
      await insert(
        'INSERT INTO day_labels (day, label_id, severity) VALUES '
        "('2026-12-01', $id, 3)",
      );
      await expectLater(
        insert('DELETE FROM labels'),
        throwsFailure(DatabaseFailureKind.operation),
      );
      final label = (await database.readMonth(2026, 12)).dayLabels.single;
      expect((label.severity, label.durationMinutes), (3, null));
    });
  });

  group('bleeding updates periods', () {
    Future<void> bleed(Day day, Bleeding? level) =>
        database.saveDayLog(DayLog(day: day, bleeding: level));

    Future<List<(String, String?)>> spans() async => [
      for (final p in await database.select(database.periods).get())
        (p.start.iso, p.end?.iso),
    ];

    test('across the new year', () async {
      await bleed(Day(2026, 12, 30), Bleeding.medium);
      await bleed(Day(2027, 1, 1), Bleeding.light);
      expect(await spans(), [('2026-12-30', '2027-01-01')]);
      // The period is part of both months.
      expect((await database.readMonth(2026, 12)).periods, hasLength(1));
      expect((await database.readMonth(2027, 1)).periods, hasLength(1));
      expect((await database.readMonth(2027, 2)).periods, isEmpty);
    });

    test('split, then delete', () async {
      for (var i = 0; i < 4; i++) {
        await bleed(day.addDays(i), Bleeding.medium);
      }
      await bleed(day.addDays(1), Bleeding.none);
      await bleed(day.addDays(2), Bleeding.none);
      expect(await spans(), [
        ('2026-12-01', '2026-12-01'),
        ('2026-12-04', '2026-12-04'),
      ]);
      await bleed(day, null);
      await bleed(day.addDays(3), null);
      expect(await spans(), isEmpty);
    });

    test('keeps the note and the exclusion', () async {
      await database
          .into(database.periods)
          .insert(
            PeriodsCompanion.insert(
              start: day,
              excludedFromPrediction: const Value(true),
              note: const Value('n'),
            ),
          );
      await bleed(day.addDays(1), Bleeding.heavy);
      final period = await database.select(database.periods).getSingle();
      expect(period.end, day.addDays(1));
      expect(period.excludedFromPrediction, isTrue);
      expect(period.note, 'n');
    });

    test('a rejected record leaves the periods as they were', () async {
      await expectLater(
        database.saveDayLog(
          DayLog(day: day, bleeding: Bleeding.heavy, pain: 9),
        ),
        throwsFailure(DatabaseFailureKind.operation),
      );
      expect(await spans(), isEmpty);
      expect(await raw('SELECT count(*) FROM day_logs'), [0]);
    });
  });

  test('settings are written, replaced and removed', () async {
    expect(await database.readSetting('a'), isNull);
    await database.writeSetting('a', '1');
    await database.writeSetting('a', '2');
    expect(await database.readSetting('a'), '2');
    await database.writeSetting('a', null);
    expect(await database.readSetting('a'), isNull);
  });
}
