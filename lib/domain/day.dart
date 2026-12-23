/// A calendar day without a time or a time zone.
///
/// The arithmetic runs on whole days in UTC, so clock changes on the phone
/// never add or lose a day.
class Day implements Comparable<Day> {
  /// Throws an [ArgumentError] if the day does not exist in the calendar.
  factory Day(int year, int month, int day) {
    final value = DateTime.utc(year, month, day);
    if (value.year != year || value.month != month || value.day != day) {
      throw ArgumentError('Not a calendar day');
    }
    return Day._(value);
  }

  const Day._(this._utc);

  /// The calendar date shown by [time], whatever its time zone is.
  factory Day.fromDateTime(DateTime time) =>
      Day(time.year, time.month, time.day);

  /// Reads `YYYY-MM-DD`. The error text never contains the input.
  factory Day.parse(String iso) {
    final match = _format.firstMatch(iso);
    if (match == null) throw const FormatException('Not a YYYY-MM-DD day');
    try {
      return Day(
        int.parse(match[1]!),
        int.parse(match[2]!),
        int.parse(match[3]!),
      );
    } on ArgumentError {
      throw const FormatException('Not a calendar day');
    }
  }

  static final _format = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$');

  final DateTime _utc;

  int get year => _utc.year;
  int get month => _utc.month;
  int get day => _utc.day;

  /// `YYYY-MM-DD`, the stored form.
  String get iso => _utc.toIso8601String().substring(0, 10);

  Day addDays(int days) => Day._(_utc.add(Duration(days: days)));

  /// Whole days from [other] to this day.
  int difference(Day other) => _utc.difference(other._utc).inDays;

  bool operator <(Day other) => compareTo(other) < 0;
  bool operator <=(Day other) => compareTo(other) <= 0;
  bool operator >(Day other) => compareTo(other) > 0;
  bool operator >=(Day other) => compareTo(other) >= 0;

  @override
  int compareTo(Day other) => _utc.compareTo(other._utc);

  @override
  bool operator ==(Object other) => other is Day && other._utc == _utc;

  @override
  int get hashCode => _utc.hashCode;

  @override
  String toString() => iso;
}

/// A stretch of days, both ends included.
class DayRange {
  const DayRange(this.start, this.end);

  final Day start;
  final Day end;

  bool contains(Day day) => day >= start && day <= end;

  bool overlaps(DayRange other) => start <= other.end && end >= other.start;

  /// The common days. Both ranges must overlap.
  DayRange intersection(DayRange other) => DayRange(
    start > other.start ? start : other.start,
    end < other.end ? end : other.end,
  );

  /// From the earlier start to the later end.
  DayRange span(DayRange other) => DayRange(
    start < other.start ? start : other.start,
    end > other.end ? end : other.end,
  );

  Iterable<Day> get days sync* {
    for (var day = start; day <= end; day = day.addDays(1)) {
      yield day;
    }
  }
}
