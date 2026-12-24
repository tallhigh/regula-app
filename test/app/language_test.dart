import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Theme;
import 'package:regula/app/app.dart';
import 'package:regula/app/language.dart';
import 'package:regula/core/app_locales.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/services/device_settings.dart';

import '../support/device_settings.dart';

class _FakeStore implements LanguageStore {
  _FakeStore(this.tag);

  String? tag;

  @override
  String? read() => tag;

  @override
  Future<void> write(String? tag) async => this.tag = tag;
}

void main() {
  void setDevice(WidgetTester tester, List<Locale> locales) {
    tester.platformDispatcher
      ..localeTestValue = locales.first
      ..localesTestValue = locales;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
  }

  Future<ProviderContainer> pumpApp(
    WidgetTester tester, [
    LanguageStore? store,
  ]) async {
    final container = ProviderContainer(
      overrides: [
        deviceSettingsProvider.overrideWithValue(MemoryDeviceSettings()),
        if (store != null) languageStoreProvider.overrideWithValue(store),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const RegulaApp()),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    return container;
  }

  BuildContext screen(WidgetTester tester) =>
      tester.element(find.byType(ColoredBox).last);

  for (final locale in AppLocales.supported) {
    final tag = locale.toLanguageTag();
    testWidgets('opens in $tag, missing messages are English', (tester) async {
      setDevice(tester, [locale]);
      await pumpApp(tester);

      final context = screen(tester);
      expect(Localizations.localeOf(context), locale);
      expect(
        Directionality.of(context),
        tag == 'ar' || tag == 'he' ? TextDirection.rtl : TextDirection.ltr,
      );

      final l10n = AppLocalizations.of(context);
      expect(l10n.localeName, locale.toString());
      expect(l10n.appTitle, 'Regula');
      expect(l10n.dayCount(28), tag == 'tr' ? '28 gün' : '28 days');
    });
  }

  testWidgets('the choice overrides the device and can go back to it', (
    tester,
  ) async {
    setDevice(tester, [const Locale('de', 'DE')]);
    final store = _FakeStore(null);
    final container = await pumpApp(tester, store);
    final notifier = container.read(languageProvider.notifier);
    expect(Localizations.localeOf(screen(tester)).toString(), 'de');

    await notifier.select(AppLocales.fromTag('zh-Hant'));
    await tester.pumpAndSettle();
    expect(Localizations.localeOf(screen(tester)).toString(), 'zh_Hant');
    expect(store.tag, 'zh-Hant');

    await notifier.select(const Locale('ar'));
    await tester.pumpAndSettle();
    expect(Directionality.of(screen(tester)), TextDirection.rtl);

    await notifier.select(null);
    await tester.pumpAndSettle();
    expect(Localizations.localeOf(screen(tester)).toString(), 'de');
    expect(store.tag, isNull);
  });

  testWidgets('a stored choice is used on start, an unknown one is not', (
    tester,
  ) async {
    setDevice(tester, [const Locale('fr')]);
    final known = await pumpApp(tester, _FakeStore('tr'));
    expect(known.read(appLocaleProvider), const Locale('tr'));

    await tester.pumpWidget(const SizedBox());
    final unknown = await pumpApp(tester, _FakeStore('xx'));
    expect(unknown.read(languageProvider), isNull);
    expect(unknown.read(appLocaleProvider), const Locale('fr'));
  });

  testWidgets('a device change is followed while the app runs', (tester) async {
    setDevice(tester, [const Locale('en', 'US')]);
    final container = await pumpApp(tester);
    int firstDay() => container.read(regionalFormatProvider).firstDayOfWeek;
    expect(firstDay(), DateTime.sunday);

    // Only the region changes.
    setDevice(tester, [const Locale('en', 'GB')]);
    await tester.pumpAndSettle();
    expect(firstDay(), DateTime.monday);

    setDevice(tester, [const Locale('tr', 'TR')]);
    await tester.pumpAndSettle();
    expect(Localizations.localeOf(screen(tester)), const Locale('tr'));
  });

  testWidgets('the region is found behind a per-app language without one', (
    tester,
  ) async {
    setDevice(tester, [const Locale('en'), const Locale('tr', 'TR')]);
    final container = await pumpApp(tester);
    expect(container.read(appLocaleProvider), const Locale('en'));
    expect(
      container.read(regionalFormatProvider).firstDayOfWeek,
      DateTime.monday,
    );
  });

  testWidgets('joined scripts get no letter spacing, others keep it', (
    tester,
  ) async {
    setDevice(tester, [const Locale('en')]);
    final container = await pumpApp(tester);
    final notifier = container.read(languageProvider.notifier);

    for (final locale in AppLocales.supported) {
      await notifier.select(locale);
      await tester.pumpAndSettle();
      final t = Theme.of(screen(tester)).textTheme;
      final spacing = {
        for (final style in [
          t.displayLarge, t.displayMedium, t.displaySmall, t.headlineLarge, //
          t.headlineMedium, t.headlineSmall, t.titleLarge, t.titleMedium,
          t.titleSmall, t.bodyLarge, t.bodyMedium, t.bodySmall, t.labelLarge,
          t.labelMedium, t.labelSmall,
        ])
          style!.letterSpacing,
      };
      if (locale.languageCode == 'ar' || locale.languageCode == 'hi') {
        expect(spacing, {0}, reason: '$locale');
      } else {
        expect(t.displayLarge!.letterSpacing, -5.8, reason: '$locale');
        expect(t.displaySmall!.letterSpacing, -0.64, reason: '$locale');
      }
    }
  });

  testWidgets('digits keep their order in a right to left line', (
    tester,
  ) async {
    setDevice(tester, [const Locale('ar', 'EG')]);
    final container = await pumpApp(tester);
    final number = container.read(regionalFormatProvider).number(29);
    final painter = TextPainter(
      text: TextSpan(text: 'يوم $number'),
      textDirection: Directionality.of(screen(tester)),
    )..layout();
    addTearDown(painter.dispose);
    double left(int i) => painter
        .getBoxesForSelection(TextSelection(baseOffset: i, extentOffset: i + 1))
        .single
        .left;

    expect(number, '29');
    // "2" is left of "9", and the number is left of the word.
    expect(left(4), lessThan(left(5)));
    expect(left(5), lessThan(left(0)));
  });
}
