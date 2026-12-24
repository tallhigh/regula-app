import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:regula/services/error_trace.dart';

StackTrace _at(String file, [int line = 1]) =>
    StackTrace.fromString('#0 f (package:regula/$file:$line:2)');

void main() {
  test('keeps the type and the place, never the message', () {
    final trace = ErrorTrace()
      ..note(StateError('secret'), _at('features/log/a.dart', 7));
    expect(trace.lines, ['StateError\n  features/log/a.dart:7']);
  });

  test('keeps the newest three, each once', () {
    final trace = ErrorTrace();
    for (final line in [1, 2, 3, 3, 4]) {
      trace.note(StateError(''), _at('a.dart', line));
    }
    expect(
      [for (final text in trace.lines) text.split(':').last],
      ['2', '3', '4'],
    );
  });

  test('says nothing about the lock, the diaries, the plan or others', () {
    final trace = ErrorTrace();
    for (final file in [
      'services/session/a.dart',
      'services/key_vault/a.dart',
      'services/purchases/a.dart',
      'features/lock/a.dart',
      'features/privacy/a.dart',
      'features/paywall/a.dart',
    ]) {
      trace.note(StateError(''), _at(file));
    }
    trace
      ..note(StateError(''), null)
      ..note(StateError(''), StackTrace.fromString('#0 f (dart:core:1:2)'));
    expect(trace.lines, isEmpty);
  });

  test('errors are still handled as before', () {
    final flutter = FlutterError.onError;
    final other = PlatformDispatcher.instance.onError;
    addTearDown(() {
      FlutterError.onError = flutter;
      PlatformDispatcher.instance.onError = other;
    });
    final passed = <Object>[];
    FlutterError.onError = (details) => passed.add(details.exception);
    PlatformDispatcher.instance.onError = (error, _) {
      passed.add(error);
      return true;
    };
    final container = ProviderContainer();
    addTearDown(container.dispose);
    keepErrorTrace(container);
    FlutterError.onError!(
      FlutterErrorDetails(exception: 'a', stack: _at('a.dart')),
    );
    expect(PlatformDispatcher.instance.onError!('b', _at('b.dart')), isTrue);
    expect(passed, ['a', 'b']);
    expect(container.read(errorTraceProvider).lines, hasLength(2));
  });
}
