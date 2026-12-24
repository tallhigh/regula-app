import 'package:material_ui/material_ui.dart';
import 'package:regula/features/settings/draft_text.dart';
import 'package:regula/features/settings/settings_page.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/ui/theme/regula_colors.dart';
import 'package:regula/ui/theme/regula_text.dart';

/// Only the frame. The texts wait for a physician.
class SourcesScreen extends StatelessWidget {
  const SourcesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    Widget heading(String text) => Semantics(
      header: true,
      child: Text(
        text,
        style: RegulaText.section.copyWith(color: context.colors.ink),
      ),
    );
    return SettingsPage(
      title: l10n.screenSources,
      children: [
        heading(l10n.disclaimerHeading),
        SettingsNote(l10n.settingsDisclaimer),
        DraftText(l10n.disclaimerDraft),
        heading(l10n.sourcesHeading),
        DraftText(l10n.sourcesDraft),
      ],
    );
  }
}
