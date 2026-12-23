import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/app/appearance.dart';
import 'package:regula/app/language.dart';
import 'package:regula/app/privacy_cover.dart';
import 'package:regula/app/router.dart';
import 'package:regula/app/session_scope.dart';
import 'package:regula/core/app_locales.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/ui/theme/regula_theme.dart';

/// The scope lies above [MaterialApp], so every opening and every lock starts
/// with a new one: navigator, overlay, snack bars, focus and scroll positions.
/// Nothing that can show a diary may be placed above it.
class RegulaApp extends StatelessWidget {
  const RegulaApp({super.key});

  @override
  Widget build(BuildContext context) =>
      const PrivacyCover(child: SessionScope(child: _App()));
}

class _App extends ConsumerWidget {
  const _App();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      debugShowCheckedModeBanner: false,
      onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
      locale: ref.watch(appLocaleProvider),
      supportedLocales: AppLocales.supported,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      theme: RegulaTheme.light,
      darkTheme: RegulaTheme.dark,
      themeMode: ref.watch(appearanceProvider),
      routerConfig: ref.watch(routerProvider),
      builder: (context, child) {
        // The chosen appearance can differ from the system one, so the status
        // bar icons follow the theme.
        final theme = Theme.of(context);
        final brightness = theme.brightness;
        final icons = brightness == Brightness.dark
            ? Brightness.light
            : Brightness.dark;
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle(
            statusBarBrightness: brightness,
            statusBarIconBrightness: icons,
            systemNavigationBarIconBrightness: icons,
          ),
          child: Theme(
            data: RegulaTheme.localized(theme, Localizations.localeOf(context)),
            child: child!,
          ),
        );
      },
    );
  }
}
