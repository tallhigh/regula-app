import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:regula/core/locale_case.dart';

void main() {
  const en = Locale('en');

  for (final locale in const [Locale('tr'), Locale('tr', 'TR'), Locale('az')]) {
    test('$locale keeps dotted and dotless i apart', () {
      expect('i'.toUpperCaseIn(locale), 'İ');
      expect('ı'.toUpperCaseIn(locale), 'I');
      expect('I'.toLowerCaseIn(locale), 'ı');
      expect('İ'.toLowerCaseIn(locale), 'i');
      expect('ığdır ilişki'.toUpperCaseIn(locale), 'IĞDIR İLİŞKİ');
      expect('IĞDIR İLİŞKİ'.toLowerCaseIn(locale), 'ığdır ilişki');
      expect('ŞÇÖÜĞ'.toLowerCaseIn(locale), 'şçöüğ');
    });

    test('$locale lowercases a decomposed İ to a plain i', () {
      expect('I\u0307'.toLowerCaseIn(locale), 'i');
    });
  }

  test('other languages use the default mapping', () {
    expect('i'.toUpperCaseIn(en), 'I');
    expect('I'.toLowerCaseIn(en), 'i');
    expect('дні'.toUpperCaseIn(const Locale('uk')), 'ДНІ');
  });
}
