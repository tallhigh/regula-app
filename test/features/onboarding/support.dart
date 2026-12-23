import 'dart:typed_data';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/app/app.dart';
import 'package:regula/app/router.dart';
import 'package:regula/data/regula_database.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/reminder_schedule.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/services/notifications/notification_channel.dart';
import 'package:regula/services/notifications/reminders.dart';
import 'package:regula/services/onboarding/onboarding_store.dart';
import 'package:regula/services/session/session.dart';
import 'package:regula/services/session/session_controller.dart';
import 'package:regula/ui/components/regula_switch.dart';

import '../../services/session/support.dart';

/// The day of the design.
final today = Day(2026, 12, 22);

final tr = lookupAppLocalizations(const Locale('tr'));

/// Presses the back button of the step, not the arrow of the calendar.
final backButton = find.bySemanticsLabel(tr.back);

/// The switch of the setting called [title]. Only the switch itself reacts.
Finder switchOf(String title) => find.descendant(
  of: find
      .ancestor(of: find.text(title), matching: find.byType(MergeSemantics))
      .first,
  matching: find.byType(RegulaSwitch),
);

Future<void> tapDigits(WidgetTester tester, String digits) async {
  for (final digit in digits.split('')) {
    await tester.tap(find.text(digit));
    await tester.pump();
  }
}

/// The whole app on a [TestPhone]: the real session, vault, files and diary.
class WelcomeApp {
  WelcomeApp._(this.tester, this.phone, this.container, this._clock);

  static Future<WelcomeApp> start(
    WidgetTester tester,
    TestPhone phone, {
    LocalMoment Function()? clock,
  }) async {
    LocalMoment now() =>
        clock?.call() ?? LocalMoment(today, const ClockTime(9, 0));
    final container = ProviderContainer(
      overrides: [
        sessionDeviceProvider.overrideWithValue(phone.device),
        notificationChannelProvider.overrideWithValue(phone.notifications),
        localNowProvider.overrideWithValue(now),
      ],
    );
    final app = WelcomeApp._(tester, phone, container, clock);
    addTearDown(app._stop);
    await tester.runAsync(() async {
      container.read(sessionProvider);
      while (container.read(sessionProvider) is SessionStarting) {
        await Future<void>.delayed(const Duration(milliseconds: 1));
      }
      // Until the session does it at the start.
      if (container.read(onboardingProvider) == OnboardingProgress.unread) {
        container.read(onboardingProvider.notifier).load(phone.root);
      }
    });
    tester.platformDispatcher.localesTestValue = const [Locale('tr', 'TR')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const RegulaApp()),
    );
    await app.settle();
    return app;
  }

  final WidgetTester tester;
  final TestPhone phone;
  final ProviderContainer container;
  final LocalMoment Function()? _clock;
  bool _stopped = false;

  void _stop() {
    if (_stopped) return;
    _stopped = true;
    container.dispose();
  }

  /// The process ends and starts again.
  Future<WelcomeApp> restart() async {
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(() async {
      _stop();
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    return start(tester, phone, clock: _clock);
  }

  /// Files, the vault and the diary answer in real time, and what follows an
  /// answer runs only in the next round.
  Future<void> settle() async {
    for (var i = 0; i < 150; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 1)),
      );
      await tester.idle();
      // A frame starts what a new screen reads.
      if (i % 50 == 0) await tester.pumpAndSettle();
    }
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }

  int taps = 0;

  Future<void> tap(Finder finder) async {
    taps++;
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await settle();
  }

  Future<void> press(String text) => tap(find.text(text));

  Future<T> io<T>(Future<T> Function() action) async =>
      (await tester.runAsync(action)) as T;

  RegulaDatabase get diary =>
      (container.read(sessionProvider) as SessionOpen).diary;
  OnboardingProgress get progress => container.read(onboardingProvider);
  String get path => container.read(routerProvider).state.uri.path;
}

/// Keeps the step in memory.
class MemoryOnboarding extends OnboardingStore {
  MemoryOnboarding(this.first);

  final OnboardingProgress first;
  bool broken = false;

  @override
  OnboardingProgress build() => first;

  @override
  Future<bool> moveTo(OnboardingProgress step) async {
    if (broken || state == OnboardingProgress.done) return false;
    state = step;
    return true;
  }

  @override
  Future<void> finish() async => state = OnboardingProgress.done;
}

/// An open session without a vault.
class StepSession extends SessionController {
  StepSession(this.diary);

  final RegulaDatabase diary;
  BiometricState biometrics = BiometricState.available;
  BiometricOutcome outcome = BiometricOutcome.done;
  int prompts = 0;
  final pins = <String>[];

  /// Answers [setPin].
  Future<VaultChange> Function() answer = () async => const ChangeDone();

  @override
  SessionState build() => SessionOpen(diary);

  @override
  void appLeft() {}

  @override
  Future<void> appReturned() async {}

  @override
  Future<BiometricState> biometricState() async => biometrics;

  @override
  Future<BiometricOutcome> enableBiometrics(BiometricPromptText text) async {
    prompts++;
    return outcome;
  }

  @override
  Future<VaultChange> setPin(Uint8List pin, {Uint8List? currentPin}) async {
    pins.add(String.fromCharCodes(pin));
    return answer();
  }
}

typedef StepApp = ({
  ProviderContainer container,
  RegulaDatabase diary,
  StepSession session,
  MemoryOnboarding store,
});

/// One step with a diary in memory. Nothing here needs real time.
Future<StepApp> pumpStep(
  WidgetTester tester,
  OnboardingProgress step, {
  Future<void> Function(RegulaDatabase diary)? prepare,
  void Function(StepSession session)? change,
  LocalMoment Function()? clock,
}) async {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  final diary = RegulaDatabase.withExecutor(NativeDatabase.memory());
  await prepare?.call(diary);
  final session = StepSession(diary);
  change?.call(session);
  final store = MemoryOnboarding(step);
  final container = ProviderContainer(
    overrides: [
      sessionControllerProvider.overrideWith(() => session),
      onboardingProvider.overrideWith(() => store),
      localNowProvider.overrideWithValue(
        clock ?? () => LocalMoment(today, const ClockTime(9, 0)),
      ),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(container: container, child: const RegulaApp()),
  );
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
  return (container: container, diary: diary, session: session, store: store);
}
