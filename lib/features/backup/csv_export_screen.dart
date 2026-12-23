import 'package:flutter/widgets.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/ui/components/placeholder_screen.dart';

/// Placeholder. There is no design for this screen yet.
class CsvExportScreen extends StatelessWidget {
  const CsvExportScreen({super.key});

  @override
  Widget build(BuildContext context) => PlaceholderScreen.page(
    title: AppLocalizations.of(context).screenCsvExport,
  );
}
