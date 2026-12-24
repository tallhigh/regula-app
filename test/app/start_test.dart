import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:regula/app/start.dart';
import 'package:regula/data/regula_database.dart';
import 'package:regula/domain/entitlement.dart';
import 'package:regula/services/device_settings.dart';
import 'package:regula/services/error_trace.dart';
import 'package:regula/services/file_exchange.dart';
import 'package:regula/services/notifications/notification_channel.dart';
import 'package:regula/services/purchases/entitlement_providers.dart';
import 'package:regula/services/session/session.dart';
import 'package:regula/services/session/session_controller.dart';

import '../features/backup/support.dart' show FakeExchange;
import '../features/patterns/support.dart' show FixedEntitlement;
import '../services/notifications/support.dart';
import '../support/device_settings.dart';

class _Session extends SessionController {
  @override
  SessionState build() => const SessionStarting();

  void become(SessionState next) => state = next;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late List<Object> passed;
  late bool storeAsked;

  setUp(() {
    final flutter = FlutterError.onError;
    final other = PlatformDispatcher.instance.onError;
    addTearDown(() {
      FlutterError.onError = flutter;
      PlatformDispatcher.instance.onError = other;
    });
    passed = [];
    storeAsked = false;
    FlutterError.onError = (details) => passed.add(details.exception);
    PlatformDispatcher.instance.onError = (error, _) {
      passed.add(error);
      return true;
    };
  });

  List<Override> overrides() => [
    sessionControllerProvider.overrideWith(_Session.new),
    entitlementProvider.overrideWith(() {
      storeAsked = true;
      return FixedEntitlement(Entitlement.free);
    }),
    notificationChannelProvider.overrideWithValue(FakeNotifications()),
    deviceSettingsProvider.overrideWithValue(MemoryDeviceSettings()),
  ];

  void fail(int line) => FlutterError.onError!(
    FlutterErrorDetails(
      exception: 'error $line',
      stack: StackTrace.fromString('#0 f (package:regula/a.dart:$line:2)'),
    ),
  );

  test(
    'a diary takes an open file menu with it, whatever comes next',
    () async {
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      final diaries = [
        for (var i = 0; i < 2; i++)
          RegulaDatabase.withExecutor(NativeDatabase.memory()),
      ];
      for (final diary in diaries) {
        addTearDown(diary.close);
      }
      final [first, second] = [for (final diary in diaries) SessionOpen(diary)];
      final exchange = FakeExchange();
      final container = startApp(
        overrides: [
          ...overrides(),
          fileExchangeProvider.overrideWithValue(exchange),
        ],
      );
      addTearDown(container.dispose);
      final session =
          container.read(sessionControllerProvider.notifier) as _Session;
      for (final (next, closed) in [
        (first, 0),
        (const SessionLocked(), 1),
        (first, 1),
        // Without a step in between that anybody could see.
        (second, 2),
        (const SessionErasing(), 3),
      ]) {
        session.become(next);
        await container.pump();
        expect(exchange.closed, closed);
      }
    },
  );

  test('errors reach the report and are handled as before', () async {
    final container = startApp(overrides: overrides());
    addTearDown(container.dispose);
    fail(1);
    expect(
      PlatformDispatcher.instance.onError!(
        'other',
        StackTrace.fromString('#0 f (package:regula/b.dart:2:2)'),
      ),
      isTrue,
    );
    final lines = container.read(errorTraceProvider).lines;
    expect(passed, ['error 1', 'other']);
    expect(lines, hasLength(2));
    expect(storeAsked, isTrue);
  });

  test('no error goes from one diary into the other', () async {
    final container = startApp(overrides: overrides());
    addTearDown(container.dispose);
    final session =
        container.read(sessionControllerProvider.notifier) as _Session;
    final trace = container.read(errorTraceProvider);
    // One memory database for each diary.
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final diaries = [
      for (var i = 0; i < 2; i++)
        RegulaDatabase.withExecutor(NativeDatabase.memory()),
    ];
    for (final diary in diaries) {
      addTearDown(diary.close);
    }

    // The start of the app belongs to no diary.
    fail(1);
    session.become(SessionOpen(diaries.first));
    await pumpEventQueue();
    expect(trace.lines, hasLength(1));
    fail(2);
    session.become(const SessionLocked());
    await pumpEventQueue();
    expect(trace.lines, isEmpty);
    // Work of the closed diary that fails late.
    fail(3);
    session.become(SessionOpen(diaries.last));
    await pumpEventQueue();
    expect(trace.lines, isEmpty);
    // Without a lock in between.
    fail(4);
    session.become(SessionOpen(diaries.first));
    await pumpEventQueue();
    expect(trace.lines, isEmpty);
  });
}
