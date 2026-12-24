import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/app/appearance.dart';
import 'package:regula/features/settings/choice_page.dart';
import 'package:regula/l10n/generated/app_localizations.dart';

class AppearanceScreen extends ConsumerWidget {
  const AppearanceScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return ChoicePage<ThemeMode>(
      title: l10n.screenAppearance,
      choices: [
        for (final mode in ThemeMode.values) (mode, appearanceText(l10n, mode)),
      ],
      value: ref.watch(appearanceProvider),
      onSelect: ref.read(appearanceProvider.notifier).select,
    );
  }
}

String appearanceText(AppLocalizations l10n, ThemeMode mode) => switch (mode) {
  ThemeMode.system => l10n.appearanceSystem,
  ThemeMode.light => l10n.appearanceLight,
  ThemeMode.dark => l10n.appearanceDark,
};
