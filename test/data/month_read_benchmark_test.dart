import 'package:drift/drift.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:regula/data/regula_database.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/records.dart';

import 'support.dart';

/// Ten years of daily records: 3653 day logs, 5 labels and 2 medications a day.
Future<void> fillTenYears(RegulaDatabase database) async {
  final first = Day(2017, 1, 1);
  final days = Day(2027, 1, 1).difference(first);
  await database.batch((batch) {
    for (var id = 1; id <= 5; id++) {
      batch.insert(
        database.labels,
        LabelsCompanion.insert(
          id: Value(id),
          key: Value('label$id'),
          group: 'group',
          kind: LabelKind.severity,
          position: id,
        ),
      );
    }
    for (var id = 1; id <= 2; id++) {
      batch.insert(
        database.medications,
        MedicationsCompanion.insert(
          id: Value(id),
          name: 'medication$id',
          kind: MedicationKind.medication,
        ),
      );
    }
    for (var i = 0; i < days; i++) {
      final day = first.addDays(i);
      final inPeriod = i % 31 < 5;
      batch.insert(
        database.dayLogs,
        DayLogsCompanion.insert(
          day: day,
          bleeding: Value(inPeriod ? Bleeding.medium : Bleeding.none),
          pain: Value(i % 6),
          mood: Value(i % 5 + 1),
          sleepMinutes: Value(400 + i % 90),
          note: Value('note for one day ' * 6),
        ),
      );
      if (i % 31 == 0) {
        batch.insert(
          database.periods,
          PeriodsCompanion.insert(start: day, end: day.addDays(4)),
        );
      }
      for (var id = 1; id <= 5; id++) {
        batch.insert(
          database.dayLabels,
          DayLabelsCompanion.insert(
            day: day,
            labelId: id,
            severity: Value(i % 3 + 1),
          ),
        );
      }
      for (var id = 1; id <= 2; id++) {
        batch.insert(
          database.medicationLogs,
          MedicationLogsCompanion.insert(
            day: day,
            medicationId: id,
            minuteOfDay: Value(500 + i % 60),
          ),
        );
      }
    }
  });
}

void main() {
  test('one month out of ten years is read in under 50 ms', () async {
    final file = tempDatabaseFile();
    final filling = await RegulaDatabase.open(file, testKey());
    await fillTenYears(filling);
    await filling.close();

    // A new connection, so the first read finds an empty page cache.
    final database = await RegulaDatabase.open(file, testKey());
    addTearDown(database.close);
    final times = <int>[];
    for (var year = 2017; year < 2027; year++) {
      for (var month = 1; month <= 12; month++) {
        final watch = Stopwatch()..start();
        final records = await database.readMonth(year, month);
        times.add(watch.elapsedMicroseconds);
        expect(records.dayLabels, hasLength(records.dayLogs.length * 5));
        expect(records.medicationLogs, hasLength(records.dayLogs.length * 2));
        expect(records.dayLogs.length, greaterThanOrEqualTo(28));
      }
    }
    final firstRead = times.first;
    times.sort();

    final save = Stopwatch()..start();
    await database.saveDayLog(
      DayLog(day: Day(2026, 12, 23), bleeding: Bleeding.light),
    );
    save.stop();

    printOnFailure('times in microseconds: $times');
    report(
      'file ${file.lengthSync() ~/ 1024} KiB, first read $firstRead us, '
      'median ${times[60]} us, slowest ${times.last} us, '
      'one bleeding save ${save.elapsedMicroseconds} us',
    );
    expect(times.last, lessThan(50000));
  });

  test('all periods of ten years are read in under 50 ms', () async {
    final file = tempDatabaseFile();
    final filling = await RegulaDatabase.open(file, testKey());
    await fillTenYears(filling);
    await filling.close();

    final times = <int>[];
    for (var i = 0; i < 10; i++) {
      // A new connection each time, so every read finds an empty page cache.
      final database = await RegulaDatabase.open(file, testKey());
      final watch = Stopwatch()..start();
      final periods = await database.readPeriods();
      times.add(watch.elapsedMicroseconds);
      await database.close();
      expect(periods, hasLength(118));
      expect(periods.first.start, Day(2017, 1, 1));
      expect(periods.last.start, Day(2017, 1, 1).addDays(117 * 31));
    }
    times.sort();
    report(
      'file ${file.lengthSync() ~/ 1024} KiB, all periods: '
      'median ${times[5]} us, slowest ${times.last} us',
    );
    expect(times.last, lessThan(50000));
  });
}

/// Shows the measurement in the test output. It holds no user data.
// ignore: avoid_print
void report(String message) => print(message);
