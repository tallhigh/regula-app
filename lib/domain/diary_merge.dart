import 'dart:collection';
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
/// - A day has parts: each value of the day log, the labels, the medications and
///   the mark of a period entered by hand. A part that both sides have comes
///   from the side that changed the day last. A part that one side has stays.
/// - Periods are worked out anew from the days. Notes of both sides stay.
/// - What has no time of its own (settings, open and closed labels, answers
///   about long cycles) stays as it is on the phone. An answer whose cycle is
///   gone after that is dropped.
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
        (final a?, final b?) => _joined(a, b, labelById, medicationById),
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
    // Without topics the diary was never set up: an empty one that the file
    // replaces, or a new one on the first welcome screen.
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
  final int editedAt;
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

/// The day with the parts of both sides, see [mergeDiaries]. Zero is a value,
/// null is none.
///
/// Two pairs contradict each other, and the side that changed the day last
/// decides between them:
///
/// - "No symptoms" and a symptom label. At the same time the label stays, as in
///   `RegulaDatabase.saveDayLog`.
/// - A mark and bleeding that is not a period. A newer mark takes "none" or
///   [DayLog.notPeriod] away, as in `RegulaDatabase.addPeriod`. Any other mark
///   stays below them and is hidden.
_DayRecord _joined(
  _DayRecord a,
  _DayRecord b,
  Map<int, Label> labels,
  Map<int, Medication> medications,
) {
  final older = a.editedAt < b.editedAt ? a : b;
  final newer = identical(older, a) ? b : a;
  final tie = a.editedAt == b.editedAt;

  /// At the same time the content decides, so that it does not matter which
  /// side is on the phone.
  T pick<T>(T newer, T older, String Function(T) text) =>
      tie && text(older).compareTo(text(newer)) > 0 ? older : newer;

  T? value<T extends Object>(T? Function(DayLog log) of) {
    final (a, b) = (
      newer.log == null ? null : of(newer.log!),
      older.log == null ? null : of(older.log!),
    );
    return a == null || b == null ? a ?? b : pick<T>(a, b, (v) => '$v');
  }

  /// The level and [DayLog.notPeriod] are one value.
  (int, bool)? bleeding(DayLog log) => switch (log.bleeding) {
    null => null,
    final level => (level.index, log.notPeriod),
  };
  final hidesNewerMark =
      newer.marked &&
      !tie &&
      newer.log?.bleeding == null &&
      older.log?.periodLevel == Bleeding.none;
  final (level, notPeriod) = switch (value(bleeding)) {
    null => (null, false),
    (_, true) when hidesNewerMark => (older.log!.bleeding, false),
    _ when hidesNewerMark => (null, false),
    (final index, final notPeriod) => (Bleeding.values[index], notPeriod),
  };
  final log = DayLog(
    day: newer.day,
    bleeding: level,
    notPeriod: notPeriod,
    pain: value((log) => log.pain),
    mood: value((log) => log.mood),
    sleepMinutes: value((log) => log.sleepMinutes),
    noSymptoms: value((log) => log.noSymptoms),
    note: value((log) => log.note),
  );

  return _DayRecord(newer.day, newer.editedAt)
    ..marked = newer.marked || older.marked
    ..log = log.isEmpty ? null : log
    ..labels.addAll(
      newer.labels.isNotEmpty && older.labels.isNotEmpty
          ? pick<List<DayLabel>>(
              newer.labels,
              older.labels,
              (l) => _labelText(l, labels),
            )
          : [
              ...newer.labels,
              for (final record in older.labels)
                if (tie ||
                    newer.log?.noSymptoms == null ||
                    !_isSymptom(record, labels))
                  record,
            ],
    )
    ..medicationLogs.addAll(
      newer.medicationLogs.isNotEmpty && older.medicationLogs.isNotEmpty
          ? pick<List<MedicationLog>>(
              newer.medicationLogs,
              older.medicationLogs,
              (l) => _medicationText(l, medications),
            )
          : [...newer.medicationLogs, ...older.medicationLogs],
    );
}

// The parts of a day as text without ids.

String _labelText(List<DayLabel> records, Map<int, Label> labels) => ([
  for (final record in records)
    jsonEncode([
      labels[record.labelId]!.key,
      labels[record.labelId]!.customName,
      record.severity,
      record.durationMinutes,
    ]),
]..sort()).join();

String _medicationText(
  List<MedicationLog> logs,
  Map<int, Medication> medications,
) => ([
  for (final log in logs)
    jsonEncode([
      medications[log.medicationId]!.name,
      medications[log.medicationId]!.dose,
      log.minuteOfDay,
    ]),
]..sort()).join();

bool _isSymptom(DayLabel record, Map<int, Label> labels) =>
    isSymptomGroup(labels[record.labelId]!.group);

/// Takes "no symptoms" away from a day with a symptom label, as in
/// `RegulaDatabase.saveDayLabel`. The two can come from different sides, or the
/// app moved a trigger to a group of symptoms.
DayLog? _consistentLog(_DayRecord day, Map<int, Label> labels) {
  final log = day.log;
  if (log?.noSymptoms == null ||
      !day.labels.any((record) => _isSymptom(record, labels))) {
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
  final phoneNames = _Names()..addAll(ofPhone);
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
  final rank = {for (final (i, label) in byPosition.indexed) label.id: i};
  int position(Label label) =>
      atEnd == null ? label.position : atEnd + rank[label.id]!;

  bool sameKind(Label a, Label b) => a.kind == b.kind && a.group == b.group;
  final claimed = <int>{};
  void claim(Label label, Label target) {
    fileIds[label.id] = target.id;
    claimed.add(target.id);
  }

  // The same spelling first: two names of the file can look like one name of
  // the phone, because `isSameLabelName` knows two rules for the letter I.
  for (final exact in [true, false]) {
    for (final label in ranked) {
      if (fileIds.containsKey(label.id)) continue;
      final match = phoneNames
          .alike(label.customName!)
          .where(
            (other) =>
                !claimed.contains(other.id) &&
                sameKind(other, label) &&
                (!exact || other.customName == label.customName),
          )
          .firstOrNull;
      if (match != null) claim(label, match);
    }
  }

  final names = _Names()..addAll(ofPhone);
  void addNew(Label label, {String? name}) {
    final added = add(label, customName: name, position: position(label));
    names.addAll([added]);
    claim(label, added);
  }

  final renamed = <Label>[];
  for (final label in file.labels) {
    if (label.key case final key?) {
      fileIds[label.id] = byKey[key] ?? add(label).id;
    } else if (!fileIds.containsKey(label.id)) {
      if (names.alike(label.customName!).isEmpty) {
        addNew(label);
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
      final others = names.alike(name);
      if (others.isEmpty) {
        addNew(label, name: name);
        break;
      }
      final other = others
          .where((o) => !claimed.contains(o.id) && sameKind(o, label))
          .firstOrNull;
      if (other != null) {
        claim(label, other);
        break;
      }
    }
  }
  return (merged, phoneIds, fileIds);
}

/// Custom labels by name, compared as in [isSameLabelName].
class _Names {
  final _first = <String, List<Label>>{};
  final _second = <String, List<Label>>{};

  void addAll(Iterable<Label> labels) {
    for (final label in labels) {
      final (first, second) = labelNameFolds(label.customName!);
      (_first[first] ??= []).add(label);
      (_second[second] ??= []).add(label);
    }
  }

  /// In the order of their ids.
  List<Label> alike(String name) {
    final (first, second) = labelNameFolds(name);
    return {...?_first[first], ...?_second[second]}.toList()
      ..sort((a, b) => a.id.compareTo(b.id));
  }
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
  (String, String?, MedicationKind) identity(Medication m) =>
      (m.name, m.dose, m.kind);
  final free = <(String, String?, MedicationKind), Queue<int>>{};
  for (final m in merged) {
    (free[identity(m)] ??= Queue()).add(m.id);
  }
  final fileIds = <int, int>{};
  for (final m in file) {
    final same = free[identity(m)];
    fileIds[m.id] = same == null || same.isEmpty ? add(m) : same.removeFirst();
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
