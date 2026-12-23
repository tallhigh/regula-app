import 'package:regula/domain/day.dart';
import 'package:regula/domain/records.dart';

/// Days between two bleeding days of one period: at most one is empty.
const _reach = 2;

/// A period that has no id yet.
class NewPeriod {
  const NewPeriod({
    required this.start,
    required this.end,
    required this.excludedFromPrediction,
    this.note,
  });

  final Day start;
  final Day end;
  final bool excludedFromPrediction;
  final String? note;
}

/// What has to be written after a bleeding record changed.
class PeriodChanges {
  const PeriodChanges({
    this.inserted = const [],
    this.updated = const [],
    this.deletedIds = const [],
  });

  final List<NewPeriod> inserted;
  final List<Period> updated;
  final List<int> deletedIds;

  bool get isEmpty => inserted.isEmpty && updated.isEmpty && deletedIds.isEmpty;
}

/// Works out how [periods] change when the bleeding of [day] becomes [level].
///
/// [bleeding] holds the records before the change. Only the periods connected
/// to [day] are looked at, all others stay as they are.
///
/// - Bleeding days with at most one empty day between them are one period.
/// - A period starts on a day with more than spotting. Spotting after that
///   day belongs to the period, spotting before it does not.
/// - Days of a period entered by hand count as bleeding until the user
///   records something else for them.
PeriodChanges updatePeriods({
  required List<Period> periods,
  required Map<Day, Bleeding> bleeding,
  required Day day,
  required Bleeding? level,
}) {
  final before = bleeding[day];
  if (before == level) return const PeriodChanges();

  bool bled(Day d) => (bleeding[d] ?? Bleeding.none) != Bleeding.none;

  // The connected stretch around the changed day.
  var low = day;
  var high = day;
  final connected = <Period>[];
  final rest = [...periods];
  for (var grew = true; grew;) {
    grew = false;
    for (var step = 1; step <= _reach; step++) {
      if (bled(low.addDays(-step))) {
        low = low.addDays(-step);
        grew = true;
      }
      if (bled(high.addDays(step))) {
        high = high.addDays(step);
        grew = true;
      }
    }
    for (final period in [...rest]) {
      final end = _lastDay(period);
      if (period.start > high.addDays(_reach) || end < low.addDays(-_reach)) {
        continue;
      }
      rest.remove(period);
      connected.add(period);
      if (period.start < low) low = period.start;
      if (end > high) high = end;
      grew = true;
    }
  }
  connected.sort((a, b) => a.start.compareTo(b.start));

  // Days that belong to a period only because the user entered it by hand.
  final byHand = <Day>{};
  for (final period in connected) {
    final end = _lastDay(period);
    for (var d = period.start; d <= end; d = d.addDays(1)) {
      final isGap =
          d > period.start &&
          d < end &&
          bled(d.addDays(-1)) &&
          bled(d.addDays(1));
      final recorded = bleeding[d];
      if (recorded == null && !isGap ||
          recorded == Bleeding.spotting && d == period.start) {
        byHand.add(d);
      }
    }
  }

  // Group the days again.
  final spans = <_Span>[];
  for (var d = low; d <= high; d = d.addDays(1)) {
    final recorded = d == day ? level : bleeding[d];
    final flow = recorded == null || recorded == Bleeding.spotting
        ? byHand.contains(d)
        : recorded != Bleeding.none;
    if (!flow && recorded != Bleeding.spotting) continue;
    if (spans.isNotEmpty && d.difference(spans.last.end) <= _reach) {
      spans.last.end = d;
    } else if (flow) {
      spans.add(_Span(d));
    }
  }

  // Carry ids, notes and exclusions over.
  final deleted = <int>[];
  for (final period in connected) {
    final overlapping = spans.where(
      (s) => s.start <= _lastDay(period) && s.end >= period.start,
    );
    if (overlapping.isEmpty) {
      deleted.add(period.id);
      continue;
    }
    overlapping.first.sources.add(period);
    if (period.excludedFromPrediction) {
      for (final span in overlapping) {
        span.excluded = true;
      }
    }
  }

  final inserted = <NewPeriod>[];
  final updated = <Period>[];
  for (final span in spans) {
    if (span.sources.isEmpty) {
      inserted.add(
        NewPeriod(
          start: span.start,
          end: span.end,
          excludedFromPrediction: span.excluded,
        ),
      );
      continue;
    }
    final kept = span.sources.first;
    deleted.addAll(span.sources.skip(1).map((p) => p.id));
    if (span.sources.length == 1 &&
        kept.start == span.start &&
        _lastDay(kept) == span.end &&
        kept.excludedFromPrediction == span.excluded) {
      continue;
    }
    final notes = span.sources.map((p) => p.note).nonNulls;
    updated.add(
      Period(
        id: kept.id,
        start: span.start,
        end: span.end,
        excludedFromPrediction: span.excluded,
        note: notes.isEmpty ? null : notes.join('\n'),
      ),
    );
  }
  return PeriodChanges(
    inserted: inserted,
    updated: updated,
    deletedIds: deleted,
  );
}

Day _lastDay(Period period) => period.end ?? period.start;

class _Span {
  _Span(this.start) : end = start;

  final Day start;
  Day end;
  bool excluded = false;
  final List<Period> sources = [];
}
