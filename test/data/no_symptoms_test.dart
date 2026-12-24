import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:regula/data/database_failure.dart';
import 'package:regula/data/regula_database.dart';
import 'package:regula/domain/custom_labels.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/label_catalog.dart';
import 'package:regula/domain/records.dart';

import 'support.dart';

void main() {
  late RegulaDatabase database;
  late DayLabel cramps;
  late DayLabel stress;
  late File file;
  final day = Day(2026, 12, 23);

  setUp(() async {
    file = tempDatabaseFile();
    database = await RegulaDatabase.open(file, testKey());
    addTearDown(() => database.close());
    await database.setUpLabels({});
    final ids = {for (final l in await database.readLabels()) l.key: l.id};
    cramps = DayLabel(
      day: day,
      labelId: ids[BuiltInLabel.cramps.name]!,
      severity: 1,
    );
    stress = DayLabel(day: day, labelId: ids[BuiltInLabel.stress.name]!);
  });

  Future<List<Object?>> stored() async => [
    for (final row
        in await database
            .customSelect('SELECT no_symptoms FROM day_logs ORDER BY day')
            .get())
      row.data['no_symptoms'],
  ];

  Future<DayLog?> read(Day day) async => (await database.readMonth(
    day.year,
    day.month,
  )).dayLogs.where((log) => log.day == day).firstOrNull;

  test('chosen and untouched are different in the database', () async {
    await database.saveDayLog(DayLog(day: day, mood: 3, noSymptoms: true));
    await database.saveDayLog(DayLog(day: day.addDays(1), mood: 3));
    expect(await stored(), [1, null]);
    expect((await read(day))!.noSymptoms, isTrue);
    expect((await read(day.addDays(1)))!.noSymptoms, isNull);
  });

  test('the choice alone is a record, taking it back removes it', () async {
    await database.saveDayLog(DayLog(day: day, noSymptoms: true));
    expect(await stored(), [1]);
    expect(await database.hasRecords(), isTrue);
    await database.saveDayLog(
      (await read(day))!.copyWith(noSymptoms: () => null),
    );
    expect(await stored(), isEmpty);
  });

  test('saving a day as it was read changes nothing', () async {
    await database.saveDayLog(DayLog(day: day, mood: 3, noSymptoms: true));
    await database.saveDayLog(DayLog(day: day.addDays(1), mood: 3));
    for (final d in [day, day.addDays(1)]) {
      await database.saveDayLog((await read(d))!);
      await database.saveDayLog((await read(d))!.copyWith());
    }
    expect(await stored(), [1, null]);
  });

  test('it stays when other values of the day change', () async {
    await database.saveDayLog(
      DayLog(day: day, bleeding: Bleeding.medium, noSymptoms: true),
    );
    await database.saveDayLog((await read(day))!.copyWith(pain: () => 2));
    expect(await stored(), [1]);
    // Clears the bleeding of the day.
    final period = (await database.readPeriods()).single;
    await database.deletePeriod(period.id, confirmed: true);
    final log = (await read(day))!;
    expect(log.bleeding, isNull);
    expect(log.noSymptoms, isTrue);
  });

  test('it stays when the diary is closed and opened again', () async {
    await database.saveDayLog(DayLog(day: day, noSymptoms: true));
    await database.saveDayLog(DayLog(day: day.addDays(1), pain: 0));
    await database.close();
    database = await RegulaDatabase.open(file, testKey());
    expect(await stored(), [1, null]);
  });

  group('with a label on the same day', () {
    test('a symptom takes it away, and removing it does not bring it back, '
        'the other values stay', () async {
      await database.saveDayLog(DayLog(day: day, mood: 3, noSymptoms: true));
      await database.saveDayLabel(cramps);
      expect(await stored(), [null]);
      await database.removeDayLabel(day, cramps.labelId);
      final log = (await read(day))!;
      expect(log.noSymptoms, isNull);
      expect(log.mood, 3);
    });

    test('a day log that held nothing else is gone', () async {
      await database.saveDayLog(DayLog(day: day, noSymptoms: true));
      await database.saveDayLabel(cramps);
      expect(await stored(), isEmpty);
      expect(await database.readDayLabels(day), hasLength(1));
    });

    test('a label of the user counts as a symptom', () async {
      final added = await database.insertCustomLabel(
        'a label',
        LabelKind.presence,
        maxCustom: null,
        reservedNames: const [],
      );
      await database.saveDayLog(DayLog(day: day, mood: 3, noSymptoms: true));
      final id = (added as CustomLabelSaved).label.id;
      await database.saveDayLabel(DayLabel(day: day, labelId: id));
      expect(await stored(), [null]);
    });

    test('a trigger is no symptom, both stay', () async {
      await database.saveDayLog(DayLog(day: day, noSymptoms: true));
      await database.saveDayLabel(stress);
      expect(await stored(), [1]);
      await database.saveDayLog((await read(day))!.copyWith(mood: () => 2));
      expect(await stored(), [1]);
    });

    test('an old copy of the day cannot bring it back', () async {
      await database.saveDayLog(DayLog(day: day, noSymptoms: true));
      final old = (await read(day))!;
      await database.saveDayLabel(cramps);
      await database.saveDayLog(old.copyWith(bleeding: () => Bleeding.light));
      final log = (await read(day))!;
      expect(log.noSymptoms, isNull);
      expect(log.bleeding, Bleeding.light);
      expect(await database.readDayLabels(day), hasLength(1));
    });

    test('labels of other days do not matter', () async {
      await database.saveDayLabel(cramps);
      await database.saveDayLog(DayLog(day: day.addDays(1), noSymptoms: true));
      await database.saveDayLog(DayLog(day: day.addDays(-1), noSymptoms: true));
      expect(await stored(), [1, 1]);
    });

    test('a label that is refused changes nothing', () async {
      await database.saveDayLog(DayLog(day: day, noSymptoms: true));
      await expectLater(
        database.saveDayLabel(DayLabel(day: day, labelId: cramps.labelId)),
        throwsFailure(DatabaseFailureKind.invalidInput),
      );
      expect(await stored(), [1]);
    });
  });

  test('the table refuses "false"', () async {
    await expectLater(
      database.customStatement(
        "INSERT INTO day_logs (day, no_symptoms) VALUES ('2026-12-23', 0)",
      ),
      throwsFailure(DatabaseFailureKind.operation),
    );
  });
}
