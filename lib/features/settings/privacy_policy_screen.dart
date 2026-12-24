import 'package:flutter/widgets.dart';
import 'package:regula/features/settings/draft_text.dart';
import 'package:regula/features/settings/settings_page.dart';
import 'package:regula/l10n/generated/app_localizations.dart';

/// Only the frame. The text will be part of the app, nothing is loaded.
class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SettingsPage(
      title: l10n.screenPrivacyPolicy,
      children: [DraftText(l10n.privacyPolicyDraft)],
    );
  }
}
