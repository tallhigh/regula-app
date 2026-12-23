import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Where the appearance choice is kept.
///
/// This is the single connection point for storage. To persist the choice,
/// override [appearanceStoreProvider] with a store backed by the settings
/// table. Nothing else has to change.
abstract interface class AppearanceStore {
  ThemeMode read();

  Future<void> write(ThemeMode mode);
}

/// Forgets the choice when the app closes.
class InMemoryAppearanceStore implements AppearanceStore {
  ThemeMode _mode = ThemeMode.system;

  @override
  ThemeMode read() => _mode;

  @override
  Future<void> write(ThemeMode mode) async => _mode = mode;
}

final appearanceStoreProvider = Provider<AppearanceStore>(
  (ref) => InMemoryAppearanceStore(),
);

/// The chosen appearance: system, light or dark.
final appearanceProvider = NotifierProvider<AppearanceNotifier, ThemeMode>(
  AppearanceNotifier.new,
);

class AppearanceNotifier extends Notifier<ThemeMode> {
  @override
  ThemeMode build() => ref.watch(appearanceStoreProvider).read();

  Future<void> select(ThemeMode mode) async {
    state = mode;
    await ref.read(appearanceStoreProvider).write(mode);
  }
}
