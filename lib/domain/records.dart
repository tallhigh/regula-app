import 'package:regula/domain/day.dart';

// These classes hold health data. They have no `toString` on purpose, so a
// log line or an error text cannot show what is inside.
//
// `null` means "not recorded". It is not the same as zero or "none".

/// Bleeding of one day. The stored value is [index], so the order is fixed.
enum Bleeding { none, spotting, light, medium, heavy }

/// What is recorded for a label. Stored by name.
enum LabelKind {
  presence,

  /// 1 to 3, always given.
  severity,

  /// No built-in label uses it.
  duration,

  /// The severity is always given, the duration can be missing.
  severityAndDuration;

  /// Whether a record of this kind may hold these values.
  bool allows({required int? severity, required int? durationMinutes}) {
    final needsSeverity =
        this == LabelKind.severity || this == severityAndDuration;
    final takesDuration = this == duration || this == severityAndDuration;
    return (needsSeverity
            ? severity != null && severity >= 1 && severity <= 3
            : severity == null) &&
        (durationMinutes == null ||
            takesDuration && durationMinutes >= 0 && durationMinutes <= 1440);
  }
}

/// Stored by name.
enum MedicationKind { medication, supplement }

/// Follows from the day records. Only the exclusion and the note are its own.
class Period {
  const Period({
    required this.id,
    required this.start,
    required this.end,
    required this.excludedFromPrediction,
    required this.note,
  });

  final int id;
  final Day start;
  final Day end;
  final bool excludedFromPrediction;
  final String? note;

  DayRange get range => DayRange(start, end);

  /// Whether the user added something that the day records do not hold.
  bool get hasDetails => excludedFromPrediction || (note?.isNotEmpty ?? false);
}

/// A day the user entered as a period day by hand. It says nothing about how
/// strong the bleeding was.
class PeriodDay {
  const PeriodDay({required this.day, required this.entry});

  final Day day;

  /// Id of the [PeriodEntry] that made the mark.
  final int entry;
}

/// A range the user entered as a period by hand.
class PeriodEntry {
  const PeriodEntry({required this.id, required this.start, required this.end});

  final int id;
  final Day start;
  final Day end;

  DayRange get range => DayRange(start, end);
}

/// Everything recorded on one day apart from labels and medication.
///
/// Saving a day replaces all of it. A screen that changes one value starts
/// from the stored record with [copyWith]. If it builds a new one instead,
/// every value it leaves out is lost. Without [notPeriod] the bleeding of that
/// day can then start a period.
class DayLog {
  const DayLog({
    required this.day,
    this.bleeding,
    bool notPeriod = false,
    this.pain,
    this.mood,
    this.sleepMinutes,
    bool? noSymptoms,
    this.note,
  }) : notPeriod = notPeriod && bleeding != null && bleeding != Bleeding.none,
       noSymptoms = noSymptoms == true ? true : null;

  final Day day;
  final Bleeding? bleeding;

  /// Whether the user said that this bleeding is not a period. The level stays
  /// as it is. False means that the period rules decide.
  ///
  /// Always false on a day without bleeding, whatever was passed in.
  final bool notPeriod;

  /// The level that the period rules see. Bleeding that is not a period is
  /// like "none" for them.
  Bleeding? get periodLevel => notPeriod ? Bleeding.none : bleeding;

  /// 0 (none) to 5.
  final int? pain;

  /// 1 (very bad) to 5 (very good).
  final int? mood;

  /// Sleep in the night that ended on the morning of [day].
  final int? sleepMinutes;

  /// True if the user chose "no symptoms" for this day. Null if not: nothing is
  /// known about symptoms then, unless the day has a label. Never false.
  ///
  /// A day with a symptom label cannot have it, see `RegulaDatabase.saveDayLog`
  /// and `docs/labels.md`.
  final bool? noSymptoms;
  final String? note;

  /// The same day with other values. A value that is not given stays,
  /// `() => null` makes it "not recorded".
  DayLog copyWith({
    Bleeding? Function()? bleeding,
    bool? notPeriod,
    int? Function()? pain,
    int? Function()? mood,
    int? Function()? sleepMinutes,
    bool? Function()? noSymptoms,
    String? Function()? note,
  }) => DayLog(
    day: day,
    bleeding: bleeding == null ? this.bleeding : bleeding(),
    notPeriod: notPeriod ?? this.notPeriod,
    pain: pain == null ? this.pain : pain(),
    mood: mood == null ? this.mood : mood(),
    sleepMinutes: sleepMinutes == null ? this.sleepMinutes : sleepMinutes(),
    noSymptoms: noSymptoms == null ? this.noSymptoms : noSymptoms(),
    note: note == null ? this.note : note(),
  );

  bool get isEmpty =>
      bleeding == null &&
      pain == null &&
      mood == null &&
      sleepMinutes == null &&
      noSymptoms == null &&
      note == null;
}

/// A label has either a [key] (built in, translated) or a [customName].
class Label {
  const Label({
    required this.id,
    required this.key,
    required this.customName,
    required this.group,
    required this.kind,
    required this.enabled,
    required this.position,
  });

  final int id;
  final String? key;
  final String? customName;
  final String group;
  final LabelKind kind;
  final bool enabled;
  final int position;
}

class DayLabel {
  const DayLabel({
    required this.day,
    required this.labelId,
    this.severity,
    this.durationMinutes,
  });

  final Day day;
  final int labelId;

  /// 1 to 3.
  final int? severity;
  final int? durationMinutes;
}

class Medication {
  const Medication({
    required this.id,
    required this.name,
    required this.dose,
    required this.kind,
    required this.enabled,
  });

  final int id;
  final String name;
  final String? dose;
  final MedicationKind kind;
  final bool enabled;
}

class MedicationLog {
  const MedicationLog({
    required this.id,
    required this.day,
    required this.medicationId,
    required this.minuteOfDay,
  });

  final int id;
  final Day day;
  final int medicationId;

  /// Wall clock time in minutes after midnight, without a time zone.
  final int? minuteOfDay;
}

class Setting {
  const Setting({required this.key, required this.value});

  final String key;
  final String value;
}
