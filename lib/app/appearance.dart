import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/services/device_settings.dart';

/// Where the appearance choice is kept.
abstract interface class AppearanceStore {
  ThemeMode read();

  /// Throws an [Exception] if it could not be stored.
  Future<void> write(ThemeMode mode);
}

/// Once for the whole device and not in a diary, see [DeviceSetting].
class _DeviceAppearanceStore implements AppearanceStore {
  const _DeviceAppearanceStore(this._settings);

  final DeviceSettings _settings;

  @override
  ThemeMode read() =>
      ThemeMode.values.asNameMap()[_settings.read(DeviceSetting.appearance)] ??
      ThemeMode.system;

  @override
  Future<void> write(ThemeMode mode) => _settings.write(
    DeviceSetting.appearance,
    mode == ThemeMode.system ? null : mode.name,
  );
}

final appearanceStoreProvider = Provider<AppearanceStore>(
  (ref) => _DeviceAppearanceStore(ref.watch(deviceSettingsProvider)),
);

/// The chosen appearance: system, light or dark.
final appearanceProvider = NotifierProvider<AppearanceNotifier, ThemeMode>(
  AppearanceNotifier.new,
);

class AppearanceNotifier extends Notifier<ThemeMode> {
  @override
  ThemeMode build() => ref.watch(appearanceStoreProvider).read();

  /// False if the choice could not be stored. The old one then stays.
  Future<bool> select(ThemeMode mode) async {
    try {
      await ref.read(appearanceStoreProvider).write(mode);
    } on Exception {
      return false;
    }
    if (ref.mounted) state = mode;
    return true;
  }
}
