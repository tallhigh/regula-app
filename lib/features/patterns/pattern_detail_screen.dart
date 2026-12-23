import 'package:flutter/widgets.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/ui/components/placeholder_screen.dart';

/// Placeholder for `design/png/Pattern-Detail.png`.
class PatternDetailScreen extends StatelessWidget {
  const PatternDetailScreen({required this.pattern, super.key});

  /// A number without meaning for the reader of a link, never a finding.
  final int pattern;

  @override
  Widget build(BuildContext context) => PlaceholderScreen.page(
    title: AppLocalizations.of(context).screenPatternDetail,
  );
}
