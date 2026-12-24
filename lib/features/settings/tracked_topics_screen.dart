import 'dart:async';

import 'package:flutter/foundation.dart' show setEquals;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:regula/domain/label_catalog.dart';
import 'package:regula/features/onboarding/topic_texts.dart';
import 'package:regula/features/settings/settings_page.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/services/session/session.dart';
import 'package:regula/ui/components/check_list.dart';
import 'package:regula/ui/components/regula_button.dart';

/// The topics of the introduction. Stored with the button and not with every
/// tap: a new topic opens its labels, and taking it back would leave them open.
class TrackedTopicsScreen extends ConsumerStatefulWidget {
  const TrackedTopicsScreen({super.key});

  @override
  ConsumerState<TrackedTopicsScreen> createState() =>
      _TrackedTopicsScreenState();
}

class _TrackedTopicsScreenState extends ConsumerState<TrackedTopicsScreen> {
  /// As on Today: when a slow phone gets to see a text.
  static const _slow = Duration(milliseconds: 500);

  Timer? _slowTimer;

  /// Null until the diary has been read, or if that failed.
  Set<TrackingTopic>? _stored;
  Set<TrackingTopic> _chosen = const {};
  bool _readFailed = false;
  bool _isSlow = false;
  bool _busy = false;
  bool _saveFailed = false;

  @override
  void initState() {
    super.initState();
    unawaited(_read());
  }

  @override
  void dispose() {
    _slowTimer?.cancel();
    super.dispose();
  }

  Future<void> _read() async {
    _slowTimer = Timer(_slow, () => setState(() => _isSlow = true));
    Set<TrackingTopic>? topics;
    try {
      topics = await ref.read(diaryProvider).readTrackingTopics() ?? const {};
    } on Exception {
      // The user is told below.
    }
    if (!mounted) return;
    _slowTimer?.cancel();
    setState(() {
      _stored = topics;
      _chosen = topics ?? const {};
      _readFailed = topics == null;
      _isSlow = false;
    });
  }

  Future<void> _save() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _saveFailed = false;
    });
    var failed = false;
    try {
      await ref.read(diaryProvider).changeTrackingTopics(_chosen);
    } on Exception {
      failed = true;
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _saveFailed = failed;
    });
    if (!failed && (ModalRoute.of(context)?.isCurrent ?? false)) {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final stored = _stored;
    return SettingsPage(
      title: l10n.screenTrackedTopics,
      children: [
        if (_readFailed) ...[
          SettingsNote.news(l10n.loadFailed),
          RegulaButton.secondary(
            label: l10n.tryAgain,
            onPressed: () {
              setState(() => _readFailed = false);
              unawaited(_read());
            },
          ),
        ] else if (stored == null) ...[
          if (_isSlow) SettingsNote.news(l10n.todayLoading),
        ] else ...[
          RegulaCheckList(
            children: [
              for (final topic in TrackingTopic.values)
                RegulaCheckRow(
                  title: topicText(l10n, topic).title,
                  subtitle: topicText(l10n, topic).detail,
                  checked: _chosen.contains(topic),
                  onChanged: (checked) => setState(
                    () => _chosen = {
                      // In the order of the list, as they are shown.
                      for (final other in TrackingTopic.values)
                        if (other == topic ? checked : _chosen.contains(other))
                          other,
                    },
                  ),
                ),
            ],
          ),
          SettingsNote(l10n.welcomeTopicsNote),
          SettingsNote(l10n.settingsTopicsNote),
          if (_saveFailed) SettingsNote.news(l10n.saveFailed),
          RegulaButton.primary(
            label: l10n.save,
            onPressed: _busy || setEquals(_chosen, stored) ? null : _save,
          ),
        ],
      ],
    );
  }
}
