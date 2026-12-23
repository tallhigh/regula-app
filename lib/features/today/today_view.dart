import 'package:material_ui/material_ui.dart';
import 'package:regula/core/regional_format.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/prediction.dart';
import 'package:regula/domain/records.dart';
import 'package:regula/domain/ruler/ruler_data.dart';
import 'package:regula/features/labels/label_texts.dart';
import 'package:regula/features/today/today_data.dart';
import 'package:regula/features/today/today_texts.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/ui/components/balanced_text.dart';
import 'package:regula/ui/components/flow_picker.dart';
import 'package:regula/ui/components/option_grid.dart' show longestWordWidth;
import 'package:regula/ui/components/regula_button.dart';
import 'package:regula/ui/components/regula_icon.dart';
import 'package:regula/ui/components/regula_icon_button.dart';
import 'package:regula/ui/components/section_card.dart';
import 'package:regula/ui/components/severity_chip.dart';
import 'package:regula/ui/ruler/cycle_ruler.dart';
import 'package:regula/ui/theme/regula_colors.dart';
import 'package:regula/ui/theme/regula_metrics.dart';
import 'package:regula/ui/theme/regula_text.dart';

typedef LabelChanged = void Function(
  Label label, {
  required bool on,
  int? severity,
});

/// How the Today screen looks. It keeps nothing and writes nothing.
class TodayView extends StatelessWidget {
  const TodayView({
    required this.day,
    required this.format,
    required this.data,
    required this.readFailed,
    required this.isSlow,
    required this.saveFailed,
    required this.onReadAgain,
    required this.onLock,
    required this.onAddPeriod,
    required this.onShowPredictions,
    required this.onBleeding,
    required this.onLabel,
    required this.onWholeDay,
    super.key,
  });

  final Day day;
  final RegionalFormat format;

  /// Null while the diary is read, or if that failed.
  final TodayData? data;

  final bool readFailed;
  final bool isSlow;
  final bool saveFailed;
  final VoidCallback onReadAgain;
  final VoidCallback onLock;
  final VoidCallback onAddPeriod;
  final VoidCallback onShowPredictions;
  final ValueChanged<int?> onBleeding;
  final LabelChanged onLabel;
  final VoidCallback onWholeDay;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.colors;
    final data = this.data;
    // Room above the first row and between the rows, as in the three designs.
    final (top, gap) = switch (data) {
      TodayData(lastPeriod: null) => (RegulaSpace.x12, RegulaSpace.x16),
      TodayData(prediction: null) => (6.0, 14.0),
      _ => (2.0, RegulaSpace.x12),
    };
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
              Row(
                spacing: RegulaSpace.x12,
                children: [
                  Expanded(
                    child: Text(
                      format.weekdayDayMonth(day.year, day.month, day.day),
                      style: RegulaText.bodyLarge.copyWith(
                        fontWeight: FontWeight.w500,
                        color: colors.sub,
                      ),
                    ),
                  ),
                  RegulaIconButton(
                    glyph: RegulaGlyph.lock,
                    semanticLabel: l10n.lockDiary,
                    onPressed: onLock,
                  ),
                ],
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
                ..._cycle(context, l10n, data),
                _DayCard(
                  data: data,
                  saveFailed: saveFailed,
                  onBleeding: onBleeding,
                  onLabel: onLabel,
                  onWholeDay: onWholeDay,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _cycle(
    BuildContext context,
    AppLocalizations l10n,
    TodayData data,
  ) {
    final colors = context.colors;
    final prediction = data.prediction;
    final body = RegulaText.body.copyWith(color: colors.sub);
    final period = data.lastPeriod;
    if (period == null) {
      return [
        Semantics(
          header: true,
          child: BalancedText(
            l10n.todayEmptyTitle,
            style: Theme.of(context).textTheme.displaySmall!,
          ),
        ),
        if (data.ruler case final ruler?) _ruler(l10n, ruler),
        Text(
          data.showPredictions
              ? l10n.todayEmptyBodyRange(requiredCycles)
              : l10n.todayEmptyBody,
          style: body,
        ),
        RegulaButton.primary(
          label: l10n.todayAddPeriod,
          onPressed: onAddPeriod,
        ),
      ];
    }
    return [
      _CycleDay(
        day: data.cycleDay!,
        format: format,
        detail: switch (data.periodDay) {
          final day? => l10n.todayPeriodDay(day),
          null => l10n.todayLastPeriod(daysText(l10n, format, period.range)),
        },
      ),
      if (data.ruler case final ruler?)
        _ruler(
          l10n,
          ruler,
          rangeEnded: switch (prediction) {
            ExpectedRange(status: RangeEnded()) => true,
            _ => false,
          },
        ),
      if (prediction == null)
        Row(
          spacing: RegulaSpace.x12,
          children: [
            Expanded(child: Text(l10n.todayPredictionsOff, style: body)),
            Semantics(
              container: true,
              button: true,
              label: l10n.todayPredictionsOnSpoken,
              onTap: onShowPredictions,
              excludeSemantics: true,
              child: RegulaButton.link(
                label: l10n.todayPredictionsOn,
                onPressed: onShowPredictions,
              ),
            ),
          ],
        )
      else
        _Range(rangeTexts(l10n, format, data, prediction)),
    ];
  }

  /// Once the range has ended nothing is expected, so the sentence leaves the
  /// range out. The drawing still shows where it was.
  Widget _ruler(
    AppLocalizations l10n,
    CycleRulerData ruler, {
    bool rangeEnded = false,
  }) => CycleRuler(
    data: ruler,
    height: ruler.expectedRange == null ? 104 : 108,
    formatDay: format.number,
    semanticsLabel: switch (ruler.today) {
      null => (_) => l10n.todayEmptyRuler,
      final today when rangeEnded => (summary) => l10n.rulerRunning(
        today,
        summary.bleedingDays,
      ),
      _ => null,
    },
  );
}

/// The large number with its two lines beside it, or below it if there is no
/// room.
class _CycleDay extends StatelessWidget {
  const _CycleDay({
    required this.day,
    required this.format,
    required this.detail,
  });

  static const double _gap = 14;

  final int day;
  final RegionalFormat format;
  final String detail;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.colors;
    final style = Theme.of(context).textTheme.displayLarge!;
    final titleStyle = RegulaText.section.copyWith(
      fontSize: 19,
      color: colors.ink,
    );
    final detailStyle = RegulaText.bodySmall.copyWith(color: colors.sub);
    final digits = format.number(day);
    final number = Semantics(
      header: true,
      label: l10n.todayCycleDaySpoken(day),
      excludeSemantics: true,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: AlignmentDirectional.centerStart,
        // Flutter puts half of the negative letter spacing before the first
        // digit, the design all of it after the last one.
        child: Transform.translate(
          offset: Offset(-(style.letterSpacing ?? 0) / 2, 0),
          child: Text(digits, style: style, softWrap: false),
        ),
      ),
    );
    final lines = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      spacing: 2,
      children: [
        // Part of what is read for the number.
        ExcludeSemantics(child: Text(l10n.todayCycleDay, style: titleStyle)),
        Text(detail, style: detailStyle),
      ],
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final room =
            constraints.maxWidth -
            _gap -
            longestWordWidth(context, digits, style);
        final fits =
            room >= longestWordWidth(context, l10n.todayCycleDay, titleStyle) &&
            room >= longestWordWidth(context, detail, detailStyle) &&
            // Otherwise the lines break into a narrow column.
            room >= constraints.maxWidth / 3;
        return fits
            ? Row(
                spacing: _gap,
                children: [
                  number,
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 34),
                      child: lines,
                    ),
                  ),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: RegulaSpace.x8,
                children: [number, lines],
              );
      },
    );
  }
}

class _Range extends StatelessWidget {
  const _Range(this.texts);

  final RangeTexts texts;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: RegulaSpace.x4,
      children: [
        Text(
          texts.title,
          style: RegulaText.section.copyWith(fontSize: 19, color: colors.ink),
        ),
        for (final detail in texts.details)
          Text(detail, style: RegulaText.bodySmall.copyWith(color: colors.sub)),
      ],
    );
  }
}

class _DayCard extends StatelessWidget {
  const _DayCard({
    required this.data,
    required this.saveFailed,
    required this.onBleeding,
    required this.onLabel,
    required this.onWholeDay,
  });

  final TodayData data;
  final bool saveFailed;
  final ValueChanged<int?> onBleeding;
  final LabelChanged onLabel;
  final VoidCallback onWholeDay;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.colors;
    final chips = [
      for (final label in data.quickLabels)
        if (labelText(l10n, label) case final name?) _chip(label, name),
    ];
    return RegulaSectionCard(
      title: l10n.todayBleedingQuestion,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: RegulaSpace.x12,
        children: [
          FlowPicker(value: data.log.bleeding?.index, onChanged: onBleeding),
          if (saveFailed)
            Semantics(
              liveRegion: true,
              child: Text(
                l10n.saveFailed,
                style: RegulaText.bodySmall.copyWith(color: colors.blood),
              ),
            ),
          Divider(height: 1, thickness: 1, color: colors.line),
          if (chips.isNotEmpty)
            Wrap(
              spacing: RegulaSpace.x8,
              runSpacing: RegulaSpace.x8,
              children: chips,
            ),
          Semantics(
            button: true,
            child: InkWell(
              onTap: onWholeDay,
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: RegulaSpace.touchTarget),
                child: Row(
                  spacing: RegulaSpace.x12,
                  children: [
                    Expanded(
                      child: Text(
                        l10n.todayLogWholeDay,
                        style: RegulaText.body.copyWith(
                          fontWeight: FontWeight.w600,
                          color: colors.ink,
                        ),
                      ),
                    ),
                    RegulaIcon(
                      RegulaGlyph.forward,
                      semanticLabel: null,
                      size: 18,
                      color: colors.ink,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _chip(Label label, String name) {
    final record = data.recorded[label.id];
    return switch (label.kind) {
      LabelKind.severity || LabelKind.severityAndDuration => SeverityChip(
        key: ValueKey(label.id),
        label: name,
        severity: record?.severity,
        onChanged: (severity) =>
            onLabel(label, on: severity != null, severity: severity),
      ),
      LabelKind.presence || LabelKind.duration => SeverityChip.presence(
        key: ValueKey(label.id),
        label: name,
        selected: record != null,
        onChanged: (on) => onLabel(label, on: on),
      ),
    };
  }
}
