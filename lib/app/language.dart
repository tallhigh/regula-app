import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:regula/core/app_locales.dart';
import 'package:regula/core/regional_format.dart';

/// Where the language choice is kept, as a tag such as `tr` or `zh-Hans`. Null
/// means "follow the system".
///
/// This is the single connection point for storage. To persist the choice,
/// override [languageStoreProvider] with a store that keeps it once for
/// the whole device. It must not go into a diary: two diaries could then be told
/// apart by their language. Whether it is kept this way still waits for a decision.
abstract interface class LanguageStore {
  String? read();

  Future<void> write(String? tag);
}

/// Forgets the choice when the app closes.
class InMemoryLanguageStore implements LanguageStore {
  String? _tag;

  @override
  String? read() => _tag;

  @override
  Future<void> write(String? tag) async => _tag = tag;
}

final languageStoreProvider = Provider<LanguageStore>(
  (ref) => InMemoryLanguageStore(),
);

/// The chosen language, or null to follow the system.
final languageProvider = NotifierProvider<LanguageNotifier, Locale?>(
  LanguageNotifier.new,
);

class LanguageNotifier extends Notifier<Locale?> {
  @override
  Locale? build() {
    final tag = ref.watch(languageStoreProvider).read();
    return tag == null ? null : AppLocales.fromTag(tag);
  }

  /// [language] is one of [AppLocales.supported], or null for the system.
  Future<void> select(Locale? language) async {
    state = language;
    await ref.read(languageStoreProvider).write(language?.toLanguageTag());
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
/// device region.
final regionalFormatProvider = Provider<RegionalFormat>(
  (ref) => RegionalFormat(
    language: ref.watch(appLocaleProvider),
    // The per-app language can come without a region.
    region: ref
        .watch(deviceLocalesProvider)
        .map((locale) => locale.countryCode)
        .nonNulls
        .firstOrNull,
  ),
);
