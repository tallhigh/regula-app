import 'dart:async';

import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/reminder_schedule.dart';
import 'package:regula/features/onboarding/welcome_last_period_screen.dart';
import 'package:regula/features/onboarding/welcome_lock_screen.dart';
import 'package:regula/features/onboarding/welcome_screen.dart';
import 'package:regula/features/onboarding/welcome_topics_screen.dart';
import 'package:regula/services/onboarding/onboarding_store.dart';
import 'package:regula/services/session/session.dart';
import 'package:regula/ui/components/regula_button.dart';

import '../../services/session/support.dart' show dump;
import '../../support/golden.dart';
import '../../support/overflow.dart';
import 'support.dart';

const _steps = {
  OnboardingProgress.intro: WelcomeScreen,
  OnboardingProgress.topics: WelcomeTopicsScreen,
  OnboardingProgress.lastPeriod: WelcomeLastPeriodScreen,
  OnboardingProgress.lock: WelcomeLockScreen,
};

void main() {
  setUpAll(loadAppFonts);

  bool enabled(WidgetTester tester, String label) =>
      tester
          .widget<RegulaButton>(find.widgetWithText(RegulaButton, label))
          .onPressed !=
      null;

  Future<void> press(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text));
    await tester.pumpAndSettle();
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  Future<void> toggle(WidgetTester tester, String title) async {
    await tester.tap(switchOf(title));
    await tester.pumpAndSettle();
  }

  void useScreen(
    WidgetTester tester, {
    Size size = goldenSize,
    double scale = 1,
    Locale locale = const Locale('tr', 'TR'),
  }) {
    useGoldenDevice(tester, brightness: Brightness.light, locale: locale);
    tester.view.physicalSize = size * goldenPixelRatio;
    tester.platformDispatcher.textScaleFactorTestValue = scale;
  }

  group('last period', () {
    testWidgets('no future day, before and after midnight', (tester) async {
      useScreen(tester);
      var now = LocalMoment(Day(2026, 12, 22), const ClockTime(23, 59));
      final app = await pumpStep(
        tester,
        OnboardingProgress.lastPeriod,
        clock: () => now,
      );
      expect(enabled(tester, tr.continueAction), isFalse);
      await press(tester, '23');
      expect(enabled(tester, tr.continueAction), isFalse);

      now = LocalMoment(Day(2026, 12, 23), const ClockTime(0, 0));
      tester.binding
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      await press(tester, '24');
      expect(enabled(tester, tr.continueAction), isFalse);
      await press(tester, '23');
      await press(tester, tr.continueAction);
      expect((await app.diary.readPeriods()).single.start, now.day);
    });

    testWidgets('a future day is switched off in the calendar', (tester) async {
      useScreen(tester);
      await pumpStep(tester, OnboardingProgress.lastPeriod);
      InkWell cell(String day) => tester.widget(
        find.ancestor(of: find.text(day), matching: find.byType(InkWell)).first,
      );
      expect(cell('22').onTap, isNotNull);
      for (var day = 23; day <= 31; day++) {
        expect(cell('$day').onTap, isNull, reason: '$day');
      }
      await press(tester, '23');
      expect(
        tester
            .getSemantics(find.bySemanticsLabel('23 Ara 2026'))
            .flagsCollection
            .isSelected
            .name,
        'isFalse',
      );
    });

    testWidgets('a clock set back does not let a future day through', (
      tester,
    ) async {
      useScreen(tester);
      var day = Day(2026, 12, 22);
      final app = await pumpStep(
        tester,
        OnboardingProgress.lastPeriod,
        clock: () => LocalMoment(day, const ClockTime(9, 0)),
      );
      await press(tester, '22');
      day = Day(2026, 12, 21);
      await toggle(tester, tr.showPredictions);
      expect(enabled(tester, tr.continueAction), isFalse);
      expect(await app.diary.readPeriods(), isEmpty);
    });

    testWidgets('not remembering it still keeps the switch', (tester) async {
      useScreen(tester);
      final app = await pumpStep(tester, OnboardingProgress.lastPeriod);
      await toggle(tester, tr.showPredictions);
      await press(tester, tr.welcomeLastPeriodUnknown);
      expect(await app.diary.readShowPredictions(), isFalse);
      expect(await app.diary.readPeriods(), isEmpty);
      expect(find.byType(WelcomeLockScreen), findsOneWidget);
    });
  });

  group('errors', () {
    testWidgets('a step that cannot be stored stays and says so', (
      tester,
    ) async {
      for (final step in _steps.keys.take(3)) {
        useScreen(tester);
        final app = await pumpStep(tester, step);
        app.store.broken = true;
        final button = switch (step) {
          OnboardingProgress.intro => tr.welcomeStart,
          OnboardingProgress.topics => tr.continueAction,
          _ => tr.welcomeLastPeriodUnknown,
        };
        await press(tester, button);
        expect(find.text(tr.saveFailed), findsOneWidget);
        expect(find.byType(_steps[step]!), findsOneWidget);
        app.store.broken = false;
        await press(tester, button);
        expect(find.byType(_steps[step]!), findsNothing);
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('a failing diary keeps the stored step', (tester) async {
      for (final step in [
        OnboardingProgress.topics,
        OnboardingProgress.lastPeriod,
      ]) {
        useScreen(tester);
        final app = await pumpStep(tester, step);
        await app.diary.customStatement(
          'CREATE TRIGGER full BEFORE INSERT ON settings '
          "BEGIN SELECT RAISE(ABORT, 'full'); END",
        );
        if (step == OnboardingProgress.topics) {
          await press(tester, tr.continueAction);
        } else {
          await toggle(tester, tr.showPredictions);
          await press(tester, tr.welcomeLastPeriodUnknown);
        }
        expect(find.text(tr.saveFailed), findsOneWidget);
        expect(app.store.moves, isEmpty);
        expect(app.store.state, step);
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('a diary that cannot be read offers another try', (
      tester,
    ) async {
      // The step before the one that is shown reads the diary again.
      for (final (shown, title) in [
        (OnboardingProgress.lastPeriod, tr.welcomeTopicsHeading),
        (OnboardingProgress.lock, tr.welcomeLastPeriodHeading),
      ]) {
        useScreen(tester);
        final app = await pumpStep(tester, shown);
        await app.diary.customStatement('ALTER TABLE settings RENAME TO away');
        await tester.tap(backButton);
        await tester.pumpAndSettle();
        expect(find.text(title), findsOneWidget);
        expect(find.text(tr.loadFailed), findsOneWidget);
        expect(enabled(tester, tr.continueAction), isFalse);
        await app.diary.customStatement('ALTER TABLE away RENAME TO settings');
        await press(tester, tr.tryAgain);
        expect(find.text(tr.loadFailed), findsNothing);
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('a diary in use ends the welcome and stays as it is', (
      tester,
    ) async {
      final day = Day(2026, 11, 3);
      for (final step in [
        OnboardingProgress.topics,
        OnboardingProgress.lastPeriod,
      ]) {
        useScreen(tester);
        // In use before the step opens.
        var app = await pumpStep(
          tester,
          step,
          prepare: (diary) => diary.addPeriod(day, day.addDays(4)),
        );
        expect(find.byType(_steps[step]!), findsNothing);
        expect(app.store.state, OnboardingProgress.done);
        await tester.pumpWidget(const SizedBox());

        // In use while the step is open.
        app = await pumpStep(tester, step);
        await app.diary.addPeriod(day, day.addDays(4));
        final before = await dump(app.diary);
        await press(
          tester,
          step == OnboardingProgress.topics
              ? tr.continueAction
              : tr.welcomeLastPeriodUnknown,
        );
        expect(app.store.state, OnboardingProgress.done);
        expect(find.byType(_steps[step]!), findsNothing);
        // Only the mark is gone.
        before['settings']!.clear();
        expect(await dump(app.diary), before);
        await tester.pumpWidget(const SizedBox());
      }
    });
  });

  testWidgets('two quick presses open one step', (tester) async {
    useScreen(tester);
    await pumpStep(tester, OnboardingProgress.intro);
    await tester.tap(find.text(tr.welcomeStart));
    await tester.tap(find.text(tr.welcomeStart));
    await tester.pumpAndSettle();
    await tester.tap(backButton);
    await tester.pumpAndSettle();
    expect(find.byType(WelcomeScreen), findsOneWidget);
  });

  group('PIN', () {
    Future<StepApp> open(
      WidgetTester tester, {
      void Function(StepSession session)? change,
      bool biometrics = false,
    }) async {
      useScreen(tester);
      final app = await pumpStep(
        tester,
        OnboardingProgress.lock,
        change: change,
      );
      if (biometrics) await toggle(tester, tr.biometrics);
      await press(tester, tr.pinCreate);
      return app;
    }

    Future<void> enter(WidgetTester tester, String digits) async {
      await tapDigits(tester, digits);
      await press(tester, tr.continueAction);
    }

    testWidgets('4 to 8 digits, the last one can be taken back', (
      tester,
    ) async {
      final app = await open(tester);
      await tapDigits(tester, '482');
      expect(enabled(tester, tr.continueAction), isFalse);
      await tapDigits(tester, '9153067');
      expect(find.bySemanticsLabel(tr.pinDigitsEntered(8)), findsOneWidget);
      await tester.tap(find.bySemanticsLabel(tr.pinDeleteDigit));
      await tester.pump();
      await press(tester, tr.continueAction);
      expect(find.text(tr.pinRepeat), findsOneWidget);
      await enter(tester, '4829153');
      expect(app.session.pins, ['4829153']);
      expect(app.store.state, OnboardingProgress.done);
      expect(app.session.prompts, 0);
    });

    testWidgets('a different repeat starts again and stores nothing', (
      tester,
    ) async {
      final app = await open(tester);
      await enter(tester, '482915');
      await enter(tester, '482916');
      expect(find.text(tr.pinMismatch), findsOneWidget);
      expect(find.text(tr.pinCreate), findsOneWidget);
      expect(find.bySemanticsLabel(tr.pinDigitsEntered(0)), findsOneWidget);
      // Shorter or longer does not match either.
      await enter(tester, '4829');
      await enter(tester, '48290');
      expect(find.text(tr.pinMismatch), findsOneWidget);
      expect(app.session.pins, isEmpty);
      expect(app.store.state, OnboardingProgress.lock);
    });

    testWidgets('an easy PIN is warned about, not refused', (tester) async {
      for (final easy in ['000000', '1234', '123456']) {
        final app = await open(tester);
        await enter(tester, easy);
        expect(find.text(tr.pinEasyTitle), findsOneWidget);
        await press(tester, tr.pinEasyChange);
        expect(find.bySemanticsLabel(tr.pinDigitsEntered(0)), findsOneWidget);
        await enter(tester, easy);
        await press(tester, tr.pinEasyKeep);
        await enter(tester, easy);
        expect(app.session.pins, [easy]);
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('two presses in one frame count once', (tester) async {
      final app = await open(tester);
      Future<void> twice(String text) async {
        await tester.tap(find.text(text));
        await tester.tap(find.text(text));
        await tester.pumpAndSettle();
      }

      await tapDigits(tester, '1');
      final delete = find.bySemanticsLabel(tr.pinDeleteDigit);
      await tester.tap(delete);
      await tester.tap(delete);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tapDigits(tester, '1234');
      await twice(tr.continueAction);
      await twice(tr.pinEasyKeep);
      await tapDigits(tester, '1234');
      await twice(tr.continueAction);
      expect(find.text(tr.pinMismatch), findsNothing);
      expect(app.session.pins, ['1234']);
    });

    testWidgets('no keyboard, no copying, no digit read aloud', (tester) async {
      await open(tester);
      await tapDigits(tester, '4829');
      expect(find.byType(EditableText), findsNothing);
      expect(find.byType(SelectionArea), findsNothing);
      expect(tester.testTextInput.isVisible, isFalse);
      expect(find.text('4829'), findsNothing);
      expect(find.bySemanticsLabel(tr.pinDigitsEntered(4)), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('4829')), findsNothing);
    });

    testWidgets('a PIN that could not be set is asked for again', (
      tester,
    ) async {
      final app = await open(
        tester,
        change: (session) =>
            session.answer = () async => throw PlatformException(code: 'x'),
      );
      await enter(tester, '482915');
      await enter(tester, '482915');
      expect(find.text(tr.saveFailed), findsOneWidget);
      expect(app.store.state, OnboardingProgress.lock);
      app.session.answer = () async => const ChangeDone();
      await enter(tester, '482915');
      await enter(tester, '482915');
      expect(app.store.state, OnboardingProgress.done);
    });

    testWidgets('no way back while the PIN is being set', (tester) async {
      final set = Completer<VaultChange>();
      final app = await open(
        tester,
        change: (session) => session.answer = () => set.future,
      );
      await enter(tester, '482915');
      await enter(tester, '482915');
      expect(find.text(tr.pinSaving), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text(tr.pinSaving), findsOneWidget);
      set.complete(const ChangeDone());
      await tester.pumpAndSettle();
      expect(app.store.state, OnboardingProgress.done);
    });

    testWidgets('back goes from the repeat to the start of the step', (
      tester,
    ) async {
      await open(tester);
      await enter(tester, '482915');
      await tester.tap(backButton);
      await tester.pumpAndSettle();
      expect(find.text(tr.pinCreate), findsOneWidget);
      expect(find.bySemanticsLabel(tr.pinDigitsEntered(0)), findsOneWidget);
      await tester.tap(backButton);
      await tester.pumpAndSettle();
      expect(find.text(tr.welcomeLockHeading), findsOneWidget);
    });

    testWidgets('face or finger is asked for after the PIN, if wanted', (
      tester,
    ) async {
      for (final outcome in BiometricOutcome.values) {
        final app = await open(
          tester,
          biometrics: true,
          change: (session) => session.outcome = outcome,
        );
        expect(app.session.prompts, 0);
        await enter(tester, '482915');
        await enter(tester, '482915');
        expect(app.session.prompts, 1);
        expect(app.session.pins, hasLength(1));
        if (outcome != BiometricOutcome.done &&
            outcome != BiometricOutcome.cancelled) {
          expect(find.text(tr.pinSetTitle), findsOneWidget);
          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();
          await press(tester, tr.continueAction);
        }
        expect(app.store.state, OnboardingProgress.done);
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('the row depends on the phone and on the PIN', (tester) async {
      useScreen(tester);
      await pumpStep(
        tester,
        OnboardingProgress.lock,
        change: (session) => session.biometrics = BiometricState.unavailable,
      );
      expect(find.text(tr.biometrics), findsNothing);
      await tester.pumpWidget(const SizedBox());

      await pumpStep(tester, OnboardingProgress.lock);
      // Tests run as Android.
      expect(find.text(tr.biometrics), findsOneWidget);
      expect(find.textContaining('Face ID'), findsNothing);
      await toggle(tester, tr.pin);
      expect(find.text(tr.biometrics), findsNothing);
      expect(enabled(tester, tr.pinCreate), isFalse);
      expect(enabled(tester, tr.notNow), isTrue);
    });
  });

  group('every step', () {
    for (final MapEntry(key: step, value: screen) in _steps.entries) {
      testWidgets('${step.name}: small phones and large text', (tester) async {
        for (final locale in const [Locale('tr'), Locale('en'), Locale('ar')]) {
          for (final scale in [1.0, 2.0]) {
            useScreen(
              tester,
              size: const Size(320, 568),
              scale: scale,
              locale: locale,
            );
            await pumpStep(tester, step);
            expect(find.byType(screen), findsOneWidget);
            expect(clippedTexts(tester), isEmpty);
            // The last button can be reached.
            final last = find.byType(RegulaButton).last;
            await tester.ensureVisible(last);
            await tester.pumpAndSettle();
            expect(tester.getRect(last).bottom, lessThanOrEqualTo(568));
            await tester.pumpWidget(const SizedBox());
          }
        }
      }, variant: TargetPlatformVariant.mobile());

      testWidgets('${step.name}: names and roles for the screen reader', (
        tester,
      ) async {
        useScreen(tester);
        await pumpStep(tester, step);
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        if (step != OnboardingProgress.lastPeriod) {
          await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
        }
        final headings = tester.semantics
            .simulatedAccessibilityTraversal()
            .where((node) => node.flagsCollection.isHeader);
        expect(headings, isNotEmpty);
        if (step != OnboardingProgress.intro) {
          expect(
            find.bySemanticsLabel(
              tr.welcomeStep(
                step.index - OnboardingProgress.intro.index + 1,
                4,
              ),
            ),
            findsOneWidget,
          );
          expect(
            tester
                .getSemantics(backButton)
                .getSemanticsData()
                .hasAction(SemanticsAction.tap),
            isTrue,
          );
        } else {
          expect(find.bySemanticsLabel(tr.welcomeDrawing), findsOneWidget);
        }
      });
    }
  });
}
