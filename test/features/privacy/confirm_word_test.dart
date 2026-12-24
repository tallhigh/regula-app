import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:regula/features/privacy/confirm_word.dart';
import 'package:regula/l10n/generated/app_localizations.dart';

void main() {
  const tr = Locale('tr');
  const en = Locale('en');
  final word = {
    for (final locale in [tr, en])
      locale: lookupAppLocalizations(locale).deleteAllWord,
  };

  test('the words', () => expect(word, {tr: 'SİL', en: 'DELETE'}));

  for (final (locale, typed, accepted) in [
    (tr, 'SİL', true),
    (tr, 'sil', true),
    (tr, 'Sil', true),
    (tr, '  sil ', true),
    // A keyboard of another language in capitals.
    (tr, 'SIL', true),
    (tr, 'SI\u0307L', true),
    (tr, '', false),
    (tr, ' ', false),
    (tr, 'Sİ', false),
    (tr, 'SİLL', false),
    (tr, 's il', false),
    (tr, 'silme', false),
    (tr, 'DELETE', false),
    (en, 'DELETE', true),
    (en, 'delete', true),
    (en, ' Delete ', true),
    (en, 'DELET', false),
    (en, 'SİL', false),
  ]) {
    test('$locale "$typed": $accepted', () {
      expect(isConfirmWord(typed, word[locale]!, locale), accepted);
    });
  }

  test('the English word on a phone in Turkish and the other way', () {
    // A language without its own texts shows the English ones.
    expect(isConfirmWord('delete', 'DELETE', const Locale('az')), isTrue);
    expect(isConfirmWord('delete', 'DELETE', const Locale('de')), isTrue);
  });
}
