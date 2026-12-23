/// Tahmin motorunu üretilmiş döngülerle geriye dönük ölçer ve sonucu
/// `docs/prediction.md` içindeki tabloya yazar. Motor değişince çalıştır:
///
///     dart tool/prediction_backtest.dart
///
/// Çıktı her makinede aynıdır. Test belgeyi bu çıktıyla karşılaştırır.
library;

import 'dart:io';

import 'package:regula/domain/cycle.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/prediction.dart';
import 'package:regula/domain/records.dart';

const backtestDocument = 'docs/prediction.md';
const _begin = '<!-- olcum:basla -->';
const _end = '<!-- olcum:bitti -->';

const _people = 40;
const _cyclesPerPerson = 25;

/// Bundan çok gün süren "aralık bitti" durumu ayrıca sayılır.
const _longEndedDays = 7;

/// Tohumlu üreteç (Park-Miller). `dart:math` içindeki `Random` dizisinin Dart
/// sürümleri arasında aynı kalacağı söz verilmediği için kullanılmaz.
class _Numbers {
  _Numbers(this._state);

  int _state;

  /// 0 ile 1 arasında.
  double uniform() {
    _state = _state * 48271 % 2147483647;
    return _state / 2147483647;
  }

  /// Ortalaması 0, sapması 1 olan çan eğrisine yakın değer.
  double bell() {
    var sum = -6.0;
    for (var i = 0; i < 12; i++) {
      sum += uniform();
    }
    return sum;
  }
}

class Profile {
  const Profile(this.name, this.rule, this.seed, this._length);

  final String name;

  /// Uzunluğun nasıl üretildiği. Belgeye yazılır.
  final String rule;
  final int seed;
  final double Function(_Numbers numbers, int index) _length;

  /// Kişi başına döngü uzunlukları.
  List<List<int>> generate() {
    final numbers = _Numbers(seed);
    return [
      for (var person = 0; person < _people; person++)
        [
          for (var i = 0; i < _cyclesPerPerson; i++)
            _length(numbers, i).round().clamp(18, 200),
        ],
    ];
  }
}

final profiles = [
  Profile(
    'Düzenli',
    'ortalama 30, sapma 1,5 gün',
    11,
    (numbers, _) => 30 + 1.5 * numbers.bell(),
  ),
  Profile(
    'Düzensiz',
    'ortalama 38, sapma 7 gün; dört döngüden birine 0 ile 90 gün arası '
        'ek (`90 × u²`)',
    22,
    (numbers, _) {
      final base = 38 + 7 * numbers.bell();
      final hasTail = numbers.uniform() < 0.25;
      final tail = numbers.uniform();
      return hasTail ? base + 90 * tail * tail : base;
    },
  ),
  Profile(
    'Uzayan',
    '30 günden başlar, her döngüde 1,2 gün uzar, sapma 2 gün',
    33,
    (numbers, i) => 30 + 1.2 * i + 2 * numbers.bell(),
  ),
];

class BacktestResult {
  int steps = 0;
  int withoutRange = 0;
  int before = 0;
  int inside = 0;
  int after = 0;
  int rangeDays = 0;

  /// "Aralık bitti" durumunun en az bir gün görüldüğü döngüler, görüldüğü
  /// günler ve [_longEndedDays] günden uzun süren döngüler.
  int ended = 0;
  int endedDays = 0;
  int endedLong = 0;

  int get withRange => steps - withoutRange;
}

/// Her reglin ilk gününde, yalnızca o güne kadarki regllerle aralık kurar ve
/// sonraki reglin gerçek başlangıcıyla karşılaştırır.
BacktestResult backtest(
  List<List<int>> people, {
  required LongCycleAnswer? longCycles,
}) {
  final result = BacktestResult();
  for (final lengths in people) {
    final periods = [_period(Day(2020, 1, 1))];
    for (final length in lengths) {
      final today = periods.last.start;
      final next = today.addDays(length);
      final answers = {
        if (longCycles != null)
          for (final cycle in completedCycles(periods))
            if (cycle.length > longCycleDays) cycle: longCycles,
      };
      Prediction on(Day day) =>
          predict(periods: periods, today: day, longCycleAnswers: answers);
      result.steps++;
      switch (on(today)) {
        case NotEnoughCycles():
          result.withoutRange++;
        case ExpectedRange(:final range):
          result.rangeDays += range.end.difference(range.start) + 1;
          if (next < range.start) {
            result.before++;
          } else if (next > range.end) {
            result.after++;
          } else {
            result.inside++;
          }
          // Sonraki regl başlamadan önceki gün ekranda duran durum.
          if (on(next.addDays(-1)) case ExpectedRange(
            status: RangeEnded(:final daysSinceEnd),
          )) {
            result.ended++;
            result.endedDays += daysSinceEnd;
            if (daysSinceEnd > _longEndedDays) result.endedLong++;
          }
      }
      periods.add(_period(next));
    }
  }
  return result;
}

Period _period(Day start) => Period(
  id: 0,
  start: start,
  end: start.addDays(4),
  excludedFromPrediction: false,
  note: null,
);

/// Belgenin iki işaret arasındaki bölümü.
String backtestSection() {
  final out = StringBuffer()
    ..writeln(_begin)
    ..writeln()
    ..writeln(
      'Her profil $_people kişi, kişi başına $_cyclesPerPerson döngü, '
      'toplam ${_people * _cyclesPerPerson} adım.',
    )
    ..writeln()
    ..writeln('| Profil | Üretim kuralı | Tohum |')
    ..writeln('| --- | --- | --- |');
  for (final p in profiles) {
    out.writeln('| ${p.name} | ${p.rule} | ${p.seed} |');
  }
  out
    ..writeln()
    ..writeln(
      '| Profil | 90 günü aşan döngüler | Aralığa düştü | Aralıktan önce | '
      'Aralıktan sonra | Ortalama genişlik | Aralık verilen adım | '
      'Aralık verilemeyen adım |',
    )
    ..writeln('| --- | --- | --- | --- | --- | --- | --- | --- |');
  final ended = StringBuffer();
  for (final p in profiles) {
    final people = p.generate();
    final long = people.expand((l) => l).where((l) => l > longCycleDays).length;
    void row(String longText, LongCycleAnswer? answer) {
      final r = backtest(people, longCycles: answer);
      String share(int count) => '%${_decimal(100 * count / r.withRange)}';
      out.writeln(
        '| ${p.name} | $longText | ${share(r.inside)} | ${share(r.before)} | '
        '${share(r.after)} | ${_decimal(r.rangeDays / r.withRange)} gün | '
        '${r.withRange} | ${r.withoutRange} |',
      );
      final seen = r.ended;
      ended.writeln(
        '| ${p.name} | $longText | ${share(seen)} | '
        '${seen == 0 ? '-' : '${_decimal(r.endedDays / seen)} gün'} | '
        '${seen == 0 ? '-' : '%${_decimal(100 * r.endedLong / seen)}'} |',
      );
    }

    if (long == 0) {
      row('yok', null);
    } else {
      row('$long döngü, yanıtsız', null);
      row('$long döngü, yanıt "kat"', LongCycleAnswer.include);
    }
  }
  out
    ..writeln()
    ..writeln('"Aralık bitti" durumu:')
    ..writeln()
    ..writeln(
      '| Profil | 90 günü aşan döngüler | Durumun görüldüğü döngüler | '
      'Görülünce ortalama süre | Görülenlerde $_longEndedDays günden uzun '
      'süren |',
    )
    ..writeln('| --- | --- | --- | --- | --- |')
    ..write(ended)
    ..writeln()
    ..write(_end);
  return out.toString();
}

String _decimal(double value) => value.toStringAsFixed(1).replaceAll('.', ',');

/// [document] içindeki ölçüm bölümünü [section] ile değiştirir.
String withSection(String document, String section) {
  final start = document.indexOf(_begin);
  final end = document.indexOf(_end);
  if (start < 0 || end < start) {
    throw const FormatException('Ölçüm işaretleri belgede yok');
  }
  return document.replaceRange(start, end + _end.length, section);
}

void main() {
  final file = File(backtestDocument);
  final section = backtestSection();
  file.writeAsStringSync(withSection(file.readAsStringSync(), section));
  stdout.writeln(section);
}
