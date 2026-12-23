// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'plural_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class PluralLocalizationsAr extends PluralLocalizations {
  PluralLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String sampleDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count يوم',
      many: '$count يومًا',
      few: '$count أيام',
      two: 'يومان',
      one: 'يوم',
      zero: 'صفر',
    );
    return '$_temp0';
  }
}
