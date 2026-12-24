import 'package:material_ui/material_ui.dart';
import 'package:regula/domain/custom_labels.dart';
import 'package:regula/domain/label_catalog.dart';
import 'package:regula/domain/records.dart';
import 'package:regula/features/labels/label_texts.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/ui/components/list_group.dart';
import 'package:regula/ui/components/regula_button.dart';
import 'package:regula/ui/components/regula_icon.dart';
import 'package:regula/ui/components/regula_icon_button.dart';
import 'package:regula/ui/components/regula_text_field.dart';
import 'package:regula/ui/components/regula_top_bar.dart';
import 'package:regula/ui/theme/regula_colors.dart';
import 'package:regula/ui/theme/regula_metrics.dart';
import 'package:regula/ui/theme/regula_text.dart';

/// The labels of [group] that have a name in this app version, in their order.
List<Label> labelsOf(
  AppLocalizations l10n,
  List<Label> labels,
  LabelGroup group,
) => [
  for (final label in labels)
    if (label.group == group.name && labelText(l10n, label) != null) label,
];

/// How the label screen looks. It keeps nothing and writes nothing.
class LabelsView extends StatelessWidget {
  const LabelsView({
    required this.labels,
    required this.search,
    required this.scroll,
    required this.isArranging,
    required this.readFailed,
    required this.isSlow,
    required this.room,
    required this.bar,
    required this.onReadAgain,
    required this.onAdd,
    required this.onArrange,
    required this.onEnabled,
    required this.onMove,
    required this.onChange,
    super.key,
  });

  /// All labels in their order. Null while the diary is read, or if that
  /// failed.
  final List<Label>? labels;

  final TextEditingController search;
  final ScrollController scroll;

  /// Whether the rows have buttons instead of a switch.
  final bool isArranging;

  final bool readFailed;
  final bool isSlow;

  /// Below the list: how many labels can still be added.
  final Widget room;

  /// A short message below everything. Null if there is none.
  final Widget? bar;

  final VoidCallback onReadAgain;
  final VoidCallback onAdd;
  final ValueChanged<bool> onArrange;
  final void Function(Label label, bool enabled) onEnabled;

  /// Moves a label one place up (-1) or down (1).
  final void Function(Label label, int by) onMove;

  /// Renames or deletes a custom label.
  final ValueChanged<Label> onChange;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.colors;
    final labels = this.labels;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: SingleChildScrollView(
                controller: scroll,
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(
                  RegulaSpace.screen,
                  RegulaSpace.x12,
                  RegulaSpace.screen,
                  34,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    RegulaTopBar(
                      title: l10n.screenLabels,
                      leading: RegulaIconButton(
                        glyph: RegulaGlyph.back,
                        semanticLabel: l10n.back,
                        onPressed: () => Navigator.maybePop(context),
                      ),
                      trailing: labels == null
                          ? null
                          : RegulaIconButton(
                              glyph: RegulaGlyph.plus,
                              semanticLabel: l10n.labelsAdd,
                              onPressed: onAdd,
                            ),
                    ),
                    const SizedBox(height: RegulaSpace.x16),
                    if (readFailed) ...[
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          l10n.loadFailed,
                          style: RegulaText.bodyLarge.copyWith(
                            color: colors.ink,
                          ),
                        ),
                      ),
                      const SizedBox(height: RegulaSpace.x16),
                      RegulaButton.secondary(
                        label: l10n.tryAgain,
                        onPressed: onReadAgain,
                      ),
                    ] else if (labels == null) ...[
                      if (isSlow)
                        Semantics(
                          liveRegion: true,
                          child: Text(
                            l10n.todayLoading,
                            style: RegulaText.bodyLarge.copyWith(
                              color: colors.sub,
                            ),
                          ),
                        ),
                    ] else ...[
                      RegulaTextField.search(
                        label: l10n.labelsSearch,
                        controller: search,
                      ),
                      ValueListenableBuilder(
                        valueListenable: search,
                        builder: (context, value, _) =>
                            _list(context, l10n, labels, value.text),
                      ),
                      const SizedBox(height: RegulaSpace.x16),
                      room,
                    ],
                  ],
                ),
              ),
            ),
            if (bar case final bar?)
              SafeArea(
                top: false,
                minimum: const EdgeInsets.fromLTRB(
                  RegulaSpace.screen,
                  RegulaSpace.x8,
                  RegulaSpace.screen,
                  RegulaSpace.x12,
                ),
                child: bar,
              ),
          ],
        ),
      ),
    );
  }

  Widget _list(
    BuildContext context,
    AppLocalizations l10n,
    List<Label> labels,
    String text,
  ) {
    final query = cleanLabelName(text);
    final language = Localizations.localeOf(context).languageCode;
    // The languages with two kinds of I, as in `LocaleCase`.
    final turkishOnly = language == 'tr' || language == 'az';
    final groups = [
      for (final group in LabelGroup.values)
        if (labelsOf(l10n, labels, group) case final all)
          (
            group: group,
            all: all,
            shown: [
              for (final label in all)
                if (labelNameContains(
                  labelText(l10n, label)!,
                  query,
                  turkishOnly: turkishOnly,
                ))
                  label,
            ],
          ),
    ].where((group) => group.shown.isNotEmpty).toList();

    if (groups.isEmpty) {
      if (query.isEmpty) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(top: RegulaSpace.x16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: RegulaSpace.x16,
          children: [
            Semantics(
              liveRegion: true,
              child: Text(
                l10n.labelsNotFound,
                style: RegulaText.bodyLarge.copyWith(color: context.colors.ink),
              ),
            ),
            RegulaButton.secondary(
              label: l10n.labelsClearSearch,
              onPressed: search.clear,
            ),
          ],
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, (:group, :all, :shown)) in groups.indexed) ...[
          // The link is higher than the heading beside it.
          SizedBox(height: i == 0 ? RegulaSpace.x4 : RegulaSpace.x16),
          RegulaListGroup(
            key: ValueKey(group),
            title: labelGroupText(l10n, group),
            action: i > 0
                ? null
                : RegulaButton.link(
                    label: isArranging
                        ? l10n.labelsArrangeDone
                        : l10n.labelsArrange,
                    onPressed: () => onArrange(!isArranging),
                  ),
            children: [
              for (final label in shown)
                isArranging
                    // Moving past rows that are not shown would look wrong.
                    ? _actionRow(l10n, label, query.isEmpty ? all : const [])
                    : RegulaSwitchRow(
                        key: ValueKey(label.id),
                        title: labelText(l10n, label)!,
                        subtitle: labelKindText(l10n, label.kind),
                        value: label.enabled,
                        onChanged: (enabled) => onEnabled(label, enabled),
                      ),
            ],
          ),
        ],
      ],
    );
  }

  /// [order] is the group in which the label can move, empty if it cannot.
  Widget _actionRow(AppLocalizations l10n, Label label, List<Label> order) {
    final name = labelText(l10n, label)!;
    final kind = labelKindText(l10n, label.kind);
    final place = order.indexOf(label);
    return RegulaActionRow(
      key: ValueKey(label.id),
      title: name,
      subtitle: label.enabled ? kind : l10n.labelsHidden(kind),
      actions: [
        if (label.customName != null)
          RegulaIconButton(
            glyph: RegulaGlyph.edit,
            semanticLabel: l10n.labelsChange(name),
            onCard: true,
            onPressed: () => onChange(label),
          ),
        if (order.length > 1) ...[
          RegulaIconButton(
            glyph: RegulaGlyph.up,
            semanticLabel: l10n.labelsMoveUp(name, place + 1, order.length),
            onCard: true,
            onPressed: place == 0 ? null : () => onMove(label, -1),
          ),
          RegulaIconButton(
            glyph: RegulaGlyph.down,
            semanticLabel: l10n.labelsMoveDown(name, place + 1, order.length),
            onCard: true,
            onPressed: place == order.length - 1
                ? null
                : () => onMove(label, 1),
          ),
        ],
      ],
    );
  }
}
