import 'package:material_ui/material_ui.dart';
import 'package:regula/app/routes.dart';
import 'package:regula/core/regional_format.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/records.dart';
import 'package:regula/features/period/period_texts.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/ui/components/list_group.dart';
import 'package:regula/ui/components/question_sheet.dart';
import 'package:regula/ui/components/regula_icon.dart';
import 'package:regula/ui/theme/regula_colors.dart';
import 'package:regula/ui/theme/regula_metrics.dart';
import 'package:regula/ui/theme/regula_text.dart';

/// The path of the screen the user chose: a new period or one of [periods],
/// newest first. Null if the user leaves.
///
/// Not built with `showRegulaSheet`, because years of periods need a list that
/// builds only what it shows.
Future<String?> showCalendarMenu(
  BuildContext context, {
  required RegionalFormat format,
  required Day today,
  required List<Period> periods,
}) => showModalBottomSheet<String>(
  context: context,
  useRootNavigator: true,
  isScrollControlled: true,
  useSafeArea: true,
  backgroundColor: context.colors.card,
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(
      top: Radius.circular(RegulaRadius.card),
    ),
  ),
  builder: (context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.colors;
    Widget heading(String text, TextStyle style) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: RegulaSpace.x16),
      child: Semantics(header: true, child: Text(text, style: style)),
    );
    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.7,
        ),
        child: ListView.builder(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(
            RegulaSpace.x4,
            RegulaSpace.x24,
            RegulaSpace.x4,
            RegulaSpace.x12,
          ),
          itemCount: periods.isEmpty ? 2 : periods.length + 3,
          itemBuilder: (context, i) => switch (i) {
            0 => heading(
              l10n.calendarMenu,
              RegulaText.sectionLarge.copyWith(color: colors.ink),
            ),
            1 => RegulaListRow(
              title: l10n.todayAddPeriod,
              icon: RegulaGlyph.plus,
              trailing: const RegulaIcon.chevron(),
              onTap: () => closeSheet(context, AppRoute.periodNew.path),
            ),
            2 => heading(
              l10n.calendarMenuPeriods,
              RegulaText.note.copyWith(
                fontWeight: FontWeight.w600,
                color: colors.sub,
              ),
            ),
            _ => _periodRow(
              context,
              datesText(
                l10n,
                format,
                periods[periods.length - i + 2].range,
                today,
              ),
              periods[periods.length - i + 2].id,
            ),
          },
        ),
      ),
    );
  },
);

Widget _periodRow(BuildContext context, String dates, int id) => RegulaListRow(
  title: dates,
  trailing: const RegulaIcon.chevron(),
  onTap: () => closeSheet(context, AppRoute.periodOf(id)),
);
