import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:regula/features/settings/problem_report.dart';
import 'package:regula/features/settings/settings_page.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/services/error_trace.dart';
import 'package:regula/services/outside.dart';
import 'package:regula/ui/components/regula_button.dart';
import 'package:regula/ui/components/section_card.dart';
import 'package:regula/ui/theme/regula_colors.dart';
import 'package:regula/ui/theme/regula_text.dart';

/// Shows the whole text first. Then the mail app opens with exactly that text,
/// and only there the user can send it.
class ReportProblemScreen extends ConsumerStatefulWidget {
  const ReportProblemScreen({super.key});

  @override
  ConsumerState<ReportProblemScreen> createState() =>
      _ReportProblemScreenState();
}

class _ReportProblemScreenState extends ConsumerState<ReportProblemScreen> {
  String? _model;

  /// Null until the phone has answered.
  bool? _canWrite;
  bool _busy = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    unawaited(_ask());
  }

  Future<void> _ask() async {
    final phone = ref.read(phoneInfoProvider);
    final outside = ref.read(outsideAppsProvider);
    String? model;
    var canWrite = false;
    try {
      model = await phone.model();
    } on Exception {
      // The report says that it is not known.
    }
    try {
      canWrite = await outside.canWriteMail();
    } on Exception {
      // The button stays off.
    }
    if (!mounted) return;
    setState(() {
      _model = model;
      _canWrite = canWrite;
    });
  }

  Future<void> _open(String subject, String text) async {
    if (_busy) return;
    _busy = true;
    setState(() => _failed = false);
    var opened = false;
    try {
      opened = await ref
          .read(outsideAppsProvider)
          .writeMail(subject: subject, body: text);
    } on Exception {
      // The user is told below.
    }
    _busy = false;
    if (mounted) setState(() => _failed = !opened);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = problemReport(
      l10n,
      platform: defaultTargetPlatform,
      model: _model,
      trace: ref.watch(errorTraceProvider).lines,
    );
    return SettingsPage(
      title: l10n.screenReportProblem,
      children: [
        SettingsNote(l10n.reportProblemIntro),
        RegulaSectionCard(
          title: l10n.reportProblemText,
          child: Text(
            text,
            style: RegulaText.bodySmall.copyWith(color: context.colors.ink),
          ),
        ),
        if (_failed) SettingsNote.news(l10n.reportProblemFailed),
        RegulaButton.primary(
          label: l10n.reportProblemOpen,
          onPressed: _canWrite ?? false
              ? () => _open(l10n.reportSubject, text)
              : null,
        ),
        if (_canWrite == false) SettingsNote(l10n.reportProblemClosed),
      ],
    );
  }
}
