import 'dart:math' as math;

import 'package:regula/domain/ruler/ruler_data.dart';

/// An axis aligned rectangle with rounded corners.
class RulerRect {
  const RulerRect(
    this.left,
    this.top,
    this.width,
    this.height, {
    this.radius = 0,
  });

  final double left;
  final double top;
  final double width;
  final double height;
  final double radius;

  double get right => left + width;
  double get bottom => top + height;
  double get centerX => left + width / 2;
}

class RulerLine {
  const RulerLine(this.x1, this.y1, this.x2, this.y2);

  final double x1;
  final double y1;
  final double x2;
  final double y2;
}

/// A day with no bleeding to show.
class RulerTick {
  const RulerTick({
    required this.day,
    required this.rect,
    required this.isLong,
    required this.isRecorded,
  });

  final int day;
  final RulerRect rect;
  final bool isLong;

  /// False when the day has no bleeding record at all.
  final bool isRecorded;
}

class RulerBar {
  const RulerBar({required this.day, required this.level, required this.rect});

  final int day;
  final RulerBleeding level;
  final RulerRect rect;
}

class RulerDot {
  const RulerDot({
    required this.day,
    required this.x,
    required this.y,
    required this.radius,
  });

  final int day;
  final double x;
  final double y;
  final double radius;
}

/// The hatched area of the expected range.
class RulerHatch {
  const RulerHatch({required this.rect, required this.stripes});

  final RulerRect rect;

  /// Center lines of the stripes. They start and end outside [rect], so clip
  /// them to it.
  final List<RulerLine> stripes;

  static const double stripeWidth = 2;
}

class RulerToday {
  const RulerToday({required this.day, required this.line, required this.dot});

  final int day;
  final RulerRect line;
  final RulerDot dot;
}

class RulerLabel {
  const RulerLabel({
    required this.day,
    required this.centerX,
    required this.baseline,
    required this.width,
  });

  final int day;
  final double centerX;
  final double baseline;
  final double width;

  double get left => centerX - width / 2;
  double get right => centerX + width / 2;
}

/// The row of day numbers under the ruler.
class RulerLabelStyle {
  const RulerLabelStyle({this.fontSize = defaultFontSize, this.measure});

  static const double defaultFontSize = 12;

  final double fontSize;

  /// Width of the drawn number for a day. Without it a digit counts as 0.6 em,
  /// the width of the digits in IBM Plex Sans.
  final double Function(int day)? measure;

  /// Space under the ticks. 20 at the default font size.
  double get bandHeight => fontSize + 8;

  double get _baselineOffset => fontSize + 5;

  double widthOf(int day) =>
      measure?.call(day) ?? '$day'.length * fontSize * 0.6;
}

/// Places every shape of the ruler. Has no Flutter import, so the PDF report
/// and the home screen widget can draw the same ruler.
///
/// The numbers come from the SVG rulers in `design/html`. Coordinates start at
/// the top left corner and y grows downwards.
class RulerGeometry {
  const RulerGeometry._({
    required this.pitch,
    required this.baseline,
    required this.hatch,
    required this.bars,
    required this.ticks,
    required this.labels,
    required this.symptoms,
    required this.today,
  });

  /// [scaleDays] is the day count that fills [width]. Rulers under each other
  /// share the longest cycle, so a day is equally wide in all of them.
  ///
  /// [labels] is `null` for a ruler without day numbers.
  factory RulerGeometry({
    required CycleRulerData data,
    required double width,
    required double height,
    int? scaleDays,
    bool rightToLeft = false,
    RulerLabelStyle? labels = const RulerLabelStyle(),
  }) {
    final days = scaleDays ?? data.dayCount;
    assert(days >= data.dayCount, 'the cycle is longer than the scale');

    final pitch = (width - 2 * _edge) / days;
    final top = labels == null ? 4.0 : 6.0;
    final baseline = height - (labels?.bandHeight ?? 2);
    final plot = baseline - top;

    double centerOf(int day) {
      final x = _edge + (day - 0.5) * pitch;
      return rightToLeft ? width - x : x;
    }

    RulerRect column(int day, double w, double h, {double radius = 0}) =>
        RulerRect(centerOf(day) - w / 2, baseline - h, w, h, radius: radius);

    final bars = <RulerBar>[];
    final ticks = <RulerTick>[];
    final barWidth = math.max(_minBarWidth, pitch * 0.72);
    for (var day = 1; day <= data.dayCount; day++) {
      final level = data.bleedingOn(day);
      if (level != null && level.isBleeding) {
        bars.add(
          RulerBar(
            day: day,
            level: level,
            rect: column(
              day,
              barWidth,
              plot * _barHeight(level),
              radius: math.min(2, barWidth / 2),
            ),
          ),
        );
      } else if (!(data.expectedRange?.contains(day) ?? false)) {
        final isLong = day % 7 == 0;
        ticks.add(
          RulerTick(
            day: day,
            rect: column(day, _tickWidth, plot * (isLong ? 0.4 : 0.26)),
            isLong: isLong,
            isRecorded: level != null,
          ),
        );
      }
    }

    final today = data.today;
    return RulerGeometry._(
      pitch: pitch,
      baseline: baseline,
      hatch: switch (data.expectedRange) {
        null => null,
        final range => _hatch(
          range,
          centerOf: centerOf,
          pitch: pitch,
          baseline: baseline,
          // 42 percent of the ruler height at the default label size.
          height: 0.42 * (plot + (labels == null ? 6 : 26)),
        ),
      },
      bars: bars,
      ticks: ticks,
      labels: labels == null
          ? const []
          : _labels(
              data.dayCount,
              labels,
              width: width,
              baseline: baseline + labels._baselineOffset,
              centerOf: centerOf,
            ),
      symptoms: [
        for (final MapEntry(key: day, value: level) in data.symptoms.entries)
          RulerDot(
            day: day,
            x: centerOf(day),
            y: top + plot * 0.28,
            radius: switch (level) {
              RulerSymptomLevel.mild => 2.2,
              RulerSymptomLevel.moderate => 3,
              RulerSymptomLevel.strong => 3.8,
            },
          ),
      ],
      today: today == null
          ? null
          : RulerToday(
              day: today,
              line: column(today, 3, baseline - 8),
              dot: RulerDot(day: today, x: centerOf(today), y: 7, radius: 6),
            ),
    );
  }

  /// Free space at both ends.
  static const double _edge = 4;
  static const double _tickWidth = 1.5;
  static const double _minBarWidth = 3;

  /// Width of one day.
  final double pitch;

  /// Lower end of the ticks and bars.
  final double baseline;

  // In drawing order.
  final RulerHatch? hatch;
  final List<RulerBar> bars;
  final List<RulerTick> ticks;
  final List<RulerLabel> labels;
  final RulerToday? today;
  final List<RulerDot> symptoms;

  static double _barHeight(RulerBleeding level) => switch (level) {
    RulerBleeding.none => 0,
    RulerBleeding.spotting => 0.475,
    RulerBleeding.light => 0.65,
    RulerBleeding.medium => 0.825,
    RulerBleeding.heavy => 1,
  };

  static RulerHatch _hatch(
    RulerExpectedRange range, {
    required double Function(int day) centerOf,
    required double pitch,
    required double baseline,
    required double height,
  }) {
    final a = centerOf(range.startDay);
    final b = centerOf(range.endDay);
    final rect = RulerRect(
      math.min(a, b) - pitch / 2,
      baseline - height,
      (a - b).abs() + pitch,
      height,
      radius: 3,
    );

    // Stripes are 2 wide and repeat every 7, measured across them. They rise
    // to the right at 45 degrees, so x + y is constant along a stripe.
    const period = 7 * math.sqrt2;
    const first = RulerHatch.stripeWidth / 2 * math.sqrt2;
    final y1 = rect.top - RulerHatch.stripeWidth;
    final y2 = rect.bottom + RulerHatch.stripeWidth;
    final from = ((rect.left + y1 - first) / period).floor();
    final to = ((rect.right + y2 - first) / period).ceil();
    return RulerHatch(
      rect: rect,
      stripes: [
        for (var i = from; i <= to; i++)
          RulerLine(first + i * period - y1, y1, first + i * period - y2, y2),
      ],
    );
  }

  /// Every 7th day up to 60 days, every 14th day above. Large text or a very
  /// long cycle doubles the step until the numbers fit.
  static List<RulerLabel> _labels(
    int dayCount,
    RulerLabelStyle style, {
    required double width,
    required double baseline,
    required double Function(int day) centerOf,
  }) {
    const minGap = 4.0;
    for (var step = dayCount > 60 ? 14 : 7; ; step *= 2) {
      final labels = <RulerLabel>[];
      for (var day = step; day <= dayCount; day += step) {
        final w = style.widthOf(day);
        labels.add(
          RulerLabel(
            day: day,
            // A wide number at the end moves inwards instead of being cut.
            centerX: math.max(w / 2, math.min(width - w / 2, centerOf(day))),
            baseline: baseline,
            width: w,
          ),
        );
      }
      final fits = Iterable<int>.generate(math.max(0, labels.length - 1))
          .every((i) {
            final a = labels[i];
            final b = labels[i + 1];
            return (a.centerX - b.centerX).abs() >=
                (a.width + b.width) / 2 + minGap;
          });
      if (fits) return labels;
    }
  }
}
