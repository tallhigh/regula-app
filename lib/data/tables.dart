import 'package:drift/drift.dart';
import 'package:regula/data/day_edits.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/prediction.dart';
import 'package:regula/domain/records.dart';

class DayConverter extends TypeConverter<Day, String> {
  const DayConverter();

  @override
  Day fromSql(String fromDb) => Day.parse(fromDb);

  @override
  String toSql(Day value) => value.iso;
}

// `date(x)` returns null or another text unless x is a real YYYY-MM-DD day.
// Nullable columns pass a CHECK when they are null.

@UseRowClass(Period)
@TableIndex(name: 'periods_start', columns: {#start})
class Periods extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get start => text().map(const DayConverter())();
  TextColumn get end => text().map(const DayConverter())();
  BoolColumn get excludedFromPrediction =>
      boolean().withDefault(const Constant(false))();
  TextColumn get note => text().nullable()();

  @override
  bool get isStrict => true;

  @override
  List<String> get customConstraints => [
    'CHECK ("start" IS date("start"))',
    'CHECK ("end" IS date("end"))',
    'CHECK ("end" >= "start")',
  ];
}

@UseRowClass(PeriodEntry)
class PeriodEntries extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get start => text().map(const DayConverter())();
  TextColumn get end => text().map(const DayConverter())();

  @override
  bool get isStrict => true;

  @override
  List<String> get customConstraints => [
    'CHECK ("start" IS date("start"))',
    'CHECK ("end" IS date("end"))',
    'CHECK ("end" >= "start")',
  ];
}

@UseRowClass(PeriodDay)
class PeriodDays extends Table {
  TextColumn get day => text().map(const DayConverter())();
  IntColumn get entry =>
      integer().references(PeriodEntries, #id, onDelete: KeyAction.cascade)();

  @override
  Set<Column> get primaryKey => {day};

  @override
  bool get isStrict => true;

  @override
  List<String> get customConstraints => ['CHECK ("day" IS date("day"))'];
}

/// One stored answer. Outside the data layer answers are a map by cycle, see
/// `RegulaDatabase.readLongCycleAnswers`.
///
/// Holds health data and has no `toString` on purpose, see `records.dart`.
class LongCycleAnswerRow {
  const LongCycleAnswerRow({
    required this.start,
    required this.nextStart,
    required this.answer,
  });

  final Day start;
  final Day nextStart;
  final LongCycleAnswer answer;
}

/// Answers about long cycles. A cycle has no id, its two dates name it. SQLite
/// cannot tie them to [Periods], so every change of periods drops the answers
/// that fit no cycle any more.
@UseRowClass(LongCycleAnswerRow)
class LongCycleAnswers extends Table {
  TextColumn get start => text().map(const DayConverter())();
  TextColumn get nextStart => text().map(const DayConverter())();
  TextColumn get answer => textEnum<LongCycleAnswer>()();

  @override
  Set<Column> get primaryKey => {start};

  @override
  bool get isStrict => true;

  @override
  List<String> get customConstraints => [
    'CHECK ("start" IS date("start"))',
    'CHECK (next_start IS date(next_start))',
    'CHECK (next_start > "start")',
    "CHECK (answer IN ('include', 'exclude'))",
  ];
}

@UseRowClass(DayLog)
class DayLogs extends Table {
  TextColumn get day => text().map(const DayConverter())();
  IntColumn get bleeding => intEnum<Bleeding>().nullable()();
  BoolColumn get notPeriod => boolean().withDefault(const Constant(false))();
  IntColumn get pain => integer().nullable()();
  IntColumn get mood => integer().nullable()();
  IntColumn get sleepMinutes => integer().nullable()();
  BoolColumn get noSymptoms => boolean().nullable()();
  TextColumn get note => text().nullable()();

  @override
  Set<Column> get primaryKey => {day};

  @override
  bool get isStrict => true;

  @override
  List<String> get customConstraints => [
    'CHECK ("day" IS date("day"))',
    'CHECK (bleeding BETWEEN 0 AND 4)',
    // `ifnull`, because a CHECK that gives null passes.
    'CHECK (NOT not_period OR ifnull(bleeding, 0) > 0)',
    'CHECK (pain BETWEEN 0 AND 5)',
    'CHECK (mood BETWEEN 1 AND 5)',
    'CHECK (sleep_minutes BETWEEN 0 AND 1440)',
    // Not chosen is null, never false.
    'CHECK (no_symptoms = 1)',
  ];
}

@UseRowClass(Label)
class Labels extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get key => text().nullable().unique()();
  TextColumn get customName => text().nullable()();
  TextColumn get group => text()();
  TextColumn get kind => textEnum<LabelKind>()();
  BoolColumn get enabled => boolean().withDefault(const Constant(true))();
  IntColumn get position => integer()();

  @override
  bool get isStrict => true;

  @override
  List<String> get customConstraints => [
    'CHECK (("key" IS NULL) <> (custom_name IS NULL))',
    "CHECK (kind IN ('presence', 'severity', 'duration', "
        "'severityAndDuration'))",
  ];
}

@UseRowClass(DayLabel)
class DayLabels extends Table {
  TextColumn get day => text().map(const DayConverter())();
  IntColumn get labelId => integer().references(Labels, #id)();
  IntColumn get severity => integer().nullable()();
  IntColumn get durationMinutes => integer().nullable()();

  @override
  Set<Column> get primaryKey => {day, labelId};

  @override
  bool get isStrict => true;

  @override
  List<String> get customConstraints => [
    'CHECK ("day" IS date("day"))',
    'CHECK (severity BETWEEN 1 AND 3)',
    'CHECK (duration_minutes BETWEEN 0 AND 1440)',
  ];
}

@UseRowClass(Medication)
class Medications extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
  TextColumn get dose => text().nullable()();
  TextColumn get kind => textEnum<MedicationKind>()();
  BoolColumn get enabled => boolean().withDefault(const Constant(true))();

  @override
  bool get isStrict => true;

  @override
  List<String> get customConstraints => [
    "CHECK (kind IN ('medication', 'supplement'))",
  ];
}

@UseRowClass(MedicationLog)
@TableIndex(name: 'medication_logs_day', columns: {#day})
class MedicationLogs extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get day => text().map(const DayConverter())();
  IntColumn get medicationId => integer().references(Medications, #id)();
  IntColumn get minuteOfDay => integer().nullable()();

  @override
  bool get isStrict => true;

  @override
  List<String> get customConstraints => [
    'CHECK ("day" IS date("day"))',
    'CHECK (minute_of_day BETWEEN 0 AND 1439)',
  ];
}

/// Has no `toString` on purpose, see `records.dart`.
class DayEdit {
  const DayEdit({required this.day, required this.editedAt});

  final Day day;
  final int editedAt;
}

/// When a day was last changed, in seconds since 1970 (UTC). A backup needs it
/// to decide which of two records of the same day is newer.
///
/// `day_edits.dart` keeps it, so no method has to. A day without any record has
/// no row: nothing here tells that something was deleted.
@UseRowClass(DayEdit)
class DayEdits extends Table {
  TextColumn get day => text().map(const DayConverter())();
  IntColumn get editedAt => integer()();

  @override
  Set<Column> get primaryKey => {day};

  @override
  bool get isStrict => true;

  @override
  List<String> get customConstraints => [
    'CHECK ("day" IS date("day"))',
    'CHECK (edited_at BETWEEN 0 AND $maxEditTime)',
  ];
}

@UseRowClass(Setting)
class Settings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};

  @override
  bool get isStrict => true;
}
