import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:regula/data/regula_database.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/label_catalog.dart';
import 'package:regula/domain/records.dart';

void main() {
  late RegulaDatabase database;
  setUp(() => database = RegulaDatabase.withExecutor(NativeDatabase.memory()));
  tearDown(() => database.close());

  final day = Day(2026, 12, 9);

  test('nothing in an empty diary, also with its list of labels', () async {
    await database.setUpLabels({TrackingTopic.irregularCycle});
    expect(await database.countRecords(), (periods: 0, days: 0));
  });

  test('a period without a record of its days is only a period', () async {
    await database.addPeriod(day, day.addDays(4));
    expect(await database.countRecords(), (periods: 1, days: 0));
  });

  test('a day counts once, whatever is recorded on it', () async {
    await database.setUpLabels({TrackingTopic.irregularCycle});
    final labels = await database.readLabels();
    Future<void> label(Day day, int index) => database.saveDayLabel(
      DayLabel(day: day, labelId: labels[index].id, severity: 1),
    );
    await database.saveDayLog(DayLog(day: day, pain: 0));
    await label(day, 0);
    await label(day, 1);
    expect(await database.countRecords(), (periods: 0, days: 1));
    // Only a label, then only a medication.
    await label(day.addDays(1), 0);
    expect(await database.countRecords(), (periods: 0, days: 2));
    final medication = await database
        .into(database.medications)
        .insert(
          MedicationsCompanion.insert(
            name: 'name',
            kind: MedicationKind.medication,
          ),
        );
    await database
        .into(database.medicationLogs)
        .insert(
          MedicationLogsCompanion.insert(
            day: day.addDays(2),
            medicationId: medication,
          ),
        );
    expect(await database.countRecords(), (periods: 0, days: 3));
    // A medication on a day that already counts.
    await database
        .into(database.medicationLogs)
        .insert(
          MedicationLogsCompanion.insert(day: day, medicationId: medication),
        );
    expect(await database.countRecords(), (periods: 0, days: 3));
  });
}
