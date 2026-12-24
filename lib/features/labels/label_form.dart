import 'package:material_ui/material_ui.dart';
import 'package:regula/domain/custom_labels.dart';
import 'package:regula/domain/records.dart';
import 'package:regula/features/labels/label_texts.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/ui/components/option_grid.dart';
import 'package:regula/ui/components/question_sheet.dart';
import 'package:regula/ui/components/regula_button.dart';
import 'package:regula/ui/components/regula_text_field.dart';
import 'package:regula/ui/theme/regula_colors.dart';
import 'package:regula/ui/theme/regula_metrics.dart';
import 'package:regula/ui/theme/regula_text.dart';

/// How the form was left.
sealed class LabelFormOutcome {
  const LabelFormOutcome();
}

/// Either a saved label or no room for it. A bad name stays in the form.
class LabelFormSaved extends LabelFormOutcome {
  const LabelFormSaved(this.result);

  final CustomLabelResult result;
}

/// Nothing is deleted yet.
class LabelFormDelete extends LabelFormOutcome {
  const LabelFormDelete();
}

typedef SaveLabel = Future<CustomLabelResult> Function(
  String name,
  LabelKind kind,
);

/// The name of a custom label, and for a new one how it is recorded. A [label]
/// that exists can also be deleted from here. Null if the user leaves.
Future<LabelFormOutcome?> showLabelForm(
  BuildContext context, {
  required Label? label,
  required SaveLabel save,
}) {
  final l10n = AppLocalizations.of(context);
  return showRegulaSheet<LabelFormOutcome>(
    context,
    title: label == null ? l10n.labelsNewTitle : l10n.labelsEditTitle,
    builder: (context) => _LabelForm(label: label, save: save),
  );
}

class _LabelForm extends StatefulWidget {
  const _LabelForm({required this.label, required this.save});

  final Label? label;
  final SaveLabel save;

  @override
  State<_LabelForm> createState() => _LabelFormState();
}

class _LabelFormState extends State<_LabelForm> {
  static const _kinds = [
    LabelKind.presence,
    LabelKind.severity,
    LabelKind.severityAndDuration,
  ];

  late final _name = TextEditingController(text: widget.label?.customName);
  late String _lastName = _name.text;
  late LabelKind _kind = widget.label?.kind ?? _kinds.first;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    // Also called when only the cursor moves.
    _name.addListener(() {
      if (_name.text == _lastName) return;
      _lastName = _name.text;
      if (_error != null) setState(() => _error = null);
    });
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    _saving = true;
    final l10n = AppLocalizations.of(context);
    String? error;
    try {
      final result = await widget.save(_name.text, _kind);
      if (!mounted) return;
      switch (result) {
        case CustomLabelSaved() || CustomLabelLimitReached():
          closeSheet<LabelFormOutcome>(context, LabelFormSaved(result));
        case CustomLabelNameInvalid(problem: LabelNameProblem.empty):
          error = l10n.labelsNameEmpty;
        case CustomLabelNameInvalid(problem: LabelNameProblem.tooLong):
          error = l10n.labelsNameTooLong(maxLabelNameLength);
        case CustomLabelNameTaken():
          error = l10n.labelsNameTaken;
      }
    } on Exception {
      error = l10n.saveFailed;
    } finally {
      _saving = false;
    }
    if (mounted) setState(() => _error = error);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final note = RegulaText.note.copyWith(color: context.colors.sub);
    final isNew = widget.label == null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      spacing: RegulaSpace.x8,
      children: [
        RegulaTextField(
          label: l10n.labelsName,
          controller: _name,
          errorText: _error,
        ),
        if (isNew) ...[
          Padding(
            padding: const EdgeInsets.only(top: RegulaSpace.x8),
            child: ExcludeSemantics(
              child: Text(
                l10n.labelsKind,
                style: RegulaText.body.copyWith(
                  fontWeight: FontWeight.w600,
                  color: context.colors.ink,
                ),
              ),
            ),
          ),
          _KindPicker(
            kinds: _kinds,
            value: _kind,
            onChanged: (kind) => setState(() => _kind = kind),
          ),
          Text(l10n.labelsKindNote, style: note),
        ] else
          Text(l10n.labelsRenameNote, style: note),
        const SizedBox.shrink(),
        RegulaButton.primary(label: l10n.save, onPressed: _save),
        if (!isNew)
          RegulaButton.deleteText(
            label: l10n.labelsDelete,
            onPressed: () =>
                closeSheet<LabelFormOutcome>(context, const LabelFormDelete()),
          ),
        RegulaButton.lowText(
          label: l10n.cancel,
          onPressed: () => closeSheet<LabelFormOutcome>(context),
        ),
      ],
    );
  }
}

class _KindPicker extends StatelessWidget {
  const _KindPicker({
    required this.kinds,
    required this.value,
    required this.onChanged,
  });

  final List<LabelKind> kinds;
  final LabelKind value;
  final ValueChanged<LabelKind> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.colors;
    final style = RegulaText.bodySmall.copyWith(fontWeight: FontWeight.w600);
    return OptionGrid(
      semanticLabel: l10n.labelsKind,
      labels: [for (final kind in kinds) labelKindText(l10n, kind)],
      labelStyle: style,
      gap: RegulaSpace.x8,
      cellBuilder: (i) {
        final selected = kinds[i] == value;
        return OptionCell(
          selected: selected,
          clearable: false,
          onTap: () => onChanged(kinds[i]),
          radius: RegulaRadius.option,
          color: selected ? colors.btn : colors.card,
          border: BorderSide(
            color: selected ? colors.btn : colors.line,
            width: 1.5,
          ),
          child: Text(
            labelKindText(l10n, kinds[i]),
            textAlign: TextAlign.center,
            style: style.copyWith(color: selected ? colors.onBtn : colors.ink),
          ),
        );
      },
    );
  }
}
