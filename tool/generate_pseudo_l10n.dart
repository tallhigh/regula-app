/// Taşma testinin sahte dilini üretir. ARB dosyasına ileti ekleyince çalıştır:
///
///     dart tool/generate_pseudo_l10n.dart
///
/// Çıktı `test/` altındadır, uygulama derlemesine girmez.
library;

import 'dart:io';

const pseudoInput = 'lib/l10n/generated/app_localizations_en.dart';
const pseudoOutput = 'test/support/pseudo_localizations.g.dart';

/// [english] içindeki her iletiyi `pseudo(...)` ile saran sınıf.
String generatePseudoL10n(String english) {
  final members = StringBuffer();
  final signature = RegExp(
    r'@override\s+String (?:get (\w+)|(\w+)\(([^)]*)\))',
  );
  for (final match in signature.allMatches(english)) {
    final getter = match[1];
    if (getter != null) {
      members.writeln(
        '\n  @override\n  String get $getter => pseudo(super.$getter);',
      );
      continue;
    }
    final parameters = [
      for (final p in match[3]!.split(','))
        if (p.trim().isNotEmpty) p.trim().replaceAll(RegExp(r'\s+'), ' '),
    ];
    final arguments = parameters.map((p) => p.split(' ').last).join(', ');
    members.writeln(
      '\n  @override\n  String ${match[2]}(${parameters.join(', ')}) =>\n'
      '      pseudo(super.${match[2]}($arguments));',
    );
  }
  return '''
// dart format off
// Üreten: dart tool/generate_pseudo_l10n.dart. Elle değiştirme.
// ignore_for_file: type=lint
import 'package:regula/l10n/generated/app_localizations_en.dart';

import 'pseudo.dart';

class PseudoLocalizations extends AppLocalizationsEn {
$members}
''';
}

void main() {
  final input = File(pseudoInput);
  if (!input.existsSync()) {
    stderr.writeln('HATA: $pseudoInput yok. Önce flutter pub get çalıştır.');
    exitCode = 2;
    return;
  }
  File(pseudoOutput)
      .writeAsStringSync(generatePseudoL10n(input.readAsStringSync()));
  stdout.writeln('Yazıldı: $pseudoOutput');
}
