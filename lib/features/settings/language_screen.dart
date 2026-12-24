import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:regula/app/language.dart';
import 'package:regula/app/language_names.dart';
import 'package:regula/core/app_locales.dart';
import 'package:regula/features/settings/choice_page.dart';
import 'package:regula/l10n/generated/app_localizations.dart';

/// "Device language" and every language of the app in its own words.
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
          (tag, name),
      ],
      value: ref.watch(languageProvider)?.toLanguageTag(),
      onSelect: (tag) => ref
          .read(languageProvider.notifier)
          .select(tag == null ? null : AppLocales.fromTag(tag)),
    );
  }
}

/// Names the language the app has when it follows the device.
String deviceLanguageText(AppLocalizations l10n, List<Locale> device) =>
    l10n.settingsDeviceLanguage(
      languageNames[AppLocales.resolve(device).toLanguageTag()]!,
    );
