import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/core/regional_format.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/features/calendar/calendar_data.dart';
import 'package:regula/features/calendar/calendar_month.dart';
import 'package:regula/features/period/period_changes.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/ui/components/month_picker.dart';
import 'package:regula/ui/components/regula_button.dart';
import 'package:regula/ui/components/regula_icon.dart';
import 'package:regula/ui/components/regula_icon_button.dart';
import 'package:regula/ui/theme/regula_colors.dart';
import 'package:regula/ui/theme/regula_metrics.dart';
import 'package:regula/ui/theme/regula_text.dart';

/// How the Calendar screen looks. It writes nothing.
class CalendarView extends StatelessWidget {
  const CalendarView({
    required this.overview,
    required this.months,
    required this.format,
    required this.readFailed,
    required this.isSlow,
    required this.bar,
    required this.onReadAgain,
    required this.onMenu,
    required this.onDay,
    required this.onLongPress,
    super.key,
  });

  /// Null while the diary is read, or if that failed.
  final CalendarOverview? overview;

  final CalendarMonths months;
  final RegionalFormat format;
  final bool readFailed;
  final bool isSlow;

  /// A `RegulaMessageBar` above everything else, or null.
  final Widget? bar;

  final VoidCallback onReadAgain;
  final VoidCallback onMenu;
  final ValueChanged<Day> onDay;
  final ValueChanged<Day> onLongPress;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.colors;
    final overview = this.overview;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: _WithBar(
          bar: bar,
          builder: (context, room) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  RegulaSpace.screen,
                  RegulaSpace.x4,
                  RegulaSpace.screen,
                  RegulaSpace.x8,
                ),
                child: Row(
                  spacing: RegulaSpace.x8,
                  children: [
                    Expanded(
                      child: Semantics(
                        header: true,
                        child: Text(
                          l10n.tabCalendar,
                          style: Theme.of(context).textTheme.displaySmall,
                        ),
                      ),
                    ),
                    RegulaIconButton(
                      glyph: RegulaGlyph.edit,
                      semanticLabel: l10n.calendarMenu,
                      onPressed: overview == null ? null : onMenu,
                    ),
                  ],
                ),
              ),
              if (readFailed)
                Expanded(child: _Failed(onReadAgain: onReadAgain))
              else if (overview == null)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: RegulaSpace.screen,
                  ),
                  child: isSlow
                      ? Semantics(
                          liveRegion: true,
                          child: Text(
                            l10n.todayLoading,
                            style: RegulaText.bodyLarge.copyWith(
                              color: colors.sub,
                            ),
                          ),
                        )
                      : null,
                )
              else ...[
                _Weekdays(format),
                const SizedBox(height: RegulaSpace.x8),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final legend = _Legend(
                        hasRange: overview.expected != null,
                      );
                      // Otherwise large text would leave no room for days.
                      final fixed =
                          constraints.maxHeight >=
                          MonthMetrics(context).cell * 8;
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            child: _MonthList(
                              overview: overview,
                              months: months,
                              format: format,
                              onDay: onDay,
                              onLongPress: onLongPress,
                              end: fixed ? null : legend,
                              room: room,
                            ),
                          ),
                          if (fixed) legend,
                        ],
                      );
                    },
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Lays [bar] over the bottom. [builder] gets the height it covers, so that the
/// last week can be scrolled above it.
class _WithBar extends StatefulWidget {
  const _WithBar({required this.bar, required this.builder});

  static const double _below = RegulaSpace.x12;

  final Widget? bar;
  final Widget Function(BuildContext context, double room) builder;

  @override
  State<_WithBar> createState() => _WithBarState();
}

class _WithBarState extends State<_WithBar> {
  double _height = 0;

  @override
  Widget build(BuildContext context) {
    final bar = widget.bar;
    return Stack(
      children: [
        widget.builder(context, bar == null ? 0 : _height + _WithBar._below),
        if (bar != null)
          PositionedDirectional(
            start: RegulaSpace.screen,
            end: RegulaSpace.screen,
            bottom: _WithBar._below,
            child: _HeightReporter(
              onChanged: (height) => setState(() => _height = height),
              child: bar,
            ),
          ),
      ],
    );
  }
}

/// Tells the height of [child] after the frame in which it changed.
class _HeightReporter extends SingleChildRenderObjectWidget {
  const _HeightReporter({required this.onChanged, required super.child});

  final ValueChanged<double> onChanged;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderHeightReporter(onChanged);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderHeightReporter renderObject,
  ) => renderObject.onChanged = onChanged;
}

class _RenderHeightReporter extends RenderProxyBox {
  _RenderHeightReporter(this.onChanged);

  ValueChanged<double> onChanged;
  double? _told;

  @override
  void performLayout() {
    super.performLayout();
    final height = size.height;
    if (height == _told) return;
    _told = height;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (attached) onChanged(height);
    });
  }
}

class _Failed extends StatelessWidget {
  const _Failed({required this.onReadAgain});

  final VoidCallback onReadAgain;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: RegulaSpace.screen),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: RegulaSpace.x12,
        children: [
          Semantics(
            liveRegion: true,
            child: Text(
              l10n.loadFailed,
              style: RegulaText.bodyLarge.copyWith(color: context.colors.ink),
            ),
          ),
          RegulaButton.secondary(label: l10n.tryAgain, onPressed: onReadAgain),
        ],
      ),
    );
  }
}

class _Weekdays extends StatelessWidget {
  const _Weekdays(this.format);

  final RegionalFormat format;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => Padding(
      padding: EdgeInsets.symmetric(
        horizontal: weekEdge(constraints.maxWidth, RegulaSpace.screen),
      ),
      // Each day says its whole date.
      child: ExcludeSemantics(
        child: Row(
          children: [
            for (final name in weekdayLabels(
              AppLocalizations.of(context),
              format.firstDayOfWeek,
            ))
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    name,
                    style: RegulaText.label.copyWith(color: context.colors.sub),
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

/// The months under each other. The past has no end, its months are built and
/// read only when they come near.
class _MonthList extends StatefulWidget {
  const _MonthList({
    required this.overview,
    required this.months,
    required this.format,
    required this.onDay,
    required this.onLongPress,
    required this.end,
    required this.room,
  });

  final CalendarOverview overview;
  final CalendarMonths months;
  final RegionalFormat format;
  final ValueChanged<Day> onDay;
  final ValueChanged<Day> onLongPress;

  /// Below the last month.
  final Widget? end;

  /// Empty height below everything.
  final double room;

  @override
  State<_MonthList> createState() => _MonthListState();
}

class _MonthListState extends State<_MonthList> {
  static const _centerKey = ValueKey('center');

  /// The month at the top of the screen when it opens. The months before it
  /// grow upwards, so nothing on the screen moves when they are built.
  int? _center;
  late ScrollController _scroll;

  @override
  void dispose() {
    if (_center != null) _scroll.dispose();
    super.dispose();
  }

  /// The month before today's is at the top, as in the design. Where today
  /// would not fit below it, today's month is.
  void _place(BuildContext context, double height) {
    if (_center != null) return;
    final today = widget.overview.today;
    final firstWeekday = widget.format.firstDayOfWeek;
    final metrics = MonthMetrics(context);
    final now = monthIndex(today);
    final before = firstDayOf(now).addDays(-1);
    final toToday = metrics.heightTo(today, firstWeekday);
    final fits =
        metrics.heightTo(before, firstWeekday) + RegulaSpace.x8 + toToday <=
        height;
    _center = fits ? now - 1 : now;
    _scroll = ScrollController(
      initialScrollOffset: fits ? 0 : math.max(0, toToday - height),
    );
  }

  Widget _month(int month) => Padding(
    key: ValueKey(month),
    padding: const EdgeInsets.only(bottom: RegulaSpace.x8),
    child: CalendarMonth(
      month: month,
      days: widget.months.watch(month),
      today: widget.overview.today,
      expected: widget.overview.expected,
      periods: periodsIn(widget.overview.periods, rangeOf(month)),
      format: widget.format,
      onDay: widget.onDay,
      onLongPress: widget.onLongPress,
    ),
  );

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      _place(context, constraints.maxHeight);
      final center = _center!;
      return CustomScrollView(
        controller: _scroll,
        center: _centerKey,
        slivers: [
          SliverList.builder(
            // Down to January of the year 1, the first one that a day in the
            // diary can have.
            itemCount: center - 12,
            itemBuilder: (context, i) => _month(center - 1 - i),
          ),
          SliverList.builder(
            key: _centerKey,
            itemCount: widget.overview.lastMonth - center + 1,
            itemBuilder: (context, i) => _month(center + i),
          ),
          if (widget.end case final end?) SliverToBoxAdapter(child: end),
          SliverToBoxAdapter(child: SizedBox(height: widget.room)),
        ],
      );
    },
  );
}

class _Legend extends StatelessWidget {
  const _Legend({required this.hasRange});

  final bool hasRange;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.colors;
    Widget item(Widget mark, String text) => Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 6,
      children: [
        mark,
        Flexible(
          child: Text(
            text,
            style: RegulaText.label.copyWith(color: colors.sub),
          ),
        ),
      ],
    );
    Widget block({Color? stripe}) => CustomPaint(
      size: const Size.square(16),
      painter: DayMarkPainter(
        fill: stripe == null ? colors.blood : colors.bloodSoft,
        stripe: stripe,
        radius: 4,
        stripeStep: 5,
      ),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        RegulaSpace.screen,
        RegulaSpace.x8,
        RegulaSpace.screen,
        RegulaSpace.x16,
      ),
      child: Wrap(
        spacing: RegulaSpace.x16,
        runSpacing: RegulaSpace.x4,
        children: [
          item(block(), l10n.flowLabel),
          if (hasRange)
            item(block(stripe: colors.blood), l10n.calendarExpectedRange),
          item(SymptomBar(width: 14, color: colors.blue), l10n.calendarSymptom),
        ],
      ),
    );
  }
}
