// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'plural_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Polish (`pl`).
class PluralLocalizationsPl extends PluralLocalizations {
  PluralLocalizationsPl([String locale = 'pl']) : super(locale);

  @override
  String sampleDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count dnia',
      many: '$count dni (many)',
      few: '$count dni',
      one: '$count dzień',
    );
    return '$_temp0';
  }
}
