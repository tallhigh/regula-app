import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/domain/backup_rules.dart';
import 'package:regula/features/backup/backup_page.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/services/backup/backup_failure.dart';
import 'package:regula/services/backup/backup_service.dart';
import 'package:regula/services/file_exchange.dart';
import 'package:regula/services/notifications/reminders.dart';
import 'package:regula/services/session/session.dart';
import 'package:regula/ui/components/notice_card.dart';
import 'package:regula/ui/components/regula_button.dart';
import 'package:regula/ui/components/regula_text_field.dart';

/// Asks for a password twice, makes the file and hands it to the phone. There
/// is no design for this screen, it looks like `Import-Error`. See
/// `docs/backup-screens.md`.
class BackupScreen extends ConsumerStatefulWidget {
  const BackupScreen({super.key});

  @override
  ConsumerState<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends FileScreenState<BackupScreen> {
  final _password = TextEditingController();
  final _repeat = TextEditingController();

  /// Kept only until the phone has it.
  (String, Uint8List)? _file;
  bool _done = false;
  String? _passwordError;
  String? _repeatError;
  String? _error;

  @override
  void forget() {
    _password.clear();
    _repeat.clear();
    _dropFile();
  }

  void _dropFile() {
    wipeBytes(_file?.$2);
    _file = null;
  }

  @override
  void dispose() {
    super.dispose();
    _password.dispose();
    _repeat.dispose();
  }

  Future<void> _create() => once(() async {
    final l10n = AppLocalizations.of(context);
    final bytes = passwordBytes(_password);
    final longEnough = isBackupPasswordLongEnough(bytes);
    final same = _password.text == _repeat.text;
    setState(() {
      _error = null;
      _passwordError = longEnough
          ? null
          : l10n.backupPasswordTooShort(minBackupPasswordLength);
      _repeatError = longEnough && !same ? l10n.backupPasswordMismatch : null;
    });
    if (!longEnough || !same) return wipeBytes(bytes);

    final diary = ref.read(diaryProvider);
    final name = backupFileName(ref.read(localNowProvider)().day);
    work(l10n.backupWorking);
    final Uint8List file;
    try {
      final service = await ref.read(backupLoaderProvider)();
      file = await service.create(diary, bytes);
    } on Exception catch (error) {
      wipeBytes(bytes);
      if (!isOpen) return;
      return setState(
        () => _error = switch (error) {
          BackupFailure.tooLarge => l10n.backupTooLarge,
          BackupFailure.outOfMemory => l10n.fileOutOfMemory,
          BackupFailure.diaryNotReadable => l10n.backupNotReadable,
          _ => l10n.backupFailed,
        },
      );
    }
    // Locked meanwhile: no share menu over the lock screen.
    if (!isOpen) return wipeBytes(file);
    _password.clear();
    _repeat.clear();
    setState(() {
      _file = (name, file);
      working = null;
    });
    await _send();
  });

  Future<void> _send() async {
    final file = _file;
    if (file == null) return;
    setState(() => _error = null);
    final result = await ref
        .read(fileExchangeProvider)
        .handOver(file.$1, file.$2);
    if (!isOpen) return;
    setState(() {
      switch (result) {
        case FileHandover.done:
          _dropFile();
          _done = true;
        case FileHandover.cancelled:
        case FileHandover.failed:
          if (result == FileHandover.failed) {
            _error = AppLocalizations.of(context).fileHandOverFailed;
          }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final title = l10n.screenBackup;
    final error = _error;
    if (_done) {
      return FilePage(
        title: title,
        actions: [
          RegulaButton.primary(
            label: l10n.done,
            onPressed: () => Navigator.maybePop(context),
          ),
        ],
        children: [FileDone(title: l10n.backupDone, body: l10n.backupDoneBody)],
      );
    }
    if (!ref.watch(fileExchangeProvider).isAvailable) {
      return FilePage(
        title: title,
        children: [
          NoticeCard(
            title: l10n.fileShareMissingTitle,
            body: l10n.fileMissingBody,
          ),
        ],
      );
    }
    if (_file != null) {
      return FilePage(
        title: title,
        actions: [
          RegulaButton.primary(
            label: l10n.backupHandOver,
            onPressed: () => unawaited(once(_send)),
          ),
        ],
        children: [
          FileHeading(l10n.backupReady),
          if (error != null) FileError(error),
        ],
      );
    }
    return FilePage(
      title: title,
      working: working,
      actions: [
        RegulaButton.primary(
          label: title,
          onPressed: () => unawaited(_create()),
        ),
      ],
      children: [
        FileText(l10n.backupIntro),
        NoticeCard(title: l10n.backupForgetTitle, body: l10n.backupForgetBody),
        RegulaTextField(
          label: l10n.backupPassword,
          controller: _password,
          obscureText: true,
          errorText: _passwordError,
          roomBelow: 100,
        ),
        RegulaTextField(
          label: l10n.backupPasswordRepeat,
          controller: _repeat,
          obscureText: true,
          errorText: _repeatError,
          roomBelow: 80,
          onSubmitted: () => unawaited(_create()),
        ),
        if (error != null) FileError(error),
      ],
    );
  }
}
