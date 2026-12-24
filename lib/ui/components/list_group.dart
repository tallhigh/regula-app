import 'package:material_ui/material_ui.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/ui/components/flow_bar.dart';
import 'package:regula/ui/components/regula_icon.dart';
import 'package:regula/ui/components/regula_switch.dart';
import 'package:regula/ui/theme/regula_colors.dart';
import 'package:regula/ui/theme/regula_metrics.dart';
import 'package:regula/ui/theme/regula_text.dart';

/// Rows on one card, with an optional heading above it.
class RegulaListGroup extends StatelessWidget {
  const RegulaListGroup({
    required this.children,
    this.title,
    this.action,
    super.key,
  }) : _inCard = false,
       assert(title != null || action == null);

  /// Rows in a `RegulaSectionCard`, which brings the color, the heading and
  /// the room at the sides.
  const RegulaListGroup.inCard({required this.children, super.key})
    : title = null,
      action = null,
      _inCard = true;

  final String? title;

  /// Usually a `RegulaButton.link` beside the [title]. Moves below it when both
  /// do not fit.
  final Widget? action;

  final List<Widget> children;
  final bool _inCard;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final inset = _inCard ? 0.0 : RegulaSpace.x16;
    final rows = _RowInset(
      inset: inset,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (i, child) in children.indexed) ...[
            if (i > 0)
              Divider(
                height: 1,
                thickness: 1,
                indent: inset,
                endIndent: inset,
                color: colors.line,
              ),
            if (i > 0 && _inCard) const SizedBox(height: RegulaSpace.x12),
            child,
          ],
        ],
      ),
    );
    if (_inCard) return rows;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      // The action is higher than the title and brings room of its own.
      spacing: action == null ? RegulaSpace.x8 : 0,
      children: [
        if (title case final title?)
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: RegulaSpace.x12,
            children: [
              Semantics(
                header: true,
                child: Text(
                  title,
                  style: RegulaText.note.copyWith(
                    fontWeight: FontWeight.w600,
                    color: colors.sub,
                  ),
                ),
              ),
              ?action,
            ],
          ),
        Material(
          color: colors.card,
          borderRadius: BorderRadius.circular(RegulaRadius.card),
          clipBehavior: Clip.antiAlias,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: RegulaSpace.x4),
            child: rows,
          ),
        ),
      ],
    );
  }
}

/// The room at the sides of the rows below.
class _RowInset extends InheritedWidget {
  const _RowInset({required this.inset, required super.child});

  final double inset;

  static double of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_RowInset>()?.inset ??
      RegulaSpace.x16;

  @override
  bool updateShouldNotify(_RowInset old) => old.inset != inset;
}

enum _RowKind { plain, delete, flow }

/// A row of a [RegulaListGroup]. Read as one item, as a button with [onTap].
class RegulaListRow extends StatelessWidget {
  const RegulaListRow({
    required this.title,
    this.icon,
    this.subtitle,
    this.value,
    this.trailing,
    this.onTap,
    super.key,
  }) : flow = null,
       _kind = _RowKind.plain;

  /// Opens the way to delete data, in red.
  const RegulaListRow.delete({
    required this.title,
    required this.onTap,
    super.key,
  }) : icon = RegulaGlyph.trash,
       subtitle = null,
       value = null,
       trailing = const RegulaIcon.chevron(),
       flow = null,
       _kind = _RowKind.delete;

  /// A day and its bleeding, as in `Period-Edit`.
  const RegulaListRow.flow({
    required this.title,
    required this.flow,
    required this.onTap,
    super.key,
  }) : assert(flow == null || (flow >= 0 && flow <= 4)),
       icon = null,
       subtitle = null,
       value = null,
       trailing = const RegulaIcon.chevron(),
       _kind = _RowKind.flow;

  final String title;

  /// Before the text. A decoration, the title says what the row is.
  final RegulaGlyph? icon;

  final String? subtitle;

  /// The current setting, at the end of the row. Moves below the title when
  /// both do not fit.
  final String? value;

  /// An icon or a switch after the text.
  final Widget? trailing;

  /// The bleeding from 0 to 4, see `FlowPicker`. Null when nothing is recorded.
  final int? flow;

  final VoidCallback? onTap;
  final _RowKind _kind;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final color = _kind == _RowKind.delete ? colors.blood : colors.ink;
    return MergeSemantics(
      child: Semantics(
        button: onTap != null,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: _RowInset.of(context),
                vertical: RegulaSpace.x8,
              ),
              child: Row(
                spacing: _kind == _RowKind.flow ? RegulaSpace.x8 : 14,
                children: [
                  if (icon case final icon?)
                    RegulaIcon(icon, semanticLabel: null, color: color),
                  Expanded(
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 14,
                      runSpacing: 2,
                      children: [
                        _RowText(
                          title: title,
                          subtitle: subtitle,
                          color: color,
                        ),
                        if (value case final value?)
                          Text(
                            value,
                            style: RegulaText.bodySmall.copyWith(
                              color: colors.sub,
                            ),
                          ),
                        if (_kind == _RowKind.flow) _FlowValue(flow),
                      ],
                    ),
                  ),
                  ?trailing,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FlowValue extends StatelessWidget {
  const _FlowValue(this.flow);

  final int? flow;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final flow = this.flow;
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: RegulaSpace.x8,
      children: [
        if (flow != null) FlowBar(flow, size: 24),
        Flexible(
          child: Text(
            flow == null ? l10n.flowNotRecorded : flowLabels(l10n)[flow],
            style: RegulaText.bodySmall.copyWith(
              fontWeight: FontWeight.w500,
              color: context.colors.ink,
            ),
          ),
        ),
      ],
    );
  }
}

/// A row with buttons of its own, which the screen reader reads one by one. The
/// [actions] move below the text when both do not fit.
class RegulaActionRow extends StatelessWidget {
  const RegulaActionRow({
    required this.title,
    required this.actions,
    this.subtitle,
    super.key,
  });

  final String title;
  final String? subtitle;

  /// `RegulaIconButton`s that name the row they belong to.
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: 56),
    child: Padding(
      padding: EdgeInsets.symmetric(
        horizontal: _RowInset.of(context),
        vertical: RegulaSpace.x8,
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 14,
        runSpacing: RegulaSpace.x8,
        children: [
          MergeSemantics(
            child: _RowText(
              title: title,
              subtitle: subtitle,
              color: context.colors.ink,
            ),
          ),
          Wrap(
            spacing: RegulaSpace.x8,
            runSpacing: RegulaSpace.x8,
            children: actions,
          ),
        ],
      ),
    ),
  );
}

class _RowText extends StatelessWidget {
  const _RowText({
    required this.title,
    required this.subtitle,
    required this.color,
  });

  final String title;
  final String? subtitle;
  final Color color;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    spacing: 2,
    children: [
      Text(
        title,
        style: RegulaText.body.copyWith(
          fontWeight: FontWeight.w500,
          color: color,
        ),
      ),
      if (subtitle case final subtitle?)
        Text(
          subtitle,
          style: RegulaText.note.copyWith(color: context.colors.sub),
        ),
    ],
  );
}

/// One setting with a switch on a card of its own, as in `Onboarding-3`. The
/// screen reader reads both as one switch.
class RegulaSwitchCard extends StatelessWidget {
  const RegulaSwitchCard({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
    super.key,
  });

  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return MergeSemantics(
      child: Material(
        color: colors.card,
        borderRadius: BorderRadius.circular(RegulaRadius.card),
        child: Padding(
          padding: const EdgeInsets.all(RegulaSpace.card),
          child: Row(
            spacing: RegulaSpace.x12,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  spacing: 2,
                  children: [
                    Text(
                      title,
                      style: RegulaText.body.copyWith(
                        fontWeight: FontWeight.w500,
                        color: colors.ink,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: RegulaText.note.copyWith(color: colors.sub),
                    ),
                  ],
                ),
              ),
              RegulaSwitch(
                semanticLabel: null,
                value: value,
                onChanged: onChanged,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A row with a switch. The screen reader reads both as one switch.
class RegulaSwitchRow extends StatelessWidget {
  const RegulaSwitchRow({
    required this.title,
    required this.value,
    required this.onChanged,
    this.icon,
    this.subtitle,
    super.key,
  });

  final String title;

  /// See [RegulaListRow.icon].
  final RegulaGlyph? icon;

  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return RegulaListRow(
      title: title,
      icon: icon,
      subtitle: subtitle,
      trailing: RegulaSwitch(
        semanticLabel: null,
        value: value,
        onChanged: onChanged,
      ),
    );
  }
}
