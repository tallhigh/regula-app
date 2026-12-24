import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:regula/services/file_exchange.dart';

/// Rules 2, 3, 4, 5, 6 and 7 of `docs/backup-screens.md`, as far as Dart keeps
/// them. What Swift and Kotlin do is tried on a phone, `docs/device-test.md`.
void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('regula/files');
  late List<MethodCall> calls;
  late Future<Object?> Function(MethodCall call) phone;
  late PlatformFileExchange files;

  void become(AppLifecycleState state) =>
      binding.handleAppLifecycleStateChanged(state);

  setUp(() {
    calls = [];
    phone = (_) async => null;
    files = PlatformFileExchange();
    binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) {
      calls.add(call);
      return call.method == 'close' ? Future.value() : phone(call);
    });
    become(AppLifecycleState.resumed);
  });
  tearDown(() {
    binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null);
    become(AppLifecycleState.resumed);
  });

  List<String> methods() => [for (final call in calls) call.method];
  Uint8List bytes() => Uint8List.fromList([1, 2, 3]);

  test('both phones have it, a computer does not', () {
    for (final system in ['ios', 'android']) {
      expect(fileExchangeOn(system).isAvailable, isTrue, reason: system);
    }
    expect(fileExchangeOn(Platform.operatingSystem).isAvailable, isFalse);
  });

  test('the copy is taken during the call', () async {
    phone = (_) async => 'done';
    final own = bytes();
    final answer = files.handOver('regula-2026-12-01.csv', own);
    own.fillRange(0, own.length, 0);
    expect(await answer, FileHandover.done);
    expect(calls.single.arguments, {
      'name': 'regula-2026-12-01.csv',
      'bytes': [1, 2, 3],
    });
  });

  test('every answer of the share menu', () async {
    for (final answer in FileHandover.values) {
      phone = (_) async => answer.name;
      expect(await files.handOver('a', bytes()), answer);
    }
    for (final Object? unknown in [null, 'something', 1]) {
      phone = (_) async => unknown;
      expect(await files.handOver('a', bytes()), FileHandover.failed);
    }
    phone = (_) => throw PlatformException(code: 'files');
    expect(await files.handOver('a', bytes()), FileHandover.failed);
    binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null);
    expect(await files.handOver('a', bytes()), FileHandover.failed);
  });

  test('every answer of the picker', () async {
    phone = (_) async => {'name': 'b.regula', 'bytes': bytes()};
    final picked = await files.pick(maxBytes: 3) as PickedFile;
    expect(picked.name, 'b.regula');
    expect(picked.bytes, [1, 2, 3]);
    expect(calls.single.arguments, 3);
    // Even if the phone did not look at the size.
    expect(await files.pick(maxBytes: 2), isA<PickTooLarge>());
    phone = (_) async => 'tooLarge';
    expect(await files.pick(maxBytes: 3), isA<PickTooLarge>());
    phone = (_) async => 'cancelled';
    expect(await files.pick(maxBytes: 3), isA<PickCancelled>());
    for (final Object? unknown in [
      null,
      'something',
      {'name': 'b.regula'},
    ]) {
      phone = (_) async => unknown;
      expect(await files.pick(maxBytes: 3), isA<PickFailed>());
    }
    phone = (_) => throw PlatformException(code: 'files');
    expect(await files.pick(maxBytes: 3), isA<PickFailed>());
  });

  test('nothing opens unless the app is in front', () async {
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      become(state);
      expect(await files.handOver('a', bytes()), FileHandover.failed);
      expect(await files.pick(maxBytes: 3), isA<PickFailed>());
    }
    expect(calls, isEmpty);
  });

  test('closing answers at once and drops what comes later', () async {
    files.close();
    expect(calls, isEmpty);

    final late = Completer<Object?>();
    phone = (_) => late.future;
    final first = files.pick(maxBytes: 3);
    files.close();
    expect(await first, isA<PickCancelled>());
    expect(methods(), ['pick', 'close']);

    final own = Completer<Object?>();
    phone = (_) => own.future;
    FilePick? second;
    unawaited(files.pick(maxBytes: 3).then((pick) => second = pick));
    late.complete({'name': 'first', 'bytes': bytes()});
    await pumpEventQueue();
    expect(second, isNull);
    own.complete({'name': 'second', 'bytes': bytes()});
    await pumpEventQueue();
    expect((second! as PickedFile).name, 'second');

    phone = (_) => Completer<Object?>().future;
    final shared = files.handOver('a', bytes());
    files.close();
    expect(await shared, FileHandover.cancelled);
    // Nothing is open any more.
    calls.clear();
    files.close();
    expect(calls, isEmpty);
  });

  test('a call that hangs does not block the next one', () async {
    phone = (_) => Completer<Object?>().future;
    final first = files.pick(maxBytes: 3);
    phone = (_) async => 'done';
    expect(await files.handOver('a', bytes()), FileHandover.done);
    expect(await first, isA<PickCancelled>());
    expect(methods(), ['pick', 'close', 'handOver']);
  });

  group('the platform parts', () {
    String code(String path) =>
        File(path)
            .readAsLinesSync()
            .where((line) => !RegExp(r'^\s*(//|/?\*)').hasMatch(line))
            .join('\n');

    test('log nothing, use no clipboard and keep no access', () {
      for (final path in [
        'ios/Runner/FileExchange.swift',
        'android/app/src/main/kotlin/com/softxware/regula/FileExchange.kt',
      ]) {
        expect(
          code(path),
          isNot(
            matches(
              RegExp(
                r'\bLog\.|print(ln|StackTrace)?\(|NSLog|os_log|Logger'
                r'|UIPasteboard|ClipboardManager|takePersistable|FileProvider',
              ),
            ),
          ),
          reason: path,
        );
      }
    });

    test('do not make the app a target for files', () {
      final plist = File('ios/Runner/Info.plist').readAsStringSync();
      for (final key in [
        ...['CFBundleDocumentTypes', 'UTImportedTypeDeclarations'],
        ...['UTExportedTypeDeclarations', 'LSSupportsOpeningDocumentsInPlace'],
        'UIFileSharingEnabled',
      ]) {
        expect(plist, isNot(contains(key)));
      }
      final manifest = File('android/app/src/main/AndroidManifest.xml')
          .readAsStringSync();
      expect(manifest, isNot(contains('android.intent.action.VIEW')));
      expect(manifest, isNot(contains('android.intent.action.SEND')));
      expect(manifest, isNot(contains('<provider')));
      expect(manifest, isNot(contains('EXTERNAL_STORAGE')));
    });
  });
}
