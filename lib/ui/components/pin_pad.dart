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

  /// Empty dots are drawn up to this number.
  final int atLeast;

  @override
  Widget build(BuildContext context) {
    final ink = context.colors.ink;
    return Semantics(
      container: true,
      liveRegion: true,
      label: AppLocalizations.of(context).pinDigitsEntered(entered),
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: 18,
        runSpacing: 18,
        children: [
          for (var i = 0; i < math.max(entered, atLeast); i++)
            Container(
              width: 14,
              height: 14,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: i < entered ? ink : null,
                border: Border.all(color: ink, width: 2),
              ),
            ),
        ],
      ),
    );
  }
}

/// The number keys of `Lock`.
///
/// Used in place of a text field: no keyboard app sees the digits, nothing can
/// learn, fill in or copy them. The keys keep their order in every language.
class PinPad extends StatelessWidget {
  const PinPad({
    required this.onDigit,
    required this.onDelete,
    this.formatDigit = _latin,
    super.key,
  });

  /// Gets 0 to 9. Null while no digit is taken.
  final ValueChanged<int>? onDigit;

  final VoidCallback? onDelete;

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
      child: Text(formatDigit(digit)),
    );
    final rows = [
      for (var first = 1; first < 10; first += 3)
        [for (var i = first; i < first + 3; i++) digit(i)],
      [
        const SizedBox.shrink(),
        digit(0),
        _PinKey(
          semanticLabel: AppLocalizations.of(context).pinDeleteDigit,
          onTap: onDelete,
          child: const RegulaIcon(
            RegulaGlyph.backspace,
            semanticLabel: null,
            size: 26,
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
  });

  final String semanticLabel;
  final VoidCallback? onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Semantics(
      container: true,
      button: true,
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
