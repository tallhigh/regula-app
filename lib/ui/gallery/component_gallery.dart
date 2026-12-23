import 'package:material_ui/material_ui.dart';
import 'package:regula/core/regional_format.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/ui/components/check_list.dart';
import 'package:regula/ui/components/duration_stepper.dart';
import 'package:regula/ui/components/flow_picker.dart';
import 'package:regula/ui/components/list_group.dart';
import 'package:regula/ui/components/month_picker.dart';
import 'package:regula/ui/components/mood_picker.dart';
import 'package:regula/ui/components/notice_card.dart';
import 'package:regula/ui/components/pain_scale.dart';
import 'package:regula/ui/components/pin_pad.dart';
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
import 'package:regula/ui/components/step_progress.dart';
import 'package:regula/ui/theme/regula_colors.dart';
import 'package:regula/ui/theme/regula_metrics.dart';
import 'package:regula/ui/theme/regula_text.dart';

/// Every shared component with sample values from the design.
///
/// Development builds only, see `lib/app/router.dart`. The sample texts are
/// not translated, `tool/check_hardcoded_strings.dart` skips this file.
class ComponentGallery extends StatelessWidget {
  const ComponentGallery({super.key});

  static const path = '/debug/components';

  /// One entry for each component family. The golden tests draw these.
  static const Map<String, Widget> families = {
    'buttons': _Buttons(),
    'pickers': _Pickers(),
    'lists': _Lists(),
    'text_fields': _TextFields(),
    'top_bar': _TopBars(),
    'notice': _Notice(),
    'section_card': _SectionCards(),
    'delete_text': _DeleteText(),
    'icon_rows': _IconRows(),
    'search_field': _SearchField(),
    'period_edit': _PeriodEdit(),
    'privacy_rows': _PrivacyRows(),
    'log_cards': _LogCards(),
    'small_links': _SmallLinks(),
    'tab_bar': _TabBar(),
    'welcome': _Welcome(),
    'pin_pad': _Pin(),
  };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(RegulaSpace.screen),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: RegulaSpace.x24,
            children: families.values.toList(),
          ),
        ),
      ),
    );
  }
}

void _nothing() {}

class _Stack extends StatelessWidget {
  const _Stack({required this.children, this.gap = RegulaSpace.x12});

  final double gap;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    spacing: gap,
    children: children,
  );
}

class _Buttons extends StatelessWidget {
  const _Buttons();

  @override
  Widget build(BuildContext context) => const _Stack(
    children: [
      Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          RegulaButton.primary(label: 'Ana eylem', onPressed: _nothing),
          RegulaButton.secondary(label: 'İkincil', onPressed: _nothing),
          RegulaButton.delete(label: 'Sil', onPressed: _nothing),
        ],
      ),
      RegulaButton.primary(label: 'Tekrar dene', onPressed: _nothing),
      RegulaButton.secondary(label: 'Önce yedek oluştur', onPressed: _nothing),
      RegulaButton.text(label: 'Başka dosya seç', onPressed: _nothing),
      RegulaButton.delete(label: 'Kalıcı olarak sil', onPressed: _nothing),
      RegulaButton.primary(label: 'Kapalı ana', onPressed: null),
      RegulaButton.secondary(label: 'Kapalı ikincil', onPressed: null),
      RegulaButton.text(label: 'Kapalı metin', onPressed: null),
    ],
  );
}

class _Pickers extends StatefulWidget {
  const _Pickers();

  @override
  State<_Pickers> createState() => _PickersState();
}

class _PickersState extends State<_Pickers> {
  int? _flow = 0;
  int? _emptyFlow;
  int? _pain = 3;
  int? _emptyPain;
  int? _mood = 2;
  int? _sleep = 5 * 60 + 45;
  int? _emptySleep;
  final Map<String, int?> _symptoms = {
    'Kramp': 2,
    'Yorgunluk': 1,
    'Şişkinlik': 3,
    'Baş ağrısı': null,
    'Akne': null,
    'Göğüs hassasiyeti': null,
    'Bel ağrısı': null,
  };

  final _present = {'Stres'};

  @override
  Widget build(BuildContext context) => _Stack(
    children: [
      RegulaSectionCard(
        title: 'Kanama',
        child: FlowPicker(
          value: _flow,
          onChanged: (v) => setState(() => _flow = v),
        ),
      ),
      RegulaSectionCard(
        title: 'Ağrı',
        child: PainScale(
          value: _pain,
          onChanged: (v) => setState(() => _pain = v),
        ),
      ),
      RegulaSectionCard(
        title: 'Belirtiler',
        child: Wrap(
          spacing: RegulaSpace.x8,
          runSpacing: RegulaSpace.x8,
          children: [
            for (final MapEntry(key: name, value: severity)
                in _symptoms.entries)
              SeverityChip(
                label: name,
                severity: severity,
                onChanged: (v) => setState(() => _symptoms[name] = v),
              ),
          ],
        ),
      ),
      RegulaSectionCard(
        title: 'Ruh hali',
        child: MoodPicker(
          value: _mood,
          onChanged: (v) => setState(() => _mood = v),
        ),
      ),
      RegulaSectionCard(
        title: 'Uyku',
        child: DurationStepper(
          semanticLabel: 'Uyku',
          minutes: _sleep,
          onChanged: (v) => setState(() => _sleep = v),
        ),
      ),
      RegulaSectionCard(
        title: 'Kayıt yok',
        child: _Stack(
          children: [
            FlowPicker(
              value: _emptyFlow,
              onChanged: (v) => setState(() => _emptyFlow = v),
            ),
            PainScale(
              value: _emptyPain,
              onChanged: (v) => setState(() => _emptyPain = v),
            ),
            DurationStepper(
              semanticLabel: 'Uyku',
              minutes: _emptySleep,
              onChanged: (v) => setState(() => _emptySleep = v),
            ),
          ],
        ),
      ),
      RegulaSectionCard(
        title: 'Şiddeti olmayan belirti',
        child: Wrap(
          spacing: RegulaSpace.x8,
          runSpacing: RegulaSpace.x8,
          children: [
            for (final name in const ['Yağlı cilt', 'Stres'])
              SeverityChip.presence(
                label: name,
                selected: _present.contains(name),
                onChanged: (on) => setState(
                  () => on ? _present.add(name) : _present.remove(name),
                ),
              ),
          ],
        ),
      ),
    ],
  );
}

class _Lists extends StatefulWidget {
  const _Lists();

  @override
  State<_Lists> createState() => _ListsState();
}

class _ListsState extends State<_Lists> {
  bool _predictions = true;
  bool _magnesium = false;
  int _months = 12;

  @override
  Widget build(BuildContext context) => _Stack(
    gap: RegulaSpace.card,
    children: [
      RegulaListGroup(
        title: 'Takip',
        children: [
          RegulaSwitchRow(
            title: 'Tahminleri göster',
            value: _predictions,
            onChanged: (v) => setState(() => _predictions = v),
          ),
          const RegulaListRow(
            title: 'Etiketler',
            value: '14 etiket',
            onTap: _nothing,
          ),
          const RegulaListRow(title: 'Takip ettiklerim', value: 'PCOS, migren'),
        ],
      ),
      const RegulaListGroup(
        title: 'Veriler',
        children: [
          RegulaListRow(
            title: 'Gizlilik ve veriler',
            subtitle: 'Kilit, sahte PIN, yedek',
            trailing: RegulaIcon.chevron(),
            onTap: _nothing,
          ),
          RegulaListRow(
            title: 'Doktor raporu',
            trailing: RegulaIcon.chevron(),
            onTap: _nothing,
          ),
        ],
      ),
      RegulaListGroup(
        children: [
          const RegulaListRow(
            title: 'İbuprofen 400 mg',
            subtitle: '09.10',
            trailing: RegulaIcon(RegulaGlyph.check, semanticLabel: 'Alındı'),
          ),
          RegulaSwitchRow(
            title: 'Magnezyum',
            subtitle: 'Henüz alınmadı',
            value: _magnesium,
            onChanged: (v) => setState(() => _magnesium = v),
          ),
        ],
      ),
      SegmentedControl<int>(
        semanticLabel: 'Rapor süresi',
        segments: const {6: '6 ay', 12: '12 ay'},
        value: _months,
        onChanged: (v) => setState(() => _months = v),
      ),
    ],
  );
}

class _TextFields extends StatefulWidget {
  const _TextFields();

  @override
  State<_TextFields> createState() => _TextFieldsState();
}

class _TextFieldsState extends State<_TextFields> {
  final _name = TextEditingController(text: 'Migren');
  final _password = TextEditingController(text: 'yanlisparola');
  final _empty = TextEditingController();
  final _note = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    _password.dispose();
    _empty.dispose();
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _Stack(
    gap: RegulaSpace.x20,
    children: [
      RegulaTextField(label: 'Etiket adı', controller: _name),
      RegulaTextField(
        label: 'Yedek parolası',
        controller: _password,
        obscureText: true,
        errorText:
            'Bu parola dosyayı açmadı. Büyük ve küçük harfleri kontrol et.',
      ),
      RegulaTextField(
        label: 'Boş alan',
        controller: _empty,
        hint: 'Etiket ara',
      ),
      RegulaTextField(
        label: 'Not',
        controller: _note,
        hint: 'Bugünü etkileyen bir şey var mıydı?',
        multiline: true,
      ),
    ],
  );
}

class _TopBars extends StatelessWidget {
  const _TopBars();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final back = RegulaIconButton(
      glyph: RegulaGlyph.back,
      semanticLabel: l10n.back,
      onPressed: _nothing,
    );
    return _Stack(
      children: [
        RegulaTopBar(
          title: '22 Aralık Salı',
          subtitle: '29. döngü günü',
          leading: back,
          trailing: RegulaIconButton(
            glyph: RegulaGlyph.close,
            semanticLabel: l10n.close,
            onPressed: _nothing,
          ),
        ),
        RegulaTopBar(title: 'Yedekten geri yükle', leading: back),
      ],
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice();

  @override
  Widget build(BuildContext context) => const NoticeCard(
    title: 'PIN unutulursa kayıtlar açılamaz',
    body:
        'Anahtar yalnızca bu telefonda durur, bizde kopyası yok. Kurtarmanın '
        'tek yolu kendi yedek dosyandır.',
  );
}

class _SectionCards extends StatelessWidget {
  const _SectionCards();

  @override
  Widget build(BuildContext context) {
    final note = RegulaText.note.copyWith(color: context.colors.sub);
    return _Stack(
      children: [
        RegulaSectionCard(
          title: 'Belirtiler',
          action: const RegulaButton.link(
            label: 'Düzenle',
            onPressed: _nothing,
          ),
          child: Text(
            'Dokundukça şiddet artar: hafif, orta, güçlü.',
            style: note,
          ),
        ),
        RegulaSectionCard(
          title: 'Uyku',
          child: Text('Kayıt yok', style: note),
        ),
        Row(
          spacing: RegulaSpace.x12,
          children: [
            Expanded(
              child: Text(
                'Ücretsiz planda 3 özel etiketten 2 tanesi dolu.',
                style: note,
              ),
            ),
            const RegulaButton.link(
              label: 'Sınırı kaldır',
              onPressed: _nothing,
            ),
          ],
        ),
      ],
    );
  }
}

class _DeleteText extends StatelessWidget {
  const _DeleteText();

  @override
  Widget build(BuildContext context) => const _Stack(
    gap: RegulaSpace.x8,
    children: [
      RegulaButton.primary(label: 'Kaydet', onPressed: _nothing),
      RegulaButton.deleteText(label: 'Bu regli sil', onPressed: _nothing),
    ],
  );
}

class _IconRows extends StatefulWidget {
  const _IconRows();

  @override
  State<_IconRows> createState() => _IconRowsState();
}

class _IconRowsState extends State<_IconRows> {
  bool _pin = true;
  bool _face = true;
  bool _hide = true;

  @override
  Widget build(BuildContext context) => RegulaListGroup(
    children: [
      RegulaSwitchRow(
        icon: RegulaGlyph.lock,
        title: 'PIN',
        subtitle: '4 ile 8 rakam',
        value: _pin,
        onChanged: (v) => setState(() => _pin = v),
      ),
      RegulaSwitchRow(
        icon: RegulaGlyph.face,
        title: 'Face ID',
        subtitle: 'PIN yerine yüzünle aç',
        value: _face,
        onChanged: (v) => setState(() => _face = v),
      ),
      RegulaSwitchRow(
        icon: RegulaGlyph.hidden,
        title: 'Uygulama değiştiricide gizle',
        subtitle: 'Ekran önizlemesi boş görünür',
        value: _hide,
        onChanged: (v) => setState(() => _hide = v),
      ),
    ],
  );
}

class _SearchField extends StatefulWidget {
  const _SearchField();

  @override
  State<_SearchField> createState() => _SearchFieldState();
}

class _SearchFieldState extends State<_SearchField> {
  final _empty = TextEditingController();
  final _filled = TextEditingController(text: 'Kramp');

  @override
  void dispose() {
    _empty.dispose();
    _filled.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _Stack(
    children: [
      RegulaTextField.search(label: 'Etiket ara', controller: _empty),
      RegulaTextField.search(label: 'Etiket ara', controller: _filled),
    ],
  );
}

class _PeriodEdit extends StatelessWidget {
  const _PeriodEdit();

  @override
  Widget build(BuildContext context) => const _Stack(
    gap: RegulaSpace.x16,
    children: [
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 10,
        children: [
          Expanded(
            child: RegulaDateField(
              label: 'Başlangıç',
              value: '24 Kasım',
              onTap: _nothing,
            ),
          ),
          Expanded(
            child: RegulaDateField(
              label: 'Bitiş',
              value: '28 Kasım',
              onTap: _nothing,
            ),
          ),
        ],
      ),
      RegulaListGroup(
        title: 'Günlük yoğunluk',
        children: [
          RegulaListRow.flow(title: '24 Kasım', flow: 2, onTap: _nothing),
          RegulaListRow.flow(title: '25 Kasım', flow: 4, onTap: _nothing),
          RegulaListRow.flow(title: '26 Kasım', flow: 3, onTap: _nothing),
          RegulaListRow.flow(title: '27 Kasım', flow: 2, onTap: _nothing),
          RegulaListRow.flow(title: '28 Kasım', flow: 1, onTap: _nothing),
          RegulaListRow.flow(title: '29 Kasım', flow: null, onTap: _nothing),
        ],
      ),
    ],
  );
}

class _PrivacyRows extends StatelessWidget {
  const _PrivacyRows();

  @override
  Widget build(BuildContext context) => const _Stack(
    gap: RegulaSpace.card,
    children: [
      RegulaListGroup(
        title: 'Taşıma ve yedek',
        children: [
          RegulaListRow(
            icon: RegulaGlyph.export,
            title: 'Yedek dosyası oluştur',
            subtitle: 'Parolayla şifrelenir. Son yedek 6 Aralık',
            trailing: RegulaIcon.chevron(),
            onTap: _nothing,
          ),
          RegulaListRow(
            icon: RegulaGlyph.import,
            title: 'Yedekten geri yükle',
            trailing: RegulaIcon.chevron(),
            onTap: _nothing,
          ),
          RegulaListRow(
            icon: RegulaGlyph.document,
            title: 'CSV olarak dışa aktar',
            subtitle: 'Şifresizdir, tabloda açılır',
            trailing: RegulaIcon.chevron(),
            onTap: _nothing,
          ),
        ],
      ),
      RegulaListGroup(
        title: 'Silme',
        children: [
          RegulaListRow(
            icon: RegulaGlyph.clock,
            title: 'Eski kayıtları otomatik sil',
            value: 'Kapalı',
            onTap: _nothing,
          ),
          RegulaListRow.delete(title: 'Tüm verileri sil', onTap: _nothing),
        ],
      ),
    ],
  );
}

class _LogCards extends StatefulWidget {
  const _LogCards();

  @override
  State<_LogCards> createState() => _LogCardsState();
}

class _LogCardsState extends State<_LogCards> {
  final _note = TextEditingController();
  bool _magnesium = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _Stack(
    children: [
      RegulaSectionCard(
        title: 'İlaç ve takviye',
        child: RegulaListGroup.inCard(
          children: [
            const RegulaListRow(
              title: 'İbuprofen 400 mg',
              subtitle: '09.10',
              trailing: RegulaIcon(RegulaGlyph.check, semanticLabel: 'Alındı'),
            ),
            RegulaSwitchRow(
              title: 'Magnezyum',
              subtitle: 'Henüz alınmadı',
              value: _magnesium,
              onChanged: (v) => setState(() => _magnesium = v),
            ),
          ],
        ),
      ),
      RegulaSectionCard(
        child: RegulaTextField(
          label: 'Not',
          controller: _note,
          hint: 'Bugünü etkileyen bir şey var mıydı?',
          multiline: true,
        ),
      ),
    ],
  );
}

class _SmallLinks extends StatelessWidget {
  const _SmallLinks();

  @override
  Widget build(BuildContext context) => const Wrap(
    alignment: WrapAlignment.center,
    spacing: RegulaSpace.x8,
    children: [
      RegulaButton.smallLink(label: 'Geri yükle', onPressed: _nothing),
      RegulaButton.smallLink(label: 'Koşullar', onPressed: _nothing),
      RegulaButton.smallLink(label: 'Gizlilik', onPressed: _nothing),
    ],
  );
}

class _TabBar extends StatefulWidget {
  const _TabBar();

  @override
  State<_TabBar> createState() => _TabBarState();
}

class _TabBarState extends State<_TabBar> {
  int _selected = 0;

  @override
  Widget build(BuildContext context) => RegulaTabBar(
    semanticLabel: 'Ana gezinme',
    tabs: const [
      RegulaTab(RegulaGlyph.today, 'Bugün'),
      RegulaTab(RegulaGlyph.calendar, 'Takvim'),
      RegulaTab(RegulaGlyph.patterns, 'Örüntüler'),
      RegulaTab(RegulaGlyph.guides, 'Rehber'),
      RegulaTab(RegulaGlyph.settings, 'Ayarlar'),
    ],
    selected: _selected,
    onSelected: (index) => setState(() => _selected = index),
  );
}

class _Welcome extends StatefulWidget {
  const _Welcome();

  @override
  State<_Welcome> createState() => _WelcomeState();
}

class _WelcomeState extends State<_Welcome> {
  final _format = RegionalFormat(language: const Locale('tr'));
  bool _pcos = true;
  bool _migraine = false;
  bool _predictions = true;
  Day _month = Day(2026, 12, 1);
  Day? _day = Day(2026, 12, 8);

  @override
  Widget build(BuildContext context) => _Stack(
    children: [
      const StepProgress(total: 3, done: 2, semanticLabel: '4 adımdan 3.'),
      RegulaCheckList(
        children: [
          RegulaCheckRow(
            title: 'PCOS',
            subtitle: 'Uzun döngüler, akne, tüylenme',
            checked: _pcos,
            onChanged: (v) => setState(() => _pcos = v),
          ),
          RegulaCheckRow(
            title: 'Migren',
            subtitle: 'Atak, süre, tetikleyici',
            checked: _migraine,
            onChanged: (v) => setState(() => _migraine = v),
          ),
        ],
      ),
      PeriodDayPicker(
        semanticLabel: 'Son reglinin ilk günü',
        month: _month,
        selected: _day,
        lastDay: Day(2026, 12, 22),
        format: _format,
        onMonthChanged: (month) => setState(() => _month = month),
        onSelected: (day) => setState(() => _day = day),
      ),
      RegulaSwitchCard(
        title: 'Tahminleri göster',
        subtitle: 'Tarih yerine bir aralık görürsün.',
        value: _predictions,
        onChanged: (v) => setState(() => _predictions = v),
      ),
      const RegulaButton.lowText(label: 'Hatırlamıyorum', onPressed: _nothing),
    ],
  );
}

class _Pin extends StatefulWidget {
  const _Pin();

  @override
  State<_Pin> createState() => _PinState();
}

class _PinState extends State<_Pin> {
  int _entered = 2;

  @override
  Widget build(BuildContext context) => _Stack(
    gap: RegulaSpace.x24,
    children: [
      PinDots(entered: _entered, atLeast: 4),
      PinPad(
        onDigit: (_) => setState(() => _entered++),
        onDelete: _entered == 0 ? null : () => setState(() => _entered--),
      ),
    ],
  );
}
