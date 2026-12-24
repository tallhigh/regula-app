import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:regula/core/regional_format.dart';
import 'package:regula/domain/ruler/ruler_data.dart';
import 'package:regula/features/patterns/found_pattern_card.dart';
import 'package:regula/features/patterns/found_patterns.dart';
import 'package:regula/features/patterns/patterns_cards.dart';
import 'package:regula/features/patterns/patterns_data.dart';
import 'package:regula/features/period/period_texts.dart';
import 'package:regula/features/today/today_data.dart' show emptyRulerDays;
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/ui/components/regula_button.dart';
import 'package:regula/ui/ruler/cycle_ruler.dart';
import 'package:regula/ui/ruler/cycle_ruler_stack.dart';
import 'package:regula/ui/ruler/ruler_sentence.dart';
import 'package:regula/ui/theme/regula_colors.dart';
import 'package:regula/ui/theme/regula_metrics.dart';
import 'package:regula/ui/theme/regula_text.dart';

/// How the Patterns screen looks. It keeps nothing and writes nothing.
class PatternsView extends StatelessWidget {
  const PatternsView({
    required this.data,
    required this.found,
    required this.format,
    required this.readFailed,
    required this.isSlow,
    required this.onReadAgain,
    required this.onLogToday,
    required this.onAddPeriods,
    required this.onOpen,
    super.key,
  });

  /// Null while the diary is read, or if that failed.
  final PatternsData? data;

  /// Empty while nothing has been found. The screen does not mention it then.
  final List<FoundPattern> found;

  final RegionalFormat format;
  final bool readFailed;
  final bool isSlow;
  final VoidCallback onReadAgain;
  final VoidCallback onLogToday;
  final VoidCallback onAddPeriods;

  /// Opens a path.
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.colors;
    final data = this.data;
    // Room above the title and between the parts, as in the two designs.
    final (top, gap) = data == null || data.canCompare
        ? (6.0, 14.0)
        : (RegulaSpace.x12, RegulaSpace.x16);
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            RegulaSpace.screen,
            top,
            RegulaSpace.screen,
            RegulaSpace.x16,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: gap,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 44),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  heightFactor: 1,
                  child: Semantics(
                    header: true,
                    // One word, which must not break on a small phone.
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        l10n.tabPatterns,
                        style: Theme.of(context).textTheme.displaySmall,
                      ),
                    ),
                  ),
                ),
              ),
              if (readFailed) ...[
                Semantics(
                  liveRegion: true,
                  child: Text(
                    l10n.loadFailed,
                    style: RegulaText.bodyLarge.copyWith(color: colors.ink),
                  ),
                ),
                RegulaButton.secondary(
                  label: l10n.tryAgain,
                  onPressed: onReadAgain,
                ),
              ] else if (data == null) ...[
                if (isSlow)
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      l10n.todayLoading,
                      style: RegulaText.bodyLarge.copyWith(color: colors.sub),
                    ),
                  ),
              ] else ...[
                if (data.summary case final month?)
                  MonthSummaryCard(month: month, format: format),
                ...data.canCompare
                    ? _cycles(context, l10n, data)
                    : _firstCycles(context, l10n, data),
                if (found.firstOrNull case final pattern?)
                  FoundPatternCard(
                    pattern: pattern,
                    others: found.length - 1,
                    onOpen: onOpen,
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _cycles(
    BuildContext context,
    AppLocalizations l10n,
    PatternsData data,
  ) {
    final colors = context.colors;
    final lengths = [for (final shown in data.cycles) shown.cycle.length];
    final shortest = lengths.reduce(math.min);
    final longest = lengths.reduce(math.max);
    return [
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: RegulaSpace.x4,
        children: [
          Semantics(
            header: true,
            child: Text(
              shortest == longest
                  ? l10n.patternsSameLength(lengths.length, shortest)
                  : l10n.patternsRange(shortest, longest),
              style: RegulaText.sectionLarge.copyWith(color: colors.ink),
            ),
          ),
          Text(
            l10n.patternsLegend(lengths.length),
            style: RegulaText.note.copyWith(color: colors.sub),
          ),
        ],
      ),
      _stack(l10n, data),
      MonthSymptomsCard(month: data.month, format: format),
      if (!data.hasSymptomDays) ...[
        RecordProgressCard(data: data),
        RegulaButton.primary(
          label: l10n.patternsLogToday,
          onPressed: onLogToday,
        ),
      ],
    ];
  }

  /// Until there are two completed cycles.
  List<Widget> _firstCycles(
    BuildContext context,
    AppLocalizations l10n,
    PatternsData data,
  ) => [
    Padding(
      padding: const EdgeInsets.only(top: RegulaSpace.x24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 14,
        children: [
          if (data.cycles.isNotEmpty) _stack(l10n, data),
          if (data.running case final running?)
            CycleRuler(
              data: running,
              height: 70,
              showDayNumbers: false,
              semanticsLabel: data.hasPeriod
                  ? null
                  : (_) => l10n.todayEmptyRuler,
            ),
          for (var i = data.completed; i < requiredCompletedCycles; i++)
            CycleRuler.empty(
              dayCount: emptyRulerDays,
              scaleDays: data.running?.dayCount,
              height: 46,
            ),
        ],
      ),
    ),
    Semantics(
      header: true,
      child: Text(
        !data.hasPeriod
            ? l10n.todayEmptyTitle
            : data.completed == 0
            ? l10n.patternsFirstCycle
            : l10n.patternsSecondCycle,
        style: Theme.of(context).textTheme.displaySmall!.copyWith(fontSize: 30),
      ),
    ),
    Text(
      l10n.patternsNeeds(requiredCompletedCycles, requiredSymptomDays),
      style: RegulaText.bodyLarge.copyWith(color: context.colors.sub),
    ),
    RecordProgressCard(data: data),
    RegulaButton.primary(label: l10n.patternsLogToday, onPressed: onLogToday),
    RegulaButton.secondary(
      label: l10n.patternsAddPeriods,
      onPressed: onAddPeriods,
    ),
    if (data.hasSymptomDays)
      MonthSymptomsCard(month: data.month, format: format),
  ];

  Widget _stack(AppLocalizations l10n, PatternsData data) => CycleRulerStack(
    rows: [
      for (final ShownCycle(:cycle, :ruler) in data.cycles)
        if (dateText(format, cycle.start, data.today) case final spokenStart)
          if (ruler == null)
            CycleRulerRow.notDrawn(
              leading: format.dayMonth(cycle.start.month, cycle.start.day),
              trailing: format.number(cycle.length),
              semanticsLabel: l10n.rulerNotDrawnFrom(
                spokenStart,
                l10n.dayCount(cycle.length),
              ),
            )
          else
            CycleRulerRow(
              data: ruler,
              leading: format.dayMonth(cycle.start.month, cycle.start.day),
              trailing: format.number(cycle.length),
              semanticsLabel: (summary) =>
                  _spokenCycle(l10n, data, spokenStart, ruler, summary),
            ),
    ],
  );

  /// The dots are only there if there are enough cycles.
  String _spokenCycle(
    AppLocalizations l10n,
    PatternsData data,
    String start,
    CycleRulerData ruler,
    CycleRulerSummary summary,
  ) {
    final cycle = rulerSentence(l10n, summary, startDate: start);
    return data.canCompare
        ? l10n.patternsCycleSpoken(cycle, ruler.symptoms.length)
        : cycle;
  }
}
