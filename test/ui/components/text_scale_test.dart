import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/ui/components/check_list.dart';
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
import 'package:regula/ui/components/regula_tab_bar.dart';
import 'package:regula/ui/components/regula_text_field.dart';
import 'package:regula/ui/components/regula_top_bar.dart';
import 'package:regula/ui/components/section_card.dart';
import 'package:regula/ui/components/segmented_control.dart';
import 'package:regula/ui/components/severity_chip.dart';
import 'package:regula/ui/theme/regula_metrics.dart';

import '../../support/golden.dart';
import '../../support/overflow.dart';
import '../../support/pseudo.dart';
import 'harness.dart';

void _ignore(Object? _) {}
void _tap() {}

const _icon = RegulaIconButton(
  glyph: RegulaGlyph.back,
  semanticLabel: '',
  onPressed: _tap,
);

final _empty = TextEditingController();

/// Each component with text that is long enough to need a second line.
Map<String, Widget> _components(String Function(String) text) {
  return {
    for (final (name, build) in [
      ('primary button', RegulaButton.primary),
      ('secondary button', RegulaButton.secondary),
      ('text button', RegulaButton.text),
      ('delete button', RegulaButton.delete),
      ('delete text button', RegulaButton.deleteText),
      ('link', RegulaButton.link),
      ('small link', RegulaButton.smallLink),
    ])
      name: build(label: text('Bütün kayıtları kalıcı sil'), onPressed: _tap),
    'low text button': RegulaButton.lowText(
      label: text('Son reglimin tarihini hatırlamıyorum'),
      onPressed: _tap,
    ),
    'check list': RegulaCheckList(
      children: [
        RegulaCheckRow(
          title: text('Regl ve düzensiz döngü'),
          subtitle: text('Her uzunlukta döngü ve belirtiler'),
          checked: true,
          onChanged: _ignore,
        ),
      ],
    ),
    'switch card': RegulaSwitchCard(
      title: text('Tahminleri göster'),
      subtitle: text('Tarih yerine bir aralık görürsün.'),
      value: true,
      onChanged: _ignore,
    ),
    'flow picker': const FlowPicker(value: 4, onChanged: _ignore),
    'pain scale': const PainScale(value: 3, onChanged: _ignore),
    'mood picker': const MoodPicker(value: 1, onChanged: _ignore),
    'severity chip': SeverityChip(
      label: text('Göğüs hassasiyeti ve ağrısı'),
      severity: 2,
      onChanged: _ignore,
    ),
    'duration stepper': const DurationStepper(
      semanticLabel: '',
      minutes: 23 * 60 + 45,
      onChanged: _ignore,
    ),
    'empty duration stepper': const DurationStepper(
      semanticLabel: '',
      minutes: null,
      onChanged: _ignore,
    ),
    'list row': RegulaListGroup(
      title: text('Raporda görünecek bilgiler'),
      children: [
        RegulaListRow(
          title: text('Raporda takip ettiklerim'),
          value: text('PCOS, migren'),
          trailing: const RegulaIcon.chevron(),
          onTap: _tap,
        ),
      ],
    ),
    'switch row': RegulaListGroup(
      children: [
        RegulaSwitchRow(
          title: text('Günlük hatırlatma'),
          subtitle: text('Ekranda yalnızca "Günlüğün hazır" yazar'),
          value: true,
          onChanged: _ignore,
        ),
      ],
    ),
    'icon row': RegulaListGroup(
      children: [
        RegulaSwitchRow(
          icon: RegulaGlyph.hidden,
          title: text('Uygulama değiştiricide gizle'),
          subtitle: text('Ekran önizlemesi boş görünür'),
          value: true,
          onChanged: _ignore,
        ),
      ],
    ),
    'delete row': RegulaListGroup(
      children: [
        RegulaListRow.delete(
          title: text('Bu telefondaki tüm verileri sil'),
          onTap: _tap,
        ),
      ],
    ),
    'flow row': RegulaListGroup(
      children: [
        for (final flow in [null, 4])
          RegulaListRow.flow(
            title: text('28 Kasım Cumartesi'),
            flow: flow,
            onTap: _tap,
          ),
      ],
    ),
    'date field': RegulaDateField(
      label: text('Başlangıç'),
      value: text('28 Kasım Cumartesi'),
      onTap: _tap,
    ),
    'rows in a card': RegulaSectionCard(
      title: text('İlaç ve takviye'),
      child: RegulaListGroup.inCard(
        children: [
          RegulaSwitchRow(
            title: text('Magnezyum'),
            subtitle: text('Henüz alınmadı'),
            value: false,
            onChanged: _ignore,
          ),
        ],
      ),
    ),
    'section card': RegulaSectionCard(
      title: text('İlaç ve takviye'),
      action: RegulaButton.link(label: text('Düzenle'), onPressed: _tap),
      child: Text(text('Dokundukça şiddet artar: hafif, orta, güçlü.')),
    ),
    'search field': RegulaTextField.search(
      label: text('Etiketlerin içinde ara'),
      controller: _empty,
    ),
    'segmented control': SegmentedControl<int>(
      semanticLabel: '',
      segments: {1: text('Önceki döngüler'), 2: text('Şimdiki döngü')},
      value: 1,
      onChanged: _ignore,
    ),
    'text field': RegulaTextField(
      label: text('Yeni yedek dosyasının parolası'),
      controller: _empty,
      hint: text('Parolayı buraya yaz'),
      errorText: text('Bu parola dosyayı açmadı.'),
    ),
    'note field': RegulaTextField(
      label: text('Not'),
      controller: _empty,
      hint: text('Bugünü etkileyen bir şey var mıydı?'),
      multiline: true,
    ),
    'top bar': RegulaTopBar(
      title: text('Yedekten geri yükle'),
      subtitle: text('29. döngü günü'),
      leading: _icon,
      trailing: _icon,
    ),
    'tab bar': RegulaTabBar(
      semanticLabel: '',
      tabs: [
        for (final (glyph, label) in const [
          (RegulaGlyph.today, 'Bugün'),
          (RegulaGlyph.calendar, 'Takvim'),
          (RegulaGlyph.patterns, 'Örüntüler'),
          (RegulaGlyph.guides, 'Rehber'),
          (RegulaGlyph.settings, 'Ayarlar'),
        ])
          RegulaTab(glyph, text(label)),
      ],
      selected: 2,
      onSelected: _ignore,
    ),
    'notice card': NoticeCard(
      title: text('PIN unutulursa kayıtlar açılamaz'),
      body: text('Anahtar yalnızca bu telefonda durur.'),
    ),
  };
}

Widget _screen(Widget child) => Scaffold(
  body: SingleChildScrollView(
    padding: const EdgeInsets.all(RegulaSpace.screen),
    child: Align(alignment: AlignmentDirectional.topStart, child: child),
  ),
);

/// Lines of text on screen, side by side texts count as one.
int _lines(WidgetTester tester) => {
  for (final paragraph in tester.allRenderObjects.whereType<RenderParagraph>())
    for (final box in paragraph.getBoxesForSelection(
      TextSelection(
        baseOffset: 0,
        extentOffset: paragraph.text.toPlainText().length,
      ),
    ))
      paragraph.localToGlobal(Offset(0, box.top)).dy.round(),
}.length;

void main() {
  setUpAll(loadAppFonts);
  tearDownAll(_empty.dispose);

  for (final name in _components((text) => text).keys) {
    testWidgets('$name: 40% longer text fits at 100% and 200%', (tester) async {
      final child = _screen(_components(pseudo)[name]!);
      for (final width in [320.0, 390.0]) {
        for (final locale in const [Locale('en'), Locale('ar')]) {
          for (final scale in [1.0, 2.0]) {
            await expectNoOverflow(
              tester,
              child,
              size: Size(width, 844),
              locale: locale,
              textScale: scale,
            );
          }
        }
      }
    }, variant: TargetPlatformVariant.mobile());
  }

  for (final name in _components((text) => text).keys) {
    testWidgets('$name grows at 200% and cuts nothing', (tester) async {
      final child = _components((text) => text)[name]!;
      Future<(double, int)> measure(double scale) async {
        await pumpComponent(
          tester,
          child,
          size: const Size(320, 844),
          textScale: scale,
        );
        expect(clippedTexts(tester), isEmpty);
        return (tester.getSize(find.byWidget(child)).height, _lines(tester));
      }

      final (height, lines) = await measure(1);
      final (largeHeight, largeLines) = await measure(2);
      expect(largeHeight, greaterThan(height));
      if (name == 'pain scale') {
        // Digits and two single words. They grow but have nothing to wrap.
        expect(largeLines, lines);
      } else {
        expect(largeLines, greaterThan(lines));
      }
    });
  }

  testWidgets('options move to more rows instead of breaking a word', (
    tester,
  ) async {
    Set<double> rows() => {
      for (final word in ['Yok', 'Leke', 'Hafif', 'Orta', 'Yoğun'])
        tester.getCenter(find.text(word)).dy,
    };
    const picker = FlowPicker(value: null, onChanged: _ignore);
    await pumpComponent(tester, picker);
    expect(rows(), hasLength(1));
    await pumpComponent(tester, picker, textScale: 2);
    expect(rows().length, greaterThan(1));
  });
}
