import 'package:flutter/foundation.dart';

/// Corner radii from `design/tokens.json`.
abstract final class RegulaRadius {
  static const double card = 18;
  static const double button = 14;
  static const double option = 12;
  static const double chip = 22;

  /// Pain level and segment. In `design/html` but not in the token file.
  static const double cell = 10;
}

/// Spacing from `design/tokens.json`.
abstract final class RegulaSpace {
  static const double x4 = 4;
  static const double x8 = 8;
  static const double x12 = 12;
  static const double x16 = 16;
  static const double x20 = 20;
  static const double x24 = 24;

  /// Horizontal screen edge.
  static const double screen = 20;

  /// Inner padding of a card.
  static const double card = 18;

  /// Smallest side of a touch target in the design, which is drawn for iOS.
  static const double minTouch = 44;

  /// Smallest side of a touch target on this device. Android asks for 48.
  static double get touchTarget => switch (defaultTargetPlatform) {
    TargetPlatform.android || TargetPlatform.fuchsia => 48,
    _ => minTouch,
  };
}
