import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:regula/core/app_locales.dart';

/// The list from the task page.
const languages = [
  'en', 'ar', 'ca', 'hr', 'cs', 'da', 'nl', 'fi', 'fr', 'de', 'el', 'he', //
  'hi', 'hu', 'id', 'it', 'ja', 'ko', 'ms', 'nb', 'pl', 'pt', 'ro', 'ru',
  'zh-Hans', 'sk', 'es', 'sv', 'th', 'zh-Hant', 'tr', 'uk', 'vi',
];

void main() {
  Locale resolve(List<Locale> locales) => AppLocales.resolve(locales);

  test('the app, iOS and Android list the same 33 languages', () {
    expect(languages.toSet(), hasLength(33));
    expect(
      AppLocales.supported.map((l) => l.toLanguageTag()),
      unorderedEquals(languages),
    );

    final plist = File('ios/Runner/Info.plist').readAsStringSync();
    final array = RegExp(
      r'<key>CFBundleLocalizations</key>\s*<array>(.*?)</array>',
      dotAll: true,
    ).firstMatch(plist)![1]!;
    expect(
      RegExp('<string>(.*?)</string>').allMatches(array).map((m) => m[1]),
      unorderedEquals(languages),
    );

    final config = File('android/app/src/main/res/xml/locales_config.xml')
        .readAsStringSync();
    expect(
      RegExp('android:name="(.*?)"').allMatches(config).map((m) => m[1]),
      unorderedEquals(languages),
    );
    expect(
      File('android/app/src/main/AndroidManifest.xml').readAsStringSync(),
      contains('android:localeConfig="@xml/locales_config"'),
    );
  });

  test('the region does not matter', () {
    expect(resolve([const Locale('tr', 'DE')]), const Locale('tr'));
    expect(resolve([const Locale('pt', 'BR')]), const Locale('pt'));
  });

  test('the first supported device language wins', () {
    expect(
      resolve([const Locale('ku'), const Locale('de'), const Locale('tr')]),
      const Locale('de'),
    );
  });

  test('an unknown language falls back to English', () {
    expect(resolve([const Locale('sw')]), const Locale('en'));
    expect(resolve([]), const Locale('en'));
  });

  test('old Android codes and Norwegian variants are understood', () {
    expect(resolve([const Locale('iw', 'IL')]).toLanguageTag(), 'he');
    expect(resolve([const Locale('in', 'ID')]).toLanguageTag(), 'id');
    expect(resolve([const Locale('no', 'NO')]).toLanguageTag(), 'nb');
    expect(resolve([const Locale('nn', 'NO')]).toLanguageTag(), 'nb');
  });

  test('Chinese picks the script, from the region when needed', () {
    String zh({String? script, String? region}) => resolve([
      Locale.fromSubtags(
        languageCode: 'zh',
        scriptCode: script,
        countryCode: region,
      ),
    ]).toLanguageTag();

    expect(zh(), 'zh-Hans');
    expect(zh(region: 'CN'), 'zh-Hans');
    expect(zh(region: 'TW'), 'zh-Hant');
    expect(zh(region: 'HK'), 'zh-Hant');
    expect(zh(script: 'Hans', region: 'HK'), 'zh-Hans');
    expect(zh(script: 'Hant', region: 'CN'), 'zh-Hant');
  });

  test('tags round trip', () {
    for (final locale in AppLocales.supported) {
      expect(AppLocales.fromTag(locale.toLanguageTag()), locale);
    }
    expect(AppLocales.fromTag('xx'), isNull);
    expect(AppLocales.fromTag('zh'), isNull);
  });
}
