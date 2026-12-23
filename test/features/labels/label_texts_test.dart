import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:regula/core/app_locales.dart';
import 'package:regula/domain/custom_labels.dart';
import 'package:regula/domain/label_catalog.dart';
import 'package:regula/domain/records.dart';
import 'package:regula/features/labels/label_texts.dart';
import 'package:regula/l10n/generated/app_localizations.dart';

Map<String, String> _arb(String language) {
  final json = jsonDecode(
    File('lib/l10n/app_$language.arb').readAsStringSync(),
  ) as Map<String, dynamic>;
  return {
    for (final MapEntry(:key, :value) in json.entries)
      if (key.startsWith(RegExp('label[A-Z]'))) key: value as String,
  };
}

String _message(String prefix, String name) =>
    '$prefix${name[0].toUpperCase()}${name.substring(1)}';

Label _label({String? key, String? customName}) => Label(
  id: 1,
  key: key,
  customName: customName,
  group: 'custom',
  kind: LabelKind.presence,
  enabled: true,
  position: 0,
);

void main() {
  final en = lookupAppLocalizations(const Locale('en'));
  final tr = lookupAppLocalizations(const Locale('tr'));

  for (final (language, l10n) in [('en', en), ('tr', tr)]) {
    // The file is read directly: a missing Turkish text would fall back to
    // English without an error.
    test('$language has a text for every label and group, and no more', () {
      expect(_arb(language), {
        for (final group in LabelGroup.values)
          _message('labelGroup', group.name): labelGroupText(l10n, group),
        for (final label in BuiltInLabel.values)
          _message('label', label.name): builtInLabelText(l10n, label),
      });
    });

    test('$language names are different and fit a custom name', () {
      final names = [
        for (final label in BuiltInLabel.values) builtInLabelText(l10n, label),
      ];
      for (final (i, name) in names.indexed) {
        expect(labelNameProblem(name), isNull, reason: name);
        expect(cleanLabelName(name), name);
        expect(
          names.skip(i + 1).where((other) => isSameLabelName(name, other)),
          isEmpty,
        );
      }
    });
  }

  test('the reserved names cover every language of the app', () {
    for (final locale in AppLocales.supported) {
      final l10n = lookupAppLocalizations(locale);
      for (final label in BuiltInLabel.values) {
        expect(builtInLabelNames, contains(builtInLabelText(l10n, label)));
      }
    }
    expect(builtInLabelNames, containsAll(['Kramp', 'Cramps']));
  });

  test('the names in the design', () {
    expect(
      [
        for (final label in [
          BuiltInLabel.cramps,
          BuiltInLabel.lowerBackPain,
          BuiltInLabel.headache,
          BuiltInLabel.fatigue,
          BuiltInLabel.bloating,
          BuiltInLabel.breastTenderness,
          BuiltInLabel.acne,
          BuiltInLabel.hairGrowth,
        ])
          builtInLabelText(tr, label),
      ],
      [
        ...['Kramp', 'Bel ağrısı', 'Baş ağrısı', 'Yorgunluk', 'Şişkinlik'],
        ...['Göğüs hassasiyeti', 'Akne', 'Tüylenme'],
      ],
    );
  });

  test('a new language changes built-in names, not custom ones', () {
    final cramps = _label(key: 'cramps');
    expect(labelText(tr, cramps), 'Kramp');
    expect(labelText(en, cramps), 'Cramps');
    // The same word as a built-in label is still the text of the user.
    final custom = _label(customName: 'Cramps');
    expect(labelText(tr, custom), 'Cramps');
    expect(labelText(en, custom), 'Cramps');
  });

  test('an unknown key has no text', () {
    expect(labelText(en, _label(key: 'gone')), isNull);
  });

  test('no name says whose condition it is or judges', () {
    final bad = RegExp(
      'hastal|bozukluk|sendrom|tanı|teşhis|normal|disease|disorder|syndrome|'
      r'diagnos|excess|\byour\b|\bsenin\b',
    );
    for (final text in [..._arb('en').values, ..._arb('tr').values]) {
      expect(text.toLowerCase(), isNot(matches(bad)));
    }
  });
}
