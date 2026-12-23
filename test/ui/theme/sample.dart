import 'package:material_ui/material_ui.dart';
import 'package:regula/ui/theme/regula_colors.dart';
import 'package:regula/ui/theme/regula_metrics.dart';
import 'package:regula/ui/theme/regula_text.dart';

/// A token sheet that exists only for tests and simulator checks.
class ThemeSample extends StatelessWidget {
  const ThemeSample({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget chip(String text, Color background, Color color) => Container(
      padding: const EdgeInsets.symmetric(
        horizontal: RegulaSpace.x12,
        vertical: RegulaSpace.x8,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(RegulaRadius.chip),
      ),
      child: Text(text, style: RegulaText.label.copyWith(color: color)),
    );

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(RegulaSpace.screen),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: RegulaSpace.x12,
            children: [
              const Text('29', style: RegulaText.display),
              const Text('Başlık ğüşıöçİ', style: RegulaText.title),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(RegulaSpace.card),
                decoration: BoxDecoration(
                  color: c.card,
                  borderRadius: BorderRadius.circular(RegulaRadius.card),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Bölüm başlığı', style: RegulaText.section),
                    const Text('Gövde metni', style: RegulaText.body),
                    Text(
                      'İkincil yazı',
                      style: RegulaText.note.copyWith(color: c.sub),
                    ),
                    const Text('Chu kỳ, Цикл, Κύκλος'),
                    const Text('الدورة الشهرية'),
                    const Text('המחזור החודשי'),
                    const Text('รอบเดือน'),
                    const Text('मासिक चक्र'),
                  ],
                ),
              ),
              Wrap(
                spacing: RegulaSpace.x8,
                runSpacing: RegulaSpace.x8,
                children: [
                  chip('Kanama', c.blood, c.onBlood),
                  chip('Beklenen', c.bloodSoft, c.ink),
                  chip('Belirti', c.blue, c.onBlue),
                  chip('Ağrı', c.blueSoft, c.ink),
                  chip('Uyarı', c.ochreSoft, c.ink),
                ],
              ),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(RegulaSpace.x16),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: c.btn,
                  borderRadius: BorderRadius.circular(RegulaRadius.button),
                ),
                child: Text(
                  'Ana eylem',
                  style: RegulaText.button.copyWith(color: c.onBtn),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
