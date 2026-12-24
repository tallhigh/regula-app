import 'package:flutter/widgets.dart';
import 'package:regula/features/settings/settings_page.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/ui/components/choice_list.dart';

/// One setting with a list of choices. A choice counts at once.
class ChoicePage<T> extends StatefulWidget {
  const ChoicePage({
    required this.title,
    required this.choices,
    required this.value,
    required this.onSelect,
    super.key,
  });

  final String title;
  final List<(T, String)> choices;
  final T value;

  /// False if the choice could not be stored.
  final Future<bool> Function(T value) onSelect;

  @override
  State<ChoicePage<T>> createState() => _ChoicePageState<T>();
}

class _ChoicePageState<T> extends State<ChoicePage<T>> {
  bool _failed = false;

  Future<void> _select(T value) async {
    final stored = await widget.onSelect(value);
    if (mounted) setState(() => _failed = !stored);
  }

  @override
  Widget build(BuildContext context) => SettingsPage(
    title: widget.title,
    children: [
      if (_failed) SettingsNote.news(AppLocalizations.of(context).saveFailed),
      RegulaChoiceList<T>(
        semanticLabel: widget.title,
        choices: widget.choices,
        value: widget.value,
        onChanged: _select,
      ),
    ],
  );
}
