import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:regula/core/regional_format.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/ui/components/regula_icon.dart';
import 'package:regula/ui/components/regula_icon_button.dart';
import 'package:regula/ui/theme/regula_colors.dart';
import 'package:regula/ui/theme/regula_metrics.dart';
import 'package:regula/ui/theme/regula_text.dart';

/// One month on a card, to pick the day on which a period started.
///
/// The picked day is red, so this is only for days of bleeding.
class PeriodDayPicker extends StatelessWidget {
  const PeriodDayPicker({
    required this.semanticLabel,
    required this.month,
    required this.selected,
    required this.lastDay,
    required this.format,
    required this.onMonthChanged,
    required this.onSelected,
    super.key,
  });

  /// Names the whole calendar for the screen reader.
  final String semanticLabel;

  /// Any day of the month to show.
  final Day month;

  final Day? selected;

  /// Later days and months cannot be chosen.
  final Day lastDay;

  final RegionalFormat format;

  /// Gets the first day of the new month.
  final ValueChanged<Day> onMonthChanged;

  final ValueChanged<Day> onSelected;

  static const double _rowGap = 2;

  static List<String> _weekdays(AppLocalizations l10n) => [
    l10n.weekdayMonday,
    l10n.weekdayTuesday,
    l10n.weekdayWednesday,
    l10n.weekdayThursday,
    l10n.weekdayFriday,
    l10n.weekdaySaturday,
    l10n.weekdaySunday,
  ];

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.colors;
    final first = Day(month.year, month.month, 1);
    final next = first.addDays(31);
    final nextFirst = Day(next.year, next.month, 1);
    final before = first.addDays(-1);
    final length = nextFirst.difference(first);

    final firstWeekday = format.firstDayOfWeek;
    final empty =
        (DateTime.utc(first.year, first.month).weekday - firstWeekday) % 7;
    final names = _weekdays(l10n);

    Widget row(List<Widget> cells) =>
        Row(children: [for (final cell in cells) Expanded(child: cell)]);

    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: semanticLabel,
      child: Material(
        color: colors.card,
        borderRadius: BorderRadius.circular(RegulaRadius.card),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: RegulaSpace.card),
          child: LayoutBuilder(
            builder: (context, constraints) {
              // Seven touch targets come before the empty edge.
              final edge = math.max(
                0.0,
                math.min(
                  RegulaSpace.card,
                  (constraints.maxWidth - 7 * RegulaSpace.touchTarget) / 2,
                ),
              );
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                spacing: RegulaSpace.x8,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: RegulaSpace.card,
                    ),
                    child: Row(
                      spacing: RegulaSpace.x12,
                      children: [
                        RegulaIconButton(
                          glyph: RegulaGlyph.back,
                          semanticLabel: l10n.previousMonth,
                          onCard: true,
                          onPressed: () =>
                              onMonthChanged(Day(before.year, before.month, 1)),
                        ),
                        Expanded(
                          child: Semantics(
                            header: true,
                            liveRegion: true,
                            child: Text(
                              format.monthYear(first.year, first.month),
                              textAlign: TextAlign.center,
                              style: RegulaText.button.copyWith(
                                color: colors.ink,
                              ),
                            ),
                          ),
                        ),
                        RegulaIconButton(
                          glyph: RegulaGlyph.forward,
                          semanticLabel: l10n.nextMonth,
                          onCard: true,
                          onPressed: nextFirst > lastDay
                              ? null
                              : () => onMonthChanged(nextFirst),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: edge),
                    // Each day says its whole date.
                    child: ExcludeSemantics(
                      child: row([
                        for (var i = 0; i < 7; i++)
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              names[(firstWeekday - 1 + i) % 7],
                              style: RegulaText.label.copyWith(
                                color: colors.sub,
                              ),
                            ),
                          ),
                      ]),
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: edge),
                    child: Column(
                      spacing: _rowGap,
                      children: [
                        for (var start = -empty; start < length; start += 7)
                          row([
                            for (var i = start; i < start + 7; i++)
                              i < 0 || i >= length
                                  ? const SizedBox.shrink()
                                  : _day(context, first.addDays(i)),
                          ]),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _day(BuildContext context, Day day) {
    final colors = context.colors;
    final picked = day == selected;
    final open = day <= lastDay;
    return Semantics(
      container: true,
      button: true,
      enabled: open,
      selected: picked,
      label: format.date(day.year, day.month, day.day),
      child: Material(
        color: picked ? colors.blood : Colors.transparent,
        borderRadius: BorderRadius.circular(RegulaRadius.option),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: open ? () => onSelected(day) : null,
          child: SizedBox(
            height: RegulaSpace.touchTarget,
            child: ExcludeSemantics(
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    format.number(day.day),
                    style: RegulaText.body.copyWith(
                      fontWeight: picked ? FontWeight.w600 : null,
                      color: picked
                          ? colors.onBlood
                          : open
                          ? colors.ink
                          : colors.tick,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
