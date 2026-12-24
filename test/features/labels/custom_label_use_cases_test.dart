import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:regula/data/regula_database.dart';
import 'package:regula/domain/custom_labels.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/entitlement.dart';
import 'package:regula/domain/label_catalog.dart';
import 'package:regula/domain/records.dart';
import 'package:regula/features/labels/add_custom_label.dart';
import 'package:regula/features/labels/rename_custom_label.dart';

void main() {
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
  }) => addCustomLabel(
    database,
    name: name,
    kind: LabelKind.presence,
    entitlement: entitlement,
  );

  Future<CustomLabelResult> rename(int id, String name) =>
      renameCustomLabel(database, id: id, name: name);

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

  test('every diary has its own room', () async {
    for (final name in ['a', 'b', 'c']) {
      await add(name);
    }
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final other = RegulaDatabase.withExecutor(NativeDatabase.memory());
    addTearDown(other.close);
    for (final name in ['a', 'b', 'c']) {
      expect(
        await addCustomLabel(
          other,
          name: name,
          kind: LabelKind.presence,
          entitlement: Entitlement.free,
        ),
        isA<CustomLabelSaved>(),
      );
    }
    expect(await add('d'), isA<CustomLabelLimitReached>());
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

  group('at the same time', () {
    test('new labels stop at the limit', () async {
      await add('a');
      await add('b');
      final results = await Future.wait([
        for (final name in ['c', 'd', 'e', 'f']) add(name),
      ]);
      expect(results.whereType<CustomLabelSaved>(), hasLength(1));
      expect(results.whereType<CustomLabelLimitReached>(), hasLength(3));
      expect(await custom(), hasLength(3));
    });

    test('one name makes one label', () async {
      final results = await Future.wait([
        for (final name in ['ofis', 'Ofis', ' OFİS'])
          add(name, entitlement: Entitlement.plus),
      ]);
      expect(results.whereType<CustomLabelSaved>(), hasLength(1));
      expect(results.whereType<CustomLabelNameTaken>(), hasLength(2));
      expect(await custom(), hasLength(1));
    });

    test('two labels do not get the same new name', () async {
      await add('a');
      await add('b');
      final [a, b] = await custom();
      final results = await Future.wait([rename(a.id, 'c'), rename(b.id, 'C')]);
      expect(results.whereType<CustomLabelSaved>(), hasLength(1));
      expect(results.whereType<CustomLabelNameTaken>(), hasLength(1));
      expect((await custom()).map((l) => l.customName), ['c', 'b']);
    });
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
        await rename(label.id, 'renamed ${label.id}'),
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

  test('a built-in name is taken in every language', () async {
    for (final name in [
      // Turkish and English, open and closed for the chosen topic.
      ...[' KRAMP ', 'akne', 'cramps', 'Fatigue', 'TRAVEL', 'yolculuk'],
      ...['Kramp\u200B', 'Mi\u00ADgren atağı'],
    ]) {
      expect(await add(name), isA<CustomLabelNameTaken>(), reason: name);
    }
    expect(await add('Ofis'), isA<CustomLabelSaved>());
    final id = (await custom()).single.id;
    for (final name in ['akne', 'Acne']) {
      expect(await rename(id, name), isA<CustomLabelNameTaken>());
    }
    expect((await custom()).single.customName, 'Ofis');
  });

  test('without room the limit is the answer, whatever the name', () async {
    for (final name in ['a', 'b', 'c']) {
      await add(name);
    }
    for (final name in ['Kramp', 'a', '']) {
      expect(await add(name), isA<CustomLabelLimitReached>());
    }
  });

  test('a bad name is reported by its problem', () async {
    final result = await add('  ');
    expect((result as CustomLabelNameInvalid).problem, LabelNameProblem.empty);
  });
}
