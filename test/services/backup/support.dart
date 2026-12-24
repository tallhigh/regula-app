import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:regula/data/regula_database.dart';
import 'package:regula/domain/custom_labels.dart';
import 'package:regula/domain/cycle.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/label_catalog.dart';
import 'package:regula/domain/prediction.dart';
import 'package:regula/domain/records.dart';
import 'package:regula/services/backup/backup_crypto.dart';
import 'package:regula/services/backup/backup_format.dart';
import 'package:regula/services/backup/backup_service.dart';
import 'package:sodium/sodium_sumo.dart';

/// Weak on purpose, so that the tests are fast. The app refuses it.
const fastKdf = BackupKdf(passes: 1, memoryKiB: 1024);

const fastLimits = BackupLimits(minPasses: 1, minMemoryKiB: 1024);

Future<BackupService> fastService() async => BackupService(
  await SodiumSumoInit.init(),
  kdf: fastKdf,
  limits: fastLimits,
);

/// A new copy each time, because the service clears it.
Uint8List password([String text = 'doğru parola']) => utf8.encode(text);

const noteOfTheDay = 'gizli not: ağrı çoktu 🩸';

QueryExecutor memoryExecutor() => NativeDatabase.memory();

/// An empty diary as the app makes it.
Future<RegulaDatabase> newDiary() async {
  final diary = RegulaDatabase.withExecutor(memoryExecutor());
  addTearDown(diary.close);
  await diary.setUpLabels(const {});
  return diary;
}

/// Every column of every table. Ids are replaced by the place of the row they
/// name, because a restored row gets a new id. Nothing else is left out.
Future<Map<String, List<String>>> dump(RegulaDatabase diary) async {
  Future<List<Map<String, Object?>>> rows(String table, String order) async => [
    for (final row
        in await diary
            .customSelect('SELECT * FROM "$table" ORDER BY $order')
            .get())
      {...row.data},
  ];
  final order = {
    'day_edits': 'day',
    'day_labels': 'day, label_id',
    'day_logs': 'day',
    'labels': 'id',
    'long_cycle_answers': 'start',
    'medication_logs': 'day, id',
    'medications': 'id',
    'period_days': 'day',
    'period_entries': 'start',
    'periods': 'start',
    'settings': 'key',
  };
  final tables = await diary
      .customSelect(
        "SELECT name FROM sqlite_master WHERE type = 'table' "
        "AND name NOT LIKE 'sqlite_%'",
      )
      .get();
  // A new table has to be put into the backup, or left out on purpose.
  expect({for (final row in tables) row.data['name']}, order.keys.toSet());

  final all = {
    for (final MapEntry(:key, :value) in order.entries)
      key: await rows(key, value),
  };
  Map<Object?, int> places(String table) => {
    for (final (i, row) in all[table]!.indexed) row['id']: i,
  };
  final references = {
    ('day_labels', 'label_id'): places('labels'),
    ('medication_logs', 'medication_id'): places('medications'),
    ('period_days', 'entry'): places('period_entries'),
  };
  for (final MapEntry(key: (table, column), value: places)
      in references.entries) {
    for (final row in all[table]!) {
      row[column] = places[row[column]]!;
    }
  }
  return {
    for (final MapEntry(:key, :value) in all.entries)
      key: [
        for (final row in value) jsonEncode({...row}..remove('id')),
      ],
  };
}

/// Five years with something in every table and the limits of every column.
Future<void> writeFiveYears(RegulaDatabase diary) async {
  await _writeFiveYears(diary);
  // Not the time of the test, so that a restore cannot get it by chance.
  await diary.customStatement(
    'UPDATE day_edits SET edited_at = 1600000000 + rowid * 977',
  );
}

Future<void> _writeFiveYears(RegulaDatabase diary) =>
    diary.transaction(() async {
      final first = Day(2021, 12, 24);
      await diary.changeTrackingTopics({
        TrackingTopic.migraine,
        TrackingTopic.medication,
      });
      await diary.writeShowPredictions(false);

      // Two labels are gone again, so the ids have gaps.
      final custom = <int>[];
      for (final (name, kind) in [
        ('geçici', LabelKind.presence),
        ('Işık', LabelKind.severity),
        ('👩‍👩‍👧 kavga', LabelKind.presence),
        ('silinen', LabelKind.presence),
        ('=toplam, "tırnak"', LabelKind.severityAndDuration),
        ('süre', LabelKind.duration),
      ]) {
        final result = await diary.insertCustomLabel(
          name,
          kind,
          maxCustom: null,
          reservedNames: const [],
        );
        custom.add((result as CustomLabelSaved).label.id);
      }
      await diary.deleteCustomLabel(custom.removeAt(3));
      await diary.deleteCustomLabel(custom.removeAt(0));
      await diary.arrangeLabels(custom.reversed.toList());
      await diary.setLabelEnabled(custom[1], enabled: false);

      final labels = await diary.readLabels();
      final ofPain = [
        for (final label in labels)
          if (label.group == LabelGroup.pain.name) label.id,
      ];
      await diary.arrangeLabels(ofPain.reversed.toList());
      await diary.setLabelEnabled(ofPain.first, enabled: false);

      final medications = [
        for (final (name, dose, kind, enabled) in [
          ('İbuprofen', '400 mg', MedicationKind.medication, true),
          ('İbuprofen', '200 mg', MedicationKind.medication, false),
          ('Magnezyum', null, MedicationKind.supplement, true),
        ])
          await diary
              .into(diary.medications)
              .insert(
                MedicationsCompanion.insert(
                  name: name,
                  dose: Value(dose),
                  kind: kind,
                  enabled: Value(enabled),
                ),
              ),
      ];

      // Irregular cycles, some of them longer than 90 days.
      const lengths = [21, 34, 58, 27, 97, 40, 31, 140, 25, 45];
      final bleeding = <Day, Bleeding>{};
      final byHand = <DayRange>[];
      var start = first;
      for (var i = 0; start < first.addDays(1800); i++) {
        final length = 2 + i % 6;
        if (i % 4 == 3) {
          byHand.add(DayRange(start, start.addDays(length)));
        } else {
          for (var d = 0; d <= length; d++) {
            bleeding[start.addDays(d)] = d == 0
                ? Bleeding.heavy
                : Bleeding.values[1 + (i + d) % 4];
          }
        }
        start = start.addDays(lengths[i % lengths.length]);
      }

      for (var i = 0; i < 1826; i++) {
        final day = first.addDays(i);
        final note = switch (i % 50) {
          0 => noteOfTheDay,
          10 => '',
          20 => 'satır\nsonu\r\nve "tırnak", \\ ters \u2028 çizgi\t',
          30 => 'İIıi العربية हिन्दी 👩‍👩‍👧',
          _ => null,
        };
        final spotting = i % 53 == 0 && !bleeding.containsKey(day);
        await diary.saveDayLog(
          DayLog(
            day: day,
            bleeding: spotting
                ? Bleeding.medium
                : bleeding[day] ?? (i % 3 == 0 ? null : Bleeding.none),
            notPeriod: spotting,
            pain: i % 7 == 6 ? null : i % 7 % 6,
            mood: i % 6 == 0 ? null : i % 6,
            sleepMinutes: const [null, 0, 1440, 455][i % 4],
            noSymptoms: i % 5 == 0 ? true : null,
            note: i == 700 ? 'uzun ş' * 5000 : note,
          ),
        );
        // Days with a multiple of five have "no symptoms" and only triggers.
        for (final label in labels.skip(i % 11).take(i % 4)) {
          if (i % 5 == 0 && label.group != LabelGroup.trigger.name) continue;
          await diary.saveDayLabel(_record(day, label, i));
        }
        for (final (k, id) in custom.indexed) {
          if (i % 5 == 0 || i % (20 + k) != 1) continue;
          final label = labels.firstWhere((label) => label.id == id);
          await diary.saveDayLabel(_record(day, label, i));
        }
        if (i % 5 == 0) {
          final trigger = labels.firstWhere(
            (label) => label.key == BuiltInLabel.stress.name,
          );
          await diary.saveDayLabel(DayLabel(day: day, labelId: trigger.id));
        }
        for (var k = 0; k < i % 4; k++) {
          await diary
              .into(diary.medicationLogs)
              .insert(
                MedicationLogsCompanion.insert(
                  day: day,
                  medicationId: medications[(i + k) % 3],
                  minuteOfDay: Value(const [0, null, 1439, 615][(i + k) % 4]),
                ),
              );
        }
      }
      for (final range in byHand) {
        await diary.addPeriod(range.start, range.end, confirmed: true);
      }
      // One mark is hidden by "none", one day has only a mark.
      final hidden = byHand[1].start.addDays(1);
      await diary.saveDayLog(
        DayLog(day: hidden, bleeding: Bleeding.none),
        confirmed: true,
      );
      await diary.saveDayLog(
        DayLog(day: byHand[2].start.addDays(1)),
        confirmed: true,
      );

      final periods = await diary.readPeriods();
      for (final (i, period) in periods.indexed) {
        if (i % 5 == 1) {
          await diary.savePeriodDetails(
            period.id,
            note: i % 2 == 0 ? noteOfTheDay : null,
            excludedFromPrediction: i % 2 == 1,
          );
        }
      }
      final long = completedCycles(periods)
          .where((cycle) => cycle.length > longCycleDays);
      for (final (i, cycle) in long.indexed) {
        if (i == 0) continue;
        await diary.saveLongCycleAnswer(cycle, LongCycleAnswer.values[i % 2]);
      }
    });

DayLabel _record(Day day, Label label, int i) {
  final duration =
      label.kind == LabelKind.duration ||
      label.kind == LabelKind.severityAndDuration;
  final severity =
      label.kind == LabelKind.severity ||
      label.kind == LabelKind.severityAndDuration;
  return DayLabel(
    day: day,
    labelId: label.id,
    severity: severity ? 1 + i % 3 : null,
    durationMinutes: duration ? const [null, 0, 1440, 90][i % 4] : null,
  );
}
