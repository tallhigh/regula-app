import 'package:flutter/widgets.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/ui/components/placeholder_screen.dart';

/// Placeholder for `design/png/Patterns.png` and `design/png/Patterns-Empty.png`.
class PatternsScreen extends StatelessWidget {
  const PatternsScreen({super.key});

  @override
  Widget build(BuildContext context) =>
      PlaceholderScreen.root(title: AppLocalizations.of(context).tabPatterns);
}
