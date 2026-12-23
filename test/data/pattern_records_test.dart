import 'package:flutter_test/flutter_test.dart';
import 'package:regula/data/database_failure.dart';
import 'package:regula/data/regula_database.dart';
import 'package:regula/domain/custom_labels.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/records.dart';

import 'support.dart';

void main() {
  late RegulaDatabase database;

  setUp(() async {
    database = await RegulaDatabase.open(tempDatabaseFile(), testKey());
    addTearDown(database.close);
  });

  test('an empty diary', () async {
    final records = await database.readPatternRecords();
    expect(records.periods, isEmpty);
    expect(records.dayLogs, isEmpty);
    expect(records.dayLabels, isEmpty);
    expect(records.medicationLogs, isEmpty);
  });

  test('gives every record, and null stays null', () async {
    final day = Day(2026, 12, 22);
    await database.saveDayLog(
      DayLog(day: day, bleeding: Bleeding.medium, pain: 0, note: 'secret'),
    );
    await database.saveDayLog(
      DayLog(day: day.addDays(1), mood: 4, sleepMinutes: 345),
    );
    final added = await database.insertCustomLabel(
      'a label',
      LabelKind.severity,
      maxCustom: null,
      reservedNames: const [],
    );
    final label = (added as CustomLabelSaved).label;
    await database.saveDayLabel(
      DayLabel(day: day, labelId: label.id, severity: 2),
    );
    final medication = await database
        .into(database.medications)
        .insert(
          MedicationsCompanion.insert(
            name: 'a medication',
            kind: MedicationKind.supplement,
          ),
        );
    await database
        .into(database.medicationLogs)
        .insert(
          MedicationLogsCompanion.insert(day: day, medicationId: medication),
        );

    final records = await database.readPatternRecords();
    expect(records.periods.single.start, day);
    final logs = [...records.dayLogs]..sort((a, b) => a.day.compareTo(b.day));
    expect(logs.map((l) => l.day), [day, day.addDays(1)]);
    expect(logs.map((l) => l.pain), [0, null]);
    expect(logs.map((l) => l.mood), [null, 4]);
    expect(logs.map((l) => l.sleepMinutes), [null, 345]);
    expect(logs.map((l) => l.note), [null, null]);
    expect(records.labels.single.id, label.id);
    expect(records.dayLabels.single.severity, 2);
    expect(records.medications.single.id, medication);
    expect(records.medicationLogs.single.day, day);
  });

  test('only DatabaseFailure leaves', () async {
    await database.close();
    await expectLater(
      database.readPatternRecords(),
      throwsFailure(DatabaseFailureKind.operation),
    );
  });
}
