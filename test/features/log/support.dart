import 'dart:async';

import 'package:drift/drift.dart' show QueryExecutor;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/app/routes.dart';
import 'package:regula/data/cipher.dart';
import 'package:regula/data/regula_database.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/entitlement.dart';
import 'package:regula/domain/label_catalog.dart';
import 'package:regula/domain/records.dart';
import 'package:regula/features/log/log_screen.dart';
import 'package:regula/services/purchases/entitlement_providers.dart';
import 'package:regula/ui/components/flow_picker.dart';
import 'package:regula/ui/components/list_group.dart';
import 'package:regula/ui/components/mood_picker.dart';
import 'package:regula/ui/components/pain_scale.dart';
import 'package:regula/ui/components/regula_icon.dart';
import 'package:regula/ui/components/regula_icon_button.dart';
import 'package:regula/ui/components/regula_switch.dart';
import 'package:regula/ui/components/regula_tab_bar.dart';
import 'package:regula/ui/components/regula_text_field.dart';
import 'package:regula/ui/components/severity_chip.dart';

import '../../data/support.dart';
import '../patterns/support.dart' show FixedEntitlement;
import '../today/support.dart';

export '../today/support.dart';

/// The app with the record screen of [open] above Today, which is [day].
Future<TodayApp> pumpLog(
  WidgetTester tester, {
  Day? open,
  Day? day,
  Future<void> Function(TestDiary diary)? prepare,
  TestDiary? using,
}) async {
  final app = await pumpToday(
    tester,
    day: day,
    prepare: prepare,
    using: using,
    // The label screen asks for it. The real one waits for the store.
    overrides: [
      entitlementProvider.overrideWith(
        () => FixedEntitlement(Entitlement.free),
      ),
    ],
  );
  await openLog(tester, open ?? day ?? designDay);
  app.diary.logs.clear();
  app.diary.labelWrites.clear();
  app.reminders.noted = 0;
  return app;
}

Future<void> openLog(WidgetTester tester, Day day) async {
  // Completes when the screen is left.
  unawaited(
    GoRouter.of(tester.element(find.byType(RegulaTabBar)))
        .push<void>(AppRoute.logOf(day)),
  );
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
  expect(find.byType(LogScreen), findsOneWidget);
}

/// Encrypted as on the phone, but without its own isolate.
QueryExecutor encryptedFile() => NativeDatabase(
  tempDatabaseFile()..parent.createSync(recursive: true),
  setup: (database) => unlock(database, testKey()),
);

TestDiary encryptedDiary() => TestDiary(encryptedFile());

/// A diary whose writes can fail one by one, or be stopped at.
class LogDiary extends TestDiary {
  LogDiary([super.executor]);

  bool draftsBroken = false;
  bool labelsBroken = false;
  bool medicationsBroken = false;

  /// Runs once, when a day was saved and is about to be read again.
  void Function()? afterSaving;
  bool _isDraftGone = false;
  bool _isSaved = false;

  /// Saving a day takes its draft away as the last step.
  @override
  Future<T> transaction<T>(
    Future<T> Function() action, {
    bool requireNew = false,
  }) async {
    final result = await super.transaction(action, requireNew: requireNew);
    if (_isDraftGone) _isSaved = true;
    _isDraftGone = false;
    return result;
  }

  @override
  Future<void> writeLogDraft(Day day, String? draft) async {
    if (draftsBroken) throw failure;
    await super.writeLogDraft(day, draft);
    _isDraftGone = draft == null;
  }

  @override
  Future<List<Period>> readPeriods() {
    if (_isSaved) {
      _isSaved = false;
      final run = afterSaving;
      afterSaving = null;
      run?.call();
    }
    return super.readPeriods();
  }

  @override
  Future<void> saveDayLabel(DayLabel record) async {
    if (labelsBroken) throw failure;
    return super.saveDayLabel(record);
  }

  @override
  Future<void> addMedicationLog(
    Day day, {
    required String name,
    required String? dose,
    required MedicationKind kind,
    required int? minuteOfDay,
  }) async {
    if (medicationsBroken) throw failure;
    return super.addMedicationLog(
      day,
      name: name,
      dose: dose,
      kind: kind,
      minuteOfDay: minuteOfDay,
    );
  }
}

extension LogApp on TodayApp {
  Future<void> _tap(Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }

  Finder _in(Type type, String text) =>
      find.descendant(of: find.byType(type), matching: find.text(text));

  Future<void> bleeding(String level) => _tap(_in(FlowPicker, level));
  Future<void> pain(int level) => _tap(_in(PainScale, '$level'));
  Future<void> mood(String level) => _tap(_in(MoodPicker, level));
  Future<void> chip(String label) =>
      _tap(find.widgetWithText(SeverityChip, label));

  Future<void> icon(RegulaGlyph glyph) => _tap(
    find.byWidgetPredicate(
      (widget) => widget is RegulaIconButton && widget.glyph == glyph,
    ),
  );

  Future<void> noSymptoms() => _tap(
    find.descendant(
      of: find.widgetWithText(RegulaSwitchRow, tr.logNoSymptoms),
      matching: find.byType(RegulaSwitch),
    ),
  );

  Finder field(String label) => find.descendant(
    of: find.byWidgetPredicate(
      (widget) => widget is RegulaTextField && widget.label == label,
    ),
    matching: find.byType(TextField),
  );

  Future<void> type(String label, String text) async {
    await tester.ensureVisible(field(label));
    await tester.enterText(field(label), text);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }

  Future<void> save() => press(tr.save);

  /// Longer than the draft waits.
  Future<void> draftTime() async {
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
  }

  bool get isOpen => find.byType(LogScreen).evaluate().isNotEmpty;

  Future<Map<String, int?>> labels(Day day) async {
    final keys = {
      for (final label in await diary.readLabels()) label.id: label.key,
    };
    return {
      for (final record in await diary.readDayLabels(day))
        keys[record.labelId]!: record.severity,
    };
  }

  Future<List<String>> medications(Day day) async => [
    for (final (:log, :medication) in await diary.readDayMedications(day))
      '${medication.name}|${medication.dose}|${medication.kind.name}|'
          '${log.minuteOfDay}',
  ];
}

Future<void> addLabel(
  RegulaDatabase diary,
  BuiltInLabel label,
  Day day, [
  int? severity,
]) async {
  final id = (await diary.readLabels())
      .firstWhere((stored) => stored.key == label.name)
      .id;
  await diary.saveDayLabel(DayLabel(day: day, labelId: id, severity: severity));
}

/// `Log.png`: cycle day 29 with every part filled in.
Future<void> addLogDesign(RegulaDatabase diary) async {
  await addExample(diary);
  await addLabel(diary, BuiltInLabel.cramps, designDay, 2);
  await addLabel(diary, BuiltInLabel.fatigue, designDay, 1);
  await addLabel(diary, BuiltInLabel.bloating, designDay, 1);
  await diary.saveDayLog(
    DayLog(
      day: designDay,
      bleeding: Bleeding.none,
      pain: 3,
      mood: 2,
      sleepMinutes: 345,
    ),
  );
  await diary.addMedicationLog(
    designDay,
    name: 'İbuprofen',
    dose: '400 mg',
    kind: MedicationKind.medication,
    minuteOfDay: 550,
  );
  await diary.addMedicationLog(
    designDay.addDays(-1),
    name: 'Magnezyum',
    dose: null,
    kind: MedicationKind.supplement,
    minuteOfDay: null,
  );
}
