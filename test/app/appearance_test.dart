import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/app/app.dart';
import 'package:regula/app/appearance.dart';
import 'package:regula/ui/theme/regula_colors.dart';

class _FakeStore implements AppearanceStore {
  _FakeStore(this.mode);

  ThemeMode mode;

  @override
  ThemeMode read() => mode;

  @override
  Future<void> write(ThemeMode mode) async => this.mode = mode;
}

void main() {
  Future<ProviderContainer> pumpApp(
    WidgetTester tester,
    AppearanceStore store,
  ) async {
    final container = ProviderContainer(
      overrides: [appearanceStoreProvider.overrideWithValue(store)],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const RegulaApp()),
    );
    await tester.pumpAndSettle();
    return container;
  }

  Color background(WidgetTester tester) =>
      tester.element(find.byType(ColoredBox).last).colors.bg;

  testWidgets('system follows the device, light and dark override it', (
    tester,
  ) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

    final container = await pumpApp(tester, _FakeStore(ThemeMode.system));
    expect(container.read(appearanceProvider), ThemeMode.system);
    expect(background(tester), RegulaColors.dark.bg);

    await container.read(appearanceProvider.notifier).select(ThemeMode.light);
    await tester.pumpAndSettle();
    expect(background(tester), RegulaColors.light.bg);
    expect(SystemChrome.latestStyle?.statusBarIconBrightness, Brightness.dark);

    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    await container.read(appearanceProvider.notifier).select(ThemeMode.dark);
    await tester.pumpAndSettle();
    expect(background(tester), RegulaColors.dark.bg);
    expect(SystemChrome.latestStyle?.statusBarIconBrightness, Brightness.light);

    await container.read(appearanceProvider.notifier).select(ThemeMode.system);
    await tester.pumpAndSettle();
    expect(background(tester), RegulaColors.light.bg);
  });

  testWidgets('the choice is read from and written to the store', (
    tester,
  ) async {
    final store = _FakeStore(ThemeMode.dark);
    final container = await pumpApp(tester, store);
    expect(background(tester), RegulaColors.dark.bg);

    await container.read(appearanceProvider.notifier).select(ThemeMode.light);
    expect(store.mode, ThemeMode.light);
    await tester.pumpAndSettle();
  });
}
