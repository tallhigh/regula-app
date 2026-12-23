import 'dart:ui';

/// Case conversion that knows the Turkish and Azerbaijani `i`.
///
/// Dart's own `toUpperCase` and `toLowerCase` ignore the language, so text the
/// user sees goes through these instead.
extension LocaleCase on String {
  String toUpperCaseIn(Locale locale) =>
      (_hasDottedI(locale) ? replaceAll('i', 'İ') : this).toUpperCase();

  String toLowerCaseIn(Locale locale) => _hasDottedI(locale)
      ? replaceAll(
          'I\u0307',
          'i',
        ).replaceAll('İ', 'i').replaceAll('I', 'ı').toLowerCase()
      : toLowerCase();

  static bool _hasDottedI(Locale locale) =>
      locale.languageCode == 'tr' || locale.languageCode == 'az';
}
