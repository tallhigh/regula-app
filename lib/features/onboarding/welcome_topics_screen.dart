import 'package:flutter/widgets.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/ui/components/placeholder_screen.dart';

/// Placeholder for `design/png/Onboarding-2.png`.
class WelcomeTopicsScreen extends StatelessWidget {
  const WelcomeTopicsScreen({super.key});

  @override
  Widget build(BuildContext context) => PlaceholderScreen.page(
    title: AppLocalizations.of(context).screenWelcomeTopics,
  );
}
