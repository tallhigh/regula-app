import 'package:flutter/widgets.dart';

extension ComponentText on TextStyle {
  /// This style in [color], with the letter spacing of the design.
  ///
  /// `RegulaText` leaves the spacing open, so a `Text` would take the 0.25 of
  /// the Material body style around it.
  TextStyle tinted(Color color, {FontWeight? weight}) =>
      copyWith(color: color, fontWeight: weight, letterSpacing: 0);
}
