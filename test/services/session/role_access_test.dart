/// Keeps the question "which of the two diaries is open?" away from screens.
///
/// This catches what is added by accident. It reads source text, so somebody
/// who wants to get around it can, and only a review finds that. Known ways:
/// - A new answer inside a listed member, or one that a listed member already
///   gives away: other error kinds, times, numbers.
/// - The source of a file on a list that is not read here, such as a new method
///   of `RegulaDatabase`.
/// - A cast to `Notifier`, which gives the state and `ref` but no provider of
///   the session, because those cannot be imported.
/// - A platform channel opened by its name from another file.
/// - A line with `// ignore:` together with a type that is dynamic without
///   saying so. The lint `avoid_dynamic_calls` finds the plain case.
library;

import 'package:flutter_test/flutter_test.dart';

import '../../../tool/dart_source.dart';

const _session = 'lib/services/session/';
const _vault = 'lib/services/key_vault/';
const _public = '${_session}session.dart';
const _types = '${_session}session_types.dart';
const _controller = '${_session}session_controller.dart';
const _cover = 'lib/services/native_cover.dart';
const _reminders = 'lib/services/notifications/reminders.dart';
const _notifications = 'lib/services/notifications/notification_channel.dart';
const _deviceSettings = 'lib/services/device_settings.dart';
const _outside = 'lib/services/outside.dart';
const _errorTrace = 'lib/services/error_trace.dart';

/// Screens and what is built around them.
const _screens = ['lib/app/', 'lib/features/', 'lib/ui/'];

/// The only parts of `lib/services` and `lib/data` that screens may import.
const _forScreens = {
  ...{_public, _cover, 'lib/data/regula_database.dart'},
  // Belong to the device and know no diary.
  _reminders,
  _notifications,
  _deviceSettings,
  _outside,
  _errorTrace,
  // The step of the introduction, kept once for the device.
  'lib/services/onboarding/onboarding_store.dart',
  // Work on the diary they are given and import neither the session nor the
  // vault. `two_diaries_test.dart` compares the screens of both.
  'lib/services/backup/backup_service.dart',
  'lib/services/backup/backup_failure.dart',
  'lib/services/backup/csv_export.dart',
  // Bytes to and from the phone, knows no diary.
  'lib/services/file_exchange.dart',
};

/// Everything `session.dart` offers, its exports included: the file that
/// declares it and its public members, constructors left out.
///
/// A new name or member makes the test fail on purpose. Before it is added
/// here, make sure that its answers are of the same kind in both diaries.
const _surface = <String, (String, Set<String>)>{
  'SessionState': (_types, {}),
  'SessionStarting': (_types, {}),
  'SessionErasing': (_types, {}),
  'SessionLocked': (_types, {}),
  'SessionOpen': (_types, {'diary', 'afterErasing'}),
  'SessionFailed': (_types, {'problem'}),
  'SessionProblem': (
    _types,
    {
      ...{'deviceLocked', 'keyMissing', 'damaged', 'newerVersion', 'storage'},
      'of',
    },
  ),
  'UnlockAttempt': (_types, {}),
  'UnlockDone': (_types, {}),
  'UnlockWrongPin': (_types, {'wait'}),
  'UnlockMustWait': (_types, {'remaining'}),
  'UnlockNoBiometrics': (_types, {'outcome'}),
  'UnlockInterrupted': (_types, {}),
  'UnlockFailed': (_types, {'problem'}),
  'LockControls': (_types, _lockControls),
  'LifecycleControls': (_types, _lifecycleControls),
  'PrivacyControls': (_types, _privacyControls),
  'LockTimeout': (
    '${_session}lock_timeout.dart',
    {'immediately', 'oneMinute', 'fiveMinutes', 'duration'},
  ),
  'lockTimeoutProvider': ('${_session}lock_timeout.dart', {}),
  'VaultChange': ('${_vault}key_vault.dart', {}),
  'ChangeDone': ('${_vault}key_vault.dart', {}),
  'ChangeNotAccepted': ('${_vault}key_vault.dart', {'wait'}),
  'WrongCurrentPin': ('${_vault}key_vault.dart', {'wait'}),
  'ChangeMustWait': ('${_vault}key_vault.dart', {'remaining'}),
  'BiometricState': (
    '${_vault}secure_store.dart',
    {'unavailable', 'available', 'enabled'},
  ),
  'BiometricOutcome': (
    '${_vault}secure_store.dart',
    {'done', 'cancelled', 'lockedOut', 'invalidated', 'unavailable'},
  ),
  'BiometricPromptText': ('${_vault}secure_store.dart', {'title', 'cancel'}),
  'sessionProvider': (_public, {}),
  'lockControlsProvider': (_public, {}),
  'lifecycleControlsProvider': (_public, {}),
  'privacyControlsProvider': (_public, {}),
  'diaryProvider': (_public, {}),
};

const _lockControls = {
  ...{'unlockWithPin', 'unlockWithBiometrics', 'biometricState'},
  ...{'remainingWait', 'lock', 'retry', 'startOver'},
};
const _lifecycleControls = {'appLeft', 'appReturned', 'lock'};
const _privacyControls = {
  'hasPin',
  ...{'hasOtherPin', 'setPin', 'removePin', 'setOtherPin', 'removeOtherPin'},
  ...{'biometricState', 'enableBiometrics', 'disableBiometrics', 'eraseData'},
};

/// Not in [_surface], but in reach: the notifiers behind the providers, and
/// the other file that `lib/app` may import.
final _behind = <(String, String), Set<String>>{
  (_controller, 'SessionController'): {
    'build',
    ..._lockControls,
    ..._lifecycleControls,
    ..._privacyControls,
  },
  ('${_session}lock_timeout.dart', 'LockTimeoutNotifier'): {
    ...{'build', 'load', 'select'},
  },
};
const _coverSurface = {'answerNativeCover'};

/// Everything in the files that belong to the device. The same answers in both
/// diaries: a diary is told about, never asked.
const _deviceSurface = <String, Map<String, Set<String>>>{
  _reminders: {
    'DailyReminder': {'on', 'time', 'access'},
    'ReminderChange': {
      ...{'done', 'denied', 'deniedForGood', 'switchedOff', 'failed'},
    },
    'Reminders': {
      ...{'build', 'load', 'useText', 'refresh', 'clear', 'noteLoggedToday'},
      ...{'enableDailyReminder', 'disableDailyReminder', 'setReminderTime'},
      'planTrialEndReminder',
    },
    'remindersProvider': {},
    'localNowProvider': {},
  },
  _notifications: {
    'NotificationAccess': {'granted', 'askable', 'refused', 'switchedOff'},
    'NotificationKind': {'daily', 'subscription'},
    'NotificationText': {
      ...{'title', 'channel', 'daily', 'subscription', 'bodyOf'},
    },
    'NotificationChannel': _channelMembers,
    'PlatformNotificationChannel': _channelMembers,
    'notificationChannelProvider': {},
  },
  _deviceSettings: {
    'DeviceSetting': {'language', 'appearance', 'weekStart', 'file'},
    'DeviceSettings': {'read', 'write'},
    'FileDeviceSettings': {'onDevice', 'locate', 'read', 'write'},
    'deviceSettingsProvider': {},
  },
  _outside: {
    'OutsideApps': _outsideMembers,
    'NoOutsideApps': _outsideMembers,
    'outsideAppsProvider': {},
    'PhoneInfo': {'model'},
    'NoPhoneInfo': {'model'},
    'phoneInfoProvider': {},
  },
  _errorTrace: {
    'ErrorTrace': {'lines', 'note', 'clear'},
    'errorTraceProvider': {},
  },
};
const _outsideMembers = {
  ...{'canWriteMail', 'writeMail'},
  ...{'canManageSubscription', 'manageSubscription'},
};
const _channelMembers = {
  ...{'access', 'requestAccess', 'planned', 'plan', 'clear'},
};

/// What a type of the surface may build on, besides other listed types.
const _supertypes = {
  ...{'Exception', 'Notifier', 'NotificationChannel'},
  ...{'DeviceSettings', 'OutsideApps', 'PhoneInfo'},
};

/// Everything that is wrong with [lib], a map from the path to the source.
List<String> findWaysToTheRole(Map<String, String> lib) => [
  for (final MapEntry(key: path, value: source) in lib.entries) ...[
    if (!path.startsWith(_session) && !path.startsWith(_vault))
      ..._wrongDirectives(path, source),
    if (path.startsWith(_session)) ..._borrowedMembers(path, source),
    if (_screens.any(path.startsWith) &&
        RegExp(r'\bdynamic\b').hasMatch(lexDart(source).code))
      '$path: dynamic',
  ],
  ..._wrongSurface(lib),
];

/// Imports, exports and parts, with the files they name. Relative paths and
/// the second file of a conditional import are resolved too.
Iterable<({bool export, Set<String> files, String text})> _directives(
  String path,
  String source,
) sync* {
  for (final match in RegExp(
    r'''^\s*(import|export|part(?: of)?)\s+(['"][^;]+);''',
    multiLine: true,
  ).allMatches(source)) {
    yield (
      export: match[1] == 'export',
      text: match[0]!.trim(),
      files: {
        for (final uri in RegExp(r'''['"]([^'"]+)['"]''').allMatches(match[2]!))
          uri[1]!.startsWith('package:regula/')
              ? uri[1]!.replaceFirst('package:regula/', 'lib/')
              : uri[1]!.contains(':')
              ? uri[1]!
              : Uri.parse(path).resolve(uri[1]!).path,
      },
    );
  }
}

Iterable<String> _wrongDirectives(String path, String source) sync* {
  final screen = _screens.any(path.startsWith);
  for (final (:export, :files, :text) in _directives(path, source)) {
    for (final file in files) {
      final session = file.startsWith(_session);
      if (session && (export || file != _public) ||
          file.startsWith(_vault) ||
          file == 'lib/services/app_shell.dart' ||
          // A listed file must not pass anything on.
          export && _forScreens.contains(path) ||
          screen &&
              (file == 'dart:io' ||
                  file == 'dart:ffi' ||
                  RegExp('^lib/(?:services|data)/').hasMatch(file) &&
                      !_forScreens.contains(file) &&
                      !_paid(path, file))) {
        yield '$path: $text';
      }
    }
  }
}

/// The entitlement has its own list in `always_free_test.dart`.
bool _paid(String path, String file) =>
    file.startsWith('lib/services/purchases/');

/// Members that a class gets without a line of its own.
Iterable<String> _borrowedMembers(String path, String source) sync* {
  for (final match in RegExp(
    r'\b(?:mixin|extension|with)\b',
  ).allMatches(lexDart(source).code)) {
    yield '$path: ${match[0]}';
  }
}

Iterable<String> _wrongSurface(Map<String, String> lib) sync* {
  String? source(String path) => lib[path];
  final public = source(_public)!;

  final offered = <String, String>{
    for (final name in _topLevel(public)) name: _public,
  };
  for (final (:export, :files, :text) in _directives(_public, public)) {
    if (!export) continue;
    final shown = RegExp(r'\bshow\s+([^;]+);').firstMatch(text)?[1];
    final file = files.first;
    if (files.length != 1 || text.contains(' hide ')) yield '$_public: $text';
    for (final name
        in shown?.split(',').map((name) => name.trim()) ??
            _topLevel(source(file)!)) {
      offered[name] = file;
    }
  }
  yield* _difference(_public, offered.keys.toSet(), _surface.keys.toSet());

  for (final MapEntry(key: name, value: (file, members)) in _surface.entries) {
    if (offered[name] != file) {
      yield '$name comes from ${offered[name]}, not from $file';
      continue;
    }
    if (name.endsWith('Provider')) continue;
    yield* _difference(name, _membersOf(source(file)!, name), members);
    yield* _strangeSupertypes(source(file)!, name);
  }
  for (final MapEntry(key: (file, name), value: members) in _behind.entries) {
    yield* _difference(name, _membersOf(source(file)!, name), members);
    yield* _strangeSupertypes(source(file)!, name);
  }
  yield* _difference(_cover, _topLevel(source(_cover)!), _coverSurface);
  for (final MapEntry(key: file, value: types) in _deviceSurface.entries) {
    yield* _difference(file, _topLevel(source(file)!), types.keys.toSet());
    for (final MapEntry(key: name, value: members) in types.entries) {
      if (name.endsWith('Provider')) continue;
      yield* _difference(name, _membersOf(source(file)!, name), members);
      yield* _strangeSupertypes(source(file)!, name);
    }
  }
}

Iterable<String> _difference(
  String where,
  Set<String> found,
  Set<String> listed,
) sync* {
  for (final name in found.difference(listed)) {
    yield '$where: $name is not listed';
  }
  for (final name in listed.difference(found)) {
    yield '$where: $name is listed but not there';
  }
}

/// A supertype outside the lists would bring members nobody looked at.
Iterable<String> _strangeSupertypes(String source, String type) sync* {
  final head = _headOf(lexDart(source).code, type);
  if (head == null) return;
  final above = _without(
    head,
    '<',
    '>',
  ).split(RegExp(r'\b(?:extends|implements|with|on)\b')).skip(1);
  for (final name in above.expand((names) => names.split(','))) {
    if (!_surface.containsKey(name.trim()) &&
        !_supertypes.contains(name.trim())) {
      yield '$type: ${name.trim()}';
    }
  }
}

// Reading formatted Dart.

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

/// The name that a line of formatted code declares. The parameters are the
/// last thing in parentheses.
String? _nameIn(String line) {
  final head = _without(
    line.split(RegExp(r' => |=>| = | =$| async| \{')).first,
    '<',
    '>',
  ).trim().replaceFirst(RegExp(r'[,;]$'), '');
  // A record as the type comes first.
  final text = head.startsWith('(') ? head.substring(1) : head;
  final match =
      RegExp(r'(\w+)\($').firstMatch(text) ??
      RegExp(r'(\w+)$').firstMatch(_without(text, '(', ')').trim()) ??
      RegExp(r'(\w+)\(').allMatches(text).lastOrNull;
  return match?[1];
}

/// The public names declared in [code] at [indent].
Set<String> _declared(String code, String indent) => {
  for (final line in code.split('\n'))
    if (RegExp('^$indent[A-Za-z(]').hasMatch(line))
      // A type alone: the declaration goes on in the next line, one step in.
      if (!RegExp(r'^[\w<>?, ]*[>?]$').hasMatch(line.trim()))
        if (_nameIn(line.trimRight()) case final name?
            when !name.startsWith('_') && !_keywords.contains(name))
          name,
  // The second line of such a declaration.
  for (final match in RegExp(
    '^$indent[A-Za-z][\\w<>?, ]*[>?]\\n$indent *(\\w+)',
    multiLine: true,
  ).allMatches(code))
    if (!match[1]!.startsWith('_') && !_keywords.contains(match[1])) match[1]!,
};

const _keywords = {'const', 'final', 'static', 'late', 'required'};

final _typeHead = RegExp(
  r'^(?:(?:abstract|sealed|final|base|interface|mixin) )*'
  r'(?:class|enum|mixin|extension type|extension|typedef)(?: (\w+))?',
  multiLine: true,
);

/// Everything declared at the top of a file.
Set<String> _topLevel(String source) {
  final code = lexDart(source).code;
  final rest = [
    for (final line in code.split('\n'))
      if (!_typeHead.hasMatch(line) &&
          !RegExp('^(?:import|export|part|library)\\b').hasMatch(line))
        line,
  ].join('\n');
  return {
    for (final match in _typeHead.allMatches(code))
      if (match[1] case final name? when !name.startsWith('_')) name,
    ..._declared(rest, ''),
  };
}

/// From the name of a class or enum to its body.
String? _headOf(String code, String type) => RegExp(
  '^(?:[a-z]+ )*(?:class|enum) $type\\b([^{]*)\\{',
  multiLine: true,
).firstMatch(code)?[1];

/// The public members of [type], without its constructors.
Set<String> _membersOf(String source, String type) {
  final code = lexDart(source).code;
  // A record: the names of its fields.
  if (RegExp(
        '^typedef $type = \\(\\{(.*)\\}\\);',
        multiLine: true,
      ).firstMatch(code)
      case final record?) {
    return {
      for (final field in record[1]!.split(',')) field.trim().split(' ').last,
    };
  }
  final head = RegExp(
    '^(?:[a-z]+ )*(?:class|enum) $type\\b[^{]*\\{',
    multiLine: true,
  ).firstMatch(code);
  if (head == null) return {'$type itself'};
  // An empty body or an enum on one line.
  final line = code.substring(head.end, code.indexOf('\n', head.end));
  if (line.trimRight().endsWith('}')) {
    return {
      for (final value in line.replaceFirst('}', '').split(','))
        if (value.trim().isNotEmpty) value.trim(),
    };
  }
  return _declared(
    code.substring(head.end, code.indexOf('\n}', head.end)),
    '  ',
  )..remove(type);
}

void main() {
  final lib = {
    for (final file in dartFilesIn('lib'))
      if (!file.path.startsWith('lib/l10n/generated/'))
        file.path: file.readAsStringSync(),
  };

  test('nothing outside the session can tell the diaries apart', () {
    expect(lib.length, greaterThan(70));
    expect(findWaysToTheRole(lib), isEmpty);
  });

  test('only the session opens a diary, and only it knows the vault', () {
    List<String> filesWith(Pattern text) => [
      for (final MapEntry(key: path, value: source) in lib.entries)
        if (!path.startsWith(_vault) && source.contains(text)) path,
    ];
    expect(filesWith(RegExp(r'RegulaDatabase\s*\.\s*open\b')), [_controller]);
    expect(filesWith(RegExp('isPrimary|otherDiary|DiaryKey')), [_controller]);
  });

  group('finds', () {
    const screen = 'lib/features/settings/privacy_screen.dart';

    /// The real sources with one change.
    Map<String, String> changed(
      String path,
      String Function(String source) change,
    ) {
      final before = lib[path] ?? '';
      final after = change(before);
      expect(after, isNot(before), reason: 'nothing changed in $path');
      return {...lib, path: after};
    }

    void finds(String what, String path, String Function(String) change) =>
        test(what, () {
          expect(findWaysToTheRole(changed(path, change)), isNotEmpty);
        });

    String Function(String) add(String text) =>
        (source) => '$source\n$text\n';
    String Function(String) swap(String from, String to) =>
        (source) => source.replaceFirst(from, to);

    for (final (name, uri) in [
      ('controller', 'package:regula/services/session/session_controller.dart'),
      ('types', 'package:regula/services/session/session_types.dart'),
      ('files', '../../services/session/diary_files.dart'),
      ('vault', 'package:regula/services/key_vault/key_vault.dart'),
      ('data folder', 'package:regula/services/app_shell.dart'),
      ('file system', 'dart:io'),
    ]) {
      finds('a screen that imports the $name', screen, add("import '$uri';"));
    }
    finds(
      'the second file of a conditional import',
      screen,
      add(
        "import 'dart:math'\n    if (dart.library.io) "
        "'package:regula/services/session/session_controller.dart';",
      ),
    );

    // The core, the domain and other services are no way around.
    for (final path in [
      'lib/core/shortcut.dart',
      'lib/domain/shortcut.dart',
      'lib/services/shortcut.dart',
      'lib/data/shortcut.dart',
      'lib/shortcut.dart',
      _cover,
      'lib/data/regula_database.dart',
    ]) {
      for (final word in ['import', 'export']) {
        finds(
          '$word of the controller in $path',
          path,
          add(
            "$word 'package:regula/services/session/session_controller.dart';",
          ),
        );
      }
    }
    finds(
      'an export of session.dart from another file',
      'lib/core/shortcut.dart',
      add("export 'package:regula/services/session/session.dart';"),
    );
    finds('a new function in $_cover', _cover, add('bool second() => true;'));

    finds(
      'a mixin on the controller',
      _controller,
      (source) => source
          .replaceFirst(
            'extends Notifier<SessionState>',
            'extends Notifier<SessionState> with _Extra',
          )
          .replaceFirst(
            'class SessionController',
            'mixin _Extra {\n  bool get second => true;\n}\n\n'
                'class SessionController',
          ),
    );
    finds(
      'another class above the controller',
      _controller,
      swap('extends Notifier<SessionState>', 'extends Extra'),
    );
    finds(
      'an extension in the session',
      _types,
      add('extension Extra on SessionOpen {\n  bool get second => true;\n}'),
    );

    for (final line in [
      'bool second(WidgetRef ref) => true;',
      'Future<bool> second(Ref ref) async {\n  return true;\n}',
      'bool get second => true;',
      'bool second = false;',
      'final second = Provider<bool>((ref) => true);',
      'final Provider<bool> second =\n    Provider<bool>((ref) => true);',
      'final secondProvider =\n    Provider<bool>((ref) => true);',
      'Future<bool>\nsecond() async => true;',
      'class Second {}',
      'typedef Second = bool Function();',
    ]) {
      finds('in session.dart: ${line.split('\n').first}', _public, add(line));
      finds('in the types: ${line.split('\n').first}', _types, add(line));
      for (final path in _deviceSurface.keys) {
        finds('in $path: ${line.split('\n').first}', path, add(line));
      }
    }

    for (final line in [
      'bool get second => true;',
      'final bool second;',
      'static bool second = false;',
      'late final DiaryFiles? second = _files;',
      'set second(bool value) {}',
      'Future<Map<String, int>> second({required int a}) async {}',
      '({int a, int b}) second() {}',
      '({int a, int b}) get second => (a: 1, b: 2);',
      'Future<({bool own, int slot})> second() => _x;',
      'Future<void>\n  second() async {}',
      'void second(\n    int a,\n  ) {}',
      '@override\n  bool get second => true;',
    ]) {
      for (final (type, path) in [
        for (final MapEntry(key: type, value: (path, _)) in _surface.entries)
          (type, path),
        for (final MapEntry(key: path, value: types) in _deviceSurface.entries)
          for (final type in types.keys) (type, path),
      ]) {
        // The vault has its own review, but what it exports is watched too.
        if (type.endsWith('Provider') || type == 'BiometricPromptText') {
          continue;
        }
        finds('in $type: ${line.split('\n').last.trim()}', path, (source) {
          final head = RegExp(
            '^(?:[a-z]+ )*(?:class|enum) $type\\b[^{]*\\{',
            multiLine: true,
          ).firstMatch(source)!;
          return source.replaceRange(head.end, head.end, '\n  $line\n');
        });
      }
      finds(
        'in the controller: ${line.split('\n').last.trim()}',
        _controller,
        swap('  int _locks = 0;', '  int _locks = 0;\n\n  $line'),
      );
    }

    finds(
      'a dynamic look at the controls',
      screen,
      add('Object? f(Object c) => (c as dynamic).ref;'),
    );
  });
}
