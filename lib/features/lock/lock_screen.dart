import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:regula/features/lock/broken_change.dart';
import 'package:regula/features/lock/lock_by_hand.dart';
import 'package:regula/features/lock/pin_entry.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/services/session/session.dart';
import 'package:regula/ui/components/pin_pad.dart';
import 'package:regula/ui/components/regula_mark.dart';

/// `design/png/Lock.png`. No page lies below it.
///
/// Nothing here depends on which diary a PIN opens, see `docs/lock-screens.md`.
class LockScreen extends ConsumerStatefulWidget {
  const LockScreen({super.key});

  @override
  ConsumerState<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends PinEntryState<LockScreen> {
  bool _checking = false;
  bool _biometrics = false;

  /// Asked by itself only once until the app has been away. The system window
  /// makes the app inactive, and closing it must not bring it back. Locked by
  /// hand, it is not asked at all until then.
  late bool _asked;

  /// Needed after the router has taken this screen away.
  late final BrokenChange _brokenChange;

  LockControls get _controls => ref.read(lockControlsProvider);

  static bool get _inFront => switch (WidgetsBinding.instance.lifecycleState) {
    null || AppLifecycleState.resumed => true,
    _ => false,
  };

  @override
  void initState() {
    super.initState();
    _asked = ref.read(lockByHandProvider).take();
    _brokenChange = ref.read(brokenChangeProvider.notifier);
    if (_inFront) unawaited(_arrive());
  }

  @override
  void lifecycleChanged(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) _asked = false;
    if (state == AppLifecycleState.resumed) unawaited(_arrive());
  }

  Future<void> _arrive() async {
    // Every return ends with a decision to lock, which would break off an
    // unlocking that began before. This only waits for it.
    await ref.read(lifecycleControlsProvider).appReturned();
    if (!mounted) return;
    await readWait();
    await _readBiometrics();
    if (!mounted || !_inFront || !_biometrics || _asked || busy) return;
    _asked = true;
    await _askBiometrics();
  }

  Future<void> _readBiometrics() async {
    var enabled = false;
    try {
      enabled = await _controls.biometricState() == BiometricState.enabled;
    } on Exception {
      // The PIN is always there.
    }
    if (mounted) setState(() => _biometrics = enabled);
  }

  Future<void> _askBiometrics() async {
    if (busy) return;
    final l10n = AppLocalizations.of(context);
    setState(() {
      busy = true;
      error = null;
    });
    UnlockAttempt attempt;
    try {
      attempt = await _controls.unlockWithBiometrics((
        title: l10n.biometricPromptTitle,
        cancel: l10n.biometricPromptCancel,
      ));
    } on Exception catch (problem) {
      attempt = UnlockFailed(SessionProblem.of(problem));
    }
    _answer(attempt);
    await _readBiometrics();
  }

  Future<void> _confirm() async {
    // Two presses can come in one frame.
    if (!canConfirm) return;
    // The session wipes the copy.
    final tried = Uint8List.fromList(pin);
    setState(() {
      wipe();
      busy = _checking = true;
      error = null;
    });
    UnlockAttempt attempt;
    try {
      attempt = await _controls.unlockWithPin(tried);
    } on Exception catch (problem) {
      attempt = UnlockFailed(SessionProblem.of(problem));
    }
    _answer(attempt);
  }

  void _answer(UnlockAttempt attempt) {
    if (attempt is UnlockDone) _brokenChange.told();
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    _checking = false;
    switch (attempt) {
      case UnlockWrongPin(:final wait):
        fail(l10n.lockWrongPin, wait);
      case UnlockMustWait(:final remaining):
        setState(() => busy = false);
        waitFor(remaining);
      case UnlockFailed():
        fail(l10n.lockOpenFailed);
      case UnlockNoBiometrics(outcome: BiometricOutcome.invalidated):
        fail(l10n.lockBiometricsChanged);
      case UnlockNoBiometrics(
        outcome: BiometricOutcome.lockedOut || BiometricOutcome.unavailable,
      ):
        fail(l10n.lockBiometricsBusy(biometricsName(l10n)));
      // The router takes this screen away, or the user goes on with the PIN.
      case UnlockDone() || UnlockInterrupted() || UnlockNoBiometrics():
        setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return buildEntry(
      context,
      top: const RegulaMark(),
      headingRoom: 74,
      heading: _checking ? l10n.lockChecking : l10n.lockEnterPin,
      note: ref.watch(brokenChangeProvider) ? l10n.pinChangeBroken : null,
      corner: canConfirm
          ? PinCorner.confirm(label: l10n.lockConfirm, onTap: _confirm)
          : _biometrics
          ? PinCorner.biometrics(
              label: l10n.lockUseBiometrics(biometricsName(l10n)),
              onTap: busy ? null : _askBiometrics,
            )
          : null,
    );
  }
}
