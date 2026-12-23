import 'package:regula/domain/day.dart';

/// A time on the clock, without a day and without a time zone.
class ClockTime implements Comparable<ClockTime> {
  const ClockTime(this.hour, this.minute)
    : assert(hour >= 0 && hour < 24 && minute >= 0 && minute < 60);

  final int hour;
  final int minute;

  @override
  int compareTo(ClockTime other) =>
      (hour * 60 + minute).compareTo(other.hour * 60 + other.minute);

  @override
  bool operator ==(Object other) =>
      other is ClockTime && other.hour == hour && other.minute == minute;

  @override
  int get hashCode => Object.hash(hour, minute);

  /// `HH:MM`.
  @override
  String toString() =>
      '${'$hour'.padLeft(2, '0')}:${'$minute'.padLeft(2, '0')}';
}

/// What a calendar and a clock on the wall show. Turning it into an instant is
/// left to the platform, which knows the time zone of that day.
class LocalMoment implements Comparable<LocalMoment> {
  const LocalMoment(this.day, this.time);

  factory LocalMoment.fromDateTime(DateTime time) =>
      LocalMoment(Day.fromDateTime(time), ClockTime(time.hour, time.minute));

  final Day day;
  final ClockTime time;

  @override
  int compareTo(LocalMoment other) =>
      day == other.day ? time.compareTo(other.time) : day.compareTo(other.day);

  @override
  bool operator ==(Object other) =>
      other is LocalMoment && other.day == day && other.time == time;

  @override
  int get hashCode => Object.hash(day, time);

  /// `YYYY-MM-DDTHH:MM`, the form the platforms get.
  @override
  String toString() => '${day.iso}T$time';
}

/// How many days the daily reminder is planned ahead. iOS keeps at most 64
/// planned notifications of an app.
const reminderDays = 30;

/// The next [reminderDays] moments of a daily reminder. It starts tomorrow if
/// [time] is over today or [skipToday] is set. The number stays the same then,
/// so the plan looks alike for both reasons.
///
/// [planned] is the plan so far. The platform takes out what it has shown. So
/// if today is still in it after [time], the alarm has not come yet and must stay.
List<LocalMoment> dailyReminders({
  required LocalMoment now,
  required ClockTime time,
  required bool skipToday,
  List<LocalMoment> planned = const [],
}) {
  final startsToday =
      !skipToday &&
      (now.time.compareTo(time) < 0 ||
          planned.contains(LocalMoment(now.day, time)));
  final first = startsToday ? now.day : now.day.addDays(1);
  return [
    for (var i = 0; i < reminderDays; i++) LocalMoment(first.addDays(i), time),
  ];
}

/// Whether today was taken out of a plan made for [time]: the time is still to
/// come, but the plan starts later. An empty plan says nothing.
bool isTodaySkipped({
  required List<LocalMoment> planned,
  required LocalMoment now,
  required ClockTime time,
}) =>
    planned.isNotEmpty &&
    now.time.compareTo(time) < 0 &&
    planned.every((moment) => moment.day != now.day);

/// The one reminder two days before a trial ends on [trialEnd], at noon. Null
/// if that moment is over.
LocalMoment? trialEndReminder({
  required Day trialEnd,
  required LocalMoment now,
}) {
  final moment = LocalMoment(trialEnd.addDays(-2), const ClockTime(12, 0));
  return moment.compareTo(now) > 0 ? moment : null;
}
