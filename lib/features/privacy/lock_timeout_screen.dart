import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:regula/features/settings/choice_page.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/services/session/session.dart';

String lockTimeoutText(AppLocalizations l10n, LockTimeout timeout) =>
    timeout == LockTimeout.immediately
    ? l10n.lockTimeoutNow
    : l10n.lockTimeoutMinutes(timeout.duration.inMinutes);

/// How long the app stays open in the background. One value for the phone. There
/// is no design for this screen.
class LockTimeoutScreen extends ConsumerWidget {
  const LockTimeoutScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return ChoicePage<LockTimeout>(
      title: l10n.screenLockTimeout,
      choices: [
        for (final timeout in LockTimeout.values)
          (timeout, lockTimeoutText(l10n, timeout)),
      ],
      value: ref.watch(lockTimeoutProvider),
      onSelect: ref.read(lockTimeoutProvider.notifier).select,
    );
  }
}
