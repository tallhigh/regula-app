import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/domain/backup_rules.dart';
import 'package:regula/domain/label_catalog.dart';
import 'package:regula/domain/records.dart';
import 'package:regula/features/backup/backup_page.dart';
import 'package:regula/features/labels/label_texts.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/services/backup/backup_service.dart';
import 'package:regula/services/backup/csv_export.dart';
import 'package:regula/services/file_exchange.dart';
import 'package:regula/services/notifications/reminders.dart';
import 'package:regula/services/session/session.dart';
import 'package:regula/ui/components/notice_card.dart';
import 'package:regula/ui/components/question_sheet.dart';
import 'package:regula/ui/components/regula_button.dart';

/// The heads and words of the CSV file.
CsvTexts csvTexts(AppLocalizations l10n) => CsvTexts(
  day: l10n.csvDay,
  period: l10n.csvPeriod,
  bleeding: l10n.flowLabel,
  notPeriod: l10n.csvNotPeriod,
  pain: l10n.painLabel,
  mood: l10n.moodLabel,
  sleepMinutes: l10n.csvSleep,
  noSymptoms: l10n.logNoSymptoms,
  note: l10n.logNote,
  periodNote: l10n.csvPeriodNote,
  excludedPeriod: l10n.periodExclude,
  bleedingLevels: {
    Bleeding.none: l10n.flowNone,
    Bleeding.spotting: l10n.flowSpotting,
    Bleeding.light: l10n.flowLight,
    Bleeding.medium: l10n.flowMedium,
    Bleeding.heavy: l10n.flowHeavy,
  },
  builtInLabel: (key) => switch (BuiltInLabel.byKey(key)) {
    null => null,
    final label => builtInLabelText(l10n, label),
  },
  durationOf: l10n.csvDuration,
  takenWithoutTime: l10n.logMedicationNoTime,
);

/// Says that the file is not encrypted, asks, and hands it to the phone. There
/// is no design for this screen, it looks like `Import-Error`.
class CsvExportScreen extends ConsumerStatefulWidget {
  const CsvExportScreen({super.key});

  @override
  ConsumerState<CsvExportScreen> createState() => _CsvExportScreenState();
}

class _CsvExportScreenState extends FileScreenState<CsvExportScreen> {
  bool _done = false;
  String? _error;

  @override
  void forget() {}

  Future<void> _export() => once(() async {
    final l10n = AppLocalizations.of(context);
    setState(() => _error = null);
    final sure = await askQuestion(
      context,
      title: l10n.csvConfirmTitle,
      body: l10n.csvWarningBody,
      answers: [(l10n.csvConfirm, true)],
    );
    if (sure != true || !isOpen) return;
    final diary = ref.read(diaryProvider);
    final name = csvFileName(ref.read(localNowProvider)().day);
    work(l10n.csvWorking);
    final Uint8List file;
    try {
      final service = await ref.read(backupLoaderProvider)();
      file = await service.exportCsv(diary, csvTexts(l10n));
    } on Exception {
      if (isOpen) setState(() => _error = l10n.csvFailed);
      return;
    }
    try {
      if (!isOpen) return;
      setState(() => working = null);
      final result = await ref.read(fileExchangeProvider).handOver(name, file);
      if (!isOpen) return;
      setState(() {
        _done = result == FileHandover.done;
        if (result == FileHandover.failed) _error = l10n.fileHandOverFailed;
      });
    } finally {
      wipeBytes(file);
    }
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final title = l10n.screenCsvExport;
    if (_done) {
      return FilePage(
        title: title,
        actions: [
          RegulaButton.primary(
            label: l10n.done,
            onPressed: () => Navigator.maybePop(context),
          ),
        ],
        children: [FileDone(title: l10n.csvDone, body: l10n.csvDoneBody)],
      );
    }
    final available = ref.watch(fileExchangeProvider).isAvailable;
    final error = _error;
    return FilePage(
      title: title,
      working: working,
      actions: [
        if (available)
          RegulaButton.primary(
            label: l10n.csvCreate,
            onPressed: () => unawaited(_export()),
          ),
      ],
      children: [
        if (available) ...[
          FileText(l10n.csvIntro),
          NoticeCard(title: l10n.csvWarningTitle, body: l10n.csvWarningBody),
          if (error != null) FileError(error),
        ] else
          NoticeCard(
            title: l10n.fileShareMissingTitle,
            body: l10n.fileMissingBody,
          ),
      ],
    );
  }
}
