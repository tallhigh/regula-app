import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:regula/core/regional_format.dart';
import 'package:regula/features/labels/label_texts.dart';
import 'package:regula/features/patterns/patterns_data.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/ui/components/option_grid.dart'
    show lineWidth, longestWordWidth;
import 'package:regula/ui/components/section_card.dart';
import 'package:regula/ui/components/step_progress.dart';
import 'package:regula/ui/theme/regula_colors.dart';
import 'package:regula/ui/theme/regula_metrics.dart';
import 'package:regula/ui/theme/regula_text.dart';

/// Symptoms the summary names at most.
const _summarySymptoms = 3;

/// A name and its number of days.
typedef _Row = ({String name, int days});

List<_Row> _symptomsOf(AppLocalizations l10n, MonthFacts month) => [
  for (final (label, days) in month.symptoms)
    if (labelText(l10n, label) case final name?) (name: name, days: days),
];

String _monthText(RegionalFormat format, MonthFacts month) =>
    format.monthYear(month.first.year, month.first.month);

/// On how many days of the month each symptom is recorded.
class MonthSymptomsCard extends StatelessWidget {
  const MonthSymptomsCard({
    required this.month,
    required this.format,
    super.key,
  });

  final MonthFacts month;
  final RegionalFormat format;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final note = RegulaText.note.copyWith(color: context.colors.sub);
    final rows = _symptomsOf(l10n, month);
    return RegulaSectionCard(
      title: l10n.patternsMonthSymptoms(_monthText(format, month)),
      action: month.recordedDays == 0
          ? null
          : Text(l10n.patternsRecordedDays(month.recordedDays), style: note),
      child: rows.isEmpty
          ? Text(
              month.recordedDays == 0
                  ? l10n.patternsMonthNoRecord
                  : l10n.patternsMonthNoSymptom,
              style: RegulaText.bodySmall.copyWith(color: context.colors.sub),
            )
          : _DayBars(rows),
    );
  }
}

class _DayBars extends StatelessWidget {
  const _DayBars(this.rows);

  static const double _nameWidth = 92;
  static const double _daysWidth = 48;

  /// With less room for the bars they move below the names.
  static const double _smallestBar = 80;

  final List<_Row> rows;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.colors;
    final nameStyle = RegulaText.bodySmall.copyWith(
      fontWeight: FontWeight.w500,
      color: colors.ink,
    );
    final daysStyle = nameStyle.copyWith(fontWeight: FontWeight.w600);
    var nameWidth = _nameWidth;
    var daysWidth = _daysWidth;
    var most = 1;
    for (final (:name, :days) in rows) {
      nameWidth = math.max(
        nameWidth,
        longestWordWidth(context, name, nameStyle),
      );
      daysWidth = math.max(
        daysWidth,
        lineWidth(context, l10n.dayCount(days), daysStyle),
      );
      most = math.max(most, days);
    }

    Widget bar(int days) => FractionallySizedBox(
      alignment: AlignmentDirectional.centerStart,
      widthFactor: days / most,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.blue,
          borderRadius: BorderRadius.circular(3),
        ),
        child: const SizedBox(height: 14),
      ),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final isBeside =
            constraints.maxWidth - nameWidth - daysWidth - 2 * RegulaSpace.x8 >=
            _smallestBar;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: isBeside ? RegulaSpace.x8 : RegulaSpace.x12,
          children: [
            for (final (:name, :days) in rows)
              MergeSemantics(
                child: isBeside
                    ? Row(
                        spacing: RegulaSpace.x8,
                        children: [
                          SizedBox(
                            width: nameWidth,
                            child: Text(name, style: nameStyle),
                          ),
                          Expanded(child: bar(days)),
                          SizedBox(
                            width: daysWidth,
                            child: Text(
                              l10n.dayCount(days),
                              textAlign: TextAlign.end,
                              style: daysStyle,
                            ),
                          ),
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: RegulaSpace.x4,
                        children: [
                          _NameAndValue(
                            name: name,
                            value: l10n.dayCount(days),
                            nameStyle: nameStyle,
                            valueStyle: daysStyle,
                          ),
                          bar(days),
                        ],
                      ),
              ),
          ],
        );
      },
    );
  }
}

class _NameAndValue extends StatelessWidget {
  const _NameAndValue({
    required this.name,
    required this.value,
    required this.nameStyle,
    required this.valueStyle,
  });

  final String name;
  final String value;
  final TextStyle nameStyle;
  final TextStyle valueStyle;

  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.spaceBetween,
    crossAxisAlignment: WrapCrossAlignment.center,
    spacing: RegulaSpace.x12,
    children: [
      Text(name, style: nameStyle),
      Text(value, style: valueStyle),
    ],
  );
}

/// The month that has just ended, in a few lines.
class MonthSummaryCard extends StatelessWidget {
  const MonthSummaryCard({
    required this.month,
    required this.format,
    super.key,
  });

  final MonthFacts month;
  final RegionalFormat format;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.colors;
    final nameStyle = RegulaText.bodySmall.copyWith(color: colors.ink);
    final valueStyle = nameStyle.copyWith(fontWeight: FontWeight.w600);
    Widget row(String name, String value) => MergeSemantics(
      child: _NameAndValue(
        name: name,
        value: value,
        nameStyle: nameStyle,
        valueStyle: valueStyle,
      ),
    );

    // Equal ones keep the screen order, which `List.sort` does not promise.
    final symptoms = _symptomsOf(l10n, month).indexed.toList()
      ..sort((a, b) {
        final byDays = b.$2.days.compareTo(a.$2.days);
        return byDays != 0 ? byDays : a.$1.compareTo(b.$1);
      });
    return RegulaSectionCard(
      title: l10n.patternsSummaryTitle(_monthText(format, month)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: RegulaSpace.x8,
        children: [
          row(l10n.patternsSummaryRecords, l10n.dayCount(month.recordedDays)),
          row(l10n.patternsSummaryBleeding, switch (month.bleedingDays) {
            null => l10n.flowNotRecorded,
            0 => l10n.flowNone,
            final days => l10n.dayCount(days),
          }),
          if (symptoms.isNotEmpty) ...[
            Divider(height: 1, thickness: 1, color: colors.line),
            Text(
              l10n.patternsSummarySymptoms,
              style: RegulaText.note.copyWith(color: colors.sub),
            ),
            for (final (_, (:name, :days)) in symptoms.take(_summarySymptoms))
              row(name, l10n.dayCount(days)),
          ],
        ],
      ),
    );
  }
}

/// How far the records are from being enough.
class RecordProgressCard extends StatelessWidget {
  const RecordProgressCard({required this.data, super.key});

  final PatternsData data;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.colors;
    final style = RegulaText.body.copyWith(
      fontWeight: FontWeight.w600,
      color: colors.ink,
    );
    final days = math.min(data.symptomDays, requiredSymptomDays);
    Widget line(String name, String value) => _NameAndValue(
      name: name,
      value: value,
      nameStyle: style,
      valueStyle: style,
    );
    return RegulaSectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: RegulaSpace.x12,
        children: [
          if (!data.canCompare)
            Semantics(
              container: true,
              label: l10n.patternsProgressSpoken(
                l10n.patternsCompletedCycles,
                data.completed,
                requiredCompletedCycles,
              ),
              excludeSemantics: true,
              child: line(
                l10n.patternsCompletedCycles,
                l10n.patternsProgress(data.completed, requiredCompletedCycles),
              ),
            ),
          ExcludeSemantics(
            child: line(
              l10n.patternsSymptomRecord,
              l10n.patternsProgressDays(days, requiredSymptomDays),
            ),
          ),
          StepProgress.symptoms(
            total: requiredSymptomDays,
            done: days,
            semanticLabel: l10n.patternsProgressSpoken(
              l10n.patternsSymptomRecord,
              days,
              requiredSymptomDays,
            ),
          ),
          if (data.canCompare)
            Text(
              l10n.patternsNeedsDays(requiredSymptomDays),
              style: RegulaText.note.copyWith(color: colors.sub),
            ),
        ],
      ),
    );
  }
}
