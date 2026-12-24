import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/app/routes.dart';
import 'package:regula/features/backup/backup_page.dart';
import 'package:regula/features/privacy/confirm_word.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/services/notifications/reminders.dart';
import 'package:regula/services/session/session.dart';
import 'package:regula/ui/components/list_group.dart';
import 'package:regula/ui/components/regula_button.dart';
import 'package:regula/ui/components/regula_icon.dart';
import 'package:regula/ui/components/regula_text_field.dart';
import 'package:regula/ui/theme/regula_colors.dart';
import 'package:regula/ui/theme/regula_text.dart';

/// `design/png/Delete-All.png`. The session deletes, see `docs/session.md`. This
/// screen says what goes and what stays, and asks for a word.
///
/// The text has to be true in every diary and the same in each of them. It
/// counts the open one and never speaks of the whole phone.
class DeleteAllScreen extends ConsumerStatefulWidget {
  const DeleteAllScreen({super.key});

  @override
  ConsumerState<DeleteAllScreen> createState() => _DeleteAllScreenState();
}

class _DeleteAllScreenState extends FileScreenState<DeleteAllScreen> {
  final _word = TextEditingController();
  bool _wrongWord = false;
  bool _failed = false;

  /// Nothing is said, and nothing can be deleted, before the diary was read.
  bool _read = false;

  /// Null if it could not be read. It can still be deleted.
  ({int periods, int days})? _count;
  bool _hasPin = false;

  @override
  void initState() {
    super.initState();
    _word.addListener(_typed);
    unawaited(_load());
  }

  /// Also when the app locks. The next opening starts from the beginning.
  @override
  void forget() => _word.clear();

  void _typed() => setState(() => _wrongWord = false);

  @override
  void dispose() {
    _word.removeListener(_typed);
    super.dispose();
    _word.dispose();
  }

  Future<void> _load() async {
    ({int periods, int days})? count;
    var hasPin = false;
    try {
      hasPin = await ref.read(privacyControlsProvider).hasPin();
      count = await ref.read(diaryProvider).countRecords();
    } on Exception {
      // The text then goes without numbers.
    }
    if (!mounted) return;
    setState(() {
      _count = count;
      _hasPin = hasPin;
      _read = true;
    });
  }

  bool get _confirmed => isConfirmWord(
    _word.text,
    AppLocalizations.of(context).deleteAllWord,
    Localizations.localeOf(context),
  );

  Future<void> _backUp() => once(() async {
    _word.clear();
    await context.push<void>(AppRoute.backup.path);
  });

  /// The router takes this screen away as soon as the deletion is decided.
  Future<void> _delete() => once(() async {
    if (!_read || !_confirmed) return;
    setState(() => _failed = false);
    var done = false;
    try {
      done = await ref.read(privacyControlsProvider).eraseData();
    } on Exception {
      // The user is told below.
    }
    if (!done && isOpen) setState(() => _failed = true);
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final word = l10n.deleteAllWord;
    final count = _count;
    return FilePage(
      title: l10n.screenDeleteAll,
      actions: [
        if (_failed) FileError(l10n.deleteAllFailed),
        RegulaButton.delete(
          label: l10n.deleteAllConfirm,
          onPressed: _read && _confirmed ? () => unawaited(_delete()) : null,
        ),
        RegulaButton.lowText(
          label: l10n.cancel,
          onPressed: () => Navigator.maybePop(context),
        ),
      ],
      children: [
        Semantics(
          header: true,
          child: Text(
            l10n.deleteAllHeading,
            style: Theme.of(context).textTheme.displaySmall,
          ),
        ),
        if (_read)
          Text(
            [
              if (count == null)
                l10n.deleteAllBodyUncounted
              else
                l10n.deleteAllBody(count.periods, count.days),
              if (ref.watch(remindersProvider).on) l10n.deleteAllReminder,
              if (_hasPin) l10n.deleteAllPin,
            ].join(' '),
            style: RegulaText.bodyLarge.copyWith(color: context.colors.sub),
          ),
        RegulaListGroup(
          children: [
            RegulaListRow(
              icon: RegulaGlyph.document,
              title: l10n.deleteAllBackupsTitle,
              subtitle: l10n.deleteAllBackupsDetail,
            ),
            RegulaListRow(
              icon: RegulaGlyph.clock,
              title: l10n.deleteAllPlanTitle,
              subtitle: defaultTargetPlatform == TargetPlatform.iOS
                  ? l10n.deleteAllPlanAppStore
                  : l10n.deleteAllPlanGooglePlay,
            ),
          ],
        ),
        RegulaButton.secondary(
          label: l10n.deleteAllBackupFirst,
          onPressed: () => unawaited(_backUp()),
        ),
        RegulaTextField(
          label: l10n.deleteAllWordLabel(word),
          controller: _word,
          codeWord: true,
          errorText: _wrongWord ? l10n.deleteAllWordWrong(word) : null,
          roomBelow: 80,
          // Only closes the keyboard. Deleting takes the red button.
          onSubmitted: () => setState(() => _wrongWord = !_confirmed),
        ),
      ],
    );
  }
}
