import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:regula/app/language.dart';
import 'package:regula/app/routes.dart';
import 'package:regula/features/privacy/lock_timeout_screen.dart';
import 'package:regula/features/settings/settings_page.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/services/session/session.dart';
import 'package:regula/ui/components/list_group.dart';
import 'package:regula/ui/components/regula_icon.dart';
import 'package:regula/ui/theme/regula_colors.dart';
import 'package:regula/ui/theme/regula_metrics.dart';
import 'package:regula/ui/theme/regula_text.dart';

/// `design/png/Privacy.png`. What differs from it: `docs/privacy-screen.md`.
///
/// Everything here belongs to the phone and is the same in every diary. So the
/// row of the second PIN does not say whether there is one.
class PrivacyScreen extends ConsumerStatefulWidget {
  const PrivacyScreen({super.key});

  @override
  ConsumerState<PrivacyScreen> createState() => _PrivacyScreenState();
}

class _PrivacyScreenState extends ConsumerState<PrivacyScreen> {
  /// Null while it is not known. The row then says nothing about it.
  bool? _hasPin;
  bool _biometrics = false;
  bool _opening = false;

  @override
  void initState() {
    super.initState();
    unawaited(_readLock());
  }

  Future<void> _readLock() async {
    final controls = ref.read(privacyControlsProvider);
    bool? hasPin;
    var biometrics = false;
    try {
      hasPin = await controls.hasPin();
      biometrics = await controls.biometricState() == BiometricState.enabled;
    } on Exception {
      // The screen behind the row tells about it.
    }
    if (!mounted) return;
    setState(() {
      _hasPin = hasPin;
      _biometrics = biometrics;
    });
  }

  /// One screen for a double tap. It can change the lock.
  Future<void> _open(AppRoute route) async {
    if (_opening) return;
    _opening = true;
    try {
      await context.push<void>(route.path);
    } finally {
      _opening = false;
    }
    if (mounted) await _readLock();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SettingsPage(
      title: l10n.screenPrivacy,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: RegulaSpace.card,
          children: [
            const _Zeros(),
            Text(
              l10n.privacyIntro,
              style: RegulaText.body.copyWith(color: context.colors.ink),
            ),
            _lockGroup(l10n),
            RegulaListGroup(
              title: l10n.privacyTransfer,
              children: [
                _link(
                  RegulaGlyph.export,
                  l10n.screenBackup,
                  AppRoute.backup,
                  subtitle: l10n.privacyBackupDetail,
                ),
                _link(RegulaGlyph.import, l10n.screenRestore, AppRoute.restore),
                _link(
                  RegulaGlyph.document,
                  l10n.screenCsvExport,
                  AppRoute.csvExport,
                  subtitle: l10n.privacyCsvDetail,
                ),
              ],
            ),
            RegulaListGroup(
              title: l10n.privacyDeletion,
              children: [
                RegulaListRow.delete(
                  title: l10n.screenDeleteAll,
                  onTap: () => _open(AppRoute.deleteAll),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  Widget _lockGroup(AppLocalizations l10n) => RegulaListGroup(
    title: l10n.privacyLock,
    children: [
      RegulaListRow(
        icon: RegulaGlyph.lock,
        title: l10n.screenAppLock,
        subtitle: switch (_hasPin) {
          true when !_biometrics => l10n.pin,
          true when defaultTargetPlatform == TargetPlatform.iOS =>
            l10n.privacyLockFaceId,
          true => l10n.privacyLockBiometrics,
          _ => null,
        },
        value: switch (_hasPin) {
          true => l10n.settingOn,
          false => l10n.settingOff,
          null => null,
        },
        onTap: () => _open(AppRoute.appLock),
      ),
      _link(RegulaGlyph.hidden, l10n.screenOtherPin, AppRoute.otherPin),
      RegulaListRow(
        icon: RegulaGlyph.clock,
        title: l10n.screenLockTimeout,
        value: lockTimeoutText(l10n, ref.watch(lockTimeoutProvider)),
        onTap: () => _open(AppRoute.lockTimeout),
      ),
    ],
  );

  Widget _link(
    RegulaGlyph icon,
    String title,
    AppRoute route, {
    String? subtitle,
  }) => RegulaListRow(
    icon: icon,
    title: title,
    subtitle: subtitle,
    trailing: const RegulaIcon.chevron(),
    onTap: () => _open(route),
  );
}

/// No account, no ads, no trackers. Each one is read as a whole.
class _Zeros extends ConsumerWidget {
  const _Zeros();

  static const double _gap = RegulaSpace.x12;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.colors;
    final zero = ref.watch(regionalFormatProvider).number(0);
    return Padding(
      // With the gap of the page this is the 22 of the design.
      padding: const EdgeInsets.fromLTRB(4, 6, 4, 0),
      child: LayoutBuilder(
        builder: (context, constraints) => Wrap(
          spacing: _gap,
          runSpacing: _gap,
          children: [
            for (final name in [
              l10n.privacyAccounts,
              l10n.privacyAds,
              l10n.privacyTrackers,
            ])
              ConstrainedBox(
                // Three columns. A name that needs more moves down.
                constraints: BoxConstraints(
                  minWidth: ((constraints.maxWidth - 2 * _gap) / 3)
                      .floorToDouble(),
                ),
                child: Semantics(
                  container: true,
                  label: l10n.privacyCountSpoken(zero, name),
                  excludeSemantics: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    spacing: 2,
                    children: [
                      Text(
                        zero,
                        style: RegulaText.figure.copyWith(color: colors.ink),
                      ),
                      Text(
                        name,
                        style: RegulaText.note.copyWith(
                          fontWeight: FontWeight.w500,
                          color: colors.sub,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
