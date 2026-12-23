import 'package:material_ui/material_ui.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/ui/components/component_text.dart';
import 'package:regula/ui/components/duration_stepper.dart';
import 'package:regula/ui/components/flow_picker.dart';
import 'package:regula/ui/components/list_group.dart';
import 'package:regula/ui/components/mood_picker.dart';
import 'package:regula/ui/components/notice_card.dart';
import 'package:regula/ui/components/pain_scale.dart';
import 'package:regula/ui/components/regula_button.dart';
import 'package:regula/ui/components/regula_icon.dart';
import 'package:regula/ui/components/regula_icon_button.dart';
import 'package:regula/ui/components/regula_text_field.dart';
import 'package:regula/ui/components/regula_top_bar.dart';
import 'package:regula/ui/components/segmented_control.dart';
import 'package:regula/ui/components/severity_chip.dart';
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

class _Card extends StatelessWidget {
  const _Card({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(RegulaSpace.card),
    decoration: BoxDecoration(
      color: context.colors.card,
      borderRadius: BorderRadius.circular(RegulaRadius.card),
    ),
    child: _Stack(
      children: [
        Text(title, style: RegulaText.button.tinted(context.colors.ink)),
        child,
      ],
    ),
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

  @override
  Widget build(BuildContext context) => _Stack(
    children: [
      _Card(
        title: 'Kanama',
        child: FlowPicker(
          value: _flow,
          onChanged: (v) => setState(() => _flow = v),
        ),
      ),
      _Card(
        title: 'Ağrı',
        child: PainScale(
          value: _pain,
          onChanged: (v) => setState(() => _pain = v),
        ),
      ),
      _Card(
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
      _Card(
        title: 'Ruh hali',
        child: MoodPicker(
          value: _mood,
          onChanged: (v) => setState(() => _mood = v),
        ),
      ),
      _Card(
        title: 'Uyku',
        child: DurationStepper(
          semanticLabel: 'Uyku',
          minutes: _sleep,
          onChanged: (v) => setState(() => _sleep = v),
        ),
      ),
      _Card(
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
