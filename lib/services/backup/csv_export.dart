import 'dart:convert';
import 'dart:typed_data';

import 'package:regula/domain/day.dart';
import 'package:regula/domain/diary_content.dart';
import 'package:regula/domain/records.dart';

/// Everything a person reads in the CSV file apart from what they wrote. The
/// screen fills it from the ARB files.
class CsvTexts {
  const CsvTexts({
    required this.day,
    required this.period,
    required this.bleeding,
    required this.notPeriod,
    required this.pain,
    required this.mood,
    required this.sleepMinutes,
    required this.noSymptoms,
    required this.note,
    required this.periodNote,
    required this.excludedPeriod,
    required this.bleedingLevels,
    required this.builtInLabel,
    required this.durationOf,
    required this.takenWithoutTime,
  });

  final String day;
  final String period;
  final String bleeding;
  final String notPeriod;
  final String pain;
  final String mood;
  final String sleepMinutes;
  final String noSymptoms;
  final String note;
  final String periodNote;
  final String excludedPeriod;
  final Map<Bleeding, String> bleedingLevels;

  /// The name of a built-in label, null for a key that has none.
  final String? Function(String key) builtInLabel;

  /// Head of the column with the minutes of a label.
  final String Function(String labelName) durationOf;

  /// Stands for a medication that was taken without a recorded time.
  final String takenWithoutTime;
}

/// One table: the head and a row for each day with a record, oldest first.
///
/// An empty cell means "not recorded". `docs/backup-format.md` explains the
/// columns.
List<List<String>> csvRows(DiaryContent diary, CsvTexts texts) {
  final logs = {for (final log in diary.dayLogs) log.day: log};
  final labelRecords = {
    for (final record in diary.dayLabels) (record.day, record.labelId): record,
  };
  final taken = <(Day, int), List<MedicationLog>>{};
  for (final log in diary.medicationLogs) {
    (taken[(log.day, log.medicationId)] ??= []).add(log);
  }
  final days = {
    ...logs.keys,
    for (final mark in diary.periodDays) mark.day,
    for (final record in diary.dayLabels) record.day,
    for (final log in diary.medicationLogs) log.day,
  }.toList()..sort();

  final periodOf = <Day, Period>{
    for (final period in diary.periods)
      for (final day in period.range.days) day: period,
  };
  final usedLabels = {for (final record in diary.dayLabels) record.labelId};
  final withDuration = {
    for (final record in diary.dayLabels)
      if (record.durationMinutes != null) record.labelId,
  };
  final usedMedications = {
    for (final log in diary.medicationLogs) log.medicationId,
  };
  // The order of the label screen.
  final labels =
      [
        for (final label in diary.labels)
          if (usedLabels.contains(label.id)) label,
      ]..sort((a, b) {
        if ((a.key == null) != (b.key == null)) return a.key == null ? 1 : -1;
        final order = a.position.compareTo(b.position);
        return order != 0 ? order : a.id.compareTo(b.id);
      });
  final medications = [
    for (final medication in diary.medications)
      if (usedMedications.contains(medication.id)) medication,
  ];

  String nameOf(Label label) =>
      label.customName ?? texts.builtInLabel(label.key!) ?? label.key!;
  String flag(bool value) => value ? '1' : '';
  String cell(Object? value) => value == null ? '' : '$value';

  return [
    [
      texts.day,
      texts.period,
      texts.bleeding,
      texts.notPeriod,
      texts.pain,
      texts.mood,
      texts.sleepMinutes,
      texts.noSymptoms,
      texts.note,
      texts.periodNote,
      texts.excludedPeriod,
      for (final label in labels) ...[
        nameOf(label),
        if (withDuration.contains(label.id)) texts.durationOf(nameOf(label)),
      ],
      for (final medication in medications)
        [medication.name, ?medication.dose].join(' '),
    ],
    for (final day in days)
      [
        day.iso,
        flag(periodOf.containsKey(day)),
        cell(texts.bleedingLevels[logs[day]?.bleeding]),
        flag(logs[day]?.notPeriod ?? false),
        cell(logs[day]?.pain),
        cell(logs[day]?.mood),
        cell(logs[day]?.sleepMinutes),
        flag(logs[day]?.noSymptoms ?? false),
        cell(logs[day]?.note),
        // The first day of a period always has a record.
        if (periodOf[day] case final period? when period.start == day) ...[
          cell(period.note),
          flag(period.excludedFromPrediction),
        ] else ...[
          '',
          '',
        ],
        for (final label in labels) ...[
          if (labelRecords[(day, label.id)] case final record?)
            cell(record.severity ?? 1)
          else
            '',
          if (withDuration.contains(label.id))
            cell(labelRecords[(day, label.id)]?.durationMinutes),
        ],
        for (final medication in medications)
          [
            for (final log
                in taken[(day, medication.id)] ?? const <MedicationLog>[])
              _time(log.minuteOfDay) ?? texts.takenWithoutTime,
          ].join('; '),
      ],
  ];
}

String? _time(int? minuteOfDay) {
  if (minuteOfDay == null) return null;
  String two(int number) => '$number'.padLeft(2, '0');
  return '${two(minuteOfDay ~/ 60)}:${two(minuteOfDay % 60)}';
}

/// A spreadsheet expects the list separator of its language on a double click.
enum CsvSeparator {
  comma(','),
  semicolon(';');

  const CsvSeparator(this.character);

  final String character;
}

/// RFC 4180 in UTF-8 with a byte order mark, which Excel needs to read UTF-8.
Uint8List encodeCsv(List<List<String>> rows, CsvSeparator separator) =>
    utf8.encode(
      [
        '\uFEFF',
        for (final row in rows)
          '${row.map(_escape).join(separator.character)}\r\n',
      ].join(),
    );

/// The wide forms are typed on Chinese and Japanese keyboards. Some programs
/// read them, and signs after a space, as a formula too.
final _formula = RegExp(r'^(?:[\t\r\n]|\s*[=+\-@＝＋－＠])');

/// Both separators, because a program can split at the other one.
final _special = RegExp('[",;\r\n]');

/// A cell that starts like a formula gets an apostrophe, so that a spreadsheet
/// shows it as text and does not run it.
String _escape(String cell) {
  final safe = _formula.hasMatch(cell) ? "'$cell" : cell;
  return _special.hasMatch(safe) ? '"${safe.replaceAll('"', '""')}"' : safe;
}
