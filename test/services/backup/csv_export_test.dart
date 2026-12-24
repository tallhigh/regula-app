import 'dart:convert';

import 'package:drift/drift.dart' hide isNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:regula/data/regula_database.dart';
import 'package:regula/domain/custom_labels.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/label_catalog.dart';
import 'package:regula/domain/period_rules.dart';
import 'package:regula/domain/records.dart';
import 'package:regula/services/backup/csv_export.dart';

import 'support.dart';

final _texts = CsvTexts(
  day: 'Gün',
  period: 'Regl',
  bleeding: 'Kanama',
  notPeriod: 'Regl değil',
  pain: 'Ağrı',
  mood: 'Duygu',
  sleepMinutes: 'Uyku (dk)',
  noSymptoms: 'Belirti yok',
  note: 'Not',
  periodNote: 'Regl notu',
  excludedPeriod: 'Tahmine katma',
  bleedingLevels: const {
    Bleeding.none: 'Yok',
    Bleeding.spotting: 'Leke',
    Bleeding.light: 'Az',
    Bleeding.medium: 'Orta',
    Bleeding.heavy: 'Çok',
  },
  builtInLabel: (key) => {'cramps': 'Kramp', 'headache': 'Baş ağrısı'}[key],
  durationOf: (name) => '$name (dk)',
  takenWithoutTime: 'saat yok',
);

/// Reads RFC 4180 the way a spreadsheet does.
List<List<String>> _parse(
  String text, [
  CsvSeparator separator = CsvSeparator.semicolon,
]) {
  final rows = <List<String>>[];
  var row = <String>[];
  final cell = StringBuffer();
  var quoted = false;
  for (var i = 0; i < text.length; i++) {
    final char = text[i];
    if (quoted) {
      if (char != '"') {
        cell.write(char);
      } else if (i + 1 < text.length && text[i + 1] == '"') {
        cell.write('"');
        i++;
      } else {
        quoted = false;
      }
    } else if (char == '"') {
      quoted = true;
    } else if (char == separator.character || char == '\r') {
      row.add('$cell');
      cell.clear();
      if (char == '\r') {
        expect(text[++i], '\n');
        rows.add(row);
        row = [];
      }
    } else {
      cell.write(char);
    }
  }
  expect('$cell', isEmpty, reason: 'the last line ends with CRLF');
  return rows;
}

void main() {
  group('cells', () {
    String line(
      List<String> cells, [
      CsvSeparator separator = CsvSeparator.comma,
    ]) => utf8.decode(encodeCsv([cells], separator).sublist(3));

    test('starts with the byte order mark, lines end with CRLF', () {
      final bytes = encodeCsv([
        ['ş', '0'],
        ['', ''],
      ], CsvSeparator.comma);
      expect(bytes.sublist(0, 3), [0xEF, 0xBB, 0xBF]);
      expect(utf8.decode(bytes.sublist(3)), 'ş,0\r\n,\r\n');
    });

    test('a cell that starts like a formula gets an apostrophe', () {
      for (final start in ['=', '+', '-', '@']) {
        expect(line(['${start}1+1']), "'${start}1+1\r\n");
      }
      expect(line(['\t=1']), "'\t=1\r\n");
      expect(line(['\r=1']), '"\'\r=1"\r\n');
      expect(line(['\n=1']), '"\'\n=1"\r\n');
      expect(line(['=A1,"b"']), '"\'=A1,""b"""\r\n');
      for (final start in [' =', '   +', '\u00A0-', '\u3000@', ' \u2003=']) {
        expect(line(['${start}1']), "'${start}1\r\n");
      }
      for (final start in ['＝', '＋', '－', '＠', ' ＝']) {
        expect(line(['${start}1']), "'${start}1\r\n");
      }
      expect(line(['1-1', 'a=b', "'"]), "1-1,a=b,'\r\n");
    });

    test('commas, quotes and line ends are quoted', () {
      expect(
        line(['a,b', 'a"b', 'a\nb', 'a\r\nb', 'a b']),
        '"a,b","a""b","a\nb","a\r\nb",a b\r\n',
      );
    });
  });

  test('both separators give back the same cells', () {
    final rows = [
      ['a;b', 'a,b', 'a"b', '', '0', 'a\r\nb', '08:05; 21:30'],
      ['x', ';', ',', '"', '\n', ' ', 'ş'],
    ];
    for (final separator in CsvSeparator.values) {
      final text = utf8.decode(encodeCsv(rows, separator).sublist(3));
      // A program that splits at the other one finds no cell to split.
      expect(text, contains('"a;b"'));
      expect(text, contains('"a,b"'));
      rows[1][4] = "'\n";
      expect(_parse(text, separator), rows);
      rows[1][4] = '\n';
    }
  });

  test('one row for each recorded day, empty is not zero', () async {
    final diary = await newDiary();
    final day = Day(2026, 12, 6);
    final ids = {for (final l in await diary.readLabels()) l.key: l.id};
    await diary.saveDayLog(
      DayLog(day: day, bleeding: Bleeding.heavy, pain: 0, sleepMinutes: 0),
    );
    await diary.saveDayLog(
      DayLog(day: day.addDays(5), bleeding: Bleeding.none, note: '=x'),
    );
    await diary.saveDayLog(
      DayLog(day: day.addDays(8), bleeding: Bleeding.light, notPeriod: true),
    );
    await diary.saveDayLog(DayLog(day: day.addDays(9), noSymptoms: true));
    final added = await diary.addPeriod(day, day.addDays(1));
    await diary.savePeriodDetails(
      (added as PeriodsSaved).periods.single.id,
      note: 'uzun',
      excludedFromPrediction: true,
    );
    final custom = await diary.insertCustomLabel(
      '-özel',
      LabelKind.presence,
      maxCustom: null,
      reservedNames: const [],
    );
    for (final record in [
      DayLabel(day: day, labelId: ids['cramps']!, severity: 2),
      DayLabel(
        day: day,
        labelId: ids['headache']!,
        severity: 1,
        durationMinutes: 0,
      ),
      DayLabel(day: day.addDays(5), labelId: ids['headache']!, severity: 3),
      DayLabel(day: day, labelId: (custom as CustomLabelSaved).label.id),
      DayLabel(day: day, labelId: ids[BuiltInLabel.stress.name]!),
    ]) {
      await diary.saveDayLabel(record);
    }
    final medication = await diary
        .into(diary.medications)
        .insert(
          MedicationsCompanion.insert(
            name: 'İlaç',
            dose: const Value('5 mg'),
            kind: MedicationKind.medication,
          ),
        );
    for (final minute in [485, null]) {
      await diary
          .into(diary.medicationLogs)
          .insert(
            MedicationLogsCompanion.insert(
              day: day,
              medicationId: medication,
              minuteOfDay: Value(minute),
            ),
          );
    }

    final service = await fastService();
    final expected = [
      [
        'Gün', 'Regl', 'Kanama', 'Regl değil', 'Ağrı', 'Duygu', 'Uyku (dk)',
        'Belirti yok', 'Not', 'Regl notu', 'Tahmine katma', //
        'Kramp', 'Baş ağrısı', 'Baş ağrısı (dk)', 'stress', "'-özel",
        'İlaç 5 mg',
      ],
      [
        '2026-12-06', '1', 'Çok', '', '0', '', '0', '', '', 'uzun', '1', //
        '2', '1', '0', '1', '1', '08:05; saat yok',
      ],
      ['2026-12-07', '1', ...List.filled(15, '')],
      [
        '2026-12-11', '', 'Yok', '', '', '', '', '', "'=x", '', '', //
        '', '3', '', '', '', '',
      ],
      ['2026-12-14', '', 'Az', '1', ...List.filled(13, '')],
      ['2026-12-15', '', '', '', '', '', '', '1', ...List.filled(9, '')],
    ];
    for (final separator in CsvSeparator.values) {
      final bytes = await service.exportCsv(
        diary,
        _texts,
        separator: separator,
      );
      expect(_parse(utf8.decode(bytes.sublist(3)), separator), expected);
    }
    expect(
      await service.exportCsv(diary, _texts),
      await service.exportCsv(diary, _texts, separator: CsvSeparator.semicolon),
    );
  });

  test('an empty diary gives only the head', () async {
    final service = await fastService();
    final bytes = await service.exportCsv(await newDiary(), _texts);
    expect(_parse(utf8.decode(bytes.sublist(3))), hasLength(1));
  });

  test('five years', () async {
    final diary = await newDiary();
    await writeFiveYears(diary);
    final service = await fastService();
    final bytes = await service.exportCsv(diary, _texts);
    final rows = _parse(utf8.decode(bytes.sublist(3)));
    final days = {for (final row in rows.skip(1)) row.first};
    expect(days, hasLength(rows.length - 1));
    expect(days, {
      for (final day in (await diary.readContent()).editedAt.keys) day.iso,
    });
    expect({for (final row in rows) row.length}, hasLength(1));
  });
}
