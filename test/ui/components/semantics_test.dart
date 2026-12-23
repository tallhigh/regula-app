import 'dart:ui' show SemanticsInputType;

import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/ui/components/duration_stepper.dart';
import 'package:regula/ui/components/flow_picker.dart';
import 'package:regula/ui/components/list_group.dart';
import 'package:regula/ui/components/mood_picker.dart';
import 'package:regula/ui/components/notice_card.dart';
import 'package:regula/ui/components/pain_scale.dart';
import 'package:regula/ui/components/regula_button.dart';
import 'package:regula/ui/components/regula_date_field.dart';
import 'package:regula/ui/components/regula_icon.dart';
import 'package:regula/ui/components/regula_icon_button.dart';
import 'package:regula/ui/components/regula_switch.dart';
import 'package:regula/ui/components/regula_text_field.dart';
import 'package:regula/ui/components/regula_top_bar.dart';
import 'package:regula/ui/components/section_card.dart';
import 'package:regula/ui/components/segmented_control.dart';
import 'package:regula/ui/components/severity_chip.dart';

import 'harness.dart';

void _ignore(Object? _) {}
void _tap() {}

SemanticsData _data(WidgetTester tester, Pattern label) =>
    tester.getSemantics(find.bySemanticsLabel(label)).getSemanticsData();

bool _hasTap(SemanticsData data) => data.hasAction(SemanticsAction.tap);

void _perform(WidgetTester tester, Pattern label, SemanticsAction action) {
  final node = tester.getSemantics(find.bySemanticsLabel(label));
  node.owner!.performAction(node.id, action);
}

/// Checks a single choice group: name, role and one node for each option.
void _expectGroup(
  WidgetTester tester, {
  required String group,
  required List<String> options,
  required String? selected,
  bool clearable = true,
}) {
  expect(_data(tester, group).role, SemanticsRole.radioGroup);
  for (final option in options) {
    final data = _data(tester, option);
    final isSelected = option == selected;
    expect(data.flagsCollection.isInMutuallyExclusiveGroup, isTrue);
    expect(
      data.flagsCollection.isChecked.name,
      isSelected ? 'isTrue' : 'isFalse',
      reason: option,
    );
    expect(_hasTap(data), isTrue, reason: option);
    expect(data.hint, isSelected && clearable ? 'Seçimi kaldırır' : '');
  }
}

void main() {
  testWidgets('buttons', (tester) async {
    await pumpComponent(
      tester,
      const Column(
        children: [
          RegulaButton.primary(label: 'Kaydet', onPressed: _tap),
          RegulaButton.secondary(label: 'Yedekle', onPressed: _tap),
          RegulaButton.text(label: 'Vazgeç', onPressed: _tap),
          RegulaButton.delete(label: 'Sil', onPressed: _tap),
          RegulaButton.deleteText(label: 'Bu regli sil', onPressed: _tap),
          RegulaButton.link(label: 'Düzenle', onPressed: _tap),
          RegulaButton.smallLink(label: 'Koşullar', onPressed: _tap),
          RegulaButton.primary(label: 'Devam', onPressed: null),
        ],
      ),
    );
    for (final label in [
      'Kaydet',
      'Yedekle',
      'Vazgeç',
      'Sil',
      'Bu regli sil',
      'Düzenle',
      'Koşullar',
      'Devam',
    ]) {
      final data = _data(tester, label);
      final enabled = label != 'Devam';
      expect(data.flagsCollection.isButton, isTrue);
      expect(data.flagsCollection.isEnabled.toBoolOrNull(), enabled);
      expect(_hasTap(data), enabled);
    }
  });

  testWidgets('flow picker', (tester) async {
    const options = ['Yok', 'Leke', 'Hafif', 'Orta', 'Yoğun'];
    for (final value in [null, 0, 3]) {
      await pumpComponent(tester, FlowPicker(value: value, onChanged: _ignore));
      _expectGroup(
        tester,
        group: 'Kanama',
        options: options,
        selected: value == null ? null : options[value],
      );
    }
  });

  testWidgets('pain scale', (tester) async {
    final options = [for (var i = 0; i <= 5; i++) 'Ağrı, 5 üzerinden $i'];
    for (final value in [null, 0, 3]) {
      await pumpComponent(tester, PainScale(value: value, onChanged: _ignore));
      _expectGroup(
        tester,
        group: 'Ağrı',
        options: options,
        // Filled lower levels are not selected.
        selected: value == null ? null : options[value],
      );
    }
  });

  testWidgets('mood picker', (tester) async {
    const options = ['Çok kötü', 'Kötü', 'Orta', 'İyi', 'Çok iyi'];
    for (final value in [null, 1, 4]) {
      await pumpComponent(tester, MoodPicker(value: value, onChanged: _ignore));
      _expectGroup(
        tester,
        group: 'Ruh hali',
        options: options,
        selected: value == null ? null : options[value - 1],
      );
    }
  });

  testWidgets('segmented control', (tester) async {
    await pumpComponent(
      tester,
      const SegmentedControl<int>(
        semanticLabel: 'Rapor süresi',
        segments: {6: '6 ay', 12: '12 ay'},
        value: 12,
        onChanged: _ignore,
      ),
    );
    _expectGroup(
      tester,
      group: 'Rapor süresi',
      options: ['6 ay', '12 ay'],
      selected: '12 ay',
      clearable: false,
    );
  });

  testWidgets('severity chip', (tester) async {
    for (final (severity, state) in [
      (null, 'seçili değil'),
      (1, 'hafif'),
      (2, 'orta'),
      (3, 'güçlü'),
    ]) {
      await pumpComponent(
        tester,
        SeverityChip(label: 'Kramp', severity: severity, onChanged: _ignore),
      );
      final data = _data(tester, 'Kramp');
      expect(data.value, state);
      expect(data.flagsCollection.isButton, isTrue);
      expect(data.flagsCollection.isSelected.toBoolOrNull(), severity != null);
      expect(_hasTap(data), isTrue);
    }
  });

  testWidgets('severity chip without a severity', (tester) async {
    for (final selected in [false, true]) {
      await pumpComponent(
        tester,
        SeverityChip.presence(
          label: 'Stres',
          selected: selected,
          onChanged: _ignore,
        ),
      );
      final data = _data(tester, 'Stres');
      expect(data.value, selected ? '' : 'seçili değil');
      expect(data.flagsCollection.isButton, isTrue);
      expect(data.flagsCollection.isSelected.toBoolOrNull(), selected);
      expect(_hasTap(data), isTrue);
    }
  });

  testWidgets('duration stepper', (tester) async {
    int? changed = -1;
    Future<void> show(int? minutes) => pumpComponent(
      tester,
      DurationStepper(
        semanticLabel: 'Uyku',
        minutes: minutes,
        onChanged: (v) => changed = v,
      ),
    );

    await show(345);
    var data = _data(tester, 'Uyku');
    expect(data.value, '5 saat 45 dakika');
    expect(data.increasedValue, '6 saat 0 dakika');
    expect(data.decreasedValue, '5 saat 30 dakika');
    _perform(tester, 'Uyku', SemanticsAction.increase);
    expect(changed, 360);
    _perform(tester, 'Uyku', SemanticsAction.decrease);
    expect(changed, 330);
    for (final label in ['15 dakika azalt', '15 dakika artır']) {
      final button = _data(tester, label);
      expect(button.flagsCollection.isButton, isTrue);
      expect(_hasTap(button), isTrue);
    }

    await show(null);
    data = _data(tester, 'Uyku');
    expect(data.value, 'Kayıt yok');
    expect(data.hasAction(SemanticsAction.increase), isTrue);
    expect(data.hasAction(SemanticsAction.decrease), isFalse);
    final minus = _data(tester, '15 dakika azalt');
    expect(minus.flagsCollection.isEnabled.toBoolOrNull(), isFalse);
    expect(_hasTap(minus), isFalse);
  });

  testWidgets('switch', (tester) async {
    for (final value in [true, false]) {
      await pumpComponent(
        tester,
        RegulaSwitch(
          semanticLabel: 'Magnezyum alındı',
          value: value,
          onChanged: _ignore,
        ),
      );
      final data = _data(tester, 'Magnezyum alındı');
      expect(data.flagsCollection.isToggled.toBoolOrNull(), value);
      expect(_hasTap(data), isTrue);
    }
  });

  testWidgets('list group', (tester) async {
    await pumpComponent(
      tester,
      const RegulaListGroup(
        title: 'Takip',
        children: [
          RegulaSwitchRow(
            title: 'Günlük hatırlatma',
            subtitle: 'Her akşam',
            value: true,
            onChanged: _ignore,
          ),
          RegulaListRow(title: 'Etiketler', value: '14 etiket', onTap: _tap),
          RegulaListRow(title: 'Sürüm', value: '1.0.0'),
          RegulaListRow(
            title: 'İbuprofen',
            trailing: RegulaIcon(RegulaGlyph.check, semanticLabel: 'Alındı'),
          ),
        ],
      ),
    );
    expect(_data(tester, 'Takip').flagsCollection.isHeader, isTrue);

    final reminder = _data(tester, 'Günlük hatırlatma\nHer akşam');
    expect(reminder.flagsCollection.isToggled.toBoolOrNull(), isTrue);
    expect(_hasTap(reminder), isTrue);

    final labels = _data(tester, 'Etiketler\n14 etiket');
    expect(labels.flagsCollection.isButton, isTrue);
    expect(_hasTap(labels), isTrue);

    final version = _data(tester, 'Sürüm\n1.0.0');
    expect(version.flagsCollection.isButton, isFalse);
    expect(_hasTap(version), isFalse);

    expect(find.bySemanticsLabel('İbuprofen\nAlındı'), findsOneWidget);
  });

  testWidgets('icon row: the title names it, the icon adds nothing', (
    tester,
  ) async {
    await pumpComponent(
      tester,
      const RegulaListGroup(
        children: [
          RegulaSwitchRow(
            icon: RegulaGlyph.lock,
            title: 'PIN',
            subtitle: '4 ile 8 rakam',
            value: true,
            onChanged: _ignore,
          ),
          RegulaListRow(icon: RegulaGlyph.hidden, title: 'Gizle', onTap: _tap),
        ],
      ),
    );
    final pin = _data(tester, 'PIN\n4 ile 8 rakam');
    expect(pin.flagsCollection.isToggled.toBoolOrNull(), isTrue);
    expect(pin.flagsCollection.isImage, isFalse);
    expect(_hasTap(pin), isTrue);
    final hide = _data(tester, 'Gizle');
    expect(hide.flagsCollection.isButton, isTrue);
    expect(_hasTap(hide), isTrue);
  });

  testWidgets('date field is one button with its name and date', (
    tester,
  ) async {
    var taps = 0;
    await pumpComponent(
      tester,
      RegulaDateField(
        label: 'Başlangıç',
        value: '24 Kasım',
        onTap: () => taps++,
      ),
    );
    const name = 'Başlangıç\n24 Kasım';
    final data = _data(tester, name);
    expect(data.flagsCollection.isButton, isTrue);
    expect(data.flagsCollection.isImage, isFalse);
    _perform(tester, name, SemanticsAction.tap);
    expect(taps, 1);
  });

  testWidgets('flow row says the bleeding in words', (tester) async {
    const names = ['Yok', 'Leke', 'Hafif', 'Orta', 'Yoğun'];
    for (final flow in [null, 0, 1, 2, 3, 4]) {
      await pumpComponent(
        tester,
        RegulaListGroup(
          children: [
            RegulaListRow.flow(title: '24 Kasım', flow: flow, onTap: _tap),
          ],
        ),
      );
      final data = _data(
        tester,
        '24 Kasım\n${flow == null ? 'Kayıt yok' : names[flow]}',
      );
      expect(data.flagsCollection.isButton, isTrue);
      expect(_hasTap(data), isTrue);
    }
  });

  testWidgets('delete row', (tester) async {
    await pumpComponent(
      tester,
      const RegulaListGroup(
        children: [
          RegulaListRow.delete(title: 'Tüm verileri sil', onTap: _tap),
        ],
      ),
    );
    final data = _data(tester, 'Tüm verileri sil');
    expect(data.flagsCollection.isButton, isTrue);
    expect(_hasTap(data), isTrue);
  });

  testWidgets('rows in a card keep their name and role', (tester) async {
    await pumpComponent(
      tester,
      const RegulaSectionCard(
        title: 'İlaç ve takviye',
        child: RegulaListGroup.inCard(
          children: [
            RegulaSwitchRow(
              title: 'Magnezyum',
              value: true,
              onChanged: _ignore,
            ),
          ],
        ),
      ),
    );
    expect(_data(tester, 'İlaç ve takviye').flagsCollection.isHeader, isTrue);
    final data = _data(tester, 'Magnezyum');
    expect(data.flagsCollection.isToggled.toBoolOrNull(), isTrue);
    expect(_hasTap(data), isTrue);
  });

  testWidgets('section card', (tester) async {
    await pumpComponent(
      tester,
      const RegulaSectionCard(
        title: 'Belirtiler',
        action: RegulaButton.link(label: 'Düzenle', onPressed: _tap),
        child: Text('Kramp'),
      ),
    );
    final title = _data(tester, 'Belirtiler');
    expect(title.flagsCollection.isHeader, isTrue);
    expect(title.flagsCollection.isButton, isFalse);
    final edit = _data(tester, 'Düzenle');
    expect(edit.flagsCollection.isButton, isTrue);
    expect(edit.flagsCollection.isHeader, isFalse);
    expect(find.bySemanticsLabel('Kramp'), findsOneWidget);
  });

  testWidgets('search field keeps its name while text is in it', (
    tester,
  ) async {
    for (final text in ['', 'Kramp']) {
      final controller = TextEditingController(text: text);
      addTearDown(controller.dispose);
      await pumpComponent(
        tester,
        RegulaTextField.search(label: 'Etiket ara', controller: controller),
      );
      final data = _data(tester, 'Etiket ara');
      expect(data.flagsCollection.isTextField, isTrue);
      expect(data.inputType, SemanticsInputType.search);
      expect(data.value, text);
      expect(_hasTap(data), isTrue);
    }
  });

  testWidgets('text field', (tester) async {
    final controller = TextEditingController(text: 'gizli');
    addTearDown(controller.dispose);
    for (final error in [null, 'Bu parola dosyayı açmadı.']) {
      await pumpComponent(
        tester,
        RegulaTextField(
          label: 'Yedek parolası',
          controller: controller,
          obscureText: true,
          errorText: error,
        ),
      );
      final data = _data(tester, 'Yedek parolası');
      expect(data.flagsCollection.isTextField, isTrue);
      expect(data.flagsCollection.isObscured, isTrue);
      expect(data.value, isNot(contains('gizli')));
      expect(_hasTap(data), isTrue);
      expect(
        data.validationResult,
        error == null
            ? SemanticsValidationResult.none
            : SemanticsValidationResult.invalid,
      );
      if (error != null) {
        expect(_data(tester, error).flagsCollection.isLiveRegion, isTrue);
      }
    }
  });

  testWidgets('top bar', (tester) async {
    await pumpComponent(
      tester,
      const RegulaTopBar(
        title: 'Doktor raporu',
        subtitle: '12 ay',
        leading: RegulaIconButton(
          glyph: RegulaGlyph.back,
          semanticLabel: 'Geri',
          onPressed: _tap,
        ),
      ),
    );
    expect(_data(tester, 'Doktor raporu').flagsCollection.isHeader, isTrue);
    expect(find.bySemanticsLabel('12 ay'), findsOneWidget);
    final back = _data(tester, 'Geri');
    expect(back.flagsCollection.isButton, isTrue);
    expect(_hasTap(back), isTrue);
  });

  testWidgets('notice card is read as one item', (tester) async {
    await pumpComponent(
      tester,
      const NoticeCard(title: 'Bu bir eğilim', body: '44 güne dayanıyor.'),
    );
    expect(
      find.bySemanticsLabel('Uyarı\nBu bir eğilim\n44 güne dayanıyor.'),
      findsOneWidget,
    );
  });
}
