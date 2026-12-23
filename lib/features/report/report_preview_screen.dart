import 'package:flutter/widgets.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/ui/components/placeholder_screen.dart';

/// Placeholder for `design/png/Report-PDF.png`.
class ReportPreviewScreen extends StatelessWidget {
  const ReportPreviewScreen({super.key});

  @override
  Widget build(BuildContext context) => PlaceholderScreen.page(
    title: AppLocalizations.of(context).screenReportPreview,
  );
}
