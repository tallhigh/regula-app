import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:regula/app/routes.dart';
import 'package:regula/data/regula_database.dart';
import 'package:regula/domain/entitlement.dart';
import 'package:regula/domain/label_catalog.dart';
import 'package:regula/domain/records.dart';
import 'package:regula/services/purchases/entitlement_providers.dart';
import 'package:regula/ui/components/regula_icon.dart';
import 'package:regula/ui/components/regula_icon_button.dart';

import '../../services/purchases/fake_store.dart';
import '../patterns/support.dart';

export '../patterns/support.dart';

/// 40 characters, more than a name can have. A backup of another version could
/// bring one.
const longName = 'Uzun yolculuktan sonra gelen baş dönmesi';

class LabelsDiary extends TestDiary {
  bool labelsBroken = false;
  bool labelWritesBroken = false;

  /// Reads of the labels wait for this.
  Completer<void>? labelsGate;

  @override
  Future<List<Label>> readLabels() async {
    await labelsGate?.future;
    if (labelsBroken) throw failure;
    return super.readLabels();
  }

  @override
  Future<void> setLabelEnabled(int id, {required bool enabled}) async {
    if (labelWritesBroken) throw failure;
    return super.setLabelEnabled(id, enabled: enabled);
  }

  Future<List<Label>> custom() async => [
    for (final label in await readLabels())
      if (label.customName != null) label,
  ];

  Future<List<String?>> customNames() async => [
    for (final label in await custom()) label.customName,
  ];

  Future<Label> builtIn(BuiltInLabel label) async =>
      (await readLabels()).firstWhere((stored) => stored.key == label.name);
}

/// Adds custom labels without a limit or a check of the length.
Future<void> addCustom(RegulaDatabase diary, List<String> names) async {
  for (final name in names) {
    await diary.insertCustomLabel(
      name.length > 30 ? 'x' : name,
      LabelKind.presence,
      maxCustom: null,
      reservedNames: const [],
    );
    if (name.length > 30) {
      await diary.customStatement(
        "UPDATE labels SET custom_name = ? WHERE custom_name = 'x'",
        [name],
      );
    }
  }
}

/// `Labels.png`, but with the whole catalog.
Future<void> addLabelsDesign(RegulaDatabase diary) async {
  await diary.setUpLabels({TrackingTopic.irregularCycle});
  await addCustom(diary, ['Soğuk hava', 'Ofis günü']);
}

/// The app with an open diary on the label screen.
Future<(TodayApp, LabelsDiary)> pumpLabels(
  WidgetTester tester, {
  Future<void> Function(LabelsDiary diary) prepare = addLabelsDesign,
  Entitlement entitlement = Entitlement.free,
  void Function(LabelsDiary diary)? beforeOpening,
}) async {
  final diary = LabelsDiary();
  await prepare(diary);
  final app = await pumpToday(
    tester,
    makeSession: (_) => TodaySession(diary, locksWithPin: true),
    overrides: [
      // The screen about the plans asks a store.
      storeGatewayProvider.overrideWithValue(FakeStore()),
      entitlementStoreProvider.overrideWithValue(MemoryEntitlementStore()),
      entitlementProvider.overrideWith(() => FixedEntitlement(entitlement)),
    ],
  );
  beforeOpening?.call(diary);
  await openPath(tester, AppRoute.labels.path);
  return (app, diary);
}

Finder iconButton(RegulaGlyph glyph, [String? label]) => find.byWidgetPredicate(
  (widget) =>
      widget is RegulaIconButton &&
      widget.glyph == glyph &&
      (label == null || widget.semanticLabel.contains(label)),
);

Future<void> tapOn(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
}
