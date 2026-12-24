import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/app/fresh_screens.dart';
import 'package:regula/app/language.dart';
import 'package:regula/core/regional_format.dart';
import 'package:regula/domain/backup_rules.dart';
import 'package:regula/features/backup/backup_page.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/services/backup/backup_failure.dart';
import 'package:regula/services/backup/backup_service.dart';
import 'package:regula/services/file_exchange.dart';
import 'package:regula/services/onboarding/onboarding_store.dart';
import 'package:regula/services/session/session.dart';
import 'package:regula/ui/components/notice_card.dart';
import 'package:regula/ui/components/question_sheet.dart';
import 'package:regula/ui/components/regula_button.dart';
import 'package:regula/ui/components/regula_icon.dart';
import 'package:regula/ui/components/regula_text_field.dart';
import 'package:regula/ui/theme/regula_colors.dart';
import 'package:regula/ui/theme/regula_text.dart';

/// Why nothing was restored. The diary is as before after each of them.
enum RestoreProblem {
  wrongPassword,
  damaged,
  truncated,
  newerVersion,
  notABackup,
  settingsOutOfRange,
  tooLarge,

  /// The picker could not read the file.
  unreadable,
  outOfMemory,

  /// The diary could not be read or written.
  notWritten;

  static RestoreProblem of(Exception error) => switch (error) {
    BackupFailure.wrongPassword => wrongPassword,
    BackupFailure.truncated => truncated,
    BackupFailure.newerVersion => newerVersion,
    BackupFailure.notABackup => notABackup,
    BackupFailure.settingsOutOfRange => settingsOutOfRange,
    BackupFailure.tooLarge => tooLarge,
    BackupFailure.outOfMemory => outOfMemory,
    BackupFailure() => damaged,
    _ => notWritten,
  };

  /// Whether the same file can still work.
  bool get canTryAgain =>
      this == wrongPassword || this == outOfMemory || this == notWritten;
}

/// `design/png/Import-Error.png` and the steps around it, also from
/// `Onboarding-1`. See `docs/backup-screens.md`.
class RestoreScreen extends ConsumerStatefulWidget {
  const RestoreScreen({super.key});

  @override
  ConsumerState<RestoreScreen> createState() => _RestoreScreenState();
}

class _RestoreScreenState extends FileScreenState<RestoreScreen> {
  final _password = TextEditingController();

  /// Name and size, also of a file that cannot be used.
  (String, int)? _about;

  /// Null while there is no file that a password could open.
  Uint8List? _file;
  RestoreProblem? _problem;
  bool _done = false;

  @override
  void forget() {
    _password.clear();
    _file = null;
    _about = null;
  }

  @override
  void dispose() {
    super.dispose();
    _password.dispose();
  }

  Future<void> _pick() => once(() async {
    final pick = await ref
        .read(fileExchangeProvider)
        .pick(maxBytes: maxBackupFileBytes);
    if (!isOpen || pick is PickCancelled) return;
    setState(() {
      forget();
      _problem = null;
    });
    switch (pick) {
      case PickedFile(:final name, :final bytes):
        RestoreProblem? problem;
        try {
          final service = await ref.read(backupLoaderProvider)();
          service.check(bytes);
        } on Exception catch (error) {
          problem = RestoreProblem.of(error);
        }
        if (!isOpen) return;
        setState(() {
          _about = (name, bytes.length);
          _problem = problem;
          if (problem == null || problem.canTryAgain) _file = bytes;
        });
      case PickTooLarge():
        setState(() => _problem = RestoreProblem.tooLarge);
      case PickFailed():
        setState(() => _problem = RestoreProblem.unreadable);
      case PickCancelled():
    }
  });

  Future<void> _restore() => once(() async {
    final file = _file;
    if (file == null) return;
    final l10n = AppLocalizations.of(context);
    final diary = ref.read(diaryProvider);
    try {
      work(l10n.restoreOpening);
      final service = await ref.read(backupLoaderProvider)();
      final backup = await service.open(file, passwordBytes(_password));
      if (!isOpen) return;
      var mode = RestoreMode.replace;
      if (await diary.hasEntries()) {
        if (!isOpen) return;
        setState(() {
          _problem = null;
          working = null;
        });
        final answer = await _askMode();
        if (answer == null || !isOpen) return;
        mode = answer;
      }
      if (!isOpen) return;
      work(l10n.restoreWriting);
      await service.restore(diary, backup, mode);
      // Locked meanwhile: it is all written, and the next opening shows it.
      if (!isOpen) return;
      setState(() {
        forget();
        _done = true;
      });
    } on Exception catch (error) {
      if (isOpen) setState(() => _problem = RestoreProblem.of(error));
    }
  });

  /// Replacing deletes records, so it is asked for twice.
  Future<RestoreMode?> _askMode() async {
    final l10n = AppLocalizations.of(context);
    final mode = await askQuestion(
      context,
      title: l10n.restoreModeTitle,
      body: l10n.restoreModeBody,
      answers: [(l10n.restoreMerge, RestoreMode.merge)],
      delete: (l10n.restoreReplace, RestoreMode.replace),
    );
    if (mode != RestoreMode.replace || !mounted) return mode;
    return askQuestion(
      context,
      title: l10n.restoreReplaceTitle,
      body: l10n.restoreReplaceBody,
      answers: const [],
      delete: (l10n.restoreReplaceConfirm, RestoreMode.replace),
    );
  }

  /// Every screen has to read again, and the introduction has nothing left to
  /// ask.
  void _finish() => unawaited(
    once(() async {
      if (ref.read(onboardingProvider)
          case OnboardingProgress.done || OnboardingProgress.unread) {
        ref.read(freshScreensProvider.notifier).start();
      } else {
        await ref.read(onboardingProvider.notifier).finish();
      }
    }),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final title = l10n.screenRestore;
    if (_done) {
      return FilePage(
        title: title,
        onLeave: _finish,
        actions: [RegulaButton.primary(label: l10n.done, onPressed: _finish)],
        children: [
          FileDone(title: l10n.restoreDone, body: l10n.restoreDoneBody),
        ],
      );
    }
    if (!ref.watch(fileExchangeProvider).isAvailable) {
      return FilePage(
        title: title,
        children: [
          NoticeCard(
            title: l10n.filePickMissingTitle,
            body: l10n.fileMissingBody,
          ),
        ],
      );
    }
    final about = _about;
    final problem = _problem;
    final format = ref.watch(regionalFormatProvider);
    final pick = _file == null && problem == null
        ? l10n.restorePick
        : l10n.restorePickOther;
    return FilePage(
      title: title,
      working: working,
      actions: [
        if (_file != null) ...[
          RegulaButton.primary(
            label: problem == null ? l10n.continueAction : l10n.restoreTryAgain,
            onPressed: () => unawaited(_restore()),
          ),
          RegulaButton.lowText(
            label: pick,
            onPressed: () => unawaited(_pick()),
          ),
        ] else
          RegulaButton.primary(
            label: pick,
            onPressed: () => unawaited(_pick()),
          ),
      ],
      children: [
        if (about case (final name, final size))
          FileCard(
            icon: RegulaGlyph.document,
            title: name,
            detail: _detail(l10n, format, name, size),
          ),
        if (_file != null)
          RegulaTextField(
            label: l10n.backupPassword,
            controller: _password,
            obscureText: true,
            errorText: problem == RestoreProblem.wrongPassword
                ? l10n.restoreWrongPassword
                : null,
            roomBelow: 80,
            onSubmitted: () => unawaited(_restore()),
          )
        else if (problem == null)
          FileDone(title: l10n.restoreIntroTitle, body: l10n.restoreIntroBody),
        if (problem != null) ...[
          if (problem != RestoreProblem.wrongPassword)
            FileError(_problemText(l10n, problem)),
          FileCard(
            title: problem == RestoreProblem.wrongPassword
                ? l10n.restoreForgotTitle
                : l10n.restoreWhatNow,
            detail: _hint(l10n, format, problem),
          ),
          const _Unchanged(),
        ],
      ],
    );
  }
}

String _problemText(AppLocalizations l10n, RestoreProblem problem) =>
    switch (problem) {
      RestoreProblem.wrongPassword => l10n.restoreWrongPassword,
      RestoreProblem.damaged => l10n.restoreDamaged,
      RestoreProblem.truncated => l10n.restoreTruncated,
      RestoreProblem.newerVersion => l10n.restoreNewer,
      RestoreProblem.notABackup => l10n.restoreNotABackup,
      RestoreProblem.settingsOutOfRange => l10n.restoreSettings,
      RestoreProblem.tooLarge => l10n.restoreTooLarge,
      RestoreProblem.unreadable => l10n.restoreUnreadable,
      RestoreProblem.outOfMemory => l10n.restoreMemory,
      RestoreProblem.notWritten => l10n.restoreNotWritten,
    };

String _hint(
  AppLocalizations l10n,
  RegionalFormat format,
  RestoreProblem problem,
) => switch (problem) {
  RestoreProblem.wrongPassword => l10n.restoreForgotBody,
  RestoreProblem.damaged => l10n.restoreDamagedHint,
  RestoreProblem.truncated => l10n.restoreTruncatedHint,
  RestoreProblem.newerVersion => l10n.restoreNewerHint,
  RestoreProblem.notABackup => l10n.restoreNotABackupHint,
  RestoreProblem.settingsOutOfRange => l10n.restoreSettingsHint,
  RestoreProblem.tooLarge => l10n.restoreTooLargeHint(
    _size(l10n, format, maxBackupFileBytes),
  ),
  RestoreProblem.unreadable => l10n.restoreUnreadableHint,
  RestoreProblem.outOfMemory => l10n.restoreMemoryHint,
  RestoreProblem.notWritten => l10n.restoreNotWrittenHint,
};

/// The day in the name that the app gave the file, if it still has one.
String _detail(
  AppLocalizations l10n,
  RegionalFormat format,
  String name,
  int bytes,
) {
  final size = _size(l10n, format, bytes);
  final day = dayOfBackupFile(name);
  return day == null
      ? size
      : l10n.fileDateAndSize(
          format.dateLong(day.year, day.month, day.day),
          size,
        );
}

String _size(AppLocalizations l10n, RegionalFormat format, int bytes) {
  const kilo = 1024;
  return bytes < kilo * kilo
      ? l10n.fileSizeKb(format.number((bytes / kilo).ceil()))
      : l10n.fileSizeMb(format.number((bytes / kilo / kilo).ceil()));
}

class _Unchanged extends StatelessWidget {
  const _Unchanged();

  @override
  Widget build(BuildContext context) {
    final color = context.colors.sub;
    return Row(
      spacing: 10,
      children: [
        RegulaIcon(
          RegulaGlyph.lock,
          semanticLabel: null,
          size: 20,
          color: color,
        ),
        Expanded(
          child: Text(
            AppLocalizations.of(context).restoreUnchanged,
            style: RegulaText.bodySmall.copyWith(
              fontWeight: FontWeight.w500,
              color: color,
            ),
          ),
        ),
      ],
    );
  }
}
