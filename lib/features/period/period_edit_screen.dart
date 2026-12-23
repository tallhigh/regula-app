import 'package:flutter/widgets.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/ui/components/placeholder_screen.dart';

/// Placeholder for `design/png/Period-Edit.png`.
class PeriodEditScreen extends StatelessWidget {
  const PeriodEditScreen({required this.period, super.key});

  /// The row id of the period. Null adds a new one.
  final int? period;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return PlaceholderScreen.page(
      title: period == null ? l10n.screenPeriodNew : l10n.screenPeriodEdit,
    );
  }
}
