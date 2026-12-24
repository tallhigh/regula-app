import 'dart:async';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:regula/data/database_failure.dart';
import 'package:regula/data/regula_database.dart';
import 'package:regula/domain/custom_labels.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/records.dart';

import 'support.dart';

/// Keeps every row that the database gives back, and can pause after a query.
class _Rows extends QueryInterceptor {
  final rows = <Map<String, Object?>>[];
  Future<void> Function()? afterSelect;

  @override
  Future<List<Map<String, Object?>>> runSelect(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) async {
    final result = await executor.runSelect(statement, args);
    rows.addAll(result);
    await afterSelect?.call();
    return result;
  }
}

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
      DayLog(day: day.addDays(1), mood: 4, sleepMinutes: 345, noSymptoms: true),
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
    await database.transaction(
      () => database
          .into(database.medicationLogs)
          .insert(
            MedicationLogsCompanion.insert(day: day, medicationId: medication),
          ),
    );

    final records = await database.readPatternRecords();
    expect(records.periods.single.start, day);
    final logs = [...records.dayLogs]..sort((a, b) => a.day.compareTo(b.day));
    expect(logs.map((l) => l.day), [day, day.addDays(1)]);
    expect(logs.map((l) => l.pain), [0, null]);
    expect(logs.map((l) => l.mood), [null, 4]);
    expect(logs.map((l) => l.sleepMinutes), [null, 345]);
    expect(logs.map((l) => l.noSymptoms), [null, true]);
    expect(logs.map((l) => l.note), [null, null]);
    expect(records.labels.single.id, label.id);
    expect(records.labels.single.group, 'custom');
    expect(records.dayLabels.single.severity, 2);
    expect(records.medications.single.id, medication);
    expect(records.medicationLogs.single.day, day);
  });

  test('no text the user wrote is read', () async {
    await database.close();
    final watcher = _Rows();
    final file = tempDatabaseFile();
    file.parent.createSync(recursive: true);
    final watched = RegulaDatabase.withExecutor(
      RegulaDatabase.encryptedExecutor(file, testKey()).interceptWith(watcher),
    );
    addTearDown(watched.close);
    final day = Day(2026, 12, 22);
    await watched.saveDayLog(
      DayLog(day: day, bleeding: Bleeding.medium, pain: 2, note: 'ZZ day note'),
    );
    await watched.savePeriodDetails(
      (await watched.readPeriods()).single.id,
      note: 'ZZ period note',
      excludedFromPrediction: false,
    );
    await watched.insertCustomLabel(
      'ZZ label',
      LabelKind.severity,
      maxCustom: null,
      reservedNames: const [],
    );
    await watched
        .into(watched.medications)
        .insert(
          MedicationsCompanion.insert(
            name: 'ZZ medication',
            dose: const Value('ZZ dose'),
            kind: MedicationKind.medication,
          ),
        );

    watcher.rows.clear();
    final records = await watched.readPatternRecords();
    expect(records.periods.single.note, isNull);
    expect(records.dayLogs.single.note, isNull);
    expect(records.labels, hasLength(1));
    expect(records.medications, hasLength(1));
    expect(watcher.rows, hasLength(4));
    expect(watcher.rows.join(), isNot(contains('ZZ')));
  });

  test('all lists are from one moment, also while a day is saved', () async {
    await database.close();
    final watcher = _Rows();
    final file = tempDatabaseFile();
    file.parent.createSync(recursive: true);
    final watched = RegulaDatabase.withExecutor(
      RegulaDatabase.encryptedExecutor(file, testKey()).interceptWith(watcher),
    );
    addTearDown(watched.close);
    final medication = await watched
        .into(watched.medications)
        .insert(
          MedicationsCompanion.insert(
            name: 'a medication',
            kind: MedicationKind.medication,
          ),
        );
    final day = Day(2026, 12, 22);

    // Right after the first list is read, a day log and a medication log are
    // saved together. The pause is long enough for that, unless it has to wait.
    Future<void>? saving;
    watcher.afterSelect = () async {
      if (saving != null) return;
      saving = Zone.root.run(
        () => watched.transaction(() async {
          await watched
              .into(watched.dayLogs)
              .insert(DayLogsCompanion.insert(day: day, pain: const Value(1)));
          await watched
              .into(watched.medicationLogs)
              .insert(
                MedicationLogsCompanion.insert(
                  day: day,
                  medicationId: medication,
                ),
              );
        }),
      );
      await Future<void>.delayed(const Duration(milliseconds: 200));
    };
    final during = await watched.readPatternRecords();
    expect(saving, isNotNull);
    expect(during.dayLogs, isEmpty);
    expect(during.medicationLogs, isEmpty);

    await saving;
    final after = await watched.readPatternRecords();
    expect(after.dayLogs, hasLength(1));
    expect(after.medicationLogs, hasLength(1));
  });

  test('only DatabaseFailure leaves', () async {
    await database.close();
    await expectLater(
      database.readPatternRecords(),
      throwsFailure(DatabaseFailureKind.operation),
    );
  });
}
