import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/services/session/session.dart';
import 'package:regula/ui/components/regula_switch.dart';

import '../onboarding/support.dart';
import 'support.dart';

void main() {
  Future<void> open(
    WidgetTester tester,
    ScriptedSession session,
    String row,
  ) async {
    tester.platformDispatcher.localesTestValue = const [Locale('tr', 'TR')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    await pumpScripted(tester, session);
    await tester.ensureVisible(find.text(row));
    await tester.tap(find.text(row));
    await tester.pumpAndSettle();
  }

  Future<void> press(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text));
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  Future<void> enter(WidgetTester tester, String digits) async {
    await tapDigits(tester, digits);
    await tester.tap(confirmKey);
    await tester.pumpAndSettle();
  }

  testWidgets('asking only for the PIN is suggested and can be refused', (
    tester,
  ) async {
    for (final keep in [false, true]) {
      final session = ScriptedSession(open: true);
      await open(tester, session, tr.screenOtherPin);
      final onlyPin = find.byType(RegulaSwitch);
      expect(tester.widget<RegulaSwitch>(onlyPin).value, isTrue);
      if (keep) {
        await tester.ensureVisible(onlyPin);
        await tester.tap(onlyPin);
        await tester.pumpAndSettle();
      }
      await press(tester, tr.otherPinSet);
      await enter(tester, '4829');
      expect(session.calls, isEmpty);
      await enter(tester, '4829');
      expect(session.calls, [('4829', null)]);
      expect(session.disabled, keep ? 0 : 1);
      expect(find.text(tr.otherPinDone), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('without biometrics there is no switch', (tester) async {
    final session = ScriptedSession(open: true)
      ..biometrics = BiometricState.available;
    await open(tester, session, tr.screenOtherPin);
    expect(find.byType(RegulaSwitch), findsNothing);
  });

  testWidgets('biometrics that stay on keep the PIN from being stored', (
    tester,
  ) async {
    final session = ScriptedSession(open: true)..failDisable = true;
    await open(tester, session, tr.screenOtherPin);
    await press(tester, tr.otherPinSet);
    await enter(tester, '4829');
    await enter(tester, '4829');
    expect(session.calls, isEmpty);
    expect(find.text(tr.otherPinDone), findsNothing);
    expect(
      find.text(tr.otherPinBiometricsFailed(tr.biometrics)),
      findsOneWidget,
    );
    expect(find.text(tr.biometricsOff(tr.biometrics)), findsNothing);
  });

  testWidgets('a refused PIN leaves biometrics off and says so', (
    tester,
  ) async {
    for (final change in const [
      ChangeNotAccepted(Duration.zero),
      ChangeMustWait(Duration(seconds: 90)),
    ]) {
      final session = ScriptedSession(open: true)..change = change;
      await open(tester, session, tr.screenOtherPin);
      await press(tester, tr.otherPinSet);
      await enter(tester, '4829');
      await enter(tester, '4829');
      expect(session.disabled, 1);
      expect(session.calls, hasLength(1));
      expect(find.text(tr.biometricsOff(tr.biometrics)), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('an existing second PIN is changed with the current PIN', (
    tester,
  ) async {
    final session = ScriptedSession(open: true)..other = true;
    await open(tester, session, tr.screenOtherPin);
    await press(tester, tr.otherPinChange);
    expect(find.text(tr.pinCurrent), findsOneWidget);
    for (final digits in ['7391', '4829', '4829']) {
      await enter(tester, digits);
    }
    expect(session.calls, [('4829', '7391')]);
  });

  testWidgets('the first PIN is set without asking for an old one', (
    tester,
  ) async {
    final session = ScriptedSession(open: true)..pinSet = false;
    await open(tester, session, tr.screenAppLock);
    expect(find.text(tr.pinForgottenTitle), findsOneWidget);
    await press(tester, tr.pinCreate);
    expect(find.text(tr.pinCurrent), findsNothing);
    await enter(tester, '4829');
    expect(find.text(tr.pinRepeat), findsOneWidget);
    session.pinSet = true;
    await enter(tester, '4829');
    expect(session.calls, [('4829', null)]);
    expect(find.text(tr.pinSetTitle), findsOneWidget);
    await press(tester, tr.done);
    expect(find.text(tr.settingOn), findsOneWidget, reason: 'the row');
  });

  testWidgets('with a PIN the old one is always asked for first', (
    tester,
  ) async {
    await open(tester, ScriptedSession(open: true), tr.screenAppLock);
    expect(find.text(tr.pinCurrent), findsOneWidget);
    expect(find.text(tr.pinCreate), findsNothing);
  });

  testWidgets('a second PIN says first that it needs the app PIN', (
    tester,
  ) async {
    final session = ScriptedSession(open: true)..pinSet = false;
    await open(tester, session, tr.screenOtherPin);
    expect(find.text(tr.otherPinNeedsPinTitle), findsOneWidget);
    expect(find.text(tr.otherPinSet), findsNothing);
    await press(tester, tr.pinSet);
    await press(tester, tr.pinCreate);
    await enter(tester, '4829');
    session.pinSet = true;
    await enter(tester, '4829');
    await press(tester, tr.done);
    expect(find.text(tr.otherPinNeedsPinTitle), findsNothing);
    expect(find.text(tr.otherPinSet), findsOneWidget);
  });

  testWidgets('easy PIN, different PINs and the way back', (tester) async {
    final session = ScriptedSession(open: true);
    await open(tester, session, tr.screenAppLock);
    await enter(tester, '7391');
    await enter(tester, '1111');
    expect(find.text(tr.pinEasyTitle), findsOneWidget);
    await press(tester, tr.pinEasyChange);
    await enter(tester, '4829');
    await enter(tester, '4820');
    expect(find.text(tr.pinMismatch), findsOneWidget);
    expect(session.calls, isEmpty);
    await enter(tester, '4829');
    for (final heading in [tr.pinNew, tr.pinCurrent]) {
      await tester.tap(find.bySemanticsLabel(tr.back));
      await tester.pumpAndSettle();
      expect(find.text(heading), findsOneWidget);
    }
    await tester.tap(find.bySemanticsLabel(tr.back));
    await tester.pumpAndSettle();
    expect(find.text(tr.screenOtherPin), findsOneWidget, reason: 'privacy');
  });

  testWidgets('the waiting time holds up a change too', (tester) async {
    final session = ScriptedSession(open: true)
      ..change = const ChangeMustWait(Duration(seconds: 90));
    await open(tester, session, tr.screenAppLock);
    for (final digits in ['7391', '4829', '4829']) {
      await enter(tester, digits);
    }
    expect(find.text('1:30'), findsOneWidget);
  });

  testWidgets('a vault that cannot be read', (tester) async {
    final session = ScriptedSession(open: true)..broken = true;
    await open(tester, session, tr.screenOtherPin);
    expect(find.text(tr.loadFailed), findsOneWidget);
    session.broken = false;
    await press(tester, tr.tryAgain);
    expect(find.text(tr.otherPinSet), findsOneWidget);
  });
}
