// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'plural_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class PluralLocalizationsEn extends PluralLocalizations {
  PluralLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String sampleDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days',
      one: '$count day',
    );
    return '$_temp0';
  }
}
