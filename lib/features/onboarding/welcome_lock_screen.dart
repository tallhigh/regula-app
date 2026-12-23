import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/app/language.dart';
import 'package:regula/domain/pin_rules.dart';
import 'package:regula/features/onboarding/welcome_page.dart';
import 'package:regula/features/onboarding/welcome_steps.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/services/onboarding/onboarding_store.dart';
import 'package:regula/services/session/session.dart';
import 'package:regula/ui/components/list_group.dart';
import 'package:regula/ui/components/notice_card.dart';
import 'package:regula/ui/components/pin_pad.dart';
import 'package:regula/ui/components/regula_button.dart';
import 'package:regula/ui/components/regula_icon.dart';
import 'package:regula/ui/theme/regula_colors.dart';
import 'package:regula/ui/theme/regula_metrics.dart';
import 'package:regula/ui/theme/regula_text.dart';

enum _Stage {
  /// `design/png/Onboarding-4.png`.
  offer,
  first,
  easy,
  repeat,

  /// The PIN is set, but face or finger could not be turned on.
  noBiometrics,
}

/// The last step. The PIN is stored before the end of the introduction: if the
/// app stops in between, it starts locked, and a lock ends the introduction.
class WelcomeLockScreen extends ConsumerStatefulWidget {
  const WelcomeLockScreen({super.key});

  @override
  ConsumerState<WelcomeLockScreen> createState() => _WelcomeLockScreenState();
}

class _WelcomeLockScreenState extends WelcomeStepState<WelcomeLockScreen> {
  _Stage _stage = _Stage.offer;
  bool _pinWanted = true;
  bool _biometricsWanted = false;
  bool _biometricsReady = false;

  /// The digits as bytes, so that they can be wiped.
  final _entry = Uint8List(maxPinLength);
  final _chosen = Uint8List(maxPinLength);
  int _length = 0;
  int _chosenLength = 0;
  bool _differed = false;
  bool _saving = false;

  @override
  Future<void> read() async => _biometricsReady =
      await ref.read(privacyControlsProvider).biometricState() !=
      BiometricState.unavailable;

  @override
  void dispose() {
    _wipe();
    super.dispose();
  }

  void _wipe() {
    _entry.fillRange(0, maxPinLength, 0);
    _chosen.fillRange(0, maxPinLength, 0);
    _length = _chosenLength = 0;
  }

  /// Back to the first entry, with nothing entered.
  void _startOver({bool differed = false}) => setState(() {
    _wipe();
    _differed = differed;
    _stage = _Stage.first;
  });

  void _add(int digit) {
    if (_length == maxPinLength) return;
    setState(() {
      _entry[_length++] = 0x30 + digit;
      _differed = saveFailed = false;
    });
  }

  // Two presses can come in one frame, before the buttons change. So this and
  // the next steps look again.
  void _delete() {
    if (_length == 0) return;
    setState(() => _entry[--_length] = 0);
  }

  Uint8List get _pin => Uint8List.sublistView(_entry, 0, _length);

  void _firstDone() {
    if (_stage != _Stage.first) return;
    if (isEasyPin(_pin)) return setState(() => _stage = _Stage.easy);
    _askAgain();
  }

  void _askAgain() {
    if (_stage == _Stage.repeat) return;
    setState(() {
      _chosen.setAll(0, _entry);
      _chosenLength = _length;
      _entry.fillRange(0, maxPinLength, 0);
      _length = 0;
      _stage = _Stage.repeat;
    });
  }

  Future<void> _repeatDone() => once(() async {
    if (_stage != _Stage.repeat || !isValidPin(_pin)) return;
    if (_length != _chosenLength || !listEquals(_entry, _chosen)) {
      return _startOver(differed: true);
    }
    setState(() => _saving = true);
    final controls = ref.read(privacyControlsProvider);
    final l10n = AppLocalizations.of(context);
    VaultChange? change;
    try {
      // The session wipes the copy.
      change = await controls.setPin(Uint8List.fromList(_pin));
    } on Exception {
      // The user is told below.
    }
    if (!mounted) return;
    if (change is! ChangeDone) {
      _startOver();
      return setState(() {
        _saving = false;
        saveFailed = true;
      });
    }
    _wipe();
    if (_biometricsWanted) {
      var outcome = BiometricOutcome.unavailable;
      try {
        outcome = await controls.enableBiometrics((
          title: l10n.biometricPromptTitle,
          cancel: l10n.biometricPromptCancel,
        ));
      } on Exception {
        // As if there were none.
      }
      if (!mounted) return;
      if (outcome != BiometricOutcome.done &&
          outcome != BiometricOutcome.cancelled) {
        return setState(() {
          _saving = false;
          _stage = _Stage.noBiometrics;
        });
      }
    }
    await ref.read(onboardingProvider.notifier).finish();
  });

  Future<void> _finish() =>
      once(() => ref.read(onboardingProvider.notifier).finish());

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final ios = defaultTargetPlatform == TargetPlatform.iOS;
    final biometrics = ios ? l10n.faceId : l10n.biometrics;
    final (heading, back, children, actions) = switch (_stage) {
      _Stage.offer => (
        l10n.welcomeLockHeading,
        null,
        _offer(l10n, biometrics, ios: ios),
        [
          RegulaButton.primary(
            label: l10n.pinCreate,
            onPressed: _pinWanted ? _startOver : null,
          ),
          RegulaButton.lowText(label: l10n.notNow, onPressed: _finish),
        ],
      ),
      _Stage.first => (
        l10n.pinCreate,
        () => setState(() {
          _wipe();
          _differed = saveFailed = false;
          _stage = _Stage.offer;
        }),
        _entryParts(l10n),
        [
          RegulaButton.primary(
            label: l10n.continueAction,
            onPressed: isValidPin(_pin) ? _firstDone : null,
          ),
        ],
      ),
      _Stage.easy => (
        l10n.pinCreate,
        _startOver,
        [NoticeCard(title: l10n.pinEasyTitle, body: l10n.pinEasyBody)],
        [
          RegulaButton.primary(
            label: l10n.pinEasyChange,
            onPressed: _startOver,
          ),
          RegulaButton.lowText(label: l10n.pinEasyKeep, onPressed: _askAgain),
        ],
      ),
      _Stage.repeat => (
        l10n.pinRepeat,
        _startOver,
        _entryParts(l10n),
        [
          RegulaButton.primary(
            label: _saving ? l10n.pinSaving : l10n.continueAction,
            onPressed: isValidPin(_pin) && !_saving ? _repeatDone : null,
          ),
        ],
      ),
      _Stage.noBiometrics => (
        l10n.welcomeLockHeading,
        null,
        [
          NoticeCard(
            title: l10n.pinSetTitle,
            body: l10n.pinSetNoBiometrics(biometrics),
          ),
        ],
        [RegulaButton.primary(label: l10n.continueAction, onPressed: _finish)],
      ),
    };
    return WelcomePage(
      step: OnboardingProgress.lock,
      heading: heading,
      gap: RegulaSpace.card,
      onBack: back,
      canGoBack: !_saving && _stage != _Stage.noBiometrics,
      error: _differed
          ? l10n.pinMismatch
          : saveFailed
          ? l10n.saveFailed
          : null,
      actions: actions,
      children: children,
    );
  }

  List<Widget> _offer(
    AppLocalizations l10n,
    String biometrics, {
    required bool ios,
  }) => [
    Text(
      l10n.welcomeLockBody,
      style: RegulaText.bodyLarge.copyWith(color: context.colors.sub),
    ),
    RegulaListGroup(
      children: [
        RegulaSwitchRow(
          icon: RegulaGlyph.lock,
          title: l10n.pin,
          subtitle: l10n.pinLength(minPinLength, maxPinLength),
          value: _pinWanted,
          onChanged: (wanted) => setState(() {
            _pinWanted = wanted;
            if (!wanted) _biometricsWanted = false;
          }),
        ),
        // Works only with a PIN. The system asks when the PIN is set.
        if (_biometricsReady && _pinWanted)
          RegulaSwitchRow(
            icon: RegulaGlyph.face,
            title: biometrics,
            subtitle: ios ? l10n.faceIdDetail : l10n.biometricsDetail,
            value: _biometricsWanted,
            onChanged: (wanted) => setState(() => _biometricsWanted = wanted),
          ),
        // Always so, there is nothing to switch.
        RegulaListRow(
          icon: RegulaGlyph.hidden,
          title: l10n.hidePreview,
          subtitle: l10n.hidePreviewDetail,
        ),
      ],
    ),
    NoticeCard(title: l10n.pinForgottenTitle, body: l10n.pinForgottenBody),
  ];

  List<Widget> _entryParts(AppLocalizations l10n) {
    final format = ref.watch(regionalFormatProvider);
    return [
      Text(
        l10n.pinLength(minPinLength, maxPinLength),
        style: RegulaText.bodyLarge.copyWith(color: context.colors.sub),
      ),
      PinDots(entered: _length, atLeast: minPinLength),
      PinPad(
        onDigit: _saving ? null : _add,
        onDelete: _saving || _length == 0 ? null : _delete,
        formatDigit: format.number,
      ),
    ];
  }
}
