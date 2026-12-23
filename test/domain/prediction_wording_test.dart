import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/dart_source.dart';

/// This file names the words it looks for, so it does not scan itself.
const _self = 'test/domain/prediction_wording_test.dart';

/// Roots, compared after [_fold]. `late` counts only as a whole word.
final _words = RegExp(
  r'gecik|\blate(?:ness)?\b|delay|overdue|anormal|abnormal|hamile|pregnan|'
  'ovul|fertil|yumurtla|dogurgan',
);

/// Turkish for "pregnant". Many German and Dutch words begin the same way.
final _gebe = RegExp(r'\bgebe');
const _withoutGebe = {'lib/l10n/app_de.arb', 'lib/l10n/app_nl.arb'};

/// The Dart keyword in a declaration, such as `late final int foo`. A comment
/// or a name does not match.
final _lateKeyword = RegExp(
  r'^( *(?:static )?)late (?=(?:final|var|int|double|num|bool)\b|[A-Z_$])',
  multiLine: true,
);
final _futureDelayed = RegExp(r'\bFuture(?:<[^()]*>)?\.delayed\b');

/// Splits `isLate` and `is_late`, then drops case and accents, so that
/// `GECİKME`, `gecıkme` and `Doğurgan` are all found.
String _fold(String text) => text
    .replaceAllMapped(RegExp('([a-z0-9])([A-Z])'), (m) => '${m[1]} ${m[2]}')
    .replaceAll('_', ' ')
    .toLowerCase()
    .replaceAll(RegExp('[\u0300-\u036f]'), '')
    .replaceAll('ı', 'i')
    .replaceAll('ğ', 'g')
    .replaceAll('ü', 'u');

bool _hasForbiddenWord(String text, {bool gebe = true}) {
  final folded = _fold(text);
  return _words.hasMatch(folded) || (gebe && _gebe.hasMatch(folded));
}

/// Dart code without the two uses that belong to the language.
String _withoutDartTerms(String source) => source
    .replaceAllMapped(_lateKeyword, (m) => m[1]!)
    .replaceAll(_futureDelayed, '');

/// Message keys and texts of an ARB file. `@key` holds notes for translators,
/// which name the words to avoid.
Iterable<String> _arbTexts(String source) sync* {
  final messages = jsonDecode(source) as Map<String, dynamic>;
  for (final MapEntry(:key, :value) in messages.entries) {
    if (key.startsWith('@')) continue;
    yield key;
    yield value as String;
  }
}

final _literals = RegExp(
  r'(?<![\w.])\d+(?:\s*\*\s*\d+)+(?![\w.])|'
  r'(?<![\w.])\d+(?:\s*\+\s*\d+)+(?![\w.])',
);
final _weeks = RegExp(r'\b4\s*\*\s*[\w.]*daysPerWeek|daysPerWeek\s*\*\s*4\b');

/// Whether [source] has the number 28, also as a product or a sum of whole
/// numbers.
bool _hasFixedLength(String source) =>
    RegExp(
      r'(?<![\d.])28(?!\d)|\b0x1c\b',
      caseSensitive: false,
    ).hasMatch(source) ||
    _weeks.hasMatch(source) ||
    _literals.allMatches(source).any((match) {
      final text = match[0]!;
      final numbers = RegExp(r'\d+').allMatches(text).map((m) => m[0]!);
      return numbers
              .map(int.parse)
              .reduce((a, b) => text.contains('*') ? a * b : a + b) ==
          28;
    });

/// `predict` in code, except as the argument `engine: predict`.
final _engineUse = RegExp(r'(?<!\bengine:\s*)\bpredict\b');

List<String> _files(String folder, String extension) => [
  for (final file in Directory(folder).listSync(recursive: true))
    if (file is File && file.path.endsWith(extension)) file.path,
]..sort();

void main() {
  group('the search', () {
    test('finds the words and their forms', () {
      for (final bad in [
        ...['isLate', 'late', 'is_late', 'LATE', 'lateness', 'daysOverdue'],
        ...['delay', 'delayed', 'DELAYED', 'cycleDelay'],
        ...['Gecikme', 'gecikti', 'gecikmiş', 'GECİKTİ', 'gecıkme', 'gecik'],
        ...['anormal', 'ANORMAL', 'abnormal', 'Abnormally'],
        ...['hamile', 'HAMİLELİK', 'gebe', 'gebelik', 'GEBELİK', 'Pregnancy'],
        ...['ovulationDay', 'ovulasyon', 'ovülasyon', 'yumurtlama'],
        ...['fertileDays', 'fertility', 'Doğurgan', 'DOĞURGANLIK'],
      ]) {
        expect(_hasForbiddenWord(bad), isTrue, reason: bad);
      }
      for (final good in [
        ...['translated', 'later', 'latest', 'isolate', 'calculate'],
        ...['normal', 'geçti', 'gece', 'gerekli', 'umgebend'],
      ]) {
        expect(_hasForbiddenWord(good), isFalse, reason: good);
      }
    });

    test('skips the Dart keyword and Future.delayed, but not a comment', () {
      for (final good in [
        '  late final int day;',
        'late _Diary diary;',
        'await Future<void>.delayed(pause);',
      ]) {
        expect(_hasForbiddenWord(_withoutDartTerms(good)), isFalse);
      }
      for (final bad in ['// late Period', 'final late = 1;', 'x.delayed()']) {
        expect(_hasForbiddenWord(_withoutDartTerms(bad)), isTrue, reason: bad);
      }
    });

    test('reads keys and texts of an ARB file, not the notes', () {
      expect(_arbTexts('{"a": "b", "@a": {"description": "late"}}'), [
        'a',
        'b',
      ]);
    });

    // Found: the number itself, 0x1C, products and sums of whole numbers, and
    // four times `daysPerWeek`. NOT found: a value that takes other constants
    // or variables (`weeks * 7`), a difference or quotient (`30 - 2`), mixed
    // operators (`3 * 7 + 7`), brackets, decimals (`2.0 * 14`) and a number
    // that is read from text. A review has to catch those.
    test('finds 28 in the direct and the simplest indirect forms', () {
      for (final bad in [
        ...['= 28;', '(28)', '28.0', 'day28', '0x1C'],
        ...['4 * 7', '7*4', '2 * 14', '2 * 2 * 7', '21 + 7', 'x + 4 * 7'],
        ...['4 * DateTime.daysPerWeek', 'DateTime.daysPerWeek * 4'],
      ]) {
        expect(_hasFixedLength(bad), isTrue, reason: bad);
      }
      for (final good in ['0.28', '280', '2028', '3 * 7', '4 * 70', '4 + 7']) {
        expect(_hasFixedLength(good), isFalse, reason: good);
      }
    });

    test('finds uses of the engine', () {
      for (final bad in [
        'predict(periods: p)',
        'final f = predict;',
        'engine.predict',
        'show predict;',
      ]) {
        expect(_engineUse.hasMatch(lexDart(bad).code), isTrue, reason: bad);
      }
      for (final good in [
        'predictIfEnabled(enabled: on)',
        'predictIfEnabled(engine: predict)',
        '// predict',
      ]) {
        expect(_engineUse.hasMatch(lexDart(good).code), isFalse, reason: good);
      }
    });
  });

  // Only where a cycle could be calculated. In `lib/ui` the number is a size
  // or a date in an example.
  test('code that could calculate cycles has no fixed length', () {
    final files = [
      for (final folder in ['domain', 'data', 'services'])
        ..._files('lib/$folder', '.dart'),
      'tool/prediction_backtest.dart',
    ];
    expect(files, contains('lib/domain/prediction.dart'));
    expect(
      files.where((path) => _hasFixedLength(File(path).readAsStringSync())),
      isEmpty,
    );
  });

  test('no code in lib and nothing about predictions uses the words', () {
    final files = [
      // Generated from the ARB files, with the translator notes as comments.
      ..._files(
        'lib',
        '.dart',
      ).where((path) => !path.startsWith('lib/l10n/generated/')),
      ..._files('test/domain', '.dart').where((path) => path != _self),
      'tool/prediction_backtest.dart',
      'docs/prediction.md',
    ];
    expect(files, contains('lib/main.dart'));
    expect(
      files.where((path) {
        final source = File(path).readAsStringSync();
        // The domain needs no `late` field, so there even the keyword is out.
        final strict = path.startsWith('lib/domain/');
        return _hasForbiddenWord(strict ? source : _withoutDartTerms(source));
      }),
      isEmpty,
    );
  });

  test('no text shown to the user has the words', () {
    final files = _files('lib/l10n', '.arb');
    expect(files, contains('lib/l10n/app_tr.arb'));
    expect([
      for (final path in files)
        for (final text in _arbTexts(File(path).readAsStringSync()))
          if (_hasForbiddenWord(text, gebe: !_withoutGebe.contains(path)))
            '$path: $text',
    ], isEmpty);
  });

  test('only predictIfEnabled calls the engine', () {
    const home = 'lib/domain/prediction.dart';
    String code(String path) => lexDart(File(path).readAsStringSync()).code;
    expect(
      _files(
        'lib',
        '.dart',
      ).where((path) => path != home && _engineUse.hasMatch(code(path))),
      isEmpty,
    );
    // The declaration and the default of `engine`.
    expect(_engineUse.allMatches(code(home)), hasLength(2));
  });

  test('lib/domain does not depend on Flutter', () {
    for (final path in _files('lib/domain', '.dart')) {
      final source = File(path).readAsStringSync();
      expect(source, isNot(contains('package:flutter')), reason: path);
      expect(source, isNot(contains('dart:ui')), reason: path);
    }
  });
}
