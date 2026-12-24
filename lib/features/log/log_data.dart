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
enum LogField {
  bleeding,
  notPeriod,
  pain,
  mood,
  sleepMinutes,
  noSymptoms,
  note;

  Object? of(DayLog log) => switch (this) {
    bleeding => log.bleeding?.name,
    notPeriod => log.notPeriod,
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
    (notPeriod, final bool flag) => log.copyWith(notPeriod: flag),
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

  /// The way from [stored] to [form].
  factory LogChanges.between(LogForm stored, LogForm form) {
    final kept = {
      for (final entry in form.medications) ?entry.logId: entry.minuteOfDay,
    };
    return LogChanges(
      values: {
        for (final field in LogField.values)
          if (field.of(stored.log) != field.of(form.log))
            field: field.of(form.log),
      },
      labels: {
        for (final id in {...stored.labels.keys, ...form.labels.keys})
          if (!_same(stored.labels[id], form.labels[id])) id: form.labels[id],
      },
      removedLogs: {
        for (final entry in stored.medications)
          if (!kept.containsKey(entry.logId)) ?entry.logId,
      },
      minutes: {
        for (final entry in stored.medications)
          if (kept.containsKey(entry.logId) &&
              kept[entry.logId] != entry.minuteOfDay)
            ?entry.logId: kept[entry.logId],
      },
      added: [
        for (final entry in form.medications)
          if (entry.logId == null) entry,
      ],
      typing: switch (form.typing) {
        final typing? when !typing.isBlank => typing,
        _ => null,
      },
    );
  }

  static bool _same(DayLabel? a, DayLabel? b) =>
      (a == null) == (b == null) &&
      a?.severity == b?.severity &&
      a?.durationMinutes == b?.durationMinutes;

  final Map<LogField, Object?> values;

  /// The new record by label id, null for a label that was taken away.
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

  LogForm applyTo(StoredDay stored) {
    var log = stored.form.log;
    for (final MapEntry(key: field, :value) in values.entries) {
      log = field.put(log, value);
    }
    final records = {...stored.form.labels};
    for (final MapEntry(key: id, value: record) in labels.entries) {
      final label = stored.labels[id];
      if (record == null) {
        records.remove(id);
      } else if (label != null &&
          label.kind.allows(
            severity: record.severity,
            durationMinutes: record.durationMinutes,
          )) {
        records[id] = record;
      }
    }
    if (records.keys.any(stored.isSymptom)) {
      log = log.copyWith(noSymptoms: () => null);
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

  /// The draft. It goes into the encrypted diary and nowhere else.
  String encode() => jsonEncode({
    'values': {
      for (final MapEntry(:key, :value) in values.entries) key.name: value,
    },
    'labels': {
      for (final MapEntry(:key, :value) in labels.entries)
        '$key': value == null ? null : [value.severity, value.durationMinutes],
    },
    'removed': removedLogs.toList(),
    'minutes': {
      for (final MapEntry(:key, :value) in minutes.entries) '$key': value,
    },
    'added': [for (final entry in added) entry.toJson()],
    'typing': typing?.toJson(),
  });

  /// Null if [text] is no draft. The error of the decoder would hold the text.
  static LogChanges? decode(String text, Day day) {
    final Map<String, Object?> json;
    try {
      if (jsonDecode(text) case final Map<String, Object?> decoded) {
        json = decoded;
      } else {
        return null;
      }
    } on FormatException {
      return null;
    }
    Map<String, Object?> map(String key) => switch (json[key]) {
      final Map<String, Object?> value => value,
      _ => const {},
    };
    List<Object?> list(String key) => switch (json[key]) {
      final List<Object?> value => value,
      _ => const [],
    };
    final fields = LogField.values.asNameMap();
    return LogChanges(
      values: {
        for (final MapEntry(:key, :value) in map('values').entries)
          ?fields[key]: value,
      },
      labels: {
        for (final MapEntry(:key, :value) in map('labels').entries)
          ?int.tryParse(key): _record(day, int.tryParse(key), value),
      },
      removedLogs: list('removed').whereType<int>().toSet(),
      minutes: {
        for (final MapEntry(:key, :value) in map('minutes').entries)
          if (value is int?) ?int.tryParse(key): value,
      },
      added: [
        for (final entry in list('added')) ?MedicationEntry.fromJson(entry),
      ],
      typing: MedicationEntry.fromJson(json['typing']),
    );
  }

  static DayLabel? _record(Day day, int? id, Object? json) => switch (json) {
    [final int? severity, final int? duration] when id != null => DayLabel(
      day: day,
      labelId: id,
      severity: severity,
      durationMinutes: duration,
    ),
    _ => null,
  };
}
