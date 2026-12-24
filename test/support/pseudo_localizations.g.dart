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

  @override
  String get previousMonth => pseudo(super.previousMonth);

  @override
  String get nextMonth => pseudo(super.nextMonth);

  @override
  String get weekdayMonday => pseudo(super.weekdayMonday);

  @override
  String get weekdayTuesday => pseudo(super.weekdayTuesday);

  @override
  String get weekdayWednesday => pseudo(super.weekdayWednesday);

  @override
  String get weekdayThursday => pseudo(super.weekdayThursday);

  @override
  String get weekdayFriday => pseudo(super.weekdayFriday);

  @override
  String get weekdaySaturday => pseudo(super.weekdaySaturday);

  @override
  String get weekdaySunday => pseudo(super.weekdaySunday);

  @override
  String pinDigitsEntered(int count) =>
      pseudo(super.pinDigitsEntered(count));

  @override
  String get pinDeleteDigit => pseudo(super.pinDeleteDigit);

  @override
  String get continueAction => pseudo(super.continueAction);

  @override
  String get tryAgain => pseudo(super.tryAgain);

  @override
  String get saveFailed => pseudo(super.saveFailed);

  @override
  String get loadFailed => pseudo(super.loadFailed);

  @override
  String get topicIrregularCycle => pseudo(super.topicIrregularCycle);

  @override
  String get topicIrregularCycleDetail => pseudo(super.topicIrregularCycleDetail);

  @override
  String get topicPcos => pseudo(super.topicPcos);

  @override
  String get topicPcosDetail => pseudo(super.topicPcosDetail);

  @override
  String get topicPmdd => pseudo(super.topicPmdd);

  @override
  String get topicPmddDetail => pseudo(super.topicPmddDetail);

  @override
  String get topicEndometriosis => pseudo(super.topicEndometriosis);

  @override
  String get topicEndometriosisDetail => pseudo(super.topicEndometriosisDetail);

  @override
  String get topicMigraine => pseudo(super.topicMigraine);

  @override
  String get topicMigraineDetail => pseudo(super.topicMigraineDetail);

  @override
  String get topicMedication => pseudo(super.topicMedication);

  @override
  String get topicMedicationDetail => pseudo(super.topicMedicationDetail);

  @override
  String get welcomeHeading => pseudo(super.welcomeHeading);

  @override
  String get welcomeBody => pseudo(super.welcomeBody);

  @override
  String get welcomePrivacy => pseudo(super.welcomePrivacy);

  @override
  String get welcomeDrawing => pseudo(super.welcomeDrawing);

  @override
  String get welcomeStart => pseudo(super.welcomeStart);

  @override
  String welcomeStep(int step, int total) =>
      pseudo(super.welcomeStep(step, total));

  @override
  String get welcomeTopicsHeading => pseudo(super.welcomeTopicsHeading);

  @override
  String get welcomeTopicsNote => pseudo(super.welcomeTopicsNote);

  @override
  String get welcomeLastPeriodHeading => pseudo(super.welcomeLastPeriodHeading);

  @override
  String get welcomeLastPeriodCalendar => pseudo(super.welcomeLastPeriodCalendar);

  @override
  String get welcomeLastPeriodUnknown => pseudo(super.welcomeLastPeriodUnknown);

  @override
  String get showPredictions => pseudo(super.showPredictions);

  @override
  String get showPredictionsDetail => pseudo(super.showPredictionsDetail);

  @override
  String get welcomeLockHeading => pseudo(super.welcomeLockHeading);

  @override
  String get welcomeLockBody => pseudo(super.welcomeLockBody);

  @override
  String get pin => pseudo(super.pin);

  @override
  String pinLength(int min, int max) =>
      pseudo(super.pinLength(min, max));

  @override
  String get faceId => pseudo(super.faceId);

  @override
  String get faceIdDetail => pseudo(super.faceIdDetail);

  @override
  String get biometrics => pseudo(super.biometrics);

  @override
  String get biometricsDetail => pseudo(super.biometricsDetail);

  @override
  String get hidePreview => pseudo(super.hidePreview);

  @override
  String get hidePreviewDetail => pseudo(super.hidePreviewDetail);

  @override
  String get pinForgottenTitle => pseudo(super.pinForgottenTitle);

  @override
  String get pinForgottenBody => pseudo(super.pinForgottenBody);

  @override
  String get pinCreate => pseudo(super.pinCreate);

  @override
  String get pinRepeat => pseudo(super.pinRepeat);

  @override
  String get pinMismatch => pseudo(super.pinMismatch);

  @override
  String get pinEasyTitle => pseudo(super.pinEasyTitle);

  @override
  String get pinEasyBody => pseudo(super.pinEasyBody);

  @override
  String get pinEasyKeep => pseudo(super.pinEasyKeep);

  @override
  String get pinEasyChange => pseudo(super.pinEasyChange);

  @override
  String get pinSaving => pseudo(super.pinSaving);

  @override
  String get pinSetTitle => pseudo(super.pinSetTitle);

  @override
  String pinSetNoBiometrics(String method) =>
      pseudo(super.pinSetNoBiometrics(method));

  @override
  String get notNow => pseudo(super.notNow);

  @override
  String get biometricPromptTitle => pseudo(super.biometricPromptTitle);

  @override
  String get biometricPromptCancel => pseudo(super.biometricPromptCancel);

  @override
  String get cancel => pseudo(super.cancel);

  @override
  String get lockDiary => pseudo(super.lockDiary);

  @override
  String dateSpan(String start, String end) =>
      pseudo(super.dateSpan(start, end));

  @override
  String get todayCycleDay => pseudo(super.todayCycleDay);

  @override
  String todayCycleDaySpoken(int day) =>
      pseudo(super.todayCycleDaySpoken(day));

  @override
  String todayLastPeriod(String dates) =>
      pseudo(super.todayLastPeriod(dates));

  @override
  String todayPeriodDay(int day) =>
      pseudo(super.todayPeriodDay(day));

  @override
  String todayRange(String start, String end) =>
      pseudo(super.todayRange(start, end));

  @override
  String todayNextRange(String start, String end) =>
      pseudo(super.todayNextRange(start, end));

  @override
  String get todayRangeOpen => pseudo(super.todayRangeOpen);

  @override
  String todayRangeEndedAgo(int count) =>
      pseudo(super.todayRangeEndedAgo(count));

  @override
  String get todayRangeEnded => pseudo(super.todayRangeEnded);

  @override
  String get todayRangeEndedDetail => pseudo(super.todayRangeEndedDetail);

  @override
  String todayReason(int count, int min, int max) =>
      pseudo(super.todayReason(count, min, max));

  @override
  String todayReasonCounted(int count, int min, int max) =>
      pseudo(super.todayReasonCounted(count, min, max));

  @override
  String todayReasonSame(int count, int days) =>
      pseudo(super.todayReasonSame(count, days));

  @override
  String todayNotEnough(int count) =>
      pseudo(super.todayNotEnough(count));

  @override
  String todayCyclesSoFar(int count) =>
      pseudo(super.todayCyclesSoFar(count));

  @override
  String get todayPredictionsOff => pseudo(super.todayPredictionsOff);

  @override
  String get todayPredictionsOn => pseudo(super.todayPredictionsOn);

  @override
  String get todayPredictionsOnSpoken => pseudo(super.todayPredictionsOnSpoken);

  @override
  String get todayEmptyTitle => pseudo(super.todayEmptyTitle);

  @override
  String get todayEmptyRuler => pseudo(super.todayEmptyRuler);

  @override
  String get todayEmptyBody => pseudo(super.todayEmptyBody);

  @override
  String todayEmptyBodyRange(int count) =>
      pseudo(super.todayEmptyBodyRange(count));

  @override
  String get todayAddPeriod => pseudo(super.todayAddPeriod);

  @override
  String get todayBleedingQuestion => pseudo(super.todayBleedingQuestion);

  @override
  String get todayLogWholeDay => pseudo(super.todayLogWholeDay);

  @override
  String get todayNewPeriodTitle => pseudo(super.todayNewPeriodTitle);

  @override
  String get todayNewPeriodYes => pseudo(super.todayNewPeriodYes);

  @override
  String get todayNewPeriodNo => pseudo(super.todayNewPeriodNo);

  @override
  String get todayInBetweenDetail => pseudo(super.todayInBetweenDetail);

  @override
  String get todayPeriodChangeTitle => pseudo(super.todayPeriodChangeTitle);

  @override
  String get todayPeriodRemoved => pseudo(super.todayPeriodRemoved);

  @override
  String get todayPeriodMerged => pseudo(super.todayPeriodMerged);

  @override
  String get todayPeriodChange => pseudo(super.todayPeriodChange);

  @override
  String get todayLoading => pseudo(super.todayLoading);

  @override
  String get undo => pseudo(super.undo);

  @override
  String get edit => pseudo(super.edit);

  @override
  String get save => pseudo(super.save);

  @override
  String get calendarMenu => pseudo(super.calendarMenu);

  @override
  String get calendarMenuPeriods => pseudo(super.calendarMenuPeriods);

  @override
  String get calendarExpectedRange => pseudo(super.calendarExpectedRange);

  @override
  String get calendarSymptom => pseudo(super.calendarSymptom);

  @override
  String get calendarDayToday => pseudo(super.calendarDayToday);

  @override
  String calendarDayBleeding(String level) =>
      pseudo(super.calendarDayBleeding(level));

  @override
  String get calendarDayBleedingNoLevel => pseudo(super.calendarDayBleedingNoLevel);

  @override
  String get calendarDayNoBleeding => pseudo(super.calendarDayNoBleeding);

  @override
  String calendarDaySymptom(String level) =>
      pseudo(super.calendarDaySymptom(level));

  @override
  String get calendarDaySymptomNoLevel => pseudo(super.calendarDaySymptomNoLevel);

  @override
  String get calendarDayExpected => pseudo(super.calendarDayExpected);

  @override
  String get calendarDayRecorded => pseudo(super.calendarDayRecorded);

  @override
  String get calendarDayNotRecorded => pseudo(super.calendarDayNotRecorded);

  @override
  String calendarDayParts(String first, String second) =>
      pseudo(super.calendarDayParts(first, second));

  @override
  String calendarStartAdded(String day) =>
      pseudo(super.calendarStartAdded(day));

  @override
  String get periodDeleted => pseudo(super.periodDeleted);

  @override
  String get periodStart => pseudo(super.periodStart);

  @override
  String get periodEnd => pseudo(super.periodEnd);

  @override
  String get periodPickDay => pseudo(super.periodPickDay);

  @override
  String get periodFirstDay => pseudo(super.periodFirstDay);

  @override
  String get periodLastDay => pseudo(super.periodLastDay);

  @override
  String get periodDailyFlow => pseudo(super.periodDailyFlow);

  @override
  String get periodExclude => pseudo(super.periodExclude);

  @override
  String get periodExcludeDetail => pseudo(super.periodExcludeDetail);

  @override
  String get periodSaveAndNext => pseudo(super.periodSaveAndNext);

  @override
  String periodAdded(String dates) =>
      pseudo(super.periodAdded(dates));

  @override
  String get periodDelete => pseudo(super.periodDelete);

  @override
  String periodOverlap(String dates) =>
      pseudo(super.periodOverlap(dates));

  @override
  String get periodInFuture => pseudo(super.periodInFuture);

  @override
  String get periodMergeTitle => pseudo(super.periodMergeTitle);

  @override
  String periodMergeBody(String dates) =>
      pseudo(super.periodMergeBody(dates));

  @override
  String get periodMerge => pseudo(super.periodMerge);

  @override
  String get periodMergeNo => pseudo(super.periodMergeNo);

  @override
  String periodLevelsCleared(String dates) =>
      pseudo(super.periodLevelsCleared(dates));

  @override
  String periodDaysUnflagged(String dates) =>
      pseudo(super.periodDaysUnflagged(dates));

  @override
  String periodMergeSpottingBody(String dates) =>
      pseudo(super.periodMergeSpottingBody(dates));

  @override
  String periodDaysJoin(String dates) =>
      pseudo(super.periodDaysJoin(dates));

  @override
  String periodDaysJoinNote(String dates) =>
      pseudo(super.periodDaysJoinNote(dates));

  @override
  String get periodsMergedNoNote => pseudo(super.periodsMergedNoNote);

  @override
  String periodAnswersRemoved(int count) =>
      pseudo(super.periodAnswersRemoved(count));

  @override
  String calendarStartJoined(String dates) =>
      pseudo(super.calendarStartJoined(dates));

  @override
  String get calendarDayEditPeriod => pseudo(super.calendarDayEditPeriod);

  @override
  String get periodAllNone => pseudo(super.periodAllNone);

  @override
  String get periodAllNoneStored => pseudo(super.periodAllNoneStored);

  @override
  String get periodNotFound => pseudo(super.periodNotFound);

  @override
  String get lockEnterPin => pseudo(super.lockEnterPin);

  @override
  String get lockChecking => pseudo(super.lockChecking);

  @override
  String get lockWrongPin => pseudo(super.lockWrongPin);

  @override
  String get lockOpenFailed => pseudo(super.lockOpenFailed);

  @override
  String get lockConfirm => pseudo(super.lockConfirm);

  @override
  String lockUseBiometrics(String method) =>
      pseudo(super.lockUseBiometrics(method));

  @override
  String lockBiometricsBusy(String method) =>
      pseudo(super.lockBiometricsBusy(method));

  @override
  String get lockBiometricsChanged => pseudo(super.lockBiometricsChanged);

  @override
  String get pinWaitTitle => pseudo(super.pinWaitTitle);

  @override
  String get pinWaitBody => pseudo(super.pinWaitBody);

  @override
  String pinWaitSpoken(int minutes, int seconds) =>
      pseudo(super.pinWaitSpoken(minutes, seconds));

  @override
  String get pinChange => pseudo(super.pinChange);

  @override
  String get pinCurrent => pseudo(super.pinCurrent);

  @override
  String get pinCurrentWrong => pseudo(super.pinCurrentWrong);

  @override
  String get pinNew => pseudo(super.pinNew);

  @override
  String get pinNotUsable => pseudo(super.pinNotUsable);

  @override
  String get pinChanged => pseudo(super.pinChanged);

  @override
  String get done => pseudo(super.done);

  @override
  String get settingOn => pseudo(super.settingOn);

  @override
  String get settingOff => pseudo(super.settingOff);

  @override
  String get otherPinHeading => pseudo(super.otherPinHeading);

  @override
  String get otherPinReal => pseudo(super.otherPinReal);

  @override
  String get otherPinRealDetail => pseudo(super.otherPinRealDetail);

  @override
  String get otherPinRealDrawing => pseudo(super.otherPinRealDrawing);

  @override
  String get otherPinDetail => pseudo(super.otherPinDetail);

  @override
  String get otherPinDrawing => pseudo(super.otherPinDrawing);

  @override
  String get otherPinHiddenTitle => pseudo(super.otherPinHiddenTitle);

  @override
  String get otherPinHiddenBody => pseudo(super.otherPinHiddenBody);

  @override
  String get otherPinKeysTitle => pseudo(super.otherPinKeysTitle);

  @override
  String get otherPinKeysBody => pseudo(super.otherPinKeysBody);

  @override
  String otherPinBiometricsTitle(String method) =>
      pseudo(super.otherPinBiometricsTitle(method));

  @override
  String get otherPinBiometricsBody => pseudo(super.otherPinBiometricsBody);

  @override
  String get otherPinOnlyPin => pseudo(super.otherPinOnlyPin);

  @override
  String otherPinOnlyPinDetail(String method) =>
      pseudo(super.otherPinOnlyPinDetail(method));

  @override
  String get otherPinSet => pseudo(super.otherPinSet);

  @override
  String get otherPinChange => pseudo(super.otherPinChange);

  @override
  String get otherPinEnter => pseudo(super.otherPinEnter);

  @override
  String get otherPinDone => pseudo(super.otherPinDone);

  @override
  String get pinSet => pseudo(super.pinSet);

  @override
  String get otherPinNeedsPinTitle => pseudo(super.otherPinNeedsPinTitle);

  @override
  String get otherPinNeedsPinBody => pseudo(super.otherPinNeedsPinBody);

  @override
  String get pinChangeBroken => pseudo(super.pinChangeBroken);

  @override
  String biometricsOff(String method) =>
      pseudo(super.biometricsOff(method));

  @override
  String otherPinBiometricsFailed(String method) =>
      pseudo(super.otherPinBiometricsFailed(method));

  @override
  String get rulerContinues => pseudo(super.rulerContinues);

  @override
  String get rulerNotDrawn => pseudo(super.rulerNotDrawn);

  @override
  String rulerNotDrawnFrom(String startDate, String length) =>
      pseudo(super.rulerNotDrawnFrom(startDate, length));

  @override
  String patternsRange(int min, int max) =>
      pseudo(super.patternsRange(min, max));

  @override
  String patternsSameLength(int count, int days) =>
      pseudo(super.patternsSameLength(count, days));

  @override
  String patternsLegend(int count) =>
      pseudo(super.patternsLegend(count));

  @override
  String patternsCycleSpoken(String cycle, int symptomDays) =>
      pseudo(super.patternsCycleSpoken(cycle, symptomDays));

  @override
  String patternsMonthSymptoms(String month) =>
      pseudo(super.patternsMonthSymptoms(month));

  @override
  String patternsRecordedDays(int count) =>
      pseudo(super.patternsRecordedDays(count));

  @override
  String get patternsMonthNoRecord => pseudo(super.patternsMonthNoRecord);

  @override
  String get patternsMonthNoSymptom => pseudo(super.patternsMonthNoSymptom);

  @override
  String get patternsFirstCycle => pseudo(super.patternsFirstCycle);

  @override
  String get patternsSecondCycle => pseudo(super.patternsSecondCycle);

  @override
  String patternsNeeds(int cycles, int days) =>
      pseudo(super.patternsNeeds(cycles, days));

  @override
  String patternsNeedsDays(int days) =>
      pseudo(super.patternsNeedsDays(days));

  @override
  String get patternsCompletedCycles => pseudo(super.patternsCompletedCycles);

  @override
  String get patternsSymptomRecord => pseudo(super.patternsSymptomRecord);

  @override
  String patternsProgress(int done, int total) =>
      pseudo(super.patternsProgress(done, total));

  @override
  String patternsProgressDays(int done, int total) =>
      pseudo(super.patternsProgressDays(done, total));

  @override
  String patternsProgressSpoken(String name, int done, int total) =>
      pseudo(super.patternsProgressSpoken(name, done, total));

  @override
  String get patternsLogToday => pseudo(super.patternsLogToday);

  @override
  String get patternsAddPeriods => pseudo(super.patternsAddPeriods);

  @override
  String patternsSummaryTitle(String month) =>
      pseudo(super.patternsSummaryTitle(month));

  @override
  String get patternsSummaryRecords => pseudo(super.patternsSummaryRecords);

  @override
  String get patternsSummaryBleeding => pseudo(super.patternsSummaryBleeding);

  @override
  String get patternsSummarySymptoms => pseudo(super.patternsSummarySymptoms);

  @override
  String patternsFound(String first, String second) =>
      pseudo(super.patternsFound(first, second));

  @override
  String patternsFoundPaid(int days) =>
      pseudo(super.patternsFoundPaid(days));

  @override
  String patternsFoundOpen(int days) =>
      pseudo(super.patternsFoundOpen(days));

  @override
  String patternsFoundMore(int count) =>
      pseudo(super.patternsFoundMore(count));

  @override
  String get patternsPro => pseudo(super.patternsPro);

  @override
  String get patternsSleep => pseudo(super.patternsSleep);

  @override
  String get patternsCycleDay => pseudo(super.patternsCycleDay);

  @override
  String get patternsPain => pseudo(super.patternsPain);

  @override
  String get patternsMood => pseudo(super.patternsMood);

  @override
  String get labelsSearch => pseudo(super.labelsSearch);

  @override
  String get labelsAdd => pseudo(super.labelsAdd);

  @override
  String get labelsArrange => pseudo(super.labelsArrange);

  @override
  String get labelsArrangeDone => pseudo(super.labelsArrangeDone);

  @override
  String get labelsNotFound => pseudo(super.labelsNotFound);

  @override
  String get labelsClearSearch => pseudo(super.labelsClearSearch);

  @override
  String get labelsKindPresence => pseudo(super.labelsKindPresence);

  @override
  String get labelsKindSeverity => pseudo(super.labelsKindSeverity);

  @override
  String get labelsKindSeverityAndDuration => pseudo(super.labelsKindSeverityAndDuration);

  @override
  String get labelsKindDuration => pseudo(super.labelsKindDuration);

  @override
  String labelsHidden(String kind) =>
      pseudo(super.labelsHidden(kind));

  @override
  String labelsMoveUp(String label, int place, int count) =>
      pseudo(super.labelsMoveUp(label, place, count));

  @override
  String labelsMoveDown(String label, int place, int count) =>
      pseudo(super.labelsMoveDown(label, place, count));

  @override
  String labelsChange(String label) =>
      pseudo(super.labelsChange(label));

  @override
  String labelsPlanRoom(int used, int limit) =>
      pseudo(super.labelsPlanRoom(used, limit));

  @override
  String labelsPlanOver(int limit) =>
      pseudo(super.labelsPlanOver(limit));

  @override
  String get labelsRemoveLimit => pseudo(super.labelsRemoveLimit);

  @override
  String get labelsFullTitle => pseudo(super.labelsFullTitle);

  @override
  String labelsFullBody(int limit) =>
      pseudo(super.labelsFullBody(limit));

  @override
  String get labelsNewTitle => pseudo(super.labelsNewTitle);

  @override
  String get labelsEditTitle => pseudo(super.labelsEditTitle);

  @override
  String get labelsName => pseudo(super.labelsName);

  @override
  String get labelsRenameNote => pseudo(super.labelsRenameNote);

  @override
  String get labelsKind => pseudo(super.labelsKind);

  @override
  String get labelsKindNote => pseudo(super.labelsKindNote);

  @override
  String get labelsNameEmpty => pseudo(super.labelsNameEmpty);

  @override
  String labelsNameTooLong(int max) =>
      pseudo(super.labelsNameTooLong(max));

  @override
  String get labelsNameTaken => pseudo(super.labelsNameTaken);

  @override
  String get labelsDelete => pseudo(super.labelsDelete);

  @override
  String get labelsDeleteTitle => pseudo(super.labelsDeleteTitle);

  @override
  String labelsDeleteBody(int days) =>
      pseudo(super.labelsDeleteBody(days));

  @override
  String get labelsDeleteHideHint => pseudo(super.labelsDeleteHideHint);

  @override
  String get labelsDeleteIsHidden => pseudo(super.labelsDeleteIsHidden);

  @override
  String get labelsHide => pseudo(super.labelsHide);

  @override
  String get labelsDeleteConfirm => pseudo(super.labelsDeleteConfirm);

  @override
  String get labelsAdded => pseudo(super.labelsAdded);

  @override
  String get labelsDeleted => pseudo(super.labelsDeleted);

  @override
  String get labelsHiddenDone => pseudo(super.labelsHiddenDone);

  @override
  String logCycleDay(int day) =>
      pseudo(super.logCycleDay(day));

  @override
  String get logPreviousDay => pseudo(super.logPreviousDay);

  @override
  String get logNextDay => pseudo(super.logNextDay);

  @override
  String get logSymptoms => pseudo(super.logSymptoms);

  @override
  String get logSeverityHint => pseudo(super.logSeverityHint);

  @override
  String get logNoSymptoms => pseudo(super.logNoSymptoms);

  @override
  String get logNoSymptomsTitle => pseudo(super.logNoSymptomsTitle);

  @override
  String logNoSymptomsBody(String labels) =>
      pseudo(super.logNoSymptomsBody(labels));

  @override
  String get logNoSymptomsYes => pseudo(super.logNoSymptomsYes);

  @override
  String get logSleep => pseudo(super.logSleep);

  @override
  String get logSleepToday => pseudo(super.logSleepToday);

  @override
  String get logSleepPast => pseudo(super.logSleepPast);

  @override
  String get logSleepClear => pseudo(super.logSleepClear);

  @override
  String get logMedicationNotYet => pseudo(super.logMedicationNotYet);

  @override
  String get logMedicationTaken => pseudo(super.logMedicationTaken);

  @override
  String get logMedicationNoTime => pseudo(super.logMedicationNoTime);

  @override
  String get logMedicationAdd => pseudo(super.logMedicationAdd);

  @override
  String get logMedicationName => pseudo(super.logMedicationName);

  @override
  String get logMedicationNameMissing => pseudo(super.logMedicationNameMissing);

  @override
  String get logMedicationDose => pseudo(super.logMedicationDose);

  @override
  String get logMedicationTime => pseudo(super.logMedicationTime);

  @override
  String get logMedicationKind => pseudo(super.logMedicationKind);

  @override
  String get logMedicationKindMedication => pseudo(super.logMedicationKindMedication);

  @override
  String get logMedicationKindSupplement => pseudo(super.logMedicationKindSupplement);

  @override
  String get logMedicationEarlier => pseudo(super.logMedicationEarlier);

  @override
  String get logMedicationToList => pseudo(super.logMedicationToList);

  @override
  String get logMedicationChangeTime => pseudo(super.logMedicationChangeTime);

  @override
  String get logMedicationRemove => pseudo(super.logMedicationRemove);

  @override
  String get logNote => pseudo(super.logNote);

  @override
  String get logNoteHint => pseudo(super.logNoteHint);

  @override
  String get logNoteHintPast => pseudo(super.logNoteHintPast);

  @override
  String get logLeaveTitle => pseudo(super.logLeaveTitle);

  @override
  String get logLeaveBody => pseudo(super.logLeaveBody);

  @override
  String get logLeaveDiscard => pseudo(super.logLeaveDiscard);

  @override
  String get logLeaveStay => pseudo(super.logLeaveStay);

  @override
  String get logDraftBack => pseudo(super.logDraftBack);

  @override
  String get logDraftDiscard => pseudo(super.logDraftDiscard);

  @override
  String get logDayOverTitle => pseudo(super.logDayOverTitle);

  @override
  String logDayOverBody(String date) =>
      pseudo(super.logDayOverBody(date));

  @override
  String get logDayOverYes => pseudo(super.logDayOverYes);

  @override
  String get logInBetweenTitle => pseudo(super.logInBetweenTitle);

  @override
  String logInBetweenBody(String dates) =>
      pseudo(super.logInBetweenBody(dates));

  @override
  String get logInBetweenYes => pseudo(super.logInBetweenYes);

  @override
  String get logTimeHour => pseudo(super.logTimeHour);

  @override
  String get logTimeMinute => pseudo(super.logTimeMinute);

  @override
  String logTimeLess(String unit) =>
      pseudo(super.logTimeLess(unit));

  @override
  String logTimeMore(String unit) =>
      pseudo(super.logTimeMore(unit));

  @override
  String get logTimeNone => pseudo(super.logTimeNone);

  @override
  String get settingsPlanFree => pseudo(super.settingsPlanFree);

  @override
  String get settingsPlanFreeDetail => pseudo(super.settingsPlanFreeDetail);

  @override
  String get settingsPlanPlus => pseudo(super.settingsPlanPlus);

  @override
  String get settingsPlanPlusDetail => pseudo(super.settingsPlanPlusDetail);

  @override
  String get settingsPlanPro => pseudo(super.settingsPlanPro);

  @override
  String get settingsPlanProDetail => pseudo(super.settingsPlanProDetail);

  @override
  String get settingsManagePlan => pseudo(super.settingsManagePlan);

  @override
  String get settingsManagePlanClosed => pseudo(super.settingsManagePlanClosed);

  @override
  String get settingsManagePlanFailed => pseudo(super.settingsManagePlanFailed);

  @override
  String get settingsTracking => pseudo(super.settingsTracking);

  @override
  String settingsLabelCount(int count) =>
      pseudo(super.settingsLabelCount(count));

  @override
  String get settingsTopicsNone => pseudo(super.settingsTopicsNone);

  @override
  String settingsTopicsJoin(String before, String next) =>
      pseudo(super.settingsTopicsJoin(before, next));

  @override
  String get settingsTopicsNote => pseudo(super.settingsTopicsNote);

  @override
  String get settingsData => pseudo(super.settingsData);

  @override
  String get settingsPrivacyDetail => pseudo(super.settingsPrivacyDetail);

  @override
  String get settingsNotifications => pseudo(super.settingsNotifications);

  @override
  String get settingsReminderDetail => pseudo(super.settingsReminderDetail);

  @override
  String get settingsReminderTime => pseudo(super.settingsReminderTime);

  @override
  String get settingsReminderDenied => pseudo(super.settingsReminderDenied);

  @override
  String get settingsReminderBlocked => pseudo(super.settingsReminderBlocked);

  @override
  String get settingsReminderFailed => pseudo(super.settingsReminderFailed);

  @override
  String get settingsDisplay => pseudo(super.settingsDisplay);

  @override
  String settingsDeviceLanguage(String language) =>
      pseudo(super.settingsDeviceLanguage(language));

  @override
  String get appearanceSystem => pseudo(super.appearanceSystem);

  @override
  String get appearanceLight => pseudo(super.appearanceLight);

  @override
  String get appearanceDark => pseudo(super.appearanceDark);

  @override
  String weekStartRegion(String day) =>
      pseudo(super.weekStartRegion(day));

  @override
  String get settingsAbout => pseudo(super.settingsAbout);

  @override
  String get settingsReportDetail => pseudo(super.settingsReportDetail);

  @override
  String get settingsLicenses => pseudo(super.settingsLicenses);

  @override
  String get settingsVersion => pseudo(super.settingsVersion);

  @override
  String get settingsDisclaimer => pseudo(super.settingsDisclaimer);

  @override
  String get privacyAccounts => pseudo(super.privacyAccounts);

  @override
  String get privacyAds => pseudo(super.privacyAds);

  @override
  String get privacyTrackers => pseudo(super.privacyTrackers);

  @override
  String privacyCountSpoken(String count, String name) =>
      pseudo(super.privacyCountSpoken(count, name));

  @override
  String get privacyIntro => pseudo(super.privacyIntro);

  @override
  String get privacyLock => pseudo(super.privacyLock);

  @override
  String get privacyLockFaceId => pseudo(super.privacyLockFaceId);

  @override
  String get privacyLockBiometrics => pseudo(super.privacyLockBiometrics);

  @override
  String get privacyTransfer => pseudo(super.privacyTransfer);

  @override
  String get privacyBackupDetail => pseudo(super.privacyBackupDetail);

  @override
  String get privacyCsvDetail => pseudo(super.privacyCsvDetail);

  @override
  String get privacyDeletion => pseudo(super.privacyDeletion);

  @override
  String get lockTimeoutNow => pseudo(super.lockTimeoutNow);

  @override
  String lockTimeoutMinutes(int count) =>
      pseudo(super.lockTimeoutMinutes(count));

  @override
  String get deleteAllHeading => pseudo(super.deleteAllHeading);

  @override
  String deleteAllBody(int periods, int days) =>
      pseudo(super.deleteAllBody(periods, days));

  @override
  String get deleteAllBodyUncounted => pseudo(super.deleteAllBodyUncounted);

  @override
  String get deleteAllReminder => pseudo(super.deleteAllReminder);

  @override
  String get deleteAllPin => pseudo(super.deleteAllPin);

  @override
  String get deleteAllBackupsTitle => pseudo(super.deleteAllBackupsTitle);

  @override
  String get deleteAllBackupsDetail => pseudo(super.deleteAllBackupsDetail);

  @override
  String get deleteAllPlanTitle => pseudo(super.deleteAllPlanTitle);

  @override
  String get deleteAllPlanAppStore => pseudo(super.deleteAllPlanAppStore);

  @override
  String get deleteAllPlanGooglePlay => pseudo(super.deleteAllPlanGooglePlay);

  @override
  String get deleteAllBackupFirst => pseudo(super.deleteAllBackupFirst);

  @override
  String get deleteAllWord => pseudo(super.deleteAllWord);

  @override
  String deleteAllWordLabel(String word) =>
      pseudo(super.deleteAllWordLabel(word));

  @override
  String deleteAllWordWrong(String word) =>
      pseudo(super.deleteAllWordWrong(word));

  @override
  String get deleteAllConfirm => pseudo(super.deleteAllConfirm);

  @override
  String get deleteAllFailed => pseudo(super.deleteAllFailed);

  @override
  String get diaryNowEmpty => pseudo(super.diaryNowEmpty);

  @override
  String get startOverTitle => pseudo(super.startOverTitle);

  @override
  String get startOverBody => pseudo(super.startOverBody);

  @override
  String get startOver => pseudo(super.startOver);

  @override
  String get startOverQuestion => pseudo(super.startOverQuestion);

  @override
  String get startOverQuestionBody => pseudo(super.startOverQuestionBody);

  @override
  String get startOverConfirm => pseudo(super.startOverConfirm);

  @override
  String get startOverEnterPin => pseudo(super.startOverEnterPin);

  @override
  String get sourcesHeading => pseudo(super.sourcesHeading);

  @override
  String get disclaimerHeading => pseudo(super.disclaimerHeading);

  @override
  String get draftTitle => pseudo(super.draftTitle);

  @override
  String get sourcesDraft => pseudo(super.sourcesDraft);

  @override
  String get disclaimerDraft => pseudo(super.disclaimerDraft);

  @override
  String get privacyPolicyDraft => pseudo(super.privacyPolicyDraft);

  @override
  String get textNotReady => pseudo(super.textNotReady);

  @override
  String get reportProblemIntro => pseudo(super.reportProblemIntro);

  @override
  String get reportProblemText => pseudo(super.reportProblemText);

  @override
  String get reportProblemOpen => pseudo(super.reportProblemOpen);

  @override
  String get reportProblemClosed => pseudo(super.reportProblemClosed);

  @override
  String get reportProblemFailed => pseudo(super.reportProblemFailed);

  @override
  String get reportSubject => pseudo(super.reportSubject);

  @override
  String reportVersion(String version) =>
      pseudo(super.reportVersion(version));

  @override
  String reportBuild(String build) =>
      pseudo(super.reportBuild(build));

  @override
  String reportPlatform(String platform) =>
      pseudo(super.reportPlatform(platform));

  @override
  String reportModel(String model) =>
      pseudo(super.reportModel(model));

  @override
  String get reportModelUnknown => pseudo(super.reportModelUnknown);

  @override
  String get reportTrace => pseudo(super.reportTrace);

  @override
  String get reportTraceNone => pseudo(super.reportTraceNone);

  @override
  String get backupIntro => pseudo(super.backupIntro);

  @override
  String get backupPassword => pseudo(super.backupPassword);

  @override
  String get backupPasswordRepeat => pseudo(super.backupPasswordRepeat);

  @override
  String backupPasswordTooShort(int min) =>
      pseudo(super.backupPasswordTooShort(min));

  @override
  String get backupPasswordMismatch => pseudo(super.backupPasswordMismatch);

  @override
  String get backupForgetTitle => pseudo(super.backupForgetTitle);

  @override
  String get backupForgetBody => pseudo(super.backupForgetBody);

  @override
  String get backupWorking => pseudo(super.backupWorking);

  @override
  String get backupReady => pseudo(super.backupReady);

  @override
  String get backupHandOver => pseudo(super.backupHandOver);

  @override
  String get backupDone => pseudo(super.backupDone);

  @override
  String get backupDoneBody => pseudo(super.backupDoneBody);

  @override
  String get backupFailed => pseudo(super.backupFailed);

  @override
  String get backupTooLarge => pseudo(super.backupTooLarge);

  @override
  String get backupNotReadable => pseudo(super.backupNotReadable);

  @override
  String get fileOutOfMemory => pseudo(super.fileOutOfMemory);

  @override
  String get fileHandOverFailed => pseudo(super.fileHandOverFailed);

  @override
  String get fileShareMissingTitle => pseudo(super.fileShareMissingTitle);

  @override
  String get filePickMissingTitle => pseudo(super.filePickMissingTitle);

  @override
  String get fileMissingBody => pseudo(super.fileMissingBody);

  @override
  String fileSizeKb(String size) =>
      pseudo(super.fileSizeKb(size));

  @override
  String fileSizeMb(String size) =>
      pseudo(super.fileSizeMb(size));

  @override
  String fileDateAndSize(String date, String size) =>
      pseudo(super.fileDateAndSize(date, size));

  @override
  String get restoreIntroTitle => pseudo(super.restoreIntroTitle);

  @override
  String get restoreIntroBody => pseudo(super.restoreIntroBody);

  @override
  String get restorePick => pseudo(super.restorePick);

  @override
  String get restorePickOther => pseudo(super.restorePickOther);

  @override
  String get restoreOpening => pseudo(super.restoreOpening);

  @override
  String get restoreWriting => pseudo(super.restoreWriting);

  @override
  String get restoreUnchanged => pseudo(super.restoreUnchanged);

  @override
  String get restoreWrongPassword => pseudo(super.restoreWrongPassword);

  @override
  String get restoreForgotTitle => pseudo(super.restoreForgotTitle);

  @override
  String get restoreForgotBody => pseudo(super.restoreForgotBody);

  @override
  String get restoreWhatNow => pseudo(super.restoreWhatNow);

  @override
  String get restoreDamaged => pseudo(super.restoreDamaged);

  @override
  String get restoreDamagedHint => pseudo(super.restoreDamagedHint);

  @override
  String get restoreTruncated => pseudo(super.restoreTruncated);

  @override
  String get restoreTruncatedHint => pseudo(super.restoreTruncatedHint);

  @override
  String get restoreNewer => pseudo(super.restoreNewer);

  @override
  String get restoreNewerHint => pseudo(super.restoreNewerHint);

  @override
  String get restoreNotABackup => pseudo(super.restoreNotABackup);

  @override
  String get restoreNotABackupHint => pseudo(super.restoreNotABackupHint);

  @override
  String get restoreSettings => pseudo(super.restoreSettings);

  @override
  String get restoreSettingsHint => pseudo(super.restoreSettingsHint);

  @override
  String get restoreTooLarge => pseudo(super.restoreTooLarge);

  @override
  String restoreTooLargeHint(String size) =>
      pseudo(super.restoreTooLargeHint(size));

  @override
  String get restoreUnreadable => pseudo(super.restoreUnreadable);

  @override
  String get restoreUnreadableHint => pseudo(super.restoreUnreadableHint);

  @override
  String get restoreNotWritten => pseudo(super.restoreNotWritten);

  @override
  String get restoreNotWrittenHint => pseudo(super.restoreNotWrittenHint);

  @override
  String get restoreMemory => pseudo(super.restoreMemory);

  @override
  String get restoreMemoryHint => pseudo(super.restoreMemoryHint);

  @override
  String get restoreModeTitle => pseudo(super.restoreModeTitle);

  @override
  String get restoreModeBody => pseudo(super.restoreModeBody);

  @override
  String get restoreMerge => pseudo(super.restoreMerge);

  @override
  String get restoreReplace => pseudo(super.restoreReplace);

  @override
  String get restoreReplaceTitle => pseudo(super.restoreReplaceTitle);

  @override
  String get restoreReplaceBody => pseudo(super.restoreReplaceBody);

  @override
  String get restoreReplaceConfirm => pseudo(super.restoreReplaceConfirm);

  @override
  String get restoreTryAgain => pseudo(super.restoreTryAgain);

  @override
  String get restoreDone => pseudo(super.restoreDone);

  @override
  String get restoreDoneBody => pseudo(super.restoreDoneBody);

  @override
  String get csvIntro => pseudo(super.csvIntro);

  @override
  String get csvWarningTitle => pseudo(super.csvWarningTitle);

  @override
  String get csvWarningBody => pseudo(super.csvWarningBody);

  @override
  String get csvCreate => pseudo(super.csvCreate);

  @override
  String get csvConfirmTitle => pseudo(super.csvConfirmTitle);

  @override
  String get csvConfirm => pseudo(super.csvConfirm);

  @override
  String get csvWorking => pseudo(super.csvWorking);

  @override
  String get csvFailed => pseudo(super.csvFailed);

  @override
  String get csvDone => pseudo(super.csvDone);

  @override
  String get csvDoneBody => pseudo(super.csvDoneBody);

  @override
  String get csvDay => pseudo(super.csvDay);

  @override
  String get csvPeriod => pseudo(super.csvPeriod);

  @override
  String get csvNotPeriod => pseudo(super.csvNotPeriod);

  @override
  String get csvSleep => pseudo(super.csvSleep);

  @override
  String get csvPeriodNote => pseudo(super.csvPeriodNote);

  @override
  String csvDuration(String label) =>
      pseudo(super.csvDuration(label));

  @override
  String get screenTerms => pseudo(super.screenTerms);

  @override
  String get termsDraft => pseudo(super.termsDraft);

  @override
  String get paywallTitle => pseudo(super.paywallTitle);

  @override
  String get paywallTitlePlus => pseudo(super.paywallTitlePlus);

  @override
  String get paywallTiers => pseudo(super.paywallTiers);

  @override
  String get paywallPlus => pseudo(super.paywallPlus);

  @override
  String get paywallPro => pseudo(super.paywallPro);

  @override
  String get paywallPatterns => pseudo(super.paywallPatterns);

  @override
  String get paywallPatternsDetail => pseudo(super.paywallPatternsDetail);

  @override
  String get paywallReport => pseudo(super.paywallReport);

  @override
  String get paywallReportDetail => pseudo(super.paywallReportDetail);

  @override
  String get paywallAllOfPlus => pseudo(super.paywallAllOfPlus);

  @override
  String get paywallAllOfPlusDetail => pseudo(super.paywallAllOfPlusDetail);

  @override
  String get paywallLabels => pseudo(super.paywallLabels);

  @override
  String paywallLabelsDetail(int limit) =>
      pseudo(super.paywallLabelsDetail(limit));

  @override
  String get paywallThemes => pseudo(super.paywallThemes);

  @override
  String get paywallThemesDetail => pseudo(super.paywallThemesDetail);

  @override
  String get paywallWidget => pseudo(super.paywallWidget);

  @override
  String get paywallWidgetDetail => pseudo(super.paywallWidgetDetail);

  @override
  String get paywallPeriods => pseudo(super.paywallPeriods);

  @override
  String get paywallYearly => pseudo(super.paywallYearly);

  @override
  String get paywallMonthly => pseudo(super.paywallMonthly);

  @override
  String get paywallRenewsYearly => pseudo(super.paywallRenewsYearly);

  @override
  String get paywallRenewsMonthly => pseudo(super.paywallRenewsMonthly);

  @override
  String paywallTrial(int days) =>
      pseudo(super.paywallTrial(days));

  @override
  String get paywallToday => pseudo(super.paywallToday);

  @override
  String get paywallFullAccess => pseudo(super.paywallFullAccess);

  @override
  String get paywallReminder => pseudo(super.paywallReminder);

  @override
  String get paywallTwoDaysLeft => pseudo(super.paywallTwoDaysLeft);

  @override
  String paywallCharged(String price) =>
      pseudo(super.paywallCharged(price));

  @override
  String get paywallAlwaysFree => pseudo(super.paywallAlwaysFree);

  @override
  String get paywallSubscribe => pseudo(super.paywallSubscribe);

  @override
  String paywallTry(int days) =>
      pseudo(super.paywallTry(days));

  @override
  String get paywallBuying => pseudo(super.paywallBuying);

  @override
  String paywallButtonYearly(String button, String price) =>
      pseudo(super.paywallButtonYearly(button, price));

  @override
  String paywallButtonMonthly(String button, String price) =>
      pseudo(super.paywallButtonMonthly(button, price));

  @override
  String paywallYearlyTerms(String price) =>
      pseudo(super.paywallYearlyTerms(price));

  @override
  String paywallMonthlyTerms(String price) =>
      pseudo(super.paywallMonthlyTerms(price));

  @override
  String paywallYearlyTrialTerms(int days, String price) =>
      pseudo(super.paywallYearlyTrialTerms(days, price));

  @override
  String paywallMonthlyTrialTerms(int days, String price) =>
      pseudo(super.paywallMonthlyTrialTerms(days, price));

  @override
  String get paywallCancelAppStore => pseudo(super.paywallCancelAppStore);

  @override
  String get paywallCancelGooglePlay => pseudo(super.paywallCancelGooglePlay);

  @override
  String get paywallRestore => pseudo(super.paywallRestore);

  @override
  String get paywallRestoring => pseudo(super.paywallRestoring);

  @override
  String get paywallTerms => pseudo(super.paywallTerms);

  @override
  String get paywallPrivacy => pseudo(super.paywallPrivacy);

  @override
  String get paywallLoading => pseudo(super.paywallLoading);

  @override
  String get paywallUnreachable => pseudo(super.paywallUnreachable);

  @override
  String get paywallPendingTitle => pseudo(super.paywallPendingTitle);

  @override
  String get paywallPendingBody => pseudo(super.paywallPendingBody);

  @override
  String get paywallFailed => pseudo(super.paywallFailed);

  @override
  String get paywallUnconfirmed => pseudo(super.paywallUnconfirmed);

  @override
  String paywallRestored(String plan) =>
      pseudo(super.paywallRestored(plan));

  @override
  String get paywallNothingFound => pseudo(super.paywallNothingFound);

  @override
  String get paywallRestoreFailed => pseudo(super.paywallRestoreFailed);

  @override
  String paywallOwned(String plan) =>
      pseudo(super.paywallOwned(plan));

  @override
  String get paywallOwnedAbove => pseudo(super.paywallOwnedAbove);

  @override
  String get paywallReplacesPlus => pseudo(super.paywallReplacesPlus);

  @override
  String paywallDoneTitle(String plan) =>
      pseudo(super.paywallDoneTitle(plan));

  @override
  String get paywallDoneBody => pseudo(super.paywallDoneBody);

  @override
  String get paywallDone => pseudo(super.paywallDone);
}
