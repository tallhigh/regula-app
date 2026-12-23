import 'package:regula/domain/day.dart';
import 'package:regula/domain/records.dart';

/// An entry that has no id yet, with the days that carry its marks.
class NewEntry {
  const NewEntry(this.range, this.marks);

  final DayRange range;
  final Set<Day> marks;
}

/// How the stored entries change when a period is entered, moved or deleted.
class EntryPlan {
  const EntryPlan({
    required this.droppedIds,
    required this.created,
    required this.unmarked,
  });

  /// Entries to delete together with all their marks.
  final List<int> droppedIds;

  /// Entries to write after that.
  final List<NewEntry> created;

  /// Days that had a mark and have none any more.
  final Set<Day> unmarked;
}

/// Works out the entries after [removed] is taken away and [added] is entered.
/// Moving a period does both at once.
///
/// An entry is the range a user entered by hand. Entries never overlap. The
/// entries of a period are those whose range has a day in common with it,
/// even if no mark is left on these days.
///
/// - Taking a period away ends all its entries with their marks, also those a
///   "none" hides. What another period covers of them stays as an entry for
///   that period. Marks in [added] stay too.
/// - The new entry covers [added], the [periods] with a day in [added], and
///   every entry that overlaps this.
/// - All other entries stay as they are.
///
/// [marks] are the entry ids by day, [newMarks] the days to mark.
EntryPlan planEntries({
  required List<PeriodEntry> entries,
  required Map<Day, int> marks,
  required List<Period> periods,
  Period? removed,
  DayRange? added,
  Iterable<Day> newMarks = const [],
}) {
  Set<Day> marksOf(PeriodEntry entry) => {
    for (final MapEntry(key: day, value: id) in marks.entries)
      if (id == entry.id) day,
  };
  final others = periods.where((p) => p.id != removed?.id);

  final dropped = <PeriodEntry>[];
  final untouched = <PeriodEntry>[];
  final created = <NewEntry>[];
  final ownMarks = {...newMarks};
  for (final entry in entries) {
    if (removed == null || !entry.range.overlaps(removed.range)) {
      untouched.add(entry);
      continue;
    }
    dropped.add(entry);
    final days = marksOf(entry);
    for (final other in others.where((p) => p.range.overlaps(entry.range))) {
      final part = other.range.intersection(entry.range);
      created.add(NewEntry(part, days.where(part.contains).toSet()));
    }
    if (added != null) ownMarks.addAll(days.where(added.contains));
  }

  if (added != null) {
    final covered = others
        .map((p) => p.range)
        .where(added.overlaps)
        .fold(added, (all, range) => all.span(range));
    var range = covered;
    created.removeWhere((entry) {
      if (!entry.range.overlaps(covered)) return false;
      range = range.span(entry.range);
      ownMarks.addAll(entry.marks);
      return true;
    });
    for (final entry in untouched.where((e) => e.range.overlaps(covered))) {
      range = range.span(entry.range);
      ownMarks.addAll(marksOf(entry));
      dropped.add(entry);
    }
    created.add(NewEntry(range, ownMarks));
  }

  final kept = {for (final entry in created) ...entry.marks};
  return EntryPlan(
    droppedIds: [for (final entry in dropped) entry.id],
    created: created,
    unmarked: {
      for (final entry in dropped)
        for (final day in marksOf(entry))
          if (!kept.contains(day)) day,
    },
  );
}
