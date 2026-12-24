import 'package:regula/domain/cycle.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/prediction.dart';
import 'package:regula/domain/records.dart';

/// Keys of the settings that belong to the diary. A backup carries these and no
/// others: a key that is not here stays on the phone, see
/// `docs/backup-format.md`.
abstract final class DiarySettings {
  static const trackingTopics = 'tracking_topics';
  static const labelOrder = 'label_order';
  static const showPredictions = 'show_predictions';

  /// Starts the key of an unsaved draft of a day. Never in a backup.
  static const draftPrefix = 'log_draft/';

  static const all = {trackingTopics, labelOrder, showPredictions};
}

/// Everything the user recorded in one diary.
///
/// The ids only tie the lists together. In [labels] and [medications] the order
/// has a meaning, it is the order in which they were added.
///
/// Holds health data and has no `toString` on purpose, see `records.dart`.
class DiaryContent {
  const DiaryContent({
    this.labels = const [],
    this.medications = const [],
    this.dayLogs = const [],
    this.dayLabels = const [],
    this.medicationLogs = const [],
    this.periodEntries = const [],
    this.periodDays = const [],
    this.periods = const [],
    this.longCycleAnswers = const {},
    this.settings = const {},
    this.editedAt = const {},
  });

  final List<Label> labels;
  final List<Medication> medications;
  final List<DayLog> dayLogs;
  final List<DayLabel> dayLabels;

  /// The logs of one day are in the order in which they were added.
  final List<MedicationLog> medicationLogs;
  final List<PeriodEntry> periodEntries;
  final List<PeriodDay> periodDays;
  final List<Period> periods;
  final Map<Cycle, LongCycleAnswer> longCycleAnswers;

  /// Only keys of [DiarySettings.all].
  final Map<String, String> settings;

  /// When each day with a record was last changed, in seconds since 1970 (UTC).
  final Map<Day, int> editedAt;
}
