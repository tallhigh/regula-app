import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:regula/domain/ruler/ruler_data.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/ui/components/option_grid.dart' show lineWidth;
import 'package:regula/ui/ruler/cycle_ruler.dart';
import 'package:regula/ui/ruler/ruler_sentence.dart';
import 'package:regula/ui/theme/regula_colors.dart';
import 'package:regula/ui/theme/regula_metrics.dart';
import 'package:regula/ui/theme/regula_text.dart';

/// One finished cycle in a [CycleRulerStack].
class CycleRulerRow {
  const CycleRulerRow({
    required CycleRulerData this.data,
    required this.leading,
    required this.trailing,
    this.semanticsLabel,
  }) : _spoken = null;

  /// A cycle that is too long to draw. A short text takes the place of the
  /// ruler. [semanticsLabel] is read for the whole row.
  const CycleRulerRow.notDrawn({
    required this.leading,
    required this.trailing,
    required String semanticsLabel,
  }) : data = null,
       _spoken = semanticsLabel,
       semanticsLabel = null;

  /// Null if there is no drawing.
  final CycleRulerData? data;

  /// Start date of the cycle, formatted by the caller. Also part of the
  /// screen reader sentence.
  final String leading;

  /// Cycle length, formatted by the caller.
  final String trailing;

  /// Describes the whole row. [leading] and [trailing] are not read out, so
  /// the sentence has to include what they say. Defaults to [rulerSentence]
  /// with [leading] as the start date.
  final RulerSemanticsLabel? semanticsLabel;

  final String? _spoken;
}

/// Finished cycles under each other. All rows share one scale, so their lengths
/// can be compared by eye.
///
/// The longest cycle fills the width. One that would make the days of all the
/// others too narrow goes on in the next line instead, in the same scale. Such
/// a line always holds whole weeks, so the long ticks stay at every 7th day.
class CycleRulerStack extends StatelessWidget {
  const CycleRulerStack({required this.rows, super.key});

  static const double _rulerHeight = 38;

  /// Free space at both ends of a ruler, as in `RulerGeometry`.
  static const double _edges = 8;

  /// A day never gets narrower than this.
  static const double _minPitch = 3;

  /// Days in a line if a cycle takes more than one. Only a scale, it says
  /// nothing about how long a cycle is.
  static const _minLine = 42;
  static const _maxLine = 63;

  final List<CycleRulerRow> rows;

  @override
  Widget build(BuildContext context) {
    assert(
      rows.every((row) => row.data?.today == null),
      'a running cycle has no length yet',
    );
    final colors = context.colors;
    final leadingStyle = RegulaText.label.copyWith(color: colors.sub);
    final trailingStyle = RegulaText.body.copyWith(
      fontWeight: FontWeight.w600,
      color: colors.ink,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        var leading = 52.0;
        var trailing = 30.0;
        for (final row in rows) {
          leading = math.max(
            leading,
            lineWidth(context, row.leading, leadingStyle) + RegulaSpace.x4,
          );
          trailing = math.max(
            trailing,
            lineWidth(context, row.trailing, trailingStyle) + RegulaSpace.x4,
          );
        }
        final width = constraints.maxWidth;
        final beside = width - leading - trailing;
        // With large text on a small phone the date and the length move above
        // the ruler.
        final isBeside = beside >= _edges + _minLine * _minPitch;
        final scale = _scaleFor(isBeside ? beside : width);

        Widget text(String text, TextStyle style, {TextAlign? align}) =>
            ExcludeSemantics(
              child: Text(
                text,
                softWrap: false,
                textAlign: align,
                style: style,
              ),
            );
        final wraps = rows.any((row) => (row.data?.dayCount ?? 0) > scale);
        final List<Widget> children = [
          for (final row in rows)
            if (isBeside)
              Row(
                // Beside the first line of a cycle that has more than one.
                crossAxisAlignment: (row.data?.dayCount ?? 0) > scale
                    ? CrossAxisAlignment.start
                    : CrossAxisAlignment.center,
                children: [
                  _besideRuler(
                    leading,
                    AlignmentDirectional.centerStart,
                    text(row.leading, leadingStyle),
                  ),
                  Expanded(child: _ruler(context, row, scale)),
                  _besideRuler(
                    trailing,
                    AlignmentDirectional.centerEnd,
                    text(row.trailing, trailingStyle, align: TextAlign.end),
                  ),
                ],
              )
            else
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      text(row.leading, leadingStyle),
                      text(row.trailing, trailingStyle),
                    ],
                  ),
                  _ruler(context, row, scale),
                ],
              ),
          if (wraps)
            ExcludeSemantics(
              child: Text(
                AppLocalizations.of(context).rulerContinues,
                style: RegulaText.note.copyWith(color: colors.sub),
              ),
            ),
        ];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          spacing: isBeside ? RegulaSpace.x4 : RegulaSpace.x12,
          children: children,
        );
      },
    );
  }

  Widget _besideRuler(
    double width,
    AlignmentGeometry alignment,
    Widget child,
  ) => ConstrainedBox(
    constraints: BoxConstraints(
      minWidth: width,
      maxWidth: width,
      minHeight: _rulerHeight,
    ),
    child: Align(alignment: alignment, heightFactor: 1, child: child),
  );

  /// Days that fill a ruler of this [width].
  int _scaleFor(double width) {
    final lengths = [for (final row in rows) ?row.data?.dayCount];
    if (lengths.isEmpty) return _minLine;
    final fitting = ((width - _edges) / _minPitch / 7).floor() * 7;
    final most = math.max(7, math.min(_maxLine, fitting));
    final longest = lengths.reduce(math.max);
    if (longest <= most) return longest;
    // Close to the scale the others would have without the long ones. A little
    // more if that saves a line.
    final other = lengths
        .where((length) => length <= most)
        .fold(_minLine, math.max);
    var best = math.min(most, (other / 7).ceil() * 7);
    int linesOf(int scale) =>
        lengths.fold(0, (sum, length) => sum + (length / scale).ceil());
    for (var scale = best + 7; scale <= most; scale += 7) {
      if (linesOf(scale) < linesOf(best)) best = scale;
    }
    return best;
  }

  Widget _ruler(BuildContext context, CycleRulerRow row, int scale) {
    final l10n = AppLocalizations.of(context);
    final data = row.data;
    if (data == null) {
      return Semantics(
        container: true,
        label: row._spoken,
        excludeSemantics: true,
        child: Text(
          l10n.rulerNotDrawn,
          style: RegulaText.note.copyWith(color: context.colors.sub),
        ),
      );
    }
    String spoken(CycleRulerSummary summary) =>
        row.semanticsLabel?.call(summary) ??
        rulerSentence(l10n, summary, startDate: row.leading);
    CycleRuler line(CycleRulerData days) => CycleRuler(
      data: days,
      semanticsLabel: spoken,
      height: _rulerHeight,
      scaleDays: scale,
      showDayNumbers: false,
    );
    if (data.dayCount <= scale) return line(data);
    return Semantics(
      container: true,
      image: true,
      label: spoken(data.summary),
      excludeSemantics: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var before = 0; before < data.dayCount; before += scale)
            line(_part(data, before, scale)),
        ],
      ),
    );
  }

  /// The [count] days after the first [before] ones.
  static CycleRulerData _part(CycleRulerData data, int before, int count) {
    final end = math.min(data.dayCount, before + count);
    return CycleRulerData(
      dayCount: end - before,
      bleeding: [
        for (var day = before + 1; day <= end; day++) data.bleedingOn(day),
      ],
      symptoms: {
        for (final MapEntry(key: day, value: level) in data.symptoms.entries)
          if (day > before && day <= end) day - before: level,
      },
    );
  }
}
