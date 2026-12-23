import 'package:flutter/widgets.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/ui/components/placeholder_screen.dart';

/// Placeholder for `design/png/Onboarding-4.png`.
class WelcomeLockScreen extends StatelessWidget {
  const WelcomeLockScreen({super.key});

  @override
  Widget build(BuildContext context) => PlaceholderScreen.page(
    title: AppLocalizations.of(context).screenWelcomeLock,
  );
}
