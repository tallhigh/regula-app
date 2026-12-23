import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/features/lock/change_pin_screen.dart';
import 'package:regula/features/lock/set_other_pin_screen.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/services/session/session.dart';
import 'package:regula/ui/components/list_group.dart';
import 'package:regula/ui/components/regula_icon.dart';
import 'package:regula/ui/theme/regula_metrics.dart';

/// Only the rows of the lock so far, the rest of `design/png/Settings.png` is
/// not built yet.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(
          horizontal: RegulaSpace.screen,
          vertical: RegulaSpace.x12,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: RegulaSpace.x16,
          children: [
            Semantics(
              header: true,
              child: Text(
                AppLocalizations.of(context).tabSettings,
                style: Theme.of(context).textTheme.displaySmall,
              ),
            ),
            const _LockRows(),
          ],
        ),
      ),
    ),
  );
}

class _LockRows extends ConsumerStatefulWidget {
  const _LockRows();

  @override
  ConsumerState<_LockRows> createState() => _LockRowsState();
}

class _LockRowsState extends ConsumerState<_LockRows> {
  /// Null while it is not known. Then the row shows no value.
  bool? _hasOther;
  bool _opening = false;

  @override
  void initState() {
    super.initState();
    unawaited(_read());
  }

  Future<void> _read() async {
    bool? hasOther;
    try {
      hasOther = await ref.read(privacyControlsProvider).hasOtherPin();
    } on Exception {
      // The screen behind the row tells about it.
    }
    if (mounted) setState(() => _hasOther = hasOther);
  }

  /// Above the tab bar. One screen for a double tap.
  Future<void> _open(Widget screen) async {
    if (_opening) return;
    _opening = true;
    await Navigator.of(
      context,
      rootNavigator: true,
    ).push<void>(MaterialPageRoute(builder: (_) => screen));
    _opening = false;
    if (mounted) await _read();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return RegulaListGroup(
      children: [
        RegulaListRow(
          icon: RegulaGlyph.lock,
          title: l10n.pinChange,
          trailing: const RegulaIcon.chevron(),
          onTap: () => _open(const ChangePinScreen()),
        ),
        RegulaListRow(
          icon: RegulaGlyph.hidden,
          title: l10n.screenOtherPin,
          value: switch (_hasOther) {
            true => l10n.settingOn,
            false => l10n.settingOff,
            null => null,
          },
          onTap: () => _open(const SetOtherPinScreen()),
        ),
      ],
    );
  }
}
