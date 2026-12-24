import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:regula/data/regula_database.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/services/backup/backup_failure.dart';
import 'package:regula/services/backup/backup_json.dart';

/// A small valid content. Each test breaks one rule of it.
Map<String, Object?> _valid() => {
  'schema': 1,
  'settings': {'tracking_topics': 'pcos,pmdd', 'show_predictions': 'off'},
  'labels': [
    {
      'key': 'cramps',
      'group': 'pain',
      'kind': 'severity',
      'enabled': true,
      'position': 0,
    },
    {
      'name': 'özel',
      'group': 'custom',
      'kind': 'severityAndDuration',
      'enabled': false,
      'position': 0,
    },
    {
      'key': 'stress',
      'group': 'trigger',
      'kind': 'presence',
      'enabled': true,
      'position': 39,
    },
  ],
  'medications': [
    {'name': 'm', 'kind': 'supplement', 'enabled': true},
  ],
  'entries': [
    {'start': '2028-02-28', 'end': '2028-03-01'},
    {'start': '2028-06-20', 'end': '2028-06-20'},
  ],
  'days': [
    {
      'day': '2028-02-28',
      'editedAt': 0,
      'log': {'bleeding': 'heavy', 'pain': 0, 'mood': 1, 'sleepMinutes': 0},
      'labels': [
        {'label': 0, 'severity': 3},
        {'label': 1, 'severity': 1, 'durationMinutes': 0},
      ],
      'medications': [
        {'medication': 0, 'minuteOfDay': 1439},
        {'medication': 0},
      ],
    },
    {'day': '2028-02-29', 'editedAt': 5, 'entry': 0},
    {'day': '2028-03-01', 'editedAt': 5, 'entry': 0},
    {
      'day': '2028-03-09',
      'editedAt': 5,
      'log': {'noSymptoms': true, 'note': ''},
      'labels': [
        {'label': 2},
      ],
    },
    {'day': '2028-06-20', 'editedAt': 5, 'entry': 1},
  ],
  'periods': [
    {
      'start': '2028-02-28',
      'end': '2028-03-01',
      'excluded': false,
      'note': 'n',
    },
    {'start': '2028-06-20', 'end': '2028-06-20', 'excluded': true},
  ],
  'answers': [
    {'start': '2028-02-28', 'nextStart': '2028-06-20', 'answer': 'include'},
  ],
};

void main() {
  test('the schema version is the one of the database', () async {
    final database = RegulaDatabase.withExecutor(NativeDatabase.memory());
    addTearDown(database.close);
    expect(backupSchema, database.schemaVersion);
  });

  test('valid content comes back as it was', () {
    final bytes = utf8.encode(jsonEncode(_valid()));
    final content = decodeContent(bytes);
    expect(content.periodDays, hasLength(3));
    expect(content.editedAt[Day(2028, 2, 28)], 0);
    expect(jsonDecode(utf8.decode(encodeContent(content))), _valid());
  });

  /// Sets the value at a path. `_remove` takes the field away.
  void change(Object? root, List<Object> path, Object? value) {
    var target = root;
    for (final step in path.take(path.length - 1)) {
      target = step is int
          ? (target! as List<Object?>)[step]
          : (target! as Map<String, Object?>)[step];
    }
    switch (path.last) {
      case final int index:
        (target! as List<Object?>)[index] = value;
      case final String key when value == _remove:
        (target! as Map<String, Object?>).remove(key);
      case final String key:
        (target! as Map<String, Object?>)[key] = value;
    }
  }

  void refused(List<Object> path, Object? value, BackupFailure failure) {
    // A copy whose lists and maps take any value.
    final root = jsonDecode(jsonEncode(_valid()));
    change(root, path, value);
    expect(
      () => decodeContent(utf8.encode(jsonEncode(root))),
      throwsA(failure),
      reason: '$path = $value',
    );
  }

  test('a field that this version does not know is from a newer one', () {
    for (final path in <List<Object>>[
      ['more'],
      ['settings', 'more'],
      ['settings', 'log_draft/2028-01-01'],
      ['labels', 0, 'more'],
      ['medications', 0, 'more'],
      ['entries', 0, 'more'],
      ['days', 0, 'more'],
      ['days', 0, 'log', 'more'],
      ['days', 0, 'labels', 0, 'more'],
      ['days', 0, 'medications', 0, 'more'],
      ['periods', 0, 'more'],
      ['answers', 0, 'more'],
    ]) {
      refused(path, 1, BackupFailure.newerVersion);
    }
    refused(['schema'], 2, BackupFailure.newerVersion);
  });

  test('every broken rule is found', () {
    for (final (path, values) in <(List<Object>, List<Object?>)>[
      (['schema'], [_remove, 0, -1, '1', 1.5]),
      (['settings'], [_remove, 1, <Object?>[]]),
      (['settings', 'tracking_topics'], [1, 'a b', ',a', 'a;']),
      (['settings', 'show_predictions'], ['on', '']),
      (['settings', 'label_order'], ['a,,b', true]),
      (['labels'], [_remove, 1, <String, Object?>{}]),
      (['labels', 0], [1, null]),
      (['labels', 0, 'key'], [_remove, 'a b', '', 1, 'stress', 'x' * 65]),
      (['labels', 0, 'name'], ['both']),
      // The kind of a known label never changes.
      (['labels', 0, 'kind'], ['presence', 'other', 0, _remove]),
      (['labels', 0, 'group'], ['', 'a b', _remove]),
      (['labels', 1, 'group'], ['other']),
      (['labels', 1, 'name'], ['', ' a', 'a  b', 'x' * 31, 'a\u200B', 7]),
      (['labels', 1, 'enabled'], [_remove, 1, 'true']),
      (['labels', 1, 'position'], [_remove, -1, 0.5, 1 << 31]),
      (['medications', 0, 'name'], [_remove, 1]),
      (['medications', 0, 'dose'], [1]),
      (['medications', 0, 'kind'], [_remove, 'x']),
      (['entries', 0, 'start'], ['2028-03-02', '2028-2-28', '', 1, _remove]),
      (['entries', 0, 'end'], ['2028-02-30', '2028-06-20', '2028-02-29']),
      (['days', 0, 'day'], ['2027-02-29', '2028-02-29', '28.02.2028', 5]),
      (['days', 0, 'editedAt'], [_remove, -1, 253402300800, '1']),
      (['days', 0, 'log'], [1, <String, Object?>{}]),
      (['days', 0, 'log', 'bleeding'], [4, 'Heavy', 'strong']),
      (['days', 0, 'log', 'notPeriod'], [1]),
      (['days', 0, 'log', 'pain'], [-1, 6, 1.5, '1', true]),
      (['days', 0, 'log', 'mood'], [0, 6]),
      (['days', 0, 'log', 'sleepMinutes'], [-1, 1441]),
      (['days', 0, 'log', 'noSymptoms'], [true, false, 1]),
      (['days', 3, 'log', 'notPeriod'], [true]),
      (['days', 0, 'log', 'note'], [5]),
      (['days', 1, 'entry'], [_remove, -1, 1, 2, '0']),
      (['days', 0, 'labels', 0, 'label'], [_remove, 1, 2, 3, -1]),
      (['days', 0, 'labels', 0, 'severity'], [_remove, 0, 4]),
      (['days', 0, 'labels', 0, 'durationMinutes'], [5]),
      (['days', 0, 'labels', 1, 'durationMinutes'], [-1, 1441]),
      (['days', 3, 'labels', 0, 'severity'], [1]),
      (['days', 0, 'medications', 0, 'medication'], [_remove, 1, -1]),
      (['days', 0, 'medications', 0, 'minuteOfDay'], [-1, 1440]),
      (['periods', 0, 'end'], ['2028-02-27', '2028-06-20', _remove]),
      (['periods', 0, 'excluded'], [_remove, 0]),
      (['periods', 0, 'note'], [0]),
      (['answers', 0, 'nextStart'], ['2028-02-28', '2028-01-01']),
      (['answers', 0, 'answer'], ['maybe', _remove]),
    ]) {
      for (final value in values) {
        refused(path, value, BackupFailure.damaged);
      }
    }
  });

  test('the same thing twice is refused', () {
    for (final key in ['labels', 'entries', 'days', 'periods', 'answers']) {
      final root = _valid();
      final list = root[key]! as List<Object?>;
      root[key] = [...list, list.last];
      expect(
        () => decodeContent(utf8.encode(jsonEncode(root))),
        throwsA(BackupFailure.damaged),
        reason: key,
      );
    }
  });

  Map<String, Object?> labelled(Iterable<String> names) => {
    ..._valid(),
    'labels': [
      ...(_valid()['labels']! as List<Object?>),
      for (final name in names)
        {
          'name': name,
          'group': 'custom',
          'kind': 'presence',
          'enabled': true,
          'position': 1,
        },
    ],
  };

  test('two custom labels never have the same name', () {
    // `özel` is there already. `I` is the same as `ı` and as `i`.
    for (final names in [
      ['özel'],
      ['ÖZEL'],
      ['a', 'A'],
      ['ılık', 'ILIK'],
      ['ilik', 'ILIK'],
      ['ılık', 'x', 'İLİK', 'ilik'],
    ]) {
      expect(
        () => decodeContent(utf8.encode(jsonEncode(labelled(names)))),
        throwsA(BackupFailure.damaged),
        reason: '$names',
      );
    }
    decodeContent(utf8.encode(jsonEncode(labelled(['ılık', 'ilik', 'a']))));
  });

  test('thousands of labels are read in no time', () {
    final json = utf8.encode(
      jsonEncode(labelled([for (var i = 0; i < 8000; i++) 'ad$i'])),
    );
    final watch = Stopwatch()..start();
    expect(decodeContent(json).labels, hasLength(8003));
    expect(watch.elapsed, lessThan(const Duration(seconds: 3)));
  });
}

const _remove = #remove;
