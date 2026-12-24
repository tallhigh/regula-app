import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/services/file_exchange.dart';
import 'package:regula/services/session/session.dart';
import 'package:regula/ui/components/regula_icon.dart';
import 'package:regula/ui/components/regula_icon_button.dart';
import 'package:regula/ui/components/regula_top_bar.dart';
import 'package:regula/ui/theme/regula_colors.dart';
import 'package:regula/ui/theme/regula_metrics.dart';
import 'package:regula/ui/theme/regula_text.dart';

/// What the three screens with files have in common: one task at a time, and
/// nothing secret is kept once the app locks or the screen is left.
abstract class FileScreenState<T extends ConsumerStatefulWidget>
    extends ConsumerState<T> {
  bool _busy = false;

  /// What is being done, null if nothing is. The screen cannot be left then.
  String? working;

  /// Lets go of passwords and files.
  void forget();

  /// False once the app has locked. The screen can still be there, because
  /// nothing is drawn in the background.
  bool get isOpen => mounted && ref.read(sessionProvider) is SessionOpen;

  @override
  void initState() {
    super.initState();
    ref.listenManual(sessionProvider, (_, session) {
      if (session is! SessionOpen) forget();
    });
  }

  @override
  void dispose() {
    forget();
    super.dispose();
  }

  /// Runs [action] unless an earlier one still runs.
  Future<void> once(Future<void> Function() action) async {
    if (_busy) return;
    _busy = true;
    try {
      await action();
    } finally {
      _busy = false;
      if (mounted) setState(() => working = null);
    }
  }

  void work(String text) {
    // The field goes away, and the keyboard with it.
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => working = text);
  }
}

/// A screen that makes a file and hands it to the phone. The one rule for its
/// bytes: the phone takes its own copy during the call, and [ready] is cleared
/// at a lock, when the screen is left or after the answer, whichever is first.
abstract class SharingScreenState<T extends ConsumerStatefulWidget>
    extends FileScreenState<T> {
  /// Name and content of the finished file.
  (String, Uint8List)? ready;

  @override
  @mustCallSuper
  void forget() {
    wipeBytes(ready?.$2);
    ready = null;
  }

  /// Hands [ready] over. With [keepForRetry] it stays when the phone did not
  /// take it, until a lock or the end of the screen. Null if the app has locked
  /// or the screen was left meanwhile.
  Future<FileHandover?> handOver({bool keepForRetry = false}) async {
    final (name, bytes) = ready!;
    final answer = await ref.read(fileExchangeProvider).handOver(name, bytes);
    if (!isOpen) return null;
    if (answer == FileHandover.done || !keepForRetry) {
      wipeBytes(bytes);
      ready = null;
    }
    return answer;
  }
}

/// The password as bytes that the service can clear.
Uint8List passwordBytes(TextEditingController field) => utf8.encode(field.text);

void wipeBytes(Uint8List? bytes) => bytes?.fillRange(0, bytes.length, 0);

/// The frame of `design/png/Import-Error.png`: a bar, the content and buttons
/// at the bottom. Everything scrolls together when it does not fit.
class FilePage extends StatelessWidget {
  const FilePage({
    required this.title,
    required this.children,
    this.actions = const [],
    this.working,
    this.onLeave,
    super.key,
  });

  final String title;
  final List<Widget> children;
  final List<Widget> actions;

  /// Shown in place of [children] and [actions]. The page stays until it ends.
  final String? working;

  /// In place of going back.
  final VoidCallback? onLeave;

  @override
  Widget build(BuildContext context) {
    // 34 in the design, which holds the home indicator of iOS.
    final bottom = math.max(34.0, MediaQuery.viewPaddingOf(context).bottom);
    final working = this.working;
    return PopScope(
      canPop: working == null && onLeave == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && working == null) onLeave?.call();
      },
      child: Scaffold(
        body: SafeArea(
          bottom: false,
          child: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                RegulaSpace.screen,
                RegulaSpace.x12,
                RegulaSpace.screen,
                bottom,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: math.max(
                    0,
                    constraints.maxHeight - RegulaSpace.x12 - bottom,
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: RegulaSpace.x20,
                      children: [
                        RegulaTopBar(
                          title: title,
                          leading: RegulaIconButton(
                            glyph: RegulaGlyph.back,
                            semanticLabel: AppLocalizations.of(context).back,
                            onPressed: working == null
                                ? () => Navigator.maybePop(context)
                                : null,
                          ),
                        ),
                        if (working == null) ...children else _Working(working),
                      ],
                    ),
                    if (working == null)
                      Padding(
                        padding: const EdgeInsets.only(top: RegulaSpace.x12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          spacing: RegulaSpace.x8,
                          children: actions,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Working extends StatelessWidget {
  const _Working(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: RegulaSpace.x16,
    children: [
      Semantics(liveRegion: true, child: FileHeading(text)),
      ExcludeSemantics(
        child: LinearProgressIndicator(
          color: context.colors.ink,
          backgroundColor: context.colors.line,
          borderRadius: BorderRadius.circular(RegulaRadius.cell),
        ),
      ),
    ],
  );
}

class FileHeading extends StatelessWidget {
  const FileHeading(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(
      text,
      style: RegulaText.sectionLarge.copyWith(color: context.colors.ink),
    ),
  );
}

class FileText extends StatelessWidget {
  const FileText(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) =>
      Text(text, style: RegulaText.body.copyWith(color: context.colors.sub));
}

class FileError extends StatelessWidget {
  const FileError(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Text(
      text,
      style: RegulaText.bodySmall.copyWith(color: context.colors.blood),
    ),
  );
}

/// The heading and the text of a finished task.
class FileDone extends StatelessWidget {
  const FileDone({required this.title, required this.body, super.key});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: RegulaSpace.x8,
    children: [
      Semantics(liveRegion: true, child: FileHeading(title)),
      FileText(body),
    ],
  );
}

/// The white cards of `Import-Error`.
class FileCard extends StatelessWidget {
  const FileCard({
    required this.title,
    required this.detail,
    this.icon,
    super.key,
  });

  final String title;
  final String detail;
  final RegulaGlyph? icon;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final icon = this.icon;
    return MergeSemantics(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.card,
          borderRadius: BorderRadius.circular(RegulaRadius.card),
        ),
        child: Padding(
          padding: const EdgeInsets.all(RegulaSpace.card),
          child: Row(
            spacing: RegulaSpace.x12,
            children: [
              if (icon != null) RegulaIcon(icon, semanticLabel: null, size: 26),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: icon == null ? 6 : 2,
                  children: [
                    Text(
                      title,
                      style: RegulaText.body.copyWith(
                        fontWeight: FontWeight.w600,
                        color: colors.ink,
                      ),
                    ),
                    Text(
                      detail,
                      style:
                          (icon == null
                                  ? RegulaText.bodySmall
                                  : RegulaText.note)
                              .copyWith(color: colors.sub),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
