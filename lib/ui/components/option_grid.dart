import 'dart:math' as math;
import 'dart:ui' show SemanticsRole;

import 'package:material_ui/material_ui.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/ui/theme/regula_metrics.dart';

/// The width of the longest part of [text] that cannot break across lines.
double longestWordWidth(BuildContext context, String text, TextStyle style) =>
    _measure(
      context,
      text,
      style,
      (painter) => painter.minIntrinsicWidth,
    ).ceilToDouble();

/// The width of [text] on one line.
double lineWidth(BuildContext context, String text, TextStyle style) =>
    _measure(context, text, style, (painter) => painter.width);

double _measure(
  BuildContext context,
  String text,
  TextStyle style,
  double Function(TextPainter painter) read,
) {
  final painter = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
    locale: Localizations.maybeLocaleOf(context),
  )..layout();
  final width = read(painter);
  painter.dispose();
  return width;
}

/// A single choice between equally wide cells.
///
/// The cells share one row. When a cell would be narrower than a touch target
/// or than its longest word, they move to more rows.
class OptionGrid extends StatelessWidget {
  const OptionGrid({
    required this.semanticLabel,
    required this.labels,
    required this.labelStyle,
    required this.gap,
    required this.cellBuilder,
    super.key,
  });

  /// Names the group for the screen reader.
  final String semanticLabel;

  /// The visible text of each cell, used to find the smallest cell width.
  final List<String> labels;

  /// The widest style a label can have.
  final TextStyle labelStyle;

  final double gap;

  final Widget Function(int index) cellBuilder;

  @override
  Widget build(BuildContext context) {
    final count = labels.length;
    var smallest = RegulaSpace.touchTarget;
    for (final label in labels) {
      smallest = math.max(
        smallest,
        longestWordWidth(context, label, labelStyle) +
            2 * OptionCell.horizontalPadding,
      );
    }
    return Semantics(
      container: true,
      explicitChildNodes: true,
      role: SemanticsRole.radioGroup,
      label: semanticLabel,
      child: LayoutBuilder(
        builder: (context, constraints) {
          var columns = count;
          for (var rows = 1; rows <= count; rows++) {
            columns = (count / rows).ceil();
            final width =
                (constraints.maxWidth - gap * (columns - 1)) / columns;
            if (width >= smallest) break;
          }
          return Column(
            mainAxisSize: MainAxisSize.min,
            spacing: gap,
            children: [
              for (var start = 0; start < count; start += columns)
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: gap,
                    children: [
                      for (var i = start; i < start + columns; i++)
                        Expanded(
                          child: i < count
                              ? cellBuilder(i)
                              : const SizedBox.shrink(),
                        ),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// One cell of an [OptionGrid], read as a radio button.
class OptionCell extends StatelessWidget {
  const OptionCell({
    required this.selected,
    required this.onTap,
    required this.radius,
    required this.child,
    this.minHeight = 0,
    this.color = Colors.transparent,
    this.border = BorderSide.none,
    this.semanticLabel,
    this.clearable = true,
    super.key,
  });

  static const double horizontalPadding = 2;

  final bool selected;

  /// Null disables the cell.
  final VoidCallback? onTap;
  final double radius;

  /// The cell is never lower than a touch target.
  final double minHeight;

  final Color color;
  final BorderSide border;

  /// Replaces the text of [child] for the screen reader.
  final String? semanticLabel;

  /// Tapping the selected cell clears the choice.
  final bool clearable;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      inMutuallyExclusiveGroup: true,
      checked: selected,
      enabled: onTap == null ? false : null,
      label: semanticLabel,
      hint: selected && clearable
          ? AppLocalizations.of(context).clearSelectionHint
          : null,
      child: Material(
        color: color,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius),
          side: border,
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: math.max(minHeight, RegulaSpace.touchTarget),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: horizontalPadding,
                vertical: RegulaSpace.x4,
              ),
              child: ExcludeSemantics(
                excluding: semanticLabel != null,
                child: Center(child: child),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
