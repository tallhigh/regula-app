import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:regula/domain/ruler/ruler_data.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/ui/ruler/cycle_ruler.dart';
import 'package:regula/ui/ruler/ruler_sentence.dart';
import 'package:regula/ui/theme/regula_colors.dart';
import 'package:regula/ui/theme/regula_metrics.dart';
import 'package:regula/ui/theme/regula_text.dart';

/// One cycle in a [CycleRulerStack].
class CycleRulerRow {
  const CycleRulerRow({
    required this.data,
    required this.leading,
    required this.trailing,
    this.semanticsLabel,
  });

  final CycleRulerData data;

  /// Start date of the cycle, formatted by the caller. Also part of the
  /// screen reader sentence.
  final String leading;

  /// Cycle length, formatted by the caller.
  final String trailing;

  /// Describes the whole row. [leading] and [trailing] are not read out, so
  /// the sentence has to include what they say. Defaults to [rulerSentence]
  /// with [leading] as the start date, which needs a finished cycle.
  final RulerSemanticsLabel? semanticsLabel;
}

/// Cycles under each other. The longest one fills the width and all rows share
/// its scale, so their lengths can be compared by eye.
class CycleRulerStack extends StatelessWidget {
  const CycleRulerStack({required this.rows, super.key});

  static const double _rulerHeight = 38;

  final List<CycleRulerRow> rows;

  @override
  Widget build(BuildContext context) {
    final longest = rows.fold(0, (days, r) => math.max(days, r.data.dayCount));
    double gapAbove(int row) => row == 0 ? 0 : RegulaSpace.x4;

    return Table(
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      // The text columns keep the design width and grow with larger text.
      columnWidths: const {
        0: MaxColumnWidth(FixedColumnWidth(52), IntrinsicColumnWidth()),
        1: FlexColumnWidth(),
        2: MaxColumnWidth(FixedColumnWidth(30), IntrinsicColumnWidth()),
      },
      children: [
        for (final (i, row) in rows.indexed)
          TableRow(
            children: [
              ExcludeSemantics(
                child: Padding(
                  padding: EdgeInsetsDirectional.only(
                    top: gapAbove(i),
                    end: RegulaSpace.x4,
                  ),
                  child: Text(
                    row.leading,
                    softWrap: false,
                    style: RegulaText.label.copyWith(
                      letterSpacing: 0,
                      color: context.colors.sub,
                    ),
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.only(top: gapAbove(i)),
                child: CycleRuler(
                  data: row.data,
                  semanticsLabel:
                      row.semanticsLabel ??
                      (summary) => rulerSentence(
                        AppLocalizations.of(context),
                        summary,
                        startDate: row.leading,
                      ),
                  height: _rulerHeight,
                  scaleDays: longest,
                  showDayNumbers: false,
                ),
              ),
              ExcludeSemantics(
                child: Padding(
                  padding: EdgeInsetsDirectional.only(
                    top: gapAbove(i),
                    start: RegulaSpace.x4,
                  ),
                  child: Text(
                    row.trailing,
                    softWrap: false,
                    textAlign: TextAlign.end,
                    style: RegulaText.body.copyWith(
                      letterSpacing: 0,
                      fontWeight: FontWeight.w600,
                      color: context.colors.ink,
                    ),
                  ),
                ),
              ),
            ],
          ),
      ],
    );
  }
}
