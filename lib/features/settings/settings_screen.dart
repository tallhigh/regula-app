import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/app/routes.dart';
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
  /// Null while it is not known. Then the rows say nothing about it.
  bool? _hasPin;
  bool? _hasOther;
  bool _opening = false;

  /// False while another tab or screen covers this one.
  bool _visible = false;

  /// A PIN can be set from other places too, so this is read again whenever it
  /// comes back into view.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final visible = TickerMode.valuesOf(context).enabled;
    if (visible == _visible) return;
    _visible = visible;
    if (visible) unawaited(_read());
  }

  Future<void> _read() async {
    bool? hasPin;
    bool? hasOther;
    final controls = ref.read(privacyControlsProvider);
    try {
      hasPin = await controls.hasPin();
      hasOther = await controls.hasOtherPin();
    } on Exception {
      // The screens behind the rows tell about it.
    }
    if (!mounted) return;
    setState(() {
      _hasPin = hasPin;
      _hasOther = hasOther;
    });
  }

  /// One screen for a double tap.
  Future<void> _open(AppRoute route) async {
    if (_opening) return;
    _opening = true;
    await context.push<void>(route.path);
    _opening = false;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return RegulaListGroup(
      children: [
        RegulaListRow(
          icon: RegulaGlyph.lock,
          title: switch (_hasPin) {
            true => l10n.pinChange,
            false => l10n.pinSet,
            null => l10n.screenAppLock,
          },
          trailing: const RegulaIcon.chevron(),
          onTap: () => _open(AppRoute.appLock),
        ),
        RegulaListRow(
          icon: RegulaGlyph.hidden,
          title: l10n.screenOtherPin,
          value: switch (_hasOther) {
            true => l10n.settingOn,
            false => l10n.settingOff,
            null => null,
          },
          onTap: () => _open(AppRoute.otherPin),
        ),
      ],
    );
  }
}
