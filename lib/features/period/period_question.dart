import 'package:material_ui/material_ui.dart';
import 'package:regula/core/regional_format.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/period_rules.dart';
import 'package:regula/domain/records.dart';
import 'package:regula/features/period/period_changes.dart';
import 'package:regula/features/period/period_texts.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/ui/components/question_sheet.dart';

/// What the user chose on a screen for whole periods: the dates, and the row
/// number of the period that gets them.
typedef ChosenDates = ({DayRange range, int? id});

/// Whether to go on although [needed] says what is lost or joined. All reasons
/// are in one question, and every screen asks it here.
///
/// [chosen] is null where the bleeding of days is recorded.
Future<bool> askPeriodChange(
  BuildContext context,
  ConfirmationNeeded needed, {
  required RegionalFormat format,
  required Day today,
  ChosenDates? chosen,
}) async {
  final l10n = AppLocalizations.of(context);
  String list(Iterable<DayRange> ranges) =>
      dateListText(l10n, format, ranges, today);
  String days(List<Day> days) => list(days.map((day) => DayRange(day, day)));
  final merge = needed.merged.isEmpty
      ? null
      : chosen == null
      ? _dayMergeText(l10n, needed.merged, list)
      : _datesMergeText(l10n, needed.merged, chosen, list);
  final others = [
    if (needed.removed.isNotEmpty) l10n.todayPeriodRemoved,
    // Only entering whole periods can change these.
    if (needed.clearedDays.isNotEmpty)
      l10n.periodLevelsCleared(days(needed.clearedDays)),
    if (needed.unflaggedDays.isNotEmpty)
      l10n.periodDaysUnflagged(days(needed.unflaggedDays)),
    ?_answerText(l10n, needed),
  ];
  final bool? agreed;
  if (chosen != null && merge != null && others.isEmpty) {
    agreed = await askQuestion(
      context,
      title: l10n.periodMergeTitle,
      body: merge,
      answers: [(l10n.periodMerge, true)],
      cancel: l10n.periodMergeNo,
    );
  } else {
    agreed = await askQuestion(
      context,
      title: l10n.todayPeriodChangeTitle,
      body: [?merge, ...others].join('\n'),
      answers: [(l10n.todayPeriodChange, true)],
    );
  }
  return agreed ?? false;
}

/// The same for the button that deletes a period. That its days go is what the
/// button says, so only the rest is named.
Future<bool> askPeriodDeletion(
  BuildContext context,
  ConfirmationNeeded needed,
) async {
  final l10n = AppLocalizations.of(context);
  final agreed = await askQuestion(
    context,
    title: l10n.todayPeriodChangeTitle,
    body: [
      if (needed.removed.isNotEmpty) l10n.todayPeriodRemoved,
      ?_answerText(l10n, needed),
    ].join('\n'),
    answers: const <(String, bool)>[],
    delete: (l10n.periodDelete, true),
  );
  return agreed ?? false;
}

String? _answerText(AppLocalizations l10n, ConfirmationNeeded needed) =>
    needed.endedCycles.isEmpty
    ? null
    : l10n.periodAnswersRemoved(needed.endedCycles.length);

/// A group of one is a period that the recorded days are joined with, see
/// `joinedPeriods`. Notes are only named if there is one.
String _dayMergeText(
  AppLocalizations l10n,
  List<List<Period>> merged,
  String Function(Iterable<DayRange> ranges) list,
) {
  final periods = [for (final group in merged) ...group];
  final hasNote = periods.any((period) => period.note?.isNotEmpty ?? false);
  if (merged.any((group) => group.length > 1)) {
    return hasNote ? l10n.todayPeriodMerged : l10n.periodsMergedNoNote;
  }
  final dates = list(periods.map((period) => period.range));
  return hasNote ? l10n.periodDaysJoinNote(dates) : l10n.periodDaysJoin(dates);
}

String _datesMergeText(
  AppLocalizations l10n,
  List<List<Period>> merged,
  ChosenDates chosen,
  String Function(Iterable<DayRange> ranges) list,
) {
  final joined = <Period>[
    for (final group in merged)
      for (final period in group)
        if (period.id != chosen.id) period,
  ];
  final dates = list(joined.map((period) => period.range));
  return periodsNear(joined, chosen.range).length == joined.length
      ? l10n.periodMergeBody(dates)
      : l10n.periodMergeSpottingBody(dates);
}
