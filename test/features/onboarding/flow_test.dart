import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/app/onboarding.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/label_catalog.dart';
import 'package:regula/features/lock/lock_screen.dart';
import 'package:regula/features/onboarding/welcome_screen.dart';
import 'package:regula/features/today/today_screen.dart';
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
      final seen = <List<String>>[];
      for (final digits in [ownPin, otherPin]) {
        app = await app.restart();
        await app.expectScreen(LockScreen);
        final session = app.container.read(sessionControllerProvider.notifier);
        await app.io(() => session.unlockWithPin(pin(digits)));
        await app.settle();
        await app.expectScreen(TodayScreen);
        seen.add([
          app.path,
          stored(),
          for (final text in tester.widgetList<Text>(find.byType(Text)))
            '${text.data}',
        ]);
      }
      expect(seen.first, seen.last);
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
}
