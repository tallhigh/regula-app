import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:regula/app/onboarding.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/label_catalog.dart';
import 'package:regula/domain/records.dart';
import 'package:regula/features/lock/lock_screen.dart';
import 'package:regula/features/onboarding/welcome_screen.dart';
import 'package:regula/features/today/today_screen.dart';
import 'package:regula/services/key_vault/key_vault.dart';
import 'package:regula/services/key_vault/secure_store.dart';
import 'package:regula/services/notifications/notification_channel.dart';
import 'package:regula/services/onboarding/onboarding_store.dart';
import 'package:regula/services/session/session.dart';
import 'package:regula/services/session/session_controller.dart';

import '../../services/key_vault/support.dart';
import '../../services/notifications/support.dart';
import '../../services/session/support.dart';
import 'support.dart';

/// The real session, vault, files and encrypted diary below the real app.
void main() {
  late TestPhone phone;

  /// Every channel the app called.
  late Set<String> channels;

  setUp(() {
    phone = TestPhone();
    answerFileProtection();
    channels = {};
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.allMessagesHandler = (channel, handler, message) {
      channels.add(channel);
      return handler?.call(message);
    };
    addTearDown(() => messenger.allMessagesHandler = null);
  });

  String stored() =>
      File('${phone.root.path}/settings/onboarding').readAsStringSync();

  /// Nothing for the welcome to answer: no payment, no permission.
  void expectNoQuestions() {
    expect(phone.notifications.questions, 0);
    expect(
      channels.where((name) => !name.startsWith('flutter/')),
      everyElement('regula/file_protection'),
    );
  }

  test('the session loads the step at the start, before any PIN', () async {
    var app = await phone.launch();
    expect(
      app.container.read(onboardingProvider),
      OnboardingProgress.unstarted,
    );
    app.container.dispose();
    File('${phone.root.path}/settings/onboarding')
        .writeAsStringSync(OnboardingProgress.topics.name);
    app = await phone.launch();
    expect(app.container.read(onboardingProvider), OnboardingProgress.topics);
  });

  testWidgets('from the first start to Today, without a PIN', (tester) async {
    final app = await WelcomeApp.start(tester, phone);
    await app.expectScreen(WelcomeScreen);
    await app.expectStored('intro');

    await app.next(tr.welcomeStart);
    await app.press(tr.topicMigraine);
    await app.next(tr.continueAction);
    await app.press('8');
    await app.next(tr.continueAction);
    await app.next(tr.notNow);

    await app.expectScreen(TodayScreen);
    expect(app.taps, lessThanOrEqualTo(8));
    expect(app.taps, 6);
    await app.expectStored('done');
    expect(app.container.read(onboardingDoneProvider), isTrue);
    final period = (await app.io(app.diary.readPeriods)).single;
    expect((period.start, period.end), (Day(2026, 12, 8), Day(2026, 12, 8)));
    expect(await app.io(app.diary.readTrackingTopics), {
      TrackingTopic.migraine,
    });
    expect(await app.io(app.diary.readShowPredictions), isTrue);
    expectNoQuestions();

    // Opens without a question, the file on disk is encrypted all the same.
    final head = phone.database(0).readAsBytesSync().take(16);
    expect(String.fromCharCodes(head), isNot(startsWith('SQLite format 3')));
    final again = await app.restart();
    await app.expectScreen(TodayScreen);
    expect(again.container.read(sessionProvider), isA<SessionOpen>());
  });

  testWidgets('the shortest way writes nothing about the user', (tester) async {
    final app = await WelcomeApp.start(tester, phone);
    await app.next(tr.welcomeStart);
    await app.next(tr.continueAction);
    await app.next(tr.welcomeLastPeriodUnknown);
    await app.next(tr.notNow);
    await app.expectScreen(TodayScreen);
    expect(app.taps, 4);
    expect(await app.io(app.diary.readPeriods), isEmpty);
    expect(await app.io(app.diary.readTrackingTopics) ?? {}, isEmpty);
    expectNoQuestions();
  });

  testWidgets('with a PIN and predictions off', (tester) async {
    final app = await WelcomeApp.start(tester, phone);
    await app.next(tr.welcomeStart);
    await app.press(tr.topicPcos);
    await app.next(tr.continueAction);
    await app.press('8');
    await app.tap(switchOf(tr.showPredictions));
    await app.next(tr.continueAction);
    await app.next(tr.pinCreate);
    await tapDigits(tester, ownPin);
    await app.next(tr.continueAction);
    await tapDigits(tester, ownPin);
    await app.next(tr.continueAction);

    await app.expectScreen(TodayScreen);
    await app.expectStored('done');
    expect(await app.io(app.diary.readShowPredictions), isFalse);
    expectNoQuestions();

    final again = await app.restart();
    await app.expectScreen(LockScreen);
    final session = again.container.read(sessionControllerProvider.notifier);
    await app.io(() => session.unlockWithPin(pin(ownPin)));
    await again.settle();
    await app.expectScreen(TodayScreen);
    expect(await again.io(again.diary.readPeriods), hasLength(1));
  });

  testWidgets('back and forward keeps the answers, and changes them', (
    tester,
  ) async {
    final app = await WelcomeApp.start(tester, phone);
    await app.next(tr.welcomeStart);
    await app.press(tr.topicPcos);
    await app.next(tr.continueAction);
    await app.press('8');
    await app.next(tr.continueAction);
    expect(app.path, '/welcome/lock');

    for (final (path, step) in [
      ('/welcome/last-period', 'lastPeriod'),
      ('/welcome/topics', 'topics'),
      ('/welcome', 'intro'),
    ]) {
      await app.leave(backButton);
      expect(app.path, path);
      await app.expectStored(step);
    }

    await app.next(tr.welcomeStart);
    await app.press(tr.topicPcos);
    await app.press(tr.topicMigraine);
    await app.next(tr.continueAction);
    await app.press('9');
    await app.next(tr.continueAction);
    expect(await app.io(app.diary.readTrackingTopics), {
      TrackingTopic.migraine,
    });
    expect(
      (await app.io(app.diary.readPeriods)).single.start,
      Day(2026, 12, 9),
    );

    // Not remembering it after all takes it out again.
    await app.leave(backButton);
    await app.next(tr.welcomeLastPeriodUnknown);
    expect(await app.io(app.diary.readPeriods), isEmpty);
  });

  testWidgets('closed at every step, it goes on there', (tester) async {
    var app = await WelcomeApp.start(tester, phone);
    app = await app.restart();
    expect(app.path, '/welcome');

    await app.next(tr.welcomeStart);
    await app.press(tr.topicMigraine);
    // Not stored yet, so not kept.
    app = await app.restart();
    expect(app.path, '/welcome/topics');
    await app.press(tr.topicMigraine);
    await app.next(tr.continueAction);

    app = await app.restart();
    expect(app.path, '/welcome/last-period');
    expect(await app.io(app.diary.readTrackingTopics), {
      TrackingTopic.migraine,
    });
    await app.press('8');
    await app.next(tr.continueAction);

    app = await app.restart();
    expect(app.path, '/welcome/lock');
    expect(await app.io(app.diary.readPeriods), hasLength(1));

    // Back works although no step lies below.
    await app.leave(backButton);
    expect(app.path, '/welcome/last-period');
    await app.expectStored('lastPeriod');
    await app.leave(backButton);
    expect(app.path, '/welcome/topics');
    await app.next(tr.continueAction);
    // The day entered before is still chosen.
    await app.next(tr.continueAction);
    await app.next(tr.notNow);
    await app.expectScreen(TodayScreen);
    expect(await app.io(app.diary.readPeriods), hasLength(1));
  });

  testWidgets('closed between the diary and the step, it asks again', (
    tester,
  ) async {
    var app = await WelcomeApp.start(tester, phone);
    await app.next(tr.welcomeStart);
    await app.io(() => app.diary.chooseWelcomeTopics({TrackingTopic.migraine}));
    app = await app.restart();
    expect(app.path, '/welcome/topics');
    await app.next(tr.continueAction);
    expect(await app.io(app.diary.readTrackingTopics), {
      TrackingTopic.migraine,
    });

    await app.io(() => app.diary.addPeriod(Day(2026, 12, 8), Day(2026, 12, 8)));
    app = await app.restart();
    expect(app.path, '/welcome/last-period');
    await app.press('9');
    await app.next(tr.continueAction);
    final period = (await app.io(app.diary.readPeriods)).single;
    expect(period.start, Day(2026, 12, 9));
  });

  testWidgets('closed right after the PIN: lock, PIN, Today', (tester) async {
    var app = await WelcomeApp.start(tester, phone);
    await app.next(tr.welcomeStart);
    await app.next(tr.continueAction);
    await app.next(tr.welcomeLastPeriodUnknown);
    final session = app.container.read(sessionControllerProvider.notifier);
    await app.io(() => session.setPin(pin(ownPin)));
    await app.expectStored('lock');

    app = await app.restart();
    await app.expectScreen(LockScreen);
    await app.expectStored('done');
    final again = app.container.read(sessionControllerProvider.notifier);
    await app.io(() => again.unlockWithPin(pin(ownPin)));
    await app.settle();
    await app.expectScreen(TodayScreen);
  });

  testWidgets('the file lost, records there: no welcome', (tester) async {
    for (final write in <Future<void> Function(WelcomeApp)>[
      (app) => app.diary.addPeriod(today, today),
      (app) => app.diary.chooseWelcomeTopics({TrackingTopic.migraine}),
    ]) {
      phone = TestPhone();
      var app = await WelcomeApp.start(tester, phone);
      await app.io(() => write(app));
      final before = await app.io(() => dump(app.diary));
      File('${phone.root.path}/settings/onboarding').deleteSync();
      app = await app.restart();
      await app.expectScreen(TodayScreen);
      await app.expectStored('done');
      // Only the mark of the welcome is gone.
      before['settings']!.removeWhere((row) => row.contains('welcome'));
      await app.settle();
      expect(await app.io(() => dump(app.diary)), before);
    }
  });

  testWidgets('a damaged file: no welcome', (tester) async {
    Directory('${phone.root.path}/settings').createSync();
    for (final content in ['', 'unread', 'xyz', 'intro\n']) {
      File('${phone.root.path}/settings/onboarding').writeAsStringSync(content);
      final app = await WelcomeApp.start(tester, phone);
      await app.expectScreen(TodayScreen);
      await app.restart();
    }
  });

  testWidgets('the other diary starts like the first one, without a welcome', (
    tester,
  ) async {
    var app = await WelcomeApp.start(tester, phone);
    await app.next(tr.welcomeStart);
    await app.press(tr.topicMigraine);
    await app.next(tr.continueAction);
    await app.press('8');
    await app.next(tr.continueAction);
    await app.next(tr.pinCreate);
    for (var i = 0; i < 2; i++) {
      await tapDigits(tester, ownPin);
      await app.next(tr.continueAction);
    }
    final session = app.container.read(sessionControllerProvider.notifier);
    await app.io(() => session.setOtherPin(pin(otherPin)));

    for (final fileLost in [false, true]) {
      if (fileLost) {
        File('${phone.root.path}/settings/onboarding').deleteSync();
      }
      final seen = <List<Object>>[];
      for (final (digits, content) in [
        // What Today shows once the diary has been read. Before that it is
        // blank in both, and how long that takes depends on the machine.
        (ownPin, tr.todayCycleDay),
        (otherPin, tr.todayEmptyTitle),
      ]) {
        app = await app.restart();
        await app.expectScreen(LockScreen);
        final session = app.container.read(sessionControllerProvider.notifier);
        await app.io(() => session.unlockWithPin(pin(digits)));
        await app.settle();
        await app.expectScreen(TodayScreen);
        // A lost file is written again meanwhile.
        await app.expectStored('done');
        await app.until(
          () => find.text(content).evaluate().isNotEmpty,
          'the content of Today',
        );
        seen.add([
          app.path,
          stored(),
          find.byType(WelcomeScreen).evaluate().length,
          find.byType(TodayScreen).evaluate().length,
        ]);
      }
      expect(seen.first, ['/', 'done', 0, 1]);
      expect(seen.last, seen.first);
    }
  });

  testWidgets('the file on disk only ever holds the name of a step', (
    tester,
  ) async {
    final seen = <String>{};
    final app = await WelcomeApp.start(tester, phone);
    Future<void> look(String step) async {
      await app.expectStored(step);
      final files = Directory('${phone.root.path}/settings').listSync();
      expect(
        files.map((file) => file.path.split('/').last),
        // The session counts the diaries it made in the other one.
        unorderedEquals(['diaries_made', 'onboarding']),
      );
      seen.add(stored());
    }

    await look('intro');
    await app.next(tr.welcomeStart);
    await look('topics');
    await app.press(tr.topicMigraine);
    await app.next(tr.continueAction);
    await look('lastPeriod');
    await app.press('8');
    await app.tap(switchOf(tr.showPredictions));
    await app.next(tr.continueAction);
    await look('lock');
    await app.next(tr.notNow);
    await look('done');
    expect(seen, {'intro', 'topics', 'lastPeriod', 'lock', 'done'});
  });

  testWidgets('restoring opens its screen and leads back', (tester) async {
    final app = await WelcomeApp.start(tester, phone);
    await app.next(tr.screenRestore);
    expect(app.path, '/welcome/restore');
    await tester.binding.handlePopRoute();
    await app.settle();
    await app.expectScreen(WelcomeScreen);
    await app.expectStored(OnboardingProgress.intro.name);
  });

  /// Makes every write of the step fail, and with [all] also its removal.
  /// Gives back what ends that.
  void Function() blockWrites({bool all = false}) {
    final folder = '${phone.root.path}/settings';
    if (all) {
      Process.runSync('chmod', ['555', folder]);
      return () => Process.runSync('chmod', ['755', folder]);
    }
    final obstacle = Directory('$folder/onboarding.new')..createSync();
    return obstacle.deleteSync;
  }

  File stepFile() => File('${phone.root.path}/settings/onboarding');

  testWidgets(
    'an end that could not be stored does not touch the diary later',
    (tester) async {
      var app = await WelcomeApp.start(tester, phone);
      await app.next(tr.welcomeStart);
      await app.next(tr.continueAction);
      await app.next(tr.welcomeLastPeriodUnknown);
      final block = blockWrites();
      await app.next(tr.notNow);
      await app.expectScreen(TodayScreen);
      await app.settle();
      block();

      await app.io(
        () => app.diary.addPeriod(Day(2026, 11, 3), Day(2026, 11, 7)),
      );
      app = await app.restart();
      expect(app.path, '/');
      await app.expectScreen(TodayScreen);
      // Also if the old step is still there.
      stepFile().writeAsStringSync('lock');
      app = await app.restart();
      expect(app.path, '/');
      final period = (await app.io(app.diary.readPeriods)).single;
      expect((period.start, period.end), (Day(2026, 11, 3), Day(2026, 11, 7)));
    },
  );

  test('finishing says whether the next start can go on at a step', () async {
    for (final (block, stored, content) in [
      (null, true, 'done'),
      (false, true, null),
      (true, false, 'lock'),
    ]) {
      phone = TestPhone();
      final app = await phone.launch();
      final store = app.container.read(onboardingProvider.notifier);
      expect(await store.moveTo(OnboardingProgress.lock), isTrue);
      final unblock = block == null ? null : blockWrites(all: block);
      expect(await store.finish(), stored);
      unblock?.call();
      expect(
        stepFile().existsSync() ? stepFile().readAsStringSync() : null,
        content,
      );
      expect(app.container.read(onboardingProvider), OnboardingProgress.done);
    }
  });

  test('taking the PIN away does not bring it back', () async {
    final store = _WatchedStore(phone.store);
    final device = phone.device;
    final container = ProviderContainer(
      overrides: [
        sessionDeviceProvider.overrideWithValue(
          SessionDevice(
            openVault: () async => KeyVault.forTesting(
              store: store,
              crypto: await CountingCrypto.load(),
              kdf: fastKdf,
              known: testKnown,
            ),
            loadCrypto: device.loadCrypto,
            dataDirectory: device.dataDirectory,
            openDiary: device.openDiary,
            takeBackgroundTime: device.takeBackgroundTime,
          ),
        ),
        notificationChannelProvider.overrideWithValue(phone.notifications),
      ],
    );
    addTearDown(container.dispose);
    Future<void> until(bool Function() reached) async {
      while (!reached()) {
        await Future<void>.delayed(const Duration(milliseconds: 1));
      }
    }

    bool? done() => container.read(onboardingDoneProvider);
    container.listen(onboardingDoneProvider, (_, _) {});
    await until(() => done() == false);
    final session = container.read(sessionControllerProvider.notifier);
    final steps = container.read(onboardingProvider.notifier);
    await steps.moveTo(OnboardingProgress.lock);
    expect(await session.setPin(pin(ownPin)), isA<ChangeDone>());
    final unblock = blockWrites(all: true);
    addTearDown(unblock);
    expect(await steps.finish(), isFalse);
    unblock();
    expect(stored(), 'lock');

    // Locked while the vault writes: the session then starts again.
    final progress = <OnboardingProgress>[];
    container.listen(onboardingProvider, (_, next) => progress.add(next));
    final seen = <SessionState>[];
    container.listen(sessionProvider, (_, next) => seen.add(next));
    store.onWrite = session.lock;
    expect(await session.removePin(pin(ownPin)), isA<ChangeDone>());
    await until(() => container.read(sessionProvider) is SessionOpen);
    expect(seen, contains(isA<SessionStarting>()));
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(progress, isEmpty);
    expect(container.read(onboardingProvider), OnboardingProgress.done);
    expect(done(), isTrue);
  });

  testWidgets('random: after its end the welcome never changes a diary', (
    tester,
  ) async {
    final random = Random(1515);
    final contents = [
      for (final step in OnboardingProgress.values)
        if (step.isStep) step.name,
      null,
      'rubbish',
    ];
    for (var run = 0; run < 6; run++) {
      phone = TestPhone();
      var app = await WelcomeApp.start(tester, phone);
      await app.next(tr.welcomeStart);
      if (random.nextBool()) await app.press(tr.topicMigraine);
      await app.next(tr.continueAction);
      // The hardest one: all there is looks like an answer to the welcome.
      final alike = run == 1;
      if (!alike && random.nextBool()) {
        await app.press('${1 + random.nextInt(22)}');
        await app.next(tr.continueAction);
      } else {
        await app.next(tr.welcomeLastPeriodUnknown);
      }
      // Every way to the end, with and without a failing write.
      final withPin = run.isEven;
      final block = run % 3 == 0 ? null : blockWrites(all: run % 3 == 1);
      if (withPin) {
        await app.next(tr.pinCreate);
        for (var i = 0; i < 2; i++) {
          await tapDigits(tester, ownPin);
          await app.next(tr.continueAction);
        }
      } else {
        await app.next(tr.notNow);
      }
      await app.expectScreen(TodayScreen);
      await app.settle();
      block?.call();

      // A period of one day looks just like the one of the welcome.
      final day = Day(2026, 1 + random.nextInt(10), 1 + random.nextInt(28));
      await app.io(
        () => app.diary.addPeriod(
          day,
          day.addDays(alike ? 0 : random.nextInt(2) * 4),
        ),
      );
      if (!alike && random.nextBool()) {
        await app.io(() => app.diary.saveDayLog(DayLog(day: day, pain: 2)));
      }
      final before = await app.io(() => dump(app.diary));

      for (final content in contents) {
        if (content != null) {
          stepFile().writeAsStringSync(content);
        } else if (stepFile().existsSync()) {
          stepFile().deleteSync();
        }
        app = await app.restart();
        if (withPin) {
          await app.expectScreen(LockScreen);
          final session = app.container.read(
            sessionControllerProvider.notifier,
          );
          await app.io(() => session.unlockWithPin(pin(ownPin)));
          await app.settle();
        }
        // Whatever of the welcome can be reached is pressed.
        for (final text in [
          tr.welcomeStart,
          tr.topicPcos,
          tr.continueAction,
          tr.welcomeLastPeriodUnknown,
        ]) {
          if (find.text(text).evaluate().isEmpty) continue;
          await app.press(text);
          await app.settle();
        }
        if (backButton.evaluate().isNotEmpty) {
          await app.tap(backButton);
          await app.settle();
          if (find.text(tr.welcomeLastPeriodUnknown).evaluate().isNotEmpty) {
            await app.press(tr.welcomeLastPeriodUnknown);
            await app.settle();
          }
        }
        expect(await app.io(() => dump(app.diary)), before, reason: '$content');
        expect(app.path, '/', reason: '$content');
      }
    }
  });
}

/// Tells when the vault record is about to be written.
class _WatchedStore implements SecureStore {
  _WatchedStore(this._store);

  final FakeStore _store;
  void Function()? onWrite;

  @override
  Future<void> write(String item, Uint8List bytes) {
    if (item == StoreItem.vault) {
      onWrite?.call();
      onWrite = null;
    }
    return _store.write(item, bytes);
  }

  @override
  Future<Uint8List?> read(String item) => _store.read(item);

  @override
  Future<void> delete(String item) => _store.delete(item);

  @override
  Future<bool> hasInstallMarker() => _store.hasInstallMarker();

  @override
  Future<void> writeInstallMarker() => _store.writeInstallMarker();

  @override
  Future<Duration> uptime() => _store.uptime();

  @override
  Future<BiometricState> biometricState() => _store.biometricState();

  @override
  Future<BiometricOutcome> writeBiometric(
    Uint8List bytes,
    BiometricPromptText text,
  ) => _store.writeBiometric(bytes, text);

  @override
  Future<BiometricRead> readBiometric(BiometricPromptText text) =>
      _store.readBiometric(text);

  @override
  Future<void> deleteBiometric() => _store.deleteBiometric();
}
