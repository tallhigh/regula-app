import 'package:material_ui/material_ui.dart';
import 'package:regula/ui/components/regula_icon.dart';
import 'package:regula/ui/theme/regula_colors.dart';
import 'package:regula/ui/theme/regula_text.dart';

/// The light and dark [ThemeData] built from the design tokens.
abstract final class RegulaTheme {
  static final ThemeData light = _build(RegulaColors.light, Brightness.light);
  static final ThemeData dark = _build(RegulaColors.dark, Brightness.dark);

  /// Languages whose letters join. Any letter spacing breaks the joins.
  static const _joinedScripts = {'ar', 'hi'};

  /// [theme] adjusted to the script of [locale].
  static ThemeData localized(ThemeData theme, Locale locale) {
    if (!_joinedScripts.contains(locale.languageCode)) return theme;
    TextStyle? flat(TextStyle? style) => style?.copyWith(letterSpacing: 0);
    final t = theme.textTheme;
    return theme.copyWith(
      textTheme: TextTheme(
        displayLarge: flat(t.displayLarge),
        displayMedium: flat(t.displayMedium),
        displaySmall: flat(t.displaySmall),
        headlineLarge: flat(t.headlineLarge),
        headlineMedium: flat(t.headlineMedium),
        headlineSmall: flat(t.headlineSmall),
        titleLarge: flat(t.titleLarge),
        titleMedium: flat(t.titleMedium),
        titleSmall: flat(t.titleSmall),
        bodyLarge: flat(t.bodyLarge),
        bodyMedium: flat(t.bodyMedium),
        bodySmall: flat(t.bodySmall),
        labelLarge: flat(t.labelLarge),
        labelMedium: flat(t.labelMedium),
        labelSmall: flat(t.labelSmall),
      ),
    );
  }

  static ThemeData _build(RegulaColors colors, Brightness brightness) {
    // Every role is mapped by hand. Blue is left out on purpose, it belongs to
    // symptoms and must not reach a Material widget by default.
    final scheme = ColorScheme(
      brightness: brightness,
      primary: colors.btn,
      onPrimary: colors.onBtn,
      primaryContainer: colors.card,
      onPrimaryContainer: colors.ink,
      secondary: colors.btn,
      onSecondary: colors.onBtn,
      secondaryContainer: colors.card,
      onSecondaryContainer: colors.ink,
      tertiary: colors.btn,
      onTertiary: colors.onBtn,
      tertiaryContainer: colors.card,
      onTertiaryContainer: colors.ink,
      error: colors.blood,
      onError: colors.onBlood,
      errorContainer: colors.bloodSoft,
      onErrorContainer: colors.ink,
      surface: colors.bg,
      onSurface: colors.ink,
      onSurfaceVariant: colors.sub,
      surfaceDim: colors.bg,
      surfaceBright: colors.card,
      surfaceContainerLowest: colors.card,
      surfaceContainerLow: colors.card,
      surfaceContainer: colors.card,
      surfaceContainerHigh: colors.card,
      surfaceContainerHighest: colors.card,
      surfaceTint: Colors.transparent,
      outline: colors.line,
      outlineVariant: colors.line,
      inverseSurface: colors.btn,
      onInverseSurface: colors.onBtn,
      inversePrimary: colors.onBtn,
      // Surfaces differ by fill. The design has no shadows.
      shadow: Colors.transparent,
    );

    return ThemeData(
      colorScheme: scheme,
      scaffoldBackgroundColor: colors.bg,
      dividerColor: colors.line,
      fontFamily: RegulaFonts.sans,
      fontFamilyFallback: RegulaFonts.fallback,
      textTheme: _textTheme.apply(
        bodyColor: colors.ink,
        displayColor: colors.ink,
      ),
      // The icon font of Material is not part of the app. The license page of
      // Flutter has a back button.
      actionIconTheme: ActionIconThemeData(
        backButtonIconBuilder: (_) =>
            const RegulaIcon(RegulaGlyph.back, semanticLabel: null),
      ),
      extensions: [colors],
    );
  }

  static const TextTheme _textTheme = TextTheme(
    displayLarge: RegulaText.display,
    displayMedium: RegulaText.figure,
    displaySmall: RegulaText.title,
    headlineLarge: RegulaText.hero,
    headlineMedium: RegulaText.title,
    headlineSmall: RegulaText.sectionLarge,
    titleLarge: RegulaText.sectionLarge,
    titleMedium: RegulaText.section,
    titleSmall: RegulaText.button,
    bodyLarge: RegulaText.bodyLarge,
    bodyMedium: RegulaText.body,
    bodySmall: RegulaText.note,
    labelLarge: RegulaText.button,
    labelMedium: RegulaText.label,
    labelSmall: RegulaText.tab,
  );
}
