import 'package:flutter/widgets.dart';
import 'package:regula/domain/ruler/ruler_data.dart';
import 'package:regula/domain/ruler/ruler_geometry.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/ui/ruler/ruler_sentence.dart';
import 'package:regula/ui/theme/regula_colors.dart';
import 'package:regula/ui/theme/regula_text.dart';

/// Builds a screen reader sentence that replaces [rulerSentence].
typedef RulerSemanticsLabel = String Function(CycleRulerSummary summary);

/// Writes a day number with the digits of the locale.
typedef RulerDayFormatter = String Function(int day);

String _latinDigits(int day) => '$day';

/// One cycle drawn as a ruler: a tick for each day, bars for bleeding, a
/// hatched area for the expected range and a line for today.
///
/// Fills the available width. Follows the reading direction.
class CycleRuler extends StatelessWidget {
  const CycleRuler({
    required this.data,
    this.semanticsLabel,
    this.height = 108,
    this.scaleDays,
    this.showDayNumbers = true,
    this.formatDay = _latinDigits,
    super.key,
  }) : _isEmpty = false;

  /// Faint ticks in the place of a cycle that has not come yet, as in
  /// `Patterns-Empty`. A screen reader skips it.
  CycleRuler.empty({
    required int dayCount,
    required this.height,
    this.scaleDays,
    super.key,
  }) : data = CycleRulerData(dayCount: dayCount),
       semanticsLabel = null,
       showDayNumbers = false,
       formatDay = _latinDigits,
       _isEmpty = true;

  final CycleRulerData data;

  /// Defaults to [rulerSentence].
  final RulerSemanticsLabel? semanticsLabel;

  /// Height at the default text size. Larger text adds the room its day
  /// numbers need, the ruler itself keeps its size.
  final double height;

  /// Day count that fills the width. Defaults to the length of the cycle.
  final int? scaleDays;

  final bool showDayNumbers;
  final RulerDayFormatter formatDay;
  final bool _isEmpty;

  @override
  Widget build(BuildContext context) {
    const fontSize = RulerLabelStyle.defaultFontSize;
    final textScaler = MediaQuery.textScalerOf(context);
    final extra = showDayNumbers ? textScaler.scale(fontSize) - fontSize : 0;

    final colors = context.colors;

    final drawing = SizedBox(
      width: double.infinity,
      height: height + extra,
      child: CustomPaint(
        painter: CycleRulerPainter(
          data: data,
          colors: _isEmpty ? colors.copyWith(tick: colors.line) : colors,
          textDirection: Directionality.of(context),
          scaleDays: scaleDays,
          textScaler: textScaler,
          formatDay: showDayNumbers ? formatDay : null,
        ),
      ),
    );
    if (_isEmpty) return drawing;
    return Semantics(
      container: true,
      image: true,
      label:
          semanticsLabel?.call(data.summary) ??
          rulerSentence(AppLocalizations.of(context), data.summary),
      child: drawing,
    );
  }
}

/// Draws a [RulerGeometry] in the theme colors.
class CycleRulerPainter extends CustomPainter {
  const CycleRulerPainter({
    required this.data,
    required this.colors,
    required this.textDirection,
    required this.scaleDays,
    required this.textScaler,
    required this.formatDay,
  });

  final CycleRulerData data;
  final RegulaColors colors;
  final TextDirection textDirection;
  final int? scaleDays;
  final TextScaler textScaler;

  /// `null` hides the day numbers.
  final RulerDayFormatter? formatDay;

  @override
  void paint(Canvas canvas, Size size) {
    final numbers = <int, TextPainter>{};
    TextPainter numberOf(int day) => numbers[day] ??= TextPainter(
      text: TextSpan(
        text: formatDay!(day),
        style: RegulaText.tab.copyWith(
          fontSize: RulerLabelStyle.defaultFontSize,
          fontWeight: FontWeight.w400,
          color: colors.sub,
        ),
      ),
      textDirection: textDirection,
      textScaler: textScaler,
    )..layout();

    final ruler = RulerGeometry(
      data: data,
      width: size.width,
      height: size.height,
      scaleDays: scaleDays,
      rightToLeft: textDirection == TextDirection.rtl,
      labels: formatDay == null
          ? null
          : RulerLabelStyle(
              fontSize: textScaler.scale(RulerLabelStyle.defaultFontSize),
              measure: (day) => numberOf(day).width,
            ),
    );

    if (ruler.hatch case final hatch?) {
      final area = _rrect(hatch.rect);
      canvas
        ..drawRRect(area, Paint()..color = colors.bloodSoft)
        ..save()
        ..clipRRect(area);
      final stripe = Paint()
        ..color = colors.blood
        ..strokeWidth = RulerHatch.stripeWidth;
      for (final line in hatch.stripes) {
        canvas.drawLine(
          Offset(line.x1, line.y1),
          Offset(line.x2, line.y2),
          stripe,
        );
      }
      canvas.restore();
    }

    final blood = Paint()..color = colors.blood;
    for (final bar in ruler.bars) {
      canvas.drawRRect(_rrect(bar.rect), blood);
    }

    final tickPaint = Paint()..color = colors.tick;
    for (final tick in ruler.ticks) {
      canvas.drawRect(_rrect(tick.rect).outerRect, tickPaint);
    }

    for (final label in ruler.labels) {
      final number = numberOf(label.day);
      number.paint(
        canvas,
        Offset(
          label.left,
          label.baseline -
              number.computeDistanceToActualBaseline(TextBaseline.alphabetic),
        ),
      );
    }

    if (ruler.today case final today?) {
      final ink = Paint()..color = colors.ink;
      canvas
        ..drawRect(_rrect(today.line).outerRect, ink)
        ..drawCircle(Offset(today.dot.x, today.dot.y), today.dot.radius, ink);
    }

    final symptomPaint = Paint()..color = colors.blue;
    for (final dot in ruler.symptoms) {
      canvas.drawCircle(Offset(dot.x, dot.y), dot.radius, symptomPaint);
    }

    for (final number in numbers.values) {
      number.dispose();
    }
  }

  static RRect _rrect(RulerRect r) => RRect.fromRectAndRadius(
    Rect.fromLTWH(r.left, r.top, r.width, r.height),
    Radius.circular(r.radius),
  );

  @override
  bool shouldRepaint(CycleRulerPainter old) =>
      data != old.data ||
      colors != old.colors ||
      textDirection != old.textDirection ||
      scaleDays != old.scaleDays ||
      textScaler != old.textScaler ||
      formatDay != old.formatDay;
}
