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
}
