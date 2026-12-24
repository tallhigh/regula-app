import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/app/app.dart';
import 'package:regula/app/onboarding.dart';
import 'package:regula/app/routes.dart';
import 'package:regula/data/regula_database.dart';
import 'package:regula/domain/entitlement.dart';
import 'package:regula/features/lock/lock_screen.dart';
import 'package:regula/services/purchases/entitlement_providers.dart';
import 'package:regula/services/session/session.dart';
import 'package:regula/services/session/session_controller.dart';
import 'package:regula/ui/components/list_group.dart';
import 'package:regula/ui/components/regula_switch.dart';
import 'package:regula/ui/components/regula_tab_bar.dart';

import '../../services/session/support.dart';
import '../onboarding/support.dart';
import '../patterns/support.dart' show FixedEntitlement, openPath;

/// Answers as told, without a vault.
class ScriptedSession extends SessionController {
  ScriptedSession({required this.open});

  final bool open;
  BiometricState biometrics = BiometricState.enabled;
  BiometricOutcome face = BiometricOutcome.cancelled;
  bool other = false;
  bool pinSet = true;
  bool broken = false;
  Duration left = Duration.zero;
  UnlockAttempt unlock = const UnlockWrongPin(Duration.zero);
  VaultChange change = const ChangeDone();
  bool failDisable = false;
  int prompts = 0;
  int disabled = 0;

  /// The vault cannot be read.
  bool vaultBroken = false;

  /// PINs given to [startOver], null for a call without one.
  final startOvers = <String?>[];

  /// How often [eraseData] was called, and what it does.
  int erasures = 0;
  Future<bool> Function()? erase;
  int retries = 0;

  /// Answers [startOver].
  UnlockAttempt fresh = const UnlockWrongPin(Duration.zero);

  /// Where the app starts, if neither open nor locked.
  SessionState? first;
  final calls = <(String, String?)>[];

  @override
  SessionState build() =>
      first ??
      (open
          ? SessionOpen(RegulaDatabase.withExecutor(NativeDatabase.memory()))
          : const SessionLocked());

  void become(SessionState next) => state = next;

  @override
  Future<UnlockAttempt> startOver([Uint8List? pin]) async {
    startOvers.add(pin == null ? null : String.fromCharCodes(pin));
    return fresh;
  }

  @override
  Future<void> retry() async => retries++;

  @override
  Future<bool> eraseData() async {
    erasures++;
    return await erase?.call() ?? false;
  }

  @override
  void appLeft() {}

  @override
  Future<void> appReturned() async {}

  @override
  Future<BiometricState> biometricState() async => biometrics;

  @override
  Future<UnlockAttempt> unlockWithBiometrics(BiometricPromptText text) async {
    prompts++;
    return UnlockNoBiometrics(face);
  }

  @override
  Future<UnlockAttempt> unlockWithPin(Uint8List pin) async => unlock;

  @override
  Future<Duration> remainingWait() async =>
      vaultBroken ? throw SessionProblem.damaged : left;

  @override
  Future<bool> hasPin() async => pinSet;

  @override
  Future<bool> hasOtherPin() async =>
      broken ? throw SessionProblem.storage : other;

  VaultChange _noted(Uint8List pin, Uint8List? current) {
    calls.add((
      String.fromCharCodes(pin),
      current == null ? null : String.fromCharCodes(current),
    ));
    return change;
  }

  @override
  Future<VaultChange> setPin(Uint8List pin, {Uint8List? currentPin}) async =>
      _noted(pin, currentPin);

  @override
  Future<VaultChange> setOtherPin(
    Uint8List pin, {
    Uint8List? currentPin,
  }) async => _noted(pin, currentPin);

  @override
  Future<void> disableBiometrics() async {
    disabled++;
    if (failDisable) throw SessionProblem.storage;
    biometrics = BiometricState.available;
  }
}

/// The whole app on [session]: the lock screen, or the privacy screen.
Future<void> pumpScripted(WidgetTester tester, ScriptedSession session) async {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  final container = ProviderContainer(
    overrides: [
      sessionControllerProvider.overrideWith(() => session),
      onboardingDoneProvider.overrideWithValue(true),
      entitlementProvider.overrideWith(
        () => FixedEntitlement(Entitlement.free),
      ),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(container: container, child: const RegulaApp()),
  );
  await tester.pumpAndSettle();
  if (session.open) {
    await tester.tap(find.byType(RegulaTabButton).last);
    await tester.pumpAndSettle();
    await openPath(tester, AppRoute.privacy.path);
  }
  expect(tester.takeException(), isNull);
}

/// A phone with both PINs and a locked app.
Future<WelcomeApp> startWithTwoPins(WidgetTester tester) async {
  final phone = TestPhone();
  await tester.runAsync(() async {
    final first = await phone.launchWithTwoPins();
    first.container.dispose();
    await Future<void>.delayed(const Duration(milliseconds: 50));
  });
  return WelcomeApp.start(tester, phone);
}

Finder get confirmKey => find.bySemanticsLabel(tr.lockConfirm);

extension LockSteps on WelcomeApp {
  Future<void> enter(String digits) async {
    await until(() => find.text('1').evaluate().isNotEmpty, 'the pad');
    await tapDigits(tester, digits);
    await tester.tap(confirmKey);
    await tester.pump();
  }

  /// Until the pad takes digits again or shows the waiting time.
  Future<void> enterWrong(String digits) async {
    await enter(digits);
    await until(
      () =>
          find.text(tr.lockWrongPin).evaluate().isNotEmpty ||
          find.text(tr.pinWaitTitle).evaluate().isNotEmpty,
      'the answer',
    );
  }

  Future<void> unlock(String digits) async {
    await enter(digits);
    await until(() => container.read(sessionProvider) is SessionOpen, 'open');
    await until(() => find.byType(LockScreen).evaluate().isEmpty, 'the diary');
  }

  Future<void> lockNow() async {
    container.read(lockControlsProvider).lock();
    await expectScreen(LockScreen);
  }

  Future<void> openSettings() => tap(find.text(tr.tabSettings).last);

  /// The privacy screen, once it knows about the PIN.
  Future<void> openPrivacy() async {
    await openSettings();
    await press(tr.screenPrivacy);
    await until(
      () =>
          find.text(tr.settingOn).evaluate().isNotEmpty ||
          find.text(tr.settingOff).evaluate().isNotEmpty,
      'the lock',
    );
  }
}

/// Every vibration that is asked for.
List<Object?> recordHaptics(WidgetTester tester) {
  final felt = <Object?>[];
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
    if (call.method == 'HapticFeedback.vibrate') felt.add(call.arguments);
    return null;
  });
  addTearDown(
    () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
  );
  return felt;
}

/// What stands on the screen, in order.
List<String> textsOn(WidgetTester tester) => [
  for (final text in tester.widgetList<Text>(find.byType(Text)))
    text.data ?? '',
];

Future<void> lifecycle(
  WidgetTester tester,
  List<AppLifecycleState> states,
) async {
  for (final state in states) {
    tester.binding.handleAppLifecycleStateChanged(state);
    await tester.pump();
  }
}

/// [textsOn], and what can be done with each row, without what belongs to this
/// very diary: how many labels are open, which topics are chosen and whether
/// predictions are shown. Everything else in the settings is the same in both.
List<String> settingsTexts(WidgetTester tester) {
  final texts = textsOn(tester);
  return [
    for (final (i, text) in texts.indexed)
      if (i == 0 ||
          !{tr.screenLabels, tr.screenTrackedTopics}.contains(texts[i - 1]) ||
          // The value is not there until the diary has been read.
          {tr.screenTrackedTopics, tr.settingsData}.contains(text))
        text,
    for (final row in tester.widgetList<RegulaListRow>(
      find.byType(RegulaListRow),
    ))
      if (row.title != tr.showPredictions)
        '${row.title}: ${row.onTap == null ? 'off' : 'on'}, '
            '${switch (row.trailing) {
              final RegulaSwitch control => control.value,
              _ => row.trailing.runtimeType,
            }}',
  ];
}

/// Every node of the screen reader with its state and what it can do, without
/// what [settingsTexts] leaves out.
List<String> settingsNodes(WidgetTester tester) {
  final found = <String>[];
  void visit(SemanticsNode node) {
    final data = node.getSemanticsData();
    var label = data.label;
    var flags = data.flagsCollection.toStrings();
    for (final title in [tr.screenLabels, tr.screenTrackedTopics]) {
      if (label.startsWith(title)) label = title;
    }
    if (label == tr.showPredictions) {
      flags = [...flags]..remove('isToggled');
    }
    found.add(
      [
        'node $label',
        data.value,
        data.hint,
        ...flags,
        for (final action in SemanticsAction.values)
          if (data.hasAction(action)) action.name,
      ].join('|'),
    );
    node.visitChildren((child) {
      visit(child);
      return true;
    });
  }

  visit(
    tester.binding.renderViews.single.owner!.semanticsOwner!.rootSemanticsNode!,
  );
  return found;
}
