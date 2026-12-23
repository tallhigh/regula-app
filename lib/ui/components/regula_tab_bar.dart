import 'dart:math' as math;
import 'dart:ui' show SemanticsRole;

import 'package:material_ui/material_ui.dart';
import 'package:regula/ui/components/option_grid.dart' show longestWordWidth;
import 'package:regula/ui/components/regula_icon.dart';
import 'package:regula/ui/theme/regula_colors.dart';
import 'package:regula/ui/theme/regula_metrics.dart';
import 'package:regula/ui/theme/regula_text.dart';

class RegulaTab {
  const RegulaTab(this.glyph, this.label);

  final RegulaGlyph glyph;
  final String label;
}

/// The bar at the bottom of the main screens.
///
/// The selected tab has thicker lines and a bolder label, not only another
/// color. Tabs are equally wide. When a label does not fit, it takes room from
/// the shorter ones, and after that the tabs move to more rows.
class RegulaTabBar extends StatelessWidget {
  const RegulaTabBar({
    required this.semanticLabel,
    required this.tabs,
    required this.selected,
    required this.onSelected,
    super.key,
  });

  /// Names the bar for the screen reader.
  final String semanticLabel;

  final List<RegulaTab> tabs;
  final int selected;
  final ValueChanged<int> onSelected;

  static const double _labelPadding = 2;

  /// The design leaves the line height of these labels to the font.
  static final _style = RegulaText.tab.copyWith(height: 1.2);
  static final _selectedStyle = _style.copyWith(fontWeight: FontWeight.w600);

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    // Measured in the bold style, so a selection never moves the tabs.
    final widths = [
      for (final tab in tabs)
        math.max(
          RegulaSpace.touchTarget,
          longestWordWidth(context, tab.label, _selectedStyle) +
              2 * _labelPadding,
        ),
    ];
    return Semantics(
      container: true,
      explicitChildNodes: true,
      role: SemanticsRole.tabBar,
      label: semanticLabel,
      child: Material(
        color: colors.card,
        shape: Border(top: BorderSide(color: colors.line)),
        child: SafeArea(
          top: false,
          // The top border is 1 wide. The bottom grows with the system bar.
          minimum: const EdgeInsets.fromLTRB(
            RegulaSpace.x8,
            RegulaSpace.x4 + 1,
            RegulaSpace.x8,
            RegulaSpace.x24 - 1,
          ),
          child: LayoutBuilder(
            builder: (context, constraints) =>
                _rows(widths, constraints.maxWidth),
          ),
        ),
      ),
    );
  }

  Widget _rows(List<double> widths, double room) {
    final count = tabs.length;
    final widest = widths.reduce(math.max);
    final spare = room - widths.reduce((a, b) => a + b);
    if (widest * count > room && spare >= 0) {
      return Row(
        children: [
          for (var i = 0; i < count; i++)
            SizedBox(width: widths[i] + spare / count, child: _tab(i)),
        ],
      );
    }
    var columns = count;
    for (var rows = 1; rows <= count; rows++) {
      columns = (count / rows).ceil();
      if (widest * columns <= room) break;
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var start = 0; start < count; start += columns)
          Row(
            children: [
              for (var i = start; i < start + columns; i++)
                Expanded(child: i < count ? _tab(i) : const SizedBox.shrink()),
            ],
          ),
      ],
    );
  }

  Widget _tab(int index) => RegulaTabButton(
    tab: tabs[index],
    index: index,
    count: tabs.length,
    selected: index == selected,
    onTap: () => onSelected(index),
  );
}

/// One tab of a [RegulaTabBar].
class RegulaTabButton extends StatelessWidget {
  const RegulaTabButton({
    required this.tab,
    required this.index,
    required this.count,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final RegulaTab tab;

  /// The place in the bar, read after the name.
  final int index;
  final int count;

  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final color = selected ? colors.ink : colors.sub;
    final style = selected ? RegulaTabBar._selectedStyle : RegulaTabBar._style;
    final position = MaterialLocalizations.of(context)
        .tabLabel(tabIndex: index + 1, tabCount: count);
    return Semantics(
      container: true,
      role: SemanticsRole.tab,
      button: true,
      selected: selected,
      label: [tab.label, position].join('\n'),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(RegulaRadius.option),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: RegulaTabBar._labelPadding,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              spacing: RegulaSpace.x4,
              children: [
                RegulaIcon(
                  tab.glyph,
                  semanticLabel: null,
                  size: 24,
                  color: color,
                  bold: selected,
                ),
                // Read as part of the label above.
                ExcludeSemantics(
                  child: Text(
                    tab.label,
                    textAlign: TextAlign.center,
                    style: style.copyWith(color: color),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
