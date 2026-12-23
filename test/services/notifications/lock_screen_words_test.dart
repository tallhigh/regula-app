/// What anyone can read on the lock screen and in the system settings.
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:regula/app/reminder_upkeep.dart';
import 'package:regula/core/app_locales.dart';
import 'package:regula/core/locale_case.dart';

const _prefix = 'notification';

/// Beginnings of words that must not appear, by language. The English ones are
/// looked for in every language. A language that translates a notification needs
/// its own list, the test says so.
const _banned = {
  'en': {
    ...{'period', 'cycle', 'menstru', 'bleed', 'spotting', 'cramp', 'pain'},
    ...{'symptom', 'predict', 'forecast', 'pattern', 'mood', 'sleep'},
    ...{'disease', 'illness', 'health', 'medic', 'pill', 'dose', 'doctor'},
    ...{'ovulat', 'fertil', 'pregnan', 'migraine', 'pcos', 'pmdd'},
    ...{'endometri', 'pin', 'passcode', 'password', 'lock', 'unlock'},
    ...{'decoy', 'fake', 'hidden', 'secret', 'abnormal', 'trial'},
    ...{'pms', 'hormon', 'sex', 'discharge', 'temperature', 'fever'},
    ...{'contracept', 'birth control', 'libido', 'tampon', 'uter', 'vagin'},
    ...{'ovar', 'cervi', 'menopaus', 'nausea', 'bloat', 'acne', 'headache'},
    ...{'anxi', 'depress', 'diagnos', 'treatment', 'therap', 'clinic'},
  },
  'tr': {
    ...{'regl', 'adet', 'döngü', 'kanama', 'leke', 'kramp', 'ağrı'},
    ...{'belirti', 'semptom', 'tahmin', 'örüntü', 'eğilim', 'ruh hal'},
    ...{'duygu', 'uyku', 'hasta', 'sağlık', 'ilaç', 'ilac', 'hap', 'doz'},
    ...{'doktor', 'hekim', 'yumurtla', 'doğurgan', 'hamile', 'gebe'},
    ...{'migren', 'pkos', 'şifre', 'parola', 'kilit', 'sahte', 'gizli'},
    ...{'gecik', 'anormal', 'deneme', 'hormon', 'cinsel', 'seks', 'sancı'},
    ...{'akıntı', 'sıcaklı', 'ateş', 'aybaşı', 'korunma', 'tampon', 'rahim'},
    ...{'vajin', 'menopoz', 'bulantı', 'şişkin', 'akne', 'baş dön', 'kaygı'},
    ...{'depres', 'teşhis', 'tedavi', 'klinik', 'muayene'},
  },
};

/// The banned words in [text], a message of [locale].
Set<String> findBanned(String text, Locale locale) {
  // Both ways: "PIN" has a dotless i in Turkish lower case.
  final lower = '${text.toLowerCaseIn(locale)} ${text.toLowerCase()}';
  return {
    for (final word in {..._banned['en']!, ...?_banned[locale.languageCode]})
      if (RegExp(
        '(?<!\\p{L})${RegExp.escape(word)}',
        unicode: true,
      ).hasMatch(lower))
        word,
  };
}

void main() {
  final name = RegExp(r'app_(\w+)\.arb$');
  final messages = {
    for (final file in Directory('lib/l10n').listSync().whereType<File>())
      if (name.hasMatch(file.path))
        name.firstMatch(file.path)![1]!: {
          for (final MapEntry(:key, :value) in (jsonDecode(
            file.readAsStringSync(),
          ) as Map<String, dynamic>).entries)
            if (key.startsWith(_prefix)) key: value as String,
        },
  };
  final keys = messages['en']!.keys.toSet();

  test('every ARB file is free of banned words', () {
    // 33 languages and the bare `zh`.
    expect(messages, hasLength(34));
    expect(keys, isNotEmpty);
    for (final MapEntry(key: name, value: texts) in messages.entries) {
      final language = name.split('_').first;
      for (final MapEntry(:key, value: text) in texts.entries) {
        expect(
          findBanned(text, Locale(language)),
          isEmpty,
          reason: '$name $key',
        );
        // A fixed sentence: nothing of the user can get in.
        expect(text, isNot(contains('{')), reason: '$name $key');
      }
      if (texts.isNotEmpty) {
        expect(_banned.keys, contains(language), reason: 'no list for $name');
      }
    }
    expect(messages['tr']!.keys.toSet(), keys);
  });

  test('so is what the platform gets in each of the 33 languages', () {
    expect(AppLocales.supported, hasLength(33));
    for (final locale in AppLocales.supported) {
      final text = notificationTextIn(locale);
      for (final line in [
        text.title,
        text.channel,
        text.daily,
        text.subscription,
      ]) {
        expect(line, isNotEmpty);
        expect(findBanned(line, locale), isEmpty, reason: '$locale: $line');
      }
      expect(text.title, 'Regula');
    }
  });

  test('the platform gets only messages with the prefix', () {
    final makers = [
      for (final file in Directory('lib').listSync(recursive: true))
        if (file is File &&
            file.path.endsWith('.dart') &&
            RegExp(r'(?<!const )\bNotificationText\(\s*\w+:')
                .hasMatch(file.readAsStringSync()))
          file.path,
    ];
    expect(makers, ['lib/app/reminder_upkeep.dart']);
    final used = {
      for (final match in RegExp(
        r'\bl10n\.(\w+)',
      ).allMatches(File(makers.single).readAsStringSync()))
        match[1]!,
    };
    expect(used, keys);
  });

  test('the platform code logs nothing and has no sentence of its own', () {
    for (final path in [
      'ios/Runner/LocalNotifications.swift',
      'android/app/src/main/kotlin/com/softxware/regula/LocalNotifications.kt',
    ]) {
      final source = File(path).readAsStringSync();
      expect(
        RegExp(r'\b(?:Log\.|NSLog|print(?:ln)?\(|os_log|Logger)')
            .hasMatch(source),
        isFalse,
        reason: path,
      );
      final code = source.replaceAll(
        RegExp(r'/\*.*?\*/|//[^\n]*', dotAll: true),
        '',
      );
      for (final match in RegExp('"([^"]*)"').allMatches(code)) {
        expect(match[1], isNot(contains(' ')), reason: path);
        expect(findBanned(match[1]!, const Locale('en')), isEmpty);
      }
    }
  });

  test('finds banned words', () {
    const tr = Locale('tr');
    expect(findBanned('Your period starts', const Locale('de')), {'period'});
    expect(findBanned('REGL günün', tr), {'regl'});
    expect(findBanned('İlacını al', tr), {'ilac'});
    expect(findBanned('PIN sor', tr), {'pin'});
    expect(findBanned('Kilitli', tr), {'kilit'});
    expect(findBanned('Sancı ve AKINTI', tr), {'sancı', 'akıntı'});
    expect(findBanned('PMS, hormones', const Locale('fr')), {'pms', 'hormon'});
    // Only beginnings of words count.
    expect(findBanned('Spinning', const Locale('en')), isEmpty);
  });
}
