import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:regula/app/language_names.dart';
import 'package:regula/app/week_start.dart';
import 'package:regula/core/app_locales.dart';
import 'package:regula/core/regional_format.dart';
import 'package:regula/services/device_settings.dart';

/// Where the language choice is kept, as a tag such as `tr` or `zh-Hans`. Null
/// means "follow the system".
abstract interface class LanguageStore {
  String? read();

  /// Throws an [Exception] if it could not be stored.
  Future<void> write(String? tag);
}

/// Once for the whole device and not in a diary, see [DeviceSetting].
class _DeviceLanguageStore implements LanguageStore {
  const _DeviceLanguageStore(this._settings);

  final DeviceSettings _settings;

  @override
  String? read() => _settings.read(DeviceSetting.language);

  @override
  Future<void> write(String? tag) =>
      _settings.write(DeviceSetting.language, tag);
}

final languageStoreProvider = Provider<LanguageStore>(
  (ref) => _DeviceLanguageStore(ref.watch(deviceSettingsProvider)),
);

/// The chosen language, or null to follow the system.
final languageProvider = NotifierProvider<LanguageNotifier, Locale?>(
  LanguageNotifier.new,
);

class LanguageNotifier extends Notifier<Locale?> {
  @override
  Locale? build() {
    final tag = ref.watch(languageStoreProvider).read();
    // A language that is not offered cannot stay chosen.
    return tag != null && translatedLanguages.contains(tag)
        ? AppLocales.fromTag(tag)
        : null;
  }

  /// [language] is one of [translatedLanguages], or null for the system. False
  /// if the choice could not be stored. The old one then stays.
  Future<bool> select(Locale? language) async {
    try {
      await ref.read(languageStoreProvider).write(language?.toLanguageTag());
    } on Exception {
      return false;
    }
    if (ref.mounted) state = language;
    return true;
  }
}

/// The device languages in order of preference. On Android 13 and later and on
/// iOS the per-app language from the system settings comes first.
final deviceLocalesProvider =
    NotifierProvider<DeviceLocalesNotifier, List<Locale>>(
      DeviceLocalesNotifier.new,
    );

class DeviceLocalesNotifier extends Notifier<List<Locale>>
    with WidgetsBindingObserver {
  @override
  List<Locale> build() {
    final binding = WidgetsBinding.instance..addObserver(this);
    ref.onDispose(() => binding.removeObserver(this));
    return binding.platformDispatcher.locales;
  }

  @override
  void didChangeLocales(List<Locale>? locales) => state = locales ?? const [];
}

/// The language the app is shown in. Always one of [AppLocales.supported].
final appLocaleProvider = Provider<Locale>(
  (ref) =>
      ref.watch(languageProvider) ??
      AppLocales.resolve(ref.watch(deviceLocalesProvider)),
);

/// Dates, numbers and the first day of the week, in the app language and the
/// device region. The user can choose another first day.
final regionalFormatProvider = Provider<RegionalFormat>(
  (ref) => RegionalFormat(
    language: ref.watch(appLocaleProvider),
    // The per-app language can come without a region.
    region: ref
        .watch(deviceLocalesProvider)
        .map((locale) => locale.countryCode)
        .nonNulls
        .firstOrNull,
    firstDayOfWeek: ref.watch(weekStartProvider),
  ),
);
