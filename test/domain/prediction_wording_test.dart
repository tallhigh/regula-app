import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// This file names the words it looks for, so it does not scan itself.
const _self = 'test/domain/prediction_wording_test.dart';

final _words = RegExp(
  r'gecikme|\blate(?:ness)?\b|overdue|hamilelik|pregnan|ovulat|'
  'fertil|yumurtla|doğurgan',
);

/// A declaration with the Dart keyword, such as `late Foo foo;`. Tests need it.
final _lateField = RegExp(r'^ *late [^;=]+;$', multiLine: true);
final _fixedLength = RegExp(r'(?<![\d.])28(?!\d)');

/// Splits `isLate` and `is_late`, so that a word in a name is found.
bool _hasForbiddenWord(String source) => _words.hasMatch(
  source
      .replaceAllMapped(RegExp('([a-z0-9])([A-Z])'), (m) => '${m[1]} ${m[2]}')
      .replaceAll('_', ' ')
      .toLowerCase(),
);

List<String> _dartFiles(String folder) => [
  for (final file in Directory(folder).listSync(recursive: true))
    if (file is File && file.path.endsWith('.dart')) file.path,
];

void main() {
  test('the search finds what it should', () {
    for (final bad in [
      'isLate',
      'late',
      'is_late',
      'LATE',
      'daysOverdue',
      'Pregnancy',
      'ovulationDay',
      'fertileDays',
      'Gecikme',
      'hamilelik',
      'yumurtlama',
      'Doğurgan',
    ]) {
      expect(_hasForbiddenWord(bad), isTrue, reason: bad);
    }
    for (final good in ['translated', 'later', 'isolate', 'calculate']) {
      expect(_hasForbiddenWord(good), isFalse, reason: good);
    }
    for (final bad in ['= 28;', '(28)', '28.0', 'day28']) {
      expect(_fixedLength.hasMatch(bad), isTrue, reason: bad);
    }
    for (final good in ['0.28', '280', '128', '2028']) {
      expect(_fixedLength.hasMatch(good), isFalse, reason: good);
    }
  });

  test('lib/domain has no fixed cycle length', () {
    final files = _dartFiles('lib/domain');
    expect(files, contains('lib/domain/prediction.dart'));
    for (final path in [...files, 'tool/prediction_backtest.dart']) {
      final source = File(path).readAsStringSync();
      expect(_fixedLength.hasMatch(source), isFalse, reason: path);
    }
  });

  test('the domain, its tests and the document avoid the words', () {
    for (final path in [
      ..._dartFiles('lib/domain'),
      ..._dartFiles('test/domain').where((path) => path != _self),
      'tool/prediction_backtest.dart',
      'docs/prediction.md',
    ]) {
      var source = File(path).readAsStringSync();
      if (path.startsWith('test/')) source = source.replaceAll(_lateField, '');
      expect(_hasForbiddenWord(source), isFalse, reason: path);
    }
  });

  test('lib/domain does not depend on Flutter', () {
    for (final path in _dartFiles('lib/domain')) {
      final source = File(path).readAsStringSync();
      expect(source, isNot(contains('package:flutter')), reason: path);
      expect(source, isNot(contains('dart:ui')), reason: path);
    }
  });
}
