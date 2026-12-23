import 'package:material_ui/material_ui.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/ui/components/regula_icon.dart';
import 'package:regula/ui/components/regula_icon_button.dart';
import 'package:regula/ui/components/regula_top_bar.dart';
import 'package:regula/ui/theme/regula_metrics.dart';

enum _Bar { none, back, close }

/// Shows the name of a screen that is not built yet, nothing else.
class PlaceholderScreen extends StatelessWidget {
  /// The first screen of a tab, with a large title.
  const PlaceholderScreen.root({required this.title, super.key})
    : _bar = _Bar.none;

  /// A screen that lies on another one, with a back button.
  const PlaceholderScreen.page({required this.title, super.key})
    : _bar = _Bar.back;

  /// Like [PlaceholderScreen.page], with a close button at the end.
  const PlaceholderScreen.closing({required this.title, super.key})
    : _bar = _Bar.close;

  final String title;
  final _Bar _bar;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    RegulaIconButton leave(RegulaGlyph glyph, String label) => RegulaIconButton(
      glyph: glyph,
      semanticLabel: label,
      onPressed: () => Navigator.maybePop(context),
    );
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(
            horizontal: RegulaSpace.screen,
            vertical: RegulaSpace.x12,
          ),
          child: switch (_bar) {
            _Bar.none => Align(
              alignment: AlignmentDirectional.topStart,
              child: Semantics(
                header: true,
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.displaySmall,
                ),
              ),
            ),
            _Bar.back => RegulaTopBar(
              title: title,
              leading: leave(RegulaGlyph.back, l10n.back),
            ),
            _Bar.close => RegulaTopBar(
              title: title,
              trailing: leave(RegulaGlyph.close, l10n.close),
            ),
          },
        ),
      ),
    );
  }
}
