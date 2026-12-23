import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/domain/pin_rules.dart';
import 'package:regula/features/lock/lock_page.dart';
import 'package:regula/features/lock/pin_entry.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/services/session/session.dart';
import 'package:regula/ui/components/notice_card.dart';
import 'package:regula/ui/components/pin_pad.dart';
import 'package:regula/ui/components/regula_button.dart';

enum PinSetupStage { intro, current, first, easy, repeat, done }

/// The steps that set a PIN: the current one, the new one twice, a word about
/// an easy one. The current PIN is tried together with the new one, because
/// the vault counts every try and answers only then.
///
/// There is no design for these steps. They look like `Lock` and `Decoy`.
abstract class PinSetupState<T extends ConsumerStatefulWidget>
    extends PinEntryState<T> {
  final _current = Uint8List(maxPinLength);
  final _chosen = Uint8List(maxPinLength);
  int _currentLength = 0;
  int _chosenLength = 0;

  /// Where the screen begins and where a way back ends.
  PinSetupStage get start;
  late PinSetupStage stage = start;

  /// Whether the vault wants the current PIN.
  bool get needsCurrent;

  String get title;
  String get newHeading;
  String get notUsable;
  String get doneHeading;

  /// Hands both PINs to the session, which wipes them.
  Future<VaultChange> store(Uint8List pin, Uint8List? current);

  Widget buildIntro(BuildContext context) => const SizedBox.shrink();
  List<Widget> buildDoneNotes(AppLocalizations l10n) => const [];

  /// After [store], before the user is told that it is done.
  Future<void> stored() async {}

  @override
  void initState() {
    super.initState();
    unawaited(readWait());
  }

  @override
  void dispose() {
    _forget();
    super.dispose();
  }

  void _forget() {
    _current.fillRange(0, maxPinLength, 0);
    _currentLength = 0;
    _forgetChosen();
  }

  void _forgetChosen() {
    _chosen.fillRange(0, maxPinLength, 0);
    _chosenLength = 0;
  }

  void _goTo(PinSetupStage next) => setState(() {
    wipe();
    error = null;
    stage = next;
  });

  void begin() =>
      _goTo(needsCurrent ? PinSetupStage.current : PinSetupStage.first);

  void _toFirst() {
    _forgetChosen();
    _goTo(PinSetupStage.first);
  }

  void _toRepeat() => _goTo(PinSetupStage.repeat);

  void _confirm() {
    if (!canConfirm) return;
    switch (stage) {
      case PinSetupStage.current:
        _current.setAll(0, pin);
        _currentLength = entered;
        _goTo(PinSetupStage.first);
      case PinSetupStage.first:
        _chosen.setAll(0, pin);
        _chosenLength = entered;
        _goTo(isEasyPin(pin) ? PinSetupStage.easy : PinSetupStage.repeat);
      case PinSetupStage.repeat:
        unawaited(_store());
      case PinSetupStage.intro || PinSetupStage.easy || PinSetupStage.done:
    }
  }

  Future<void> _store() async {
    final l10n = AppLocalizations.of(context);
    if (!listEquals(pin, Uint8List.sublistView(_chosen, 0, _chosenLength))) {
      _toFirst();
      return fail(l10n.pinMismatch);
    }
    final next = Uint8List.fromList(pin);
    final current = needsCurrent
        ? Uint8List.fromList(Uint8List.sublistView(_current, 0, _currentLength))
        : null;
    setState(() {
      wipe();
      busy = true;
      error = null;
    });
    VaultChange? change;
    try {
      change = await store(next, current);
      if (change is ChangeDone) await stored();
    } on Exception {
      // The user is told below.
    }
    if (!mounted) return;
    _forgetChosen();
    switch (change) {
      case ChangeDone():
        _forget();
        busy = false;
        _goTo(PinSetupStage.done);
      case WrongCurrentPin(:final wait):
        _forget();
        _goTo(PinSetupStage.current);
        fail(l10n.pinCurrentWrong, wait);
      case ChangeNotAccepted(:final wait):
        _goTo(PinSetupStage.first);
        fail(notUsable, wait);
      case ChangeMustWait(:final remaining):
        busy = false;
        _goTo(PinSetupStage.first);
        waitFor(remaining);
      case null:
        _goTo(PinSetupStage.first);
        fail(l10n.saveFailed);
    }
  }

  bool get _leaves => !busy && (stage == start || stage == PinSetupStage.done);

  void _back() {
    if (busy) return;
    if (stage == PinSetupStage.easy || stage == PinSetupStage.repeat) {
      return _toFirst();
    }
    _forget();
    _goTo(
      stage == PinSetupStage.first && needsCurrent
          ? PinSetupStage.current
          : start,
    );
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: _leaves,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) _back();
    },
    child: _buildStage(context),
  );

  Widget _buildStage(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final bar = LockTopBar(title: title, enabled: !busy);
    switch (stage) {
      case PinSetupStage.intro:
        return buildIntro(context);
      case PinSetupStage.easy:
        return LockPage(
          title: title,
          actions: [
            RegulaButton.primary(
              label: l10n.pinEasyChange,
              onPressed: _toFirst,
            ),
            RegulaButton.lowText(label: l10n.pinEasyKeep, onPressed: _toRepeat),
          ],
          children: [
            NoticeCard(title: l10n.pinEasyTitle, body: l10n.pinEasyBody),
          ],
        );
      case PinSetupStage.done:
        return LockPage(
          title: title,
          actions: [
            RegulaButton.primary(
              label: l10n.done,
              onPressed: () => Navigator.maybePop(context),
            ),
          ],
          children: [
            Semantics(liveRegion: true, child: LockHeading(doneHeading)),
            ...buildDoneNotes(l10n),
          ],
        );
      case PinSetupStage.current || PinSetupStage.first || PinSetupStage.repeat:
        return buildEntry(
          context,
          top: bar,
          heading: busy
              ? l10n.pinSaving
              : switch (stage) {
                  PinSetupStage.current => l10n.pinCurrent,
                  PinSetupStage.first => newHeading,
                  _ => l10n.pinRepeat,
                },
          detail: stage == PinSetupStage.first
              ? l10n.pinLength(minPinLength, maxPinLength)
              : null,
          corner: canConfirm
              ? PinCorner.confirm(label: l10n.lockConfirm, onTap: _confirm)
              : null,
        );
    }
  }
}
