import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The only parts of `lib/services` and `lib/data` that screens may import.
/// The vault, the files, the controller and the device behind it are not here,
/// and nothing on this list may offer them.
const _mayImport = {
  'package:regula/services/session/session.dart',
  'package:regula/services/native_cover.dart',
  'package:regula/data/regula_database.dart',
};

/// Everything `session.dart` offers, its exports included.
const _surface = {
  'BiometricOutcome',
  'BiometricPromptText',
  'BiometricState',
  'ChangeDone',
  'ChangeMustWait',
  'ChangeNotAccepted',
  'LifecycleControls',
  'LockControls',
  'LockTimeout',
  'PrivacyControls',
  'SessionErasing',
  'SessionFailed',
  'SessionLocked',
  'SessionOpen',
  'SessionProblem',
  'SessionStarting',
  'SessionState',
  'UnlockAttempt',
  'UnlockDone',
  'UnlockFailed',
  'UnlockInterrupted',
  'UnlockMustWait',
  'UnlockNoBiometrics',
  'UnlockWrongPin',
  'VaultChange',
  'WrongCurrentPin',
  'diaryProvider',
  'lifecycleControlsProvider',
  'lockControlsProvider',
  'lockTimeoutProvider',
  'privacyControlsProvider',
  'sessionProvider',
};

/// The public members of everything that carries more than a plain value.
///
/// A new member makes this test fail on purpose. Before it is added here, make
/// sure that its answers are of the same kind in both diaries.
const _members = {
  'SessionState': <String>{},
  'SessionOpen': {'diary', 'afterErasing'},
  'LockControls': {
    'unlockWithPin',
    'unlockWithBiometrics',
    'biometricState',
    'remainingWait',
    'lock',
    'retry',
  },
  'LifecycleControls': {'appLeft', 'appReturned', 'lock'},
  'PrivacyControls': {
    'hasOtherPin',
    'setPin',
    'removePin',
    'setOtherPin',
    'removeOtherPin',
    'biometricState',
    'enableBiometrics',
    'disableBiometrics',
    'eraseData',
  },
};

final _import = RegExp(
  r'''^\s*(?:import|export|part(?: of)?)\s+['"]([^'"]+)['"]''',
  multiLine: true,
);

/// What a screen imports and may not. Relative paths would get around the
/// list, `dart:io` leads to the files of the diaries.
Set<String> _refused(String source) => {
  for (final match in _import.allMatches(source))
    if (match[1]! case final uri
        when uri == 'dart:io' ||
            uri == 'dart:ffi' ||
            (!uri.contains(':') && uri.startsWith('..')) ||
            (uri.startsWith('package:regula/') &&
                RegExp('/(?:services|data)/').hasMatch(uri) &&
                !_mayImport.contains(uri)))
      uri,
};

/// [text] without what stands between [open] and [close], nested ones too.
String _without(String text, String open, String close) {
  var depth = 0;
  final kept = StringBuffer();
  for (final char in text.split('')) {
    if (char == open) depth++;
    if (depth == 0) kept.write(char);
    if (char == close && depth > 0) depth--;
  }
  return '$kept';
}

/// The name that a line of formatted code declares, null if it does not end
/// there. The parameters are the last thing in parentheses.
String? _nameIn(String line) {
  final head = _without(
    line.split(RegExp(r' => |=>| = | async| \{$')).first,
    '<',
    '>',
  ).trim();
  // A record as the type comes first.
  final text = head.startsWith('(') ? head.substring(1) : head;
  final match =
      RegExp(r'(\w+)\($').firstMatch(text) ??
      RegExp(r'(\w+)$').firstMatch(_without(text, '(', ')').trim()) ??
      RegExp(r'(\w+);$').firstMatch(_without(text, '(', ')').trim()) ??
      RegExp(r'(\w+)\(').allMatches(text).lastOrNull;
  return match?[1];
}

/// The public names declared directly in a class [body] of formatted code.
Set<String> _declared(String body) => {
  for (final line in body.split('\n'))
    if (RegExp(r'^  [A-Za-z(]').hasMatch(line) &&
        // The type of a declaration that goes on in the next line.
        !RegExp(r'^  \S+$').hasMatch(line.replaceAll(RegExp(r'\(.*'), ' x')))
      if (_nameIn(line) case final name? when !name.startsWith('_')) name,
};

String _body(String source, String type) {
  final head = RegExp(
    '^(?:[a-z]+ )*class $type\\b[^{]*\\{',
    multiLine: true,
  ).firstMatch(source)!;
  if (source[head.end] == '}') return '';
  return source.substring(head.end, source.indexOf('\n}', head.end));
}

/// Without the constructors.
Set<String> _membersOf(String source, String type) =>
    _declared(_body(source, type))..remove(type);

String _read(String name) =>
    File('lib/services/session/$name.dart').readAsStringSync();

Iterable<File> _dartFiles(String folder) =>
    Directory(folder)
        .listSync(recursive: true)
        .whereType<File>()
        .where((file) => file.path.endsWith('.dart'));

void main() {
  test('screens import only the listed parts', () {
    final files = ['lib/app', 'lib/features', 'lib/ui'].expand(_dartFiles);
    expect(files.length, greaterThan(20));
    expect({
      for (final file in files)
        if (_refused(file.readAsStringSync()) case final refused
            when refused.isNotEmpty)
          file.path: refused,
    }, isEmpty);
  });

  test('sees every way around the list', () {
    for (final line in [
      "import 'package:regula/services/session/session_controller.dart';",
      "export 'package:regula/services/session/session_types.dart';",
      "import 'package:regula/services/session/diary_files.dart' as f;",
      "import 'package:regula/services/key_vault/key_vault.dart';",
      "import 'package:regula/services/app_shell.dart';",
      "import '../services/session/session_controller.dart';",
      "import 'dart:io';",
    ]) {
      expect(_refused(line), hasLength(1), reason: line);
    }
    expect(_refused("import 'package:regula/domain/day.dart';"), isEmpty);
  });

  test('session.dart offers exactly the listed names', () {
    final source = _read('session');
    final names = <String>{};
    for (final export in RegExp(
      r"^export\s+'([^']+)'(?:\s+show\s+([^;]+))?;",
      multiLine: true,
    ).allMatches(source)) {
      if (export[2] case final shown?) {
        names.addAll(shown.split(',').map((name) => name.trim()));
      } else {
        expect(export[1], endsWith('session/session_types.dart'));
        names.addAll(_topLevel(_read('session_types')));
      }
    }
    names.addAll(_topLevel(source));
    expect(names, _surface);
  });

  test('the listed types have exactly the listed members', () {
    final types = _read('session_types');
    for (final MapEntry(key: type, value: members) in _members.entries) {
      expect(_membersOf(types, type), members, reason: type);
    }
  });

  test('the controller adds nothing to its interfaces', () {
    final public = _membersOf(_read('session_controller'), 'SessionController');
    expect(public, {
      'build',
      ..._members['LockControls']!,
      ..._members['LifecycleControls']!,
      ..._members['PrivacyControls']!,
    });
  });

  test('sees a new member', () {
    for (final line in [
      'bool get second => !_session!.isPrimary;',
      'Future<bool> second() async => true;',
      'Future<Map<String, int>> second({required int a}) async {',
      'final int second;',
      'late final DiaryFiles? second = _files;',
      'set second(bool value) {',
      '({int a, int b}) second() {',
      '({int a, int b}) get second => (a: 1, b: 2);',
      'Future<({bool own, int slot})> second() => _x;',
      'Future<void>\n  second() async {}',
      'void second(',
      'static bool second = false;',
    ]) {
      final source = 'class X {\n  int _a = 1;\n  $line\n}\n';
      expect(_membersOf(source, 'X'), {'second'}, reason: line);
    }
  });

  test('only the session opens a diary, and only it knows the vault', () {
    List<String> filesWith(Pattern text) => [
      for (final file in _dartFiles('lib'))
        if (!file.path.startsWith('lib/services/key_vault/') &&
            file.readAsStringSync().contains(text))
          file.path,
    ];
    const controller = 'lib/services/session/session_controller.dart';
    expect(filesWith('RegulaDatabase.open('), [controller]);
    expect(filesWith(RegExp('isPrimary|otherDiary|DiaryKey')), [controller]);
  });
}

/// Classes, enums, providers and other names at the top of a file.
Set<String> _topLevel(String source) => {
  for (final match in RegExp(
    r'^(?:(?:abstract|sealed|final|base|interface|mixin) )*'
    r'(?:class|enum|typedef|mixin|extension|extension type) (\w+)',
    multiLine: true,
  ).allMatches(source))
    match[1]!,
  for (final match in RegExp(
    r'^(?:late )?(?:final|const|var) (?:[\w<>, ?]+ )?(\w+) =',
    multiLine: true,
  ).allMatches(source))
    match[1]!,
}..removeWhere((name) => name.startsWith('_'));
