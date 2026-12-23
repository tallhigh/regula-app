import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:regula/features/lock/pin_setup.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/services/session/session.dart';

/// Changes the PIN of the open diary. There is no design for it.
class ChangePinScreen extends ConsumerStatefulWidget {
  const ChangePinScreen({super.key});

  @override
  ConsumerState<ChangePinScreen> createState() => _ChangePinScreenState();
}

class _ChangePinScreenState extends PinSetupState<ChangePinScreen> {
  AppLocalizations get _l10n => AppLocalizations.of(context);

  @override
  PinSetupStage get start => PinSetupStage.current;

  @override
  bool get needsCurrent => true;

  @override
  String get title => _l10n.pinChange;

  @override
  String get newHeading => _l10n.pinNew;

  @override
  String get notUsable => _l10n.pinNotUsable;

  @override
  String get doneHeading => _l10n.pinChanged;

  @override
  Future<VaultChange> store(Uint8List pin, Uint8List? current) =>
      ref.read(privacyControlsProvider).setPin(pin, currentPin: current);
}
