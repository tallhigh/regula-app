import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/ui/components/balanced_text.dart';
import 'package:regula/ui/components/regula_icon.dart';
import 'package:regula/ui/components/regula_icon_button.dart';
import 'package:regula/ui/components/regula_top_bar.dart';
import 'package:regula/ui/theme/regula_metrics.dart';

class LockTopBar extends StatelessWidget {
  const LockTopBar({required this.title, this.enabled = true, super.key});

  final String title;
  final bool enabled;

  @override
  Widget build(BuildContext context) => RegulaTopBar(
    title: title,
    leading: RegulaIconButton(
      glyph: RegulaGlyph.back,
      semanticLabel: AppLocalizations.of(context).back,
      onPressed: enabled ? () => Navigator.maybePop(context) : null,
    ),
  );
}

/// The heading of `Decoy`, a little smaller than the title of a screen.
class LockHeading extends StatelessWidget {
  const LockHeading(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: BalancedText(
      text,
      style: Theme.of(context).textTheme.displaySmall!.copyWith(fontSize: 30),
    ),
  );
}

/// The frame of `design/png/Decoy.png`: a bar, the content and buttons at the
/// bottom. Everything scrolls together when it does not fit.
class LockPage extends StatelessWidget {
  const LockPage({
    required this.title,
    required this.children,
    required this.actions,
    super.key,
  });

  final String title;
  final List<Widget> children;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    // 34 in the design, which holds the home indicator of iOS.
    final bottom = math.max(34.0, MediaQuery.viewPaddingOf(context).bottom);
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              RegulaSpace.screen,
              RegulaSpace.x12,
              RegulaSpace.screen,
              bottom,
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: math.max(
                  0,
                  constraints.maxHeight - RegulaSpace.x12 - bottom,
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: RegulaSpace.x16,
                    children: [
                      LockTopBar(title: title),
                      ...children,
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: RegulaSpace.x12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: RegulaSpace.x8,
                      children: actions,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
