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

class DayLog {
  const DayLog({
    required this.day,
    this.bleeding,
    this.pain,
    this.mood,
    this.sleepMinutes,
    this.note,
  });

  final Day day;
  final Bleeding? bleeding;

  /// 0 (none) to 5.
  final int? pain;

  /// 1 (very bad) to 5 (very good).
  final int? mood;
  final int? sleepMinutes;
  final String? note;

  bool get isEmpty =>
      bleeding == null &&
      pain == null &&
      mood == null &&
      sleepMinutes == null &&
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
