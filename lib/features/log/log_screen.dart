import 'package:flutter/widgets.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/ui/components/placeholder_screen.dart';

/// Placeholder for `design/png/Log.png`.
class LogScreen extends StatelessWidget {
  const LogScreen({required this.day, super.key});

  /// The day to show and change.
  final Day day;

  @override
  Widget build(BuildContext context) =>
      PlaceholderScreen.closing(title: AppLocalizations.of(context).screenLog);
}
