import 'package:material_ui/material_ui.dart';
import 'package:regula/core/regional_format.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/records.dart';
import 'package:regula/domain/ruler/ruler_data.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/ui/components/list_group.dart';
import 'package:regula/ui/components/option_grid.dart' show longestWordWidth;
import 'package:regula/ui/components/regula_button.dart';
import 'package:regula/ui/components/regula_date_field.dart';
import 'package:regula/ui/components/regula_icon.dart';
import 'package:regula/ui/components/regula_icon_button.dart';
import 'package:regula/ui/components/regula_top_bar.dart';
import 'package:regula/ui/ruler/cycle_ruler.dart';
import 'package:regula/ui/theme/regula_colors.dart';
import 'package:regula/ui/theme/regula_metrics.dart';
import 'package:regula/ui/theme/regula_text.dart';

enum PeriodEditPhase { loading, failed, missing, ready }

typedef PeriodDayRow = ({Day day, String name, Bleeding? level});

/// How the screen of a period looks. It keeps nothing and writes nothing.
class PeriodEditView extends StatelessWidget {
  const PeriodEditView({
    required this.title,
    required this.phase,
    required this.isSlow,
    required this.format,
    required this.added,
    required this.start,
    required this.end,
    required this.problem,
    required this.saveFailed,
    required this.ruler,
    required this.days,
    required this.excluded,
    required this.canFinish,
    required this.onReadAgain,
    required this.onStart,
    required this.onEnd,
    required this.onLevel,
    required this.onExcluded,
    required this.onSave,
    required this.onSaveAndNext,
    required this.onDelete,
    super.key,
  });

  final String title;
  final PeriodEditPhase phase;
  final bool isSlow;
  final RegionalFormat format;

  /// Says which period has just been saved.
  final String? added;

  final String? start;
  final String? end;

  /// Why these dates cannot be saved.
  final String? problem;

  final bool saveFailed;
  final CycleRulerData? ruler;
  final List<PeriodDayRow> days;
  final bool excluded;

  /// Nothing is left to save, the main button only leaves the screen.
  final bool canFinish;

  final VoidCallback onReadAgain;
  final VoidCallback onStart;
  final VoidCallback onEnd;
  final ValueChanged<Day> onLevel;
  final ValueChanged<bool> onExcluded;
  final VoidCallback? onSave;

  /// Null hides the button.
  final VoidCallback? onSaveAndNext;

  /// Null hides the button.
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.colors;
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            RegulaSpace.screen,
            RegulaSpace.x12,
            RegulaSpace.screen,
            RegulaSpace.x16,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: RegulaSpace.x16,
            children: [
              RegulaTopBar(
                title: title,
                leading: RegulaIconButton(
                  glyph: RegulaGlyph.back,
                  semanticLabel: l10n.back,
                  onPressed: () => Navigator.maybePop(context),
                ),
              ),
              ...switch (phase) {
                PeriodEditPhase.loading => [
                  if (isSlow) _message(l10n.todayLoading, colors.sub),
                ],
                PeriodEditPhase.missing => [
                  _message(l10n.periodNotFound, colors.ink),
                ],
                PeriodEditPhase.failed => [
                  _message(l10n.loadFailed, colors.ink),
                  RegulaButton.secondary(
                    label: l10n.tryAgain,
                    onPressed: onReadAgain,
                  ),
                ],
                PeriodEditPhase.ready => _content(context, l10n, colors),
              },
            ],
          ),
        ),
      ),
    );
  }

  static Widget _message(
    String text,
    Color color, {
    TextStyle style = RegulaText.bodyLarge,
  }) => Semantics(
    liveRegion: true,
    child: Text(text, style: style.copyWith(color: color)),
  );

  List<Widget> _content(
    BuildContext context,
    AppLocalizations l10n,
    RegulaColors colors,
  ) => [
    if (added case final added?) _message(added, colors.ink),
    _DateFields(
      fields: [
        RegulaDateField(
          label: l10n.periodStart,
          value: start ?? l10n.periodPickDay,
          onTap: onStart,
        ),
        RegulaDateField(
          label: l10n.periodEnd,
          value: end ?? l10n.periodPickDay,
          onTap: onEnd,
        ),
      ],
      values: [start ?? l10n.periodPickDay, end ?? l10n.periodPickDay],
    ),
    if (problem case final problem?)
      _message(problem, colors.blood, style: RegulaText.bodySmall),
    if (ruler case final ruler?)
      CycleRuler(data: ruler, height: 84, formatDay: format.number),
    if (days.isNotEmpty) ...[
      RegulaListGroup(
        title: l10n.periodDailyFlow,
        children: [
          for (final (:day, :name, :level) in days)
            RegulaListRow.flow(
              title: name,
              flow: level?.index,
              onTap: () => onLevel(day),
            ),
        ],
      ),
      RegulaListGroup(
        children: [
          RegulaSwitchRow(
            title: l10n.periodExclude,
            subtitle: l10n.periodExcludeDetail,
            value: excluded,
            onChanged: onExcluded,
          ),
        ],
      ),
    ],
    Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: RegulaSpace.x8,
      children: [
        if (saveFailed)
          _message(l10n.saveFailed, colors.blood, style: RegulaText.bodySmall),
        RegulaButton.primary(
          label: canFinish ? l10n.done : l10n.save,
          onPressed: onSave,
        ),
        if (onSaveAndNext != null)
          RegulaButton.secondary(
            label: l10n.periodSaveAndNext,
            onPressed: onSaveAndNext,
          ),
        if (onDelete != null)
          RegulaButton.deleteText(
            label: l10n.periodDelete,
            onPressed: onDelete,
          ),
      ],
    ),
  ];
}

/// Both fields beside each other, or below each other if a word would break.
class _DateFields extends StatelessWidget {
  const _DateFields({required this.fields, required this.values});

  static const double _gap = 10;

  /// The border, the padding and the icon of a field.
  static const double _around = 2 * 15.5 + RegulaSpace.x8 + 20;

  final List<Widget> fields;
  final List<String> values;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final room = (constraints.maxWidth - _gap) / 2 - _around;
      final fits = values.every(
        (value) => longestWordWidth(context, value, RegulaText.button) <= room,
      );
      return fits
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: _gap,
              children: [for (final field in fields) Expanded(child: field)],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: _gap,
              children: fields,
            );
    },
  );
}
