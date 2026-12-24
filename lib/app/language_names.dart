/// The languages with texts in their ARB file. Only these can be chosen, the
/// others would show English. A new translation adds its tag here, a test
/// compares this with the files.
const translatedLanguages = {'en', 'tr'};

/// Every language in its own words, by the tag of `AppLocales`. In the order of
/// the list: Latin letters first, then the other scripts.
///
/// These names are not translated and are the same in every language, so they
/// are here and not in the ARB files (`docs/l10n.md`).
const languageNames = <String, String>{
  'id': 'Bahasa Indonesia',
  'ms': 'Bahasa Melayu',
  'ca': 'Català',
  'cs': 'Čeština',
  'da': 'Dansk',
  'de': 'Deutsch',
  'en': 'English',
  'es': 'Español',
  'fr': 'Français',
  'hr': 'Hrvatski',
  'it': 'Italiano',
  'hu': 'Magyar',
  'nl': 'Nederlands',
  'nb': 'Norsk bokmål',
  'pl': 'Polski',
  'pt': 'Português',
  'ro': 'Română',
  'sk': 'Slovenčina',
  'fi': 'Suomi',
  'sv': 'Svenska',
  'vi': 'Tiếng Việt',
  'tr': 'Türkçe',
  'el': 'Ελληνικά',
  'ru': 'Русский',
  'uk': 'Українська',
  'he': 'עברית',
  'ar': 'العربية',
  'hi': 'हिन्दी',
  'th': 'ไทย',
  'ko': '한국어',
  'ja': '日本語',
  'zh-Hans': '简体中文',
  'zh-Hant': '繁體中文',
};
