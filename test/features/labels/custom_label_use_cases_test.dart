import 'package:drift/native.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:regula/data/regula_database.dart';
import 'package:regula/domain/custom_labels.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/entitlement.dart';
import 'package:regula/domain/label_catalog.dart';
import 'package:regula/domain/records.dart';
import 'package:regula/features/labels/add_custom_label.dart';
import 'package:regula/features/labels/rename_custom_label.dart';
import 'package:regula/l10n/generated/app_localizations.dart';

void main() {
  final tr = lookupAppLocalizations(const Locale('tr'));
  final en = lookupAppLocalizations(const Locale('en'));
  final today = Day(2026, 12, 22);
  late RegulaDatabase database;

  setUp(() async {
    database = RegulaDatabase.withExecutor(NativeDatabase.memory());
    addTearDown(database.close);
    await database.setUpLabels({TrackingTopic.pcos});
  });

  Future<CustomLabelResult> add(
    String name, {
    Entitlement entitlement = Entitlement.free,
    AppLocalizations? l10n,
  }) => addCustomLabel(
    database,
    name: name,
    kind: LabelKind.presence,
    entitlement: entitlement,
    l10n: l10n ?? tr,
  );

  Future<List<Label>> custom() async => [
    for (final label in await database.readLabels())
      if (label.customName != null) label,
  ];

  test('free has room for three, closed ones count', () async {
    for (final name in ['a', 'b', 'c']) {
      expect(await add(name), isA<CustomLabelSaved>());
    }
    await database.setLabelEnabled((await custom()).first.id, enabled: false);
    expect(await add('d'), isA<CustomLabelLimitReached>());
    expect(await custom(), hasLength(3));
  });

  test('deleting an unused label makes room for a new one', () async {
    for (final name in ['a', 'b', 'c']) {
      await add(name);
    }
    final [used, unused, _] = await custom();
    await database.saveDayLabel(DayLabel(day: today, labelId: used.id));
    expect(await add('d'), isA<CustomLabelLimitReached>());

    expect(await database.deleteCustomLabel(used.id), isA<LabelHasRecords>());
    expect(await add('d'), isA<CustomLabelLimitReached>());

    expect(await database.deleteCustomLabel(unused.id), isA<LabelDeleted>());
    expect(await add('d'), isA<CustomLabelSaved>());
    expect((await custom()).map((l) => l.customName), ['a', 'c', 'd']);
    expect(await add('e'), isA<CustomLabelLimitReached>());
  });

  test('plus and pro have no limit', () async {
    for (final entitlement in [Entitlement.plus, Entitlement.pro]) {
      for (var i = 0; i < 6; i++) {
        expect(
          await add('${entitlement.name} $i', entitlement: entitlement),
          isA<CustomLabelSaved>(),
        );
      }
    }
    expect(await custom(), hasLength(12));
  });

  test('seven labels after the plan ended: all work, no new one', () async {
    for (var i = 0; i < 7; i++) {
      await add('label $i', entitlement: Entitlement.plus);
    }
    expect(await add('new'), isA<CustomLabelLimitReached>());

    final labels = await custom();
    expect(labels, hasLength(7));
    for (final label in labels) {
      await database.saveDayLabel(DayLabel(day: today, labelId: label.id));
      expect(
        await renameCustomLabel(
          database,
          id: label.id,
          name: 'renamed ${label.id}',
          l10n: tr,
        ),
        isA<CustomLabelSaved>(),
      );
      await database.setLabelEnabled(label.id, enabled: false);
      await database.setLabelEnabled(label.id, enabled: true);
    }
    expect(await database.readDayLabels(today), hasLength(7));
    expect(
      (await custom()).every((l) => l.enabled && l.customName![0] == 'r'),
      isTrue,
    );
  });

  test('a built-in name in the current language is taken', () async {
    // Closed for the chosen topic, but still taken.
    expect(await add(' KRAMP '), isA<CustomLabelNameTaken>());
    expect(await add('Cramps', l10n: en), isA<CustomLabelNameTaken>());
    expect(await add('Cramps'), isA<CustomLabelSaved>());
    expect(
      await renameCustomLabel(
        database,
        id: (await custom()).single.id,
        name: 'akne',
        l10n: tr,
      ),
      isA<CustomLabelNameTaken>(),
    );
    expect((await custom()).single.customName, 'Cramps');
  });

  test('a bad name is reported by its problem', () async {
    final result = await add('  ');
    expect((result as CustomLabelNameInvalid).problem, LabelNameProblem.empty);
  });
}
