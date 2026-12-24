import 'dart:convert';

import 'package:regula/domain/custom_labels.dart';
import 'package:regula/domain/cycle.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/diary_content.dart';
import 'package:regula/domain/label_catalog.dart';
import 'package:regula/domain/period_rules.dart';
import 'package:regula/domain/records.dart';

/// Puts a backup [file] and the diary on the [phone] together. The rules are
/// explained in `docs/backup-format.md`.
///
/// - A day is taken as a whole, with its labels, medications and mark, from the
///   side that changed it last.
/// - Periods are worked out anew from the days. Notes of both sides stay.
/// - What has no time of its own (settings, open and closed labels, answers
///   about long cycles) stays as it is on the phone.
///
/// Merging a diary with itself changes nothing, and neither does merging into
/// an empty one. All ids in the result are new and count from 1.
DiaryContent mergeDiaries({
  required DiaryContent phone,
  required DiaryContent file,
}) {
  final (labels, phoneLabels, fileLabels) = _mergeLabels(phone, file);
  final (medications, phoneMedications, fileMedications) = _mergeMedications(
    phone.medications,
    file.medications,
  );
  final labelById = {for (final label in labels) label.id: label};
  final medicationById = {for (final m in medications) m.id: m};

  final phoneDays = _days(phone, phoneLabels, phoneMedications);
  final fileDays = _days(file, fileLabels, fileMedications);
  final days = [
    for (final day in {...phoneDays.keys, ...fileDays.keys})
      switch ((phoneDays[day], fileDays[day])) {
        (final a?, final b?) => _newer(a, b, labelById, medicationById),
        (final a, final b) => (a ?? b)!,
      },
  ]..sort((a, b) => a.day.compareTo(b.day));

  final dayLogs = [for (final day in days) ?_consistentLog(day, labelById)];
  final marked = {
    for (final day in days)
      if (day.marked) day.day,
  };
  final ranges = periodRanges(
    bleeding: {for (final log in dayLogs) log.day: ?log.periodLevel},
    marked: marked,
  );
  final periods = _periods(ranges, [...phone.periods, ...file.periods]);
  final entries = _entries(
    [...phone.periodEntries, ...file.periodEntries],
    marked,
    ranges,
  );
  final cycles = completedCycles(periods).toSet();
  var logId = 0;

  return DiaryContent(
    labels: labels,
    medications: medications,
    dayLogs: dayLogs,
    dayLabels: [for (final day in days) ...day.labels],
    medicationLogs: [
      for (final day in days)
        for (final log in day.medicationLogs)
          MedicationLog(
            id: ++logId,
            day: log.day,
            medicationId: log.medicationId,
            minuteOfDay: log.minuteOfDay,
          ),
    ],
    periodEntries: entries,
    periodDays: [
      for (final entry in entries)
        for (final day in marked)
          if (entry.range.contains(day)) PeriodDay(day: day, entry: entry.id),
    ],
    periods: periods,
    longCycleAnswers: {
      for (final MapEntry(:key, :value) in {
        ...file.longCycleAnswers,
        ...phone.longCycleAnswers,
      }.entries)
        if (cycles.contains(key)) key: value,
    },
    // Without topics the diary on the phone was never set up.
    settings: phone.settings.containsKey(DiarySettings.trackingTopics)
        ? phone.settings
        : file.settings,
    editedAt: {for (final day in days) day.day: day.editedAt},
  );
}

/// Everything recorded on one day, with the ids of the result.
class _DayRecord {
  _DayRecord(this.day, this.editedAt);

  final Day day;
  int editedAt;
  DayLog? log;
  bool marked = false;
  final labels = <DayLabel>[];
  final medicationLogs = <MedicationLog>[];
}

Map<Day, _DayRecord> _days(
  DiaryContent diary,
  Map<int, int> labelIds,
  Map<int, int> medicationIds,
) {
  final days = <Day, _DayRecord>{};
  _DayRecord at(Day day) =>
      days[day] ??= _DayRecord(day, diary.editedAt[day] ?? 0);

  for (final log in diary.dayLogs) {
    at(log.day).log = log;
  }
  for (final mark in diary.periodDays) {
    at(mark.day).marked = true;
  }
  for (final record in diary.dayLabels) {
    at(record.day).labels.add(
      DayLabel(
        day: record.day,
        labelId: labelIds[record.labelId]!,
        severity: record.severity,
        durationMinutes: record.durationMinutes,
      ),
    );
  }
  for (final log in diary.medicationLogs) {
    at(log.day).medicationLogs.add(
      MedicationLog(
        id: log.id,
        day: log.day,
        medicationId: medicationIds[log.medicationId]!,
        minuteOfDay: log.minuteOfDay,
      ),
    );
  }
  return days;
}

/// The record that was changed last. If both have the same time, the content
/// decides, so that it does not matter which one is on the phone.
_DayRecord _newer(
  _DayRecord a,
  _DayRecord b,
  Map<int, Label> labels,
  Map<int, Medication> medications,
) {
  if (a.editedAt != b.editedAt) return a.editedAt > b.editedAt ? a : b;
  String text(_DayRecord day) => _comparable(day, labels, medications);
  return text(a).compareTo(text(b)) >= 0 ? a : b;
}

/// The content of a day without ids.
String _comparable(
  _DayRecord day,
  Map<int, Label> labels,
  Map<int, Medication> medications,
) {
  final log = day.log;
  return jsonEncode([
    if (log == null)
      null
    else
      [
        log.bleeding?.index,
        log.notPeriod,
        log.pain,
        log.mood,
        log.sleepMinutes,
        log.noSymptoms,
        log.note,
      ],
    day.marked,
    [
      for (final record in day.labels)
        jsonEncode([
          labels[record.labelId]!.key,
          labels[record.labelId]!.customName,
          record.severity,
          record.durationMinutes,
        ]),
    ]..sort(),
    [
      for (final log in day.medicationLogs)
        jsonEncode([
          medications[log.medicationId]!.name,
          medications[log.medicationId]!.dose,
          log.minuteOfDay,
        ]),
    ]..sort(),
  ]);
}

/// A label can be a symptom on the phone and a trigger in the file if the app
/// moved it to another group. Then it takes "no symptoms" away, as in
/// `RegulaDatabase.saveDayLabel`.
DayLog? _consistentLog(_DayRecord day, Map<int, Label> labels) {
  final log = day.log;
  if (log?.noSymptoms == null ||
      !day.labels.any((r) => isSymptomGroup(labels[r.labelId]!.group))) {
    return log;
  }
  final cleared = log!.copyWith(noSymptoms: () => null);
  return cleared.isEmpty ? null : cleared;
}

typedef _Ids = Map<int, int>;

/// The labels of both sides and the new id of each old one.
(List<Label>, _Ids, _Ids) _mergeLabels(DiaryContent phone, DiaryContent file) {
  final merged = <Label>[];
  Label add(Label label, {String? customName, int? position}) {
    final added = Label(
      id: merged.length + 1,
      key: label.key,
      customName: customName ?? label.customName,
      group: label.group,
      kind: label.kind,
      enabled: label.enabled,
      position: position ?? label.position,
    );
    merged.add(added);
    return added;
  }

  final phoneIds = {for (final label in phone.labels) label.id: add(label).id};
  final fileIds = <int, int>{};
  final byKey = {for (final label in merged) ?label.key: label.id};
  final ofPhone = [
    for (final label in merged)
      if (label.customName != null) label,
  ];
  // Custom labels of the file go to the end of the list, in their own order.
  final atEnd = ofPhone.isEmpty
      ? null
      : 1 + ofPhone.map((l) => l.position).reduce((a, b) => a > b ? a : b);
  final ranked = [
    for (final label in file.labels)
      if (label.customName != null) label,
  ];
  final byPosition = [...ranked]
    ..sort((a, b) {
      final order = a.position.compareTo(b.position);
      return order != 0 ? order : a.id.compareTo(b.id);
    });
  int position(Label label) =>
      atEnd == null ? label.position : atEnd + byPosition.indexOf(label);

  bool sameKind(Label a, Label b) => a.kind == b.kind && a.group == b.group;
  final claimed = <int>{};
  void claim(Label label, Label target) {
    fileIds[label.id] = target.id;
    claimed.add(target.id);
  }

  // The same spelling first: two names of the file can look like one name of
  // the phone, because `isSameLabelName` knows two rules for the letter I.
  for (final same in <bool Function(String, String)>[
    (a, b) => a == b,
    isSameLabelName,
  ]) {
    for (final label in ranked) {
      if (fileIds.containsKey(label.id)) continue;
      final match = ofPhone
          .where(
            (other) =>
                !claimed.contains(other.id) &&
                sameKind(other, label) &&
                same(other.customName!, label.customName!),
          )
          .firstOrNull;
      if (match != null) claim(label, match);
    }
  }

  Label? named(String name) => merged
      .where(
        (l) => l.customName != null && isSameLabelName(l.customName!, name),
      )
      .firstOrNull;
  final renamed = <Label>[];
  for (final label in file.labels) {
    if (label.key case final key?) {
      fileIds[label.id] = byKey[key] ?? add(label).id;
    } else if (!fileIds.containsKey(label.id)) {
      if (named(label.customName!) == null) {
        claim(label, add(label, position: position(label)));
      } else {
        renamed.add(label);
      }
    }
  }
  // The name is taken by a label of another kind, whose records this one cannot
  // share. It gets a number, and the next merge finds it under that name.
  for (final label in renamed) {
    for (var number = 2; ; number++) {
      final name = _numbered(label.customName!, number);
      final other = named(name);
      if (other == null) {
        claim(label, add(label, customName: name, position: position(label)));
        break;
      }
      if (!claimed.contains(other.id) && sameKind(other, label)) {
        claim(label, other);
        break;
      }
    }
  }
  return (merged, phoneIds, fileIds);
}

String _numbered(String name, int number) {
  final suffix = ' $number';
  final room = maxLabelNameLength - suffix.length;
  final start = cleanLabelName(String.fromCharCodes(name.runes.take(room)));
  return '$start$suffix';
}

(List<Medication>, _Ids, _Ids) _mergeMedications(
  List<Medication> phone,
  List<Medication> file,
) {
  final merged = <Medication>[];
  int add(Medication medication) {
    merged.add(
      Medication(
        id: merged.length + 1,
        name: medication.name,
        dose: medication.dose,
        kind: medication.kind,
        enabled: medication.enabled,
      ),
    );
    return merged.length;
  }

  final phoneIds = {for (final m in phone) m.id: add(m)};
  final free = [...merged];
  final fileIds = <int, int>{};
  for (final m in file) {
    final match = free.indexWhere(
      (o) => o.name == m.name && o.dose == m.dose && o.kind == m.kind,
    );
    fileIds[m.id] = match < 0 ? add(m) : free.removeAt(match).id;
  }
  return (merged, phoneIds, fileIds);
}

/// The periods of [ranges] with the notes and exclusions of [sources], as in
/// `planPeriods`: the note goes to the first part of a period, the exclusion to
/// every part.
List<Period> _periods(List<DayRange> ranges, List<Period> sources) {
  final notes = [for (final _ in ranges) <(Day, String)>{}];
  final excluded = [for (final _ in ranges) false];
  for (final source in sources) {
    if (source.note == null && !source.excludedFromPrediction) continue;
    var first = true;
    for (final (i, range) in ranges.indexed) {
      if (!range.overlaps(source.range)) continue;
      if (first) {
        if (source.note case final note?) notes[i].add((source.start, note));
      }
      if (source.excludedFromPrediction) excluded[i] = true;
      first = false;
    }
  }
  return [
    for (final (i, range) in ranges.indexed)
      Period(
        id: i + 1,
        start: range.start,
        end: range.end,
        excludedFromPrediction: excluded[i],
        note: _joinNotes(notes[i]),
      ),
  ];
}

/// All different notes, one per line. A note that is already part of another
/// one is left out, so a second merge does not repeat it.
String? _joinNotes(Set<(Day, String)> notes) {
  final texts = {for (final (_, text) in notes) text};
  bool isPart(String text) =>
      texts.any((other) => other != text && '\n$other\n'.contains('\n$text\n'));
  final kept =
      [
        for (final note in notes)
          if (note.$2.isEmpty ? texts.length == 1 : !isPart(note.$2)) note,
      ]..sort((a, b) {
        final order = a.$1.compareTo(b.$1);
        return order != 0 ? order : a.$2.compareTo(b.$2);
      });
  return kept.isEmpty ? null : {for (final (_, text) in kept) text}.join('\n');
}

/// Entries never overlap, so overlapping ones become one. An entry without a
/// mark and without a period is dropped, as after every change in the diary.
List<PeriodEntry> _entries(
  List<PeriodEntry> sources,
  Set<Day> marked,
  List<DayRange> periods,
) {
  final joined = <DayRange>[];
  final sorted = [for (final entry in sources) entry.range]
    ..sort((a, b) => a.start.compareTo(b.start));
  for (final range in sorted) {
    if (joined.isNotEmpty && joined.last.overlaps(range)) {
      joined.last = joined.last.span(range);
    } else {
      joined.add(range);
    }
  }
  final used = [
    for (final range in joined)
      if (marked.any(range.contains) || periods.any(range.overlaps)) range,
  ];
  return [
    for (final (i, range) in used.indexed)
      PeriodEntry(id: i + 1, start: range.start, end: range.end),
  ];
}
