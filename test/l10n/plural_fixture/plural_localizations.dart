import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'plural_localizations_ar.dart';
import 'plural_localizations_en.dart';
import 'plural_localizations_pl.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of PluralLocalizations
/// returned by `PluralLocalizations.of(context)`.
///
/// Applications need to include `PluralLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'arb/plural_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: PluralLocalizations.localizationsDelegates,
///   supportedLocales: PluralLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the PluralLocalizations.supportedLocales
/// property.
abstract class PluralLocalizations {
  PluralLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static PluralLocalizations of(BuildContext context) {
    return Localizations.of<PluralLocalizations>(context, PluralLocalizations)!;
  }

  static const LocalizationsDelegate<PluralLocalizations> delegate =
      _PluralLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('ar'),
    Locale('en'),
    Locale('pl'),
  ];

  /// No description provided for @sampleDays.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{{count} day} other{{count} days}}'**
  String sampleDays(int count);
}

class _PluralLocalizationsDelegate
    extends LocalizationsDelegate<PluralLocalizations> {
  const _PluralLocalizationsDelegate();

  @override
  Future<PluralLocalizations> load(Locale locale) {
    return SynchronousFuture<PluralLocalizations>(
      lookupPluralLocalizations(locale),
    );
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['ar', 'en', 'pl'].contains(locale.languageCode);

  @override
  bool shouldReload(_PluralLocalizationsDelegate old) => false;
}

PluralLocalizations lookupPluralLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return PluralLocalizationsAr();
    case 'en':
      return PluralLocalizationsEn();
    case 'pl':
      return PluralLocalizationsPl();
  }

  throw FlutterError(
    'PluralLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
