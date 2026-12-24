import 'package:regula/data/regula_database.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/period_rules.dart';
import 'package:regula/domain/records.dart';
import 'package:regula/features/log/log_data.dart';
import 'package:regula/features/period/period_changes.dart';
import 'package:regula/features/today/today_changes.dart';
import 'package:regula/features/today/today_data.dart';

/// Ends the transaction without a change. Never leaves this file.
class _Stopped implements Exception {
  const _Stopped(this.needed);

  final ConfirmationNeeded needed;
}

/// Runs [write] as a whole or not at all. Returns what has to be asked first,
/// null if everything was written.
Future<ConfirmationNeeded?> _together(
  RegulaDatabase diary,
  Future<void> Function() write,
) async {
  try {
    await diary.transaction(write);
    return null;
  } on _Stopped catch (stopped) {
    return stopped.needed;
  }
}

void _check(PeriodResult result) {
  if (result is ConfirmationNeeded) throw _Stopped(result);
}

/// Whether [changes] bring bleeding that would start a new period on [day], as
/// the diary is now. Then the user has to say what it is. The same rule as on
/// the Today screen.
Future<bool> startsPeriod(
  RegulaDatabase diary,
  Day day,
  LogChanges changes,
) async {
  final stored = await readStoredDay(diary, day);
  final level = changes.applyTo(stored).log.periodLevel;
  return level != null &&
      level.index > Bleeding.spotting.index &&
      level != stored.form.log.periodLevel &&
      !joinsPeriod(stored.periods, day);
}

/// Writes [changes] on [day] and takes its draft away.
///
/// [inBetween] says that the new bleeding is no period. Returns a question if
/// [confirmed] is false and the diary has one, see [ConfirmationNeeded]. Nothing
/// was written then.
Future<ConfirmationNeeded?> saveLogChanges(
  RegulaDatabase diary,
  Day day,
  LogChanges changes, {
  required bool inBetween,
  required bool confirmed,
}) => _together(diary, () async {
  final stored = await readStoredDay(diary, day);
  final form = changes.applyTo(stored);
  final log = stored.logOf(form);
  // What differs from the diary now, which can be less than [changes].
  final open = LogChanges.between(stored, form);

  // "No symptoms" is only kept on a day without symptom labels, so they go
  // first and new ones come last.
  for (final MapEntry(key: id, value: record) in open.labels.entries) {
    if (record == null) await diary.removeDayLabel(day, id);
  }
  if (open.values.isNotEmpty) {
    _check(
      inBetween
          ? await saveBleedingInBetween(
              diary,
              log,
              log.bleeding!,
              confirmed: confirmed,
            )
          : await diary.saveDayLog(log, confirmed: confirmed),
    );
  }
  for (final record in open.labels.values.nonNulls) {
    await diary.saveDayLabel(record);
  }

  // Added first: a medication that loses its last record is deleted.
  for (final entry in open.added) {
    await diary.addMedicationLog(
      day,
      name: entry.name,
      dose: entry.dose,
      kind: entry.kind,
      minuteOfDay: entry.minuteOfDay,
    );
  }
  for (final MapEntry(key: id, value: minute) in open.minutes.entries) {
    await diary.setMedicationLogTime(id, minute);
  }
  await Future.forEach(open.removedLogs, diary.removeMedicationLog);
  await diary.writeLogDraft(day, null);
});

/// The first day of a stretch that the user said is no period. One stretch is
/// asked about once.
const _answeredKey = 'in_between_answered';

/// The days in a row around [day] with bleeding that is no period. Null if
/// there is nothing to suggest: only one day, only spotting, or already
/// answered.
Future<DayRange?> inBetweenDays(RegulaDatabase diary, Day day) async {
  final logs = <Day, DayLog>{};
  Future<bool> isInBetween(Day day) async =>
      (logs[day] ??= await readDayLog(diary, day)).notPeriod;

  if (!await isInBetween(day)) return null;
  var (start, end) = (day, day);
  while (await isInBetween(start.addDays(-1))) {
    start = start.addDays(-1);
  }
  while (await isInBetween(end.addDays(1))) {
    end = end.addDays(1);
  }
  final range = DayRange(start, end);
  if (start == end ||
      range.days.every((day) => logs[day]!.bleeding == Bleeding.spotting)) {
    return null;
  }
  final answered = await diary.readSetting(_answeredKey);
  return answered != null && range.contains(Day.parse(answered)) ? null : range;
}

Future<void> keepInBetween(RegulaDatabase diary, DayRange days) =>
    diary.writeSetting(_answeredKey, days.start.iso);

/// Lets the period rules decide about [days] again. The levels stay. Returns a
/// question as [saveLogChanges] does.
Future<ConfirmationNeeded?> makePeriodOf(
  RegulaDatabase diary,
  DayRange days, {
  required bool confirmed,
}) => _together(diary, () async {
  final steps = await PeriodSteps.begin(diary);
  for (final day in days.days) {
    final log = await readDayLog(diary, day);
    if (!log.notPeriod) continue;
    await steps.write(
      ({required confirmed}) => diary.saveDayLog(
        log.copyWith(notPeriod: false),
        confirmed: confirmed,
      ),
    );
  }
  final needed = await steps.end(range: days, id: null);
  if (needed != null && !confirmed) throw _Stopped(needed);
});
