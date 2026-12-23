import 'package:material_ui/material_ui.dart';

/// Colors from `design/tokens.json`. Screens read them with `context.colors`
/// and never hard-code a color.
///
/// Red is only for bleeding, errors and deletion. Blue is only for symptoms.
/// Color never carries a meaning alone: pair it with text or a shape.
@immutable
class RegulaColors extends ThemeExtension<RegulaColors> {
  const RegulaColors({
    required this.bg,
    required this.card,
    required this.ink,
    required this.sub,
    required this.line,
    required this.tick,
    required this.blood,
    required this.bloodSoft,
    required this.blue,
    required this.blueSoft,
    required this.ochre,
    required this.ochreSoft,
    required this.btn,
    required this.onBtn,
    required this.onBlood,
    required this.onBlue,
  });

  static const light = RegulaColors(
    bg: Color(0xFFF4F5F3),
    card: Color(0xFFFFFFFF),
    ink: Color(0xFF16171A),
    sub: Color(0xFF5A5C63),
    line: Color(0xFFDCDDD8),
    tick: Color(0xFFA9ABA8),
    blood: Color(0xFFB9202F),
    bloodSoft: Color(0xFFF6DFE0),
    blue: Color(0xFF2B54C9),
    blueSoft: Color(0xFFE1E8FB),
    ochre: Color(0xFF855600),
    ochreSoft: Color(0xFFF5E8CB),
    btn: Color(0xFF16171A),
    onBtn: Color(0xFFFFFFFF),
    onBlood: Color(0xFFFFFFFF),
    onBlue: Color(0xFFFFFFFF),
  );

  static const dark = RegulaColors(
    bg: Color(0xFF101114),
    card: Color(0xFF1C1D22),
    ink: Color(0xFFF2F2EF),
    sub: Color(0xFFA8AAB2),
    line: Color(0xFF33353D),
    tick: Color(0xFF6A6D76),
    blood: Color(0xFFFF7479),
    bloodSoft: Color(0xFF472429),
    blue: Color(0xFF95ACFF),
    blueSoft: Color(0xFF28325C),
    ochre: Color(0xFFEABB62),
    ochreSoft: Color(0xFF43361C),
    btn: Color(0xFFF2F2EF),
    onBtn: Color(0xFF16171A),
    onBlood: Color(0xFF24090B),
    onBlue: Color(0xFF0D1530),
  );

  /// Screen background.
  final Color bg;

  /// Card and sheet surface.
  final Color card;

  /// Primary text.
  final Color ink;

  /// Secondary text.
  final Color sub;

  /// Separators and borders.
  final Color line;

  /// Ruler ticks. Not for text.
  final Color tick;

  /// Bleeding, errors and deletion only.
  final Color blood;

  /// Expected range and bleeding tint.
  final Color bloodSoft;

  /// Symptoms only.
  final Color blue;

  /// Symptom tint.
  final Color blueSoft;

  /// Notices.
  final Color ochre;

  /// Notice tint.
  final Color ochreSoft;

  /// Primary button fill.
  final Color btn;

  /// Text on [btn].
  final Color onBtn;

  /// Text on [blood].
  final Color onBlood;

  /// Text on [blue].
  final Color onBlue;

  @override
  RegulaColors copyWith({
    Color? bg,
    Color? card,
    Color? ink,
    Color? sub,
    Color? line,
    Color? tick,
    Color? blood,
    Color? bloodSoft,
    Color? blue,
    Color? blueSoft,
    Color? ochre,
    Color? ochreSoft,
    Color? btn,
    Color? onBtn,
    Color? onBlood,
    Color? onBlue,
  }) {
    return RegulaColors(
      bg: bg ?? this.bg,
      card: card ?? this.card,
      ink: ink ?? this.ink,
      sub: sub ?? this.sub,
      line: line ?? this.line,
      tick: tick ?? this.tick,
      blood: blood ?? this.blood,
      bloodSoft: bloodSoft ?? this.bloodSoft,
      blue: blue ?? this.blue,
      blueSoft: blueSoft ?? this.blueSoft,
      ochre: ochre ?? this.ochre,
      ochreSoft: ochreSoft ?? this.ochreSoft,
      btn: btn ?? this.btn,
      onBtn: onBtn ?? this.onBtn,
      onBlood: onBlood ?? this.onBlood,
      onBlue: onBlue ?? this.onBlue,
    );
  }

  @override
  RegulaColors lerp(RegulaColors? other, double t) {
    if (other == null) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return RegulaColors(
      bg: mix(bg, other.bg),
      card: mix(card, other.card),
      ink: mix(ink, other.ink),
      sub: mix(sub, other.sub),
      line: mix(line, other.line),
      tick: mix(tick, other.tick),
      blood: mix(blood, other.blood),
      bloodSoft: mix(bloodSoft, other.bloodSoft),
      blue: mix(blue, other.blue),
      blueSoft: mix(blueSoft, other.blueSoft),
      ochre: mix(ochre, other.ochre),
      ochreSoft: mix(ochreSoft, other.ochreSoft),
      btn: mix(btn, other.btn),
      onBtn: mix(onBtn, other.onBtn),
      onBlood: mix(onBlood, other.onBlood),
      onBlue: mix(onBlue, other.onBlue),
    );
  }
}

extension RegulaColorsContext on BuildContext {
  RegulaColors get colors => Theme.of(this).extension<RegulaColors>()!;
}
