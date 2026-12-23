import 'package:regula/domain/label_catalog.dart';
import 'package:regula/l10n/generated/app_localizations.dart';

/// The name of a topic and what it covers.
({String title, String detail}) topicText(
  AppLocalizations l10n,
  TrackingTopic topic,
) => switch (topic) {
  TrackingTopic.irregularCycle => (
    title: l10n.topicIrregularCycle,
    detail: l10n.topicIrregularCycleDetail,
  ),
  TrackingTopic.pcos => (title: l10n.topicPcos, detail: l10n.topicPcosDetail),
  TrackingTopic.pmdd => (title: l10n.topicPmdd, detail: l10n.topicPmddDetail),
  TrackingTopic.endometriosis => (
    title: l10n.topicEndometriosis,
    detail: l10n.topicEndometriosisDetail,
  ),
  TrackingTopic.migraine => (
    title: l10n.topicMigraine,
    detail: l10n.topicMigraineDetail,
  ),
  TrackingTopic.medication => (
    title: l10n.topicMedication,
    detail: l10n.topicMedicationDetail,
  ),
};
