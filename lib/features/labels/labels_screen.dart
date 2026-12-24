import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/app/routes.dart';
import 'package:regula/data/regula_database.dart';
import 'package:regula/domain/custom_labels.dart';
import 'package:regula/domain/label_catalog.dart';
import 'package:regula/domain/records.dart';
import 'package:regula/features/labels/add_custom_label.dart';
import 'package:regula/features/labels/label_form.dart';
import 'package:regula/features/labels/labels_view.dart';
import 'package:regula/features/labels/rename_custom_label.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/services/session/session.dart';
import 'package:regula/ui/components/message_bar.dart';
import 'package:regula/ui/components/question_sheet.dart';

/// `design/png/Labels.png`. What it does is described in `docs/labels.md`.
class LabelsScreen extends ConsumerStatefulWidget {
  const LabelsScreen({super.key});

  @override
  ConsumerState<LabelsScreen> createState() => _LabelsScreenState();
}

enum _DeleteAnswer { hide, delete }

class _LabelsScreenState extends ConsumerState<LabelsScreen> {
  /// As on Today: when a slow phone gets to see a text.
  static const _slow = Duration(milliseconds: 500);

  /// As in the calendar.
  static const _messageTime = Duration(seconds: 5);

  final _search = TextEditingController();
  final _scroll = ScrollController();
  Timer? _slowTimer;
  Timer? _messageTimer;

  /// False while another screen covers this one.
  bool _visible = false;

  /// Null until the diary has been read, or if that failed.
  List<Label>? _labels;
  bool _readFailed = false;
  bool _isSlow = false;
  bool _isArranging = false;
  String? _message;

  /// Only the newest read counts, and none that started before a change.
  int _reads = 0;

  /// Changes are written one after the other, in the order of the taps.
  Future<void> _writes = Future.value();

  /// While a sheet or another screen opens. A second tap does nothing then.
  bool _busy = false;

  RegulaDatabase get _diary => ref.read(diaryProvider);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final visible = TickerMode.valuesOf(context).enabled;
    if (visible == _visible) return;
    _visible = visible;
    if (visible) unawaited(_read());
  }

  @override
  void dispose() {
    _slowTimer?.cancel();
    _messageTimer?.cancel();
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _read() async {
    final read = ++_reads;
    if (_labels == null) {
      _slowTimer?.cancel();
      _slowTimer = Timer(_slow, () => setState(() => _isSlow = true));
    }
    final diary = _diary;
    List<Label>? next;
    try {
      await _writes;
      next = await diary.readLabels();
    } on Exception {
      // The user is told below.
    }
    if (!mounted || read != _reads) return;
    _slowTimer?.cancel();
    setState(() {
      _labels = next;
      _readFailed = next == null;
      _isSlow = false;
    });
  }

  void _readAgain() {
    setState(() => _readFailed = false);
    unawaited(_read());
  }

  /// Shows [next] at once and writes it behind.
  void _change(
    List<Label> next,
    Future<void> Function(RegulaDatabase diary) write,
  ) {
    final diary = _diary;
    final change = ++_reads;
    setState(() => _labels = next);
    _writes = _writes.then((_) async {
      try {
        await write(diary);
      } on Exception {
        if (mounted) _show(AppLocalizations.of(context).saveFailed);
      }
      // After the last change the screen shows what is stored.
      if (mounted && change == _reads) unawaited(_read());
    });
  }

  void _setEnabled(Label label, bool enabled) => _change([
    for (final other in _labels!)
      if (other.id == label.id)
        Label(
          id: label.id,
          key: label.key,
          customName: label.customName,
          group: label.group,
          kind: label.kind,
          enabled: enabled,
          position: label.position,
        )
      else
        other,
  ], (diary) => diary.setLabelEnabled(label.id, enabled: enabled));

  void _move(Label label, int by) {
    final labels = _labels!;
    final order = labelsOf(
      AppLocalizations.of(context),
      labels,
      LabelGroup.values.byName(label.group),
    );
    final from = order.indexWhere((other) => other.id == label.id);
    final to = from + by;
    if (from < 0 || to < 0 || to >= order.length) return;
    order.insert(to, order.removeAt(from));
    final ids = {for (final other in order) other.id};
    _change([
      for (final other in labels)
        if (!ids.contains(other.id)) other,
      ...order,
    ], (diary) => diary.arrangeLabels([...ids]));
  }

  /// With a screen reader it stays longer, as in the calendar, until it is
  /// closed.
  void _show(String text) {
    _messageTimer?.cancel();
    setState(() => _message = text);
    if (MediaQuery.accessibleNavigationOf(context)) return;
    _messageTimer = Timer(_messageTime, _hideMessage);
  }

  void _hideMessage() {
    _messageTimer?.cancel();
    if (_message != null) setState(() => _message = null);
  }

  Future<void> _alone(Future<void> Function() action) async {
    if (_busy) return;
    _busy = true;
    try {
      await action();
    } on Exception {
      if (mounted) _show(AppLocalizations.of(context).saveFailed);
    } finally {
      _busy = false;
    }
  }

  Future<void> _add() async {
    final l10n = AppLocalizations.of(context);
    _hideMessage();
    final result = await askNewLabel(
      context,
      ref,
      _diary,
      existing: _customCount,
    );
    if (!mounted) return;
    if (result is CustomLabelLimitReached) {
      if (await askToRemoveLimit(context, ref) && mounted) await _openPlans();
      return;
    }
    if (result is! CustomLabelSaved) return;
    // Otherwise the search could hide it.
    _search.clear();
    await _read();
    if (!mounted) return;
    _show(l10n.labelsAdded);
    // The new label is the last one.
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted || !_scroll.hasClients) return;
    _scroll.jumpTo(_scroll.position.maxScrollExtent);
  }

  Future<void> _changeCustom(Label label) async {
    final diary = _diary;
    _hideMessage();
    final outcome = await showLabelForm(
      context,
      label: label,
      save: (name, _) => renameCustomLabel(diary, id: label.id, name: name),
    );
    if (!mounted) return;
    switch (outcome) {
      case LabelFormSaved():
        await _read();
      case LabelFormDelete():
        await _delete(label);
      case null:
    }
  }

  Future<void> _delete(Label label) async {
    final l10n = AppLocalizations.of(context);
    final diary = _diary;
    await _writes;
    while (true) {
      final days = await diary.countLabelDays(label.id);
      if (!mounted) return;
      final answer = await askQuestion(
        context,
        title: l10n.labelsDeleteTitle,
        body: [
          l10n.labelsDeleteBody(days),
          label.enabled ? l10n.labelsDeleteHideHint : l10n.labelsDeleteIsHidden,
        ].join('\n\n'),
        answers: [if (label.enabled) (l10n.labelsHide, _DeleteAnswer.hide)],
        delete: (l10n.labelsDeleteConfirm, _DeleteAnswer.delete),
      );
      if (!mounted || answer == null) return;
      if (answer == _DeleteAnswer.hide) {
        _setEnabled(label, false);
        return _show(l10n.labelsHiddenDone);
      }
      final result = await diary.deleteCustomLabel(
        label.id,
        recordedDays: days,
      );
      if (!mounted) return;
      // Recorded once more in the meantime, so the number was wrong.
      if (result is LabelHasRecords) continue;
      await _read();
      if (mounted) _show(l10n.labelsDeleted);
      return;
    }
  }

  Future<void> _openPlans() => context.push<void>(AppRoute.paywallPlus.path);

  int get _customCount =>
      _labels!.where((label) => label.customName != null).length;

  @override
  Widget build(BuildContext context) => LabelsView(
    labels: _labels,
    search: _search,
    scroll: _scroll,
    isArranging: _isArranging,
    readFailed: _readFailed,
    isSlow: _isSlow,
    room: _labels == null
        ? const SizedBox.shrink()
        : LabelRoom(
            existing: _customCount,
            onRemoveLimit: () => _alone(_openPlans),
          ),
    bar: switch (_message) {
      final text? => RegulaMessageBar(
        message: text,
        actions: const [],
        onClose: MediaQuery.accessibleNavigationOf(context)
            ? _hideMessage
            : null,
      ),
      null => null,
    },
    onReadAgain: _readAgain,
    onAdd: () => _alone(_add),
    onArrange: (arrange) => setState(() => _isArranging = arrange),
    onEnabled: _setEnabled,
    onMove: _move,
    onChange: (label) => _alone(() => _changeCustom(label)),
  );
}
