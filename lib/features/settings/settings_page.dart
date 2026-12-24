import 'package:material_ui/material_ui.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/ui/components/regula_icon.dart';
import 'package:regula/ui/components/regula_icon_button.dart';
import 'package:regula/ui/components/regula_top_bar.dart';
import 'package:regula/ui/theme/regula_colors.dart';
import 'package:regula/ui/theme/regula_metrics.dart';
import 'package:regula/ui/theme/regula_text.dart';

/// A screen behind a row of the settings: a bar with a back button and the
/// content, all of it scrolls.
class SettingsPage extends StatelessWidget {
  const SettingsPage({required this.title, required this.children, super.key});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      bottom: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          RegulaSpace.screen,
          RegulaSpace.x12,
          RegulaSpace.screen,
          34,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: RegulaSpace.x16,
          children: [
            RegulaTopBar(
              title: title,
              leading: RegulaIconButton(
                glyph: RegulaGlyph.back,
                semanticLabel: AppLocalizations.of(context).back,
                onPressed: () => Navigator.maybePop(context),
              ),
            ),
            ...children,
          ],
        ),
      ),
    ),
  );
}

/// A sentence below a group or a button.
class SettingsNote extends StatelessWidget {
  const SettingsNote(this.text, {super.key}) : _isNews = false;

  /// Tells how something went. Read aloud when it appears.
  const SettingsNote.news(this.text, {super.key}) : _isNews = true;

  final String text;
  final bool _isNews;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Semantics(
      liveRegion: _isNews,
      child: Text(
        text,
        style: RegulaText.bodySmall.copyWith(
          color: _isNews ? colors.ink : colors.sub,
        ),
      ),
    );
  }
}
