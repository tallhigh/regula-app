import 'dart:convert';

import 'package:regula/data/regula_database.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/label_catalog.dart';
import 'package:regula/domain/records.dart';

// These classes hold health data and have no `toString` on purpose, see
// `records.dart`.

/// A medication taken on the day, or one that is still being typed.
class MedicationEntry {
  const MedicationEntry({
    required this.name,
    required this.dose,
    required this.kind,
    required this.minuteOfDay,
    this.logId,
  });

  /// Null until it is stored.
  final int? logId;
  final String name;
  final String? dose;
  final MedicationKind kind;

  /// Wall clock time in minutes after midnight, null for "not recorded".
  final int? minuteOfDay;

  /// For example `İbuprofen 400 mg`.
  String get title => medicationTitle(name, dose);

  bool isSameMedication(MedicationEntry other) =>
      name == other.name && dose == other.dose && kind == other.kind;

  /// Nothing was typed yet.
  bool get isBlank => name.trim().isEmpty && (dose ?? '').trim().isEmpty;

  MedicationEntry withMinute(int? minute) => MedicationEntry(
    logId: logId,
    name: name,
    dose: dose,
    kind: kind,
    minuteOfDay: minute,
  );

  /// As it is stored. Spaces at the ends and an empty dose mean nothing.
  MedicationEntry get cleaned {
    String clean(String text) => text.trim().replaceAll(_spaces, ' ');
    final dose = clean(this.dose ?? '');
    return MedicationEntry(
      logId: logId,
      name: clean(name),
      dose: dose.isEmpty ? null : dose,
      kind: kind,
      minuteOfDay: minuteOfDay,
    );
  }

  static final _spaces = RegExp(r'\s+');

  Map<String, Object?> toJson() => {
    'name': name,
    'dose': dose,
    'kind': kind.name,
    'minute': minuteOfDay,
  };

  static MedicationEntry? fromJson(Object? json) => switch (json) {
    {
      'name': final String name,
      'dose': final String? dose,
      'kind': final String kind,
      'minute': final int? minute,
    } =>
      MedicationEntry(
        name: name,
        dose: dose,
        kind:
            MedicationKind.values.asNameMap()[kind] ??
            MedicationKind.medication,
        minuteOfDay: minute,
      ),
    _ => null,
  };
}

String medicationTitle(String name, String? dose) =>
    dose == null ? name : '$name $dose';

/// Everything the screen lets the user change, as it is shown.
class LogForm {
  const LogForm({
    required this.log,
    required this.labels,
    required this.medications,
    this.typing,
  });

  final DayLog log;

  /// What is recorded, by label id.
  final Map<int, DayLabel> labels;
  final List<MedicationEntry> medications;

  /// The open fields for a new medication, null while they are closed.
  final MedicationEntry? typing;

  bool get isEmpty => log.isEmpty && labels.isEmpty && medications.isEmpty;

  LogForm copyWith({
    DayLog? log,
    Map<int, DayLabel>? labels,
    List<MedicationEntry>? medications,
    MedicationEntry? Function()? typing,
  }) => LogForm(
    log: log ?? this.log,
    labels: labels ?? this.labels,
    medications: medications ?? this.medications,
    typing: typing == null ? this.typing : typing(),
  );

  LogForm withoutLabels(bool Function(int id) removed) => copyWith(
    labels: {
      for (final record in labels.values)
        if (!removed(record.labelId)) record.labelId: record,
    },
  );
}

/// What the diary holds for [day].
class StoredDay {
  StoredDay({
    required this.day,
    required this.periods,
    required this.form,
    required List<Label> labels,
    required this.usedMedications,
    required this.hasRecord,
  }) : labels = {for (final label in labels) label.id: label};

  final Day day;
  final List<Period> periods;
  final LogForm form;

  /// All labels in screen order, by id. Closed ones too.
  final Map<int, Label> labels;
  final List<UsedMedication> usedMedications;

  /// Whether anything is recorded for [day], also a period day entered by hand.
  final bool hasRecord;

  bool isSymptom(int id) => isSymptomGroup(labels[id]?.group ?? '');

  bool hasSymptoms(LogForm form) => form.labels.keys.any(isSymptom);

  /// What [form] means for the day. "No symptoms" only counts without a symptom
  /// label. The form still holds it, so it is back when the label goes again.
  DayLog logOf(LogForm form) =>
      hasSymptoms(form) ? form.log.copyWith(noSymptoms: () => null) : form.log;
}

Future<StoredDay> readStoredDay(RegulaDatabase diary, Day day) async {
  final month = await diary.readMonth(day.year, day.month);
  final form = LogForm(
    log:
        month.dayLogs.where((log) => log.day == day).firstOrNull ??
        DayLog(day: day),
    labels: {
      for (final record in month.dayLabels)
        if (record.day == day) record.labelId: record,
    },
    medications: [
      for (final (:log, :medication) in await diary.readDayMedications(day))
        MedicationEntry(
          logId: log.id,
          name: medication.name,
          dose: medication.dose,
          kind: medication.kind,
          minuteOfDay: log.minuteOfDay,
        ),
    ],
  );
  return StoredDay(
    day: day,
    periods: await diary.readPeriods(),
    form: form,
    labels: await diary.readLabels(),
    usedMedications: await diary.readUsedMedications(),
    hasRecord: !form.isEmpty || month.markedDays.contains(day),
  );
}

/// One value of [DayLog], as text or number for the draft.
///
/// [DayLog.notPeriod] is none of them: it follows the bleeding, see
/// [LogChanges.applyTo].
enum LogField {
  bleeding,
  pain,
  mood,
  sleepMinutes,
  noSymptoms,
  note;

  Object? of(DayLog log) => switch (this) {
    bleeding => log.bleeding?.name,
    pain => log.pain,
    mood => log.mood,
    sleepMinutes => log.sleepMinutes,
    noSymptoms => log.noSymptoms,
    note => log.note,
  };

  /// [log] with [value]. A value that cannot be stored changes nothing.
  DayLog put(DayLog log, Object? value) => switch ((this, value)) {
    (bleeding, final String? name) => log.copyWith(
      bleeding: () => Bleeding.values.asNameMap()[name],
    ),
    (pain, final int? level) when _within(level, 0, 5) => log.copyWith(
      pain: () => level,
    ),
    (mood, final int? level) when _within(level, 1, 5) => log.copyWith(
      mood: () => level,
    ),
    (sleepMinutes, final int? minutes) when _within(minutes, 0, 1440) =>
      log.copyWith(sleepMinutes: () => minutes),
    (noSymptoms, final bool? chosen) => log.copyWith(noSymptoms: () => chosen),
    (note, final String? text) => log.copyWith(note: () => text),
    _ => log,
  };

  static bool _within(int? value, int min, int max) =>
      value == null || value >= min && value <= max;
}

/// What the user changed on a day, and nothing else.
///
/// Saving applies it to what is stored at that moment. So a value that was not
/// touched is never written, whatever else changed it meanwhile.
class LogChanges {
  const LogChanges({
    this.values = const {},
    this.labels = const {},
    this.removedLogs = const {},
    this.minutes = const {},
    this.added = const [],
    this.typing,
  });

  /// The way from [day] as it is stored to [form]. What is back at its stored
  /// value is no change, however it got there.
  factory LogChanges.between(StoredDay day, LogForm form) {
    final stored = day.form;
    final values = {
      for (final field in LogField.values)
        if (field.of(stored.log) != field.of(form.log))
          field: field.of(form.log),
    };
    // See [StoredDay.logOf].
    if (values[LogField.noSymptoms] == true && day.hasSymptoms(form)) {
      values.remove(LogField.noSymptoms);
    }

    final gone = {for (final entry in stored.medications) ?entry.logId: entry};
    final kept = <int, int?>{};
    for (final entry in form.medications) {
      if (entry.logId case final id?) {
        kept[id] = entry.minuteOfDay;
        gone.remove(id);
      }
    }
    // One that was taken away and added again is the same record.
    final added = <MedicationEntry>[];
    for (final entry in form.medications) {
      if (entry.logId != null) continue;
      final same = gone.values.where(entry.isSameMedication);
      final old =
          same
              .where((old) => old.minuteOfDay == entry.minuteOfDay)
              .firstOrNull ??
          same.firstOrNull;
      if (old == null) {
        added.add(entry);
      } else {
        kept[old.logId!] = entry.minuteOfDay;
        gone.remove(old.logId);
      }
    }
    return LogChanges(
      values: values,
      labels: {
        for (final id in {...stored.labels.keys, ...form.labels.keys})
          if (!_same(stored.labels[id], form.labels[id])) id: form.labels[id],
      },
      removedLogs: gone.keys.toSet(),
      minutes: {
        for (final entry in stored.medications)
          if (kept.containsKey(entry.logId) &&
              kept[entry.logId] != entry.minuteOfDay)
            ?entry.logId: kept[entry.logId],
      },
      added: added,
      typing: switch (form.typing) {
        final typing? when !typing.isBlank => typing,
        _ => null,
      },
    );
  }

  /// The screen shows and changes no duration.
  static bool _same(DayLabel? a, DayLabel? b) =>
      (a == null) == (b == null) && a?.severity == b?.severity;

  final Map<LogField, Object?> values;

  /// The new record by label id, null for a label that was taken away. Only the
  /// severity counts.
  final Map<int, DayLabel?> labels;
  final Set<int> removedLogs;

  /// New times by the id of the record.
  final Map<int, int?> minutes;
  final List<MedicationEntry> added;

  /// What stands in the fields for a new medication.
  final MedicationEntry? typing;

  bool get isEmpty =>
      values.isEmpty &&
      labels.isEmpty &&
      removedLogs.isEmpty &&
      minutes.isEmpty &&
      added.isEmpty &&
      typing == null;

  /// What goes with a changed value stays as it is stored: the mark that
  /// bleeding is no period, as long as there is bleeding, and the duration of a
  /// label.
  LogForm applyTo(StoredDay stored) {
    // [DayLog] drops the mark without bleeding.
    var log = stored.form.log;
    for (final MapEntry(key: field, :value) in values.entries) {
      log = field.put(log, value);
    }
    final records = {...stored.form.labels};
    for (final MapEntry(key: id, value: record) in labels.entries) {
      final label = stored.labels[id];
      final duration = stored.form.labels[id]?.durationMinutes;
      if (record == null) {
        records.remove(id);
      } else if (label != null &&
          label.kind.allows(
            severity: record.severity,
            durationMinutes: duration,
          )) {
        records[id] = DayLabel(
          day: stored.day,
          labelId: id,
          severity: record.severity,
          durationMinutes: duration,
        );
      }
    }
    return LogForm(
      log: log,
      labels: records,
      medications: [
        for (final entry in stored.form.medications)
          if (!removedLogs.contains(entry.logId))
            minutes.containsKey(entry.logId)
                ? entry.withMinute(minutes[entry.logId])
                : entry,
        ...added,
      ],
      typing: typing,
    );
  }

  /// The number of the format. Drafts of another one are thrown away.
  static const _format = 2;

  /// The draft. It goes into the encrypted diary and nowhere else.
  ///
  /// Each change is `[before, after]`, where before is what [stored] holds.
  String encode(StoredDay stored) {
    final before = stored.form;
    final logs = _logs(stored);
    return jsonEncode({
      'format': _format,
      'values': {
        for (final MapEntry(:key, :value) in values.entries)
          key.name: [key.of(before.log), value],
      },
      'labels': {
        for (final MapEntry(:key, :value) in labels.entries)
          '$key': [_state(before.labels[key]), _state(value)],
      },
      'removed': {for (final id in removedLogs) '$id': logs[id]?.toJson()},
      'minutes': {
        for (final MapEntry(:key, :value) in minutes.entries)
          '$key': [logs[key]?.toJson(), value],
      },
      'added': [for (final entry in added) entry.toJson()],
      'typing': typing?.toJson(),
    });
  }

  /// The changes of the draft [text] that still fit [stored]. A value that was
  /// changed elsewhere since then is newer, so the draft loses it.
  ///
  /// Empty if [text] is no draft of this format. The error of the decoder would
  /// hold the text.
  factory LogChanges.restore(String text, StoredDay stored) {
    final Object? json;
    try {
      json = jsonDecode(text);
    } on FormatException {
      return const LogChanges();
    }
    if (json case {
      'format': _format,
      'values': final Map<String, Object?> values,
      'labels': final Map<String, Object?> labels,
      'removed': final Map<String, Object?> removed,
      'minutes': final Map<String, Object?> minutes,
      'added': final List<Object?> added,
      'typing': final typing,
    }) {
      final before = stored.form;
      final logs = _logs(stored);
      bool isLog(int? id, Object? entry) =>
          logs[id] != null && jsonEncode(logs[id]) == jsonEncode(entry);
      final fields = LogField.values.asNameMap();
      return LogChanges(
        values: {
          for (final MapEntry(:key, :value) in values.entries)
            if ((fields[key], value)
                case (final field?, [final old, final next])
                when old == field.of(before.log))
              field: next,
        },
        labels: {
          for (final MapEntry(:key, :value) in labels.entries)
            if ((int.tryParse(key), value)
                case (final id?, [final old, final next])
                when old == _state(before.labels[id]))
              id: _record(stored.day, id, next),
        },
        removedLogs: {
          for (final MapEntry(:key, :value) in removed.entries)
            if (isLog(int.tryParse(key), value)) ?int.tryParse(key),
        },
        minutes: {
          for (final MapEntry(:key, :value) in minutes.entries)
            if (value case [final old, final int? minute]
                when isLog(int.tryParse(key), old))
              ?int.tryParse(key): minute,
        },
        added: [for (final entry in added) ?MedicationEntry.fromJson(entry)],
        typing: MedicationEntry.fromJson(typing),
      );
    }
    return const LogChanges();
  }

  /// The stored records by number. A draft names the whole record, so that it
  /// loses to a time that was changed elsewhere.
  static Map<int, MedicationEntry> _logs(StoredDay stored) => {
    for (final entry in stored.form.medications) ?entry.logId: entry,
  };

  /// Null without a record, true for one without a severity.
  static Object? _state(DayLabel? record) =>
      record == null ? null : record.severity ?? true;

  static DayLabel? _record(Day day, int id, Object? state) => switch (state) {
    true => DayLabel(day: day, labelId: id),
    final int severity => DayLabel(day: day, labelId: id, severity: severity),
    _ => null,
  };
}
