import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/features/settings/app_version.dart';
import 'package:regula/l10n/generated/app_localizations.dart';

bool _fontsAdded = false;

/// The page of Flutter in the colors of the app. It lies above the tab bar and
/// goes with everything else when the app locks.
void openLicenses(BuildContext context) {
  if (!_fontsAdded) {
    _fontsAdded = true;
    // Flutter knows the licenses of the packages, not of the fonts.
    LicenseRegistry.addLicense(() async* {
      yield LicenseEntryWithLineBreaks(const [
        'IBM Plex',
      ], await rootBundle.loadString('assets/fonts/OFL.txt'));
    });
  }
  showLicensePage(
    context: context,
    applicationName: AppLocalizations.of(context).appTitle,
    applicationVersion: appVersion,
    useRootNavigator: true,
  );
}
