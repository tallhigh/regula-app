import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:regula/data/regula_database.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/label_catalog.dart';
import 'package:regula/domain/records.dart';

import 'month_read_benchmark_test.dart' show fillTenYears, report;
import 'support.dart';

void main() {
  late RegulaDatabase database;
  setUp(() => database = RegulaDatabase.withExecutor(NativeDatabase.memory()));
  tearDown(() => database.close());

  final day = Day(2026, 12, 9);

  Future<void> addLabel(Day day) async => database.saveDayLabel(
    DayLabel(
      day: day,
      labelId: (await database.readLabels()).first.id,
      severity: 1,
    ),
  );

  test('null in an empty diary, also with its list of labels', () async {
    expect(await database.readLastRecordedDay(), isNull);
    await database.setUpLabels({TrackingTopic.irregularCycle});
    expect(await database.readLastRecordedDay(), isNull);
  });

  test('only a day record', () async {
    await database.saveDayLog(DayLog(day: day, pain: 0));
    expect(await database.readLastRecordedDay(), day);
  });

  test('only a label', () async {
    await database.setUpLabels({TrackingTopic.irregularCycle});
    await addLabel(day);
    expect(await database.readLastRecordedDay(), day);
  });

  test('only a period, its last day', () async {
    await database.addPeriod(day.addDays(-4), day);
    expect(await database.readLastRecordedDay(), day);
    await database.deletePeriod((await database.readPeriods()).single.id);
    expect(await database.readLastRecordedDay(), isNull);
  });

  test('only a medication', () async {
    final id = await database
        .into(database.medications)
        .insert(
          MedicationsCompanion.insert(
            name: 'medication',
            kind: MedicationKind.medication,
          ),
        );
    await database
        .into(database.medicationLogs)
        .insert(
          MedicationLogsCompanion.insert(
            day: day,
            medicationId: id,
            minuteOfDay: const Value(480),
          ),
        );
    expect(await database.readLastRecordedDay(), day);
  });

  test('the latest of all kinds, also years ahead', () async {
    await database.setUpLabels({TrackingTopic.irregularCycle});
    await database.addPeriod(day.addDays(-4), day);
    await addLabel(Day(2031, 2, 3));
    await database.saveDayLog(DayLog(day: Day(2030, 10, 9), mood: 3));
    expect(await database.readLastRecordedDay(), Day(2031, 2, 3));
  });

  test('ten years in an encrypted file', () async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final file = await RegulaDatabase.open(tempDatabaseFile(), testKey());
    addTearDown(file.close);
    await fillTenYears(file);
    final times = <int>[];
    for (var i = 0; i < 51; i++) {
      final watch = Stopwatch()..start();
      expect(await file.readLastRecordedDay(), Day(2026, 12, 31));
      times.add(watch.elapsedMicroseconds);
    }
    final first = times.first;
    times.sort();
    report(
      'last recorded day of ten years: first $first us, '
      'median ${times[25]} us, slowest ${times.last} us',
    );
  });
}
