import 'package:flutter_test/flutter_test.dart';
import 'package:regula/core/app_locales.dart';
import 'package:regula/core/regional_format.dart';

RegionalFormat format(String tag, [String? region]) =>
    RegionalFormat(language: AppLocales.fromTag(tag)!, region: region);

void main() {
  test('dates follow the language', () {
    expect(format('en').date(2026, 3, 9), 'Mar 9, 2026');
    expect(format('tr', 'TR').date(2026, 3, 9), '9 Mar 2026');
    expect(format('de', 'DE').date(2026, 3, 9), '9. März 2026');
    expect(format('tr').dayMonth(3, 9), '9 Mar');
    expect(format('tr').monthYear(2026, 3), 'Mart 2026');
    expect(format('ja').date(2026, 3, 9), '2026年3月9日');
  });

  test('the device region refines the language when intl knows the pair', () {
    expect(format('en', 'GB').date(2026, 3, 9), '9 Mar 2026');
    expect(format('en', 'TR').intlLocale, 'en');
    expect(format('zh-Hans', 'CN').intlLocale, 'zh');
    expect(format('zh-Hant').intlLocale, 'zh_TW');
    expect(format('zh-Hant', 'HK').intlLocale, 'zh_HK');
  });

  test('no day moves, whatever the clock does on it', () {
    final f = format('en');
    // Clock changes, the leap day and both sides of a new year.
    expect(f.date(2026, 3, 29), 'Mar 29, 2026');
    expect(f.date(2026, 10, 25), 'Oct 25, 2026');
    expect(f.date(2028, 2, 29), 'Feb 29, 2028');
    expect(f.dayMonth(2, 29), 'Feb 29');
    expect(f.date(2026, 12, 31), 'Dec 31, 2026');
    expect(f.date(2027, 1, 1), 'Jan 1, 2027');
  });

  test('numbers use the separators of the language', () {
    expect(format('en').number(1234.5), '1,234.5');
    expect(format('tr').number(1234.5), '1.234,5');
    expect(format('fr').number(1234.5), '1\u202f234,5');
  });

  test('Arabic: Flutter data gives Arabic-Indic dates and Latin numbers', () {
    // This records the library defaults. The app adds no rule of its own.
    for (final region in [null, 'EG', 'SA', 'AE']) {
      final f = format('ar', region);
      expect(f.number(28), '28', reason: '$region');
      expect(f.date(2026, 3, 9), '٩ مارس ٢٠٢٦', reason: '$region');
    }
  });

  test('the first day of the week comes from the region', () {
    expect(format('en', 'US').firstDayOfWeek, DateTime.sunday);
    expect(format('en', 'TR').firstDayOfWeek, DateTime.monday);
    expect(format('en', 'GB').firstDayOfWeek, DateTime.monday);
    expect(format('ar', 'EG').firstDayOfWeek, DateTime.saturday);
    expect(format('en', 'MV').firstDayOfWeek, DateTime.friday);
  });

  test('without a region the first day comes from the language', () {
    expect(format('tr').firstDayOfWeek, DateTime.monday);
    expect(format('en').firstDayOfWeek, DateTime.sunday);
    expect(format('ar').firstDayOfWeek, DateTime.saturday);
  });

  test('every language can format', () {
    for (final locale in AppLocales.supported) {
      final f = RegionalFormat(language: locale);
      expect(
        f.date(2026, 3, 9),
        contains(locale.languageCode == 'ar' ? '٢٠٢٦' : '2026'),
        reason: '$locale',
      );
      expect(f.number(28), '28', reason: '$locale');
      expect(f.firstDayOfWeek, inInclusiveRange(1, 7), reason: '$locale');
    }
  });
}
