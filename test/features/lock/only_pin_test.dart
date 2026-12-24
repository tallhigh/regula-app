import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/features/lock/lock_screen.dart';
import 'package:regula/services/key_vault/key_vault.dart';
import 'package:regula/services/key_vault/secure_store.dart';
import 'package:regula/services/session/session.dart';
import 'package:regula/services/session/session_controller.dart';
import 'package:regula/ui/components/regula_switch.dart';

import '../../services/key_vault/support.dart';
import '../../services/session/support.dart';
import '../onboarding/support.dart';
import 'support.dart';

/// Tells about every step of the vault before and after it.
class WatchedStore implements SecureStore {
  WatchedStore(this.inner);

  final FakeStore inner;
  void Function(String step)? onStep;

  /// Said instead of the truth.
  BiometricState? says;

  /// Holds up turning biometrics off.
  Completer<void>? hold;

  Future<T> _step<T>(String name, Future<T> Function() action) async {
    onStep?.call('before $name');
    final result = await action();
    onStep?.call('after $name');
    return result;
  }

  @override
  Future<Uint8List?> read(String item) =>
      _step('read $item', () => inner.read(item));
  @override
  Future<void> write(String item, Uint8List bytes) =>
      _step('write $item', () => inner.write(item, bytes));
  @override
  Future<void> delete(String item) => inner.delete(item);
  @override
  Future<bool> hasInstallMarker() => inner.hasInstallMarker();
  @override
  Future<void> writeInstallMarker() => inner.writeInstallMarker();
  @override
  Future<Duration> uptime() => inner.uptime();
  @override
  Future<BiometricState> biometricState() => _step(
    'biometric state',
    () async => says ?? await inner.biometricState(),
  );
  @override
  Future<BiometricOutcome> writeBiometric(
    Uint8List bytes,
    BiometricPromptText text,
  ) => inner.writeBiometric(bytes, text);
  @override
  Future<BiometricRead> readBiometric(BiometricPromptText text) =>
      inner.readBiometric(text);
  @override
  Future<void> deleteBiometric() => _step('delete biometrics', () async {
    await hold?.future;
    await inner.deleteBiometric();
  });
}

class WatchedPhone extends TestPhone {
  WatchedPhone(super.phone) : super.sharing();

  late final watched = WatchedStore(store);

  @override
  SessionDevice get device {
    final device = super.device;
    return SessionDevice(
      openVault: () async => KeyVault.forTesting(
        store: watched,
        crypto: crypto = await RecordingCrypto.load(),
        kdf: fastKdf,
        known: testKnown,
      ),
      loadCrypto: device.loadCrypto,
      dataDirectory: device.dataDirectory,
      openDiary: device.openDiary,
      takeBackgroundTime: device.takeBackgroundTime,
    );
  }
}

const _leave = [
  AppLifecycleState.inactive,
  AppLifecycleState.hidden,
  AppLifecycleState.paused,
];
const _return = [
  AppLifecycleState.hidden,
  AppLifecycleState.inactive,
  AppLifecycleState.resumed,
];

/// The diary of [digits] is open and biometrics are on.
Future<(WelcomeApp, WatchedPhone)> _start(
  WidgetTester tester,
  String digits,
) async {
  final phone = WatchedPhone(TestPhone());
  await tester.runAsync(() async {
    final first = await phone.launch();
    await first.session.setPin(pin(ownPin));
    if (digits == otherPin) await first.session.setOtherPin(pin(otherPin));
    await first.session.enableBiometrics(promptText);
    first.container.dispose();
    await Future<void>.delayed(const Duration(milliseconds: 50));
  });
  phone.store.nextBiometric = BiometricOutcome.cancelled;
  final app = await WelcomeApp.start(tester, phone);
  await app.unlock(digits);
  phone.store.nextBiometric = null;
  return (app, phone);
}

Future<void> _toRepeat(WelcomeApp app, String digits) async {
  await app.openPrivacy();
  await app.press(tr.screenOtherPin);
  await app.next(tr.otherPinSet);
  await app.enter(digits);
  await app.settle();
}

Future<BiometricState> _state(WelcomeApp app) =>
    app.io(() => app.container.read(privacyControlsProvider).biometricState());

void main() {
  testWidgets('asking only for the PIN works the same in both diaries', (
    tester,
  ) async {
    final seen = <String, List<Object?>>{};
    for (final digits in [ownPin, otherPin]) {
      final (app, _) = await _start(tester, digits);
      final notes = seen[digits] = [];
      await app.openPrivacy();
      await app.settle();
      notes.add(settingsTexts(tester));
      await app.press(tr.screenOtherPin);
      await app.settle();
      notes
        ..add(settingsTexts(tester))
        ..add(find.byType(RegulaSwitch).evaluate().length);
      await app.next(tr.otherPinSet);
      await app.enter('518306');
      await app.settle();
      await app.enter('518306');
      await app.until(
        () => find.text(tr.otherPinDone).evaluate().isNotEmpty,
        'the end',
      );
      notes
        ..add(settingsTexts(tester))
        ..add(await _state(app));
      expect(notes.last, BiometricState.available, reason: digits);

      // The screen again, then the settings.
      await app.next(tr.done);
      await app.settle();
      notes.add(settingsTexts(tester));
      await app.press(tr.screenOtherPin);
      await app.settle();
      notes
        ..add(settingsTexts(tester))
        ..add(find.byType(RegulaSwitch).evaluate().length);
      expect(notes.last, 0);

      // The fake would open the first diary if it were asked.
      await lifecycle(tester, [..._leave, ..._return]);
      for (var i = 0; i < 5; i++) {
        await app.settle();
      }
      expect(app.container.read(sessionProvider), isA<SessionLocked>());
      expect(
        find.bySemanticsLabel(tr.lockUseBiometrics(tr.biometrics)),
        findsNothing,
      );
      notes.add(settingsTexts(tester));
      // Nothing is lost.
      await app.unlock(ownPin);
      await tester.pumpWidget(const SizedBox());
      await app.settle();
    }
    expect(seen[otherPin], seen[ownPin]);
  });

  testWidgets('the record goes whatever the phone says about biometrics', (
    tester,
  ) async {
    for (final (atFirst, atLast) in [
      (BiometricState.unavailable, BiometricState.unavailable),
      (BiometricState.available, BiometricState.available),
      (BiometricState.enabled, BiometricState.enabled),
      // Back again while the screen was open.
      (BiometricState.unavailable, BiometricState.enabled),
    ]) {
      final seen = <String, List<Object?>>{};
      for (final digits in [ownPin, otherPin]) {
        final where = '$atFirst $atLast $digits';
        final (app, phone) = await _start(tester, digits);
        final notes = seen[digits] = [];
        phone.watched.says = atFirst;
        await _toRepeat(app, '518306');
        phone.watched
          ..says = atLast
          ..onStep = notes.add;
        await app.enter('518306');
        await app.until(
          () => find.text(tr.otherPinDone).evaluate().isNotEmpty,
          'the end',
        );
        phone.watched.onStep = null;
        notes.add(settingsTexts(tester));
        expect(phone.store.biometricItem, isNull, reason: where);
        expect(
          find.text(tr.biometricsOff(tr.biometrics)),
          atLast == BiometricState.enabled ? findsOneWidget : findsNothing,
          reason: where,
        );

        // Biometrics work again. The fake would open the first diary.
        phone.watched.says = null;
        await lifecycle(tester, [..._leave, ..._return]);
        for (var i = 0; i < 5; i++) {
          await app.settle();
        }
        expect(app.container.read(sessionProvider), isA<SessionLocked>());
        expect(
          find.bySemanticsLabel(tr.lockUseBiometrics(tr.biometrics)),
          findsNothing,
        );
        notes.add(settingsTexts(tester));
        await tester.pumpWidget(const SizedBox());
        await app.settle();
      }
      expect(seen[otherPin], seen[ownPin], reason: '$atFirst $atLast');
    }
  });

  testWidgets('leaving at any step: never a second PIN with biometrics on', (
    tester,
  ) async {
    // One run without leaving counts the steps.
    final steps = <String>[];
    for (var at = -1; at < steps.length || at == -1; at++) {
      final (app, phone) = await _start(tester, ownPin);
      await _toRepeat(app, otherPin);
      var step = 0;
      phone.watched.onStep = (name) {
        if (at == -1) steps.add(name);
        if (step++ != at) return;
        for (final state in _leave) {
          tester.binding.handleAppLifecycleStateChanged(state);
        }
      };
      await app.enter(otherPin);
      await app.settle();
      if (at == -1) {
        await app.until(
          () => find.text(tr.otherPinDone).evaluate().isNotEmpty,
          'the end',
        );
        phone.watched.onStep = null;
        expect(steps, contains('before delete biometrics'));
        expect(steps, contains('before write vault'));
        continue;
      }
      for (var i = 0; i < 5; i++) {
        await app.settle();
      }
      phone.watched.onStep = null;
      final where = '${steps[at]} ($at)';
      final on = phone.store.biometricItem != null;
      phone.store.nextBiometric = BiometricOutcome.cancelled;
      await lifecycle(tester, _return);
      await app.settle();
      await app.expectScreen(LockScreen);
      final told = find.text(tr.pinChangeBroken).evaluate().isNotEmpty;
      await app.unlock(ownPin);
      final hasOther = await app.io(
        () => app.container.read(privacyControlsProvider).hasOtherPin(),
      );
      expect(hasOther && on, isFalse, reason: where);
      expect(told, !hasOther, reason: 'told, $where');
      // Said once.
      await app.lockNow();
      expect(find.text(tr.pinChangeBroken), findsNothing, reason: where);
      await tester.pumpWidget(const SizedBox());
      await app.settle();
    }
  });

  testWidgets('leaving during the derivation is told, the same for both', (
    tester,
  ) async {
    final seen = <String, List<String>>{};
    for (final digits in [ownPin, otherPin]) {
      final (app, phone) = await _start(tester, digits);
      await _toRepeat(app, '518306');
      phone.store.nextBiometric = BiometricOutcome.cancelled;
      phone.crypto.duringStretch = () {
        for (final state in _leave) {
          tester.binding.handleAppLifecycleStateChanged(state);
        }
      };
      await app.enter('518306');
      for (var i = 0; i < 5; i++) {
        await app.settle();
      }
      await lifecycle(tester, _return);
      await app.settle();
      expect(find.text(tr.pinChangeBroken), findsOneWidget);
      seen[digits] = settingsTexts(tester);
      await tester.pumpWidget(const SizedBox());
      await app.settle();
    }
    expect(seen[otherPin], seen[ownPin]);
  });

  testWidgets('back before biometrics are off: told, and no PIN', (
    tester,
  ) async {
    final (app, phone) = await _start(tester, ownPin);
    await _toRepeat(app, otherPin);
    final hold = phone.watched.hold = Completer<void>();
    phone.store.nextBiometric = BiometricOutcome.cancelled;
    await app.enter(otherPin);
    await lifecycle(tester, [..._leave, ..._return]);
    await app.expectScreen(LockScreen);
    expect(find.text(tr.pinChangeBroken), findsNothing);
    hold.complete();
    await app.until(
      () => find.text(tr.pinChangeBroken).evaluate().isNotEmpty,
      'told',
    );
    expect(phone.store.biometricItem, isNull);
    await app.unlock(ownPin);
    final controls = app.container.read(privacyControlsProvider);
    expect(await app.io(controls.hasOtherPin), isFalse);
  });

  /// The own PIN is refused as the second one while the app is away. It locks
  /// only after a minute.
  Future<(WelcomeApp, WatchedPhone)> refusedWhileAway(
    WidgetTester tester, {
    List<AppLifecycleState> states = _leave,
    Future<Duration?> Function()? askAway,
  }) async {
    final (app, phone) = await _start(tester, ownPin);
    phone.askAway = askAway;
    await app.io(
      () => app.container
          .read(lockTimeoutProvider.notifier)
          .select(LockTimeout.oneMinute),
    );
    await _toRepeat(app, ownPin);
    phone.store.nextBiometric = BiometricOutcome.cancelled;
    phone.crypto.duringStretch = () {
      for (final state in states) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
    };
    await app.enter(ownPin);
    for (var i = 0; i < 5; i++) {
      await app.settle();
    }
    return (app, phone);
  }

  testWidgets('refused while away and locked on the return: told', (
    tester,
  ) async {
    final (app, phone) = await refusedWhileAway(tester);
    phone.askAway = () async => const Duration(minutes: 2);
    expect(app.container.read(sessionProvider), isA<SessionOpen>());
    await lifecycle(tester, _return);
    await app.expectScreen(LockScreen);
    expect(find.text(tr.pinChangeBroken), findsOneWidget);
  });

  testWidgets('a refusal the user has seen is not told again', (tester) async {
    for (final (name, act) in <(String, Future<void> Function(WelcomeApp))>[
      ('nothing', (_) async {}),
      ('a digit', (_) => tapDigits(tester, '5')),
      (
        'a step',
        (app) async {
          await app.enter('518306');
          await app.settle();
          expect(find.text(tr.pinRepeat), findsOneWidget);
        },
      ),
    ]) {
      final (app, _) = await refusedWhileAway(tester);
      await lifecycle(tester, _return);
      await app.settle();
      expect(find.text(tr.pinNotUsable), findsOneWidget, reason: name);
      await act(app);
      await app.lockNow();
      expect(find.text(tr.pinChangeBroken), findsNothing, reason: name);
      await tester.pumpWidget(const SizedBox());
      await app.settle();
    }
  });

  testWidgets('a refusal before the decision to lock is told', (tester) async {
    final away = Completer<Duration?>();
    // Back again already, but the app is still covered.
    final (app, _) = await refusedWhileAway(
      tester,
      states: [..._leave, ..._return],
      askAway: () => away.future,
    );
    expect(app.container.read(sessionProvider), isA<SessionOpen>());
    away.complete(const Duration(minutes: 2));
    await app.expectScreen(LockScreen);
    expect(find.text(tr.pinChangeBroken), findsOneWidget);
  });

  testWidgets('a broken change of the app PIN is told, the old one stays', (
    tester,
  ) async {
    final seen = <String, List<String>>{};
    for (final digits in [ownPin, otherPin]) {
      final (app, phone) = await _start(tester, digits);
      await app.openPrivacy();
      await app.press(tr.screenAppLock);
      for (final step in [digits, '518306']) {
        await app.enter(step);
        await app.settle();
      }
      phone.store.nextBiometric = BiometricOutcome.cancelled;
      phone.crypto.duringStretch = () {
        for (final state in _leave) {
          tester.binding.handleAppLifecycleStateChanged(state);
        }
      };
      await app.enter('518306');
      for (var i = 0; i < 5; i++) {
        await app.settle();
      }
      await lifecycle(tester, _return);
      await app.settle();
      expect(find.text(tr.pinChangeBroken), findsOneWidget, reason: digits);
      seen[digits] = settingsTexts(tester);
      await app.unlock(digits);
      await tester.pumpWidget(const SizedBox());
      await app.settle();
    }
    expect(seen[otherPin], seen[ownPin]);
  });

  testWidgets('the face key leaves the waiting time alone', (tester) async {
    tester.platformDispatcher.localesTestValue = const [Locale('tr', 'TR')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    for (final (outcome, message) in [
      (BiometricOutcome.lockedOut, tr.lockBiometricsBusy(tr.biometrics)),
      (BiometricOutcome.unavailable, tr.lockBiometricsBusy(tr.biometrics)),
      (BiometricOutcome.invalidated, tr.lockBiometricsChanged),
    ]) {
      final session = ScriptedSession(open: false)
        ..left = const Duration(seconds: 90);
      await pumpScripted(tester, session);
      expect(find.text('1:30'), findsOneWidget);
      session.face = outcome;
      await tester.tap(
        find.bySemanticsLabel(tr.lockUseBiometrics(tr.biometrics)),
      );
      await tester.pump();
      await tester.pump();
      expect(find.text('1:30'), findsOneWidget, reason: '$outcome');
      expect(find.text(message), findsOneWidget);
      await tester.pump(const Duration(seconds: 2));
      expect(find.text('1:28'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    }
  });
}
