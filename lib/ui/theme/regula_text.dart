import 'package:flutter/widgets.dart';

/// Font families bundled in `assets/fonts`.
abstract final class RegulaFonts {
  static const String sans = 'IBM Plex Sans';

  /// Used glyph by glyph when [sans] has no shape for a character. Chinese,
  /// Japanese and Korean are left out, so they reach the system font.
  static const List<String> fallback = [
    'IBM Plex Sans Arabic',
    'IBM Plex Sans Hebrew',
    'IBM Plex Sans Thai',
    'IBM Plex Sans Devanagari',
  ];
}

/// Type scale from `design/png/System.png` and the sizes in `design/html`.
///
/// Styles carry no color. Text inherits `ink` from the theme, any other color
/// comes from `context.colors`.
///
/// Every style sets its letter spacing. Left open, it would come from the
/// Material text styles, which are not zero.
abstract final class RegulaText {
  /// The cycle day number.
  static const TextStyle display = TextStyle(
    fontFamily: RegulaFonts.sans,
    fontFamilyFallback: RegulaFonts.fallback,
    fontSize: 116,
    fontWeight: FontWeight.w600,
    height: 0.86,
    letterSpacing: -5.8,
    leadingDistribution: TextLeadingDistribution.even,
  );

  /// A large number inside a card.
  static const TextStyle figure = TextStyle(
    fontFamily: RegulaFonts.sans,
    fontFamilyFallback: RegulaFonts.fallback,
    fontSize: 44,
    fontWeight: FontWeight.w600,
    height: 1,
    letterSpacing: 0,
    leadingDistribution: TextLeadingDistribution.even,
  );

  /// The heading of `Onboarding-1`. Screens take it from the theme, as
  /// `headlineLarge`.
  static const TextStyle hero = TextStyle(
    fontFamily: RegulaFonts.sans,
    fontFamilyFallback: RegulaFonts.fallback,
    fontSize: 40,
    fontWeight: FontWeight.w600,
    height: 1.1,
    letterSpacing: -1.2,
    leadingDistribution: TextLeadingDistribution.even,
  );

  /// Screen title.
  static const TextStyle title = TextStyle(
    fontFamily: RegulaFonts.sans,
    fontFamilyFallback: RegulaFonts.fallback,
    fontSize: 32,
    fontWeight: FontWeight.w600,
    height: 1.1,
    letterSpacing: -0.64,
    leadingDistribution: TextLeadingDistribution.even,
  );

  /// A digit on the PIN pad.
  static const TextStyle pinKey = TextStyle(
    fontFamily: RegulaFonts.sans,
    fontFamilyFallback: RegulaFonts.fallback,
    fontSize: 30,
    fontWeight: FontWeight.w500,
    height: 1.4,
    letterSpacing: 0,
    leadingDistribution: TextLeadingDistribution.even,
  );

  /// The value of a stepper, for example a sleep duration in `Log`.
  static const TextStyle value = TextStyle(
    fontFamily: RegulaFonts.sans,
    fontFamilyFallback: RegulaFonts.fallback,
    fontSize: 24,
    fontWeight: FontWeight.w600,
    height: 1.4,
    letterSpacing: 0,
    leadingDistribution: TextLeadingDistribution.even,
  );

  /// Section heading, large.
  static const TextStyle sectionLarge = TextStyle(
    fontFamily: RegulaFonts.sans,
    fontFamilyFallback: RegulaFonts.fallback,
    fontSize: 20,
    fontWeight: FontWeight.w600,
    height: 1.4,
    letterSpacing: 0,
    leadingDistribution: TextLeadingDistribution.even,
  );

  /// Section heading and card heading.
  static const TextStyle section = TextStyle(
    fontFamily: RegulaFonts.sans,
    fontFamilyFallback: RegulaFonts.fallback,
    fontSize: 18,
    fontWeight: FontWeight.w600,
    height: 1.4,
    letterSpacing: 0,
    leadingDistribution: TextLeadingDistribution.even,
  );

  /// Button label and small heading.
  static const TextStyle button = TextStyle(
    fontFamily: RegulaFonts.sans,
    fontFamilyFallback: RegulaFonts.fallback,
    fontSize: 17,
    fontWeight: FontWeight.w600,
    height: 1.4,
    letterSpacing: 0,
    leadingDistribution: TextLeadingDistribution.even,
  );

  /// Body text, large.
  static const TextStyle bodyLarge = TextStyle(
    fontFamily: RegulaFonts.sans,
    fontFamilyFallback: RegulaFonts.fallback,
    fontSize: 17,
    fontWeight: FontWeight.w400,
    height: 1.4,
    letterSpacing: 0,
    leadingDistribution: TextLeadingDistribution.even,
  );

  /// Body text.
  static const TextStyle body = TextStyle(
    fontFamily: RegulaFonts.sans,
    fontFamilyFallback: RegulaFonts.fallback,
    fontSize: 16,
    fontWeight: FontWeight.w400,
    height: 1.4,
    letterSpacing: 0,
    leadingDistribution: TextLeadingDistribution.even,
  );

  /// Body text, small.
  static const TextStyle bodySmall = TextStyle(
    fontFamily: RegulaFonts.sans,
    fontFamilyFallback: RegulaFonts.fallback,
    fontSize: 15,
    fontWeight: FontWeight.w400,
    height: 1.4,
    letterSpacing: 0,
    leadingDistribution: TextLeadingDistribution.even,
  );

  /// Supporting note under a heading or a chart.
  static const TextStyle note = TextStyle(
    fontFamily: RegulaFonts.sans,
    fontFamilyFallback: RegulaFonts.fallback,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    height: 1.4,
    letterSpacing: 0,
    leadingDistribution: TextLeadingDistribution.even,
  );

  /// Small label. Nothing except [tab] is smaller than this.
  static const TextStyle label = TextStyle(
    fontFamily: RegulaFonts.sans,
    fontFamilyFallback: RegulaFonts.fallback,
    fontSize: 13,
    fontWeight: FontWeight.w500,
    height: 1.4,
    letterSpacing: 0,
    leadingDistribution: TextLeadingDistribution.even,
  );

  /// Tab bar label and ruler numbers.
  static const TextStyle tab = TextStyle(
    fontFamily: RegulaFonts.sans,
    fontFamilyFallback: RegulaFonts.fallback,
    fontSize: 12,
    fontWeight: FontWeight.w500,
    height: 1.4,
    letterSpacing: 0,
    leadingDistribution: TextLeadingDistribution.even,
  );
}
