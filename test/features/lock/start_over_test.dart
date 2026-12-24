import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/features/lock/waiting_screen.dart';
import 'package:regula/services/session/session.dart';

import '../onboarding/support.dart';
import 'support.dart';

const _damaged = UnlockFailed(SessionProblem.damaged);

void main() {
  Future<void> pump(WidgetTester tester, ScriptedSession session) async {
    tester.platformDispatcher.localesTestValue = const [Locale('tr', 'TR')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    await pumpScripted(tester, session);
  }

  Future<void> press(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text).last);
    await tester.tap(find.text(text).last);
    await tester.pumpAndSettle();
  }

  Future<void> enter(WidgetTester tester, String digits) async {
    await tapDigits(tester, digits);
    await tester.tap(confirmKey);
    await tester.pumpAndSettle();
  }

  group('on the lock screen', () {
    ScriptedSession locked([UnlockAttempt answer = _damaged]) =>
        ScriptedSession(open: false)
          ..biometrics = BiometricState.available
          ..unlock = answer;

    /// To the question for the PIN.
    Future<void> confirm(WidgetTester tester) async {
      await enter(tester, '4829');
      await press(tester, tr.startOver);
      await press(tester, tr.startOverConfirm);
    }

    testWidgets('only a damaged diary offers it', (tester) async {
      for (final problem in SessionProblem.values) {
        await pump(tester, locked(UnlockFailed(problem)));
        await enter(tester, '4829');
        final offered = problem == SessionProblem.damaged;
        expect(
          find.text(tr.startOver),
          offered ? findsOneWidget : findsNothing,
          reason: '$problem',
        );
        expect(
          find.text(tr.lockOpenFailed),
          offered ? findsNothing : findsOneWidget,
        );
        await tester.pumpWidget(const SizedBox());
      }
      await pump(tester, locked(const UnlockWrongPin(Duration.zero)));
      await enter(tester, '4829');
      expect(find.text(tr.startOver), findsNothing);
    });

    testWidgets('a broken vault does not', (tester) async {
      await pump(tester, locked()..vaultBroken = true);
      await enter(tester, '4829');
      expect(find.text(tr.lockOpenFailed), findsOneWidget);
      expect(find.text(tr.startOver), findsNothing);
    });

    testWidgets('it takes a confirmation and then the PIN again', (
      tester,
    ) async {
      final session = locked();
      await pump(tester, session);
      await enter(tester, '4829');
      await press(tester, tr.startOver);
      expect(find.text(tr.startOverQuestionBody), findsOneWidget);
      await press(tester, tr.cancel);
      expect(session.startOvers, isEmpty);
      expect(find.text(tr.startOverTitle), findsOneWidget);

      await press(tester, tr.startOver);
      await press(tester, tr.startOverConfirm);
      expect(session.startOvers, isEmpty, reason: 'the PIN is missing');
      expect(find.text(tr.startOverEnterPin), findsOneWidget);
      await enter(tester, '7391');
      expect(session.startOvers, ['7391']);
      // Wrong. It can be entered again, with the same waiting time.
      expect(find.text(tr.lockWrongPin), findsOneWidget);
      session.fresh = const UnlockMustWait(Duration(seconds: 90));
      await enter(tester, '4829');
      expect(session.startOvers, ['7391', '4829']);
      expect(find.text('1:30'), findsOneWidget);
    });

    testWidgets('a face is not enough', (tester) async {
      final session = locked()..biometrics = BiometricState.enabled;
      await pump(tester, session);
      final face = find.bySemanticsLabel(tr.lockUseBiometrics(tr.biometrics));
      expect(face, findsOneWidget);
      await confirm(tester);
      expect(face, findsNothing);
      expect(session.prompts, 1, reason: 'only on arrival');
    });

    testWidgets('it can be left', (tester) async {
      await pump(tester, locked());
      await confirm(tester);
      await tester.tap(find.bySemanticsLabel(tr.back));
      await tester.pumpAndSettle();
      expect(find.text(tr.startOverTitle), findsOneWidget);
      await press(tester, tr.tryAgain);
      expect(find.text(tr.lockEnterPin), findsOneWidget);
      expect(find.text(tr.lockOpenFailed), findsNothing);
    });

    testWidgets('leaving the app takes the confirmation back', (tester) async {
      final session = locked();
      await pump(tester, session);
      await confirm(tester);
      await tapDigits(tester, '48');
      await lifecycle(tester, const [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]);
      await tester.pumpAndSettle();
      expect(find.text(tr.startOverEnterPin), findsNothing);
      expect(find.text(tr.startOverTitle), findsOneWidget);
      expect(session.startOvers, isEmpty);
    });

    testWidgets('it is not offered again after it failed', (tester) async {
      for (final problem in [SessionProblem.damaged, SessionProblem.storage]) {
        final session = locked()..fresh = UnlockFailed(problem);
        await pump(tester, session);
        await confirm(tester);
        await enter(tester, '4829');
        expect(find.text(tr.lockOpenFailed), findsOneWidget);
        expect(find.text(tr.startOver), findsNothing);
        await tester.pumpWidget(const SizedBox());
      }
    });
  });

  group('without a lock screen', () {
    ScriptedSession failed(SessionProblem problem) =>
        ScriptedSession(open: false)..first = SessionFailed(problem);

    testWidgets('only a damaged diary offers it', (tester) async {
      for (final problem in SessionProblem.values) {
        await pump(tester, failed(problem));
        expect(find.byType(WaitingScreen), findsOneWidget);
        expect(
          find.text(tr.startOver),
          problem == SessionProblem.damaged ? findsOneWidget : findsNothing,
          reason: '$problem',
        );
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('a broken vault can only be tried again', (tester) async {
      final session = failed(SessionProblem.damaged)..vaultBroken = true;
      await pump(tester, session);
      expect(find.text(tr.startOver), findsNothing);
      expect(find.text(tr.startOverBody), findsNothing);
      await press(tester, tr.tryAgain);
      expect(session.retries, 1);
    });

    testWidgets('it is called without a PIN, after the confirmation', (
      tester,
    ) async {
      final session = failed(SessionProblem.damaged)
        ..fresh = const UnlockDone();
      await pump(tester, session);
      await press(tester, tr.startOver);
      expect(session.startOvers, isEmpty);
      await press(tester, tr.cancel);
      expect(session.startOvers, isEmpty);
      await press(tester, tr.startOver);
      await press(tester, tr.startOverConfirm);
      expect(session.startOvers, [null]);
      expect(session.retries, 0);
    });

    testWidgets('with a PIN it leads to the lock screen', (tester) async {
      final session = failed(SessionProblem.damaged)
        ..fresh = const UnlockInterrupted();
      await pump(tester, session);
      await press(tester, tr.startOver);
      await press(tester, tr.startOverConfirm);
      expect(session.startOvers, [null]);
      expect(session.retries, 1);
    });

    testWidgets('another problem afterwards leaves only the next try', (
      tester,
    ) async {
      final session = failed(SessionProblem.damaged)
        ..fresh = const UnlockFailed(SessionProblem.storage);
      await pump(tester, session);
      await press(tester, tr.startOver);
      await press(tester, tr.startOverConfirm);
      session.become(const SessionFailed(SessionProblem.storage));
      await tester.pumpAndSettle();
      expect(find.text(tr.startOver), findsNothing);
      expect(find.text(tr.tryAgain), findsOneWidget);
    });
  });
}
