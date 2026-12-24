import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/core/regional_format.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/records.dart';
import 'package:regula/features/calendar/calendar_data.dart';
import 'package:regula/features/calendar/calendar_texts.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/ui/components/month_picker.dart';
import 'package:regula/ui/theme/regula_colors.dart';
import 'package:regula/ui/theme/regula_metrics.dart';
import 'package:regula/ui/theme/regula_text.dart';

const double _rowGap = 2;
const double _symptomHeight = 4;

/// Text is laid out in whole pixels.
double _lineHeight(TextScaler scaler, TextStyle style) =>
    (scaler.scale(style.fontSize!) * style.height!).ceilToDouble();

/// The sizes that decide which part of a month is on the screen.
class MonthMetrics {
  MonthMetrics(BuildContext context) : this._(MediaQuery.textScalerOf(context));

  MonthMetrics._(TextScaler scaler)
    : heading = _lineHeight(scaler, RegulaText.button) + RegulaSpace.x8,
      cell = math.max(
        RegulaSpace.touchTarget,
        _lineHeight(scaler, RegulaText.body) +
            _rowGap +
            _symptomHeight +
            // Keeps the bar off the outline of today.
            RegulaSpace.x8,
      );

  /// With the gap below it.
  final double heading;

  final double cell;

  /// From the top of the month to the end of the week with [last].
  double heightTo(Day last, int firstWeekday) {
    final empty = emptyDaysBefore(Day(last.year, last.month, 1), firstWeekday);
    final rows = (empty + last.day + 6) ~/ 7;
    return heading + rows * cell + (rows - 1) * _rowGap;
  }
}

/// One month of the calendar.
class CalendarMonth extends StatelessWidget {
  const CalendarMonth({
    required this.month,
    required this.days,
    required this.today,
    required this.expected,
    required this.periods,
    required this.format,
    required this.onDay,
    required this.onLongPress,
    super.key,
  });

  /// See [monthIndex].
  final int month;

  final ValueListenable<List<CalendarDay>?> days;
  final Day today;
  final DayRange? expected;

  /// The periods with a day in this month.
  final List<Period> periods;

  final RegionalFormat format;
  final ValueChanged<Day> onDay;
  final ValueChanged<Day> onLongPress;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final cell = MonthMetrics(context).cell;
    final first = firstDayOf(month);
    final length = daysIn(first);
    final empty = emptyDaysBefore(first, format.firstDayOfWeek);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      spacing: RegulaSpace.x8,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: RegulaSpace.screen),
          child: Semantics(
            header: true,
            child: Text(
              format.monthYear(first.year, first.month),
              style: RegulaText.button.copyWith(color: colors.ink),
            ),
          ),
        ),
        LayoutBuilder(
          builder: (context, constraints) => Padding(
            padding: EdgeInsets.symmetric(
              horizontal: weekEdge(constraints.maxWidth, RegulaSpace.screen),
            ),
            child: Material(
              type: MaterialType.transparency,
              child: ValueListenableBuilder(
                valueListenable: days,
                builder: (context, records, _) => Column(
                  spacing: _rowGap,
                  children: [
                    for (var start = -empty; start < length; start += 7)
                      Row(
                        children: [
                          for (var i = start; i < start + 7; i++)
                            Expanded(
                              child: i < 0 || i >= length
                                  ? const SizedBox.shrink()
                                  : SizedBox(
                                      height: cell,
                                      child: _day(
                                        context,
                                        first.addDays(i),
                                        records?[i],
                                      ),
                                    ),
                            ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _day(BuildContext context, Day day, CalendarDay? record) {
    final l10n = AppLocalizations.of(context);
    final isExpected = expected?.contains(day) ?? false;
    final open = day <= today;
    void press() => onDay(day);
    void longPress() => onLongPress(day);
    return Semantics(
      key: ValueKey(day),
      container: true,
      excludeSemantics: true,
      button: true,
      enabled: open,
      label: spokenDay(
        l10n,
        format,
        day,
        record,
        today: today,
        expected: expected,
      ),
      onTap: open ? press : null,
      // A long press is hard to do with a screen reader, so it has a name in
      // the list of actions.
      customSemanticsActions: open
          ? {
              CustomSemanticsAction(
                label: periods.any((period) => period.range.contains(day))
                    ? l10n.calendarDayEditPeriod
                    : l10n.todayAddPeriod,
              ): longPress,
            }
          : null,
      child: InkWell(
        onTap: open ? press : null,
        onLongPress: open ? longPress : null,
        borderRadius: BorderRadius.circular(RegulaRadius.cell),
        child: _DayCell(
          text: format.number(day.day),
          record: record ?? CalendarDay.empty,
          isToday: day == today,
          isExpected: isExpected,
        ),
      ),
    );
  }
}

/// A filled block is bleeding, hatching the expected range, a bar a symptom
/// and an outline today. So each has a shape of its own. Bleeding in the range
/// is a block with hatching above and below, so that no single day of the range stands
/// out.
class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.text,
    required this.record,
    required this.isToday,
    required this.isExpected,
  });

  final String text;
  final CalendarDay record;
  final bool isToday;
  final bool isExpected;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final isBleeding = record.isBleeding;
    // Keeps the text readable on the hatching.
    final patch = isExpected && !isBleeding
        ? BoxDecoration(
            color: colors.bloodSoft,
            borderRadius: BorderRadius.circular(4),
          )
        : const BoxDecoration();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 1.5),
      child: CustomPaint(
        painter: isBleeding || isExpected || isToday
            ? DayMarkPainter(
                fill: isExpected
                    ? colors.bloodSoft
                    : isBleeding
                    ? colors.blood
                    : null,
                stripe: isExpected ? colors.blood : null,
                core: isExpected && isBleeding ? colors.blood : null,
                outline: isToday ? colors.ink : null,
              )
            : null,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: _rowGap,
          children: [
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: DecoratedBox(
                  decoration: patch,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Text(
                      text,
                      style: RegulaText.body.copyWith(
                        fontWeight: isBleeding || isToday
                            ? FontWeight.w600
                            : null,
                        color: isBleeding ? colors.onBlood : colors.ink,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (record.symptom case final symptom?)
              SymptomBar(
                width: 4 + 4.0 * math.max(1, symptom),
                color: isBleeding ? colors.onBlood : colors.blue,
              )
            else
              const SizedBox(height: _symptomHeight),
          ],
        ),
      ),
    );
  }
}

class SymptomBar extends StatelessWidget {
  const SymptomBar({required this.width, required this.color, super.key});

  final double width;
  final Color color;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    height: _symptomHeight,
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(2),
      ),
    ),
  );
}

/// The background of a day, also used in the legend.
class DayMarkPainter extends CustomPainter {
  const DayMarkPainter({
    this.fill,
    this.stripe,
    this.core,
    this.outline,
    this.radius = RegulaRadius.cell,
    this.stripeStep = 7,
  });

  final Color? fill;
  final Color? stripe;

  /// A block on the stripes that leaves them above and below it. It has the
  /// full width, so that large digits stay on it.
  final Color? core;
  final Color? outline;
  final double radius;

  /// Distance between two stripes, across them.
  final double stripeStep;

  static const double _stripeWidth = 1.5;
  static const double _outlineWidth = 2.5;

  /// Less inside the outline, where the symptom bar needs the room.
  double get _coreInset => outline == null ? 6 : 2.5;

  @override
  void paint(Canvas canvas, Size size) {
    final box = Offset.zero & size;
    if (fill case final fill?) {
      // A gap keeps the outline apart from the red block.
      final gap = outline == null ? 0.0 : _outlineWidth + 1.5;
      final area = RRect.fromRectAndRadius(
        box.deflate(gap),
        Radius.circular(radius - gap),
      );
      canvas.drawRRect(area, Paint()..color = fill);
      if (stripe case final stripe?) {
        final paint = Paint()
          ..color = stripe
          ..strokeWidth = _stripeWidth;
        canvas
          ..save()
          ..clipRRect(area);
        for (
          var sum = _stripeWidth / 2 * math.sqrt2;
          sum < size.width + size.height;
          sum += stripeStep * math.sqrt2
        ) {
          canvas.drawLine(Offset(sum + 2, -2), Offset(-2, sum + 2), paint);
        }
        if (core case final core?) {
          canvas.drawRect(
            Rect.fromLTRB(
              area.left,
              area.top + _coreInset,
              area.right,
              area.bottom - _coreInset,
            ),
            Paint()..color = core,
          );
        }
        canvas.restore();
      }
    }
    if (outline case final outline?) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          box.deflate(_outlineWidth / 2),
          Radius.circular(radius - _outlineWidth / 2),
        ),
        Paint()
          ..color = outline
          ..style = PaintingStyle.stroke
          ..strokeWidth = _outlineWidth,
      );
    }
  }

  @override
  bool shouldRepaint(DayMarkPainter old) =>
      old.fill != fill ||
      old.stripe != stripe ||
      old.core != core ||
      old.outline != outline ||
      old.radius != radius ||
      old.stripeStep != stripeStep;
}
