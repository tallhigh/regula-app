import 'dart:math';

import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:regula/data/database_failure.dart';
import 'package:regula/data/day_edits.dart';
import 'package:regula/data/regula_database.dart';
import 'package:regula/domain/custom_labels.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/label_catalog.dart';
import 'package:regula/domain/period_rules.dart';
import 'package:regula/domain/records.dart';
import 'package:regula/features/log/log_changes.dart';
import 'package:regula/features/log/log_data.dart';
import 'package:regula/features/period/period_changes.dart';

import 'support.dart';

/// The time of the last change of a day decides which record a merge keeps.
Future<bool> _yes(ConfirmationNeeded needed) async => true;

void main() {
  late RegulaDatabase database;
  final day = Day(2028, 2, 29);

  setUp(() async {
    database = RegulaDatabase.withExecutor(NativeDatabase.memory());
    addTearDown(database.close);
    await database.setUpLabels({});
  });

  Future<Map<Day, int>> edits() async =>
      (await database.readContent()).editedAt;

  /// Makes every stored time old, so that the next change shows.
  Future<void> age() =>
      database.customStatement('UPDATE day_edits SET edited_at = 1000');

  Future<void> expectChanged(Set<Day> days) async {
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final stored = await edits();
    expect({
      for (final MapEntry(:key, :value) in stored.entries)
        if (value != 1000) key,
    }, days);
    for (final changed in days) {
      expect(stored[changed], closeTo(now, 5));
    }
    await age();
  }

  Future<int> custom() async {
    final result = await database.insertCustomLabel(
      'a',
      LabelKind.presence,
      maxCustom: null,
      reservedNames: const [],
    );
    return (result as CustomLabelSaved).label.id;
  }

  test('every kind of record keeps the time of its day', () async {
    expect(await edits(), isEmpty);
    await database.saveDayLog(DayLog(day: day, pain: 0));
    await database.saveDayLog(DayLog(day: day.addDays(9), pain: 0));
    await expectChanged({day, day.addDays(9)});

    await database.saveDayLog(DayLog(day: day, pain: 1));
    await expectChanged({day});

    final label = await custom();
    await database.saveDayLabel(DayLabel(day: day, labelId: label));
    await expectChanged({day});
    await database.saveDayLabel(DayLabel(day: day, labelId: label));
    await expectChanged({});
    await database.removeDayLabel(day, label);
    await expectChanged({day});

    await database.addPeriod(day.addDays(20), day.addDays(21));
    await expectChanged({day.addDays(20), day.addDays(21)});

    final medication = await database
        .into(database.medications)
        .insert(
          MedicationsCompanion.insert(
            name: 'm',
            kind: MedicationKind.supplement,
          ),
        );
    final log = await database
        .into(database.medicationLogs)
        .insert(
          MedicationLogsCompanion.insert(day: day, medicationId: medication),
        );
    await expectChanged({day});
    // Moving a log changes both days.
    await (database.update(database.medicationLogs)
          ..where((t) => t.id.equals(log)))
        .write(MedicationLogsCompanion(day: Value(day.addDays(9))));
    await expectChanged({day, day.addDays(9)});
  });

  test('a day without a record leaves no trace', () async {
    final label = await custom();
    await database.saveDayLog(DayLog(day: day, pain: 0));
    await database.saveDayLabel(DayLabel(day: day, labelId: label));
    await database.saveDayLog(DayLog(day: day));
    expect((await edits()).keys, [day]);
    await database.deleteCustomLabel(label, recordedDays: 1);
    expect(await edits(), isEmpty);

    final added = await database.addPeriod(day, day.addDays(3));
    expect(await edits(), hasLength(4));
    await database.deletePeriod((added as PeriodsSaved).periods.single.id);
    expect(await edits(), isEmpty);
  });

  group('a day whose content stays keeps its time', () {
    late Period period;
    setUp(() async {
      final added = await database.addPeriod(day, day.addDays(3));
      period = (added as PeriodsSaved).periods.single;
      await database.saveDayLog(DayLog(day: day.addDays(1), note: 'n'));
      await edits();
      await age();
    });

    test('when a period gets longer or shorter', () async {
      await database.editPeriod(period.id, day, day.addDays(4));
      await expectChanged({day.addDays(4)});
      await database.editPeriod(period.id, day.addDays(-1), day.addDays(4));
      await expectChanged({day.addDays(-1)});
      await database.editPeriod(period.id, day, day.addDays(3));
      await expectChanged({});
    });

    test('when a period is entered inside or over it', () async {
      await database.addPeriod(day.addDays(1), day.addDays(2));
      await expectChanged({});
      await database.addPeriod(day.addDays(-1), day.addDays(4));
      await expectChanged({day.addDays(-1), day.addDays(4)});
    });

    test('when it is saved again as it is', () async {
      await database.saveDayLog(DayLog(day: day.addDays(1), note: 'n'));
      await database.savePeriodDetails(
        period.id,
        note: 'x',
        excludedFromPrediction: true,
      );
      await expectChanged({});
    });

    test('when the calendar takes a change back', () async {
      final undo = (await PeriodUndo.delete(database, period.id, agree: _yes))!;
      await undo.restore(database);
      expect(await edits(), {for (var i = 0; i < 4; i++) day.addDays(i): 1000});
    });

    test('but not once a backup has read the change', () async {
      final undo = (await PeriodUndo.delete(database, period.id, agree: _yes))!;
      await edits();
      await undo.restore(database);
      final now = await edits();
      expect(now[day], greaterThan(1000));
    });
  });

  test('a change of the label list is no change of a day', () async {
    final label = await custom();
    await database.saveDayLog(DayLog(day: day, pain: 1));
    await database.saveDayLabel(DayLabel(day: day, labelId: label));
    await database.saveDayLabel(DayLabel(day: day.addDays(1), labelId: label));
    await edits();
    await age();
    await database.updateCustomLabelName(label, 'b', reservedNames: const []);
    await database.setLabelEnabled(label, enabled: false);
    await database.arrangeLabels([label]);
    await database.deleteCustomLabel(label, recordedDays: 2);
    // The second day has nothing left.
    expect(await edits(), {day: 1000});
  });

  test('a trigger that becomes a symptom does not change the time', () async {
    final cramps = (await database.readLabels()).firstWhere(
      (label) => label.key == BuiltInLabel.cramps.name,
    );
    await database.customStatement(
      "UPDATE labels SET \"group\" = 'trigger' WHERE id = ${cramps.id}",
    );
    await database.saveDayLog(DayLog(day: day, noSymptoms: true, mood: 3));
    await database.saveDayLabel(
      DayLabel(day: day, labelId: cramps.id, severity: 1),
    );
    await edits();
    await age();
    await database.updateLabelCatalog();
    final content = await database.readContent();
    expect(content.dayLogs.single.noSymptoms, isNull);
    expect(content.editedAt, {day: 1000});
  });

  test('a new time is after the old one, whatever the clock says', () async {
    await database.saveDayLog(DayLog(day: day, pain: 0));
    for (final (pain, stored, expected) in [
      (1, 4000000000, 4000000001),
      (2, 253402300799, 253402300799),
    ]) {
      await database.customStatement(
        'UPDATE day_edits SET edited_at = $stored',
      );
      await edits();
      await database.saveDayLog(DayLog(day: day, pain: pain));
      expect(await edits(), {day: expected});
    }
  });

  test('the note is part of the day, and an empty one is not none', () async {
    DayLog noted(String? note) => DayLog(day: day, pain: 0, note: note);
    await database.saveDayLog(noted(null));
    for (final note in ['', 'a', 'A', 'a\u0000b', 'a\u0000c', null, '', null]) {
      await edits();
      await age();
      await database.saveDayLog(noted(note));
      await expectChanged({day});
      await database.saveDayLog(noted(note));
      await expectChanged({});
    }
  });

  test('zero, false and not recorded are different everywhere', () async {
    final label = (await database.readLabels()).firstWhere(
      (label) => label.kind == LabelKind.severityAndDuration,
    );
    DayLog log({int? pain, int? sleep, Bleeding? bleeding, bool? none}) =>
        DayLog(
          day: day,
          mood: 3,
          pain: pain,
          sleepMinutes: sleep,
          bleeding: bleeding,
          noSymptoms: none,
        );
    DayLabel record(int? minutes) => DayLabel(
      day: day,
      labelId: label.id,
      severity: 1,
      durationMinutes: minutes,
    );
    await database.saveDayLog(log());
    for (final write in [
      () => database.saveDayLog(log(pain: 0)),
      () => database.saveDayLog(log(sleep: 0)),
      () => database.saveDayLog(log(bleeding: Bleeding.none)),
      () => database.saveDayLog(log(none: true)),
      () => database.saveDayLog(log()),
      () => database.saveDayLabel(record(null)),
      () => database.saveDayLabel(record(0)),
      () => database.saveDayLabel(record(null)),
    ]) {
      await edits();
      await age();
      await write();
      await expectChanged({day});
    }
  });

  group('the record screen', () {
    late StoredDay stored;
    Future<void> save(LogForm form) async {
      final needed = await saveLogChanges(
        database,
        day,
        LogChanges.between(stored, form),
        inBetween: false,
        confirmed: true,
      );
      expect(needed, isNull);
      stored = await readStoredDay(database, day);
    }

    setUp(() async {
      await database.saveDayLog(DayLog(day: day, pain: 1, note: 'n'));
      await database.addMedicationLog(
        day,
        name: 'm',
        dose: null,
        kind: MedicationKind.medication,
        minuteOfDay: null,
      );
      stored = await readStoredDay(database, day);
      await edits();
      await age();
    });

    test('gives a changed day a new time', () async {
      await save(
        stored.form.copyWith(log: stored.form.log.copyWith(pain: () => 2)),
      );
      await expectChanged({day});
      await save(stored.form.copyWith(medications: const []));
      await expectChanged({day});
    });

    test('gives none without a change', () async {
      await save(stored.form);
      await expectChanged({});
    });

    test('gives none for a draft', () async {
      await database.writeLogDraft(day, 'draft');
      await database.writeLogDraft(day.addDays(1), 'draft');
      await expectChanged({});
      await database.writeLogDraft(day, null);
      await expectChanged({});
    });

    test('gives one for each change of a medication', () async {
      final log = (await database.readDayMedications(day)).single.log.id;
      await database.setMedicationLogTime(log, 0);
      await expectChanged({day});
      await database.setMedicationLogTime(log, 0);
      await expectChanged({});
      await database.addMedicationLog(
        day.addDays(1),
        name: 'm',
        dose: null,
        kind: MedicationKind.medication,
        minuteOfDay: 5,
      );
      await expectChanged({day.addDays(1)});
      await database.removeMedicationLog(log);
      await expectChanged({day});
    });
  });

  test('the diary refuses to write to a day outside a transaction', () async {
    final file = tempDatabaseFile();
    final diary = await RegulaDatabase.open(file, testKey());
    addTearDown(diary.close);
    await diary.setUpLabels({});
    await diary.saveDayLog(DayLog(day: day, pain: 0));
    await diary.addPeriod(day.addDays(9), day.addDays(9));
    final refused = throwsFailure(DatabaseFailureKind.operation);
    final log = DayLogsCompanion.insert(day: day.addDays(1));
    final label = (await diary.readLabels()).first.id;
    for (final write in <Future<Object?> Function()>[
      () => diary.into(diary.dayLogs).insert(log),
      () => diary.into(diary.dayLogs).insertReturning(log),
      () => diary
          .into(diary.dayLabels)
          .insert(DayLabelsCompanion.insert(day: day, labelId: label)),
      () => diary
          .into(diary.medicationLogs)
          .insert(MedicationLogsCompanion.insert(day: day, medicationId: 1)),
      () => diary
          .update(diary.dayLogs)
          .write(const DayLogsCompanion(pain: Value(5))),
      () => diary.delete(diary.dayLogs).go(),
      () => diary.delete(diary.periodDays).go(),
      () => diary.delete(diary.periodEntries).go(),
      () => diary.customStatement('DELETE FROM day_logs'),
    ]) {
      await expectLater(write(), refused);
    }
    final content = await diary.readContent();
    expect(content.dayLogs.single.pain, 0);
    expect(content.periodDays, hasLength(1));
    expect(content.editedAt.keys, {day, day.addDays(9)});

    // A batch gets the transaction by itself.
    final next = DayLogsCompanion.insert(day: day.addDays(2));
    await diary.transaction(() => diary.into(diary.dayLogs).insert(log));
    await diary.batch((batch) => batch.insert(diary.dayLogs, next));
    final edited = await diary.select(diary.dayEdits).get();
    expect([
      for (final edit in edited) edit.day,
    ], containsAll([log.day.value, next.day.value]));
  });

  test('the guard sees the target of a statement', () {
    for (final statement in [
      'DELETE FROM day_logs',
      ' \n-- a note\n/* and\nanother */ delete from "day_logs"',
      'DELETE /* x */ FROM main.period_days WHERE 1',
      'INSERT OR REPLACE INTO "main"."day_labels" VALUES (1)',
      'REPLACE INTO day_logs VALUES (1)',
      'UPDATE period_entries SET "end" = 1',
      'UPDATE OR IGNORE medication_logs SET day = 1',
      'WITH x AS (SELECT 1) DELETE FROM day_logs',
      'WITH x AS (SELECT 1) INSERT INTO day_logs SELECT * FROM x',
    ]) {
      expect(DayWriteGuard.writesDay(statement), isTrue, reason: statement);
    }
    for (final statement in [
      'SELECT * FROM day_logs',
      '-- DELETE FROM day_logs\nSELECT 1',
      'WITH x AS (SELECT * FROM day_logs) SELECT * FROM x JOIN day_labels',
      'INSERT INTO noted SELECT day FROM day_logs',
      'DELETE FROM settings WHERE EXISTS (SELECT 1 FROM day_logs)',
      'UPDATE day_logs_copy SET day = 1',
    ]) {
      expect(DayWriteGuard.writesDay(statement), isFalse, reason: statement);
    }
  });

  test('only the outermost transaction sets the time, once', () async {
    await database.saveDayLog(DayLog(day: day, pain: 1));
    await edits();
    // In the future, so that every new time is exactly one second later.
    const future = 9000000000;
    await database.customStatement('UPDATE day_edits SET edited_at = $future');
    await database.transaction(() async {
      for (final pain in [2, 3, 4]) {
        await database.transaction(
          () => database.saveDayLog(DayLog(day: day, pain: pain)),
        );
        final row = await database
            .customSelect('SELECT edited_at FROM day_edits')
            .getSingle();
        expect(row.read<int>('edited_at'), future);
      }
    });
    expect((await edits()).values, [future + 1]);
  });

  test('a change that fails leaves the time', () async {
    await database.saveDayLog(DayLog(day: day, pain: 0));
    await edits();
    await age();
    await expectLater(
      database.transaction(() async {
        await database.saveDayLog(DayLog(day: day, pain: 1));
        throw StateError('no');
      }),
      throwsStateError,
    );
    await expectChanged({});
  });

  test('random actions: only a changed day gets a new time', () async {
    final random = Random(27);
    Future<Map<Day, String>> contents() async {
      final parts = <Day, List<String>>{};
      void add(Day day, String part) => (parts[day] ??= []).add(part);
      for (final log in await database.select(database.dayLogs).get()) {
        add(
          log.day,
          'log ${log.bleeding} ${log.notPeriod} ${log.pain} ${log.mood} '
          '${log.sleepMinutes} ${log.noSymptoms} ${log.note}',
        );
      }
      for (final r in await database.select(database.dayLabels).get()) {
        add(r.day, 'label ${r.labelId} ${r.severity} ${r.durationMinutes}');
      }
      for (final r in await database.select(database.medicationLogs).get()) {
        add(r.day, 'medication ${r.medicationId} ${r.minuteOfDay}');
      }
      for (final r in await database.select(database.periodDays).get()) {
        add(r.day, 'mark');
      }
      return {
        for (final MapEntry(:key, :value) in parts.entries)
          key: (value..sort()).join(';'),
      };
    }

    Future<Map<Day, int>> times() async => {
      for (final row in await database.select(database.dayEdits).get())
        row.day: row.editedAt,
    };

    final labels = await database.readLabels();
    final medication = await database
        .into(database.medications)
        .insert(
          MedicationsCompanion.insert(
            name: 'm',
            kind: MedicationKind.medication,
          ),
        );
    var (kept, changed) = (0, 0);
    PeriodUndo? undo;

    Future<void> act() async {
      final some = day.addDays(random.nextInt(25));
      final periods = await database.readPeriods();
      final period = periods.isEmpty
          ? null
          : periods[random.nextInt(periods.length)];
      switch (random.nextInt(10)) {
        case 0:
          await database.addPeriod(
            some,
            some.addDays(random.nextInt(6)),
            confirmed: true,
          );
        case 1 || 2 when period != null:
          final start = period.start.addDays(random.nextInt(3) - 1);
          await database.editPeriod(
            period.id,
            start,
            start.addDays(random.nextInt(7)),
            confirmed: true,
          );
        case 3 when period != null:
          undo = (await PeriodUndo.delete(database, period.id, agree: _yes))!;
        case 4 when undo != null:
          await undo!.restore(database);
        case 5:
          final label = labels[random.nextInt(2) == 0 ? 0 : labels.length - 1];
          await database.saveDayLabel(
            DayLabel(
              day: some,
              labelId: label.id,
              severity: label.kind == LabelKind.severity ? 1 : null,
            ),
          );
        case 6:
          await database.removeDayLabel(some, labels.first.id);
        case 7:
          await database.transaction(
            () => random.nextBool()
                ? (database.delete(
                    database.medicationLogs,
                  )..where((t) => t.day.equalsValue(some))).go()
                : database
                      .into(database.medicationLogs)
                      .insert(
                        MedicationLogsCompanion.insert(
                          day: some,
                          medicationId: medication,
                        ),
                      ),
          );
        default:
          await database.saveDayLog(
            DayLog(
              day: some,
              bleeding: [null, ...Bleeding.values][random.nextInt(6)],
              notPeriod: random.nextInt(4) == 0,
              pain: random.nextBool() ? 0 : null,
              noSymptoms: random.nextInt(4) == 0 ? true : null,
            ),
            confirmed: true,
          );
      }
    }

    for (var round = 0; round < 60; round++) {
      await database.readContent();
      await database.customStatement(
        'UPDATE day_edits SET edited_at = 1000 + rowid',
      );
      final (startContent, startTimes) = (await contents(), await times());
      expect(startTimes.keys.toSet(), startContent.keys.toSet());
      for (var i = 0; i < 8; i++) {
        final (before, timesBefore) = (await contents(), await times());
        await act();
        final (after, timesAfter) = (await contents(), await times());
        expect(timesAfter.keys.toSet(), after.keys.toSet());
        for (final day in after.keys) {
          if (before[day] == after[day]) {
            expect(timesAfter[day], timesBefore[day]);
          }
        }
      }
      final (endContent, endTimes) = (await contents(), await times());
      for (final MapEntry(key: day, value: content) in endContent.entries) {
        final start = startTimes[day];
        if (content == startContent[day]) {
          expect(endTimes[day], start);
          kept++;
        } else {
          expect(endTimes[day], greaterThan(start ?? 1000000));
          changed++;
        }
      }
    }
    expect(kept, greaterThan(200));
    expect(changed, greaterThan(200));
  });
}
