import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/features/lock/lock_page.dart';
import 'package:regula/features/lock/pin_setup.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/services/session/session.dart';
import 'package:regula/ui/components/notice_card.dart';
import 'package:regula/ui/components/regula_button.dart';
import 'package:regula/ui/theme/regula_colors.dart';
import 'package:regula/ui/theme/regula_text.dart';

/// Sets the first PIN, or changes the PIN of the open diary. There is no
/// design for it.
class AppLockScreen extends ConsumerStatefulWidget {
  const AppLockScreen({super.key});

  @override
  ConsumerState<AppLockScreen> createState() => _AppLockScreenState();
}

class _AppLockScreenState extends PinSetupState<AppLockScreen> {
  /// Null until it is known. Neither way can be taken before.
  bool? _hasPin;
  bool _loadFailed = false;

  AppLocalizations get _l10n => AppLocalizations.of(context);

  /// A change begins with the current PIN, without a word before it.
  @override
  PinSetupStage get start =>
      needsCurrent ? PinSetupStage.current : PinSetupStage.intro;

  @override
  bool get needsCurrent => _hasPin ?? false;

  @override
  String get title => switch (_hasPin) {
    true => _l10n.pinChange,
    false => _l10n.pinSet,
    null => _l10n.screenAppLock,
  };

  @override
  String get newHeading => needsCurrent ? _l10n.pinNew : _l10n.pinCreate;

  @override
  String get notUsable => _l10n.pinNotUsable;

  @override
  String get doneHeading => needsCurrent ? _l10n.pinChanged : _l10n.pinSetTitle;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      final hasPin = await ref.read(privacyControlsProvider).hasPin();
      if (!mounted) return;
      setState(() {
        _hasPin = hasPin;
        _loadFailed = false;
        stage = start;
      });
    } on Exception {
      if (mounted) setState(() => _loadFailed = true);
    }
  }

  @override
  Future<VaultChange> store(Uint8List pin, Uint8List? current) =>
      ref.read(privacyControlsProvider).setPin(pin, currentPin: current);

  @override
  Widget buildIntro(BuildContext context) {
    final l10n = _l10n;
    return LockPage(
      title: title,
      actions: [
        if (_loadFailed)
          RegulaButton.primary(label: l10n.tryAgain, onPressed: _load)
        else if (_hasPin == false)
          RegulaButton.primary(label: l10n.pinCreate, onPressed: begin),
      ],
      children: [
        if (_loadFailed)
          Semantics(
            liveRegion: true,
            child: Text(
              l10n.loadFailed,
              style: RegulaText.bodyLarge.copyWith(color: context.colors.ink),
            ),
          )
        else if (_hasPin == false) ...[
          LockHeading(l10n.welcomeLockHeading),
          Text(
            l10n.welcomeLockBody,
            style: RegulaText.bodyLarge.copyWith(color: context.colors.sub),
          ),
          NoticeCard(
            title: l10n.pinForgottenTitle,
            body: l10n.pinForgottenBody,
          ),
        ],
      ],
    );
  }
}
