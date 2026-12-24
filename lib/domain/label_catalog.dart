import 'package:regula/domain/records.dart';

/// Everything about the built-in labels is in this file. Only their names are
/// elsewhere, in the ARB files. The rules are in `docs/labels.md`.

/// Groups in the order of the label screen. Stored by name.
enum LabelGroup {
  pain,
  mood,
  body,
  digestion,
  skin,
  pcos,
  pmdd,
  endometriosis,
  migraine,
  trigger,

  /// Labels the user made.
  custom,
}

/// A built-in label. The order is the order on screen.
///
/// The name is the key in the diary. Never rename or remove a value and never
/// change its kind: recorded days depend on both.
enum BuiltInLabel {
  cramps(LabelGroup.pain, LabelKind.severity),
  lowerBackPain(LabelGroup.pain, LabelKind.severity),
  headache(LabelGroup.pain, LabelKind.severityAndDuration),
  legPain(LabelGroup.pain, LabelKind.severity),

  irritability(LabelGroup.mood, LabelKind.severity),
  moodSwings(LabelGroup.mood, LabelKind.severity),
  lowMood(LabelGroup.mood, LabelKind.severity),
  anxiety(LabelGroup.mood, LabelKind.severity),
  tearfulness(LabelGroup.mood, LabelKind.severity),

  fatigue(LabelGroup.body, LabelKind.severity),
  breastTenderness(LabelGroup.body, LabelKind.severity),
  troubleSleeping(LabelGroup.body, LabelKind.severity),
  dizziness(LabelGroup.body, LabelKind.severity),
  hotFlashes(LabelGroup.body, LabelKind.severity),

  bloating(LabelGroup.digestion, LabelKind.severity),
  nausea(LabelGroup.digestion, LabelKind.severity),
  constipation(LabelGroup.digestion, LabelKind.severity),
  diarrhea(LabelGroup.digestion, LabelKind.severity),
  foodCravings(LabelGroup.digestion, LabelKind.severity),

  oilySkin(LabelGroup.skin, LabelKind.presence),
  drySkin(LabelGroup.skin, LabelKind.presence),
  itching(LabelGroup.skin, LabelKind.severity),

  acne(LabelGroup.pcos, LabelKind.severity),
  hairGrowth(LabelGroup.pcos, LabelKind.presence),
  hairThinning(LabelGroup.pcos, LabelKind.presence),
  skinDarkening(LabelGroup.pcos, LabelKind.presence),

  tension(LabelGroup.pmdd, LabelKind.severity),
  hopelessness(LabelGroup.pmdd, LabelKind.severity),
  overwhelm(LabelGroup.pmdd, LabelKind.severity),
  troubleConcentrating(LabelGroup.pmdd, LabelKind.severity),
  lessInterest(LabelGroup.pmdd, LabelKind.severity),

  pelvicPain(LabelGroup.endometriosis, LabelKind.severity),
  bowelMovementPain(LabelGroup.endometriosis, LabelKind.severity),
  urinationPain(LabelGroup.endometriosis, LabelKind.severity),
  painDuringSex(LabelGroup.endometriosis, LabelKind.severity),

  migraineAttack(LabelGroup.migraine, LabelKind.severityAndDuration),
  aura(LabelGroup.migraine, LabelKind.presence),
  lightSensitivity(LabelGroup.migraine, LabelKind.severity),
  soundSensitivity(LabelGroup.migraine, LabelKind.severity),

  stress(LabelGroup.trigger, LabelKind.presence),
  shortSleep(LabelGroup.trigger, LabelKind.presence),
  skippedMeal(LabelGroup.trigger, LabelKind.presence),
  alcohol(LabelGroup.trigger, LabelKind.presence),
  caffeine(LabelGroup.trigger, LabelKind.presence),
  weatherChange(LabelGroup.trigger, LabelKind.presence),
  travel(LabelGroup.trigger, LabelKind.presence),
  intenseExercise(LabelGroup.trigger, LabelKind.presence);

  const BuiltInLabel(this.group, this.kind);

  final LabelGroup group;
  final LabelKind kind;

  /// Null for a key this app version does not know.
  static BuiltInLabel? byKey(String? key) => values.asNameMap()[key];
}

/// Whether a label with this key says something about symptoms, so that it
/// contradicts [DayLog.noSymptoms]. Everything but the triggers does, also a
/// label the user made, whose key is null.
bool isSymptomKey(String? key) =>
    BuiltInLabel.byKey(key)?.group != LabelGroup.trigger;

/// What the user chose to track, in the order of the welcome screen. Several
/// can be chosen. Stored by name.
///
/// [defaults] are the labels that start open, the most important first.
enum TrackingTopic {
  irregularCycle([
    BuiltInLabel.cramps,
    BuiltInLabel.fatigue,
    BuiltInLabel.headache,
    BuiltInLabel.bloating,
    BuiltInLabel.breastTenderness,
    BuiltInLabel.lowerBackPain,
    BuiltInLabel.acne,
  ]),
  pcos([
    BuiltInLabel.fatigue,
    BuiltInLabel.acne,
    BuiltInLabel.hairGrowth,
    BuiltInLabel.hairThinning,
    BuiltInLabel.skinDarkening,
    BuiltInLabel.oilySkin,
    BuiltInLabel.moodSwings,
    BuiltInLabel.lowMood,
  ]),
  pmdd([
    BuiltInLabel.irritability,
    BuiltInLabel.moodSwings,
    BuiltInLabel.lowMood,
    BuiltInLabel.anxiety,
    BuiltInLabel.tension,
    BuiltInLabel.troubleSleeping,
    BuiltInLabel.fatigue,
    BuiltInLabel.troubleConcentrating,
    BuiltInLabel.overwhelm,
    BuiltInLabel.hopelessness,
    BuiltInLabel.lessInterest,
    BuiltInLabel.bloating,
    BuiltInLabel.breastTenderness,
  ]),
  endometriosis([
    BuiltInLabel.pelvicPain,
    BuiltInLabel.cramps,
    BuiltInLabel.lowerBackPain,
    BuiltInLabel.bowelMovementPain,
    BuiltInLabel.urinationPain,
    BuiltInLabel.painDuringSex,
    BuiltInLabel.legPain,
    BuiltInLabel.fatigue,
    BuiltInLabel.bloating,
    BuiltInLabel.nausea,
  ]),
  migraine([
    BuiltInLabel.headache,
    BuiltInLabel.migraineAttack,
    BuiltInLabel.aura,
    BuiltInLabel.lightSensitivity,
    BuiltInLabel.soundSensitivity,
    BuiltInLabel.nausea,
    BuiltInLabel.stress,
    BuiltInLabel.shortSleep,
    BuiltInLabel.skippedMeal,
    BuiltInLabel.alcohol,
    BuiltInLabel.caffeine,
    BuiltInLabel.weatherChange,
  ]),

  /// Medications are not labels, so this topic opens none.
  medication([]);

  const TrackingTopic(this.defaults);

  final List<BuiltInLabel> defaults;
}

/// How many built-in labels start open at most.
const maxOpenAtStart = 14;

/// The labels that start open for [topics], the most important first.
///
/// The topics take turns in the order of the welcome screen. Each adds its
/// next label that is not in the list yet, until the list is full. Without a
/// topic that has labels the list of [TrackingTopic.irregularCycle] is used.
List<BuiltInLabel> labelsOpenAtStart(Set<TrackingTopic> topics) {
  final queues = [
    for (final topic in TrackingTopic.values)
      if (topics.contains(topic) && topic.defaults.isNotEmpty)
        topic.defaults.iterator,
  ];
  if (queues.isEmpty) {
    queues.add(TrackingTopic.irregularCycle.defaults.iterator);
  }

  final open = <BuiltInLabel>{};
  while (queues.isNotEmpty && open.length < maxOpenAtStart) {
    final queue = queues.removeAt(0);
    var more = queue.moveNext();
    while (more && open.contains(queue.current)) {
      more = queue.moveNext();
    }
    if (!more) continue;
    open.add(queue.current);
    queues.add(queue);
  }
  return open.toList();
}
