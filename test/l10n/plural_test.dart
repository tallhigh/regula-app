import 'package:flutter_test/flutter_test.dart';
import 'package:regula/l10n/generated/app_localizations_en.dart';
import 'package:regula/l10n/generated/app_localizations_tr.dart';

import 'plural_fixture/plural_localizations_ar.dart';
import 'plural_fixture/plural_localizations_pl.dart';

void main() {
  test('app messages: English and Turkish', () {
    final en = AppLocalizationsEn();
    expect([0, 1, 2, 1234].map(en.dayCount), [
      '0 days', '1 day', '2 days', '1,234 days', //
    ]);
    final tr = AppLocalizationsTr();
    expect([0, 1, 2, 1234].map(tr.dayCount), [
      '0 gün', '1 gün', '2 gün', '1.234 gün', //
    ]);
  });

  // The fixture is made up. It only shows that every ICU form is reached.
  test('fixture: Polish has one, few and many', () {
    final pl = PluralLocalizationsPl();
    expect([1, 2, 5, 12, 22].map(pl.sampleDays), [
      '1 dzień', '2 dni', '5 dni (many)', '12 dni (many)', '22 dni', //
    ]);
  });

  test('fixture: Arabic has six forms', () {
    final ar = PluralLocalizationsAr();
    expect([0, 1, 2, 3, 11, 100].map(ar.sampleDays), [
      'صفر', 'يوم', 'يومان', '3 أيام', '11 يومًا', '100 يوم', //
    ]);
  });
}
