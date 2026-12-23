import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Code that could tell the two diaries apart, or get around the session.
final _forbidden = RegExp(
  r'isPrimary|otherDiary|VaultSession|DiaryKey|services/key_vault/|'
  r'diary_files\.dart|RegulaDatabase\s*\.\s*open|SessionController\b',
);

String? _offence(String source) => _forbidden.firstMatch(source)?.group(0);

Iterable<File> _dartFiles(String folder) =>
    Directory(folder)
        .listSync(recursive: true)
        .whereType<File>()
        .where((file) => file.path.endsWith('.dart'));

void main() {
  test('screens cannot ask which diary is open', () {
    final files = ['lib/app', 'lib/features', 'lib/ui'].expand(_dartFiles);
    expect(files.length, greaterThan(20));
    expect({
      for (final file in files) file.path: ?_offence(file.readAsStringSync()),
    }, isEmpty);
  });

  test('the session does not offer the answer either', () {
    final source = File('lib/services/session/session.dart').readAsStringSync();
    final exports = RegExp(
      r'^export [^;]+;',
      multiLine: true,
    ).allMatches(source).map((m) => m.group(0)!).join();
    expect(exports, contains('VaultChange'));
    expect(exports, isNot(contains('VaultSession')));
    final surface = RegExp(
      r'abstract interface class PrivacyControls \{.*?\n\}',
      dotAll: true,
    ).firstMatch(source)!.group(0)!;
    expect(surface, isNot(matches(RegExp('primary|decoy|role|slot'))));
    // The role is used, but only inside the controller.
    final controller = source.indexOf('class SessionController');
    expect(source.indexOf('isPrimary'), greaterThan(controller));
  });

  test('sees the ways around it', () {
    for (final line in [
      'if (session.isPrimary) {',
      "import 'package:regula/services/key_vault/key_vault.dart';",
      'await RegulaDatabase.open(file, key);',
    ]) {
      expect(_offence(line), isNotNull, reason: line);
    }
  });

  test('only the session opens a diary', () {
    expect(
      [
        for (final file in _dartFiles('lib'))
          if (file.readAsStringSync().contains('RegulaDatabase.open('))
            file.path,
      ],
      ['lib/services/session/session.dart'],
    );
  });
}
