import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:regula/data/database_failure.dart';
import 'package:regula/data/regula_database.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/records.dart';

import 'support.dart';

/// Without waiting it was lost 5 to 39 times in these. They take a second.
const _closings = 300;

void main() {
  late RegulaDatabase diary;
  final day = Day(2026, 12, 22);

  setUp(() async {
    diary = await RegulaDatabase.open(tempDatabaseFile(), testKey());
  });
  tearDown(() => diary.close());

  Future<void> add(Day day, String name, {String? dose, int? minute}) =>
      diary.addMedicationLog(
        day,
        name: name,
        dose: dose,
        kind: MedicationKind.medication,
        minuteOfDay: minute,
      );

  Future<List<(String, int?)>> onDay() async => [
    for (final (:log, :medication) in await diary.readDayMedications(day))
      (medication.name, log.minuteOfDay),
  ];

  test('a day by time, those without a time last', () async {
    await add(day, 'a');
    await add(day, 'b', minute: 600);
    await add(day, 'c', minute: 0);
    await add(day.addDays(1), 'd', minute: 1);
    expect(await onDay(), [('c', 0), ('b', 600), ('a', null)]);
  });

  test('the same name with the same dose is one medication', () async {
    await add(day, 'a', dose: '1');
    await add(day.addDays(-1), 'a', dose: '1');
    await add(day.addDays(-2), 'a', dose: '2');
    await add(day.addDays(-3), 'a');
    await add(day.addDays(-4), 'a');
    final used = await diary.readUsedMedications();
    expect(
      [for (final u in used) (u.medication.dose, u.lastDay)],
      [('1', day), ('2', day.addDays(-2)), (null, day.addDays(-3))],
    );
  });

  test('time and removal, the last record takes the medication', () async {
    await add(day, 'a', minute: 5);
    await add(day.addDays(-1), 'a');
    final id = (await diary.readDayMedications(day)).single.log.id;
    await diary.setMedicationLogTime(id, null);
    expect(await onDay(), [('a', null)]);
    await diary.removeMedicationLog(id);
    expect(await onDay(), isEmpty);
    expect(await diary.readUsedMedications(), hasLength(1));
    final last = (await diary.readDayMedications(day.addDays(-1))).single;
    await diary.removeMedicationLog(last.log.id);
    expect(await diary.select(diary.medications).get(), isEmpty);
    await diary.removeMedicationLog(last.log.id);
  });

  test('a blank name fails and leaves nothing', () async {
    await expectLater(
      add(day, ' '),
      throwsFailure(DatabaseFailureKind.invalidInput),
    );
    expect(await diary.select(diary.medications).get(), isEmpty);
  });

  test('a draft belongs to one day and is no record', () async {
    await diary.writeLogDraft(day, 'x');
    await diary.writeLogDraft(day, 'y');
    expect(await diary.readLogDraft(day), 'y');
    expect(await diary.readLogDraft(day.addDays(1)), isNull);
    expect(await diary.readLastRecordedDay(), isNull);
    await diary.writeLogDraft(day, null);
    expect(await diary.readLogDraft(day), isNull);
  });

  test('a draft written right before closing is kept', () async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final file = tempDatabaseFile();
    for (var i = 0; i < _closings; i++) {
      final first = await RegulaDatabase.open(file, testKey());
      final write = first.writeLogDraft(day, '$i');
      final closed = first.close();
      await expectLater(write, completes);
      await closed;
      final second = await RegulaDatabase.open(file, testKey());
      expect(await second.readLogDraft(day), '$i');
      await second.close();
    }
  });

  test('once closing has begun, a new draft is refused', () async {
    final file = tempDatabaseFile();
    final first = await RegulaDatabase.open(file, testKey());
    await first.writeLogDraft(day, 'before');
    final closed = first.close();
    await expectLater(
      first.writeLogDraft(day, 'after'),
      throwsFailure(DatabaseFailureKind.operation),
    );
    await closed;
    final second = await RegulaDatabase.open(file, testKey());
    addTearDown(second.close);
    expect(await second.readLogDraft(day), 'before');
  });
}
