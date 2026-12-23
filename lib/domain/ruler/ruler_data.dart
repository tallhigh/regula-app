/// What was recorded about bleeding on one day.
///
/// A day without a record is `null`, which is not the same as [none].
enum RulerBleeding {
  none,
  spotting,
  light,
  medium,
  heavy;

  bool get isBleeding => this != none;
}

/// Size of a symptom dot.
enum RulerSymptomLevel { mild, moderate, strong }

/// The days in which the next period may start.
///
/// Always a range. A single expected day is not allowed.
class RulerExpectedRange {
  const RulerExpectedRange(this.startDay, this.endDay)
    : assert(startDay >= 1, 'days are counted from 1'),
      assert(endDay > startDay, 'a single expected day is never shown');

  final int startDay;
  final int endDay;

  bool contains(int day) => day >= startDay && day <= endDay;
}

/// One cycle as the ruler shows it. Every day number is a cycle day, the first
/// day is 1.
class CycleRulerData {
  CycleRulerData({
    required this.dayCount,
    this.bleeding = const [],
    this.today,
    this.expectedRange,
    this.symptoms = const {},
  }) : assert(dayCount >= 1, 'a cycle has at least one day'),
       assert(bleeding.length <= dayCount, 'bleeding after the last day'),
       assert(
         today == null || (today >= 1 && today <= dayCount),
         'today is outside the ruler',
       ),
       assert(
         expectedRange == null || expectedRange.endDay <= dayCount,
         'the expected range is outside the ruler',
       ),
       assert(
         expectedRange == null || today != null,
         'only a running cycle has an expected range',
       ),
       assert(
         symptoms.keys.every((day) => day >= 1 && day <= dayCount),
         'a symptom is outside the ruler',
       );

  /// Days on the ruler. For a running cycle this reaches the end of the
  /// expected range.
  final int dayCount;

  /// Bleeding by day, day 1 first. A `null` or missing entry has no record.
  final List<RulerBleeding?> bleeding;

  /// Today's cycle day, or `null` for a finished cycle.
  final int? today;

  /// `null` when predictions are off or there are too few cycles.
  final RulerExpectedRange? expectedRange;

  /// Symptom dots by cycle day.
  final Map<int, RulerSymptomLevel> symptoms;

  RulerBleeding? bleedingOn(int day) =>
      day <= bleeding.length ? bleeding[day - 1] : null;

  CycleRulerSummary get summary => CycleRulerSummary(
    dayCount: dayCount,
    today: today,
    bleedingDays: bleeding.where((b) => b?.isBleeding ?? false).length,
    expectedRange: expectedRange,
  );
}

/// The values a screen reader sentence about the ruler is built from.
class CycleRulerSummary {
  const CycleRulerSummary({
    required this.dayCount,
    required this.today,
    required this.bleedingDays,
    required this.expectedRange,
  });

  final int dayCount;
  final int? today;

  /// Days with recorded bleeding of any level, spotting included.
  final int bleedingDays;

  final RulerExpectedRange? expectedRange;
}
