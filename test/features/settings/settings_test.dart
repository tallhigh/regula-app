import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/app/language.dart';
import 'package:regula/app/language_names.dart';
import 'package:regula/app/routes.dart';
import 'package:regula/core/app_locales.dart';
import 'package:regula/domain/entitlement.dart';
import 'package:regula/domain/label_catalog.dart';
import 'package:regula/domain/reminder_schedule.dart';
import 'package:regula/features/settings/app_version.dart';
import 'package:regula/features/settings/choice_page.dart';
import 'package:regula/features/settings/settings_screen.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/services/device_settings.dart';
import 'package:regula/services/notifications/notification_channel.dart';
import 'package:regula/services/notifications/reminders.dart';
import 'package:regula/ui/components/choice_list.dart';
import 'package:regula/ui/components/regula_button.dart';
import 'package:regula/ui/components/regula_icon.dart';
import 'package:regula/ui/theme/regula_colors.dart';

import 'support.dart';

void main() {
  /// The row of a switch.
  Finder switchOf(String title) => find.descendant(
    of: find
        .ancestor(of: find.text(title), matching: find.byType(MergeSemantics))
        .first,
    matching: find.byType(Switch),
  );
  bool isOn(WidgetTester tester, String title) =>
      tester.widget<Switch>(switchOf(title)).value;

  RegulaColors colorsOf(WidgetTester tester) =>
      tester.element(find.byType(Scaffold).last).colors;

  group('language', () {
    testWidgets('changes texts, dates, numbers and direction at once', (
      tester,
    ) async {
      final app = await pumpSettings(tester);
      await openTab(tester, 1);
      expect(find.text('Aralık 2026'), findsOneWidget);
      await openTab(tester, 4);
      await app.press(tr.screenLanguage);
      final screen = tester.state(find.byType(ChoicePage<String?>));

      await app.press('English');
      final en = lookupAppLocalizations(const Locale('en'));
      expect(find.text(en.screenLanguage), findsOneWidget);
      expect(app.container.read(regionalFormatProvider).number(1.5), '1.5');

      await app.press('Türkçe');
      expect(find.text(tr.screenLanguage), findsOneWidget);
      expect(app.container.read(regionalFormatProvider).number(1.5), '1,5');

      // Not in the list before it is translated. The choice itself works.
      await app.container
          .read(languageProvider.notifier)
          .select(const Locale('ar'));
      await tester.pumpAndSettle();
      expect(
        Directionality.of(tester.element(find.byType(ChoicePage<String?>))),
        TextDirection.rtl,
      );
      // The same screen all along: nothing was started again.
      expect(tester.state(find.byType(ChoicePage<String?>)), same(screen));
      expect(app.device.values[DeviceSetting.language], 'ar');

      // The calendar was built before the change and follows too.
      await goBack(tester);
      await openTab(tester, 1);
      expect(find.text('Aralık 2026'), findsNothing);
      expect(
        find.text(
          app.container.read(regionalFormatProvider).monthYear(2026, 12),
        ),
        findsOneWidget,
      );
    });

    List<String> listed(WidgetTester tester) => [
      for (final (_, text)
          in tester
              .widget<RegulaChoiceList<String?>>(
                find.byType(RegulaChoiceList<String?>),
              )
              .choices)
        text,
    ];

    testWidgets('only translated ones, in their own words, and the device', (
      tester,
    ) async {
      final app = await pumpSettings(
        tester,
        device: MemoryDeviceSettings({DeviceSetting.language: 'en'}),
      );
      final en = lookupAppLocalizations(const Locale('en'));
      expect(find.text('English'), findsOneWidget);
      await app.press(en.screenLanguage);
      expect(listed(tester), [
        en.settingsDeviceLanguage('Türkçe'),
        'English',
        'Türkçe',
      ]);
      await app.press(en.settingsDeviceLanguage('Türkçe'));
      expect(find.text(tr.screenLanguage), findsOneWidget);
      expect(app.device.values, isEmpty);
    });

    testWidgets('a device language without texts: English, and it says so', (
      tester,
    ) async {
      tester.platformDispatcher
        ..localeTestValue = const Locale('de', 'DE')
        ..localesTestValue = const [Locale('de', 'DE')];
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      final app = await pumpSettings(tester);
      final en = lookupAppLocalizations(const Locale('en'));
      expect(find.text(en.settingsDeviceLanguage('English')), findsOneWidget);
      expect(find.textContaining('Deutsch'), findsNothing);
      // Dates and numbers are those of the device all the same.
      expect(app.container.read(regionalFormatProvider).number(1.5), '1,5');
      await app.press(en.screenLanguage);
      expect(listed(tester), hasLength(3));
    });

    testWidgets('a stored one that is not offered: the device', (tester) async {
      final app = await pumpSettings(
        tester,
        device: MemoryDeviceSettings({DeviceSetting.language: 'de'}),
      );
      expect(app.container.read(languageProvider), isNull);
      await app.press(tr.screenLanguage);
      expect(
        tester
            .widget<RegulaChoiceList<String?>>(
              find.byType(RegulaChoiceList<String?>),
            )
            .value,
        isNull,
      );
      await app.press('Türkçe');
      expect(app.device.values[DeviceSetting.language], 'tr');
    });

    test('a language is offered as soon as its file has texts', () {
      final withTexts = {
        for (final file in Directory('lib/l10n').listSync().whereType<File>())
          if (file.path.endsWith('.arb'))
            if ((jsonDecode(file.readAsStringSync()) as Map<String, Object?>)
                .keys
                .any((key) => !key.startsWith('@')))
              file.uri.pathSegments.last
                  .replaceFirst('app_', '')
                  .replaceFirst('.arb', '')
                  .replaceFirst('_', '-'),
      };
      expect(translatedLanguages, withTexts);
    });

    test('there is a name for each language and no other', () {
      expect(languageNames.keys.toSet(), {
        for (final locale in AppLocales.supported) locale.toLanguageTag(),
      });
      expect(languageNames.values.toSet(), hasLength(languageNames.length));
    });

    testWidgets('one that cannot be stored is not taken', (tester) async {
      final app = await pumpSettings(tester);
      app.device.broken = true;
      await app.press(tr.screenLanguage);
      await app.press('English');
      expect(find.text(tr.saveFailed), findsOneWidget);
      expect(app.container.read(languageProvider), isNull);
      app.device.broken = false;
      await app.press('English');
      expect(find.text(tr.saveFailed), findsNothing);
    });
  });

  testWidgets('the appearance changes at once and outlives a restart', (
    tester,
  ) async {
    final app = await pumpSettings(tester);
    await app.press(tr.screenAppearance);
    expect(colorsOf(tester).bg, RegulaColors.light.bg);
    await app.press(tr.appearanceDark);
    expect(colorsOf(tester).bg, RegulaColors.dark.bg);

    await tester.pumpWidget(const SizedBox());
    await pumpSettings(tester, device: app.device);
    expect(colorsOf(tester).bg, RegulaColors.dark.bg);
    expect(find.text(tr.appearanceDark), findsOneWidget);
  });

  testWidgets('the calendar starts the week as chosen', (tester) async {
    final app = await pumpSettings(tester);
    int first() => app.container.read(regionalFormatProvider).firstDayOfWeek;

    expect(first(), DateTime.monday);
    await openTab(tester, 1);
    final monday = textsOn(tester);
    await openTab(tester, 4);
    await app.press(tr.screenWeekStart);
    await app.press('Pazar');
    await goBack(tester);
    expect(find.text('Pazar'), findsOneWidget);
    expect(first(), DateTime.sunday);
    await openTab(tester, 1);
    double left(String day) => tester.getTopLeft(find.text(day)).dx;
    expect(left(tr.weekdaySunday), lessThan(left(tr.weekdayMonday)));
    expect(textsOn(tester), isNot(monday));

    await openTab(tester, 4);
    await app.press(tr.screenWeekStart);
    await app.press(tr.weekStartRegion('Pazartesi'));
    expect(first(), DateTime.monday);
    expect(app.device.values, isEmpty);
  });

  group('predictions', () {
    testWidgets('off and on again reaches Today and the calendar', (
      tester,
    ) async {
      final app = await pumpSettings(tester);
      Future<List<String>> tab(int index) async {
        await openTab(tester, index);
        return textsOn(tester);
      }

      final today = await tab(0);
      final calendar = await tab(1);
      expect(calendar, contains(tr.calendarExpectedRange));
      await openTab(tester, 4);
      await app.flip(tr.showPredictions);
      expect(isOn(tester, tr.showPredictions), isFalse);
      expect(await app.diary.readShowPredictions(), isFalse);
      expect(await tab(0), isNot(today));
      expect(await tab(1), isNot(contains(tr.calendarExpectedRange)));

      await openTab(tester, 4);
      await app.flip(tr.showPredictions);
      expect(await tab(0), today);
      expect(await tab(1), calendar);
    });

    testWidgets('a change that is not stored goes back', (tester) async {
      final app = await pumpSettings(tester);
      app.diary.settingsBroken = true;
      await app.flip(tr.showPredictions);
      expect(isOn(tester, tr.showPredictions), isTrue);
      expect(find.text(tr.saveFailed), findsOneWidget);
    });
  });

  testWidgets('a diary that cannot be read, then can', (tester) async {
    final app = await pumpSettings(
      tester,
      beforeOpening: (diary) => diary.topicsBroken = true,
    );
    expect(find.text(tr.loadFailed), findsOneWidget);
    // Neither on nor off.
    expect(find.byType(Switch), findsOneWidget);
    app.diary.topicsBroken = false;
    await app.press(tr.tryAgain);
    expect(find.text(tr.loadFailed), findsNothing);
    expect(isOn(tester, tr.showPredictions), isTrue);
  });

  testWidgets('topics: stored with the button only', (tester) async {
    final app = await pumpSettings(tester);
    final both = tr.settingsTopicsJoin(tr.topicPcos, tr.topicMigraine);
    expect(find.text(both), findsOneWidget);
    await app.press(tr.screenTrackedTopics);
    await app.press(tr.topicMigraine);
    expect(await app.diary.readTrackingTopics(), hasLength(2));

    app.diary.settingsBroken = true;
    await app.press(tr.save);
    expect(find.text(tr.saveFailed), findsOneWidget);
    app.diary.settingsBroken = false;
    await app.press(tr.save);
    expect(find.byType(SettingsScreen), findsOneWidget);
    expect(find.text(both), findsNothing);
    expect(await app.diary.readTrackingTopics(), {TrackingTopic.pcos});
  });

  testWidgets('topics that cannot be read, then can', (tester) async {
    final app = await pumpSettings(tester);
    app.diary.topicsBroken = true;
    await app.press(tr.screenTrackedTopics);
    expect(find.text(tr.loadFailed), findsOneWidget);
    expect(find.text(tr.save), findsNothing);
    app.diary.topicsBroken = false;
    await app.press(tr.tryAgain);
    expect(find.text(tr.save), findsOneWidget);
  });

  testWidgets('the label row leads to the labels and counts them', (
    tester,
  ) async {
    final app = await pumpSettings(tester);
    expect(find.text(tr.settingsLabelCount(14)), findsOneWidget);
    await app.press(tr.screenLabels);
    expect(find.byType(SettingsScreen), findsNothing);
    await addCustomLabel(app.diary, 'mine');
    await goBack(tester);
    expect(find.text(tr.settingsLabelCount(15)), findsOneWidget);
  });

  group('reminder', () {
    const off = DailyReminder(access: NotificationAccess.askable);

    testWidgets('on, a new time, off', (tester) async {
      final app = await pumpSettings(tester, reminder: off);
      await app.flip(tr.screenReminder);
      expect(isOn(tester, tr.screenReminder), isTrue);
      await app.press(tr.settingsReminderTime);
      await tester.tap(find.bySemanticsLabel(tr.logTimeLess(tr.logTimeHour)));
      await tester.pump();
      await tester.tap(find.bySemanticsLabel(tr.logTimeMore(tr.logTimeMinute)));
      await app.press(tr.save);
      expect(app.reminders.state.time, const ClockTime(20, 5));
      expect(find.text('20:05'), findsOneWidget);
      // Told about today both times.
      expect(app.reminders.logged, hasLength(2));
      await app.flip(tr.screenReminder);
      expect(isOn(tester, tr.screenReminder), isFalse);
    });

    for (final (answer, text) in [
      (ReminderChange.denied, tr.settingsReminderDenied),
      (ReminderChange.deniedForGood, tr.settingsReminderBlocked),
      (ReminderChange.switchedOff, tr.settingsReminderBlocked),
      (ReminderChange.failed, tr.settingsReminderFailed),
    ]) {
      testWidgets('says why it stays off: ${answer.name}', (tester) async {
        final app = await pumpSettings(tester, reminder: off);
        app.reminders.answer = answer;
        await app.flip(tr.screenReminder);
        expect(isOn(tester, tr.screenReminder), isFalse);
        expect(find.text(text), findsOneWidget);
      });
    }

    testWidgets('a time that is not stored keeps the screen', (tester) async {
      final app = await pumpSettings(tester);
      app.reminders.answer = ReminderChange.failed;
      await app.press(tr.settingsReminderTime);
      await app.press(tr.save);
      expect(find.text(tr.settingsReminderFailed), findsOneWidget);
    });
  });

  group('plan', () {
    testWidgets('free: no subscription to manage', (tester) async {
      await pumpSettings(tester);
      expect(find.text(tr.settingsPlanFree), findsOneWidget);
      expect(find.text(tr.settingsManagePlan), findsNothing);
    });

    testWidgets('without the bridge the row says so', (tester) async {
      final app = await pumpSettings(tester, entitlement: Entitlement.plus);
      expect(find.text(tr.settingsPlanPlus), findsOneWidget);
      expect(find.text(tr.settingsManagePlanClosed), findsOneWidget);
      await app.press(tr.settingsManagePlan);
      expect(find.byType(SettingsScreen), findsOneWidget);
    });

    testWidgets('with it the store opens, or the user is told', (tester) async {
      final outside = FakeOutside();
      final app = await pumpSettings(
        tester,
        entitlement: Entitlement.pro,
        outside: outside,
      );
      await app.press(tr.settingsManagePlan);
      expect(outside.stores, 1);
      expect(find.text(tr.settingsManagePlanFailed), findsNothing);
      outside.opens = false;
      await app.press(tr.settingsManagePlan);
      expect(find.text(tr.settingsManagePlanFailed), findsOneWidget);
    });

    testWidgets('every other row is the same in each plan', (tester) async {
      final seen = <List<String>>[];
      for (final plan in Entitlement.values) {
        await tester.pumpWidget(const SizedBox());
        await pumpSettings(tester, entitlement: plan);
        final texts = textsOn(tester);
        seen.add(texts.sublist(texts.indexOf(tr.settingsTracking)));
      }
      expect(seen[1], seen[0]);
      expect(seen[2], seen[0]);
    });
  });

  group('about', () {
    testWidgets('unapproved texts are not in a release', (tester) async {
      for (final drafts in [true, false]) {
        await tester.pumpWidget(const SizedBox());
        await pumpSettings(tester, isRelease: !drafts);
        for (final (route, texts) in [
          (AppRoute.sources, [tr.sourcesDraft, tr.disclaimerDraft]),
          (AppRoute.privacyPolicy, [tr.privacyPolicyDraft]),
        ]) {
          await openPath(tester, route.path);
          for (final text in texts) {
            expect(find.text(text), drafts ? findsOneWidget : findsNothing);
          }
          expect(
            find.text(tr.textNotReady),
            drafts ? findsNothing : findsNWidgets(texts.length),
          );
          await goBack(tester);
        }
      }
    });

    test('only one place asks whether this is a release, and it does', () {
      final asking = [
        for (final file in Directory(
          'lib',
        ).listSync(recursive: true).whereType<File>())
          if (file.path.endsWith('.dart'))
            for (final line in file.readAsLinesSync())
              if (line.contains('kReleaseMode')) line,
      ];
      expect(asking, [
        'final isReleaseProvider = Provider<bool>((ref) => kReleaseMode);',
      ]);
    });

    testWidgets('the licenses open', (tester) async {
      await pumpSettings(tester);
      await tester.ensureVisible(find.text(tr.settingsLicenses));
      await tester.pumpAndSettle();
      await tester.tap(find.text(tr.settingsLicenses));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(LicensePage), findsOneWidget);
      // The files answer in real time.
      for (var i = 0; i < 50; i++) {
        if (find.text('IBM Plex').evaluate().isNotEmpty) break;
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.text('IBM Plex'), findsOneWidget);
      // Material's own icons would be empty boxes, their font is not shipped.
      expect(find.byType(RegulaIcon), findsOneWidget);
    });

    test('the version is the one of pubspec.yaml', () {
      expect(
        File('pubspec.yaml').readAsStringSync(),
        contains('\nversion: $appVersion+$appBuild\n'),
      );
    });
  });

  testWidgets('a double tap opens one screen', (tester) async {
    await pumpSettings(tester);
    await tester.ensureVisible(find.text(tr.screenLanguage));
    await tester.pumpAndSettle();
    final row = tester.getCenter(find.text(tr.screenLanguage));
    await tester.tapAt(row);
    await tester.tapAt(row);
    await tester.pumpAndSettle();
    await goBack(tester);
    expect(find.byType(SettingsScreen), findsOneWidget);
  });

  testWidgets('screen reader: headers, switches and radio buttons', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final app = await pumpSettings(tester);
    expect(
      tester.getSemantics(switchOf(tr.showPredictions)),
      isSemantics(
        label: tr.showPredictions,
        hasToggledState: true,
        isToggled: true,
      ),
    );
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await app.press(tr.screenAppearance);
    expect(
      tester.getSemantics(find.text(tr.appearanceSystem)),
      isSemantics(
        label: tr.appearanceSystem,
        isInMutuallyExclusiveGroup: true,
        hasCheckedState: true,
        isChecked: true,
        hasTapAction: true,
      ),
    );
    expect(
      tester.getSemantics(find.text(tr.appearanceDark)),
      isSemantics(hasCheckedState: true, isChecked: false),
    );
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    handle.dispose();
  });

  testWidgets('the save button of the topics waits for a change', (
    tester,
  ) async {
    final app = await pumpSettings(tester);
    await app.press(tr.screenTrackedTopics);
    VoidCallback? save() => tester
        .widget<RegulaButton>(find.widgetWithText(RegulaButton, tr.save))
        .onPressed;
    expect(save(), isNull);
    await app.press(tr.topicMigraine);
    expect(save(), isNotNull);
  });
}
