import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/app/routes.dart';
import 'package:regula/data/database_failure.dart';
import 'package:regula/domain/records.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/services/backup/backup_failure.dart';
import 'package:regula/services/file_exchange.dart';

import '../../support/golden.dart';
import '../../support/overflow.dart';
import 'support.dart';

/// 84 KB, as in the design.
PickedFile _file() => PickedFile('regula-2026-12-06.regula', Uint8List(85000));

typedef _Show = Future<void> Function(
  WidgetTester tester,
  AppLocalizations l10n,
  Locale locale,
);

_Show _backup({
  String first = '',
  String second = '',
  bool press = false,
  FileHandover answer = FileHandover.done,
  bool real = false,
  String Function(AppLocalizations l10n)? until,
}) => (tester, l10n, locale) async {
  final app = await FilesApp.start(
    tester,
    locale: locale,
    service: real ? null : FailingBackups(),
    exchange: FakeExchange()..answer = answer,
  );
  await app.open(AppRoute.backup);
  if (!press) return;
  await tester.enterText(passwordFields.first, first);
  await tester.enterText(passwordFields.last, second);
  await app.tap(l10n.screenBackup);
  await app.until(find.text(until!(l10n)));
};

_Show _csv({bool confirm = false, bool done = false}) =>
    (tester, l10n, locale) async {
      final app = await FilesApp.start(tester, locale: locale);
      await app.open(AppRoute.csvExport);
      if (!confirm && !done) return;
      await app.tap(l10n.csvCreate);
      if (!done) return;
      await app.tap(l10n.csvConfirm);
      await app.until(find.text(l10n.csvDone));
    };

/// The picker gives [pick], and the password is typed unless [check] fails.
_Show _restore({
  FilePick? pick,
  Exception? check,
  Exception? open,
  bool password = false,
  bool press = false,
}) => (tester, l10n, locale) async {
  final app = await FilesApp.start(
    tester,
    locale: locale,
    service: FailingBackups(onCheck: check, onOpen: open),
  );
  await app.open(AppRoute.restore);
  if (pick == null) return;
  app.exchange.pickAnswer = pick;
  await app.tap(l10n.restorePick);
  await tester.pump(const Duration(milliseconds: 500));
  if (!password) return;
  await app.until(passwordFields);
  await tester.enterText(passwordFields, 'yanlisparola');
  await tester.pump();
  if (!press) return;
  // The cursor would blink in the picture.
  FocusManager.instance.primaryFocus?.unfocus();
  await app.tap(l10n.continueAction);
};

_Show _question({bool replace = false, bool done = false}) =>
    (tester, l10n, locale) async {
      final file = await backupOf(tester, [DayLog(day: day, pain: 1)]);
      final app = await FilesApp.start(tester, locale: locale);
      if (!done) await app.diary.saveDayLog(DayLog(day: day, mood: 3));
      app.exchange.pickAnswer = file;
      await app.open(AppRoute.restore);
      await app.tap(l10n.restorePick);
      await app.until(passwordFields);
      await tester.enterText(passwordFields, goodPassword);
      await app.tap(l10n.continueAction);
      await app.until(
        find.text(done ? l10n.restoreDone : l10n.restoreModeTitle),
      );
      if (!replace) return;
      await app.tap(l10n.restoreReplace);
      await app.until(find.text(l10n.restoreReplaceTitle));
    };

final _screens = <String, _Show>{
  'backup': _backup(),
  'backup_short': _backup(
    first: 'kısa',
    second: 'kısa',
    press: true,
    until: (l10n) => l10n.backupPasswordTooShort(8),
  ),
  'backup_mismatch': _backup(
    first: 'doğru parola',
    second: 'doğru parol',
    press: true,
    until: (l10n) => l10n.backupPasswordMismatch,
  ),
  'backup_working': _backup(
    first: goodPassword,
    second: goodPassword,
    press: true,
    until: (l10n) => l10n.backupWorking,
  ),
  'backup_ready': _backup(
    first: goodPassword,
    second: goodPassword,
    press: true,
    real: true,
    answer: FileHandover.failed,
    until: (l10n) => l10n.backupReady,
  ),
  'backup_done': _backup(
    first: goodPassword,
    second: goodPassword,
    press: true,
    real: true,
    until: (l10n) => l10n.backupDone,
  ),
  'missing': (tester, l10n, locale) async {
    final app = await FilesApp.start(
      tester,
      locale: locale,
      defaultExchange: true,
    );
    await app.open(AppRoute.restore);
  },
  'csv': _csv(),
  'csv_confirm': _csv(confirm: true),
  'csv_done': _csv(confirm: true, done: true),
  'restore': _restore(),
  'restore_password': _restore(pick: _file(), password: true),
  'restore_working': _restore(pick: _file(), password: true, press: true),
  'restore_question': _question(),
  'restore_replace': _question(replace: true),
  'restore_done': _question(done: true),
  // `Import-Error`.
  'error_wrong_password': _restore(
    pick: _file(),
    open: BackupFailure.wrongPassword,
    password: true,
    press: true,
  ),
  for (final failure in [
    BackupFailure.damaged,
    BackupFailure.truncated,
    BackupFailure.newerVersion,
    BackupFailure.notABackup,
    BackupFailure.settingsOutOfRange,
    BackupFailure.tooLarge,
  ])
    'error_${failure.name}': _restore(pick: _file(), check: failure),
  'error_unreadable': _restore(pick: const PickFailed()),
  'error_outOfMemory': _restore(
    pick: _file(),
    open: BackupFailure.outOfMemory,
    password: true,
    press: true,
  ),
  'error_database': _restore(
    pick: _file(),
    open: const DatabaseFailure(DatabaseFailureKind.operation),
    password: true,
    press: true,
  ),
};

/// These also in a mirrored layout, with large text and on a small phone. The
/// others have the same parts.
const _variants = {
  'backup_mismatch',
  'csv',
  'restore_question',
  'error_wrong_password',
  'error_settingsOutOfRange',
};

void main() {
  setUpAll(loadAppFonts);

  // The design is drawn for iOS.
  final ios = TargetPlatformVariant.only(TargetPlatform.iOS);
  const tr = Locale('tr', 'TR');
  const he = Locale('he');

  for (final MapEntry(key: name, value: show) in _screens.entries) {
    for (final (variant, brightness, locale, scale, size) in [
      ('light', Brightness.light, tr, 1.0, goldenSize),
      ('dark', Brightness.dark, tr, 1.0, goldenSize),
      if (_variants.contains(name)) ...[
        ('light_rtl', Brightness.light, he, 1.0, goldenSize),
        ('light_text_200', Brightness.light, tr, 2.0, goldenSize),
        ('light_small', Brightness.light, tr, 1.0, const Size(320, 568)),
      ],
    ]) {
      testWidgets('${name}_$variant golden', (tester) async {
        useGoldenDevice(tester, brightness: brightness, locale: locale);
        tester.view.physicalSize = size * goldenPixelRatio;
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        // The status bar of the design.
        if (size == goldenSize) {
          tester.view.padding = const FakeViewPadding(
            top: 46 * goldenPixelRatio,
          );
        }
        await show(tester, lookupAppLocalizations(locale), locale);
        expect(tester.takeException(), isNull);
        expect(clippedTexts(tester), isEmpty);
        await expectLater(
          captureScreen(tester),
          matchesGoldenFile('goldens/${name}_$variant.png'),
        );
      }, variant: ios);
    }
  }

  testWidgets('nothing is cut off at 320x568', (tester) async {
    for (final scale in [1.0, 2.0]) {
      for (final locale in const [tr, Locale('en'), he]) {
        for (final MapEntry(key: name, value: show) in _screens.entries) {
          useGoldenDevice(tester, locale: locale);
          tester.view.physicalSize = const Size(320, 568) * goldenPixelRatio;
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          await show(tester, lookupAppLocalizations(locale), locale);
          final where = '$name $scale $locale';
          expect(tester.takeException(), isNull, reason: where);
          expect(clippedTexts(tester), isEmpty, reason: where);
          await tester.pumpWidget(const SizedBox());
        }
      }
    }
  });
}
