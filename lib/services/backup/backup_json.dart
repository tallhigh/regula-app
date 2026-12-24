import 'dart:convert';
import 'dart:typed_data';

import 'package:regula/domain/custom_labels.dart';
import 'package:regula/domain/cycle.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/diary_content.dart';
import 'package:regula/domain/label_catalog.dart';
import 'package:regula/domain/prediction.dart';
import 'package:regula/domain/records.dart';
import 'package:regula/services/backup/backup_failure.dart';

/// Version of the content. It is the schema version of the diary database, and
/// rises with every new field, setting or value.
const backupSchema = 1;

/// The content as JSON in UTF-8. Lists name each other by position, so no row
/// id reaches the file: gaps between ids would tell that something was deleted.
Uint8List encodeContent(DiaryContent content) {
  final labelAt = {for (final (i, l) in content.labels.indexed) l.id: i};
  final medicationAt = {
    for (final (i, m) in content.medications.indexed) m.id: i,
  };
  final entryAt = {for (final (i, e) in content.periodEntries.indexed) e.id: i};
  final logs = {for (final log in content.dayLogs) log.day: log};
  final marks = {for (final mark in content.periodDays) mark.day: mark.entry};
  final labels = <Day, List<DayLabel>>{};
  for (final record in content.dayLabels) {
    (labels[record.day] ??= []).add(record);
  }
  final medicationLogs = <Day, List<MedicationLog>>{};
  for (final log in content.medicationLogs) {
    (medicationLogs[log.day] ??= []).add(log);
  }
  final days = {
    ...logs.keys,
    ...marks.keys,
    ...labels.keys,
    ...medicationLogs.keys,
  }.toList()..sort();

  Map<String, Object?> dayLog(DayLog log) => {
    'bleeding': ?log.bleeding?.name,
    if (log.notPeriod) 'notPeriod': true,
    'pain': ?log.pain,
    'mood': ?log.mood,
    'sleepMinutes': ?log.sleepMinutes,
    'noSymptoms': ?log.noSymptoms,
    'note': ?log.note,
  };

  return JsonUtf8Encoder().convert({
    'schema': backupSchema,
    'settings': content.settings,
    'labels': [
      for (final label in content.labels)
        {
          'key': ?label.key,
          'name': ?label.customName,
          'group': label.group,
          'kind': label.kind.name,
          'enabled': label.enabled,
          'position': label.position,
        },
    ],
    'medications': [
      for (final medication in content.medications)
        {
          'name': medication.name,
          'dose': ?medication.dose,
          'kind': medication.kind.name,
          'enabled': medication.enabled,
        },
    ],
    'entries': [
      for (final entry in content.periodEntries)
        {'start': entry.start.iso, 'end': entry.end.iso},
    ],
    'days': [
      for (final day in days)
        {
          'day': day.iso,
          'editedAt': content.editedAt[day] ?? 0,
          if (logs[day] case final log?) 'log': dayLog(log),
          if (marks[day] case final entry?) 'entry': entryAt[entry],
          if (labels[day] case final records?)
            'labels': [
              for (final record in records)
                {
                  'label': labelAt[record.labelId],
                  'severity': ?record.severity,
                  'durationMinutes': ?record.durationMinutes,
                },
            ],
          if (medicationLogs[day] case final records?)
            'medications': [
              for (final log in records)
                {
                  'medication': medicationAt[log.medicationId],
                  'minuteOfDay': ?log.minuteOfDay,
                },
            ],
        },
    ],
    'periods': [
      for (final period in content.periods)
        {
          'start': period.start.iso,
          'end': period.end.iso,
          'excluded': period.excludedFromPrediction,
          'note': ?period.note,
        },
    ],
    'answers': [
      for (final MapEntry(key: cycle, value: answer)
          in content.longCycleAnswers.entries)
        {
          'start': cycle.start.iso,
          'nextStart': cycle.nextStart.iso,
          'answer': answer.name,
        },
    ],
  }) as Uint8List;
}

/// Reads and checks every value before anything is written.
///
/// Throws [BackupFailure.newerVersion] for a newer schema and for a field that
/// this version does not know: leaving it out silently would lose data. Every
/// other broken rule is [BackupFailure.damaged].
DiaryContent decodeContent(Uint8List json) {
  final Object? root;
  try {
    root = const Utf8Decoder().fuse(const JsonDecoder()).convert(json);
  } on FormatException {
    // Its text shows a part of the content.
    throw BackupFailure.damaged;
  }
  // Before the unknown fields, which a newer schema will have.
  final schema = root is Map<String, Object?> ? root['schema'] : null;
  if (schema is! int || schema < 1) throw BackupFailure.damaged;
  if (schema > backupSchema) throw BackupFailure.newerVersion;

  final content = _Fields(root, const {
    'schema',
    'settings',
    'labels',
    'medications',
    'entries',
    'days',
    'periods',
    'answers',
  });

  final labels = _labels(content);
  final medications = [
    for (final (i, fields) in content.list('medications', const {
      'name',
      'dose',
      'kind',
      'enabled',
    }).indexed)
      Medication(
        id: i + 1,
        name: fields.text('name'),
        dose: fields.optionalText('dose'),
        kind: fields.name('kind', MedicationKind.values),
        enabled: fields.flag('enabled'),
      ),
  ];
  final entries = [
    for (final (i, fields) in content.list('entries', const {
      'start',
      'end',
    }).indexed)
      PeriodEntry(
        id: i + 1,
        start: fields.day('start'),
        end: fields.day('end'),
      ),
  ];
  _checkRanges([for (final entry in entries) entry.range]);
  final periods = [
    for (final (i, fields) in content.list('periods', const {
      'start',
      'end',
      'excluded',
      'note',
    }).indexed)
      Period(
        id: i + 1,
        start: fields.day('start'),
        end: fields.day('end'),
        excludedFromPrediction: fields.flag('excluded'),
        note: fields.optionalText('note'),
      ),
  ];
  _checkRanges([for (final period in periods) period.range]);

  final dayLogs = <DayLog>[];
  final dayLabels = <DayLabel>[];
  final medicationLogs = <MedicationLog>[];
  final periodDays = <PeriodDay>[];
  final editedAt = <Day, int>{};
  for (final fields in content.list('days', const {
    'day',
    'editedAt',
    'log',
    'entry',
    'labels',
    'medications',
  })) {
    final day = fields.day('day');
    _require(!editedAt.containsKey(day));
    // The last second of the year 9999.
    editedAt[day] = fields.number('editedAt', 0, 253402300799);

    final log = fields.has('log') ? _dayLog(day, fields) : null;
    if (log != null) dayLogs.add(log);
    if (fields.has('entry')) {
      final entry = entries[fields.number('entry', 0, entries.length - 1)];
      _require(entry.range.contains(day));
      periodDays.add(PeriodDay(day: day, entry: entry.id));
    }
    final records = _dayLabels(day, fields, labels);
    dayLabels.addAll(records);
    _require(
      log?.noSymptoms == null ||
          !records.any((r) => isSymptomGroup(labels[r.labelId - 1].group)),
    );
    final taken = fields.optionalList('medications', const {
      'medication',
      'minuteOfDay',
    });
    for (final record in taken) {
      medicationLogs.add(
        MedicationLog(
          id: medicationLogs.length + 1,
          day: day,
          medicationId:
              record.number('medication', 0, medications.length - 1) + 1,
          minuteOfDay: record.optionalNumber('minuteOfDay', 0, 1439),
        ),
      );
    }
    _require(
      log != null ||
          fields.has('entry') ||
          records.isNotEmpty ||
          taken.isNotEmpty,
    );
  }

  final answers = <Cycle, LongCycleAnswer>{};
  final answered = <Day>{};
  for (final fields in content.list('answers', const {
    'start',
    'nextStart',
    'answer',
  })) {
    final cycle = Cycle(
      start: fields.day('start'),
      nextStart: fields.day('nextStart'),
      excludedFromPrediction: false,
    );
    _require(cycle.length > 0 && answered.add(cycle.start));
    answers[cycle] = fields.name('answer', LongCycleAnswer.values);
  }

  return DiaryContent(
    labels: labels,
    medications: medications,
    dayLogs: dayLogs,
    dayLabels: dayLabels,
    medicationLogs: medicationLogs,
    periodEntries: entries,
    periodDays: periodDays,
    periods: periods,
    longCycleAnswers: answers,
    settings: _settings(content),
    editedAt: editedAt,
  );
}

void _require(bool rule) {
  if (!rule) throw BackupFailure.damaged;
}

/// Each range ends after it starts, and none overlaps another.
void _checkRanges(List<DayRange> ranges) {
  final sorted = [...ranges]..sort((a, b) => a.start.compareTo(b.start));
  for (final (i, range) in sorted.indexed) {
    _require(range.start <= range.end);
    _require(i == 0 || sorted[i - 1].end < range.start);
  }
}

final _identifier = RegExp(r'^[A-Za-z][A-Za-z0-9_]{0,63}$');

/// Built-in keys and groups can be unknown here, because another app version
/// can have other built-in labels with the same schema. See `docs/labels.md`.
List<Label> _labels(_Fields content) {
  final keys = <String>{};
  final (first, second) = (<String>{}, <String>{});
  final labels = <Label>[];
  for (final fields in content.list('labels', const {
    'key',
    'name',
    'group',
    'kind',
    'enabled',
    'position',
  })) {
    final key = fields.optionalText('key');
    final name = fields.optionalText('name');
    final group = fields.text('group');
    final kind = fields.name('kind', LabelKind.values);
    _require((key == null) != (name == null));
    if (key != null) {
      _require(_identifier.hasMatch(key) && _identifier.hasMatch(group));
      _require(keys.add(key));
      _require((BuiltInLabel.byKey(key)?.kind ?? kind) == kind);
    }
    if (name != null) {
      _require(LabelGroup.values.asNameMap().containsKey(group));
      _require(cleanLabelName(name) == name && labelNameProblem(name) == null);
      // As in `isSameLabelName`. Both sets have to grow.
      final folds = labelNameFolds(name);
      final isNew = first.add(folds.$1);
      _require(second.add(folds.$2) && isNew);
    }
    labels.add(
      Label(
        id: labels.length + 1,
        key: key,
        customName: name,
        group: group,
        kind: kind,
        enabled: fields.flag('enabled'),
        position: fields.number('position', 0, 0x7FFFFFFF),
      ),
    );
  }
  return labels;
}

DayLog _dayLog(Day day, _Fields fields) {
  final log = fields.object('log', const {
    'bleeding',
    'notPeriod',
    'pain',
    'mood',
    'sleepMinutes',
    'noSymptoms',
    'note',
  });
  final bleeding = log.has('bleeding')
      ? log.name('bleeding', Bleeding.values)
      : null;
  final notPeriod = log.has('notPeriod') && log.flag('notPeriod');
  _require(!notPeriod || (bleeding ?? Bleeding.none) != Bleeding.none);
  // Not chosen is a missing field, never false.
  _require(!log.has('noSymptoms') || log.flag('noSymptoms'));
  final result = DayLog(
    day: day,
    bleeding: bleeding,
    notPeriod: notPeriod,
    pain: log.optionalNumber('pain', 0, 5),
    mood: log.optionalNumber('mood', 1, 5),
    sleepMinutes: log.optionalNumber('sleepMinutes', 0, 1440),
    noSymptoms: log.has('noSymptoms') ? true : null,
    note: log.optionalText('note'),
  );
  _require(!result.isEmpty);
  return result;
}

List<DayLabel> _dayLabels(Day day, _Fields fields, List<Label> labels) {
  final used = <int>{};
  final records = <DayLabel>[];
  for (final record in fields.optionalList('labels', const {
    'label',
    'severity',
    'durationMinutes',
  })) {
    final label = labels[record.number('label', 0, labels.length - 1)];
    final severity = record.optionalNumber('severity', 1, 3);
    final duration = record.optionalNumber('durationMinutes', 0, 1440);
    _require(used.add(label.id));
    _require(label.kind.allows(severity: severity, durationMinutes: duration));
    records.add(
      DayLabel(
        day: day,
        labelId: label.id,
        severity: severity,
        durationMinutes: duration,
      ),
    );
  }
  return records;
}

final _names = RegExp(r'^([A-Za-z0-9_]+(,[A-Za-z0-9_]+)*)?$');

Map<String, String> _settings(_Fields content) {
  final fields = content.object('settings', DiarySettings.all);
  final settings = <String, String>{};
  for (final key in DiarySettings.all) {
    final value = fields.optionalText(key);
    if (value == null) continue;
    _require(switch (key) {
      DiarySettings.showPredictions => value == 'off',
      _ => _names.hasMatch(value),
    });
    settings[key] = value;
  }
  return settings;
}

/// One JSON object. A missing field and `null` are the same.
class _Fields {
  _Fields(Object? value, Set<String> known) : _values = _object(value, known);

  static Map<String, Object?> _object(Object? value, Set<String> known) {
    if (value is! Map<String, Object?>) throw BackupFailure.damaged;
    if (!known.containsAll(value.keys)) throw BackupFailure.newerVersion;
    return value;
  }

  final Map<String, Object?> _values;

  bool has(String key) => _values[key] != null;

  T _value<T>(String key) => switch (_values[key]) {
    final T value => value,
    _ => throw BackupFailure.damaged,
  };

  String text(String key) => _value<String>(key);

  String? optionalText(String key) => has(key) ? text(key) : null;

  bool flag(String key) => _value<bool>(key);

  int number(String key, int min, int max) {
    final value = _value<int>(key);
    _require(value >= min && value <= max);
    return value;
  }

  int? optionalNumber(String key, int min, int max) =>
      has(key) ? number(key, min, max) : null;

  Day day(String key) {
    try {
      return Day.parse(text(key));
    } on FormatException {
      throw BackupFailure.damaged;
    }
  }

  T name<T extends Enum>(String key, List<T> values) =>
      values.asNameMap()[text(key)] ?? (throw BackupFailure.damaged);

  _Fields object(String key, Set<String> known) => _Fields(_values[key], known);

  List<_Fields> list(String key, Set<String> known) => [
    for (final value in _value<List<Object?>>(key)) _Fields(value, known),
  ];

  List<_Fields> optionalList(String key, Set<String> known) =>
      has(key) ? list(key, known) : const [];
}
