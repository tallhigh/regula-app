import 'package:regula/data/regula_database.dart';
import 'package:regula/domain/period_rules.dart';
import 'package:regula/domain/records.dart';

/// [log] with another bleeding level, everything else as it was.
DayLog withBleeding(DayLog log, Bleeding? level) => DayLog(
  day: log.day,
  bleeding: level,
  pain: log.pain,
  mood: log.mood,
  sleepMinutes: log.sleepMinutes,
  note: log.note,
);

/// Records bleeding that starts no period, after the user said so.
///
/// Until RG-67 the diary can only keep spotting out of the periods, so [level]
/// is lost. The question says this before the user answers. RG-67 gives the
/// diary a way to keep the level. Then only this function and the text
/// `todayNewPeriodNoDetail` change.
Future<PeriodResult> saveBleedingInBetween(
  RegulaDatabase diary,
  DayLog log,
  Bleeding level, {
  required bool confirmed,
}) => diary.saveDayLog(
  withBleeding(log, Bleeding.spotting),
  confirmed: confirmed,
);
