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
}
