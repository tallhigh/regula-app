import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/app/routes.dart';
import 'package:regula/domain/ruler/ruler_data.dart';
import 'package:regula/features/lock/lock_page.dart';
import 'package:regula/features/lock/pin_entry.dart';
import 'package:regula/features/lock/pin_setup.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/services/session/session.dart';
import 'package:regula/ui/components/list_group.dart';
import 'package:regula/ui/components/notice_card.dart';
import 'package:regula/ui/components/regula_button.dart';
import 'package:regula/ui/components/regula_icon.dart';
import 'package:regula/ui/ruler/cycle_ruler.dart';
import 'package:regula/ui/theme/regula_colors.dart';
import 'package:regula/ui/theme/regula_metrics.dart';
import 'package:regula/ui/theme/regula_text.dart';

/// `design/png/Decoy.png` and the steps after it.
///
/// The same in both diaries. The session answers for the open one and leaves
/// the other one alone, see `docs/lock-screens.md`.
class OtherPinScreen extends ConsumerStatefulWidget {
  const OtherPinScreen({super.key});

  @override
  ConsumerState<OtherPinScreen> createState() => _OtherPinScreenState();
}

class _OtherPinScreenState extends PinSetupState<OtherPinScreen> {
  /// Null until it is known.
  bool? _hasOther;

  /// A decoy needs one. Always true after unlocking.
  bool _hasPin = true;
  bool _loadFailed = false;
  bool _opening = false;
  BiometricState _biometrics = BiometricState.unavailable;

  /// Suggested, so on at first.
  bool _onlyPin = true;
  bool _turnedOff = false;

  AppLocalizations get _l10n => AppLocalizations.of(context);

  /// Kept, because the lock can take this screen away between two steps.
  late final PrivacyControls _controls = ref.read(privacyControlsProvider);

  @override
  PinSetupStage get start => PinSetupStage.intro;

  @override
  bool get needsCurrent => _hasOther ?? false;

  @override
  String get title => _l10n.screenOtherPin;

  @override
  String get newHeading => _l10n.otherPinEnter;

  @override
  String get doneHeading => _l10n.otherPinDone;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      final hasPin = await _controls.hasPin();
      final hasOther = await _controls.hasOtherPin();
      final biometrics = await _controls.biometricState();
      if (!mounted) return;
      setState(() {
        _hasPin = hasPin;
        _hasOther = hasOther;
        _biometrics = biometrics;
        _loadFailed = false;
      });
    } on Exception {
      if (mounted) setState(() => _loadFailed = true);
    }
  }

  Future<void> _setAppPin() async {
    if (_opening) return;
    _opening = true;
    await context.push<void>(AppRoute.appLock.path);
    _opening = false;
    if (mounted) await _load();
  }

  @override
  Future<VaultChange> store(Uint8List pin, Uint8List? current) =>
      _controls.setOtherPin(pin, currentPin: current);

  /// Biometrics first: they would open the real diary past a second PIN. They
  /// stay off if the PIN is not stored afterwards.
  ///
  /// Whatever their state is: a phone that cannot use them for the moment still
  /// keeps the record, and they would come back later.
  @override
  Future<bool> prepare() async {
    if (!_onlyPin) return true;
    final BiometricState before;
    try {
      // Not the state of the opened screen, which can be old.
      before = await _controls.biometricState();
      await _controls.disableBiometrics();
    } on Exception {
      return false;
    }
    if (before == BiometricState.enabled) {
      _biometrics = BiometricState.available;
      _turnedOff = true;
    }
    return true;
  }

  @override
  String get notPrepared =>
      _l10n.otherPinBiometricsFailed(biometricsName(_l10n));

  @override
  String? get note =>
      _turnedOff ? _l10n.biometricsOff(biometricsName(_l10n)) : null;

  @override
  Widget buildIntro(BuildContext context) {
    final l10n = _l10n;
    final biometrics = biometricsName(l10n);
    return LockPage(
      title: title,
      actions: [
        if (_loadFailed)
          Semantics(
            liveRegion: true,
            child: Text(
              l10n.loadFailed,
              style: RegulaText.bodySmall.copyWith(color: context.colors.blood),
            ),
          ),
        if (_loadFailed)
          RegulaButton.primary(label: l10n.tryAgain, onPressed: _load)
        else if (!_hasPin)
          RegulaButton.primary(label: l10n.pinSet, onPressed: _setAppPin)
        else
          RegulaButton.primary(
            label: needsCurrent ? l10n.otherPinChange : l10n.otherPinSet,
            onPressed: _hasOther == null ? null : begin,
          ),
      ],
      children: [
        LockHeading(l10n.otherPinHeading),
        if (!_hasPin)
          NoticeCard(
            title: l10n.otherPinNeedsPinTitle,
            body: l10n.otherPinNeedsPinBody,
          ),
        const _Examples(),
        RegulaListGroup(
          children: [
            RegulaListRow(
              icon: RegulaGlyph.hidden,
              title: l10n.otherPinHiddenTitle,
              subtitle: l10n.otherPinHiddenBody,
            ),
            RegulaListRow(
              icon: RegulaGlyph.lock,
              title: l10n.otherPinKeysTitle,
              subtitle: l10n.otherPinKeysBody,
            ),
            if (_biometrics != BiometricState.unavailable)
              RegulaListRow(
                icon: RegulaGlyph.face,
                title: l10n.otherPinBiometricsTitle(biometrics),
                subtitle: l10n.otherPinBiometricsBody,
              ),
          ],
        ),
        // Otherwise only the PIN is asked for already.
        if (_biometrics == BiometricState.enabled)
          RegulaSwitchCard(
            title: l10n.otherPinOnlyPin,
            subtitle: l10n.otherPinOnlyPinDetail(biometrics),
            value: _onlyPin,
            onChanged: (value) => setState(() => _onlyPin = value),
          ),
      ],
    );
  }
}

/// A filled and an empty diary side by side, one below the other when the text
/// is large.
class _Examples extends StatelessWidget {
  const _Examples();

  static const _filled = [
    RulerBleeding.light,
    RulerBleeding.heavy,
    RulerBleeding.medium,
    RulerBleeding.light,
    RulerBleeding.spotting,
  ];

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final cards = [
      _Example(
        title: l10n.otherPinReal,
        detail: l10n.otherPinRealDetail,
        drawing: l10n.otherPinRealDrawing,
        bleeding: _filled,
        strong: true,
      ),
      _Example(
        title: l10n.screenOtherPin,
        detail: l10n.otherPinDetail,
        drawing: l10n.otherPinDrawing,
        bleeding: const [],
        strong: false,
      ),
    ];
    if (MediaQuery.textScalerOf(context).scale(10) > 13) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: cards,
      );
    }
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [for (final card in cards) Expanded(child: card)],
      ),
    );
  }
}

class _Example extends StatelessWidget {
  const _Example({
    required this.title,
    required this.detail,
    required this.drawing,
    required this.bleeding,
    required this.strong,
  });

  final String title;
  final String detail;
  final String drawing;
  final List<RulerBleeding> bleeding;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return MergeSemantics(
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: colors.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: strong ? colors.ink : colors.line,
            width: strong ? 2 : 1.5,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: RegulaSpace.x8,
          children: [
            Text(
              title,
              style: RegulaText.bodySmall.copyWith(
                fontWeight: FontWeight.w600,
                color: colors.ink,
              ),
            ),
            Text(
              detail,
              style: RegulaText.label.copyWith(
                fontWeight: FontWeight.w400,
                color: colors.sub,
              ),
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 132),
              child: CycleRuler(
                data: CycleRulerData(dayCount: 29, bleeding: bleeding),
                semanticsLabel: (_) => drawing,
                height: 60,
                showDayNumbers: false,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
