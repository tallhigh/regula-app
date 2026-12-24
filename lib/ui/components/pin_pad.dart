import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/ui/components/regula_icon.dart';
import 'package:regula/ui/theme/regula_colors.dart';
import 'package:regula/ui/theme/regula_text.dart';

/// How many digits have been entered. Never says which.
class PinDots extends StatelessWidget {
  const PinDots({required this.entered, required this.atLeast, super.key});

  final int entered;

  /// Empty dots are drawn up to this number. Zero where a PIN is asked for:
  /// empty dots would tell how long it is.
  final int atLeast;

  static const double _size = 14;

  @override
  Widget build(BuildContext context) {
    final ink = context.colors.ink;
    return Semantics(
      container: true,
      liveRegion: true,
      label: AppLocalizations.of(context).pinDigitsEntered(entered),
      // Nothing moves when the first digit comes.
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: _size),
        child: Wrap(
          alignment: WrapAlignment.center,
          spacing: 18,
          runSpacing: 18,
          children: [
            for (var i = 0; i < math.max(entered, atLeast); i++)
              Container(
                width: _size,
                height: _size,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: i < entered ? ink : null,
                  border: Border.all(color: ink, width: 2),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The key at the lower left of a [PinPad].
class PinCorner {
  /// Hands in the PIN.
  const PinCorner.confirm({required this.label, required this.onTap})
    : _glyph = RegulaGlyph.check;

  /// Asks for the face or the finger.
  const PinCorner.biometrics({required this.label, required this.onTap})
    : _glyph = RegulaGlyph.face;

  /// For the screen reader.
  final String label;

  final VoidCallback? onTap;
  final RegulaGlyph _glyph;
}

/// The number keys of `Lock`.
///
/// Used in place of a text field: no keyboard app sees the digits, nothing can
/// learn, fill in or copy them. The keys keep their order in every language.
class PinPad extends StatelessWidget {
  const PinPad({
    required this.onDigit,
    required this.onDelete,
    this.corner,
    this.formatDigit = _latin,
    super.key,
  });

  /// Gets 0 to 9. Null while no digit is taken.
  final ValueChanged<int>? onDigit;

  final VoidCallback? onDelete;

  /// Empty if null.
  final PinCorner? corner;

  /// Writes a digit the way the language does.
  final String Function(int digit) formatDigit;

  static const double _key = 78;
  static const double _gap = 26;

  static String _latin(int digit) => '$digit';

  @override
  Widget build(BuildContext context) {
    final onDigit = this.onDigit;
    Widget digit(int digit) => _PinKey(
      semanticLabel: formatDigit(digit),
      onTap: onDigit == null ? null : () => onDigit(digit),
      isDigit: true,
      child: Text(formatDigit(digit)),
    );
    final rows = [
      for (var first = 1; first < 10; first += 3)
        [for (var i = first; i < first + 3; i++) digit(i)],
      [
        if (corner case final corner?)
          _PinKey(
            semanticLabel: corner.label,
            onTap: corner.onTap,
            child: RegulaIcon(
              corner._glyph,
              semanticLabel: null,
              size: 30,
              color: corner.onTap == null ? context.colors.sub : null,
            ),
          )
        else
          const SizedBox.shrink(),
        digit(0),
        _PinKey(
          semanticLabel: AppLocalizations.of(context).pinDeleteDigit,
          onTap: onDelete,
          child: RegulaIcon(
            RegulaGlyph.backspace,
            semanticLabel: null,
            size: 26,
            color: onDelete == null ? context.colors.sub : null,
          ),
        ),
      ],
    ];
    return Directionality(
      textDirection: TextDirection.ltr,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final size = math.min(_key, (constraints.maxWidth - 2 * _gap) / 3);
          return Column(
            mainAxisSize: MainAxisSize.min,
            spacing: 16,
            children: [
              for (final row in rows)
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  spacing: _gap,
                  children: [
                    for (final key in row)
                      SizedBox.square(dimension: size, child: key),
                  ],
                ),
            ],
          );
        },
      ),
    );
  }
}

class _PinKey extends StatelessWidget {
  const _PinKey({
    required this.semanticLabel,
    required this.onTap,
    required this.child,
    this.isDigit = false,
  });

  final String semanticLabel;
  final VoidCallback? onTap;

  /// Makes it a key of a keyboard for the screen reader. What is spoken while
  /// typing then follows the settings of the system.
  final bool isDigit;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Semantics(
      container: true,
      button: true,
      keyboardKey: isDigit ? true : null,
      enabled: onTap != null,
      label: semanticLabel,
      child: Material(
        color: colors.card,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ExcludeSemantics(
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: DefaultTextStyle(
                  style: RegulaText.pinKey.copyWith(
                    color: onTap == null ? colors.sub : colors.ink,
                  ),
                  child: child,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
