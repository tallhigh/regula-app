import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/features/lock/lock_screen.dart';
import 'package:regula/services/session/session.dart';
import 'package:regula/ui/components/pin_pad.dart';

import '../../services/key_vault/support.dart';
import '../../services/session/support.dart';
import '../onboarding/support.dart';
import 'support.dart';

const _wrong = '905173';

int dotsOn(WidgetTester tester) => tester
    .widgetList(
      find.descendant(
        of: find.byType(PinDots),
        matching: find.byType(Container),
      ),
    )
    .length;

void main() {
  Finder useFace() =>
      find.bySemanticsLabel(tr.lockUseBiometrics(tr.biometrics));

  testWidgets(
    'dots show only what was entered, 4 digits bring the confirm key',
    (tester) async {
      tester.platformDispatcher.localesTestValue = const [Locale('tr', 'TR')];
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);
      await pumpScripted(tester, ScriptedSession(open: false));
      expect(dotsOn(tester), 0);
      for (var count = 1; count <= 8; count++) {
        await tapDigits(tester, '7');
        expect(dotsOn(tester), count);
        expect(confirmKey, count < 4 ? findsNothing : findsOneWidget);
        expect(useFace(), count < 4 ? findsOneWidget : findsNothing);
      }
      await tapDigits(tester, '7');
      expect(dotsOn(tester), 8, reason: 'no ninth digit');
      for (var i = 0; i < 5; i++) {
        await tester.tap(find.bySemanticsLabel(tr.pinDeleteDigit));
        await tester.pump();
      }
      expect(useFace(), findsOneWidget);
    },
  );

  testWidgets('the screen reader hears a count, and digits are keyboard keys', (
    tester,
  ) async {
    tester.platformDispatcher.localesTestValue = const [Locale('tr', 'TR')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    final handle = tester.ensureSemantics();
    await pumpScripted(tester, ScriptedSession(open: false));
    await tapDigits(tester, '83');
    final dots = tester.getSemantics(find.byType(PinDots));
    expect(dots.label, '2 rakam girildi');
    expect(dots.value, isEmpty);
    final key = tester.getSemantics(find.bySemanticsLabel('8'));
    expect(key.flagsCollection.isKeyboardKey, isTrue);
    expect(find.bySemanticsLabel(tr.appTitle), findsOneWidget);
    handle.dispose();
  });

  testWidgets('both PINs: the same texts, vibrations and work', (tester) async {
    final app = await startWithTwoPins(tester);
    final felt = recordHaptics(tester);
    final seen = <String, Object>{};
    for (final digits in [ownPin, otherPin]) {
      felt.clear();
      final before = app.phone.crypto.stretches;
      final writes = app.phone.store.writes.length;
      final texts = <List<String>>[];
      await app.enterWrong(_wrong);
      texts.add(textsOn(tester));
      await app.enter(digits);
      texts.add(textsOn(tester));
      await app.until(
        () => find.byType(LockScreen).evaluate().isEmpty,
        'the diary',
      );
      seen[digits] = [
        texts.map((t) => t.join('|')).join('\n'),
        felt.length,
        app.phone.crypto.stretches - before,
        app.phone.store.writes.length - writes,
      ];
      expect(texts.first, contains(tr.lockWrongPin));
      expect(texts.last, contains(tr.lockChecking));
      expect(felt, hasLength(1));
      await app.lockNow();
    }
    expect(seen[otherPin], seen[ownPin]);
  });

  testWidgets('a diary that cannot be opened looks the same for both PINs', (
    tester,
  ) async {
    final app = await startWithTwoPins(tester);
    final felt = recordHaptics(tester);
    for (final slot in [0, 1]) {
      app.phone.database(slot).deleteSync();
    }
    final seen = <String, List<Object?>>{};
    for (final digits in [ownPin, otherPin]) {
      felt.clear();
      await app.enter(digits);
      await app.until(
        () => find.text(tr.lockOpenFailed).evaluate().isNotEmpty,
        'the error',
      );
      seen[digits] = [...textsOn(tester), ...felt];
    }
    expect(seen[otherPin], seen[ownPin]);
  });

  testWidgets('the waiting time outlives the app', (tester) async {
    var app = await startWithTwoPins(tester);
    final clock = app.phone.store;
    // Setting the second PIN counted as a try. The right PIN clears the count.
    await app.unlock(ownPin);
    await app.lockNow();
    for (var i = 0; i < 4; i++) {
      await app.enterWrong(_wrong);
      expect(find.text(tr.pinWaitTitle), findsNothing);
      // The message of this try, not of the one before.
      await tapDigits(tester, '1');
      await tester.tap(find.bySemanticsLabel(tr.pinDeleteDigit));
      await tester.pump();
    }
    await app.enter(_wrong);
    await app.until(
      () => find.text(tr.pinWaitTitle).evaluate().isNotEmpty,
      'the wait',
    );
    expect(find.textContaining('0:'), findsOneWidget);
    expect(tester.widget<PinPad>(find.byType(PinPad)).onDigit, isNull);

    app = await app.restart();
    await app.until(
      () => find.text('0:30').evaluate().isNotEmpty,
      'the whole wait after a restart',
    );
    clock.clock += const Duration(seconds: 12);
    app = await app.restart();
    await app.until(() => find.text('0:18').evaluate().isNotEmpty, '18 s left');
    expect(tester.widget<PinPad>(find.byType(PinPad)).onDigit, isNull);

    clock.clock += const Duration(seconds: 18);
    app = await app.restart();
    expect(find.text(tr.pinWaitTitle), findsNothing);
    await app.unlock(otherPin);
  });

  testWidgets('the countdown runs and asks the vault at its end', (
    tester,
  ) async {
    tester.platformDispatcher.localesTestValue = const [Locale('tr', 'TR')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    final session = ScriptedSession(open: false)
      ..left = const Duration(seconds: 62);
    await pumpScripted(tester, session);
    expect(find.text('1:02'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    expect(find.text('0:59'), findsOneWidget);
    session.left = const Duration(seconds: 5);
    await tester.pump(const Duration(seconds: 59));
    await tester.pump();
    expect(find.text('0:05'), findsOneWidget, reason: 'the vault decides');
    session.left = Duration.zero;
    await tester.pump(const Duration(seconds: 5));
    await tester.pump();
    expect(find.text(tr.lockEnterPin), findsOneWidget);
  });

  group('biometrics', () {
    testWidgets('open by themselves', (tester) async {
      var app = await startWithTwoPins(tester);
      await app.unlock(ownPin);
      final outcome = await app.io(
        () => app.container
            .read(privacyControlsProvider)
            .enableBiometrics(promptText),
      );
      expect(outcome, BiometricOutcome.done);
      app = await app.restart();
      await app.until(
        () => app.container.read(sessionProvider) is SessionOpen,
        'open',
      );

      // Locked in the background, asked after the return.
      await lifecycle(tester, [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
      ]);
      await app.settle();
      expect(app.container.read(sessionProvider), isA<SessionLocked>());
      await lifecycle(tester, [
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]);
      await app.until(
        () => app.container.read(sessionProvider) is SessionOpen,
        'open again',
      );
    });

    /// The first diary is open, face or finger is on, locked on leaving.
    Future<WelcomeApp> startWithFace(WidgetTester tester) async {
      final app = await startWithTwoPins(tester);
      await app.unlock(ownPin);
      final outcome = await app.io(
        () => app.container
            .read(privacyControlsProvider)
            .enableBiometrics(promptText),
      );
      expect(outcome, BiometricOutcome.done);
      return app;
    }

    testWidgets('wait for the decision to lock after a return', (tester) async {
      final app = await startWithFace(tester);
      final away = Completer<Duration?>();
      app.phone.askAway = () => away.future;
      await lifecycle(tester, [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]);
      await app.settle();
      // Asked now, the coming decision would throw the answer away.
      expect(app.container.read(sessionProvider), isA<SessionLocked>());
      away.complete(const Duration(hours: 1));
      await app.until(
        () => app.container.read(sessionProvider) is SessionOpen,
        'open',
      );
    });

    testWidgets('an unlocking before that decision is broken off', (
      tester,
    ) async {
      final app = await startWithFace(tester);
      await app.lockNow();
      await app.settle();
      if (app.container.read(sessionProvider) is SessionOpen) {
        await app.lockNow();
      }
      final controls = app.container.read(lockControlsProvider);
      final attempt = controls.unlockWithBiometrics(promptText);
      controls.lock();
      expect(await app.io(() => attempt), isA<UnlockInterrupted>());
    });

    testWidgets('are not asked by themselves after locking by hand', (
      tester,
    ) async {
      final app = await startWithFace(tester);
      await app.tap(find.bySemanticsLabel(tr.lockDiary));
      await app.expectScreen(LockScreen);
      await app.until(() => useFace().evaluate().isNotEmpty, 'the face key');
      for (var i = 0; i < 5; i++) {
        await app.settle();
      }
      expect(app.container.read(sessionProvider), isA<SessionLocked>());
      await app.tap(useFace());
      await app.until(
        () => app.container.read(sessionProvider) is SessionOpen,
        'open by the key',
      );

      // By hand again. Leaving and coming back asks as always.
      await app.tap(find.bySemanticsLabel(tr.lockDiary));
      await app.expectScreen(LockScreen);
      await app.settle();
      expect(app.container.read(sessionProvider), isA<SessionLocked>());
      await lifecycle(tester, [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]);
      await app.until(
        () => app.container.read(sessionProvider) is SessionOpen,
        'open after the return',
      );
    });

    testWidgets('cancelled: the PIN stays, asked again only after a return', (
      tester,
    ) async {
      tester.platformDispatcher.localesTestValue = const [Locale('tr', 'TR')];
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);
      final session = ScriptedSession(open: false);
      await pumpScripted(tester, session);
      expect(session.prompts, 1);
      expect(find.text(tr.lockEnterPin), findsOneWidget);
      expect(tester.widget<PinPad>(find.byType(PinPad)).onDigit, isNotNull);
      await lifecycle(tester, [
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]);
      await tester.pumpAndSettle();
      expect(session.prompts, 1, reason: 'the system window itself');
      await tester.tap(useFace());
      await tester.pumpAndSettle();
      expect(session.prompts, 2);
      await lifecycle(tester, [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
      ]);
      expect(session.prompts, 2, reason: 'never in the background');
      await lifecycle(tester, [
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]);
      await tester.pumpAndSettle();
      expect(session.prompts, 3);
    });

    testWidgets('off: no key and no question', (tester) async {
      tester.platformDispatcher.localesTestValue = const [Locale('tr', 'TR')];
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);
      final session = ScriptedSession(open: false)
        ..biometrics = BiometricState.available;
      await pumpScripted(tester, session);
      expect(session.prompts, 0);
      expect(useFace(), findsNothing);
    });
  });

  group('second PIN', () {
    /// Goes through the setup and notes every text on the way.
    Future<List<List<String>>> setUpSecond(
      WelcomeApp app,
      List<String> tries,
    ) async {
      final seen = <List<String>>[];
      void note() => seen.add(textsOn(app.tester));
      await app.openSettings();
      await app.until(
        () => find.text(tr.settingOff).evaluate().isNotEmpty,
        'the row says off',
      );
      note();
      await app.press(tr.screenOtherPin);
      await app.until(
        () => find.text(tr.otherPinSet).evaluate().isNotEmpty,
        'the explanation',
      );
      note();
      await app.next(tr.otherPinSet);
      for (final digits in tries) {
        note();
        await app.enter(digits);
        await app.settle();
        note();
        await app.enter(digits);
        await app.until(
          () =>
              find.text(tr.pinNotUsable).evaluate().isNotEmpty ||
              find.text(tr.otherPinDone).evaluate().isNotEmpty,
          'the answer',
        );
        note();
      }
      await app.next(tr.done);
      await app.until(
        () => find.text(tr.settingOn).evaluate().isNotEmpty,
        'the row says on',
      );
      note();
      return seen;
    }

    testWidgets('the setup looks the same in both diaries', (tester) async {
      // First diary, no second PIN yet. Its own PIN is refused.
      final phone = TestPhone();
      await tester.runAsync(() async {
        final first = await phone.launch();
        await first.session.setPin(pin(ownPin));
        first.container.dispose();
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      final felt = recordHaptics(tester);
      final app = await WelcomeApp.start(tester, phone);
      await app.unlock(ownPin);
      final day = Day(2026, 12, 1);
      await app.io(() => app.diary.addPeriod(day, day));
      final inFirst = await setUpSecond(app, [ownPin, otherPin]);
      final feltInFirst = [...felt];
      felt.clear();
      final first = await app.io(() => dump(app.diary));

      // The second diary. The row says off, although there are two PINs.
      await app.lockNow();
      await app.unlock(otherPin);
      final files = {
        for (final slot in [0, 1])
          slot: File(phone.sealedKey(slot).path).readAsBytesSync(),
      };
      final inSecond = await setUpSecond(app, [otherPin, '518306']);
      expect(inSecond, inFirst);
      expect(felt, feltInFirst);
      for (final slot in [0, 1]) {
        expect(phone.sealedKey(slot).readAsBytesSync(), files[slot]);
      }

      // The first diary is untouched and says nothing about it.
      await app.lockNow();
      await app.enterWrong('518306');
      await app.unlock(ownPin);
      expect(await app.io(() => dump(app.diary)), first);
    });

    testWidgets('the PIN of the other diary is refused like the own one', (
      tester,
    ) async {
      final app = await startWithTwoPins(tester);
      await app.unlock(otherPin);
      final seen = await setUpSecond(app, [otherPin, ownPin, '518306']);
      // Row, explanation, then three texts for each try.
      expect(seen[7], seen[4]);
    });
  });

  testWidgets('without a PIN the lock button leads to the first one', (
    tester,
  ) async {
    final phone = TestPhone();
    await tester.runAsync(() async {
      final first = await phone.launch();
      first.container.dispose();
      File('${phone.root.path}/settings/onboarding')
        ..createSync(recursive: true)
        ..writeAsStringSync('done');
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    final app = await WelcomeApp.start(tester, phone);
    final controls = app.container.read(privacyControlsProvider);
    expect(await app.io(controls.hasPin), isFalse);
    await app.openSettings();
    await app.until(() => find.text(tr.pinSet).evaluate().isNotEmpty, 'no PIN');
    await app.tap(find.text(tr.tabToday).last);
    await app.tap(find.bySemanticsLabel(tr.lockDiary));
    await app.next(tr.pinCreate);
    for (var i = 0; i < 2; i++) {
      await app.enter(ownPin);
      await app.settle();
    }
    await app.next(tr.done);
    // The settings were already there and are read again.
    await app.openSettings();
    await app.settle();
    expect(find.text(tr.pinChange), findsOneWidget);
    await app.tap(find.text(tr.tabToday).last);
    await app.tap(find.bySemanticsLabel(tr.lockDiary));
    await app.expectScreen(LockScreen);
    await app.unlock(ownPin);
  });

  testWidgets('whether there is a PIN is the same in both diaries', (
    tester,
  ) async {
    final app = await startWithTwoPins(tester);
    for (final digits in [ownPin, otherPin]) {
      await app.unlock(digits);
      final controls = app.container.read(privacyControlsProvider);
      expect(await app.io(controls.hasPin), isTrue);
      await app.lockNow();
    }
  });

  testWidgets('changing the PIN asks for the old one', (tester) async {
    final app = await startWithTwoPins(tester);
    for (final (old, next) in [(ownPin, '619283'), (otherPin, '274950')]) {
      await app.unlock(old);
      await app.openSettings();
      await app.press(tr.pinChange);
      expect(find.text(tr.pinCurrent), findsOneWidget);
      await app.enter(_wrong);
      await app.settle();
      await app.enter(next);
      await app.settle();
      await app.enter(next);
      await app.until(
        () => find.text(tr.pinCurrentWrong).evaluate().isNotEmpty,
        'the refusal',
      );
      for (final digits in [old, next, next]) {
        await app.enter(digits);
        await app.settle();
      }
      await app.until(
        () => find.text(tr.pinChanged).evaluate().isNotEmpty,
        'the change',
      );
      await app.lockNow();
      await app.enterWrong(old);
      await app.unlock(next);
      await app.lockNow();
    }
  });
}
