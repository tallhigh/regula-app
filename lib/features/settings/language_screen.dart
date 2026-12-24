import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:regula/app/language.dart';
import 'package:regula/app/language_names.dart';
import 'package:regula/core/app_locales.dart';
import 'package:regula/features/settings/choice_page.dart';
import 'package:regula/l10n/generated/app_localizations.dart';

/// "Device language" and every translated language in its own words.
class LanguageScreen extends ConsumerWidget {
  const LanguageScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return ChoicePage<String?>(
      title: l10n.screenLanguage,
      choices: [
        (null, deviceLanguageText(l10n, ref.watch(deviceLocalesProvider))),
        for (final MapEntry(key: tag, value: name) in languageNames.entries)
          if (translatedLanguages.contains(tag)) (tag, name),
      ],
      value: ref.watch(languageProvider)?.toLanguageTag(),
      onSelect: (tag) => ref
          .read(languageProvider.notifier)
          .select(tag == null ? null : AppLocales.fromTag(tag)),
    );
  }
}

/// Names the language of the texts when the app follows the device. Without a
/// translation that is English, although dates are written as on the device.
String deviceLanguageText(AppLocalizations l10n, List<Locale> device) {
  final tag = AppLocales.resolve(device).toLanguageTag();
  return l10n.settingsDeviceLanguage(
    languageNames[translatedLanguages.contains(tag)
        ? tag
        : AppLocales.fallback.toLanguageTag()]!,
  );
}
