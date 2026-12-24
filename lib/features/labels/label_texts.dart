import 'package:regula/core/app_locales.dart';
import 'package:regula/domain/label_catalog.dart';
import 'package:regula/domain/records.dart';
import 'package:regula/l10n/generated/app_localizations.dart';

/// The only place that turns stored label keys into text.

/// What the user reads for [label]. A custom name is never translated.
///
/// Null for a built-in label this app version does not know. Lists leave such
/// a label out. Its records stay in the diary.
String? labelText(AppLocalizations l10n, Label label) {
  final builtIn = BuiltInLabel.byKey(label.key);
  return builtIn == null ? label.customName : builtInLabelText(l10n, builtIn);
}

/// The names of all built-in labels, open or closed, in every language of the
/// app. A custom label cannot have one of them, so a new language does not
/// show two labels with one name.
final Set<String> builtInLabelNames = {
  for (final locale in AppLocales.supported)
    for (final label in BuiltInLabel.values)
      builtInLabelText(lookupAppLocalizations(locale), label),
};

String labelGroupText(AppLocalizations l10n, LabelGroup group) =>
    switch (group) {
      LabelGroup.pain => l10n.labelGroupPain,
      LabelGroup.mood => l10n.labelGroupMood,
      LabelGroup.body => l10n.labelGroupBody,
      LabelGroup.digestion => l10n.labelGroupDigestion,
      LabelGroup.skin => l10n.labelGroupSkin,
      LabelGroup.pcos => l10n.labelGroupPcos,
      LabelGroup.pmdd => l10n.labelGroupPmdd,
      LabelGroup.endometriosis => l10n.labelGroupEndometriosis,
      LabelGroup.migraine => l10n.labelGroupMigraine,
      LabelGroup.trigger => l10n.labelGroupTrigger,
      LabelGroup.custom => l10n.labelGroupCustom,
    };

String labelKindText(AppLocalizations l10n, LabelKind kind) => switch (kind) {
  LabelKind.presence => l10n.labelsKindPresence,
  LabelKind.severity => l10n.labelsKindSeverity,
  LabelKind.severityAndDuration => l10n.labelsKindSeverityAndDuration,
  LabelKind.duration => l10n.labelsKindDuration,
};

String builtInLabelText(AppLocalizations l10n, BuiltInLabel label) =>
    switch (label) {
      BuiltInLabel.cramps => l10n.labelCramps,
      BuiltInLabel.lowerBackPain => l10n.labelLowerBackPain,
      BuiltInLabel.headache => l10n.labelHeadache,
      BuiltInLabel.legPain => l10n.labelLegPain,
      BuiltInLabel.irritability => l10n.labelIrritability,
      BuiltInLabel.moodSwings => l10n.labelMoodSwings,
      BuiltInLabel.lowMood => l10n.labelLowMood,
      BuiltInLabel.anxiety => l10n.labelAnxiety,
      BuiltInLabel.tearfulness => l10n.labelTearfulness,
      BuiltInLabel.fatigue => l10n.labelFatigue,
      BuiltInLabel.breastTenderness => l10n.labelBreastTenderness,
      BuiltInLabel.troubleSleeping => l10n.labelTroubleSleeping,
      BuiltInLabel.dizziness => l10n.labelDizziness,
      BuiltInLabel.hotFlashes => l10n.labelHotFlashes,
      BuiltInLabel.bloating => l10n.labelBloating,
      BuiltInLabel.nausea => l10n.labelNausea,
      BuiltInLabel.constipation => l10n.labelConstipation,
      BuiltInLabel.diarrhea => l10n.labelDiarrhea,
      BuiltInLabel.foodCravings => l10n.labelFoodCravings,
      BuiltInLabel.oilySkin => l10n.labelOilySkin,
      BuiltInLabel.drySkin => l10n.labelDrySkin,
      BuiltInLabel.itching => l10n.labelItching,
      BuiltInLabel.acne => l10n.labelAcne,
      BuiltInLabel.hairGrowth => l10n.labelHairGrowth,
      BuiltInLabel.hairThinning => l10n.labelHairThinning,
      BuiltInLabel.skinDarkening => l10n.labelSkinDarkening,
      BuiltInLabel.tension => l10n.labelTension,
      BuiltInLabel.hopelessness => l10n.labelHopelessness,
      BuiltInLabel.overwhelm => l10n.labelOverwhelm,
      BuiltInLabel.troubleConcentrating => l10n.labelTroubleConcentrating,
      BuiltInLabel.lessInterest => l10n.labelLessInterest,
      BuiltInLabel.pelvicPain => l10n.labelPelvicPain,
      BuiltInLabel.bowelMovementPain => l10n.labelBowelMovementPain,
      BuiltInLabel.urinationPain => l10n.labelUrinationPain,
      BuiltInLabel.painDuringSex => l10n.labelPainDuringSex,
      BuiltInLabel.migraineAttack => l10n.labelMigraineAttack,
      BuiltInLabel.aura => l10n.labelAura,
      BuiltInLabel.lightSensitivity => l10n.labelLightSensitivity,
      BuiltInLabel.soundSensitivity => l10n.labelSoundSensitivity,
      BuiltInLabel.stress => l10n.labelStress,
      BuiltInLabel.shortSleep => l10n.labelShortSleep,
      BuiltInLabel.skippedMeal => l10n.labelSkippedMeal,
      BuiltInLabel.alcohol => l10n.labelAlcohol,
      BuiltInLabel.caffeine => l10n.labelCaffeine,
      BuiltInLabel.weatherChange => l10n.labelWeatherChange,
      BuiltInLabel.travel => l10n.labelTravel,
      BuiltInLabel.intenseExercise => l10n.labelIntenseExercise,
    };
