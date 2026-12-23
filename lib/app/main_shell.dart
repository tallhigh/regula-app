import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/ui/components/regula_icon.dart';
import 'package:regula/ui/components/regula_tab_bar.dart';

/// The five tabs. Each one keeps its own screens while another one is shown.
class MainShell extends StatelessWidget {
  const MainShell({required this.shell, super.key});

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // Android back: first the screens of the tab, then Today, then out.
    return PopScope(
      canPop: shell.currentIndex == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) shell.goBranch(0);
      },
      child: Scaffold(
        body: shell,
        bottomNavigationBar: RegulaTabBar(
          semanticLabel: l10n.mainNavigation,
          tabs: [
            RegulaTab(RegulaGlyph.today, l10n.tabToday),
            RegulaTab(RegulaGlyph.calendar, l10n.tabCalendar),
            RegulaTab(RegulaGlyph.patterns, l10n.tabPatterns),
            RegulaTab(RegulaGlyph.guides, l10n.tabGuides),
            RegulaTab(RegulaGlyph.settings, l10n.tabSettings),
          ],
          selected: shell.currentIndex,
          onSelected: shell.goBranch,
        ),
      ),
    );
  }
}
