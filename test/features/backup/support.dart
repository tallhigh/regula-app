import 'dart:async';
import 'dart:typed_data';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/app/app.dart';
import 'package:regula/app/router.dart';
import 'package:regula/app/routes.dart';
import 'package:regula/data/regula_database.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/records.dart';
import 'package:regula/domain/reminder_schedule.dart';
import 'package:regula/services/backup/backup_crypto.dart';
import 'package:regula/services/backup/backup_failure.dart';
import 'package:regula/services/backup/backup_format.dart';
import 'package:regula/services/backup/backup_service.dart';
import 'package:regula/services/file_exchange.dart';
import 'package:regula/services/notifications/reminders.dart';
import 'package:regula/services/onboarding/onboarding_store.dart';
import 'package:regula/services/session/session.dart';
import 'package:regula/services/session/session_controller.dart';

import '../../services/backup/support.dart';
import '../onboarding/support.dart' show MemoryOnboarding, StepSession, today;

/// Twelve characters, as in the design.
const goodPassword = 'doğru parola';

/// The phone's share menu and file picker.
class FakeExchange implements FileExchange {
  @override
  bool isAvailable = true;
  FileHandover answer = FileHandover.done;
  FilePick pickAnswer = const PickCancelled();

  /// Holds the answer back, as an open menu does.
  Completer<FileHandover>? open;

  /// Names and the copies that the phone takes during the call. They are what
  /// it saves, whatever the app does to its own bytes.
  final sent = <(String, Uint8List)>[];

  /// The very lists of the app.
  final given = <Uint8List>[];
  int picks = 0;
  int closed = 0;
  int? maxBytes;

  @override
  Future<FileHandover> handOver(String name, Uint8List bytes) async {
    given.add(bytes);
    sent.add((name, Uint8List.fromList(bytes)));
    return open?.future ?? answer;
  }

  @override
  Future<FilePick> pick({required int maxBytes}) async {
    picks++;
    this.maxBytes = maxBytes;
    return pickAnswer;
  }

  @override
  void close() => closed++;
}

/// Fails as told and does nothing else.
class FailingBackups implements BackupService {
  FailingBackups({this.onCheck, this.onOpen, this.onCreate, this.created});

  final Exception? onCheck;
  final Exception? onOpen;
  final Exception? onCreate;

  /// The answer of [create], when the test wants it.
  final Completer<Uint8List>? created;

  @override
  BackupKdf get kdf => fastKdf;
  @override
  BackupLimits get limits => fastLimits;

  @override
  void check(Uint8List file) {
    if (onCheck case final error?) throw error;
  }

  @override
  Future<OpenedBackup> open(Uint8List file, Uint8List password) =>
      onOpen == null ? Completer<OpenedBackup>().future : throw onOpen!;

  @override
  Future<Uint8List> create(RegulaDatabase diary, Uint8List password) =>
      onCreate == null
      ? (created ?? Completer<Uint8List>()).future
      : throw onCreate!;

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw BackupFailure.diaryNotReadable;
}

class FilesApp {
  FilesApp._(this.tester, this.container, this.diary, this.exchange);

  static Future<FilesApp> start(
    WidgetTester tester, {
    BackupService? service,
    FakeExchange? exchange,
    OnboardingProgress step = OnboardingProgress.done,
    bool defaultExchange = false,
    Locale locale = const Locale('tr', 'TR'),
  }) async {
    tester.platformDispatcher.localesTestValue = [locale];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final diary = RegulaDatabase.withExecutor(NativeDatabase.memory());
    addTearDown(diary.close);
    if (step == OnboardingProgress.done) {
      await diary.setUpLabels(const {});
    } else {
      await diary.openToWelcome();
    }
    final phone = exchange ?? FakeExchange();
    final container = ProviderContainer(
      overrides: [
        sessionControllerProvider.overrideWith(() => FilesSession(diary)),
        onboardingProvider.overrideWith(() => MemoryOnboarding(step)),
        localNowProvider.overrideWithValue(
          () => LocalMoment(today, const ClockTime(9, 0)),
        ),
        if (!defaultExchange) fileExchangeProvider.overrideWithValue(phone),
        backupLoaderProvider.overrideWithValue(
          () async => service ?? await fastService(),
        ),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const RegulaApp()),
    );
    await tester.pumpAndSettle();
    return FilesApp._(tester, container, diary, phone);
  }

  final WidgetTester tester;
  final ProviderContainer container;
  final RegulaDatabase diary;
  final FakeExchange exchange;

  GoRouter get router => container.read(routerProvider);
  FilesSession get session =>
      container.read(sessionControllerProvider.notifier) as FilesSession;

  Future<void> open(AppRoute route) async {
    // Completes when the screen is left.
    unawaited(router.push<void>(route.path));
    await tester.pumpAndSettle();
  }

  Future<void> until(Finder finder) => waitFor(tester, finder);

  Future<void> tap(String text) => tapText(tester, text);
}

class FilesSession extends StepSession {
  FilesSession(super.diary);

  /// The same diary again. The real session opens another one.
  void unlockAgain() => state = SessionOpen(diary);

  @override
  void lock() => state = const SessionLocked();

  @override
  Future<Duration> remainingWait() async => Duration.zero;
}

/// The service answers from another isolate, in real time. The bar of a running
/// task never settles.
Future<void> waitFor(WidgetTester tester, Finder finder) async {
  final watch = Stopwatch()..start();
  while (finder.evaluate().isEmpty) {
    if (watch.elapsed > const Duration(seconds: 20)) fail('Never: $finder');
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 2)),
    );
    await tester.idle();
    await tester.pump(const Duration(milliseconds: 50));
  }
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump(const Duration(milliseconds: 500));
  expect(tester.takeException(), isNull);
}

Future<void> tapText(WidgetTester tester, String text) async {
  final finder = find.text(text).last;
  await tester.ensureVisible(finder);
  await tester.pump(const Duration(milliseconds: 300));
  await tester.tap(finder);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
}

/// Runs [action] between the rounds. Within `runAsync` it could wait forever for
/// a query of the screen, which only goes on in a round.
Future<T> io<T>(WidgetTester tester, Future<T> Function() action) async {
  var done = false;
  final result = action().whenComplete(() => done = true);
  final watch = Stopwatch()..start();
  while (!done) {
    if (watch.elapsed > const Duration(seconds: 20)) fail('No answer');
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 2)),
    );
    await tester.idle();
    await tester.pump(const Duration(milliseconds: 10));
  }
  return result;
}

final passwordFields = find.byType(TextField);

/// Runs [action] in real time.
Future<T> real<T>(WidgetTester tester, Future<T> Function() action) async =>
    (await tester.runAsync(action)) as T;

/// A backup with one day, in the name of the design.
Future<PickedFile> backupOf(
  WidgetTester tester,
  List<DayLog> logs, {
  String name = 'regula-2026-12-06.regula',
}) => real(tester, () async {
  final other = RegulaDatabase.withExecutor(NativeDatabase.memory());
  await other.setUpLabels(const {});
  for (final log in logs) {
    await other.saveDayLog(log);
  }
  final service = await fastService();
  final bytes = await service.create(other, password(goodPassword));
  await other.close();
  return PickedFile(name, bytes);
});

final day = Day(2026, 12, 1);
