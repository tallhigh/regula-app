// dart format off
// Üreten: dart tool/generate_pseudo_l10n.dart. Elle değiştirme.
// ignore_for_file: type=lint
import 'package:regula/l10n/generated/app_localizations_en.dart';

import 'pseudo.dart';

class PseudoLocalizations extends AppLocalizationsEn {

  @override
  String get appTitle => pseudo(super.appTitle);

  @override
  String dayCount(int count) =>
      pseudo(super.dayCount(count));

  @override
  String rulerRunning(int day, int bleedingDays) =>
      pseudo(super.rulerRunning(day, bleedingDays));

  @override
  String rulerRunningExpected(int day, int bleedingDays, int startDay, int endDay) =>
      pseudo(super.rulerRunningExpected(day, bleedingDays, startDay, endDay));

  @override
  String rulerFinished(String length, int bleedingDays) =>
      pseudo(super.rulerFinished(length, bleedingDays));

  @override
  String rulerFinishedFrom(String startDate, String length, int bleedingDays) =>
      pseudo(super.rulerFinishedFrom(startDate, length, bleedingDays));

  @override
  String get back => pseudo(super.back);

  @override
  String get close => pseudo(super.close);

  @override
  String get clearSelectionHint => pseudo(super.clearSelectionHint);

  @override
  String get notice => pseudo(super.notice);

  @override
  String get flowLabel => pseudo(super.flowLabel);

  @override
  String get flowNone => pseudo(super.flowNone);

  @override
  String get flowSpotting => pseudo(super.flowSpotting);

  @override
  String get flowLight => pseudo(super.flowLight);

  @override
  String get flowMedium => pseudo(super.flowMedium);

  @override
  String get flowHeavy => pseudo(super.flowHeavy);

  @override
  String get flowNotRecorded => pseudo(super.flowNotRecorded);

  @override
  String get painLabel => pseudo(super.painLabel);

  @override
  String painLevel(int level) =>
      pseudo(super.painLevel(level));

  @override
  String get painNone => pseudo(super.painNone);

  @override
  String get painWorst => pseudo(super.painWorst);

  @override
  String get moodLabel => pseudo(super.moodLabel);

  @override
  String get moodVeryBad => pseudo(super.moodVeryBad);

  @override
  String get moodBad => pseudo(super.moodBad);

  @override
  String get moodMedium => pseudo(super.moodMedium);

  @override
  String get moodGood => pseudo(super.moodGood);

  @override
  String get moodVeryGood => pseudo(super.moodVeryGood);

  @override
  String get severityOff => pseudo(super.severityOff);

  @override
  String get severityMild => pseudo(super.severityMild);

  @override
  String get severityModerate => pseudo(super.severityModerate);

  @override
  String get severityStrong => pseudo(super.severityStrong);

  @override
  String durationShort(int hours, int minutes) =>
      pseudo(super.durationShort(hours, minutes));

  @override
  String durationSpoken(int hours, int minutes) =>
      pseudo(super.durationSpoken(hours, minutes));

  @override
  String get durationNotRecorded => pseudo(super.durationNotRecorded);

  @override
  String get durationIncrease => pseudo(super.durationIncrease);

  @override
  String get durationDecrease => pseudo(super.durationDecrease);

  @override
  String get labelGroupPain => pseudo(super.labelGroupPain);

  @override
  String get labelGroupMood => pseudo(super.labelGroupMood);

  @override
  String get labelGroupBody => pseudo(super.labelGroupBody);

  @override
  String get labelGroupDigestion => pseudo(super.labelGroupDigestion);

  @override
  String get labelGroupSkin => pseudo(super.labelGroupSkin);

  @override
  String get labelGroupPcos => pseudo(super.labelGroupPcos);

  @override
  String get labelGroupPmdd => pseudo(super.labelGroupPmdd);

  @override
  String get labelGroupEndometriosis => pseudo(super.labelGroupEndometriosis);

  @override
  String get labelGroupMigraine => pseudo(super.labelGroupMigraine);

  @override
  String get labelGroupTrigger => pseudo(super.labelGroupTrigger);

  @override
  String get labelGroupCustom => pseudo(super.labelGroupCustom);

  @override
  String get labelCramps => pseudo(super.labelCramps);

  @override
  String get labelLowerBackPain => pseudo(super.labelLowerBackPain);

  @override
  String get labelHeadache => pseudo(super.labelHeadache);

  @override
  String get labelLegPain => pseudo(super.labelLegPain);

  @override
  String get labelIrritability => pseudo(super.labelIrritability);

  @override
  String get labelMoodSwings => pseudo(super.labelMoodSwings);

  @override
  String get labelLowMood => pseudo(super.labelLowMood);

  @override
  String get labelAnxiety => pseudo(super.labelAnxiety);

  @override
  String get labelTearfulness => pseudo(super.labelTearfulness);

  @override
  String get labelFatigue => pseudo(super.labelFatigue);

  @override
  String get labelBreastTenderness => pseudo(super.labelBreastTenderness);

  @override
  String get labelTroubleSleeping => pseudo(super.labelTroubleSleeping);

  @override
  String get labelDizziness => pseudo(super.labelDizziness);

  @override
  String get labelHotFlashes => pseudo(super.labelHotFlashes);

  @override
  String get labelBloating => pseudo(super.labelBloating);

  @override
  String get labelNausea => pseudo(super.labelNausea);

  @override
  String get labelConstipation => pseudo(super.labelConstipation);

  @override
  String get labelDiarrhea => pseudo(super.labelDiarrhea);

  @override
  String get labelFoodCravings => pseudo(super.labelFoodCravings);

  @override
  String get labelOilySkin => pseudo(super.labelOilySkin);

  @override
  String get labelDrySkin => pseudo(super.labelDrySkin);

  @override
  String get labelItching => pseudo(super.labelItching);

  @override
  String get labelAcne => pseudo(super.labelAcne);

  @override
  String get labelHairGrowth => pseudo(super.labelHairGrowth);

  @override
  String get labelHairThinning => pseudo(super.labelHairThinning);

  @override
  String get labelSkinDarkening => pseudo(super.labelSkinDarkening);

  @override
  String get labelTension => pseudo(super.labelTension);

  @override
  String get labelHopelessness => pseudo(super.labelHopelessness);

  @override
  String get labelOverwhelm => pseudo(super.labelOverwhelm);

  @override
  String get labelTroubleConcentrating => pseudo(super.labelTroubleConcentrating);

  @override
  String get labelLessInterest => pseudo(super.labelLessInterest);

  @override
  String get labelPelvicPain => pseudo(super.labelPelvicPain);

  @override
  String get labelBowelMovementPain => pseudo(super.labelBowelMovementPain);

  @override
  String get labelUrinationPain => pseudo(super.labelUrinationPain);

  @override
  String get labelPainDuringSex => pseudo(super.labelPainDuringSex);

  @override
  String get labelMigraineAttack => pseudo(super.labelMigraineAttack);

  @override
  String get labelAura => pseudo(super.labelAura);

  @override
  String get labelLightSensitivity => pseudo(super.labelLightSensitivity);

  @override
  String get labelSoundSensitivity => pseudo(super.labelSoundSensitivity);

  @override
  String get labelStress => pseudo(super.labelStress);

  @override
  String get labelShortSleep => pseudo(super.labelShortSleep);

  @override
  String get labelSkippedMeal => pseudo(super.labelSkippedMeal);

  @override
  String get labelAlcohol => pseudo(super.labelAlcohol);

  @override
  String get labelCaffeine => pseudo(super.labelCaffeine);

  @override
  String get labelWeatherChange => pseudo(super.labelWeatherChange);

  @override
  String get labelTravel => pseudo(super.labelTravel);

  @override
  String get labelIntenseExercise => pseudo(super.labelIntenseExercise);

  @override
  String get mainNavigation => pseudo(super.mainNavigation);

  @override
  String get tabToday => pseudo(super.tabToday);

  @override
  String get tabCalendar => pseudo(super.tabCalendar);

  @override
  String get tabPatterns => pseudo(super.tabPatterns);

  @override
  String get tabGuides => pseudo(super.tabGuides);

  @override
  String get tabSettings => pseudo(super.tabSettings);

  @override
  String get screenLog => pseudo(super.screenLog);

  @override
  String get screenPeriodNew => pseudo(super.screenPeriodNew);

  @override
  String get screenPeriodEdit => pseudo(super.screenPeriodEdit);

  @override
  String get screenPaywall => pseudo(super.screenPaywall);

  @override
  String get screenLabels => pseudo(super.screenLabels);

  @override
  String get screenReport => pseudo(super.screenReport);

  @override
  String get screenReportPreview => pseudo(super.screenReportPreview);

  @override
  String get screenPatternDetail => pseudo(super.screenPatternDetail);

  @override
  String get screenArticle => pseudo(super.screenArticle);

  @override
  String get screenTrackedTopics => pseudo(super.screenTrackedTopics);

  @override
  String get screenReminder => pseudo(super.screenReminder);

  @override
  String get screenLanguage => pseudo(super.screenLanguage);

  @override
  String get screenAppearance => pseudo(super.screenAppearance);

  @override
  String get screenWeekStart => pseudo(super.screenWeekStart);

  @override
  String get screenSources => pseudo(super.screenSources);

  @override
  String get screenPrivacyPolicy => pseudo(super.screenPrivacyPolicy);

  @override
  String get screenReportProblem => pseudo(super.screenReportProblem);

  @override
  String get screenPrivacy => pseudo(super.screenPrivacy);

  @override
  String get screenAppLock => pseudo(super.screenAppLock);

  @override
  String get screenOtherPin => pseudo(super.screenOtherPin);

  @override
  String get screenLockTimeout => pseudo(super.screenLockTimeout);

  @override
  String get screenBackup => pseudo(super.screenBackup);

  @override
  String get screenRestore => pseudo(super.screenRestore);

  @override
  String get screenCsvExport => pseudo(super.screenCsvExport);

  @override
  String get screenAutoDelete => pseudo(super.screenAutoDelete);

  @override
  String get screenDeleteAll => pseudo(super.screenDeleteAll);

  @override
  String get screenWelcome => pseudo(super.screenWelcome);

  @override
  String get screenWelcomeTopics => pseudo(super.screenWelcomeTopics);

  @override
  String get screenWelcomeLastPeriod => pseudo(super.screenWelcomeLastPeriod);

  @override
  String get screenWelcomeLock => pseudo(super.screenWelcomeLock);

  @override
  String get notificationTitle => pseudo(super.notificationTitle);

  @override
  String get notificationChannelName => pseudo(super.notificationChannelName);

  @override
  String get notificationDailyBody => pseudo(super.notificationDailyBody);

  @override
  String get notificationSubscriptionBody => pseudo(super.notificationSubscriptionBody);
}
