import 'package:flutter/widgets.dart';
import 'package:regula/l10n/generated/app_localizations.dart';

/// The languages the app ships with and how a device locale maps to them.
abstract final class AppLocales {
  /// The source language. Missing messages fall back to it.
  static const Locale fallback = Locale('en');

  /// The 33 languages. Bare `zh` exists only because `gen_l10n` needs a parent
  /// for the two scripts, so it is not offered.
  static final List<Locale> supported = List.unmodifiable(
    AppLocalizations.supportedLocales.where((l) => l != const Locale('zh')),
  );

  /// The first of [preferred] that the app supports, otherwise [fallback].
  static Locale resolve(Iterable<Locale> preferred) {
    for (final locale in preferred) {
      final match = _match(locale);
      if (match != null) return match;
    }
    return fallback;
  }

  /// Reads a tag written by [Locale.toLanguageTag]. Returns null for a
  /// language the app does not support.
  static Locale? fromTag(String tag) {
    for (final locale in supported) {
      if (locale.toLanguageTag() == tag) return locale;
    }
    return null;
  }

  static Locale? _match(Locale locale) {
    // `Locale` itself turns the old Android codes `iw` and `in` into `he` and
    // `id`.
    final tag = switch (locale.languageCode) {
      'no' || 'nn' => 'nb',
      'zh' => 'zh-${locale.scriptCode ?? _chineseScript(locale.countryCode)}',
      final language => language,
    };
    return fromTag(tag);
  }

  static String _chineseScript(String? region) => switch (region) {
    'TW' || 'HK' || 'MO' => 'Hant',
    _ => 'Hans',
  };
}
