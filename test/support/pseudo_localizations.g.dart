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
}
