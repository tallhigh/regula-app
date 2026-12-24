import 'dart:convert';

import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:regula/data/regula_database.dart';
import 'package:regula/domain/label_catalog.dart';
import 'package:regula/domain/period_rules.dart';
import 'package:regula/domain/records.dart';
import 'package:regula/features/log/log_changes.dart';
import 'package:regula/features/log/log_data.dart';

import 'support.dart';

const _heavy = LogChanges(values: {LogField.bleeding: 'heavy'});

void main() {
  late LogDiary diary;

  setUp(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    diary = LogDiary(encryptedFile());
  });
  tearDown(() => diary.close());

  Future<StoredDay> stored() => readStoredDay(diary, designDay);

  group('whether bleeding is asked about', () {
    test('only if it is no part of a period', () async {
      expect(await startsPeriod(diary, designDay, _heavy), isTrue);
      final before = designDay.addDays(-1);
      await diary.addPeriod(before.addDays(-2), before);
      expect(await startsPeriod(diary, designDay, _heavy), isFalse);
    });

    test('not if the level is the stored one', () async {
      // The period rules always make a period of it. Only a diary that was
      // not written by them can hold such a day, and it must not ask either.
      await diary
          .into(diary.dayLogs)
          .insert(
            DayLogsCompanion.insert(
              day: designDay,
              bleeding: const Value(Bleeding.heavy),
            ),
          );
      expect(await diary.readPeriods(), isEmpty);
      expect(await startsPeriod(diary, designDay, _heavy), isFalse);
      const pain = LogChanges(values: {LogField.pain: 1});
      expect(await startsPeriod(diary, designDay, pain), isFalse);
      const medium = LogChanges(values: {LogField.bleeding: 'medium'});
      expect(await startsPeriod(diary, designDay, medium), isTrue);
    });
  });

  group('a draft about a recorded medication', () {
    late int id;
    late String removal;
    late String time;

    Future<void> add(String name) => diary.addMedicationLog(
      designDay,
      name: name,
      dose: null,
      kind: MedicationKind.supplement,
      minuteOfDay: 60,
    );

    setUp(() async {
      await add('a');
      final day = await stored();
      id = day.form.medications.single.logId!;
      removal = LogChanges(removedLogs: {id}).encode(day);
      time = LogChanges(minutes: {id: 90}).encode(day);
    });

    Future<void> expectLost() async {
      final day = await stored();
      for (final draft in [removal, time]) {
        expect(LogChanges.restore(draft, day).isEmpty, isTrue);
      }
    }

    test('fits as long as the record is the same', () async {
      final day = await stored();
      expect(LogChanges.restore(removal, day).removedLogs, {id});
      expect(LogChanges.restore(time, day).minutes, {id: 90});
    });

    test('is lost when the time was changed elsewhere', () async {
      await diary.setMedicationLogTime(id, 75);
      await expectLost();
    });

    test('is lost when the record is gone', () async {
      await diary.removeMedicationLog(id);
      await expectLost();
    });
  });

  test('a draft with another format number is thrown away', () async {
    final day = await stored();
    final draft = const LogChanges(values: {LogField.pain: 4}).encode(day);
    expect(LogChanges.restore(draft, day).values, {LogField.pain: 4});
    final json = jsonDecode(draft) as Map<String, Object?>;
    final format = json['format']! as int;
    for (final other in [format - 1, format + 1, '$format', null]) {
      final text = jsonEncode({...json, 'format': other});
      expect(LogChanges.restore(text, day).isEmpty, isTrue, reason: '$other');
    }
    expect(
      LogChanges.restore(jsonEncode({...json}..remove('format')), day).isEmpty,
      isTrue,
    );
  });

  group('the draft goes together with the saving', () {
    late LogChanges changes;
    late String draft;

    setUp(() async {
      await diary.setUpLabels({TrackingTopic.irregularCycle});
      final cramps = (await diary.readLabels()).firstWhere(
        (label) => label.key == BuiltInLabel.cramps.name,
      );
      changes = LogChanges(
        values: const {LogField.pain: 4},
        labels: {
          cramps.id: DayLabel(day: designDay, labelId: cramps.id, severity: 1),
        },
      );
      draft = changes.encode(await stored());
      await diary.writeLogDraft(designDay, draft);
    });

    Future<ConfirmationNeeded?> save() => saveLogChanges(
      diary,
      designDay,
      changes,
      inBetween: false,
      confirmed: false,
    );

    Future<void> expectNothingSaved() async {
      expect((await stored()).hasRecord, isFalse);
      expect(await diary.readLogDraft(designDay), draft);
    }

    test('it is gone when the day is saved', () async {
      await save();
      expect((await stored()).form.log.pain, 4);
      expect(await diary.readLogDraft(designDay), isNull);
    });

    test('it stays when the saving fails halfway', () async {
      diary.labelsBroken = true;
      await expectLater(save(), throwsA(failure));
      expect(diary.logs, isNotEmpty);
      await expectNothingSaved();
    });

    test('nothing is saved when it cannot be taken away', () async {
      diary.draftsBroken = true;
      await expectLater(save(), throwsA(failure));
      await expectNothingSaved();
    });
  });
}
