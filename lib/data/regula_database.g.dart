// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'regula_database.dart';

// ignore_for_file: type=lint
class DayEdits extends Table with TableInfo<DayEdits, DayEdit> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  DayEdits(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _dayMeta = const VerificationMeta('day');
  late final GeneratedColumn<String> day = GeneratedColumn<String>(
    'day',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL PRIMARY KEY CHECK (day IS date(day))',
  );
  static const VerificationMeta _editedAtMeta = const VerificationMeta(
    'editedAt',
  );
  late final GeneratedColumn<int> editedAt = GeneratedColumn<int>(
    'edited_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL CHECK (edited_at BETWEEN 0 AND 253402300799)',
  );
  @override
  List<GeneratedColumn> get $columns => [day, editedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'day_edits';
  @override
  VerificationContext validateIntegrity(
    Insertable<DayEdit> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('day')) {
      context.handle(
        _dayMeta,
        day.isAcceptableOrUnknown(data['day']!, _dayMeta),
      );
    } else if (isInserting) {
      context.missing(_dayMeta);
    }
    if (data.containsKey('edited_at')) {
      context.handle(
        _editedAtMeta,
        editedAt.isAcceptableOrUnknown(data['edited_at']!, _editedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_editedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {day};
  @override
  DayEdit map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DayEdit(
      day: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}day'],
      )!,
      editedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}edited_at'],
      )!,
    );
  }

  @override
  DayEdits createAlias(String alias) {
    return DayEdits(attachedDatabase, alias);
  }

  @override
  bool get isStrict => true;
  @override
  bool get dontWriteConstraints => true;
}

class DayEdit extends DataClass implements Insertable<DayEdit> {
  final String day;
  final int editedAt;
  const DayEdit({required this.day, required this.editedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['day'] = Variable<String>(day);
    map['edited_at'] = Variable<int>(editedAt);
    return map;
  }

  DayEditsCompanion toCompanion(bool nullToAbsent) {
    return DayEditsCompanion(day: Value(day), editedAt: Value(editedAt));
  }

  factory DayEdit.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DayEdit(
      day: serializer.fromJson<String>(json['day']),
      editedAt: serializer.fromJson<int>(json['edited_at']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'day': serializer.toJson<String>(day),
      'edited_at': serializer.toJson<int>(editedAt),
    };
  }

  DayEdit copyWith({String? day, int? editedAt}) =>
      DayEdit(day: day ?? this.day, editedAt: editedAt ?? this.editedAt);
  DayEdit copyWithCompanion(DayEditsCompanion data) {
    return DayEdit(
      day: data.day.present ? data.day.value : this.day,
      editedAt: data.editedAt.present ? data.editedAt.value : this.editedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DayEdit(')
          ..write('day: $day, ')
          ..write('editedAt: $editedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(day, editedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DayEdit &&
          other.day == this.day &&
          other.editedAt == this.editedAt);
}

class DayEditsCompanion extends UpdateCompanion<DayEdit> {
  final Value<String> day;
  final Value<int> editedAt;
  final Value<int> rowid;
  const DayEditsCompanion({
    this.day = const Value.absent(),
    this.editedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  DayEditsCompanion.insert({
    required String day,
    required int editedAt,
    this.rowid = const Value.absent(),
  }) : day = Value(day),
       editedAt = Value(editedAt);
  static Insertable<DayEdit> custom({
    Expression<String>? day,
    Expression<int>? editedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (day != null) 'day': day,
      if (editedAt != null) 'edited_at': editedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  DayEditsCompanion copyWith({
    Value<String>? day,
    Value<int>? editedAt,
    Value<int>? rowid,
  }) {
    return DayEditsCompanion(
      day: day ?? this.day,
      editedAt: editedAt ?? this.editedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (day.present) {
      map['day'] = Variable<String>(day.value);
    }
    if (editedAt.present) {
      map['edited_at'] = Variable<int>(editedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('DayEditsCompanion(')
          ..write('day: $day, ')
          ..write('editedAt: $editedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $DayLogsTable extends DayLogs with TableInfo<$DayLogsTable, DayLog> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DayLogsTable(this.attachedDatabase, [this._alias]);
  @override
  late final GeneratedColumnWithTypeConverter<Day, String> day =
      GeneratedColumn<String>(
        'day',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<Day>($DayLogsTable.$converterday);
  @override
  late final GeneratedColumnWithTypeConverter<Bleeding?, int> bleeding =
      GeneratedColumn<int>(
        'bleeding',
        aliasedName,
        true,
        type: DriftSqlType.int,
        requiredDuringInsert: false,
      ).withConverter<Bleeding?>($DayLogsTable.$converterbleedingn);
  static const VerificationMeta _notPeriodMeta = const VerificationMeta(
    'notPeriod',
  );
  @override
  late final GeneratedColumn<bool> notPeriod = GeneratedColumn<bool>(
    'not_period',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("not_period" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _painMeta = const VerificationMeta('pain');
  @override
  late final GeneratedColumn<int> pain = GeneratedColumn<int>(
    'pain',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _moodMeta = const VerificationMeta('mood');
  @override
  late final GeneratedColumn<int> mood = GeneratedColumn<int>(
    'mood',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sleepMinutesMeta = const VerificationMeta(
    'sleepMinutes',
  );
  @override
  late final GeneratedColumn<int> sleepMinutes = GeneratedColumn<int>(
    'sleep_minutes',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _noSymptomsMeta = const VerificationMeta(
    'noSymptoms',
  );
  @override
  late final GeneratedColumn<bool> noSymptoms = GeneratedColumn<bool>(
    'no_symptoms',
    aliasedName,
    true,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("no_symptoms" IN (0, 1))',
    ),
  );
  static const VerificationMeta _noteMeta = const VerificationMeta('note');
  @override
  late final GeneratedColumn<String> note = GeneratedColumn<String>(
    'note',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    day,
    bleeding,
    notPeriod,
    pain,
    mood,
    sleepMinutes,
    noSymptoms,
    note,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'day_logs';
  @override
  VerificationContext validateIntegrity(
    Insertable<DayLog> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('not_period')) {
      context.handle(
        _notPeriodMeta,
        notPeriod.isAcceptableOrUnknown(data['not_period']!, _notPeriodMeta),
      );
    }
    if (data.containsKey('pain')) {
      context.handle(
        _painMeta,
        pain.isAcceptableOrUnknown(data['pain']!, _painMeta),
      );
    }
    if (data.containsKey('mood')) {
      context.handle(
        _moodMeta,
        mood.isAcceptableOrUnknown(data['mood']!, _moodMeta),
      );
    }
    if (data.containsKey('sleep_minutes')) {
      context.handle(
        _sleepMinutesMeta,
        sleepMinutes.isAcceptableOrUnknown(
          data['sleep_minutes']!,
          _sleepMinutesMeta,
        ),
      );
    }
    if (data.containsKey('no_symptoms')) {
      context.handle(
        _noSymptomsMeta,
        noSymptoms.isAcceptableOrUnknown(data['no_symptoms']!, _noSymptomsMeta),
      );
    }
    if (data.containsKey('note')) {
      context.handle(
        _noteMeta,
        note.isAcceptableOrUnknown(data['note']!, _noteMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {day};
  @override
  DayLog map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DayLog(
      day: $DayLogsTable.$converterday.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}day'],
        )!,
      ),
      bleeding: $DayLogsTable.$converterbleedingn.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.int,
          data['${effectivePrefix}bleeding'],
        ),
      ),
      notPeriod: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}not_period'],
      )!,
      pain: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}pain'],
      ),
      mood: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}mood'],
      ),
      sleepMinutes: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sleep_minutes'],
      ),
      noSymptoms: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}no_symptoms'],
      ),
      note: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}note'],
      ),
    );
  }

  @override
  $DayLogsTable createAlias(String alias) {
    return $DayLogsTable(attachedDatabase, alias);
  }

  static TypeConverter<Day, String> $converterday = const DayConverter();
  static JsonTypeConverter2<Bleeding, int, int> $converterbleeding =
      const EnumIndexConverter<Bleeding>(Bleeding.values);
  static JsonTypeConverter2<Bleeding?, int?, int?> $converterbleedingn =
      JsonTypeConverter2.asNullable($converterbleeding);
  @override
  bool get isStrict => true;
}

class DayLogsCompanion extends UpdateCompanion<DayLog> {
  final Value<Day> day;
  final Value<Bleeding?> bleeding;
  final Value<bool> notPeriod;
  final Value<int?> pain;
  final Value<int?> mood;
  final Value<int?> sleepMinutes;
  final Value<bool?> noSymptoms;
  final Value<String?> note;
  final Value<int> rowid;
  const DayLogsCompanion({
    this.day = const Value.absent(),
    this.bleeding = const Value.absent(),
    this.notPeriod = const Value.absent(),
    this.pain = const Value.absent(),
    this.mood = const Value.absent(),
    this.sleepMinutes = const Value.absent(),
    this.noSymptoms = const Value.absent(),
    this.note = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  DayLogsCompanion.insert({
    required Day day,
    this.bleeding = const Value.absent(),
    this.notPeriod = const Value.absent(),
    this.pain = const Value.absent(),
    this.mood = const Value.absent(),
    this.sleepMinutes = const Value.absent(),
    this.noSymptoms = const Value.absent(),
    this.note = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : day = Value(day);
  static Insertable<DayLog> custom({
    Expression<String>? day,
    Expression<int>? bleeding,
    Expression<bool>? notPeriod,
    Expression<int>? pain,
    Expression<int>? mood,
    Expression<int>? sleepMinutes,
    Expression<bool>? noSymptoms,
    Expression<String>? note,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (day != null) 'day': day,
      if (bleeding != null) 'bleeding': bleeding,
      if (notPeriod != null) 'not_period': notPeriod,
      if (pain != null) 'pain': pain,
      if (mood != null) 'mood': mood,
      if (sleepMinutes != null) 'sleep_minutes': sleepMinutes,
      if (noSymptoms != null) 'no_symptoms': noSymptoms,
      if (note != null) 'note': note,
      if (rowid != null) 'rowid': rowid,
    });
  }

  DayLogsCompanion copyWith({
    Value<Day>? day,
    Value<Bleeding?>? bleeding,
    Value<bool>? notPeriod,
    Value<int?>? pain,
    Value<int?>? mood,
    Value<int?>? sleepMinutes,
    Value<bool?>? noSymptoms,
    Value<String?>? note,
    Value<int>? rowid,
  }) {
    return DayLogsCompanion(
      day: day ?? this.day,
      bleeding: bleeding ?? this.bleeding,
      notPeriod: notPeriod ?? this.notPeriod,
      pain: pain ?? this.pain,
      mood: mood ?? this.mood,
      sleepMinutes: sleepMinutes ?? this.sleepMinutes,
      noSymptoms: noSymptoms ?? this.noSymptoms,
      note: note ?? this.note,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (day.present) {
      map['day'] = Variable<String>(
        $DayLogsTable.$converterday.toSql(day.value),
      );
    }
    if (bleeding.present) {
      map['bleeding'] = Variable<int>(
        $DayLogsTable.$converterbleedingn.toSql(bleeding.value),
      );
    }
    if (notPeriod.present) {
      map['not_period'] = Variable<bool>(notPeriod.value);
    }
    if (pain.present) {
      map['pain'] = Variable<int>(pain.value);
    }
    if (mood.present) {
      map['mood'] = Variable<int>(mood.value);
    }
    if (sleepMinutes.present) {
      map['sleep_minutes'] = Variable<int>(sleepMinutes.value);
    }
    if (noSymptoms.present) {
      map['no_symptoms'] = Variable<bool>(noSymptoms.value);
    }
    if (note.present) {
      map['note'] = Variable<String>(note.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('DayLogsCompanion(')
          ..write('day: $day, ')
          ..write('bleeding: $bleeding, ')
          ..write('notPeriod: $notPeriod, ')
          ..write('pain: $pain, ')
          ..write('mood: $mood, ')
          ..write('sleepMinutes: $sleepMinutes, ')
          ..write('noSymptoms: $noSymptoms, ')
          ..write('note: $note, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LabelsTable extends Labels with TableInfo<$LabelsTable, Label> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LabelsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _keyMeta = const VerificationMeta('key');
  @override
  late final GeneratedColumn<String> key = GeneratedColumn<String>(
    'key',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'),
  );
  static const VerificationMeta _customNameMeta = const VerificationMeta(
    'customName',
  );
  @override
  late final GeneratedColumn<String> customName = GeneratedColumn<String>(
    'custom_name',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _groupMeta = const VerificationMeta('group');
  @override
  late final GeneratedColumn<String> group = GeneratedColumn<String>(
    'group',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<LabelKind, String> kind =
      GeneratedColumn<String>(
        'kind',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<LabelKind>($LabelsTable.$converterkind);
  static const VerificationMeta _enabledMeta = const VerificationMeta(
    'enabled',
  );
  @override
  late final GeneratedColumn<bool> enabled = GeneratedColumn<bool>(
    'enabled',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("enabled" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _positionMeta = const VerificationMeta(
    'position',
  );
  @override
  late final GeneratedColumn<int> position = GeneratedColumn<int>(
    'position',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    key,
    customName,
    group,
    kind,
    enabled,
    position,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'labels';
  @override
  VerificationContext validateIntegrity(
    Insertable<Label> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('key')) {
      context.handle(
        _keyMeta,
        key.isAcceptableOrUnknown(data['key']!, _keyMeta),
      );
    }
    if (data.containsKey('custom_name')) {
      context.handle(
        _customNameMeta,
        customName.isAcceptableOrUnknown(data['custom_name']!, _customNameMeta),
      );
    }
    if (data.containsKey('group')) {
      context.handle(
        _groupMeta,
        group.isAcceptableOrUnknown(data['group']!, _groupMeta),
      );
    } else if (isInserting) {
      context.missing(_groupMeta);
    }
    if (data.containsKey('enabled')) {
      context.handle(
        _enabledMeta,
        enabled.isAcceptableOrUnknown(data['enabled']!, _enabledMeta),
      );
    }
    if (data.containsKey('position')) {
      context.handle(
        _positionMeta,
        position.isAcceptableOrUnknown(data['position']!, _positionMeta),
      );
    } else if (isInserting) {
      context.missing(_positionMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Label map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Label(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      key: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}key'],
      ),
      customName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}custom_name'],
      ),
      group: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}group'],
      )!,
      kind: $LabelsTable.$converterkind.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}kind'],
        )!,
      ),
      enabled: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}enabled'],
      )!,
      position: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}position'],
      )!,
    );
  }

  @override
  $LabelsTable createAlias(String alias) {
    return $LabelsTable(attachedDatabase, alias);
  }

  static JsonTypeConverter2<LabelKind, String, String> $converterkind =
      const EnumNameConverter<LabelKind>(LabelKind.values);
  @override
  bool get isStrict => true;
}

class LabelsCompanion extends UpdateCompanion<Label> {
  final Value<int> id;
  final Value<String?> key;
  final Value<String?> customName;
  final Value<String> group;
  final Value<LabelKind> kind;
  final Value<bool> enabled;
  final Value<int> position;
  const LabelsCompanion({
    this.id = const Value.absent(),
    this.key = const Value.absent(),
    this.customName = const Value.absent(),
    this.group = const Value.absent(),
    this.kind = const Value.absent(),
    this.enabled = const Value.absent(),
    this.position = const Value.absent(),
  });
  LabelsCompanion.insert({
    this.id = const Value.absent(),
    this.key = const Value.absent(),
    this.customName = const Value.absent(),
    required String group,
    required LabelKind kind,
    this.enabled = const Value.absent(),
    required int position,
  }) : group = Value(group),
       kind = Value(kind),
       position = Value(position);
  static Insertable<Label> custom({
    Expression<int>? id,
    Expression<String>? key,
    Expression<String>? customName,
    Expression<String>? group,
    Expression<String>? kind,
    Expression<bool>? enabled,
    Expression<int>? position,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (key != null) 'key': key,
      if (customName != null) 'custom_name': customName,
      if (group != null) 'group': group,
      if (kind != null) 'kind': kind,
      if (enabled != null) 'enabled': enabled,
      if (position != null) 'position': position,
    });
  }

  LabelsCompanion copyWith({
    Value<int>? id,
    Value<String?>? key,
    Value<String?>? customName,
    Value<String>? group,
    Value<LabelKind>? kind,
    Value<bool>? enabled,
    Value<int>? position,
  }) {
    return LabelsCompanion(
      id: id ?? this.id,
      key: key ?? this.key,
      customName: customName ?? this.customName,
      group: group ?? this.group,
      kind: kind ?? this.kind,
      enabled: enabled ?? this.enabled,
      position: position ?? this.position,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (key.present) {
      map['key'] = Variable<String>(key.value);
    }
    if (customName.present) {
      map['custom_name'] = Variable<String>(customName.value);
    }
    if (group.present) {
      map['group'] = Variable<String>(group.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(
        $LabelsTable.$converterkind.toSql(kind.value),
      );
    }
    if (enabled.present) {
      map['enabled'] = Variable<bool>(enabled.value);
    }
    if (position.present) {
      map['position'] = Variable<int>(position.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LabelsCompanion(')
          ..write('id: $id, ')
          ..write('key: $key, ')
          ..write('customName: $customName, ')
          ..write('group: $group, ')
          ..write('kind: $kind, ')
          ..write('enabled: $enabled, ')
          ..write('position: $position')
          ..write(')'))
        .toString();
  }
}

class $DayLabelsTable extends DayLabels
    with TableInfo<$DayLabelsTable, DayLabel> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DayLabelsTable(this.attachedDatabase, [this._alias]);
  @override
  late final GeneratedColumnWithTypeConverter<Day, String> day =
      GeneratedColumn<String>(
        'day',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<Day>($DayLabelsTable.$converterday);
  static const VerificationMeta _labelIdMeta = const VerificationMeta(
    'labelId',
  );
  @override
  late final GeneratedColumn<int> labelId = GeneratedColumn<int>(
    'label_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES labels (id)',
    ),
  );
  static const VerificationMeta _severityMeta = const VerificationMeta(
    'severity',
  );
  @override
  late final GeneratedColumn<int> severity = GeneratedColumn<int>(
    'severity',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _durationMinutesMeta = const VerificationMeta(
    'durationMinutes',
  );
  @override
  late final GeneratedColumn<int> durationMinutes = GeneratedColumn<int>(
    'duration_minutes',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    day,
    labelId,
    severity,
    durationMinutes,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'day_labels';
  @override
  VerificationContext validateIntegrity(
    Insertable<DayLabel> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('label_id')) {
      context.handle(
        _labelIdMeta,
        labelId.isAcceptableOrUnknown(data['label_id']!, _labelIdMeta),
      );
    } else if (isInserting) {
      context.missing(_labelIdMeta);
    }
    if (data.containsKey('severity')) {
      context.handle(
        _severityMeta,
        severity.isAcceptableOrUnknown(data['severity']!, _severityMeta),
      );
    }
    if (data.containsKey('duration_minutes')) {
      context.handle(
        _durationMinutesMeta,
        durationMinutes.isAcceptableOrUnknown(
          data['duration_minutes']!,
          _durationMinutesMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {day, labelId};
  @override
  DayLabel map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DayLabel(
      day: $DayLabelsTable.$converterday.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}day'],
        )!,
      ),
      labelId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}label_id'],
      )!,
      severity: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}severity'],
      ),
      durationMinutes: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}duration_minutes'],
      ),
    );
  }

  @override
  $DayLabelsTable createAlias(String alias) {
    return $DayLabelsTable(attachedDatabase, alias);
  }

  static TypeConverter<Day, String> $converterday = const DayConverter();
  @override
  bool get isStrict => true;
}

class DayLabelsCompanion extends UpdateCompanion<DayLabel> {
  final Value<Day> day;
  final Value<int> labelId;
  final Value<int?> severity;
  final Value<int?> durationMinutes;
  final Value<int> rowid;
  const DayLabelsCompanion({
    this.day = const Value.absent(),
    this.labelId = const Value.absent(),
    this.severity = const Value.absent(),
    this.durationMinutes = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  DayLabelsCompanion.insert({
    required Day day,
    required int labelId,
    this.severity = const Value.absent(),
    this.durationMinutes = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : day = Value(day),
       labelId = Value(labelId);
  static Insertable<DayLabel> custom({
    Expression<String>? day,
    Expression<int>? labelId,
    Expression<int>? severity,
    Expression<int>? durationMinutes,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (day != null) 'day': day,
      if (labelId != null) 'label_id': labelId,
      if (severity != null) 'severity': severity,
      if (durationMinutes != null) 'duration_minutes': durationMinutes,
      if (rowid != null) 'rowid': rowid,
    });
  }

  DayLabelsCompanion copyWith({
    Value<Day>? day,
    Value<int>? labelId,
    Value<int?>? severity,
    Value<int?>? durationMinutes,
    Value<int>? rowid,
  }) {
    return DayLabelsCompanion(
      day: day ?? this.day,
      labelId: labelId ?? this.labelId,
      severity: severity ?? this.severity,
      durationMinutes: durationMinutes ?? this.durationMinutes,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (day.present) {
      map['day'] = Variable<String>(
        $DayLabelsTable.$converterday.toSql(day.value),
      );
    }
    if (labelId.present) {
      map['label_id'] = Variable<int>(labelId.value);
    }
    if (severity.present) {
      map['severity'] = Variable<int>(severity.value);
    }
    if (durationMinutes.present) {
      map['duration_minutes'] = Variable<int>(durationMinutes.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('DayLabelsCompanion(')
          ..write('day: $day, ')
          ..write('labelId: $labelId, ')
          ..write('severity: $severity, ')
          ..write('durationMinutes: $durationMinutes, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $MedicationsTable extends Medications
    with TableInfo<$MedicationsTable, Medication> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $MedicationsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _doseMeta = const VerificationMeta('dose');
  @override
  late final GeneratedColumn<String> dose = GeneratedColumn<String>(
    'dose',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  late final GeneratedColumnWithTypeConverter<MedicationKind, String> kind =
      GeneratedColumn<String>(
        'kind',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<MedicationKind>($MedicationsTable.$converterkind);
  static const VerificationMeta _enabledMeta = const VerificationMeta(
    'enabled',
  );
  @override
  late final GeneratedColumn<bool> enabled = GeneratedColumn<bool>(
    'enabled',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("enabled" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  @override
  List<GeneratedColumn> get $columns => [id, name, dose, kind, enabled];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'medications';
  @override
  VerificationContext validateIntegrity(
    Insertable<Medication> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('dose')) {
      context.handle(
        _doseMeta,
        dose.isAcceptableOrUnknown(data['dose']!, _doseMeta),
      );
    }
    if (data.containsKey('enabled')) {
      context.handle(
        _enabledMeta,
        enabled.isAcceptableOrUnknown(data['enabled']!, _enabledMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Medication map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Medication(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      dose: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}dose'],
      ),
      kind: $MedicationsTable.$converterkind.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}kind'],
        )!,
      ),
      enabled: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}enabled'],
      )!,
    );
  }

  @override
  $MedicationsTable createAlias(String alias) {
    return $MedicationsTable(attachedDatabase, alias);
  }

  static JsonTypeConverter2<MedicationKind, String, String> $converterkind =
      const EnumNameConverter<MedicationKind>(MedicationKind.values);
  @override
  bool get isStrict => true;
}

class MedicationsCompanion extends UpdateCompanion<Medication> {
  final Value<int> id;
  final Value<String> name;
  final Value<String?> dose;
  final Value<MedicationKind> kind;
  final Value<bool> enabled;
  const MedicationsCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.dose = const Value.absent(),
    this.kind = const Value.absent(),
    this.enabled = const Value.absent(),
  });
  MedicationsCompanion.insert({
    this.id = const Value.absent(),
    required String name,
    this.dose = const Value.absent(),
    required MedicationKind kind,
    this.enabled = const Value.absent(),
  }) : name = Value(name),
       kind = Value(kind);
  static Insertable<Medication> custom({
    Expression<int>? id,
    Expression<String>? name,
    Expression<String>? dose,
    Expression<String>? kind,
    Expression<bool>? enabled,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (dose != null) 'dose': dose,
      if (kind != null) 'kind': kind,
      if (enabled != null) 'enabled': enabled,
    });
  }

  MedicationsCompanion copyWith({
    Value<int>? id,
    Value<String>? name,
    Value<String?>? dose,
    Value<MedicationKind>? kind,
    Value<bool>? enabled,
  }) {
    return MedicationsCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      dose: dose ?? this.dose,
      kind: kind ?? this.kind,
      enabled: enabled ?? this.enabled,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (dose.present) {
      map['dose'] = Variable<String>(dose.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(
        $MedicationsTable.$converterkind.toSql(kind.value),
      );
    }
    if (enabled.present) {
      map['enabled'] = Variable<bool>(enabled.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('MedicationsCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('dose: $dose, ')
          ..write('kind: $kind, ')
          ..write('enabled: $enabled')
          ..write(')'))
        .toString();
  }
}

class $MedicationLogsTable extends MedicationLogs
    with TableInfo<$MedicationLogsTable, MedicationLog> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $MedicationLogsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  @override
  late final GeneratedColumnWithTypeConverter<Day, String> day =
      GeneratedColumn<String>(
        'day',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<Day>($MedicationLogsTable.$converterday);
  static const VerificationMeta _medicationIdMeta = const VerificationMeta(
    'medicationId',
  );
  @override
  late final GeneratedColumn<int> medicationId = GeneratedColumn<int>(
    'medication_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES medications (id)',
    ),
  );
  static const VerificationMeta _minuteOfDayMeta = const VerificationMeta(
    'minuteOfDay',
  );
  @override
  late final GeneratedColumn<int> minuteOfDay = GeneratedColumn<int>(
    'minute_of_day',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [id, day, medicationId, minuteOfDay];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'medication_logs';
  @override
  VerificationContext validateIntegrity(
    Insertable<MedicationLog> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('medication_id')) {
      context.handle(
        _medicationIdMeta,
        medicationId.isAcceptableOrUnknown(
          data['medication_id']!,
          _medicationIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_medicationIdMeta);
    }
    if (data.containsKey('minute_of_day')) {
      context.handle(
        _minuteOfDayMeta,
        minuteOfDay.isAcceptableOrUnknown(
          data['minute_of_day']!,
          _minuteOfDayMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  MedicationLog map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return MedicationLog(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      day: $MedicationLogsTable.$converterday.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}day'],
        )!,
      ),
      medicationId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}medication_id'],
      )!,
      minuteOfDay: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}minute_of_day'],
      ),
    );
  }

  @override
  $MedicationLogsTable createAlias(String alias) {
    return $MedicationLogsTable(attachedDatabase, alias);
  }

  static TypeConverter<Day, String> $converterday = const DayConverter();
  @override
  bool get isStrict => true;
}

class MedicationLogsCompanion extends UpdateCompanion<MedicationLog> {
  final Value<int> id;
  final Value<Day> day;
  final Value<int> medicationId;
  final Value<int?> minuteOfDay;
  const MedicationLogsCompanion({
    this.id = const Value.absent(),
    this.day = const Value.absent(),
    this.medicationId = const Value.absent(),
    this.minuteOfDay = const Value.absent(),
  });
  MedicationLogsCompanion.insert({
    this.id = const Value.absent(),
    required Day day,
    required int medicationId,
    this.minuteOfDay = const Value.absent(),
  }) : day = Value(day),
       medicationId = Value(medicationId);
  static Insertable<MedicationLog> custom({
    Expression<int>? id,
    Expression<String>? day,
    Expression<int>? medicationId,
    Expression<int>? minuteOfDay,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (day != null) 'day': day,
      if (medicationId != null) 'medication_id': medicationId,
      if (minuteOfDay != null) 'minute_of_day': minuteOfDay,
    });
  }

  MedicationLogsCompanion copyWith({
    Value<int>? id,
    Value<Day>? day,
    Value<int>? medicationId,
    Value<int?>? minuteOfDay,
  }) {
    return MedicationLogsCompanion(
      id: id ?? this.id,
      day: day ?? this.day,
      medicationId: medicationId ?? this.medicationId,
      minuteOfDay: minuteOfDay ?? this.minuteOfDay,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (day.present) {
      map['day'] = Variable<String>(
        $MedicationLogsTable.$converterday.toSql(day.value),
      );
    }
    if (medicationId.present) {
      map['medication_id'] = Variable<int>(medicationId.value);
    }
    if (minuteOfDay.present) {
      map['minute_of_day'] = Variable<int>(minuteOfDay.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('MedicationLogsCompanion(')
          ..write('id: $id, ')
          ..write('day: $day, ')
          ..write('medicationId: $medicationId, ')
          ..write('minuteOfDay: $minuteOfDay')
          ..write(')'))
        .toString();
  }
}

class $PeriodEntriesTable extends PeriodEntries
    with TableInfo<$PeriodEntriesTable, PeriodEntry> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PeriodEntriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  @override
  late final GeneratedColumnWithTypeConverter<Day, String> start =
      GeneratedColumn<String>(
        'start',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<Day>($PeriodEntriesTable.$converterstart);
  @override
  late final GeneratedColumnWithTypeConverter<Day, String> end =
      GeneratedColumn<String>(
        'end',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<Day>($PeriodEntriesTable.$converterend);
  @override
  List<GeneratedColumn> get $columns => [id, start, end];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'period_entries';
  @override
  VerificationContext validateIntegrity(
    Insertable<PeriodEntry> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  PeriodEntry map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PeriodEntry(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      start: $PeriodEntriesTable.$converterstart.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}start'],
        )!,
      ),
      end: $PeriodEntriesTable.$converterend.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}end'],
        )!,
      ),
    );
  }

  @override
  $PeriodEntriesTable createAlias(String alias) {
    return $PeriodEntriesTable(attachedDatabase, alias);
  }

  static TypeConverter<Day, String> $converterstart = const DayConverter();
  static TypeConverter<Day, String> $converterend = const DayConverter();
  @override
  bool get isStrict => true;
}

class PeriodEntriesCompanion extends UpdateCompanion<PeriodEntry> {
  final Value<int> id;
  final Value<Day> start;
  final Value<Day> end;
  const PeriodEntriesCompanion({
    this.id = const Value.absent(),
    this.start = const Value.absent(),
    this.end = const Value.absent(),
  });
  PeriodEntriesCompanion.insert({
    this.id = const Value.absent(),
    required Day start,
    required Day end,
  }) : start = Value(start),
       end = Value(end);
  static Insertable<PeriodEntry> custom({
    Expression<int>? id,
    Expression<String>? start,
    Expression<String>? end,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (start != null) 'start': start,
      if (end != null) 'end': end,
    });
  }

  PeriodEntriesCompanion copyWith({
    Value<int>? id,
    Value<Day>? start,
    Value<Day>? end,
  }) {
    return PeriodEntriesCompanion(
      id: id ?? this.id,
      start: start ?? this.start,
      end: end ?? this.end,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (start.present) {
      map['start'] = Variable<String>(
        $PeriodEntriesTable.$converterstart.toSql(start.value),
      );
    }
    if (end.present) {
      map['end'] = Variable<String>(
        $PeriodEntriesTable.$converterend.toSql(end.value),
      );
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PeriodEntriesCompanion(')
          ..write('id: $id, ')
          ..write('start: $start, ')
          ..write('end: $end')
          ..write(')'))
        .toString();
  }
}

class $PeriodDaysTable extends PeriodDays
    with TableInfo<$PeriodDaysTable, PeriodDay> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PeriodDaysTable(this.attachedDatabase, [this._alias]);
  @override
  late final GeneratedColumnWithTypeConverter<Day, String> day =
      GeneratedColumn<String>(
        'day',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<Day>($PeriodDaysTable.$converterday);
  static const VerificationMeta _entryMeta = const VerificationMeta('entry');
  @override
  late final GeneratedColumn<int> entry = GeneratedColumn<int>(
    'entry',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES period_entries (id) ON DELETE CASCADE',
    ),
  );
  @override
  List<GeneratedColumn> get $columns => [day, entry];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'period_days';
  @override
  VerificationContext validateIntegrity(
    Insertable<PeriodDay> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('entry')) {
      context.handle(
        _entryMeta,
        entry.isAcceptableOrUnknown(data['entry']!, _entryMeta),
      );
    } else if (isInserting) {
      context.missing(_entryMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {day};
  @override
  PeriodDay map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PeriodDay(
      day: $PeriodDaysTable.$converterday.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}day'],
        )!,
      ),
      entry: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}entry'],
      )!,
    );
  }

  @override
  $PeriodDaysTable createAlias(String alias) {
    return $PeriodDaysTable(attachedDatabase, alias);
  }

  static TypeConverter<Day, String> $converterday = const DayConverter();
  @override
  bool get isStrict => true;
}

class PeriodDaysCompanion extends UpdateCompanion<PeriodDay> {
  final Value<Day> day;
  final Value<int> entry;
  final Value<int> rowid;
  const PeriodDaysCompanion({
    this.day = const Value.absent(),
    this.entry = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PeriodDaysCompanion.insert({
    required Day day,
    required int entry,
    this.rowid = const Value.absent(),
  }) : day = Value(day),
       entry = Value(entry);
  static Insertable<PeriodDay> custom({
    Expression<String>? day,
    Expression<int>? entry,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (day != null) 'day': day,
      if (entry != null) 'entry': entry,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PeriodDaysCompanion copyWith({
    Value<Day>? day,
    Value<int>? entry,
    Value<int>? rowid,
  }) {
    return PeriodDaysCompanion(
      day: day ?? this.day,
      entry: entry ?? this.entry,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (day.present) {
      map['day'] = Variable<String>(
        $PeriodDaysTable.$converterday.toSql(day.value),
      );
    }
    if (entry.present) {
      map['entry'] = Variable<int>(entry.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PeriodDaysCompanion(')
          ..write('day: $day, ')
          ..write('entry: $entry, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PeriodsTable extends Periods with TableInfo<$PeriodsTable, Period> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PeriodsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  @override
  late final GeneratedColumnWithTypeConverter<Day, String> start =
      GeneratedColumn<String>(
        'start',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<Day>($PeriodsTable.$converterstart);
  @override
  late final GeneratedColumnWithTypeConverter<Day, String> end =
      GeneratedColumn<String>(
        'end',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<Day>($PeriodsTable.$converterend);
  static const VerificationMeta _excludedFromPredictionMeta =
      const VerificationMeta('excludedFromPrediction');
  @override
  late final GeneratedColumn<bool> excludedFromPrediction =
      GeneratedColumn<bool>(
        'excluded_from_prediction',
        aliasedName,
        false,
        type: DriftSqlType.bool,
        requiredDuringInsert: false,
        defaultConstraints: GeneratedColumn.constraintIsAlways(
          'CHECK ("excluded_from_prediction" IN (0, 1))',
        ),
        defaultValue: const Constant(false),
      );
  static const VerificationMeta _noteMeta = const VerificationMeta('note');
  @override
  late final GeneratedColumn<String> note = GeneratedColumn<String>(
    'note',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    start,
    end,
    excludedFromPrediction,
    note,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'periods';
  @override
  VerificationContext validateIntegrity(
    Insertable<Period> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('excluded_from_prediction')) {
      context.handle(
        _excludedFromPredictionMeta,
        excludedFromPrediction.isAcceptableOrUnknown(
          data['excluded_from_prediction']!,
          _excludedFromPredictionMeta,
        ),
      );
    }
    if (data.containsKey('note')) {
      context.handle(
        _noteMeta,
        note.isAcceptableOrUnknown(data['note']!, _noteMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Period map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Period(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      start: $PeriodsTable.$converterstart.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}start'],
        )!,
      ),
      end: $PeriodsTable.$converterend.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}end'],
        )!,
      ),
      excludedFromPrediction: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}excluded_from_prediction'],
      )!,
      note: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}note'],
      ),
    );
  }

  @override
  $PeriodsTable createAlias(String alias) {
    return $PeriodsTable(attachedDatabase, alias);
  }

  static TypeConverter<Day, String> $converterstart = const DayConverter();
  static TypeConverter<Day, String> $converterend = const DayConverter();
  @override
  bool get isStrict => true;
}

class PeriodsCompanion extends UpdateCompanion<Period> {
  final Value<int> id;
  final Value<Day> start;
  final Value<Day> end;
  final Value<bool> excludedFromPrediction;
  final Value<String?> note;
  const PeriodsCompanion({
    this.id = const Value.absent(),
    this.start = const Value.absent(),
    this.end = const Value.absent(),
    this.excludedFromPrediction = const Value.absent(),
    this.note = const Value.absent(),
  });
  PeriodsCompanion.insert({
    this.id = const Value.absent(),
    required Day start,
    required Day end,
    this.excludedFromPrediction = const Value.absent(),
    this.note = const Value.absent(),
  }) : start = Value(start),
       end = Value(end);
  static Insertable<Period> custom({
    Expression<int>? id,
    Expression<String>? start,
    Expression<String>? end,
    Expression<bool>? excludedFromPrediction,
    Expression<String>? note,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (start != null) 'start': start,
      if (end != null) 'end': end,
      if (excludedFromPrediction != null)
        'excluded_from_prediction': excludedFromPrediction,
      if (note != null) 'note': note,
    });
  }

  PeriodsCompanion copyWith({
    Value<int>? id,
    Value<Day>? start,
    Value<Day>? end,
    Value<bool>? excludedFromPrediction,
    Value<String?>? note,
  }) {
    return PeriodsCompanion(
      id: id ?? this.id,
      start: start ?? this.start,
      end: end ?? this.end,
      excludedFromPrediction:
          excludedFromPrediction ?? this.excludedFromPrediction,
      note: note ?? this.note,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (start.present) {
      map['start'] = Variable<String>(
        $PeriodsTable.$converterstart.toSql(start.value),
      );
    }
    if (end.present) {
      map['end'] = Variable<String>(
        $PeriodsTable.$converterend.toSql(end.value),
      );
    }
    if (excludedFromPrediction.present) {
      map['excluded_from_prediction'] = Variable<bool>(
        excludedFromPrediction.value,
      );
    }
    if (note.present) {
      map['note'] = Variable<String>(note.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PeriodsCompanion(')
          ..write('id: $id, ')
          ..write('start: $start, ')
          ..write('end: $end, ')
          ..write('excludedFromPrediction: $excludedFromPrediction, ')
          ..write('note: $note')
          ..write(')'))
        .toString();
  }
}

class $LongCycleAnswersTable extends LongCycleAnswers
    with TableInfo<$LongCycleAnswersTable, LongCycleAnswerRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LongCycleAnswersTable(this.attachedDatabase, [this._alias]);
  @override
  late final GeneratedColumnWithTypeConverter<Day, String> start =
      GeneratedColumn<String>(
        'start',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<Day>($LongCycleAnswersTable.$converterstart);
  @override
  late final GeneratedColumnWithTypeConverter<Day, String> nextStart =
      GeneratedColumn<String>(
        'next_start',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<Day>($LongCycleAnswersTable.$converternextStart);
  @override
  late final GeneratedColumnWithTypeConverter<LongCycleAnswer, String> answer =
      GeneratedColumn<String>(
        'answer',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<LongCycleAnswer>($LongCycleAnswersTable.$converteranswer);
  @override
  List<GeneratedColumn> get $columns => [start, nextStart, answer];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'long_cycle_answers';
  @override
  Set<GeneratedColumn> get $primaryKey => {start};
  @override
  LongCycleAnswerRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LongCycleAnswerRow(
      start: $LongCycleAnswersTable.$converterstart.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}start'],
        )!,
      ),
      nextStart: $LongCycleAnswersTable.$converternextStart.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}next_start'],
        )!,
      ),
      answer: $LongCycleAnswersTable.$converteranswer.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}answer'],
        )!,
      ),
    );
  }

  @override
  $LongCycleAnswersTable createAlias(String alias) {
    return $LongCycleAnswersTable(attachedDatabase, alias);
  }

  static TypeConverter<Day, String> $converterstart = const DayConverter();
  static TypeConverter<Day, String> $converternextStart = const DayConverter();
  static JsonTypeConverter2<LongCycleAnswer, String, String> $converteranswer =
      const EnumNameConverter<LongCycleAnswer>(LongCycleAnswer.values);
  @override
  bool get isStrict => true;
}

class LongCycleAnswersCompanion extends UpdateCompanion<LongCycleAnswerRow> {
  final Value<Day> start;
  final Value<Day> nextStart;
  final Value<LongCycleAnswer> answer;
  final Value<int> rowid;
  const LongCycleAnswersCompanion({
    this.start = const Value.absent(),
    this.nextStart = const Value.absent(),
    this.answer = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LongCycleAnswersCompanion.insert({
    required Day start,
    required Day nextStart,
    required LongCycleAnswer answer,
    this.rowid = const Value.absent(),
  }) : start = Value(start),
       nextStart = Value(nextStart),
       answer = Value(answer);
  static Insertable<LongCycleAnswerRow> custom({
    Expression<String>? start,
    Expression<String>? nextStart,
    Expression<String>? answer,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (start != null) 'start': start,
      if (nextStart != null) 'next_start': nextStart,
      if (answer != null) 'answer': answer,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LongCycleAnswersCompanion copyWith({
    Value<Day>? start,
    Value<Day>? nextStart,
    Value<LongCycleAnswer>? answer,
    Value<int>? rowid,
  }) {
    return LongCycleAnswersCompanion(
      start: start ?? this.start,
      nextStart: nextStart ?? this.nextStart,
      answer: answer ?? this.answer,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (start.present) {
      map['start'] = Variable<String>(
        $LongCycleAnswersTable.$converterstart.toSql(start.value),
      );
    }
    if (nextStart.present) {
      map['next_start'] = Variable<String>(
        $LongCycleAnswersTable.$converternextStart.toSql(nextStart.value),
      );
    }
    if (answer.present) {
      map['answer'] = Variable<String>(
        $LongCycleAnswersTable.$converteranswer.toSql(answer.value),
      );
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LongCycleAnswersCompanion(')
          ..write('start: $start, ')
          ..write('nextStart: $nextStart, ')
          ..write('answer: $answer, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SettingsTable extends Settings with TableInfo<$SettingsTable, Setting> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SettingsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _keyMeta = const VerificationMeta('key');
  @override
  late final GeneratedColumn<String> key = GeneratedColumn<String>(
    'key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _valueMeta = const VerificationMeta('value');
  @override
  late final GeneratedColumn<String> value = GeneratedColumn<String>(
    'value',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [key, value];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'settings';
  @override
  VerificationContext validateIntegrity(
    Insertable<Setting> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('key')) {
      context.handle(
        _keyMeta,
        key.isAcceptableOrUnknown(data['key']!, _keyMeta),
      );
    } else if (isInserting) {
      context.missing(_keyMeta);
    }
    if (data.containsKey('value')) {
      context.handle(
        _valueMeta,
        value.isAcceptableOrUnknown(data['value']!, _valueMeta),
      );
    } else if (isInserting) {
      context.missing(_valueMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {key};
  @override
  Setting map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Setting(
      key: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}key'],
      )!,
      value: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}value'],
      )!,
    );
  }

  @override
  $SettingsTable createAlias(String alias) {
    return $SettingsTable(attachedDatabase, alias);
  }

  @override
  bool get isStrict => true;
}

class SettingsCompanion extends UpdateCompanion<Setting> {
  final Value<String> key;
  final Value<String> value;
  final Value<int> rowid;
  const SettingsCompanion({
    this.key = const Value.absent(),
    this.value = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SettingsCompanion.insert({
    required String key,
    required String value,
    this.rowid = const Value.absent(),
  }) : key = Value(key),
       value = Value(value);
  static Insertable<Setting> custom({
    Expression<String>? key,
    Expression<String>? value,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (key != null) 'key': key,
      if (value != null) 'value': value,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SettingsCompanion copyWith({
    Value<String>? key,
    Value<String>? value,
    Value<int>? rowid,
  }) {
    return SettingsCompanion(
      key: key ?? this.key,
      value: value ?? this.value,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (key.present) {
      map['key'] = Variable<String>(key.value);
    }
    if (value.present) {
      map['value'] = Variable<String>(value.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SettingsCompanion(')
          ..write('key: $key, ')
          ..write('value: $value, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$RegulaDatabase extends GeneratedDatabase {
  _$RegulaDatabase(QueryExecutor e) : super(e);
  $RegulaDatabaseManager get managers => $RegulaDatabaseManager(this);
  late final DayEdits dayEdits = DayEdits(this);
  late final $DayLogsTable dayLogs = $DayLogsTable(this);
  late final Trigger dayLogsInsertEdits = Trigger(
    'CREATE TRIGGER day_logs_insert_edits AFTER INSERT ON day_logs BEGIN INSERT INTO day_edits (day, edited_at) VALUES (NEW.day, unixepoch()) ON CONFLICT (day) DO UPDATE SET edited_at = excluded.edited_at; END',
    'day_logs_insert_edits',
  );
  late final $LabelsTable labels = $LabelsTable(this);
  late final $DayLabelsTable dayLabels = $DayLabelsTable(this);
  late final $MedicationsTable medications = $MedicationsTable(this);
  late final $MedicationLogsTable medicationLogs = $MedicationLogsTable(this);
  late final $PeriodEntriesTable periodEntries = $PeriodEntriesTable(this);
  late final $PeriodDaysTable periodDays = $PeriodDaysTable(this);
  late final Trigger dayLogsUpdateEdits = Trigger(
    'CREATE TRIGGER day_logs_update_edits AFTER UPDATE ON day_logs BEGIN INSERT INTO day_edits (day, edited_at) VALUES (NEW.day, unixepoch()) ON CONFLICT (day) DO UPDATE SET edited_at = excluded.edited_at; UPDATE day_edits SET edited_at = unixepoch() WHERE day = OLD.day; DELETE FROM day_edits WHERE day = OLD.day AND NOT EXISTS (SELECT 1 FROM day_logs WHERE day = OLD.day) AND NOT EXISTS (SELECT 1 FROM day_labels WHERE day = OLD.day) AND NOT EXISTS (SELECT 1 FROM medication_logs WHERE day = OLD.day) AND NOT EXISTS (SELECT 1 FROM period_days WHERE day = OLD.day); END',
    'day_logs_update_edits',
  );
  late final Trigger dayLogsDeleteEdits = Trigger(
    'CREATE TRIGGER day_logs_delete_edits AFTER DELETE ON day_logs BEGIN UPDATE day_edits SET edited_at = unixepoch() WHERE day = OLD.day; DELETE FROM day_edits WHERE day = OLD.day AND NOT EXISTS (SELECT 1 FROM day_logs WHERE day = OLD.day) AND NOT EXISTS (SELECT 1 FROM day_labels WHERE day = OLD.day) AND NOT EXISTS (SELECT 1 FROM medication_logs WHERE day = OLD.day) AND NOT EXISTS (SELECT 1 FROM period_days WHERE day = OLD.day); END',
    'day_logs_delete_edits',
  );
  late final Trigger dayLabelsInsertEdits = Trigger(
    'CREATE TRIGGER day_labels_insert_edits AFTER INSERT ON day_labels BEGIN INSERT INTO day_edits (day, edited_at) VALUES (NEW.day, unixepoch()) ON CONFLICT (day) DO UPDATE SET edited_at = excluded.edited_at; END',
    'day_labels_insert_edits',
  );
  late final Trigger dayLabelsUpdateEdits = Trigger(
    'CREATE TRIGGER day_labels_update_edits AFTER UPDATE ON day_labels BEGIN INSERT INTO day_edits (day, edited_at) VALUES (NEW.day, unixepoch()) ON CONFLICT (day) DO UPDATE SET edited_at = excluded.edited_at; UPDATE day_edits SET edited_at = unixepoch() WHERE day = OLD.day; DELETE FROM day_edits WHERE day = OLD.day AND NOT EXISTS (SELECT 1 FROM day_logs WHERE day = OLD.day) AND NOT EXISTS (SELECT 1 FROM day_labels WHERE day = OLD.day) AND NOT EXISTS (SELECT 1 FROM medication_logs WHERE day = OLD.day) AND NOT EXISTS (SELECT 1 FROM period_days WHERE day = OLD.day); END',
    'day_labels_update_edits',
  );
  late final Trigger dayLabelsDeleteEdits = Trigger(
    'CREATE TRIGGER day_labels_delete_edits AFTER DELETE ON day_labels BEGIN UPDATE day_edits SET edited_at = unixepoch() WHERE day = OLD.day; DELETE FROM day_edits WHERE day = OLD.day AND NOT EXISTS (SELECT 1 FROM day_logs WHERE day = OLD.day) AND NOT EXISTS (SELECT 1 FROM day_labels WHERE day = OLD.day) AND NOT EXISTS (SELECT 1 FROM medication_logs WHERE day = OLD.day) AND NOT EXISTS (SELECT 1 FROM period_days WHERE day = OLD.day); END',
    'day_labels_delete_edits',
  );
  late final Trigger medicationLogsInsertEdits = Trigger(
    'CREATE TRIGGER medication_logs_insert_edits AFTER INSERT ON medication_logs BEGIN INSERT INTO day_edits (day, edited_at) VALUES (NEW.day, unixepoch()) ON CONFLICT (day) DO UPDATE SET edited_at = excluded.edited_at; END',
    'medication_logs_insert_edits',
  );
  late final Trigger medicationLogsUpdateEdits = Trigger(
    'CREATE TRIGGER medication_logs_update_edits AFTER UPDATE ON medication_logs BEGIN INSERT INTO day_edits (day, edited_at) VALUES (NEW.day, unixepoch()) ON CONFLICT (day) DO UPDATE SET edited_at = excluded.edited_at; UPDATE day_edits SET edited_at = unixepoch() WHERE day = OLD.day; DELETE FROM day_edits WHERE day = OLD.day AND NOT EXISTS (SELECT 1 FROM day_logs WHERE day = OLD.day) AND NOT EXISTS (SELECT 1 FROM day_labels WHERE day = OLD.day) AND NOT EXISTS (SELECT 1 FROM medication_logs WHERE day = OLD.day) AND NOT EXISTS (SELECT 1 FROM period_days WHERE day = OLD.day); END',
    'medication_logs_update_edits',
  );
  late final Trigger medicationLogsDeleteEdits = Trigger(
    'CREATE TRIGGER medication_logs_delete_edits AFTER DELETE ON medication_logs BEGIN UPDATE day_edits SET edited_at = unixepoch() WHERE day = OLD.day; DELETE FROM day_edits WHERE day = OLD.day AND NOT EXISTS (SELECT 1 FROM day_logs WHERE day = OLD.day) AND NOT EXISTS (SELECT 1 FROM day_labels WHERE day = OLD.day) AND NOT EXISTS (SELECT 1 FROM medication_logs WHERE day = OLD.day) AND NOT EXISTS (SELECT 1 FROM period_days WHERE day = OLD.day); END',
    'medication_logs_delete_edits',
  );
  late final Trigger periodDaysInsertEdits = Trigger(
    'CREATE TRIGGER period_days_insert_edits AFTER INSERT ON period_days BEGIN INSERT INTO day_edits (day, edited_at) VALUES (NEW.day, unixepoch()) ON CONFLICT (day) DO UPDATE SET edited_at = excluded.edited_at; END',
    'period_days_insert_edits',
  );
  late final Trigger periodDaysUpdateEdits = Trigger(
    'CREATE TRIGGER period_days_update_edits AFTER UPDATE ON period_days BEGIN INSERT INTO day_edits (day, edited_at) VALUES (NEW.day, unixepoch()) ON CONFLICT (day) DO UPDATE SET edited_at = excluded.edited_at; UPDATE day_edits SET edited_at = unixepoch() WHERE day = OLD.day; DELETE FROM day_edits WHERE day = OLD.day AND NOT EXISTS (SELECT 1 FROM day_logs WHERE day = OLD.day) AND NOT EXISTS (SELECT 1 FROM day_labels WHERE day = OLD.day) AND NOT EXISTS (SELECT 1 FROM medication_logs WHERE day = OLD.day) AND NOT EXISTS (SELECT 1 FROM period_days WHERE day = OLD.day); END',
    'period_days_update_edits',
  );
  late final Trigger periodDaysDeleteEdits = Trigger(
    'CREATE TRIGGER period_days_delete_edits AFTER DELETE ON period_days BEGIN UPDATE day_edits SET edited_at = unixepoch() WHERE day = OLD.day; DELETE FROM day_edits WHERE day = OLD.day AND NOT EXISTS (SELECT 1 FROM day_logs WHERE day = OLD.day) AND NOT EXISTS (SELECT 1 FROM day_labels WHERE day = OLD.day) AND NOT EXISTS (SELECT 1 FROM medication_logs WHERE day = OLD.day) AND NOT EXISTS (SELECT 1 FROM period_days WHERE day = OLD.day); END',
    'period_days_delete_edits',
  );
  late final $PeriodsTable periods = $PeriodsTable(this);
  late final $LongCycleAnswersTable longCycleAnswers = $LongCycleAnswersTable(
    this,
  );
  late final $SettingsTable settings = $SettingsTable(this);
  late final Index periodsStart = Index(
    'periods_start',
    'CREATE INDEX periods_start ON periods (start)',
  );
  late final Index medicationLogsDay = Index(
    'medication_logs_day',
    'CREATE INDEX medication_logs_day ON medication_logs (day)',
  );
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    dayEdits,
    dayLogs,
    dayLogsInsertEdits,
    labels,
    dayLabels,
    medications,
    medicationLogs,
    periodEntries,
    periodDays,
    dayLogsUpdateEdits,
    dayLogsDeleteEdits,
    dayLabelsInsertEdits,
    dayLabelsUpdateEdits,
    dayLabelsDeleteEdits,
    medicationLogsInsertEdits,
    medicationLogsUpdateEdits,
    medicationLogsDeleteEdits,
    periodDaysInsertEdits,
    periodDaysUpdateEdits,
    periodDaysDeleteEdits,
    periods,
    longCycleAnswers,
    settings,
    periodsStart,
    medicationLogsDay,
  ];
  @override
  StreamQueryUpdateRules get streamUpdateRules => const StreamQueryUpdateRules([
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'day_logs',
        limitUpdateKind: UpdateKind.insert,
      ),
      result: [TableUpdate('day_edits', kind: UpdateKind.insert)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'period_entries',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('period_days', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'day_logs',
        limitUpdateKind: UpdateKind.update,
      ),
      result: [
        TableUpdate('day_edits', kind: UpdateKind.insert),
        TableUpdate('day_edits', kind: UpdateKind.update),
        TableUpdate('day_edits', kind: UpdateKind.delete),
      ],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'day_logs',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [
        TableUpdate('day_edits', kind: UpdateKind.update),
        TableUpdate('day_edits', kind: UpdateKind.delete),
      ],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'day_labels',
        limitUpdateKind: UpdateKind.insert,
      ),
      result: [TableUpdate('day_edits', kind: UpdateKind.insert)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'day_labels',
        limitUpdateKind: UpdateKind.update,
      ),
      result: [
        TableUpdate('day_edits', kind: UpdateKind.insert),
        TableUpdate('day_edits', kind: UpdateKind.update),
        TableUpdate('day_edits', kind: UpdateKind.delete),
      ],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'day_labels',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [
        TableUpdate('day_edits', kind: UpdateKind.update),
        TableUpdate('day_edits', kind: UpdateKind.delete),
      ],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'medication_logs',
        limitUpdateKind: UpdateKind.insert,
      ),
      result: [TableUpdate('day_edits', kind: UpdateKind.insert)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'medication_logs',
        limitUpdateKind: UpdateKind.update,
      ),
      result: [
        TableUpdate('day_edits', kind: UpdateKind.insert),
        TableUpdate('day_edits', kind: UpdateKind.update),
        TableUpdate('day_edits', kind: UpdateKind.delete),
      ],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'medication_logs',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [
        TableUpdate('day_edits', kind: UpdateKind.update),
        TableUpdate('day_edits', kind: UpdateKind.delete),
      ],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'period_days',
        limitUpdateKind: UpdateKind.insert,
      ),
      result: [TableUpdate('day_edits', kind: UpdateKind.insert)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'period_days',
        limitUpdateKind: UpdateKind.update,
      ),
      result: [
        TableUpdate('day_edits', kind: UpdateKind.insert),
        TableUpdate('day_edits', kind: UpdateKind.update),
        TableUpdate('day_edits', kind: UpdateKind.delete),
      ],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'period_days',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [
        TableUpdate('day_edits', kind: UpdateKind.update),
        TableUpdate('day_edits', kind: UpdateKind.delete),
      ],
    ),
  ]);
}

typedef $DayEditsCreateCompanionBuilder = DayEditsCompanion Function({
  required String day,
  required int editedAt,
  Value<int> rowid,
});
typedef $DayEditsUpdateCompanionBuilder = DayEditsCompanion Function({
  Value<String> day,
  Value<int> editedAt,
  Value<int> rowid,
});

class $DayEditsFilterComposer extends Composer<_$RegulaDatabase, DayEdits> {
  $DayEditsFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get day => $composableBuilder(
    column: $table.day,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get editedAt => $composableBuilder(
    column: $table.editedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $DayEditsOrderingComposer extends Composer<_$RegulaDatabase, DayEdits> {
  $DayEditsOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get day => $composableBuilder(
    column: $table.day,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get editedAt => $composableBuilder(
    column: $table.editedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $DayEditsAnnotationComposer extends Composer<_$RegulaDatabase, DayEdits> {
  $DayEditsAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get day =>
      $composableBuilder(column: $table.day, builder: (column) => column);

  GeneratedColumn<int> get editedAt =>
      $composableBuilder(column: $table.editedAt, builder: (column) => column);
}

class $DayEditsTableManager
    extends
        RootTableManager<
          _$RegulaDatabase,
          DayEdits,
          DayEdit,
          $DayEditsFilterComposer,
          $DayEditsOrderingComposer,
          $DayEditsAnnotationComposer,
          $DayEditsCreateCompanionBuilder,
          $DayEditsUpdateCompanionBuilder,
          (DayEdit, BaseReferences<_$RegulaDatabase, DayEdits, DayEdit>),
          DayEdit,
          PrefetchHooks Function()
        > {
  $DayEditsTableManager(_$RegulaDatabase db, DayEdits table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $DayEditsFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $DayEditsOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $DayEditsAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> day = const Value.absent(),
            Value<int> editedAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) => DayEditsCompanion(day: day, editedAt: editedAt, rowid: rowid),
          createCompanionCallback:
              ({
                required String day,
                required int editedAt,
                Value<int> rowid = const Value.absent(),
              }) => DayEditsCompanion.insert(
                day: day,
                editedAt: editedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<DayEdits, DayEdit>(table),
                  BaseReferences<_$RegulaDatabase, DayEdits, DayEdit>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $DayEditsProcessedTableManager =
    ProcessedTableManager<
      _$RegulaDatabase,
      DayEdits,
      DayEdit,
      $DayEditsFilterComposer,
      $DayEditsOrderingComposer,
      $DayEditsAnnotationComposer,
      $DayEditsCreateCompanionBuilder,
      $DayEditsUpdateCompanionBuilder,
      (DayEdit, BaseReferences<_$RegulaDatabase, DayEdits, DayEdit>),
      DayEdit,
      PrefetchHooks Function()
    >;
typedef $$DayLogsTableCreateCompanionBuilder = DayLogsCompanion Function({
  required Day day,
  Value<Bleeding?> bleeding,
  Value<bool> notPeriod,
  Value<int?> pain,
  Value<int?> mood,
  Value<int?> sleepMinutes,
  Value<bool?> noSymptoms,
  Value<String?> note,
  Value<int> rowid,
});
typedef $$DayLogsTableUpdateCompanionBuilder = DayLogsCompanion Function({
  Value<Day> day,
  Value<Bleeding?> bleeding,
  Value<bool> notPeriod,
  Value<int?> pain,
  Value<int?> mood,
  Value<int?> sleepMinutes,
  Value<bool?> noSymptoms,
  Value<String?> note,
  Value<int> rowid,
});

class $$DayLogsTableFilterComposer
    extends Composer<_$RegulaDatabase, $DayLogsTable> {
  $$DayLogsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnWithTypeConverterFilters<Day, Day, String> get day =>
      $composableBuilder(
        column: $table.day,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnWithTypeConverterFilters<Bleeding?, Bleeding, int> get bleeding =>
      $composableBuilder(
        column: $table.bleeding,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnFilters<bool> get notPeriod => $composableBuilder(
    column: $table.notPeriod,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get pain => $composableBuilder(
    column: $table.pain,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get mood => $composableBuilder(
    column: $table.mood,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sleepMinutes => $composableBuilder(
    column: $table.sleepMinutes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get noSymptoms => $composableBuilder(
    column: $table.noSymptoms,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnFilters(column),
  );
}

class $$DayLogsTableOrderingComposer
    extends Composer<_$RegulaDatabase, $DayLogsTable> {
  $$DayLogsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get day => $composableBuilder(
    column: $table.day,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get bleeding => $composableBuilder(
    column: $table.bleeding,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get notPeriod => $composableBuilder(
    column: $table.notPeriod,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get pain => $composableBuilder(
    column: $table.pain,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get mood => $composableBuilder(
    column: $table.mood,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sleepMinutes => $composableBuilder(
    column: $table.sleepMinutes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get noSymptoms => $composableBuilder(
    column: $table.noSymptoms,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$DayLogsTableAnnotationComposer
    extends Composer<_$RegulaDatabase, $DayLogsTable> {
  $$DayLogsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumnWithTypeConverter<Day, String> get day =>
      $composableBuilder(column: $table.day, builder: (column) => column);

  GeneratedColumnWithTypeConverter<Bleeding?, int> get bleeding =>
      $composableBuilder(column: $table.bleeding, builder: (column) => column);

  GeneratedColumn<bool> get notPeriod =>
      $composableBuilder(column: $table.notPeriod, builder: (column) => column);

  GeneratedColumn<int> get pain =>
      $composableBuilder(column: $table.pain, builder: (column) => column);

  GeneratedColumn<int> get mood =>
      $composableBuilder(column: $table.mood, builder: (column) => column);

  GeneratedColumn<int> get sleepMinutes => $composableBuilder(
    column: $table.sleepMinutes,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get noSymptoms => $composableBuilder(
    column: $table.noSymptoms,
    builder: (column) => column,
  );

  GeneratedColumn<String> get note =>
      $composableBuilder(column: $table.note, builder: (column) => column);
}

class $$DayLogsTableTableManager
    extends
        RootTableManager<
          _$RegulaDatabase,
          $DayLogsTable,
          DayLog,
          $$DayLogsTableFilterComposer,
          $$DayLogsTableOrderingComposer,
          $$DayLogsTableAnnotationComposer,
          $$DayLogsTableCreateCompanionBuilder,
          $$DayLogsTableUpdateCompanionBuilder,
          (DayLog, BaseReferences<_$RegulaDatabase, $DayLogsTable, DayLog>),
          DayLog,
          PrefetchHooks Function()
        > {
  $$DayLogsTableTableManager(_$RegulaDatabase db, $DayLogsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$DayLogsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$DayLogsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$DayLogsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<Day> day = const Value.absent(),
                Value<Bleeding?> bleeding = const Value.absent(),
                Value<bool> notPeriod = const Value.absent(),
                Value<int?> pain = const Value.absent(),
                Value<int?> mood = const Value.absent(),
                Value<int?> sleepMinutes = const Value.absent(),
                Value<bool?> noSymptoms = const Value.absent(),
                Value<String?> note = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => DayLogsCompanion(
                day: day,
                bleeding: bleeding,
                notPeriod: notPeriod,
                pain: pain,
                mood: mood,
                sleepMinutes: sleepMinutes,
                noSymptoms: noSymptoms,
                note: note,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required Day day,
                Value<Bleeding?> bleeding = const Value.absent(),
                Value<bool> notPeriod = const Value.absent(),
                Value<int?> pain = const Value.absent(),
                Value<int?> mood = const Value.absent(),
                Value<int?> sleepMinutes = const Value.absent(),
                Value<bool?> noSymptoms = const Value.absent(),
                Value<String?> note = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => DayLogsCompanion.insert(
                day: day,
                bleeding: bleeding,
                notPeriod: notPeriod,
                pain: pain,
                mood: mood,
                sleepMinutes: sleepMinutes,
                noSymptoms: noSymptoms,
                note: note,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$DayLogsTable, DayLog>(table),
                  BaseReferences<_$RegulaDatabase, $DayLogsTable, DayLog>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$DayLogsTableProcessedTableManager =
    ProcessedTableManager<
      _$RegulaDatabase,
      $DayLogsTable,
      DayLog,
      $$DayLogsTableFilterComposer,
      $$DayLogsTableOrderingComposer,
      $$DayLogsTableAnnotationComposer,
      $$DayLogsTableCreateCompanionBuilder,
      $$DayLogsTableUpdateCompanionBuilder,
      (DayLog, BaseReferences<_$RegulaDatabase, $DayLogsTable, DayLog>),
      DayLog,
      PrefetchHooks Function()
    >;
typedef $$LabelsTableCreateCompanionBuilder = LabelsCompanion Function({
  Value<int> id,
  Value<String?> key,
  Value<String?> customName,
  required String group,
  required LabelKind kind,
  Value<bool> enabled,
  required int position,
});
typedef $$LabelsTableUpdateCompanionBuilder = LabelsCompanion Function({
  Value<int> id,
  Value<String?> key,
  Value<String?> customName,
  Value<String> group,
  Value<LabelKind> kind,
  Value<bool> enabled,
  Value<int> position,
});

final class $$LabelsTableReferences
    extends BaseReferences<_$RegulaDatabase, $LabelsTable, Label> {
  $$LabelsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$DayLabelsTable, List<DayLabel>>
  _dayLabelsRefsTable(_$RegulaDatabase db) => MultiTypedResultKey.fromTable(
    db.dayLabels,
    aliasName: 'labels__id__day_labels__label_id',
  );

  $$DayLabelsTableProcessedTableManager get dayLabelsRefs {
    final manager = $$DayLabelsTableTableManager(
      $_db,
      $_db.dayLabels,
    ).filter((f) => f.labelId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_dayLabelsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$LabelsTableFilterComposer
    extends Composer<_$RegulaDatabase, $LabelsTable> {
  $$LabelsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get customName => $composableBuilder(
    column: $table.customName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get group => $composableBuilder(
    column: $table.group,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<LabelKind, LabelKind, String> get kind =>
      $composableBuilder(
        column: $table.kind,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnFilters<bool> get enabled => $composableBuilder(
    column: $table.enabled,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> dayLabelsRefs(
    Expression<bool> Function($$DayLabelsTableFilterComposer f) f,
  ) {
    final $$DayLabelsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.dayLabels,
      getReferencedColumn: (t) => t.labelId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$DayLabelsTableFilterComposer(
            $db: $db,
            $table: $db.dayLabels,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$LabelsTableOrderingComposer
    extends Composer<_$RegulaDatabase, $LabelsTable> {
  $$LabelsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get customName => $composableBuilder(
    column: $table.customName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get group => $composableBuilder(
    column: $table.group,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get enabled => $composableBuilder(
    column: $table.enabled,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LabelsTableAnnotationComposer
    extends Composer<_$RegulaDatabase, $LabelsTable> {
  $$LabelsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<String> get customName => $composableBuilder(
    column: $table.customName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get group =>
      $composableBuilder(column: $table.group, builder: (column) => column);

  GeneratedColumnWithTypeConverter<LabelKind, String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<bool> get enabled =>
      $composableBuilder(column: $table.enabled, builder: (column) => column);

  GeneratedColumn<int> get position =>
      $composableBuilder(column: $table.position, builder: (column) => column);

  Expression<T> dayLabelsRefs<T extends Object>(
    Expression<T> Function($$DayLabelsTableAnnotationComposer a) f,
  ) {
    final $$DayLabelsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.dayLabels,
      getReferencedColumn: (t) => t.labelId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$DayLabelsTableAnnotationComposer(
            $db: $db,
            $table: $db.dayLabels,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$LabelsTableTableManager
    extends
        RootTableManager<
          _$RegulaDatabase,
          $LabelsTable,
          Label,
          $$LabelsTableFilterComposer,
          $$LabelsTableOrderingComposer,
          $$LabelsTableAnnotationComposer,
          $$LabelsTableCreateCompanionBuilder,
          $$LabelsTableUpdateCompanionBuilder,
          (Label, $$LabelsTableReferences),
          Label,
          PrefetchHooks Function({bool dayLabelsRefs})
        > {
  $$LabelsTableTableManager(_$RegulaDatabase db, $LabelsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LabelsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LabelsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LabelsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String?> key = const Value.absent(),
                Value<String?> customName = const Value.absent(),
                Value<String> group = const Value.absent(),
                Value<LabelKind> kind = const Value.absent(),
                Value<bool> enabled = const Value.absent(),
                Value<int> position = const Value.absent(),
              }) => LabelsCompanion(
                id: id,
                key: key,
                customName: customName,
                group: group,
                kind: kind,
                enabled: enabled,
                position: position,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String?> key = const Value.absent(),
                Value<String?> customName = const Value.absent(),
                required String group,
                required LabelKind kind,
                Value<bool> enabled = const Value.absent(),
                required int position,
              }) => LabelsCompanion.insert(
                id: id,
                key: key,
                customName: customName,
                group: group,
                kind: kind,
                enabled: enabled,
                position: position,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$LabelsTable, Label>(table),
                  $$LabelsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({dayLabelsRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [if (dayLabelsRefs) db.dayLabels],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (dayLabelsRefs)
                    await $_getPrefetchedDataByColumns<
                      Label,
                      $LabelsTable,
                      DayLabel,
                      $DayLabelsTable
                    >(
                      currentTable: table,
                      referencedTable: $$LabelsTableReferences
                          ._dayLabelsRefsTable(db),
                      managerFromTypedResult: (p0) =>
                          $$LabelsTableReferences(db, table, p0).dayLabelsRefs,
                      currentColumn: 'id',
                      referencedColumn: 'label_id',
                      typedResults: items,
                    ),
                ];
              },
            );
          },
        ),
      );
}

typedef $$LabelsTableProcessedTableManager =
    ProcessedTableManager<
      _$RegulaDatabase,
      $LabelsTable,
      Label,
      $$LabelsTableFilterComposer,
      $$LabelsTableOrderingComposer,
      $$LabelsTableAnnotationComposer,
      $$LabelsTableCreateCompanionBuilder,
      $$LabelsTableUpdateCompanionBuilder,
      (Label, $$LabelsTableReferences),
      Label,
      PrefetchHooks Function({bool dayLabelsRefs})
    >;
typedef $$DayLabelsTableCreateCompanionBuilder = DayLabelsCompanion Function({
  required Day day,
  required int labelId,
  Value<int?> severity,
  Value<int?> durationMinutes,
  Value<int> rowid,
});
typedef $$DayLabelsTableUpdateCompanionBuilder = DayLabelsCompanion Function({
  Value<Day> day,
  Value<int> labelId,
  Value<int?> severity,
  Value<int?> durationMinutes,
  Value<int> rowid,
});

final class $$DayLabelsTableReferences
    extends BaseReferences<_$RegulaDatabase, $DayLabelsTable, DayLabel> {
  $$DayLabelsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $LabelsTable _labelIdTable(_$RegulaDatabase db) =>
      db.labels.createAlias('day_labels__label_id__labels__id');

  $$LabelsTableProcessedTableManager get labelId {
    final $_column = $_itemColumn<int>('label_id')!;

    final manager = $$LabelsTableTableManager(
      $_db,
      $_db.labels,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_labelIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$DayLabelsTableFilterComposer
    extends Composer<_$RegulaDatabase, $DayLabelsTable> {
  $$DayLabelsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnWithTypeConverterFilters<Day, Day, String> get day =>
      $composableBuilder(
        column: $table.day,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnFilters<int> get severity => $composableBuilder(
    column: $table.severity,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get durationMinutes => $composableBuilder(
    column: $table.durationMinutes,
    builder: (column) => ColumnFilters(column),
  );

  $$LabelsTableFilterComposer get labelId {
    final $$LabelsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.labelId,
      referencedTable: $db.labels,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$LabelsTableFilterComposer(
            $db: $db,
            $table: $db.labels,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$DayLabelsTableOrderingComposer
    extends Composer<_$RegulaDatabase, $DayLabelsTable> {
  $$DayLabelsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get day => $composableBuilder(
    column: $table.day,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get severity => $composableBuilder(
    column: $table.severity,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get durationMinutes => $composableBuilder(
    column: $table.durationMinutes,
    builder: (column) => ColumnOrderings(column),
  );

  $$LabelsTableOrderingComposer get labelId {
    final $$LabelsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.labelId,
      referencedTable: $db.labels,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$LabelsTableOrderingComposer(
            $db: $db,
            $table: $db.labels,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$DayLabelsTableAnnotationComposer
    extends Composer<_$RegulaDatabase, $DayLabelsTable> {
  $$DayLabelsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumnWithTypeConverter<Day, String> get day =>
      $composableBuilder(column: $table.day, builder: (column) => column);

  GeneratedColumn<int> get severity =>
      $composableBuilder(column: $table.severity, builder: (column) => column);

  GeneratedColumn<int> get durationMinutes => $composableBuilder(
    column: $table.durationMinutes,
    builder: (column) => column,
  );

  $$LabelsTableAnnotationComposer get labelId {
    final $$LabelsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.labelId,
      referencedTable: $db.labels,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$LabelsTableAnnotationComposer(
            $db: $db,
            $table: $db.labels,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$DayLabelsTableTableManager
    extends
        RootTableManager<
          _$RegulaDatabase,
          $DayLabelsTable,
          DayLabel,
          $$DayLabelsTableFilterComposer,
          $$DayLabelsTableOrderingComposer,
          $$DayLabelsTableAnnotationComposer,
          $$DayLabelsTableCreateCompanionBuilder,
          $$DayLabelsTableUpdateCompanionBuilder,
          (DayLabel, $$DayLabelsTableReferences),
          DayLabel,
          PrefetchHooks Function({bool labelId})
        > {
  $$DayLabelsTableTableManager(_$RegulaDatabase db, $DayLabelsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$DayLabelsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$DayLabelsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$DayLabelsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<Day> day = const Value.absent(),
                Value<int> labelId = const Value.absent(),
                Value<int?> severity = const Value.absent(),
                Value<int?> durationMinutes = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => DayLabelsCompanion(
                day: day,
                labelId: labelId,
                severity: severity,
                durationMinutes: durationMinutes,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required Day day,
                required int labelId,
                Value<int?> severity = const Value.absent(),
                Value<int?> durationMinutes = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => DayLabelsCompanion.insert(
                day: day,
                labelId: labelId,
                severity: severity,
                durationMinutes: durationMinutes,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$DayLabelsTable, DayLabel>(table),
                  $$DayLabelsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({labelId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (labelId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.labelId,
                        referencedTable: $$DayLabelsTableReferences
                            ._labelIdTable(db),
                        referencedColumn: $$DayLabelsTableReferences
                            ._labelIdTable(db)
                            .id,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$DayLabelsTableProcessedTableManager =
    ProcessedTableManager<
      _$RegulaDatabase,
      $DayLabelsTable,
      DayLabel,
      $$DayLabelsTableFilterComposer,
      $$DayLabelsTableOrderingComposer,
      $$DayLabelsTableAnnotationComposer,
      $$DayLabelsTableCreateCompanionBuilder,
      $$DayLabelsTableUpdateCompanionBuilder,
      (DayLabel, $$DayLabelsTableReferences),
      DayLabel,
      PrefetchHooks Function({bool labelId})
    >;
typedef $$MedicationsTableCreateCompanionBuilder =
    MedicationsCompanion Function({
      Value<int> id,
      required String name,
      Value<String?> dose,
      required MedicationKind kind,
      Value<bool> enabled,
    });
typedef $$MedicationsTableUpdateCompanionBuilder =
    MedicationsCompanion Function({
      Value<int> id,
      Value<String> name,
      Value<String?> dose,
      Value<MedicationKind> kind,
      Value<bool> enabled,
    });

final class $$MedicationsTableReferences
    extends BaseReferences<_$RegulaDatabase, $MedicationsTable, Medication> {
  $$MedicationsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$MedicationLogsTable, List<MedicationLog>>
  _medicationLogsRefsTable(_$RegulaDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.medicationLogs,
        aliasName: 'medications__id__medication_logs__medication_id',
      );

  $$MedicationLogsTableProcessedTableManager get medicationLogsRefs {
    final manager = $$MedicationLogsTableTableManager(
      $_db,
      $_db.medicationLogs,
    ).filter((f) => f.medicationId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_medicationLogsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$MedicationsTableFilterComposer
    extends Composer<_$RegulaDatabase, $MedicationsTable> {
  $$MedicationsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get dose => $composableBuilder(
    column: $table.dose,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<MedicationKind, MedicationKind, String>
  get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnFilters<bool> get enabled => $composableBuilder(
    column: $table.enabled,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> medicationLogsRefs(
    Expression<bool> Function($$MedicationLogsTableFilterComposer f) f,
  ) {
    final $$MedicationLogsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.medicationLogs,
      getReferencedColumn: (t) => t.medicationId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$MedicationLogsTableFilterComposer(
            $db: $db,
            $table: $db.medicationLogs,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$MedicationsTableOrderingComposer
    extends Composer<_$RegulaDatabase, $MedicationsTable> {
  $$MedicationsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get dose => $composableBuilder(
    column: $table.dose,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get enabled => $composableBuilder(
    column: $table.enabled,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$MedicationsTableAnnotationComposer
    extends Composer<_$RegulaDatabase, $MedicationsTable> {
  $$MedicationsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get dose =>
      $composableBuilder(column: $table.dose, builder: (column) => column);

  GeneratedColumnWithTypeConverter<MedicationKind, String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<bool> get enabled =>
      $composableBuilder(column: $table.enabled, builder: (column) => column);

  Expression<T> medicationLogsRefs<T extends Object>(
    Expression<T> Function($$MedicationLogsTableAnnotationComposer a) f,
  ) {
    final $$MedicationLogsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.medicationLogs,
      getReferencedColumn: (t) => t.medicationId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$MedicationLogsTableAnnotationComposer(
            $db: $db,
            $table: $db.medicationLogs,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$MedicationsTableTableManager
    extends
        RootTableManager<
          _$RegulaDatabase,
          $MedicationsTable,
          Medication,
          $$MedicationsTableFilterComposer,
          $$MedicationsTableOrderingComposer,
          $$MedicationsTableAnnotationComposer,
          $$MedicationsTableCreateCompanionBuilder,
          $$MedicationsTableUpdateCompanionBuilder,
          (Medication, $$MedicationsTableReferences),
          Medication,
          PrefetchHooks Function({bool medicationLogsRefs})
        > {
  $$MedicationsTableTableManager(_$RegulaDatabase db, $MedicationsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$MedicationsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$MedicationsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$MedicationsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String?> dose = const Value.absent(),
                Value<MedicationKind> kind = const Value.absent(),
                Value<bool> enabled = const Value.absent(),
              }) => MedicationsCompanion(
                id: id,
                name: name,
                dose: dose,
                kind: kind,
                enabled: enabled,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String name,
                Value<String?> dose = const Value.absent(),
                required MedicationKind kind,
                Value<bool> enabled = const Value.absent(),
              }) => MedicationsCompanion.insert(
                id: id,
                name: name,
                dose: dose,
                kind: kind,
                enabled: enabled,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$MedicationsTable, Medication>(table),
                  $$MedicationsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({medicationLogsRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [
                if (medicationLogsRefs) db.medicationLogs,
              ],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (medicationLogsRefs)
                    await $_getPrefetchedDataByColumns<
                      Medication,
                      $MedicationsTable,
                      MedicationLog,
                      $MedicationLogsTable
                    >(
                      currentTable: table,
                      referencedTable: $$MedicationsTableReferences
                          ._medicationLogsRefsTable(db),
                      managerFromTypedResult: (p0) =>
                          $$MedicationsTableReferences(
                            db,
                            table,
                            p0,
                          ).medicationLogsRefs,
                      currentColumn: 'id',
                      referencedColumn: 'medication_id',
                      typedResults: items,
                    ),
                ];
              },
            );
          },
        ),
      );
}

typedef $$MedicationsTableProcessedTableManager =
    ProcessedTableManager<
      _$RegulaDatabase,
      $MedicationsTable,
      Medication,
      $$MedicationsTableFilterComposer,
      $$MedicationsTableOrderingComposer,
      $$MedicationsTableAnnotationComposer,
      $$MedicationsTableCreateCompanionBuilder,
      $$MedicationsTableUpdateCompanionBuilder,
      (Medication, $$MedicationsTableReferences),
      Medication,
      PrefetchHooks Function({bool medicationLogsRefs})
    >;
typedef $$MedicationLogsTableCreateCompanionBuilder =
    MedicationLogsCompanion Function({
      Value<int> id,
      required Day day,
      required int medicationId,
      Value<int?> minuteOfDay,
    });
typedef $$MedicationLogsTableUpdateCompanionBuilder =
    MedicationLogsCompanion Function({
      Value<int> id,
      Value<Day> day,
      Value<int> medicationId,
      Value<int?> minuteOfDay,
    });

final class $$MedicationLogsTableReferences
    extends
        BaseReferences<_$RegulaDatabase, $MedicationLogsTable, MedicationLog> {
  $$MedicationLogsTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $MedicationsTable _medicationIdTable(_$RegulaDatabase db) => db
      .medications
      .createAlias('medication_logs__medication_id__medications__id');

  $$MedicationsTableProcessedTableManager get medicationId {
    final $_column = $_itemColumn<int>('medication_id')!;

    final manager = $$MedicationsTableTableManager(
      $_db,
      $_db.medications,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_medicationIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$MedicationLogsTableFilterComposer
    extends Composer<_$RegulaDatabase, $MedicationLogsTable> {
  $$MedicationLogsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<Day, Day, String> get day =>
      $composableBuilder(
        column: $table.day,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnFilters<int> get minuteOfDay => $composableBuilder(
    column: $table.minuteOfDay,
    builder: (column) => ColumnFilters(column),
  );

  $$MedicationsTableFilterComposer get medicationId {
    final $$MedicationsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.medicationId,
      referencedTable: $db.medications,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$MedicationsTableFilterComposer(
            $db: $db,
            $table: $db.medications,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$MedicationLogsTableOrderingComposer
    extends Composer<_$RegulaDatabase, $MedicationLogsTable> {
  $$MedicationLogsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get day => $composableBuilder(
    column: $table.day,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get minuteOfDay => $composableBuilder(
    column: $table.minuteOfDay,
    builder: (column) => ColumnOrderings(column),
  );

  $$MedicationsTableOrderingComposer get medicationId {
    final $$MedicationsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.medicationId,
      referencedTable: $db.medications,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$MedicationsTableOrderingComposer(
            $db: $db,
            $table: $db.medications,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$MedicationLogsTableAnnotationComposer
    extends Composer<_$RegulaDatabase, $MedicationLogsTable> {
  $$MedicationLogsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumnWithTypeConverter<Day, String> get day =>
      $composableBuilder(column: $table.day, builder: (column) => column);

  GeneratedColumn<int> get minuteOfDay => $composableBuilder(
    column: $table.minuteOfDay,
    builder: (column) => column,
  );

  $$MedicationsTableAnnotationComposer get medicationId {
    final $$MedicationsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.medicationId,
      referencedTable: $db.medications,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$MedicationsTableAnnotationComposer(
            $db: $db,
            $table: $db.medications,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$MedicationLogsTableTableManager
    extends
        RootTableManager<
          _$RegulaDatabase,
          $MedicationLogsTable,
          MedicationLog,
          $$MedicationLogsTableFilterComposer,
          $$MedicationLogsTableOrderingComposer,
          $$MedicationLogsTableAnnotationComposer,
          $$MedicationLogsTableCreateCompanionBuilder,
          $$MedicationLogsTableUpdateCompanionBuilder,
          (MedicationLog, $$MedicationLogsTableReferences),
          MedicationLog,
          PrefetchHooks Function({bool medicationId})
        > {
  $$MedicationLogsTableTableManager(
    _$RegulaDatabase db,
    $MedicationLogsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$MedicationLogsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$MedicationLogsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$MedicationLogsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<Day> day = const Value.absent(),
                Value<int> medicationId = const Value.absent(),
                Value<int?> minuteOfDay = const Value.absent(),
              }) => MedicationLogsCompanion(
                id: id,
                day: day,
                medicationId: medicationId,
                minuteOfDay: minuteOfDay,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required Day day,
                required int medicationId,
                Value<int?> minuteOfDay = const Value.absent(),
              }) => MedicationLogsCompanion.insert(
                id: id,
                day: day,
                medicationId: medicationId,
                minuteOfDay: minuteOfDay,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$MedicationLogsTable, MedicationLog>(table),
                  $$MedicationLogsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({medicationId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (medicationId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.medicationId,
                        referencedTable: $$MedicationLogsTableReferences
                            ._medicationIdTable(db),
                        referencedColumn: $$MedicationLogsTableReferences
                            ._medicationIdTable(db)
                            .id,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$MedicationLogsTableProcessedTableManager =
    ProcessedTableManager<
      _$RegulaDatabase,
      $MedicationLogsTable,
      MedicationLog,
      $$MedicationLogsTableFilterComposer,
      $$MedicationLogsTableOrderingComposer,
      $$MedicationLogsTableAnnotationComposer,
      $$MedicationLogsTableCreateCompanionBuilder,
      $$MedicationLogsTableUpdateCompanionBuilder,
      (MedicationLog, $$MedicationLogsTableReferences),
      MedicationLog,
      PrefetchHooks Function({bool medicationId})
    >;
typedef $$PeriodEntriesTableCreateCompanionBuilder =
    PeriodEntriesCompanion Function({
      Value<int> id,
      required Day start,
      required Day end,
    });
typedef $$PeriodEntriesTableUpdateCompanionBuilder =
    PeriodEntriesCompanion Function({
      Value<int> id,
      Value<Day> start,
      Value<Day> end,
    });

final class $$PeriodEntriesTableReferences
    extends BaseReferences<_$RegulaDatabase, $PeriodEntriesTable, PeriodEntry> {
  $$PeriodEntriesTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static MultiTypedResultKey<$PeriodDaysTable, List<PeriodDay>>
  _periodDaysRefsTable(_$RegulaDatabase db) => MultiTypedResultKey.fromTable(
    db.periodDays,
    aliasName: 'period_entries__id__period_days__entry',
  );

  $$PeriodDaysTableProcessedTableManager get periodDaysRefs {
    final manager = $$PeriodDaysTableTableManager(
      $_db,
      $_db.periodDays,
    ).filter((f) => f.entry.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_periodDaysRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$PeriodEntriesTableFilterComposer
    extends Composer<_$RegulaDatabase, $PeriodEntriesTable> {
  $$PeriodEntriesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<Day, Day, String> get start =>
      $composableBuilder(
        column: $table.start,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnWithTypeConverterFilters<Day, Day, String> get end =>
      $composableBuilder(
        column: $table.end,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  Expression<bool> periodDaysRefs(
    Expression<bool> Function($$PeriodDaysTableFilterComposer f) f,
  ) {
    final $$PeriodDaysTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.periodDays,
      getReferencedColumn: (t) => t.entry,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PeriodDaysTableFilterComposer(
            $db: $db,
            $table: $db.periodDays,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$PeriodEntriesTableOrderingComposer
    extends Composer<_$RegulaDatabase, $PeriodEntriesTable> {
  $$PeriodEntriesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get start => $composableBuilder(
    column: $table.start,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get end => $composableBuilder(
    column: $table.end,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$PeriodEntriesTableAnnotationComposer
    extends Composer<_$RegulaDatabase, $PeriodEntriesTable> {
  $$PeriodEntriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumnWithTypeConverter<Day, String> get start =>
      $composableBuilder(column: $table.start, builder: (column) => column);

  GeneratedColumnWithTypeConverter<Day, String> get end =>
      $composableBuilder(column: $table.end, builder: (column) => column);

  Expression<T> periodDaysRefs<T extends Object>(
    Expression<T> Function($$PeriodDaysTableAnnotationComposer a) f,
  ) {
    final $$PeriodDaysTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.periodDays,
      getReferencedColumn: (t) => t.entry,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PeriodDaysTableAnnotationComposer(
            $db: $db,
            $table: $db.periodDays,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$PeriodEntriesTableTableManager
    extends
        RootTableManager<
          _$RegulaDatabase,
          $PeriodEntriesTable,
          PeriodEntry,
          $$PeriodEntriesTableFilterComposer,
          $$PeriodEntriesTableOrderingComposer,
          $$PeriodEntriesTableAnnotationComposer,
          $$PeriodEntriesTableCreateCompanionBuilder,
          $$PeriodEntriesTableUpdateCompanionBuilder,
          (PeriodEntry, $$PeriodEntriesTableReferences),
          PeriodEntry,
          PrefetchHooks Function({bool periodDaysRefs})
        > {
  $$PeriodEntriesTableTableManager(
    _$RegulaDatabase db,
    $PeriodEntriesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PeriodEntriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PeriodEntriesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PeriodEntriesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<Day> start = const Value.absent(),
            Value<Day> end = const Value.absent(),
          }) => PeriodEntriesCompanion(id: id, start: start, end: end),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required Day start,
            required Day end,
          }) => PeriodEntriesCompanion.insert(id: id, start: start, end: end),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PeriodEntriesTable, PeriodEntry>(table),
                  $$PeriodEntriesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({periodDaysRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [if (periodDaysRefs) db.periodDays],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (periodDaysRefs)
                    await $_getPrefetchedDataByColumns<
                      PeriodEntry,
                      $PeriodEntriesTable,
                      PeriodDay,
                      $PeriodDaysTable
                    >(
                      currentTable: table,
                      referencedTable: $$PeriodEntriesTableReferences
                          ._periodDaysRefsTable(db),
                      managerFromTypedResult: (p0) =>
                          $$PeriodEntriesTableReferences(
                            db,
                            table,
                            p0,
                          ).periodDaysRefs,
                      currentColumn: 'id',
                      referencedColumn: 'entry',
                      typedResults: items,
                    ),
                ];
              },
            );
          },
        ),
      );
}

typedef $$PeriodEntriesTableProcessedTableManager =
    ProcessedTableManager<
      _$RegulaDatabase,
      $PeriodEntriesTable,
      PeriodEntry,
      $$PeriodEntriesTableFilterComposer,
      $$PeriodEntriesTableOrderingComposer,
      $$PeriodEntriesTableAnnotationComposer,
      $$PeriodEntriesTableCreateCompanionBuilder,
      $$PeriodEntriesTableUpdateCompanionBuilder,
      (PeriodEntry, $$PeriodEntriesTableReferences),
      PeriodEntry,
      PrefetchHooks Function({bool periodDaysRefs})
    >;
typedef $$PeriodDaysTableCreateCompanionBuilder = PeriodDaysCompanion Function({
  required Day day,
  required int entry,
  Value<int> rowid,
});
typedef $$PeriodDaysTableUpdateCompanionBuilder = PeriodDaysCompanion Function({
  Value<Day> day,
  Value<int> entry,
  Value<int> rowid,
});

final class $$PeriodDaysTableReferences
    extends BaseReferences<_$RegulaDatabase, $PeriodDaysTable, PeriodDay> {
  $$PeriodDaysTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $PeriodEntriesTable _entryTable(_$RegulaDatabase db) =>
      db.periodEntries.createAlias('period_days__entry__period_entries__id');

  $$PeriodEntriesTableProcessedTableManager get entry {
    final $_column = $_itemColumn<int>('entry')!;

    final manager = $$PeriodEntriesTableTableManager(
      $_db,
      $_db.periodEntries,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_entryTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$PeriodDaysTableFilterComposer
    extends Composer<_$RegulaDatabase, $PeriodDaysTable> {
  $$PeriodDaysTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnWithTypeConverterFilters<Day, Day, String> get day =>
      $composableBuilder(
        column: $table.day,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  $$PeriodEntriesTableFilterComposer get entry {
    final $$PeriodEntriesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.entry,
      referencedTable: $db.periodEntries,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PeriodEntriesTableFilterComposer(
            $db: $db,
            $table: $db.periodEntries,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$PeriodDaysTableOrderingComposer
    extends Composer<_$RegulaDatabase, $PeriodDaysTable> {
  $$PeriodDaysTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get day => $composableBuilder(
    column: $table.day,
    builder: (column) => ColumnOrderings(column),
  );

  $$PeriodEntriesTableOrderingComposer get entry {
    final $$PeriodEntriesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.entry,
      referencedTable: $db.periodEntries,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PeriodEntriesTableOrderingComposer(
            $db: $db,
            $table: $db.periodEntries,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$PeriodDaysTableAnnotationComposer
    extends Composer<_$RegulaDatabase, $PeriodDaysTable> {
  $$PeriodDaysTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumnWithTypeConverter<Day, String> get day =>
      $composableBuilder(column: $table.day, builder: (column) => column);

  $$PeriodEntriesTableAnnotationComposer get entry {
    final $$PeriodEntriesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.entry,
      referencedTable: $db.periodEntries,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PeriodEntriesTableAnnotationComposer(
            $db: $db,
            $table: $db.periodEntries,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$PeriodDaysTableTableManager
    extends
        RootTableManager<
          _$RegulaDatabase,
          $PeriodDaysTable,
          PeriodDay,
          $$PeriodDaysTableFilterComposer,
          $$PeriodDaysTableOrderingComposer,
          $$PeriodDaysTableAnnotationComposer,
          $$PeriodDaysTableCreateCompanionBuilder,
          $$PeriodDaysTableUpdateCompanionBuilder,
          (PeriodDay, $$PeriodDaysTableReferences),
          PeriodDay,
          PrefetchHooks Function({bool entry})
        > {
  $$PeriodDaysTableTableManager(_$RegulaDatabase db, $PeriodDaysTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PeriodDaysTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PeriodDaysTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PeriodDaysTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<Day> day = const Value.absent(),
            Value<int> entry = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) => PeriodDaysCompanion(day: day, entry: entry, rowid: rowid),
          createCompanionCallback:
              ({
                required Day day,
                required int entry,
                Value<int> rowid = const Value.absent(),
              }) => PeriodDaysCompanion.insert(
                day: day,
                entry: entry,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PeriodDaysTable, PeriodDay>(table),
                  $$PeriodDaysTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({entry = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (entry) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.entry,
                        referencedTable: $$PeriodDaysTableReferences
                            ._entryTable(db),
                        referencedColumn: $$PeriodDaysTableReferences
                            ._entryTable(db)
                            .id,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$PeriodDaysTableProcessedTableManager =
    ProcessedTableManager<
      _$RegulaDatabase,
      $PeriodDaysTable,
      PeriodDay,
      $$PeriodDaysTableFilterComposer,
      $$PeriodDaysTableOrderingComposer,
      $$PeriodDaysTableAnnotationComposer,
      $$PeriodDaysTableCreateCompanionBuilder,
      $$PeriodDaysTableUpdateCompanionBuilder,
      (PeriodDay, $$PeriodDaysTableReferences),
      PeriodDay,
      PrefetchHooks Function({bool entry})
    >;
typedef $$PeriodsTableCreateCompanionBuilder = PeriodsCompanion Function({
  Value<int> id,
  required Day start,
  required Day end,
  Value<bool> excludedFromPrediction,
  Value<String?> note,
});
typedef $$PeriodsTableUpdateCompanionBuilder = PeriodsCompanion Function({
  Value<int> id,
  Value<Day> start,
  Value<Day> end,
  Value<bool> excludedFromPrediction,
  Value<String?> note,
});

class $$PeriodsTableFilterComposer
    extends Composer<_$RegulaDatabase, $PeriodsTable> {
  $$PeriodsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<Day, Day, String> get start =>
      $composableBuilder(
        column: $table.start,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnWithTypeConverterFilters<Day, Day, String> get end =>
      $composableBuilder(
        column: $table.end,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnFilters<bool> get excludedFromPrediction => $composableBuilder(
    column: $table.excludedFromPrediction,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnFilters(column),
  );
}

class $$PeriodsTableOrderingComposer
    extends Composer<_$RegulaDatabase, $PeriodsTable> {
  $$PeriodsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get start => $composableBuilder(
    column: $table.start,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get end => $composableBuilder(
    column: $table.end,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get excludedFromPrediction => $composableBuilder(
    column: $table.excludedFromPrediction,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$PeriodsTableAnnotationComposer
    extends Composer<_$RegulaDatabase, $PeriodsTable> {
  $$PeriodsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumnWithTypeConverter<Day, String> get start =>
      $composableBuilder(column: $table.start, builder: (column) => column);

  GeneratedColumnWithTypeConverter<Day, String> get end =>
      $composableBuilder(column: $table.end, builder: (column) => column);

  GeneratedColumn<bool> get excludedFromPrediction => $composableBuilder(
    column: $table.excludedFromPrediction,
    builder: (column) => column,
  );

  GeneratedColumn<String> get note =>
      $composableBuilder(column: $table.note, builder: (column) => column);
}

class $$PeriodsTableTableManager
    extends
        RootTableManager<
          _$RegulaDatabase,
          $PeriodsTable,
          Period,
          $$PeriodsTableFilterComposer,
          $$PeriodsTableOrderingComposer,
          $$PeriodsTableAnnotationComposer,
          $$PeriodsTableCreateCompanionBuilder,
          $$PeriodsTableUpdateCompanionBuilder,
          (Period, BaseReferences<_$RegulaDatabase, $PeriodsTable, Period>),
          Period,
          PrefetchHooks Function()
        > {
  $$PeriodsTableTableManager(_$RegulaDatabase db, $PeriodsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PeriodsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PeriodsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PeriodsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<Day> start = const Value.absent(),
                Value<Day> end = const Value.absent(),
                Value<bool> excludedFromPrediction = const Value.absent(),
                Value<String?> note = const Value.absent(),
              }) => PeriodsCompanion(
                id: id,
                start: start,
                end: end,
                excludedFromPrediction: excludedFromPrediction,
                note: note,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required Day start,
                required Day end,
                Value<bool> excludedFromPrediction = const Value.absent(),
                Value<String?> note = const Value.absent(),
              }) => PeriodsCompanion.insert(
                id: id,
                start: start,
                end: end,
                excludedFromPrediction: excludedFromPrediction,
                note: note,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PeriodsTable, Period>(table),
                  BaseReferences<_$RegulaDatabase, $PeriodsTable, Period>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$PeriodsTableProcessedTableManager =
    ProcessedTableManager<
      _$RegulaDatabase,
      $PeriodsTable,
      Period,
      $$PeriodsTableFilterComposer,
      $$PeriodsTableOrderingComposer,
      $$PeriodsTableAnnotationComposer,
      $$PeriodsTableCreateCompanionBuilder,
      $$PeriodsTableUpdateCompanionBuilder,
      (Period, BaseReferences<_$RegulaDatabase, $PeriodsTable, Period>),
      Period,
      PrefetchHooks Function()
    >;
typedef $$LongCycleAnswersTableCreateCompanionBuilder =
    LongCycleAnswersCompanion Function({
      required Day start,
      required Day nextStart,
      required LongCycleAnswer answer,
      Value<int> rowid,
    });
typedef $$LongCycleAnswersTableUpdateCompanionBuilder =
    LongCycleAnswersCompanion Function({
      Value<Day> start,
      Value<Day> nextStart,
      Value<LongCycleAnswer> answer,
      Value<int> rowid,
    });

class $$LongCycleAnswersTableFilterComposer
    extends Composer<_$RegulaDatabase, $LongCycleAnswersTable> {
  $$LongCycleAnswersTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnWithTypeConverterFilters<Day, Day, String> get start =>
      $composableBuilder(
        column: $table.start,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnWithTypeConverterFilters<Day, Day, String> get nextStart =>
      $composableBuilder(
        column: $table.nextStart,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnWithTypeConverterFilters<LongCycleAnswer, LongCycleAnswer, String>
  get answer => $composableBuilder(
    column: $table.answer,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );
}

class $$LongCycleAnswersTableOrderingComposer
    extends Composer<_$RegulaDatabase, $LongCycleAnswersTable> {
  $$LongCycleAnswersTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get start => $composableBuilder(
    column: $table.start,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get nextStart => $composableBuilder(
    column: $table.nextStart,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get answer => $composableBuilder(
    column: $table.answer,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LongCycleAnswersTableAnnotationComposer
    extends Composer<_$RegulaDatabase, $LongCycleAnswersTable> {
  $$LongCycleAnswersTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumnWithTypeConverter<Day, String> get start =>
      $composableBuilder(column: $table.start, builder: (column) => column);

  GeneratedColumnWithTypeConverter<Day, String> get nextStart =>
      $composableBuilder(column: $table.nextStart, builder: (column) => column);

  GeneratedColumnWithTypeConverter<LongCycleAnswer, String> get answer =>
      $composableBuilder(column: $table.answer, builder: (column) => column);
}

class $$LongCycleAnswersTableTableManager
    extends
        RootTableManager<
          _$RegulaDatabase,
          $LongCycleAnswersTable,
          LongCycleAnswerRow,
          $$LongCycleAnswersTableFilterComposer,
          $$LongCycleAnswersTableOrderingComposer,
          $$LongCycleAnswersTableAnnotationComposer,
          $$LongCycleAnswersTableCreateCompanionBuilder,
          $$LongCycleAnswersTableUpdateCompanionBuilder,
          (
            LongCycleAnswerRow,
            BaseReferences<
              _$RegulaDatabase,
              $LongCycleAnswersTable,
              LongCycleAnswerRow
            >,
          ),
          LongCycleAnswerRow,
          PrefetchHooks Function()
        > {
  $$LongCycleAnswersTableTableManager(
    _$RegulaDatabase db,
    $LongCycleAnswersTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LongCycleAnswersTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LongCycleAnswersTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LongCycleAnswersTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<Day> start = const Value.absent(),
                Value<Day> nextStart = const Value.absent(),
                Value<LongCycleAnswer> answer = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LongCycleAnswersCompanion(
                start: start,
                nextStart: nextStart,
                answer: answer,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required Day start,
                required Day nextStart,
                required LongCycleAnswer answer,
                Value<int> rowid = const Value.absent(),
              }) => LongCycleAnswersCompanion.insert(
                start: start,
                nextStart: nextStart,
                answer: answer,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$LongCycleAnswersTable, LongCycleAnswerRow>(
                    table,
                  ),
                  BaseReferences<
                    _$RegulaDatabase,
                    $LongCycleAnswersTable,
                    LongCycleAnswerRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LongCycleAnswersTableProcessedTableManager =
    ProcessedTableManager<
      _$RegulaDatabase,
      $LongCycleAnswersTable,
      LongCycleAnswerRow,
      $$LongCycleAnswersTableFilterComposer,
      $$LongCycleAnswersTableOrderingComposer,
      $$LongCycleAnswersTableAnnotationComposer,
      $$LongCycleAnswersTableCreateCompanionBuilder,
      $$LongCycleAnswersTableUpdateCompanionBuilder,
      (
        LongCycleAnswerRow,
        BaseReferences<
          _$RegulaDatabase,
          $LongCycleAnswersTable,
          LongCycleAnswerRow
        >,
      ),
      LongCycleAnswerRow,
      PrefetchHooks Function()
    >;
typedef $$SettingsTableCreateCompanionBuilder = SettingsCompanion Function({
  required String key,
  required String value,
  Value<int> rowid,
});
typedef $$SettingsTableUpdateCompanionBuilder = SettingsCompanion Function({
  Value<String> key,
  Value<String> value,
  Value<int> rowid,
});

class $$SettingsTableFilterComposer
    extends Composer<_$RegulaDatabase, $SettingsTable> {
  $$SettingsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SettingsTableOrderingComposer
    extends Composer<_$RegulaDatabase, $SettingsTable> {
  $$SettingsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SettingsTableAnnotationComposer
    extends Composer<_$RegulaDatabase, $SettingsTable> {
  $$SettingsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => column);
}

class $$SettingsTableTableManager
    extends
        RootTableManager<
          _$RegulaDatabase,
          $SettingsTable,
          Setting,
          $$SettingsTableFilterComposer,
          $$SettingsTableOrderingComposer,
          $$SettingsTableAnnotationComposer,
          $$SettingsTableCreateCompanionBuilder,
          $$SettingsTableUpdateCompanionBuilder,
          (Setting, BaseReferences<_$RegulaDatabase, $SettingsTable, Setting>),
          Setting,
          PrefetchHooks Function()
        > {
  $$SettingsTableTableManager(_$RegulaDatabase db, $SettingsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SettingsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SettingsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SettingsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> key = const Value.absent(),
            Value<String> value = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) => SettingsCompanion(key: key, value: value, rowid: rowid),
          createCompanionCallback: ({
            required String key,
            required String value,
            Value<int> rowid = const Value.absent(),
          }) => SettingsCompanion.insert(key: key, value: value, rowid: rowid),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SettingsTable, Setting>(table),
                  BaseReferences<_$RegulaDatabase, $SettingsTable, Setting>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SettingsTableProcessedTableManager =
    ProcessedTableManager<
      _$RegulaDatabase,
      $SettingsTable,
      Setting,
      $$SettingsTableFilterComposer,
      $$SettingsTableOrderingComposer,
      $$SettingsTableAnnotationComposer,
      $$SettingsTableCreateCompanionBuilder,
      $$SettingsTableUpdateCompanionBuilder,
      (Setting, BaseReferences<_$RegulaDatabase, $SettingsTable, Setting>),
      Setting,
      PrefetchHooks Function()
    >;

class $RegulaDatabaseManager {
  final _$RegulaDatabase _db;
  $RegulaDatabaseManager(this._db);
  $DayEditsTableManager get dayEdits =>
      $DayEditsTableManager(_db, _db.dayEdits);
  $$DayLogsTableTableManager get dayLogs =>
      $$DayLogsTableTableManager(_db, _db.dayLogs);
  $$LabelsTableTableManager get labels =>
      $$LabelsTableTableManager(_db, _db.labels);
  $$DayLabelsTableTableManager get dayLabels =>
      $$DayLabelsTableTableManager(_db, _db.dayLabels);
  $$MedicationsTableTableManager get medications =>
      $$MedicationsTableTableManager(_db, _db.medications);
  $$MedicationLogsTableTableManager get medicationLogs =>
      $$MedicationLogsTableTableManager(_db, _db.medicationLogs);
  $$PeriodEntriesTableTableManager get periodEntries =>
      $$PeriodEntriesTableTableManager(_db, _db.periodEntries);
  $$PeriodDaysTableTableManager get periodDays =>
      $$PeriodDaysTableTableManager(_db, _db.periodDays);
  $$PeriodsTableTableManager get periods =>
      $$PeriodsTableTableManager(_db, _db.periods);
  $$LongCycleAnswersTableTableManager get longCycleAnswers =>
      $$LongCycleAnswersTableTableManager(_db, _db.longCycleAnswers);
  $$SettingsTableTableManager get settings =>
      $$SettingsTableTableManager(_db, _db.settings);
}
