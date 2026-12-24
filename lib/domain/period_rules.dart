import 'package:regula/domain/cycle.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/records.dart';

/// Days between two bleeding days of one period: at most one is empty.
const periodReach = 2;

/// Whether a day can be part of a period.
///
/// [marked] means the user entered the day as a period day by hand. It counts
/// until a level is recorded: "none" wins over the mark.
bool isPeriodDay(Bleeding? recorded, {required bool marked}) =>
    recorded == null ? marked : recorded != Bleeding.none;

/// The periods that follow from the day records. Nothing else decides them,
/// so the order in which the days were entered does not matter.
///
/// - Period days with at most one other day between them are one period.
/// - Spotting does not start a period. After the first day it belongs to the
///   period. On a marked day it counts like any other bleeding.
///
/// [bleeding] holds [DayLog.periodLevel], so bleeding that the user said is not
/// a period is "none" here.
List<DayRange> periodRanges({
  required Map<Day, Bleeding> bleeding,
  required Set<Day> marked,
}) {
  final days = {...bleeding.keys, ...marked}.toList()..sort();
  final ranges = <DayRange>[];
  for (final day in days) {
    final isMarked = marked.contains(day);
    if (!isPeriodDay(bleeding[day], marked: isMarked)) continue;
    if (ranges.isNotEmpty && day.difference(ranges.last.end) <= periodReach) {
      ranges.last = DayRange(ranges.last.start, day);
    } else if (isMarked || bleeding[day] != Bleeding.spotting) {
      ranges.add(DayRange(day, day));
    }
  }
  return ranges;
}

/// Widens [range] over all period days connected to it. Days outside the
/// result cannot be affected by a change inside [range].
DayRange connectedRange(DayRange range, bool Function(Day) isPeriodDay) {
  Day walk(Day from, int direction) {
    var edge = from;
    for (var step = 1; step <= periodReach; step++) {
      final day = edge.addDays(direction * step);
      if (isPeriodDay(day)) {
        edge = day;
        step = 0;
      }
    }
    return edge;
  }

  return DayRange(walk(range.start, -1), walk(range.end, 1));
}

/// A period that has no id yet.
class NewPeriod {
  const NewPeriod({required this.range, required this.excludedFromPrediction});

  final DayRange range;
  final bool excludedFromPrediction;
}

/// How the stored periods have to change to match the day records.
class PeriodPlan {
  const PeriodPlan({
    required this.inserted,
    required this.updated,
    required this.deletedIds,
    required this.removed,
    required this.merged,
  });

  final List<NewPeriod> inserted;
  final List<Period> updated;
  final List<int> deletedIds;

  /// Periods with a note or an exclusion that would disappear.
  final List<Period> removed;

  /// Periods that would become one, see [joinedPeriods].
  final List<List<Period>> merged;

  bool get mustAsk => removed.isNotEmpty || merged.isNotEmpty;
}

/// The groups of periods in [before] that are one period in [after].
///
/// [entered] are days that the user enters as a period of its own. A group of
/// one is a period that would be joined with them. It is null if a period only
/// becomes longer, which joins nothing.
List<List<Period>> joinedPeriods(
  List<Period> before,
  Iterable<DayRange> after, {
  DayRange? entered,
}) => [
  for (final range in after)
    if (before.where((p) => p.range.overlaps(range)).toList()
        case final touching
        when touching.length > 1 ||
            touching.length == 1 &&
                entered != null &&
                entered.overlaps(range) &&
                !entered.overlaps(touching.single.range))
      touching,
];

/// The cycles in [answered] that [plan] ends. [before] are all periods of the
/// diary. An answer belongs to both dates of its cycle, so it goes with them.
List<Cycle> cyclesEndedBy(
  PeriodPlan plan, {
  required Iterable<Cycle> answered,
  required List<Period> before,
}) {
  final replaced = {...plan.deletedIds, for (final p in plan.updated) p.id};
  final starts = [
    for (final period in before)
      if (!replaced.contains(period.id)) period.start,
    for (final period in plan.updated) period.start,
    for (final period in plan.inserted) period.range.start,
  ]..sort();
  final next = {
    for (var i = 1; i < starts.length; i++) starts[i - 1]: starts[i],
  };
  return [
    for (final cycle in answered)
      if (next[cycle.start] != cycle.nextStart) cycle,
  ];
}

/// Compares the stored periods with the ranges that follow from the records.
/// Both lists must cover the same connected stretch of days.
///
/// - A period keeps its id, note and exclusion while it still has a day.
/// - After a split the first part keeps the id and the note. The exclusion
///   goes to every part, because all of them come from the unusual cycle.
/// - A joined period keeps the first id. It gets all notes, one per line, and
///   is excluded if one of its parts was.
///
/// [entered] is that of [joinedPeriods].
PeriodPlan planPeriods(
  List<Period> before,
  List<DayRange> after, {
  DayRange? entered,
}) {
  final stored = [...before]..sort((a, b) => a.start.compareTo(b.start));
  final sources = [for (final _ in after) <Period>[]];
  final deleted = <Period>[];
  for (final period in stored) {
    final first = after.indexWhere(period.range.overlaps);
    first < 0 ? deleted.add(period) : sources[first].add(period);
  }

  final inserted = <NewPeriod>[];
  final updated = <Period>[];
  final joinedIds = <int>[];
  for (final (i, range) in after.indexed) {
    final touching = stored.where((p) => p.range.overlaps(range)).toList();
    final excluded = touching.any((p) => p.excludedFromPrediction);
    if (sources[i].isEmpty) {
      inserted.add(NewPeriod(range: range, excludedFromPrediction: excluded));
      continue;
    }
    final kept = sources[i].first;
    joinedIds.addAll(sources[i].skip(1).map((p) => p.id));
    if (sources[i].length == 1 &&
        kept.start == range.start &&
        kept.end == range.end &&
        kept.excludedFromPrediction == excluded) {
      continue;
    }
    final notes = sources[i]
        .map((p) => p.note)
        .nonNulls
        .where((note) => note.isNotEmpty);
    updated.add(
      Period(
        id: kept.id,
        start: range.start,
        end: range.end,
        excludedFromPrediction: excluded,
        note: notes.isEmpty ? null : notes.join('\n'),
      ),
    );
  }
  return PeriodPlan(
    inserted: inserted,
    updated: updated,
    deletedIds: [...deleted.map((p) => p.id), ...joinedIds],
    removed: deleted.where((p) => p.hasDetails).toList(),
    merged: joinedPeriods(stored, after, entered: entered),
  );
}

/// Result of a change that can affect periods.
sealed class PeriodResult {
  const PeriodResult();
}

/// The change was written.
class PeriodsSaved extends PeriodResult {
  const PeriodsSaved(this.periods);

  /// The periods that now touch the changed days.
  final List<Period> periods;
}

/// Nothing was written. The same call with `confirmed: true` writes it.
class ConfirmationNeeded extends PeriodResult {
  const ConfirmationNeeded({
    required this.removed,
    required this.merged,
    required this.clearedDays,
    this.unflaggedDays = const [],
    this.endedCycles = const [],
  });

  /// Periods that would disappear together with their note or exclusion.
  final List<Period> removed;

  /// Groups of periods that would become one, see [joinedPeriods].
  final List<List<Period>> merged;

  /// Days whose recorded bleeding contradicts the entered period. Their level
  /// would go back to "not recorded".
  final List<Day> clearedDays;

  /// Days with bleeding marked as "not a period" that contradict the entered
  /// period. Only the mark would go, the level stays.
  final List<Day> unflaggedDays;

  /// Cycles that would end, and with them what the user answered about them.
  final List<Cycle> endedCycles;
}
