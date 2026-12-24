import 'package:material_ui/material_ui.dart';
import 'package:regula/core/regional_format.dart';
import 'package:regula/data/regula_database.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/records.dart';
import 'package:regula/features/period/period_changes.dart';
import 'package:regula/features/period/period_question.dart';
import 'package:regula/features/period/period_texts.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/ui/components/flow_picker.dart';
import 'package:regula/ui/components/month_picker.dart';
import 'package:regula/ui/components/question_sheet.dart';
import 'package:regula/ui/components/regula_button.dart';
import 'package:regula/ui/theme/regula_metrics.dart';

/// [savePeriod] with its question. [range] must not overlap another period.
Future<PeriodUndo?> savePeriodAsking(
  BuildContext context,
  RegulaDatabase diary, {
  required RegionalFormat format,
  required Day today,
  required int? id,
  required DayRange range,
  Map<Day, Bleeding?> levels = const {},
  bool? excluded,
}) {
  final l10n = AppLocalizations.of(context);
  return savePeriod(
    diary,
    id: id,
    range: range,
    levels: levels,
    excluded: excluded,
    agree: (needed) async =>
        context.mounted &&
        await askPeriodChange(
          context,
          needed,
          chosen: (
            range: range,
            id: id,
            list: (ranges) => dateListText(l10n, format, ranges, today),
          ),
        ),
  );
}

/// Null if the user leaves without a day.
Future<Day?> pickDay(
  BuildContext context, {
  required String title,
  required RegionalFormat format,
  required Day month,
  required Day? selected,
  required Day? firstDay,
  required Day lastDay,
}) {
  var shown = month;
  return showRegulaSheet<Day>(
    context,
    title: title,
    builder: (context) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        StatefulBuilder(
          builder: (context, setState) => PeriodDayPicker(
            semanticLabel: title,
            month: shown,
            selected: selected,
            firstDay: firstDay,
            lastDay: lastDay,
            format: format,
            onMonthChanged: (month) => setState(() => shown = month),
            onSelected: (day) => closeSheet(context, day),
          ),
        ),
        RegulaButton.lowText(
          label: AppLocalizations.of(context).cancel,
          onPressed: () => closeSheet<Day>(context),
        ),
      ],
    ),
  );
}

/// The level in a record, so that taking it away differs from leaving.
Future<({Bleeding? level})?> pickLevel(
  BuildContext context, {
  required String title,
  required Bleeding? level,
}) => showRegulaSheet<({Bleeding? level})>(
  context,
  title: title,
  builder: (context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    spacing: RegulaSpace.x8,
    children: [
      FlowPicker(
        value: level?.index,
        onChanged: (value) => closeSheet(context, (
          level: value == null ? null : Bleeding.values[value],
        )),
      ),
      RegulaButton.lowText(
        label: AppLocalizations.of(context).cancel,
        onPressed: () => closeSheet<({Bleeding? level})>(context),
      ),
    ],
  ),
);
