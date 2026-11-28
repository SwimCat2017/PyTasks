// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database.dart';

// ignore_for_file: type=lint
class $NotesTable extends Notes with TableInfo<$NotesTable, Note> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $NotesTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _uuidMeta = const VerificationMeta('uuid');
  @override
  late final GeneratedColumn<Uint8List> uuid = GeneratedColumn<Uint8List>(
    'uuid',
    aliasedName,
    false,
    type: DriftSqlType.blob,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _parentIdMeta = const VerificationMeta(
    'parentId',
  );
  @override
  late final GeneratedColumn<int> parentId = GeneratedColumn<int>(
    'parent_id',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sortKeyMeta = const VerificationMeta(
    'sortKey',
  );
  @override
  late final GeneratedColumn<String> sortKey = GeneratedColumn<String>(
    'sort_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('V'),
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _contentMeta = const VerificationMeta(
    'content',
  );
  @override
  late final GeneratedColumn<String> content = GeneratedColumn<String>(
    'content',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta(
    'deletedAt',
  );
  @override
  late final GeneratedColumn<DateTime> deletedAt = GeneratedColumn<DateTime>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _doneAtMeta = const VerificationMeta('doneAt');
  @override
  late final GeneratedColumn<DateTime> doneAt = GeneratedColumn<DateTime>(
    'done_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _versionMeta = const VerificationMeta(
    'version',
  );
  @override
  late final GeneratedColumn<int> version = GeneratedColumn<int>(
    'version',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    uuid,
    parentId,
    sortKey,
    title,
    content,
    createdAt,
    updatedAt,
    deletedAt,
    doneAt,
    version,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'notes';
  @override
  VerificationContext validateIntegrity(
    Insertable<Note> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('uuid')) {
      context.handle(
        _uuidMeta,
        uuid.isAcceptableOrUnknown(data['uuid']!, _uuidMeta),
      );
    } else if (isInserting) {
      context.missing(_uuidMeta);
    }
    if (data.containsKey('parent_id')) {
      context.handle(
        _parentIdMeta,
        parentId.isAcceptableOrUnknown(data['parent_id']!, _parentIdMeta),
      );
    }
    if (data.containsKey('sort_key')) {
      context.handle(
        _sortKeyMeta,
        sortKey.isAcceptableOrUnknown(data['sort_key']!, _sortKeyMeta),
      );
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    }
    if (data.containsKey('content')) {
      context.handle(
        _contentMeta,
        content.isAcceptableOrUnknown(data['content']!, _contentMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    if (data.containsKey('deleted_at')) {
      context.handle(
        _deletedAtMeta,
        deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta),
      );
    }
    if (data.containsKey('done_at')) {
      context.handle(
        _doneAtMeta,
        doneAt.isAcceptableOrUnknown(data['done_at']!, _doneAtMeta),
      );
    }
    if (data.containsKey('version')) {
      context.handle(
        _versionMeta,
        version.isAcceptableOrUnknown(data['version']!, _versionMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  List<Set<GeneratedColumn>> get uniqueKeys => [
    {uuid},
  ];
  @override
  Note map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Note(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      uuid: attachedDatabase.typeMapping.read(
        DriftSqlType.blob,
        data['${effectivePrefix}uuid'],
      )!,
      parentId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}parent_id'],
      ),
      sortKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sort_key'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      content: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}content'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
      deletedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}deleted_at'],
      ),
      doneAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}done_at'],
      ),
      version: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}version'],
      )!,
    );
  }

  @override
  $NotesTable createAlias(String alias) {
    return $NotesTable(attachedDatabase, alias);
  }
}

class Note extends DataClass implements Insertable<Note> {
  final int id;
  final Uint8List uuid;
  final int? parentId;
  final String sortKey;
  final String title;
  final String content;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  /// Когда задача выполнена. null — не выполнена. Дата, а не «да/нет»:
  /// знание «когда» полезнее (для привычек — история выполнений).
  final DateTime? doneAt;
  final int version;
  const Note({
    required this.id,
    required this.uuid,
    this.parentId,
    required this.sortKey,
    required this.title,
    required this.content,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
    this.doneAt,
    required this.version,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['uuid'] = Variable<Uint8List>(uuid);
    if (!nullToAbsent || parentId != null) {
      map['parent_id'] = Variable<int>(parentId);
    }
    map['sort_key'] = Variable<String>(sortKey);
    map['title'] = Variable<String>(title);
    map['content'] = Variable<String>(content);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<DateTime>(deletedAt);
    }
    if (!nullToAbsent || doneAt != null) {
      map['done_at'] = Variable<DateTime>(doneAt);
    }
    map['version'] = Variable<int>(version);
    return map;
  }

  NotesCompanion toCompanion(bool nullToAbsent) {
    return NotesCompanion(
      id: Value(id),
      uuid: Value(uuid),
      parentId: parentId == null && nullToAbsent
          ? const Value.absent()
          : Value(parentId),
      sortKey: Value(sortKey),
      title: Value(title),
      content: Value(content),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
      doneAt: doneAt == null && nullToAbsent
          ? const Value.absent()
          : Value(doneAt),
      version: Value(version),
    );
  }

  factory Note.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Note(
      id: serializer.fromJson<int>(json['id']),
      uuid: serializer.fromJson<Uint8List>(json['uuid']),
      parentId: serializer.fromJson<int?>(json['parentId']),
      sortKey: serializer.fromJson<String>(json['sortKey']),
      title: serializer.fromJson<String>(json['title']),
      content: serializer.fromJson<String>(json['content']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      deletedAt: serializer.fromJson<DateTime?>(json['deletedAt']),
      doneAt: serializer.fromJson<DateTime?>(json['doneAt']),
      version: serializer.fromJson<int>(json['version']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'uuid': serializer.toJson<Uint8List>(uuid),
      'parentId': serializer.toJson<int?>(parentId),
      'sortKey': serializer.toJson<String>(sortKey),
      'title': serializer.toJson<String>(title),
      'content': serializer.toJson<String>(content),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'deletedAt': serializer.toJson<DateTime?>(deletedAt),
      'doneAt': serializer.toJson<DateTime?>(doneAt),
      'version': serializer.toJson<int>(version),
    };
  }

  Note copyWith({
    int? id,
    Uint8List? uuid,
    Value<int?> parentId = const Value.absent(),
    String? sortKey,
    String? title,
    String? content,
    DateTime? createdAt,
    DateTime? updatedAt,
    Value<DateTime?> deletedAt = const Value.absent(),
    Value<DateTime?> doneAt = const Value.absent(),
    int? version,
  }) => Note(
    id: id ?? this.id,
    uuid: uuid ?? this.uuid,
    parentId: parentId.present ? parentId.value : this.parentId,
    sortKey: sortKey ?? this.sortKey,
    title: title ?? this.title,
    content: content ?? this.content,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
    doneAt: doneAt.present ? doneAt.value : this.doneAt,
    version: version ?? this.version,
  );
  Note copyWithCompanion(NotesCompanion data) {
    return Note(
      id: data.id.present ? data.id.value : this.id,
      uuid: data.uuid.present ? data.uuid.value : this.uuid,
      parentId: data.parentId.present ? data.parentId.value : this.parentId,
      sortKey: data.sortKey.present ? data.sortKey.value : this.sortKey,
      title: data.title.present ? data.title.value : this.title,
      content: data.content.present ? data.content.value : this.content,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
      doneAt: data.doneAt.present ? data.doneAt.value : this.doneAt,
      version: data.version.present ? data.version.value : this.version,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Note(')
          ..write('id: $id, ')
          ..write('uuid: $uuid, ')
          ..write('parentId: $parentId, ')
          ..write('sortKey: $sortKey, ')
          ..write('title: $title, ')
          ..write('content: $content, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('doneAt: $doneAt, ')
          ..write('version: $version')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    $driftBlobEquality.hash(uuid),
    parentId,
    sortKey,
    title,
    content,
    createdAt,
    updatedAt,
    deletedAt,
    doneAt,
    version,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Note &&
          other.id == this.id &&
          $driftBlobEquality.equals(other.uuid, this.uuid) &&
          other.parentId == this.parentId &&
          other.sortKey == this.sortKey &&
          other.title == this.title &&
          other.content == this.content &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.deletedAt == this.deletedAt &&
          other.doneAt == this.doneAt &&
          other.version == this.version);
}

class NotesCompanion extends UpdateCompanion<Note> {
  final Value<int> id;
  final Value<Uint8List> uuid;
  final Value<int?> parentId;
  final Value<String> sortKey;
  final Value<String> title;
  final Value<String> content;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<DateTime?> deletedAt;
  final Value<DateTime?> doneAt;
  final Value<int> version;
  const NotesCompanion({
    this.id = const Value.absent(),
    this.uuid = const Value.absent(),
    this.parentId = const Value.absent(),
    this.sortKey = const Value.absent(),
    this.title = const Value.absent(),
    this.content = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.doneAt = const Value.absent(),
    this.version = const Value.absent(),
  });
  NotesCompanion.insert({
    this.id = const Value.absent(),
    required Uint8List uuid,
    this.parentId = const Value.absent(),
    this.sortKey = const Value.absent(),
    this.title = const Value.absent(),
    this.content = const Value.absent(),
    required DateTime createdAt,
    required DateTime updatedAt,
    this.deletedAt = const Value.absent(),
    this.doneAt = const Value.absent(),
    this.version = const Value.absent(),
  }) : uuid = Value(uuid),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<Note> custom({
    Expression<int>? id,
    Expression<Uint8List>? uuid,
    Expression<int>? parentId,
    Expression<String>? sortKey,
    Expression<String>? title,
    Expression<String>? content,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<DateTime>? deletedAt,
    Expression<DateTime>? doneAt,
    Expression<int>? version,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (uuid != null) 'uuid': uuid,
      if (parentId != null) 'parent_id': parentId,
      if (sortKey != null) 'sort_key': sortKey,
      if (title != null) 'title': title,
      if (content != null) 'content': content,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (doneAt != null) 'done_at': doneAt,
      if (version != null) 'version': version,
    });
  }

  NotesCompanion copyWith({
    Value<int>? id,
    Value<Uint8List>? uuid,
    Value<int?>? parentId,
    Value<String>? sortKey,
    Value<String>? title,
    Value<String>? content,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<DateTime?>? deletedAt,
    Value<DateTime?>? doneAt,
    Value<int>? version,
  }) {
    return NotesCompanion(
      id: id ?? this.id,
      uuid: uuid ?? this.uuid,
      parentId: parentId ?? this.parentId,
      sortKey: sortKey ?? this.sortKey,
      title: title ?? this.title,
      content: content ?? this.content,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      doneAt: doneAt ?? this.doneAt,
      version: version ?? this.version,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (uuid.present) {
      map['uuid'] = Variable<Uint8List>(uuid.value);
    }
    if (parentId.present) {
      map['parent_id'] = Variable<int>(parentId.value);
    }
    if (sortKey.present) {
      map['sort_key'] = Variable<String>(sortKey.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (content.present) {
      map['content'] = Variable<String>(content.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<DateTime>(deletedAt.value);
    }
    if (doneAt.present) {
      map['done_at'] = Variable<DateTime>(doneAt.value);
    }
    if (version.present) {
      map['version'] = Variable<int>(version.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('NotesCompanion(')
          ..write('id: $id, ')
          ..write('uuid: $uuid, ')
          ..write('parentId: $parentId, ')
          ..write('sortKey: $sortKey, ')
          ..write('title: $title, ')
          ..write('content: $content, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('doneAt: $doneAt, ')
          ..write('version: $version')
          ..write(')'))
        .toString();
  }
}

class $FieldDictionaryTable extends FieldDictionary
    with TableInfo<$FieldDictionaryTable, FieldDictionaryData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $FieldDictionaryTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _codeMeta = const VerificationMeta('code');
  @override
  late final GeneratedColumn<int> code = GeneratedColumn<int>(
    'code',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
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
  static const VerificationMeta _valueTypeMeta = const VerificationMeta(
    'valueType',
  );
  @override
  late final GeneratedColumn<String> valueType = GeneratedColumn<String>(
    'value_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [code, name, valueType];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'field_dictionary';
  @override
  VerificationContext validateIntegrity(
    Insertable<FieldDictionaryData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('code')) {
      context.handle(
        _codeMeta,
        code.isAcceptableOrUnknown(data['code']!, _codeMeta),
      );
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('value_type')) {
      context.handle(
        _valueTypeMeta,
        valueType.isAcceptableOrUnknown(data['value_type']!, _valueTypeMeta),
      );
    } else if (isInserting) {
      context.missing(_valueTypeMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {code};
  @override
  FieldDictionaryData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return FieldDictionaryData(
      code: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}code'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      valueType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}value_type'],
      )!,
    );
  }

  @override
  $FieldDictionaryTable createAlias(String alias) {
    return $FieldDictionaryTable(attachedDatabase, alias);
  }
}

class FieldDictionaryData extends DataClass
    implements Insertable<FieldDictionaryData> {
  final int code;
  final String name;
  final String valueType;
  const FieldDictionaryData({
    required this.code,
    required this.name,
    required this.valueType,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['code'] = Variable<int>(code);
    map['name'] = Variable<String>(name);
    map['value_type'] = Variable<String>(valueType);
    return map;
  }

  FieldDictionaryCompanion toCompanion(bool nullToAbsent) {
    return FieldDictionaryCompanion(
      code: Value(code),
      name: Value(name),
      valueType: Value(valueType),
    );
  }

  factory FieldDictionaryData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return FieldDictionaryData(
      code: serializer.fromJson<int>(json['code']),
      name: serializer.fromJson<String>(json['name']),
      valueType: serializer.fromJson<String>(json['valueType']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'code': serializer.toJson<int>(code),
      'name': serializer.toJson<String>(name),
      'valueType': serializer.toJson<String>(valueType),
    };
  }

  FieldDictionaryData copyWith({int? code, String? name, String? valueType}) =>
      FieldDictionaryData(
        code: code ?? this.code,
        name: name ?? this.name,
        valueType: valueType ?? this.valueType,
      );
  FieldDictionaryData copyWithCompanion(FieldDictionaryCompanion data) {
    return FieldDictionaryData(
      code: data.code.present ? data.code.value : this.code,
      name: data.name.present ? data.name.value : this.name,
      valueType: data.valueType.present ? data.valueType.value : this.valueType,
    );
  }

  @override
  String toString() {
    return (StringBuffer('FieldDictionaryData(')
          ..write('code: $code, ')
          ..write('name: $name, ')
          ..write('valueType: $valueType')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(code, name, valueType);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is FieldDictionaryData &&
          other.code == this.code &&
          other.name == this.name &&
          other.valueType == this.valueType);
}

class FieldDictionaryCompanion extends UpdateCompanion<FieldDictionaryData> {
  final Value<int> code;
  final Value<String> name;
  final Value<String> valueType;
  const FieldDictionaryCompanion({
    this.code = const Value.absent(),
    this.name = const Value.absent(),
    this.valueType = const Value.absent(),
  });
  FieldDictionaryCompanion.insert({
    this.code = const Value.absent(),
    required String name,
    required String valueType,
  }) : name = Value(name),
       valueType = Value(valueType);
  static Insertable<FieldDictionaryData> custom({
    Expression<int>? code,
    Expression<String>? name,
    Expression<String>? valueType,
  }) {
    return RawValuesInsertable({
      if (code != null) 'code': code,
      if (name != null) 'name': name,
      if (valueType != null) 'value_type': valueType,
    });
  }

  FieldDictionaryCompanion copyWith({
    Value<int>? code,
    Value<String>? name,
    Value<String>? valueType,
  }) {
    return FieldDictionaryCompanion(
      code: code ?? this.code,
      name: name ?? this.name,
      valueType: valueType ?? this.valueType,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (code.present) {
      map['code'] = Variable<int>(code.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (valueType.present) {
      map['value_type'] = Variable<String>(valueType.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('FieldDictionaryCompanion(')
          ..write('code: $code, ')
          ..write('name: $name, ')
          ..write('valueType: $valueType')
          ..write(')'))
        .toString();
  }
}

class $NoteAttributesTable extends NoteAttributes
    with TableInfo<$NoteAttributesTable, NoteAttribute> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $NoteAttributesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _noteIdMeta = const VerificationMeta('noteId');
  @override
  late final GeneratedColumn<int> noteId = GeneratedColumn<int>(
    'note_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _fieldCodeMeta = const VerificationMeta(
    'fieldCode',
  );
  @override
  late final GeneratedColumn<int> fieldCode = GeneratedColumn<int>(
    'field_code',
    aliasedName,
    false,
    type: DriftSqlType.int,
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
  List<GeneratedColumn> get $columns => [noteId, fieldCode, value];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'note_attributes';
  @override
  VerificationContext validateIntegrity(
    Insertable<NoteAttribute> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('note_id')) {
      context.handle(
        _noteIdMeta,
        noteId.isAcceptableOrUnknown(data['note_id']!, _noteIdMeta),
      );
    } else if (isInserting) {
      context.missing(_noteIdMeta);
    }
    if (data.containsKey('field_code')) {
      context.handle(
        _fieldCodeMeta,
        fieldCode.isAcceptableOrUnknown(data['field_code']!, _fieldCodeMeta),
      );
    } else if (isInserting) {
      context.missing(_fieldCodeMeta);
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
  Set<GeneratedColumn> get $primaryKey => {noteId, fieldCode};
  @override
  NoteAttribute map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return NoteAttribute(
      noteId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}note_id'],
      )!,
      fieldCode: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}field_code'],
      )!,
      value: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}value'],
      )!,
    );
  }

  @override
  $NoteAttributesTable createAlias(String alias) {
    return $NoteAttributesTable(attachedDatabase, alias);
  }
}

class NoteAttribute extends DataClass implements Insertable<NoteAttribute> {
  final int noteId;
  final int fieldCode;
  final String value;
  const NoteAttribute({
    required this.noteId,
    required this.fieldCode,
    required this.value,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['note_id'] = Variable<int>(noteId);
    map['field_code'] = Variable<int>(fieldCode);
    map['value'] = Variable<String>(value);
    return map;
  }

  NoteAttributesCompanion toCompanion(bool nullToAbsent) {
    return NoteAttributesCompanion(
      noteId: Value(noteId),
      fieldCode: Value(fieldCode),
      value: Value(value),
    );
  }

  factory NoteAttribute.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return NoteAttribute(
      noteId: serializer.fromJson<int>(json['noteId']),
      fieldCode: serializer.fromJson<int>(json['fieldCode']),
      value: serializer.fromJson<String>(json['value']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'noteId': serializer.toJson<int>(noteId),
      'fieldCode': serializer.toJson<int>(fieldCode),
      'value': serializer.toJson<String>(value),
    };
  }

  NoteAttribute copyWith({int? noteId, int? fieldCode, String? value}) =>
      NoteAttribute(
        noteId: noteId ?? this.noteId,
        fieldCode: fieldCode ?? this.fieldCode,
        value: value ?? this.value,
      );
  NoteAttribute copyWithCompanion(NoteAttributesCompanion data) {
    return NoteAttribute(
      noteId: data.noteId.present ? data.noteId.value : this.noteId,
      fieldCode: data.fieldCode.present ? data.fieldCode.value : this.fieldCode,
      value: data.value.present ? data.value.value : this.value,
    );
  }

  @override
  String toString() {
    return (StringBuffer('NoteAttribute(')
          ..write('noteId: $noteId, ')
          ..write('fieldCode: $fieldCode, ')
          ..write('value: $value')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(noteId, fieldCode, value);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is NoteAttribute &&
          other.noteId == this.noteId &&
          other.fieldCode == this.fieldCode &&
          other.value == this.value);
}

class NoteAttributesCompanion extends UpdateCompanion<NoteAttribute> {
  final Value<int> noteId;
  final Value<int> fieldCode;
  final Value<String> value;
  final Value<int> rowid;
  const NoteAttributesCompanion({
    this.noteId = const Value.absent(),
    this.fieldCode = const Value.absent(),
    this.value = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  NoteAttributesCompanion.insert({
    required int noteId,
    required int fieldCode,
    required String value,
    this.rowid = const Value.absent(),
  }) : noteId = Value(noteId),
       fieldCode = Value(fieldCode),
       value = Value(value);
  static Insertable<NoteAttribute> custom({
    Expression<int>? noteId,
    Expression<int>? fieldCode,
    Expression<String>? value,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (noteId != null) 'note_id': noteId,
      if (fieldCode != null) 'field_code': fieldCode,
      if (value != null) 'value': value,
      if (rowid != null) 'rowid': rowid,
    });
  }

  NoteAttributesCompanion copyWith({
    Value<int>? noteId,
    Value<int>? fieldCode,
    Value<String>? value,
    Value<int>? rowid,
  }) {
    return NoteAttributesCompanion(
      noteId: noteId ?? this.noteId,
      fieldCode: fieldCode ?? this.fieldCode,
      value: value ?? this.value,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (noteId.present) {
      map['note_id'] = Variable<int>(noteId.value);
    }
    if (fieldCode.present) {
      map['field_code'] = Variable<int>(fieldCode.value);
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
    return (StringBuffer('NoteAttributesCompanion(')
          ..write('noteId: $noteId, ')
          ..write('fieldCode: $fieldCode, ')
          ..write('value: $value, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $OpJournalTable extends OpJournal
    with TableInfo<$OpJournalTable, OpJournalData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $OpJournalTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _seqMeta = const VerificationMeta('seq');
  @override
  late final GeneratedColumn<int> seq = GeneratedColumn<int>(
    'seq',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _deviceIdMeta = const VerificationMeta(
    'deviceId',
  );
  @override
  late final GeneratedColumn<Uint8List> deviceId = GeneratedColumn<Uint8List>(
    'device_id',
    aliasedName,
    false,
    type: DriftSqlType.blob,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _opTypeMeta = const VerificationMeta('opType');
  @override
  late final GeneratedColumn<String> opType = GeneratedColumn<String>(
    'op_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _entityUuidMeta = const VerificationMeta(
    'entityUuid',
  );
  @override
  late final GeneratedColumn<Uint8List> entityUuid = GeneratedColumn<Uint8List>(
    'entity_uuid',
    aliasedName,
    false,
    type: DriftSqlType.blob,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _payloadMeta = const VerificationMeta(
    'payload',
  );
  @override
  late final GeneratedColumn<String> payload = GeneratedColumn<String>(
    'payload',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('{}'),
  );
  static const VerificationMeta _txIdMeta = const VerificationMeta('txId');
  @override
  late final GeneratedColumn<String> txId = GeneratedColumn<String>(
    'tx_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    seq,
    deviceId,
    opType,
    entityUuid,
    payload,
    txId,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'op_journal';
  @override
  VerificationContext validateIntegrity(
    Insertable<OpJournalData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('seq')) {
      context.handle(
        _seqMeta,
        seq.isAcceptableOrUnknown(data['seq']!, _seqMeta),
      );
    }
    if (data.containsKey('device_id')) {
      context.handle(
        _deviceIdMeta,
        deviceId.isAcceptableOrUnknown(data['device_id']!, _deviceIdMeta),
      );
    } else if (isInserting) {
      context.missing(_deviceIdMeta);
    }
    if (data.containsKey('op_type')) {
      context.handle(
        _opTypeMeta,
        opType.isAcceptableOrUnknown(data['op_type']!, _opTypeMeta),
      );
    } else if (isInserting) {
      context.missing(_opTypeMeta);
    }
    if (data.containsKey('entity_uuid')) {
      context.handle(
        _entityUuidMeta,
        entityUuid.isAcceptableOrUnknown(data['entity_uuid']!, _entityUuidMeta),
      );
    } else if (isInserting) {
      context.missing(_entityUuidMeta);
    }
    if (data.containsKey('payload')) {
      context.handle(
        _payloadMeta,
        payload.isAcceptableOrUnknown(data['payload']!, _payloadMeta),
      );
    }
    if (data.containsKey('tx_id')) {
      context.handle(
        _txIdMeta,
        txId.isAcceptableOrUnknown(data['tx_id']!, _txIdMeta),
      );
    } else if (isInserting) {
      context.missing(_txIdMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {seq};
  @override
  OpJournalData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return OpJournalData(
      seq: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}seq'],
      )!,
      deviceId: attachedDatabase.typeMapping.read(
        DriftSqlType.blob,
        data['${effectivePrefix}device_id'],
      )!,
      opType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}op_type'],
      )!,
      entityUuid: attachedDatabase.typeMapping.read(
        DriftSqlType.blob,
        data['${effectivePrefix}entity_uuid'],
      )!,
      payload: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload'],
      )!,
      txId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}tx_id'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $OpJournalTable createAlias(String alias) {
    return $OpJournalTable(attachedDatabase, alias);
  }
}

class OpJournalData extends DataClass implements Insertable<OpJournalData> {
  final int seq;
  final Uint8List deviceId;
  final String opType;
  final Uint8List entityUuid;
  final String payload;
  final String txId;
  final DateTime createdAt;
  const OpJournalData({
    required this.seq,
    required this.deviceId,
    required this.opType,
    required this.entityUuid,
    required this.payload,
    required this.txId,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['seq'] = Variable<int>(seq);
    map['device_id'] = Variable<Uint8List>(deviceId);
    map['op_type'] = Variable<String>(opType);
    map['entity_uuid'] = Variable<Uint8List>(entityUuid);
    map['payload'] = Variable<String>(payload);
    map['tx_id'] = Variable<String>(txId);
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  OpJournalCompanion toCompanion(bool nullToAbsent) {
    return OpJournalCompanion(
      seq: Value(seq),
      deviceId: Value(deviceId),
      opType: Value(opType),
      entityUuid: Value(entityUuid),
      payload: Value(payload),
      txId: Value(txId),
      createdAt: Value(createdAt),
    );
  }

  factory OpJournalData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return OpJournalData(
      seq: serializer.fromJson<int>(json['seq']),
      deviceId: serializer.fromJson<Uint8List>(json['deviceId']),
      opType: serializer.fromJson<String>(json['opType']),
      entityUuid: serializer.fromJson<Uint8List>(json['entityUuid']),
      payload: serializer.fromJson<String>(json['payload']),
      txId: serializer.fromJson<String>(json['txId']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'seq': serializer.toJson<int>(seq),
      'deviceId': serializer.toJson<Uint8List>(deviceId),
      'opType': serializer.toJson<String>(opType),
      'entityUuid': serializer.toJson<Uint8List>(entityUuid),
      'payload': serializer.toJson<String>(payload),
      'txId': serializer.toJson<String>(txId),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  OpJournalData copyWith({
    int? seq,
    Uint8List? deviceId,
    String? opType,
    Uint8List? entityUuid,
    String? payload,
    String? txId,
    DateTime? createdAt,
  }) => OpJournalData(
    seq: seq ?? this.seq,
    deviceId: deviceId ?? this.deviceId,
    opType: opType ?? this.opType,
    entityUuid: entityUuid ?? this.entityUuid,
    payload: payload ?? this.payload,
    txId: txId ?? this.txId,
    createdAt: createdAt ?? this.createdAt,
  );
  OpJournalData copyWithCompanion(OpJournalCompanion data) {
    return OpJournalData(
      seq: data.seq.present ? data.seq.value : this.seq,
      deviceId: data.deviceId.present ? data.deviceId.value : this.deviceId,
      opType: data.opType.present ? data.opType.value : this.opType,
      entityUuid: data.entityUuid.present
          ? data.entityUuid.value
          : this.entityUuid,
      payload: data.payload.present ? data.payload.value : this.payload,
      txId: data.txId.present ? data.txId.value : this.txId,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('OpJournalData(')
          ..write('seq: $seq, ')
          ..write('deviceId: $deviceId, ')
          ..write('opType: $opType, ')
          ..write('entityUuid: $entityUuid, ')
          ..write('payload: $payload, ')
          ..write('txId: $txId, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    seq,
    $driftBlobEquality.hash(deviceId),
    opType,
    $driftBlobEquality.hash(entityUuid),
    payload,
    txId,
    createdAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is OpJournalData &&
          other.seq == this.seq &&
          $driftBlobEquality.equals(other.deviceId, this.deviceId) &&
          other.opType == this.opType &&
          $driftBlobEquality.equals(other.entityUuid, this.entityUuid) &&
          other.payload == this.payload &&
          other.txId == this.txId &&
          other.createdAt == this.createdAt);
}

class OpJournalCompanion extends UpdateCompanion<OpJournalData> {
  final Value<int> seq;
  final Value<Uint8List> deviceId;
  final Value<String> opType;
  final Value<Uint8List> entityUuid;
  final Value<String> payload;
  final Value<String> txId;
  final Value<DateTime> createdAt;
  const OpJournalCompanion({
    this.seq = const Value.absent(),
    this.deviceId = const Value.absent(),
    this.opType = const Value.absent(),
    this.entityUuid = const Value.absent(),
    this.payload = const Value.absent(),
    this.txId = const Value.absent(),
    this.createdAt = const Value.absent(),
  });
  OpJournalCompanion.insert({
    this.seq = const Value.absent(),
    required Uint8List deviceId,
    required String opType,
    required Uint8List entityUuid,
    this.payload = const Value.absent(),
    required String txId,
    required DateTime createdAt,
  }) : deviceId = Value(deviceId),
       opType = Value(opType),
       entityUuid = Value(entityUuid),
       txId = Value(txId),
       createdAt = Value(createdAt);
  static Insertable<OpJournalData> custom({
    Expression<int>? seq,
    Expression<Uint8List>? deviceId,
    Expression<String>? opType,
    Expression<Uint8List>? entityUuid,
    Expression<String>? payload,
    Expression<String>? txId,
    Expression<DateTime>? createdAt,
  }) {
    return RawValuesInsertable({
      if (seq != null) 'seq': seq,
      if (deviceId != null) 'device_id': deviceId,
      if (opType != null) 'op_type': opType,
      if (entityUuid != null) 'entity_uuid': entityUuid,
      if (payload != null) 'payload': payload,
      if (txId != null) 'tx_id': txId,
      if (createdAt != null) 'created_at': createdAt,
    });
  }

  OpJournalCompanion copyWith({
    Value<int>? seq,
    Value<Uint8List>? deviceId,
    Value<String>? opType,
    Value<Uint8List>? entityUuid,
    Value<String>? payload,
    Value<String>? txId,
    Value<DateTime>? createdAt,
  }) {
    return OpJournalCompanion(
      seq: seq ?? this.seq,
      deviceId: deviceId ?? this.deviceId,
      opType: opType ?? this.opType,
      entityUuid: entityUuid ?? this.entityUuid,
      payload: payload ?? this.payload,
      txId: txId ?? this.txId,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (seq.present) {
      map['seq'] = Variable<int>(seq.value);
    }
    if (deviceId.present) {
      map['device_id'] = Variable<Uint8List>(deviceId.value);
    }
    if (opType.present) {
      map['op_type'] = Variable<String>(opType.value);
    }
    if (entityUuid.present) {
      map['entity_uuid'] = Variable<Uint8List>(entityUuid.value);
    }
    if (payload.present) {
      map['payload'] = Variable<String>(payload.value);
    }
    if (txId.present) {
      map['tx_id'] = Variable<String>(txId.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('OpJournalCompanion(')
          ..write('seq: $seq, ')
          ..write('deviceId: $deviceId, ')
          ..write('opType: $opType, ')
          ..write('entityUuid: $entityUuid, ')
          ..write('payload: $payload, ')
          ..write('txId: $txId, ')
          ..write('createdAt: $createdAt')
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
}

class Setting extends DataClass implements Insertable<Setting> {
  final String key;
  final String value;
  const Setting({required this.key, required this.value});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['key'] = Variable<String>(key);
    map['value'] = Variable<String>(value);
    return map;
  }

  SettingsCompanion toCompanion(bool nullToAbsent) {
    return SettingsCompanion(key: Value(key), value: Value(value));
  }

  factory Setting.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Setting(
      key: serializer.fromJson<String>(json['key']),
      value: serializer.fromJson<String>(json['value']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'key': serializer.toJson<String>(key),
      'value': serializer.toJson<String>(value),
    };
  }

  Setting copyWith({String? key, String? value}) =>
      Setting(key: key ?? this.key, value: value ?? this.value);
  Setting copyWithCompanion(SettingsCompanion data) {
    return Setting(
      key: data.key.present ? data.key.value : this.key,
      value: data.value.present ? data.value.value : this.value,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Setting(')
          ..write('key: $key, ')
          ..write('value: $value')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(key, value);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Setting && other.key == this.key && other.value == this.value);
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

class $NoteCompletionsTable extends NoteCompletions
    with TableInfo<$NoteCompletionsTable, NoteCompletion> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $NoteCompletionsTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _noteIdMeta = const VerificationMeta('noteId');
  @override
  late final GeneratedColumn<int> noteId = GeneratedColumn<int>(
    'note_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _doneAtMeta = const VerificationMeta('doneAt');
  @override
  late final GeneratedColumn<DateTime> doneAt = GeneratedColumn<DateTime>(
    'done_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _valueMeta = const VerificationMeta('value');
  @override
  late final GeneratedColumn<int> value = GeneratedColumn<int>(
    'value',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deadlineDateMeta = const VerificationMeta(
    'deadlineDate',
  );
  @override
  late final GeneratedColumn<String> deadlineDate = GeneratedColumn<String>(
    'deadline_date',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    noteId,
    doneAt,
    createdAt,
    value,
    deadlineDate,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'note_completions';
  @override
  VerificationContext validateIntegrity(
    Insertable<NoteCompletion> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('note_id')) {
      context.handle(
        _noteIdMeta,
        noteId.isAcceptableOrUnknown(data['note_id']!, _noteIdMeta),
      );
    } else if (isInserting) {
      context.missing(_noteIdMeta);
    }
    if (data.containsKey('done_at')) {
      context.handle(
        _doneAtMeta,
        doneAt.isAcceptableOrUnknown(data['done_at']!, _doneAtMeta),
      );
    } else if (isInserting) {
      context.missing(_doneAtMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('value')) {
      context.handle(
        _valueMeta,
        value.isAcceptableOrUnknown(data['value']!, _valueMeta),
      );
    } else if (isInserting) {
      context.missing(_valueMeta);
    }
    if (data.containsKey('deadline_date')) {
      context.handle(
        _deadlineDateMeta,
        deadlineDate.isAcceptableOrUnknown(
          data['deadline_date']!,
          _deadlineDateMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_deadlineDateMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  NoteCompletion map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return NoteCompletion(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      noteId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}note_id'],
      )!,
      doneAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}done_at'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      value: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}value'],
      )!,
      deadlineDate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}deadline_date'],
      )!,
    );
  }

  @override
  $NoteCompletionsTable createAlias(String alias) {
    return $NoteCompletionsTable(attachedDatabase, alias);
  }
}

class NoteCompletion extends DataClass implements Insertable<NoteCompletion> {
  final int id;
  final int noteId;
  final DateTime doneAt;
  final DateTime createdAt;

  /// Закодированное значение отметки: 1 = пропуск, 2 = «да»,
  /// numeric-привычки — значение × 1000.
  final int value;

  /// Дата, ЗА КОТОРУЮ отметка (может быть в прошлом — задним числом);
  /// без времени, хранится как ISO-дата.
  final String deadlineDate;
  const NoteCompletion({
    required this.id,
    required this.noteId,
    required this.doneAt,
    required this.createdAt,
    required this.value,
    required this.deadlineDate,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['note_id'] = Variable<int>(noteId);
    map['done_at'] = Variable<DateTime>(doneAt);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['value'] = Variable<int>(value);
    map['deadline_date'] = Variable<String>(deadlineDate);
    return map;
  }

  NoteCompletionsCompanion toCompanion(bool nullToAbsent) {
    return NoteCompletionsCompanion(
      id: Value(id),
      noteId: Value(noteId),
      doneAt: Value(doneAt),
      createdAt: Value(createdAt),
      value: Value(value),
      deadlineDate: Value(deadlineDate),
    );
  }

  factory NoteCompletion.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return NoteCompletion(
      id: serializer.fromJson<int>(json['id']),
      noteId: serializer.fromJson<int>(json['noteId']),
      doneAt: serializer.fromJson<DateTime>(json['doneAt']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      value: serializer.fromJson<int>(json['value']),
      deadlineDate: serializer.fromJson<String>(json['deadlineDate']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'noteId': serializer.toJson<int>(noteId),
      'doneAt': serializer.toJson<DateTime>(doneAt),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'value': serializer.toJson<int>(value),
      'deadlineDate': serializer.toJson<String>(deadlineDate),
    };
  }

  NoteCompletion copyWith({
    int? id,
    int? noteId,
    DateTime? doneAt,
    DateTime? createdAt,
    int? value,
    String? deadlineDate,
  }) => NoteCompletion(
    id: id ?? this.id,
    noteId: noteId ?? this.noteId,
    doneAt: doneAt ?? this.doneAt,
    createdAt: createdAt ?? this.createdAt,
    value: value ?? this.value,
    deadlineDate: deadlineDate ?? this.deadlineDate,
  );
  NoteCompletion copyWithCompanion(NoteCompletionsCompanion data) {
    return NoteCompletion(
      id: data.id.present ? data.id.value : this.id,
      noteId: data.noteId.present ? data.noteId.value : this.noteId,
      doneAt: data.doneAt.present ? data.doneAt.value : this.doneAt,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      value: data.value.present ? data.value.value : this.value,
      deadlineDate: data.deadlineDate.present
          ? data.deadlineDate.value
          : this.deadlineDate,
    );
  }

  @override
  String toString() {
    return (StringBuffer('NoteCompletion(')
          ..write('id: $id, ')
          ..write('noteId: $noteId, ')
          ..write('doneAt: $doneAt, ')
          ..write('createdAt: $createdAt, ')
          ..write('value: $value, ')
          ..write('deadlineDate: $deadlineDate')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, noteId, doneAt, createdAt, value, deadlineDate);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is NoteCompletion &&
          other.id == this.id &&
          other.noteId == this.noteId &&
          other.doneAt == this.doneAt &&
          other.createdAt == this.createdAt &&
          other.value == this.value &&
          other.deadlineDate == this.deadlineDate);
}

class NoteCompletionsCompanion extends UpdateCompanion<NoteCompletion> {
  final Value<int> id;
  final Value<int> noteId;
  final Value<DateTime> doneAt;
  final Value<DateTime> createdAt;
  final Value<int> value;
  final Value<String> deadlineDate;
  const NoteCompletionsCompanion({
    this.id = const Value.absent(),
    this.noteId = const Value.absent(),
    this.doneAt = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.value = const Value.absent(),
    this.deadlineDate = const Value.absent(),
  });
  NoteCompletionsCompanion.insert({
    this.id = const Value.absent(),
    required int noteId,
    required DateTime doneAt,
    required DateTime createdAt,
    required int value,
    required String deadlineDate,
  }) : noteId = Value(noteId),
       doneAt = Value(doneAt),
       createdAt = Value(createdAt),
       value = Value(value),
       deadlineDate = Value(deadlineDate);
  static Insertable<NoteCompletion> custom({
    Expression<int>? id,
    Expression<int>? noteId,
    Expression<DateTime>? doneAt,
    Expression<DateTime>? createdAt,
    Expression<int>? value,
    Expression<String>? deadlineDate,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (noteId != null) 'note_id': noteId,
      if (doneAt != null) 'done_at': doneAt,
      if (createdAt != null) 'created_at': createdAt,
      if (value != null) 'value': value,
      if (deadlineDate != null) 'deadline_date': deadlineDate,
    });
  }

  NoteCompletionsCompanion copyWith({
    Value<int>? id,
    Value<int>? noteId,
    Value<DateTime>? doneAt,
    Value<DateTime>? createdAt,
    Value<int>? value,
    Value<String>? deadlineDate,
  }) {
    return NoteCompletionsCompanion(
      id: id ?? this.id,
      noteId: noteId ?? this.noteId,
      doneAt: doneAt ?? this.doneAt,
      createdAt: createdAt ?? this.createdAt,
      value: value ?? this.value,
      deadlineDate: deadlineDate ?? this.deadlineDate,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (noteId.present) {
      map['note_id'] = Variable<int>(noteId.value);
    }
    if (doneAt.present) {
      map['done_at'] = Variable<DateTime>(doneAt.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (value.present) {
      map['value'] = Variable<int>(value.value);
    }
    if (deadlineDate.present) {
      map['deadline_date'] = Variable<String>(deadlineDate.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('NoteCompletionsCompanion(')
          ..write('id: $id, ')
          ..write('noteId: $noteId, ')
          ..write('doneAt: $doneAt, ')
          ..write('createdAt: $createdAt, ')
          ..write('value: $value, ')
          ..write('deadlineDate: $deadlineDate')
          ..write(')'))
        .toString();
  }
}

class $FolderAliasesTable extends FolderAliases
    with TableInfo<$FolderAliasesTable, FolderAlias> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $FolderAliasesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _isEnabledMeta = const VerificationMeta(
    'isEnabled',
  );
  @override
  late final GeneratedColumn<bool> isEnabled = GeneratedColumn<bool>(
    'is_enabled',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_enabled" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [name, isEnabled, createdAt, updatedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'folder_aliases';
  @override
  VerificationContext validateIntegrity(
    Insertable<FolderAlias> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('is_enabled')) {
      context.handle(
        _isEnabledMeta,
        isEnabled.isAcceptableOrUnknown(data['is_enabled']!, _isEnabledMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {name};
  @override
  FolderAlias map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return FolderAlias(
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      isEnabled: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_enabled'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $FolderAliasesTable createAlias(String alias) {
    return $FolderAliasesTable(attachedDatabase, alias);
  }
}

class FolderAlias extends DataClass implements Insertable<FolderAlias> {
  final String name;

  /// Задел на будущее: включать/выключать алиас, не удаляя.
  /// В Э1 не используется — всегда включён.
  final bool isEnabled;
  final DateTime createdAt;
  final DateTime updatedAt;
  const FolderAlias({
    required this.name,
    required this.isEnabled,
    required this.createdAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['name'] = Variable<String>(name);
    map['is_enabled'] = Variable<bool>(isEnabled);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  FolderAliasesCompanion toCompanion(bool nullToAbsent) {
    return FolderAliasesCompanion(
      name: Value(name),
      isEnabled: Value(isEnabled),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory FolderAlias.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return FolderAlias(
      name: serializer.fromJson<String>(json['name']),
      isEnabled: serializer.fromJson<bool>(json['isEnabled']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'name': serializer.toJson<String>(name),
      'isEnabled': serializer.toJson<bool>(isEnabled),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  FolderAlias copyWith({
    String? name,
    bool? isEnabled,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) => FolderAlias(
    name: name ?? this.name,
    isEnabled: isEnabled ?? this.isEnabled,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  FolderAlias copyWithCompanion(FolderAliasesCompanion data) {
    return FolderAlias(
      name: data.name.present ? data.name.value : this.name,
      isEnabled: data.isEnabled.present ? data.isEnabled.value : this.isEnabled,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('FolderAlias(')
          ..write('name: $name, ')
          ..write('isEnabled: $isEnabled, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(name, isEnabled, createdAt, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is FolderAlias &&
          other.name == this.name &&
          other.isEnabled == this.isEnabled &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class FolderAliasesCompanion extends UpdateCompanion<FolderAlias> {
  final Value<String> name;
  final Value<bool> isEnabled;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const FolderAliasesCompanion({
    this.name = const Value.absent(),
    this.isEnabled = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  FolderAliasesCompanion.insert({
    required String name,
    this.isEnabled = const Value.absent(),
    required DateTime createdAt,
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : name = Value(name),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<FolderAlias> custom({
    Expression<String>? name,
    Expression<bool>? isEnabled,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (name != null) 'name': name,
      if (isEnabled != null) 'is_enabled': isEnabled,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  FolderAliasesCompanion copyWith({
    Value<String>? name,
    Value<bool>? isEnabled,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return FolderAliasesCompanion(
      name: name ?? this.name,
      isEnabled: isEnabled ?? this.isEnabled,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (isEnabled.present) {
      map['is_enabled'] = Variable<bool>(isEnabled.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('FolderAliasesCompanion(')
          ..write('name: $name, ')
          ..write('isEnabled: $isEnabled, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $FilesStatesTable extends FilesStates
    with TableInfo<$FilesStatesTable, FileState> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $FilesStatesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _fileKeyMeta = const VerificationMeta(
    'fileKey',
  );
  @override
  late final GeneratedColumn<String> fileKey = GeneratedColumn<String>(
    'file_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _fileHashMeta = const VerificationMeta(
    'fileHash',
  );
  @override
  late final GeneratedColumn<String> fileHash = GeneratedColumn<String>(
    'file_hash',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _descriptionMeta = const VerificationMeta(
    'description',
  );
  @override
  late final GeneratedColumn<String> description = GeneratedColumn<String>(
    'description',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _ratingMeta = const VerificationMeta('rating');
  @override
  late final GeneratedColumn<int> rating = GeneratedColumn<int>(
    'rating',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _stateJsonMeta = const VerificationMeta(
    'stateJson',
  );
  @override
  late final GeneratedColumn<String> stateJson = GeneratedColumn<String>(
    'state_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('{}'),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    fileKey,
    fileHash,
    title,
    description,
    rating,
    stateJson,
    createdAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'files_states';
  @override
  VerificationContext validateIntegrity(
    Insertable<FileState> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('file_key')) {
      context.handle(
        _fileKeyMeta,
        fileKey.isAcceptableOrUnknown(data['file_key']!, _fileKeyMeta),
      );
    } else if (isInserting) {
      context.missing(_fileKeyMeta);
    }
    if (data.containsKey('file_hash')) {
      context.handle(
        _fileHashMeta,
        fileHash.isAcceptableOrUnknown(data['file_hash']!, _fileHashMeta),
      );
    } else if (isInserting) {
      context.missing(_fileHashMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    }
    if (data.containsKey('description')) {
      context.handle(
        _descriptionMeta,
        description.isAcceptableOrUnknown(
          data['description']!,
          _descriptionMeta,
        ),
      );
    }
    if (data.containsKey('rating')) {
      context.handle(
        _ratingMeta,
        rating.isAcceptableOrUnknown(data['rating']!, _ratingMeta),
      );
    }
    if (data.containsKey('state_json')) {
      context.handle(
        _stateJsonMeta,
        stateJson.isAcceptableOrUnknown(data['state_json']!, _stateJsonMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {fileKey};
  @override
  FileState map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return FileState(
      fileKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}file_key'],
      )!,
      fileHash: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}file_hash'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      ),
      description: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}description'],
      ),
      rating: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}rating'],
      )!,
      stateJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}state_json'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $FilesStatesTable createAlias(String alias) {
    return $FilesStatesTable(attachedDatabase, alias);
  }
}

class FileState extends DataClass implements Insertable<FileState> {
  final String fileKey;

  /// Отпечаток файла «размер:hex» (FileFingerprint.key) — кто есть кто.
  /// Индекс по нему: открытие ищет состояние по отпечатку, а не по пути.
  final String fileHash;

  /// Правленное пользователем название; null — показываем имя файла.
  final String? title;

  /// Описание файла своими словами (о книге — заметка читателя);
  /// null — описания нет.
  final String? description;

  /// Оценка звёздами 0–5 (0 — не оценивалась).
  final int rating;

  /// Позиция чтения и кэши — JSON (см. класс выше).
  final String stateJson;
  final DateTime createdAt;
  final DateTime updatedAt;
  const FileState({
    required this.fileKey,
    required this.fileHash,
    this.title,
    this.description,
    required this.rating,
    required this.stateJson,
    required this.createdAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['file_key'] = Variable<String>(fileKey);
    map['file_hash'] = Variable<String>(fileHash);
    if (!nullToAbsent || title != null) {
      map['title'] = Variable<String>(title);
    }
    if (!nullToAbsent || description != null) {
      map['description'] = Variable<String>(description);
    }
    map['rating'] = Variable<int>(rating);
    map['state_json'] = Variable<String>(stateJson);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  FilesStatesCompanion toCompanion(bool nullToAbsent) {
    return FilesStatesCompanion(
      fileKey: Value(fileKey),
      fileHash: Value(fileHash),
      title: title == null && nullToAbsent
          ? const Value.absent()
          : Value(title),
      description: description == null && nullToAbsent
          ? const Value.absent()
          : Value(description),
      rating: Value(rating),
      stateJson: Value(stateJson),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory FileState.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return FileState(
      fileKey: serializer.fromJson<String>(json['fileKey']),
      fileHash: serializer.fromJson<String>(json['fileHash']),
      title: serializer.fromJson<String?>(json['title']),
      description: serializer.fromJson<String?>(json['description']),
      rating: serializer.fromJson<int>(json['rating']),
      stateJson: serializer.fromJson<String>(json['stateJson']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'fileKey': serializer.toJson<String>(fileKey),
      'fileHash': serializer.toJson<String>(fileHash),
      'title': serializer.toJson<String?>(title),
      'description': serializer.toJson<String?>(description),
      'rating': serializer.toJson<int>(rating),
      'stateJson': serializer.toJson<String>(stateJson),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  FileState copyWith({
    String? fileKey,
    String? fileHash,
    Value<String?> title = const Value.absent(),
    Value<String?> description = const Value.absent(),
    int? rating,
    String? stateJson,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) => FileState(
    fileKey: fileKey ?? this.fileKey,
    fileHash: fileHash ?? this.fileHash,
    title: title.present ? title.value : this.title,
    description: description.present ? description.value : this.description,
    rating: rating ?? this.rating,
    stateJson: stateJson ?? this.stateJson,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  FileState copyWithCompanion(FilesStatesCompanion data) {
    return FileState(
      fileKey: data.fileKey.present ? data.fileKey.value : this.fileKey,
      fileHash: data.fileHash.present ? data.fileHash.value : this.fileHash,
      title: data.title.present ? data.title.value : this.title,
      description: data.description.present
          ? data.description.value
          : this.description,
      rating: data.rating.present ? data.rating.value : this.rating,
      stateJson: data.stateJson.present ? data.stateJson.value : this.stateJson,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('FileState(')
          ..write('fileKey: $fileKey, ')
          ..write('fileHash: $fileHash, ')
          ..write('title: $title, ')
          ..write('description: $description, ')
          ..write('rating: $rating, ')
          ..write('stateJson: $stateJson, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    fileKey,
    fileHash,
    title,
    description,
    rating,
    stateJson,
    createdAt,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is FileState &&
          other.fileKey == this.fileKey &&
          other.fileHash == this.fileHash &&
          other.title == this.title &&
          other.description == this.description &&
          other.rating == this.rating &&
          other.stateJson == this.stateJson &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class FilesStatesCompanion extends UpdateCompanion<FileState> {
  final Value<String> fileKey;
  final Value<String> fileHash;
  final Value<String?> title;
  final Value<String?> description;
  final Value<int> rating;
  final Value<String> stateJson;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const FilesStatesCompanion({
    this.fileKey = const Value.absent(),
    this.fileHash = const Value.absent(),
    this.title = const Value.absent(),
    this.description = const Value.absent(),
    this.rating = const Value.absent(),
    this.stateJson = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  FilesStatesCompanion.insert({
    required String fileKey,
    required String fileHash,
    this.title = const Value.absent(),
    this.description = const Value.absent(),
    this.rating = const Value.absent(),
    this.stateJson = const Value.absent(),
    required DateTime createdAt,
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : fileKey = Value(fileKey),
       fileHash = Value(fileHash),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<FileState> custom({
    Expression<String>? fileKey,
    Expression<String>? fileHash,
    Expression<String>? title,
    Expression<String>? description,
    Expression<int>? rating,
    Expression<String>? stateJson,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (fileKey != null) 'file_key': fileKey,
      if (fileHash != null) 'file_hash': fileHash,
      if (title != null) 'title': title,
      if (description != null) 'description': description,
      if (rating != null) 'rating': rating,
      if (stateJson != null) 'state_json': stateJson,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  FilesStatesCompanion copyWith({
    Value<String>? fileKey,
    Value<String>? fileHash,
    Value<String?>? title,
    Value<String?>? description,
    Value<int>? rating,
    Value<String>? stateJson,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return FilesStatesCompanion(
      fileKey: fileKey ?? this.fileKey,
      fileHash: fileHash ?? this.fileHash,
      title: title ?? this.title,
      description: description ?? this.description,
      rating: rating ?? this.rating,
      stateJson: stateJson ?? this.stateJson,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (fileKey.present) {
      map['file_key'] = Variable<String>(fileKey.value);
    }
    if (fileHash.present) {
      map['file_hash'] = Variable<String>(fileHash.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (description.present) {
      map['description'] = Variable<String>(description.value);
    }
    if (rating.present) {
      map['rating'] = Variable<int>(rating.value);
    }
    if (stateJson.present) {
      map['state_json'] = Variable<String>(stateJson.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('FilesStatesCompanion(')
          ..write('fileKey: $fileKey, ')
          ..write('fileHash: $fileHash, ')
          ..write('title: $title, ')
          ..write('description: $description, ')
          ..write('rating: $rating, ')
          ..write('stateJson: $stateJson, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $DrawingPreviewsTable extends DrawingPreviews
    with TableInfo<$DrawingPreviewsTable, DrawingPreview> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DrawingPreviewsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _noteUuidMeta = const VerificationMeta(
    'noteUuid',
  );
  @override
  late final GeneratedColumn<Uint8List> noteUuid = GeneratedColumn<Uint8List>(
    'note_uuid',
    aliasedName,
    false,
    type: DriftSqlType.blob,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _pngMeta = const VerificationMeta('png');
  @override
  late final GeneratedColumn<Uint8List> png = GeneratedColumn<Uint8List>(
    'png',
    aliasedName,
    false,
    type: DriftSqlType.blob,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [noteUuid, png, updatedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'drawing_previews';
  @override
  VerificationContext validateIntegrity(
    Insertable<DrawingPreview> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('note_uuid')) {
      context.handle(
        _noteUuidMeta,
        noteUuid.isAcceptableOrUnknown(data['note_uuid']!, _noteUuidMeta),
      );
    } else if (isInserting) {
      context.missing(_noteUuidMeta);
    }
    if (data.containsKey('png')) {
      context.handle(
        _pngMeta,
        png.isAcceptableOrUnknown(data['png']!, _pngMeta),
      );
    } else if (isInserting) {
      context.missing(_pngMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {noteUuid};
  @override
  DrawingPreview map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DrawingPreview(
      noteUuid: attachedDatabase.typeMapping.read(
        DriftSqlType.blob,
        data['${effectivePrefix}note_uuid'],
      )!,
      png: attachedDatabase.typeMapping.read(
        DriftSqlType.blob,
        data['${effectivePrefix}png'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $DrawingPreviewsTable createAlias(String alias) {
    return $DrawingPreviewsTable(attachedDatabase, alias);
  }
}

class DrawingPreview extends DataClass implements Insertable<DrawingPreview> {
  final Uint8List noteUuid;

  /// PNG-картинка сцены рисунка.
  final Uint8List png;
  final DateTime updatedAt;
  const DrawingPreview({
    required this.noteUuid,
    required this.png,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['note_uuid'] = Variable<Uint8List>(noteUuid);
    map['png'] = Variable<Uint8List>(png);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  DrawingPreviewsCompanion toCompanion(bool nullToAbsent) {
    return DrawingPreviewsCompanion(
      noteUuid: Value(noteUuid),
      png: Value(png),
      updatedAt: Value(updatedAt),
    );
  }

  factory DrawingPreview.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DrawingPreview(
      noteUuid: serializer.fromJson<Uint8List>(json['noteUuid']),
      png: serializer.fromJson<Uint8List>(json['png']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'noteUuid': serializer.toJson<Uint8List>(noteUuid),
      'png': serializer.toJson<Uint8List>(png),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  DrawingPreview copyWith({
    Uint8List? noteUuid,
    Uint8List? png,
    DateTime? updatedAt,
  }) => DrawingPreview(
    noteUuid: noteUuid ?? this.noteUuid,
    png: png ?? this.png,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  DrawingPreview copyWithCompanion(DrawingPreviewsCompanion data) {
    return DrawingPreview(
      noteUuid: data.noteUuid.present ? data.noteUuid.value : this.noteUuid,
      png: data.png.present ? data.png.value : this.png,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DrawingPreview(')
          ..write('noteUuid: $noteUuid, ')
          ..write('png: $png, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    $driftBlobEquality.hash(noteUuid),
    $driftBlobEquality.hash(png),
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DrawingPreview &&
          $driftBlobEquality.equals(other.noteUuid, this.noteUuid) &&
          $driftBlobEquality.equals(other.png, this.png) &&
          other.updatedAt == this.updatedAt);
}

class DrawingPreviewsCompanion extends UpdateCompanion<DrawingPreview> {
  final Value<Uint8List> noteUuid;
  final Value<Uint8List> png;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const DrawingPreviewsCompanion({
    this.noteUuid = const Value.absent(),
    this.png = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  DrawingPreviewsCompanion.insert({
    required Uint8List noteUuid,
    required Uint8List png,
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : noteUuid = Value(noteUuid),
       png = Value(png),
       updatedAt = Value(updatedAt);
  static Insertable<DrawingPreview> custom({
    Expression<Uint8List>? noteUuid,
    Expression<Uint8List>? png,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (noteUuid != null) 'note_uuid': noteUuid,
      if (png != null) 'png': png,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  DrawingPreviewsCompanion copyWith({
    Value<Uint8List>? noteUuid,
    Value<Uint8List>? png,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return DrawingPreviewsCompanion(
      noteUuid: noteUuid ?? this.noteUuid,
      png: png ?? this.png,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (noteUuid.present) {
      map['note_uuid'] = Variable<Uint8List>(noteUuid.value);
    }
    if (png.present) {
      map['png'] = Variable<Uint8List>(png.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('DrawingPreviewsCompanion(')
          ..write('noteUuid: $noteUuid, ')
          ..write('png: $png, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CalendarLayersTable extends CalendarLayers
    with TableInfo<$CalendarLayersTable, CalendarLayerRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CalendarLayersTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _uuidMeta = const VerificationMeta('uuid');
  @override
  late final GeneratedColumn<Uint8List> uuid = GeneratedColumn<Uint8List>(
    'uuid',
    aliasedName,
    false,
    type: DriftSqlType.blob,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _sortKeyMeta = const VerificationMeta(
    'sortKey',
  );
  @override
  late final GeneratedColumn<String> sortKey = GeneratedColumn<String>(
    'sort_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('V'),
  );
  static const VerificationMeta _boldMeta = const VerificationMeta('bold');
  @override
  late final GeneratedColumn<bool> bold = GeneratedColumn<bool>(
    'bold',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("bold" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _textColorMeta = const VerificationMeta(
    'textColor',
  );
  @override
  late final GeneratedColumn<String> textColor = GeneratedColumn<String>(
    'text_color',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _backgroundColorMeta = const VerificationMeta(
    'backgroundColor',
  );
  @override
  late final GeneratedColumn<String> backgroundColor = GeneratedColumn<String>(
    'background_color',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _showAsBadgeMeta = const VerificationMeta(
    'showAsBadge',
  );
  @override
  late final GeneratedColumn<bool> showAsBadge = GeneratedColumn<bool>(
    'show_as_badge',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("show_as_badge" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _iconMeta = const VerificationMeta('icon');
  @override
  late final GeneratedColumn<String> icon = GeneratedColumn<String>(
    'icon',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('circle'),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    uuid,
    name,
    sortKey,
    bold,
    textColor,
    backgroundColor,
    showAsBadge,
    icon,
    createdAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'calendar_layers';
  @override
  VerificationContext validateIntegrity(
    Insertable<CalendarLayerRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('uuid')) {
      context.handle(
        _uuidMeta,
        uuid.isAcceptableOrUnknown(data['uuid']!, _uuidMeta),
      );
    } else if (isInserting) {
      context.missing(_uuidMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    }
    if (data.containsKey('sort_key')) {
      context.handle(
        _sortKeyMeta,
        sortKey.isAcceptableOrUnknown(data['sort_key']!, _sortKeyMeta),
      );
    }
    if (data.containsKey('bold')) {
      context.handle(
        _boldMeta,
        bold.isAcceptableOrUnknown(data['bold']!, _boldMeta),
      );
    }
    if (data.containsKey('text_color')) {
      context.handle(
        _textColorMeta,
        textColor.isAcceptableOrUnknown(data['text_color']!, _textColorMeta),
      );
    }
    if (data.containsKey('background_color')) {
      context.handle(
        _backgroundColorMeta,
        backgroundColor.isAcceptableOrUnknown(
          data['background_color']!,
          _backgroundColorMeta,
        ),
      );
    }
    if (data.containsKey('show_as_badge')) {
      context.handle(
        _showAsBadgeMeta,
        showAsBadge.isAcceptableOrUnknown(
          data['show_as_badge']!,
          _showAsBadgeMeta,
        ),
      );
    }
    if (data.containsKey('icon')) {
      context.handle(
        _iconMeta,
        icon.isAcceptableOrUnknown(data['icon']!, _iconMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  List<Set<GeneratedColumn>> get uniqueKeys => [
    {uuid},
  ];
  @override
  CalendarLayerRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CalendarLayerRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      uuid: attachedDatabase.typeMapping.read(
        DriftSqlType.blob,
        data['${effectivePrefix}uuid'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      sortKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sort_key'],
      )!,
      bold: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}bold'],
      )!,
      textColor: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}text_color'],
      ),
      backgroundColor: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}background_color'],
      ),
      showAsBadge: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}show_as_badge'],
      )!,
      icon: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}icon'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $CalendarLayersTable createAlias(String alias) {
    return $CalendarLayersTable(attachedDatabase, alias);
  }
}

class CalendarLayerRow extends DataClass
    implements Insertable<CalendarLayerRow> {
  final int id;
  final Uint8List uuid;
  final String name;

  /// Строковый ключ порядка — порядок слоёв в настройках программы.
  /// В задачах свой порядок (в списке слоёв задачи).
  final String sortKey;
  final bool bold;
  final String? textColor;

  /// Заливка фона ячейки. null — заливки нет (значение не задано).
  final String? backgroundColor;

  /// false — слой задаёт атрибуты оформления ячейки (жирность, цвет
  /// числа, фон). true — слой рисует значок и в атрибутах оформления
  /// не участвует (только в значках).
  final bool showAsBadge;

  /// Код иконки значка (см. ui/calendar/calendar_icons.dart).
  final String icon;
  final DateTime createdAt;
  final DateTime updatedAt;
  const CalendarLayerRow({
    required this.id,
    required this.uuid,
    required this.name,
    required this.sortKey,
    required this.bold,
    this.textColor,
    this.backgroundColor,
    required this.showAsBadge,
    required this.icon,
    required this.createdAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['uuid'] = Variable<Uint8List>(uuid);
    map['name'] = Variable<String>(name);
    map['sort_key'] = Variable<String>(sortKey);
    map['bold'] = Variable<bool>(bold);
    if (!nullToAbsent || textColor != null) {
      map['text_color'] = Variable<String>(textColor);
    }
    if (!nullToAbsent || backgroundColor != null) {
      map['background_color'] = Variable<String>(backgroundColor);
    }
    map['show_as_badge'] = Variable<bool>(showAsBadge);
    map['icon'] = Variable<String>(icon);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  CalendarLayersCompanion toCompanion(bool nullToAbsent) {
    return CalendarLayersCompanion(
      id: Value(id),
      uuid: Value(uuid),
      name: Value(name),
      sortKey: Value(sortKey),
      bold: Value(bold),
      textColor: textColor == null && nullToAbsent
          ? const Value.absent()
          : Value(textColor),
      backgroundColor: backgroundColor == null && nullToAbsent
          ? const Value.absent()
          : Value(backgroundColor),
      showAsBadge: Value(showAsBadge),
      icon: Value(icon),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory CalendarLayerRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CalendarLayerRow(
      id: serializer.fromJson<int>(json['id']),
      uuid: serializer.fromJson<Uint8List>(json['uuid']),
      name: serializer.fromJson<String>(json['name']),
      sortKey: serializer.fromJson<String>(json['sortKey']),
      bold: serializer.fromJson<bool>(json['bold']),
      textColor: serializer.fromJson<String?>(json['textColor']),
      backgroundColor: serializer.fromJson<String?>(json['backgroundColor']),
      showAsBadge: serializer.fromJson<bool>(json['showAsBadge']),
      icon: serializer.fromJson<String>(json['icon']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'uuid': serializer.toJson<Uint8List>(uuid),
      'name': serializer.toJson<String>(name),
      'sortKey': serializer.toJson<String>(sortKey),
      'bold': serializer.toJson<bool>(bold),
      'textColor': serializer.toJson<String?>(textColor),
      'backgroundColor': serializer.toJson<String?>(backgroundColor),
      'showAsBadge': serializer.toJson<bool>(showAsBadge),
      'icon': serializer.toJson<String>(icon),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  CalendarLayerRow copyWith({
    int? id,
    Uint8List? uuid,
    String? name,
    String? sortKey,
    bool? bold,
    Value<String?> textColor = const Value.absent(),
    Value<String?> backgroundColor = const Value.absent(),
    bool? showAsBadge,
    String? icon,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) => CalendarLayerRow(
    id: id ?? this.id,
    uuid: uuid ?? this.uuid,
    name: name ?? this.name,
    sortKey: sortKey ?? this.sortKey,
    bold: bold ?? this.bold,
    textColor: textColor.present ? textColor.value : this.textColor,
    backgroundColor: backgroundColor.present
        ? backgroundColor.value
        : this.backgroundColor,
    showAsBadge: showAsBadge ?? this.showAsBadge,
    icon: icon ?? this.icon,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  CalendarLayerRow copyWithCompanion(CalendarLayersCompanion data) {
    return CalendarLayerRow(
      id: data.id.present ? data.id.value : this.id,
      uuid: data.uuid.present ? data.uuid.value : this.uuid,
      name: data.name.present ? data.name.value : this.name,
      sortKey: data.sortKey.present ? data.sortKey.value : this.sortKey,
      bold: data.bold.present ? data.bold.value : this.bold,
      textColor: data.textColor.present ? data.textColor.value : this.textColor,
      backgroundColor: data.backgroundColor.present
          ? data.backgroundColor.value
          : this.backgroundColor,
      showAsBadge: data.showAsBadge.present
          ? data.showAsBadge.value
          : this.showAsBadge,
      icon: data.icon.present ? data.icon.value : this.icon,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CalendarLayerRow(')
          ..write('id: $id, ')
          ..write('uuid: $uuid, ')
          ..write('name: $name, ')
          ..write('sortKey: $sortKey, ')
          ..write('bold: $bold, ')
          ..write('textColor: $textColor, ')
          ..write('backgroundColor: $backgroundColor, ')
          ..write('showAsBadge: $showAsBadge, ')
          ..write('icon: $icon, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    $driftBlobEquality.hash(uuid),
    name,
    sortKey,
    bold,
    textColor,
    backgroundColor,
    showAsBadge,
    icon,
    createdAt,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CalendarLayerRow &&
          other.id == this.id &&
          $driftBlobEquality.equals(other.uuid, this.uuid) &&
          other.name == this.name &&
          other.sortKey == this.sortKey &&
          other.bold == this.bold &&
          other.textColor == this.textColor &&
          other.backgroundColor == this.backgroundColor &&
          other.showAsBadge == this.showAsBadge &&
          other.icon == this.icon &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class CalendarLayersCompanion extends UpdateCompanion<CalendarLayerRow> {
  final Value<int> id;
  final Value<Uint8List> uuid;
  final Value<String> name;
  final Value<String> sortKey;
  final Value<bool> bold;
  final Value<String?> textColor;
  final Value<String?> backgroundColor;
  final Value<bool> showAsBadge;
  final Value<String> icon;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  const CalendarLayersCompanion({
    this.id = const Value.absent(),
    this.uuid = const Value.absent(),
    this.name = const Value.absent(),
    this.sortKey = const Value.absent(),
    this.bold = const Value.absent(),
    this.textColor = const Value.absent(),
    this.backgroundColor = const Value.absent(),
    this.showAsBadge = const Value.absent(),
    this.icon = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
  });
  CalendarLayersCompanion.insert({
    this.id = const Value.absent(),
    required Uint8List uuid,
    this.name = const Value.absent(),
    this.sortKey = const Value.absent(),
    this.bold = const Value.absent(),
    this.textColor = const Value.absent(),
    this.backgroundColor = const Value.absent(),
    this.showAsBadge = const Value.absent(),
    this.icon = const Value.absent(),
    required DateTime createdAt,
    required DateTime updatedAt,
  }) : uuid = Value(uuid),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<CalendarLayerRow> custom({
    Expression<int>? id,
    Expression<Uint8List>? uuid,
    Expression<String>? name,
    Expression<String>? sortKey,
    Expression<bool>? bold,
    Expression<String>? textColor,
    Expression<String>? backgroundColor,
    Expression<bool>? showAsBadge,
    Expression<String>? icon,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (uuid != null) 'uuid': uuid,
      if (name != null) 'name': name,
      if (sortKey != null) 'sort_key': sortKey,
      if (bold != null) 'bold': bold,
      if (textColor != null) 'text_color': textColor,
      if (backgroundColor != null) 'background_color': backgroundColor,
      if (showAsBadge != null) 'show_as_badge': showAsBadge,
      if (icon != null) 'icon': icon,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
    });
  }

  CalendarLayersCompanion copyWith({
    Value<int>? id,
    Value<Uint8List>? uuid,
    Value<String>? name,
    Value<String>? sortKey,
    Value<bool>? bold,
    Value<String?>? textColor,
    Value<String?>? backgroundColor,
    Value<bool>? showAsBadge,
    Value<String>? icon,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
  }) {
    return CalendarLayersCompanion(
      id: id ?? this.id,
      uuid: uuid ?? this.uuid,
      name: name ?? this.name,
      sortKey: sortKey ?? this.sortKey,
      bold: bold ?? this.bold,
      textColor: textColor ?? this.textColor,
      backgroundColor: backgroundColor ?? this.backgroundColor,
      showAsBadge: showAsBadge ?? this.showAsBadge,
      icon: icon ?? this.icon,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (uuid.present) {
      map['uuid'] = Variable<Uint8List>(uuid.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (sortKey.present) {
      map['sort_key'] = Variable<String>(sortKey.value);
    }
    if (bold.present) {
      map['bold'] = Variable<bool>(bold.value);
    }
    if (textColor.present) {
      map['text_color'] = Variable<String>(textColor.value);
    }
    if (backgroundColor.present) {
      map['background_color'] = Variable<String>(backgroundColor.value);
    }
    if (showAsBadge.present) {
      map['show_as_badge'] = Variable<bool>(showAsBadge.value);
    }
    if (icon.present) {
      map['icon'] = Variable<String>(icon.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CalendarLayersCompanion(')
          ..write('id: $id, ')
          ..write('uuid: $uuid, ')
          ..write('name: $name, ')
          ..write('sortKey: $sortKey, ')
          ..write('bold: $bold, ')
          ..write('textColor: $textColor, ')
          ..write('backgroundColor: $backgroundColor, ')
          ..write('showAsBadge: $showAsBadge, ')
          ..write('icon: $icon, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }
}

class $CalendarEntriesTable extends CalendarEntries
    with TableInfo<$CalendarEntriesTable, CalendarEntryRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CalendarEntriesTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _layerUuidMeta = const VerificationMeta(
    'layerUuid',
  );
  @override
  late final GeneratedColumn<Uint8List> layerUuid = GeneratedColumn<Uint8List>(
    'layer_uuid',
    aliasedName,
    false,
    type: DriftSqlType.blob,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dateMeta = const VerificationMeta('date');
  @override
  late final GeneratedColumn<String> date = GeneratedColumn<String>(
    'date',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [id, layerUuid, date, title];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'calendar_entries';
  @override
  VerificationContext validateIntegrity(
    Insertable<CalendarEntryRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('layer_uuid')) {
      context.handle(
        _layerUuidMeta,
        layerUuid.isAcceptableOrUnknown(data['layer_uuid']!, _layerUuidMeta),
      );
    } else if (isInserting) {
      context.missing(_layerUuidMeta);
    }
    if (data.containsKey('date')) {
      context.handle(
        _dateMeta,
        date.isAcceptableOrUnknown(data['date']!, _dateMeta),
      );
    } else if (isInserting) {
      context.missing(_dateMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  CalendarEntryRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CalendarEntryRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      layerUuid: attachedDatabase.typeMapping.read(
        DriftSqlType.blob,
        data['${effectivePrefix}layer_uuid'],
      )!,
      date: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}date'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      ),
    );
  }

  @override
  $CalendarEntriesTable createAlias(String alias) {
    return $CalendarEntriesTable(attachedDatabase, alias);
  }
}

class CalendarEntryRow extends DataClass
    implements Insertable<CalendarEntryRow> {
  final int id;
  final Uint8List layerUuid;
  final String date;
  final String? title;
  const CalendarEntryRow({
    required this.id,
    required this.layerUuid,
    required this.date,
    this.title,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['layer_uuid'] = Variable<Uint8List>(layerUuid);
    map['date'] = Variable<String>(date);
    if (!nullToAbsent || title != null) {
      map['title'] = Variable<String>(title);
    }
    return map;
  }

  CalendarEntriesCompanion toCompanion(bool nullToAbsent) {
    return CalendarEntriesCompanion(
      id: Value(id),
      layerUuid: Value(layerUuid),
      date: Value(date),
      title: title == null && nullToAbsent
          ? const Value.absent()
          : Value(title),
    );
  }

  factory CalendarEntryRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CalendarEntryRow(
      id: serializer.fromJson<int>(json['id']),
      layerUuid: serializer.fromJson<Uint8List>(json['layerUuid']),
      date: serializer.fromJson<String>(json['date']),
      title: serializer.fromJson<String?>(json['title']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'layerUuid': serializer.toJson<Uint8List>(layerUuid),
      'date': serializer.toJson<String>(date),
      'title': serializer.toJson<String?>(title),
    };
  }

  CalendarEntryRow copyWith({
    int? id,
    Uint8List? layerUuid,
    String? date,
    Value<String?> title = const Value.absent(),
  }) => CalendarEntryRow(
    id: id ?? this.id,
    layerUuid: layerUuid ?? this.layerUuid,
    date: date ?? this.date,
    title: title.present ? title.value : this.title,
  );
  CalendarEntryRow copyWithCompanion(CalendarEntriesCompanion data) {
    return CalendarEntryRow(
      id: data.id.present ? data.id.value : this.id,
      layerUuid: data.layerUuid.present ? data.layerUuid.value : this.layerUuid,
      date: data.date.present ? data.date.value : this.date,
      title: data.title.present ? data.title.value : this.title,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CalendarEntryRow(')
          ..write('id: $id, ')
          ..write('layerUuid: $layerUuid, ')
          ..write('date: $date, ')
          ..write('title: $title')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, $driftBlobEquality.hash(layerUuid), date, title);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CalendarEntryRow &&
          other.id == this.id &&
          $driftBlobEquality.equals(other.layerUuid, this.layerUuid) &&
          other.date == this.date &&
          other.title == this.title);
}

class CalendarEntriesCompanion extends UpdateCompanion<CalendarEntryRow> {
  final Value<int> id;
  final Value<Uint8List> layerUuid;
  final Value<String> date;
  final Value<String?> title;
  const CalendarEntriesCompanion({
    this.id = const Value.absent(),
    this.layerUuid = const Value.absent(),
    this.date = const Value.absent(),
    this.title = const Value.absent(),
  });
  CalendarEntriesCompanion.insert({
    this.id = const Value.absent(),
    required Uint8List layerUuid,
    required String date,
    this.title = const Value.absent(),
  }) : layerUuid = Value(layerUuid),
       date = Value(date);
  static Insertable<CalendarEntryRow> custom({
    Expression<int>? id,
    Expression<Uint8List>? layerUuid,
    Expression<String>? date,
    Expression<String>? title,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (layerUuid != null) 'layer_uuid': layerUuid,
      if (date != null) 'date': date,
      if (title != null) 'title': title,
    });
  }

  CalendarEntriesCompanion copyWith({
    Value<int>? id,
    Value<Uint8List>? layerUuid,
    Value<String>? date,
    Value<String?>? title,
  }) {
    return CalendarEntriesCompanion(
      id: id ?? this.id,
      layerUuid: layerUuid ?? this.layerUuid,
      date: date ?? this.date,
      title: title ?? this.title,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (layerUuid.present) {
      map['layer_uuid'] = Variable<Uint8List>(layerUuid.value);
    }
    if (date.present) {
      map['date'] = Variable<String>(date.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CalendarEntriesCompanion(')
          ..write('id: $id, ')
          ..write('layerUuid: $layerUuid, ')
          ..write('date: $date, ')
          ..write('title: $title')
          ..write(')'))
        .toString();
  }
}

class $ReviewTypesTable extends ReviewTypes
    with TableInfo<$ReviewTypesTable, ReviewType> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ReviewTypesTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _uuidMeta = const VerificationMeta('uuid');
  @override
  late final GeneratedColumn<Uint8List> uuid = GeneratedColumn<Uint8List>(
    'uuid',
    aliasedName,
    false,
    type: DriftSqlType.blob,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _sortKeyMeta = const VerificationMeta(
    'sortKey',
  );
  @override
  late final GeneratedColumn<String> sortKey = GeneratedColumn<String>(
    'sort_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('V'),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta(
    'deletedAt',
  );
  @override
  late final GeneratedColumn<DateTime> deletedAt = GeneratedColumn<DateTime>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    uuid,
    name,
    sortKey,
    createdAt,
    updatedAt,
    deletedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'review_types';
  @override
  VerificationContext validateIntegrity(
    Insertable<ReviewType> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('uuid')) {
      context.handle(
        _uuidMeta,
        uuid.isAcceptableOrUnknown(data['uuid']!, _uuidMeta),
      );
    } else if (isInserting) {
      context.missing(_uuidMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    }
    if (data.containsKey('sort_key')) {
      context.handle(
        _sortKeyMeta,
        sortKey.isAcceptableOrUnknown(data['sort_key']!, _sortKeyMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    if (data.containsKey('deleted_at')) {
      context.handle(
        _deletedAtMeta,
        deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  List<Set<GeneratedColumn>> get uniqueKeys => [
    {uuid},
  ];
  @override
  ReviewType map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ReviewType(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      uuid: attachedDatabase.typeMapping.read(
        DriftSqlType.blob,
        data['${effectivePrefix}uuid'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      sortKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sort_key'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
      deletedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}deleted_at'],
      ),
    );
  }

  @override
  $ReviewTypesTable createAlias(String alias) {
    return $ReviewTypesTable(attachedDatabase, alias);
  }
}

class ReviewType extends DataClass implements Insertable<ReviewType> {
  final int id;
  final Uint8List uuid;
  final String name;

  /// Строковый ключ порядка — место типа в списке обзоров. Чем меньше
  /// строка, тем выше тип: в рамках одной даты обзоры идут в этом
  /// порядке.
  final String sortKey;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
  const ReviewType({
    required this.id,
    required this.uuid,
    required this.name,
    required this.sortKey,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['uuid'] = Variable<Uint8List>(uuid);
    map['name'] = Variable<String>(name);
    map['sort_key'] = Variable<String>(sortKey);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<DateTime>(deletedAt);
    }
    return map;
  }

  ReviewTypesCompanion toCompanion(bool nullToAbsent) {
    return ReviewTypesCompanion(
      id: Value(id),
      uuid: Value(uuid),
      name: Value(name),
      sortKey: Value(sortKey),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
    );
  }

  factory ReviewType.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ReviewType(
      id: serializer.fromJson<int>(json['id']),
      uuid: serializer.fromJson<Uint8List>(json['uuid']),
      name: serializer.fromJson<String>(json['name']),
      sortKey: serializer.fromJson<String>(json['sortKey']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      deletedAt: serializer.fromJson<DateTime?>(json['deletedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'uuid': serializer.toJson<Uint8List>(uuid),
      'name': serializer.toJson<String>(name),
      'sortKey': serializer.toJson<String>(sortKey),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'deletedAt': serializer.toJson<DateTime?>(deletedAt),
    };
  }

  ReviewType copyWith({
    int? id,
    Uint8List? uuid,
    String? name,
    String? sortKey,
    DateTime? createdAt,
    DateTime? updatedAt,
    Value<DateTime?> deletedAt = const Value.absent(),
  }) => ReviewType(
    id: id ?? this.id,
    uuid: uuid ?? this.uuid,
    name: name ?? this.name,
    sortKey: sortKey ?? this.sortKey,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
  );
  ReviewType copyWithCompanion(ReviewTypesCompanion data) {
    return ReviewType(
      id: data.id.present ? data.id.value : this.id,
      uuid: data.uuid.present ? data.uuid.value : this.uuid,
      name: data.name.present ? data.name.value : this.name,
      sortKey: data.sortKey.present ? data.sortKey.value : this.sortKey,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ReviewType(')
          ..write('id: $id, ')
          ..write('uuid: $uuid, ')
          ..write('name: $name, ')
          ..write('sortKey: $sortKey, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    $driftBlobEquality.hash(uuid),
    name,
    sortKey,
    createdAt,
    updatedAt,
    deletedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ReviewType &&
          other.id == this.id &&
          $driftBlobEquality.equals(other.uuid, this.uuid) &&
          other.name == this.name &&
          other.sortKey == this.sortKey &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.deletedAt == this.deletedAt);
}

class ReviewTypesCompanion extends UpdateCompanion<ReviewType> {
  final Value<int> id;
  final Value<Uint8List> uuid;
  final Value<String> name;
  final Value<String> sortKey;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<DateTime?> deletedAt;
  const ReviewTypesCompanion({
    this.id = const Value.absent(),
    this.uuid = const Value.absent(),
    this.name = const Value.absent(),
    this.sortKey = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.deletedAt = const Value.absent(),
  });
  ReviewTypesCompanion.insert({
    this.id = const Value.absent(),
    required Uint8List uuid,
    this.name = const Value.absent(),
    this.sortKey = const Value.absent(),
    required DateTime createdAt,
    required DateTime updatedAt,
    this.deletedAt = const Value.absent(),
  }) : uuid = Value(uuid),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<ReviewType> custom({
    Expression<int>? id,
    Expression<Uint8List>? uuid,
    Expression<String>? name,
    Expression<String>? sortKey,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<DateTime>? deletedAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (uuid != null) 'uuid': uuid,
      if (name != null) 'name': name,
      if (sortKey != null) 'sort_key': sortKey,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (deletedAt != null) 'deleted_at': deletedAt,
    });
  }

  ReviewTypesCompanion copyWith({
    Value<int>? id,
    Value<Uint8List>? uuid,
    Value<String>? name,
    Value<String>? sortKey,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<DateTime?>? deletedAt,
  }) {
    return ReviewTypesCompanion(
      id: id ?? this.id,
      uuid: uuid ?? this.uuid,
      name: name ?? this.name,
      sortKey: sortKey ?? this.sortKey,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (uuid.present) {
      map['uuid'] = Variable<Uint8List>(uuid.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (sortKey.present) {
      map['sort_key'] = Variable<String>(sortKey.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<DateTime>(deletedAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ReviewTypesCompanion(')
          ..write('id: $id, ')
          ..write('uuid: $uuid, ')
          ..write('name: $name, ')
          ..write('sortKey: $sortKey, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt')
          ..write(')'))
        .toString();
  }
}

class $ReviewHeadingsTable extends ReviewHeadings
    with TableInfo<$ReviewHeadingsTable, ReviewHeading> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ReviewHeadingsTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _uuidMeta = const VerificationMeta('uuid');
  @override
  late final GeneratedColumn<Uint8List> uuid = GeneratedColumn<Uint8List>(
    'uuid',
    aliasedName,
    false,
    type: DriftSqlType.blob,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _sortKeyMeta = const VerificationMeta(
    'sortKey',
  );
  @override
  late final GeneratedColumn<String> sortKey = GeneratedColumn<String>(
    'sort_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('V'),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta(
    'deletedAt',
  );
  @override
  late final GeneratedColumn<DateTime> deletedAt = GeneratedColumn<DateTime>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    uuid,
    name,
    sortKey,
    createdAt,
    updatedAt,
    deletedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'review_headings';
  @override
  VerificationContext validateIntegrity(
    Insertable<ReviewHeading> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('uuid')) {
      context.handle(
        _uuidMeta,
        uuid.isAcceptableOrUnknown(data['uuid']!, _uuidMeta),
      );
    } else if (isInserting) {
      context.missing(_uuidMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    }
    if (data.containsKey('sort_key')) {
      context.handle(
        _sortKeyMeta,
        sortKey.isAcceptableOrUnknown(data['sort_key']!, _sortKeyMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    if (data.containsKey('deleted_at')) {
      context.handle(
        _deletedAtMeta,
        deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  List<Set<GeneratedColumn>> get uniqueKeys => [
    {uuid},
  ];
  @override
  ReviewHeading map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ReviewHeading(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      uuid: attachedDatabase.typeMapping.read(
        DriftSqlType.blob,
        data['${effectivePrefix}uuid'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      sortKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sort_key'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
      deletedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}deleted_at'],
      ),
    );
  }

  @override
  $ReviewHeadingsTable createAlias(String alias) {
    return $ReviewHeadingsTable(attachedDatabase, alias);
  }
}

class ReviewHeading extends DataClass implements Insertable<ReviewHeading> {
  final int id;
  final Uint8List uuid;
  final String name;
  final String sortKey;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
  const ReviewHeading({
    required this.id,
    required this.uuid,
    required this.name,
    required this.sortKey,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['uuid'] = Variable<Uint8List>(uuid);
    map['name'] = Variable<String>(name);
    map['sort_key'] = Variable<String>(sortKey);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<DateTime>(deletedAt);
    }
    return map;
  }

  ReviewHeadingsCompanion toCompanion(bool nullToAbsent) {
    return ReviewHeadingsCompanion(
      id: Value(id),
      uuid: Value(uuid),
      name: Value(name),
      sortKey: Value(sortKey),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
    );
  }

  factory ReviewHeading.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ReviewHeading(
      id: serializer.fromJson<int>(json['id']),
      uuid: serializer.fromJson<Uint8List>(json['uuid']),
      name: serializer.fromJson<String>(json['name']),
      sortKey: serializer.fromJson<String>(json['sortKey']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      deletedAt: serializer.fromJson<DateTime?>(json['deletedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'uuid': serializer.toJson<Uint8List>(uuid),
      'name': serializer.toJson<String>(name),
      'sortKey': serializer.toJson<String>(sortKey),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'deletedAt': serializer.toJson<DateTime?>(deletedAt),
    };
  }

  ReviewHeading copyWith({
    int? id,
    Uint8List? uuid,
    String? name,
    String? sortKey,
    DateTime? createdAt,
    DateTime? updatedAt,
    Value<DateTime?> deletedAt = const Value.absent(),
  }) => ReviewHeading(
    id: id ?? this.id,
    uuid: uuid ?? this.uuid,
    name: name ?? this.name,
    sortKey: sortKey ?? this.sortKey,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
  );
  ReviewHeading copyWithCompanion(ReviewHeadingsCompanion data) {
    return ReviewHeading(
      id: data.id.present ? data.id.value : this.id,
      uuid: data.uuid.present ? data.uuid.value : this.uuid,
      name: data.name.present ? data.name.value : this.name,
      sortKey: data.sortKey.present ? data.sortKey.value : this.sortKey,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ReviewHeading(')
          ..write('id: $id, ')
          ..write('uuid: $uuid, ')
          ..write('name: $name, ')
          ..write('sortKey: $sortKey, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    $driftBlobEquality.hash(uuid),
    name,
    sortKey,
    createdAt,
    updatedAt,
    deletedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ReviewHeading &&
          other.id == this.id &&
          $driftBlobEquality.equals(other.uuid, this.uuid) &&
          other.name == this.name &&
          other.sortKey == this.sortKey &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.deletedAt == this.deletedAt);
}

class ReviewHeadingsCompanion extends UpdateCompanion<ReviewHeading> {
  final Value<int> id;
  final Value<Uint8List> uuid;
  final Value<String> name;
  final Value<String> sortKey;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<DateTime?> deletedAt;
  const ReviewHeadingsCompanion({
    this.id = const Value.absent(),
    this.uuid = const Value.absent(),
    this.name = const Value.absent(),
    this.sortKey = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.deletedAt = const Value.absent(),
  });
  ReviewHeadingsCompanion.insert({
    this.id = const Value.absent(),
    required Uint8List uuid,
    this.name = const Value.absent(),
    this.sortKey = const Value.absent(),
    required DateTime createdAt,
    required DateTime updatedAt,
    this.deletedAt = const Value.absent(),
  }) : uuid = Value(uuid),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<ReviewHeading> custom({
    Expression<int>? id,
    Expression<Uint8List>? uuid,
    Expression<String>? name,
    Expression<String>? sortKey,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<DateTime>? deletedAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (uuid != null) 'uuid': uuid,
      if (name != null) 'name': name,
      if (sortKey != null) 'sort_key': sortKey,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (deletedAt != null) 'deleted_at': deletedAt,
    });
  }

  ReviewHeadingsCompanion copyWith({
    Value<int>? id,
    Value<Uint8List>? uuid,
    Value<String>? name,
    Value<String>? sortKey,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<DateTime?>? deletedAt,
  }) {
    return ReviewHeadingsCompanion(
      id: id ?? this.id,
      uuid: uuid ?? this.uuid,
      name: name ?? this.name,
      sortKey: sortKey ?? this.sortKey,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (uuid.present) {
      map['uuid'] = Variable<Uint8List>(uuid.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (sortKey.present) {
      map['sort_key'] = Variable<String>(sortKey.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<DateTime>(deletedAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ReviewHeadingsCompanion(')
          ..write('id: $id, ')
          ..write('uuid: $uuid, ')
          ..write('name: $name, ')
          ..write('sortKey: $sortKey, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt')
          ..write(')'))
        .toString();
  }
}

class $ReviewsTable extends Reviews with TableInfo<$ReviewsTable, Review> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ReviewsTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _uuidMeta = const VerificationMeta('uuid');
  @override
  late final GeneratedColumn<Uint8List> uuid = GeneratedColumn<Uint8List>(
    'uuid',
    aliasedName,
    false,
    type: DriftSqlType.blob,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _typeUuidMeta = const VerificationMeta(
    'typeUuid',
  );
  @override
  late final GeneratedColumn<Uint8List> typeUuid = GeneratedColumn<Uint8List>(
    'type_uuid',
    aliasedName,
    false,
    type: DriftSqlType.blob,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dateMeta = const VerificationMeta('date');
  @override
  late final GeneratedColumn<String> date = GeneratedColumn<String>(
    'date',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta(
    'deletedAt',
  );
  @override
  late final GeneratedColumn<DateTime> deletedAt = GeneratedColumn<DateTime>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _versionMeta = const VerificationMeta(
    'version',
  );
  @override
  late final GeneratedColumn<int> version = GeneratedColumn<int>(
    'version',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    uuid,
    typeUuid,
    date,
    createdAt,
    updatedAt,
    deletedAt,
    version,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'reviews';
  @override
  VerificationContext validateIntegrity(
    Insertable<Review> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('uuid')) {
      context.handle(
        _uuidMeta,
        uuid.isAcceptableOrUnknown(data['uuid']!, _uuidMeta),
      );
    } else if (isInserting) {
      context.missing(_uuidMeta);
    }
    if (data.containsKey('type_uuid')) {
      context.handle(
        _typeUuidMeta,
        typeUuid.isAcceptableOrUnknown(data['type_uuid']!, _typeUuidMeta),
      );
    } else if (isInserting) {
      context.missing(_typeUuidMeta);
    }
    if (data.containsKey('date')) {
      context.handle(
        _dateMeta,
        date.isAcceptableOrUnknown(data['date']!, _dateMeta),
      );
    } else if (isInserting) {
      context.missing(_dateMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    if (data.containsKey('deleted_at')) {
      context.handle(
        _deletedAtMeta,
        deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta),
      );
    }
    if (data.containsKey('version')) {
      context.handle(
        _versionMeta,
        version.isAcceptableOrUnknown(data['version']!, _versionMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  List<Set<GeneratedColumn>> get uniqueKeys => [
    {uuid},
  ];
  @override
  Review map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Review(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      uuid: attachedDatabase.typeMapping.read(
        DriftSqlType.blob,
        data['${effectivePrefix}uuid'],
      )!,
      typeUuid: attachedDatabase.typeMapping.read(
        DriftSqlType.blob,
        data['${effectivePrefix}type_uuid'],
      )!,
      date: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}date'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
      deletedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}deleted_at'],
      ),
      version: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}version'],
      )!,
    );
  }

  @override
  $ReviewsTable createAlias(String alias) {
    return $ReviewsTable(attachedDatabase, alias);
  }
}

class Review extends DataClass implements Insertable<Review> {
  final int id;
  final Uint8List uuid;

  /// uuid типа обзора (review_types.uuid), а не внутренний id: при
  /// переносе базы внутренние номера меняются, uuid — нет.
  final Uint8List typeUuid;
  final String date;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
  final int version;
  const Review({
    required this.id,
    required this.uuid,
    required this.typeUuid,
    required this.date,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
    required this.version,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['uuid'] = Variable<Uint8List>(uuid);
    map['type_uuid'] = Variable<Uint8List>(typeUuid);
    map['date'] = Variable<String>(date);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<DateTime>(deletedAt);
    }
    map['version'] = Variable<int>(version);
    return map;
  }

  ReviewsCompanion toCompanion(bool nullToAbsent) {
    return ReviewsCompanion(
      id: Value(id),
      uuid: Value(uuid),
      typeUuid: Value(typeUuid),
      date: Value(date),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
      version: Value(version),
    );
  }

  factory Review.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Review(
      id: serializer.fromJson<int>(json['id']),
      uuid: serializer.fromJson<Uint8List>(json['uuid']),
      typeUuid: serializer.fromJson<Uint8List>(json['typeUuid']),
      date: serializer.fromJson<String>(json['date']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      deletedAt: serializer.fromJson<DateTime?>(json['deletedAt']),
      version: serializer.fromJson<int>(json['version']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'uuid': serializer.toJson<Uint8List>(uuid),
      'typeUuid': serializer.toJson<Uint8List>(typeUuid),
      'date': serializer.toJson<String>(date),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'deletedAt': serializer.toJson<DateTime?>(deletedAt),
      'version': serializer.toJson<int>(version),
    };
  }

  Review copyWith({
    int? id,
    Uint8List? uuid,
    Uint8List? typeUuid,
    String? date,
    DateTime? createdAt,
    DateTime? updatedAt,
    Value<DateTime?> deletedAt = const Value.absent(),
    int? version,
  }) => Review(
    id: id ?? this.id,
    uuid: uuid ?? this.uuid,
    typeUuid: typeUuid ?? this.typeUuid,
    date: date ?? this.date,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
    version: version ?? this.version,
  );
  Review copyWithCompanion(ReviewsCompanion data) {
    return Review(
      id: data.id.present ? data.id.value : this.id,
      uuid: data.uuid.present ? data.uuid.value : this.uuid,
      typeUuid: data.typeUuid.present ? data.typeUuid.value : this.typeUuid,
      date: data.date.present ? data.date.value : this.date,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
      version: data.version.present ? data.version.value : this.version,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Review(')
          ..write('id: $id, ')
          ..write('uuid: $uuid, ')
          ..write('typeUuid: $typeUuid, ')
          ..write('date: $date, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('version: $version')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    $driftBlobEquality.hash(uuid),
    $driftBlobEquality.hash(typeUuid),
    date,
    createdAt,
    updatedAt,
    deletedAt,
    version,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Review &&
          other.id == this.id &&
          $driftBlobEquality.equals(other.uuid, this.uuid) &&
          $driftBlobEquality.equals(other.typeUuid, this.typeUuid) &&
          other.date == this.date &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.deletedAt == this.deletedAt &&
          other.version == this.version);
}

class ReviewsCompanion extends UpdateCompanion<Review> {
  final Value<int> id;
  final Value<Uint8List> uuid;
  final Value<Uint8List> typeUuid;
  final Value<String> date;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<DateTime?> deletedAt;
  final Value<int> version;
  const ReviewsCompanion({
    this.id = const Value.absent(),
    this.uuid = const Value.absent(),
    this.typeUuid = const Value.absent(),
    this.date = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.version = const Value.absent(),
  });
  ReviewsCompanion.insert({
    this.id = const Value.absent(),
    required Uint8List uuid,
    required Uint8List typeUuid,
    required String date,
    required DateTime createdAt,
    required DateTime updatedAt,
    this.deletedAt = const Value.absent(),
    this.version = const Value.absent(),
  }) : uuid = Value(uuid),
       typeUuid = Value(typeUuid),
       date = Value(date),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<Review> custom({
    Expression<int>? id,
    Expression<Uint8List>? uuid,
    Expression<Uint8List>? typeUuid,
    Expression<String>? date,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<DateTime>? deletedAt,
    Expression<int>? version,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (uuid != null) 'uuid': uuid,
      if (typeUuid != null) 'type_uuid': typeUuid,
      if (date != null) 'date': date,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (version != null) 'version': version,
    });
  }

  ReviewsCompanion copyWith({
    Value<int>? id,
    Value<Uint8List>? uuid,
    Value<Uint8List>? typeUuid,
    Value<String>? date,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<DateTime?>? deletedAt,
    Value<int>? version,
  }) {
    return ReviewsCompanion(
      id: id ?? this.id,
      uuid: uuid ?? this.uuid,
      typeUuid: typeUuid ?? this.typeUuid,
      date: date ?? this.date,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      version: version ?? this.version,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (uuid.present) {
      map['uuid'] = Variable<Uint8List>(uuid.value);
    }
    if (typeUuid.present) {
      map['type_uuid'] = Variable<Uint8List>(typeUuid.value);
    }
    if (date.present) {
      map['date'] = Variable<String>(date.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<DateTime>(deletedAt.value);
    }
    if (version.present) {
      map['version'] = Variable<int>(version.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ReviewsCompanion(')
          ..write('id: $id, ')
          ..write('uuid: $uuid, ')
          ..write('typeUuid: $typeUuid, ')
          ..write('date: $date, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('version: $version')
          ..write(')'))
        .toString();
  }
}

class $ReviewBlocksTable extends ReviewBlocks
    with TableInfo<$ReviewBlocksTable, ReviewBlock> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ReviewBlocksTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _uuidMeta = const VerificationMeta('uuid');
  @override
  late final GeneratedColumn<Uint8List> uuid = GeneratedColumn<Uint8List>(
    'uuid',
    aliasedName,
    false,
    type: DriftSqlType.blob,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _reviewUuidMeta = const VerificationMeta(
    'reviewUuid',
  );
  @override
  late final GeneratedColumn<Uint8List> reviewUuid = GeneratedColumn<Uint8List>(
    'review_uuid',
    aliasedName,
    false,
    type: DriftSqlType.blob,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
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
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _sortKeyMeta = const VerificationMeta(
    'sortKey',
  );
  @override
  late final GeneratedColumn<String> sortKey = GeneratedColumn<String>(
    'sort_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('V'),
  );
  static const VerificationMeta _selectedMeta = const VerificationMeta(
    'selected',
  );
  @override
  late final GeneratedColumn<bool> selected = GeneratedColumn<bool>(
    'selected',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("selected" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    uuid,
    reviewUuid,
    kind,
    value,
    sortKey,
    selected,
    createdAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'review_blocks';
  @override
  VerificationContext validateIntegrity(
    Insertable<ReviewBlock> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('uuid')) {
      context.handle(
        _uuidMeta,
        uuid.isAcceptableOrUnknown(data['uuid']!, _uuidMeta),
      );
    } else if (isInserting) {
      context.missing(_uuidMeta);
    }
    if (data.containsKey('review_uuid')) {
      context.handle(
        _reviewUuidMeta,
        reviewUuid.isAcceptableOrUnknown(data['review_uuid']!, _reviewUuidMeta),
      );
    } else if (isInserting) {
      context.missing(_reviewUuidMeta);
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('value')) {
      context.handle(
        _valueMeta,
        value.isAcceptableOrUnknown(data['value']!, _valueMeta),
      );
    }
    if (data.containsKey('sort_key')) {
      context.handle(
        _sortKeyMeta,
        sortKey.isAcceptableOrUnknown(data['sort_key']!, _sortKeyMeta),
      );
    }
    if (data.containsKey('selected')) {
      context.handle(
        _selectedMeta,
        selected.isAcceptableOrUnknown(data['selected']!, _selectedMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  List<Set<GeneratedColumn>> get uniqueKeys => [
    {uuid},
  ];
  @override
  ReviewBlock map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ReviewBlock(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      uuid: attachedDatabase.typeMapping.read(
        DriftSqlType.blob,
        data['${effectivePrefix}uuid'],
      )!,
      reviewUuid: attachedDatabase.typeMapping.read(
        DriftSqlType.blob,
        data['${effectivePrefix}review_uuid'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      value: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}value'],
      )!,
      sortKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sort_key'],
      )!,
      selected: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}selected'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $ReviewBlocksTable createAlias(String alias) {
    return $ReviewBlocksTable(attachedDatabase, alias);
  }
}

class ReviewBlock extends DataClass implements Insertable<ReviewBlock> {
  final int id;
  final Uint8List uuid;
  final Uint8List reviewUuid;
  final String kind;
  final String value;
  final String sortKey;
  final bool selected;
  final DateTime createdAt;
  final DateTime updatedAt;
  const ReviewBlock({
    required this.id,
    required this.uuid,
    required this.reviewUuid,
    required this.kind,
    required this.value,
    required this.sortKey,
    required this.selected,
    required this.createdAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['uuid'] = Variable<Uint8List>(uuid);
    map['review_uuid'] = Variable<Uint8List>(reviewUuid);
    map['kind'] = Variable<String>(kind);
    map['value'] = Variable<String>(value);
    map['sort_key'] = Variable<String>(sortKey);
    map['selected'] = Variable<bool>(selected);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  ReviewBlocksCompanion toCompanion(bool nullToAbsent) {
    return ReviewBlocksCompanion(
      id: Value(id),
      uuid: Value(uuid),
      reviewUuid: Value(reviewUuid),
      kind: Value(kind),
      value: Value(value),
      sortKey: Value(sortKey),
      selected: Value(selected),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory ReviewBlock.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ReviewBlock(
      id: serializer.fromJson<int>(json['id']),
      uuid: serializer.fromJson<Uint8List>(json['uuid']),
      reviewUuid: serializer.fromJson<Uint8List>(json['reviewUuid']),
      kind: serializer.fromJson<String>(json['kind']),
      value: serializer.fromJson<String>(json['value']),
      sortKey: serializer.fromJson<String>(json['sortKey']),
      selected: serializer.fromJson<bool>(json['selected']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'uuid': serializer.toJson<Uint8List>(uuid),
      'reviewUuid': serializer.toJson<Uint8List>(reviewUuid),
      'kind': serializer.toJson<String>(kind),
      'value': serializer.toJson<String>(value),
      'sortKey': serializer.toJson<String>(sortKey),
      'selected': serializer.toJson<bool>(selected),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  ReviewBlock copyWith({
    int? id,
    Uint8List? uuid,
    Uint8List? reviewUuid,
    String? kind,
    String? value,
    String? sortKey,
    bool? selected,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) => ReviewBlock(
    id: id ?? this.id,
    uuid: uuid ?? this.uuid,
    reviewUuid: reviewUuid ?? this.reviewUuid,
    kind: kind ?? this.kind,
    value: value ?? this.value,
    sortKey: sortKey ?? this.sortKey,
    selected: selected ?? this.selected,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  ReviewBlock copyWithCompanion(ReviewBlocksCompanion data) {
    return ReviewBlock(
      id: data.id.present ? data.id.value : this.id,
      uuid: data.uuid.present ? data.uuid.value : this.uuid,
      reviewUuid: data.reviewUuid.present
          ? data.reviewUuid.value
          : this.reviewUuid,
      kind: data.kind.present ? data.kind.value : this.kind,
      value: data.value.present ? data.value.value : this.value,
      sortKey: data.sortKey.present ? data.sortKey.value : this.sortKey,
      selected: data.selected.present ? data.selected.value : this.selected,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ReviewBlock(')
          ..write('id: $id, ')
          ..write('uuid: $uuid, ')
          ..write('reviewUuid: $reviewUuid, ')
          ..write('kind: $kind, ')
          ..write('value: $value, ')
          ..write('sortKey: $sortKey, ')
          ..write('selected: $selected, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    $driftBlobEquality.hash(uuid),
    $driftBlobEquality.hash(reviewUuid),
    kind,
    value,
    sortKey,
    selected,
    createdAt,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ReviewBlock &&
          other.id == this.id &&
          $driftBlobEquality.equals(other.uuid, this.uuid) &&
          $driftBlobEquality.equals(other.reviewUuid, this.reviewUuid) &&
          other.kind == this.kind &&
          other.value == this.value &&
          other.sortKey == this.sortKey &&
          other.selected == this.selected &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class ReviewBlocksCompanion extends UpdateCompanion<ReviewBlock> {
  final Value<int> id;
  final Value<Uint8List> uuid;
  final Value<Uint8List> reviewUuid;
  final Value<String> kind;
  final Value<String> value;
  final Value<String> sortKey;
  final Value<bool> selected;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  const ReviewBlocksCompanion({
    this.id = const Value.absent(),
    this.uuid = const Value.absent(),
    this.reviewUuid = const Value.absent(),
    this.kind = const Value.absent(),
    this.value = const Value.absent(),
    this.sortKey = const Value.absent(),
    this.selected = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
  });
  ReviewBlocksCompanion.insert({
    this.id = const Value.absent(),
    required Uint8List uuid,
    required Uint8List reviewUuid,
    required String kind,
    this.value = const Value.absent(),
    this.sortKey = const Value.absent(),
    this.selected = const Value.absent(),
    required DateTime createdAt,
    required DateTime updatedAt,
  }) : uuid = Value(uuid),
       reviewUuid = Value(reviewUuid),
       kind = Value(kind),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<ReviewBlock> custom({
    Expression<int>? id,
    Expression<Uint8List>? uuid,
    Expression<Uint8List>? reviewUuid,
    Expression<String>? kind,
    Expression<String>? value,
    Expression<String>? sortKey,
    Expression<bool>? selected,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (uuid != null) 'uuid': uuid,
      if (reviewUuid != null) 'review_uuid': reviewUuid,
      if (kind != null) 'kind': kind,
      if (value != null) 'value': value,
      if (sortKey != null) 'sort_key': sortKey,
      if (selected != null) 'selected': selected,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
    });
  }

  ReviewBlocksCompanion copyWith({
    Value<int>? id,
    Value<Uint8List>? uuid,
    Value<Uint8List>? reviewUuid,
    Value<String>? kind,
    Value<String>? value,
    Value<String>? sortKey,
    Value<bool>? selected,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
  }) {
    return ReviewBlocksCompanion(
      id: id ?? this.id,
      uuid: uuid ?? this.uuid,
      reviewUuid: reviewUuid ?? this.reviewUuid,
      kind: kind ?? this.kind,
      value: value ?? this.value,
      sortKey: sortKey ?? this.sortKey,
      selected: selected ?? this.selected,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (uuid.present) {
      map['uuid'] = Variable<Uint8List>(uuid.value);
    }
    if (reviewUuid.present) {
      map['review_uuid'] = Variable<Uint8List>(reviewUuid.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (value.present) {
      map['value'] = Variable<String>(value.value);
    }
    if (sortKey.present) {
      map['sort_key'] = Variable<String>(sortKey.value);
    }
    if (selected.present) {
      map['selected'] = Variable<bool>(selected.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ReviewBlocksCompanion(')
          ..write('id: $id, ')
          ..write('uuid: $uuid, ')
          ..write('reviewUuid: $reviewUuid, ')
          ..write('kind: $kind, ')
          ..write('value: $value, ')
          ..write('sortKey: $sortKey, ')
          ..write('selected: $selected, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $NotesTable notes = $NotesTable(this);
  late final $FieldDictionaryTable fieldDictionary = $FieldDictionaryTable(
    this,
  );
  late final $NoteAttributesTable noteAttributes = $NoteAttributesTable(this);
  late final $OpJournalTable opJournal = $OpJournalTable(this);
  late final $SettingsTable settings = $SettingsTable(this);
  late final $NoteCompletionsTable noteCompletions = $NoteCompletionsTable(
    this,
  );
  late final $FolderAliasesTable folderAliases = $FolderAliasesTable(this);
  late final $FilesStatesTable filesStates = $FilesStatesTable(this);
  late final $DrawingPreviewsTable drawingPreviews = $DrawingPreviewsTable(
    this,
  );
  late final $CalendarLayersTable calendarLayers = $CalendarLayersTable(this);
  late final $CalendarEntriesTable calendarEntries = $CalendarEntriesTable(
    this,
  );
  late final $ReviewTypesTable reviewTypes = $ReviewTypesTable(this);
  late final $ReviewHeadingsTable reviewHeadings = $ReviewHeadingsTable(this);
  late final $ReviewsTable reviews = $ReviewsTable(this);
  late final $ReviewBlocksTable reviewBlocks = $ReviewBlocksTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    notes,
    fieldDictionary,
    noteAttributes,
    opJournal,
    settings,
    noteCompletions,
    folderAliases,
    filesStates,
    drawingPreviews,
    calendarLayers,
    calendarEntries,
    reviewTypes,
    reviewHeadings,
    reviews,
    reviewBlocks,
  ];
}

typedef $$NotesTableCreateCompanionBuilder = NotesCompanion Function({
  Value<int> id,
  required Uint8List uuid,
  Value<int?> parentId,
  Value<String> sortKey,
  Value<String> title,
  Value<String> content,
  required DateTime createdAt,
  required DateTime updatedAt,
  Value<DateTime?> deletedAt,
  Value<DateTime?> doneAt,
  Value<int> version,
});
typedef $$NotesTableUpdateCompanionBuilder = NotesCompanion Function({
  Value<int> id,
  Value<Uint8List> uuid,
  Value<int?> parentId,
  Value<String> sortKey,
  Value<String> title,
  Value<String> content,
  Value<DateTime> createdAt,
  Value<DateTime> updatedAt,
  Value<DateTime?> deletedAt,
  Value<DateTime?> doneAt,
  Value<int> version,
});

class $$NotesTableFilterComposer extends Composer<_$AppDatabase, $NotesTable> {
  $$NotesTableFilterComposer({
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

  ColumnFilters<Uint8List> get uuid => $composableBuilder(
    column: $table.uuid,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get parentId => $composableBuilder(
    column: $table.parentId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sortKey => $composableBuilder(
    column: $table.sortKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get content => $composableBuilder(
    column: $table.content,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get doneAt => $composableBuilder(
    column: $table.doneAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnFilters(column),
  );
}

class $$NotesTableOrderingComposer
    extends Composer<_$AppDatabase, $NotesTable> {
  $$NotesTableOrderingComposer({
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

  ColumnOrderings<Uint8List> get uuid => $composableBuilder(
    column: $table.uuid,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get parentId => $composableBuilder(
    column: $table.parentId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sortKey => $composableBuilder(
    column: $table.sortKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get content => $composableBuilder(
    column: $table.content,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get doneAt => $composableBuilder(
    column: $table.doneAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$NotesTableAnnotationComposer
    extends Composer<_$AppDatabase, $NotesTable> {
  $$NotesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<Uint8List> get uuid =>
      $composableBuilder(column: $table.uuid, builder: (column) => column);

  GeneratedColumn<int> get parentId =>
      $composableBuilder(column: $table.parentId, builder: (column) => column);

  GeneratedColumn<String> get sortKey =>
      $composableBuilder(column: $table.sortKey, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get content =>
      $composableBuilder(column: $table.content, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get doneAt =>
      $composableBuilder(column: $table.doneAt, builder: (column) => column);

  GeneratedColumn<int> get version =>
      $composableBuilder(column: $table.version, builder: (column) => column);
}

class $$NotesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $NotesTable,
          Note,
          $$NotesTableFilterComposer,
          $$NotesTableOrderingComposer,
          $$NotesTableAnnotationComposer,
          $$NotesTableCreateCompanionBuilder,
          $$NotesTableUpdateCompanionBuilder,
          (Note, BaseReferences<_$AppDatabase, $NotesTable, Note>),
          Note,
          PrefetchHooks Function()
        > {
  $$NotesTableTableManager(_$AppDatabase db, $NotesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$NotesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$NotesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$NotesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<Uint8List> uuid = const Value.absent(),
                Value<int?> parentId = const Value.absent(),
                Value<String> sortKey = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String> content = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<DateTime?> doneAt = const Value.absent(),
                Value<int> version = const Value.absent(),
              }) => NotesCompanion(
                id: id,
                uuid: uuid,
                parentId: parentId,
                sortKey: sortKey,
                title: title,
                content: content,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                doneAt: doneAt,
                version: version,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required Uint8List uuid,
                Value<int?> parentId = const Value.absent(),
                Value<String> sortKey = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String> content = const Value.absent(),
                required DateTime createdAt,
                required DateTime updatedAt,
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<DateTime?> doneAt = const Value.absent(),
                Value<int> version = const Value.absent(),
              }) => NotesCompanion.insert(
                id: id,
                uuid: uuid,
                parentId: parentId,
                sortKey: sortKey,
                title: title,
                content: content,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                doneAt: doneAt,
                version: version,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$NotesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $NotesTable,
      Note,
      $$NotesTableFilterComposer,
      $$NotesTableOrderingComposer,
      $$NotesTableAnnotationComposer,
      $$NotesTableCreateCompanionBuilder,
      $$NotesTableUpdateCompanionBuilder,
      (Note, BaseReferences<_$AppDatabase, $NotesTable, Note>),
      Note,
      PrefetchHooks Function()
    >;
typedef $$FieldDictionaryTableCreateCompanionBuilder =
    FieldDictionaryCompanion Function({
      Value<int> code,
      required String name,
      required String valueType,
    });
typedef $$FieldDictionaryTableUpdateCompanionBuilder =
    FieldDictionaryCompanion Function({
      Value<int> code,
      Value<String> name,
      Value<String> valueType,
    });

class $$FieldDictionaryTableFilterComposer
    extends Composer<_$AppDatabase, $FieldDictionaryTable> {
  $$FieldDictionaryTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get code => $composableBuilder(
    column: $table.code,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get valueType => $composableBuilder(
    column: $table.valueType,
    builder: (column) => ColumnFilters(column),
  );
}

class $$FieldDictionaryTableOrderingComposer
    extends Composer<_$AppDatabase, $FieldDictionaryTable> {
  $$FieldDictionaryTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get code => $composableBuilder(
    column: $table.code,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get valueType => $composableBuilder(
    column: $table.valueType,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$FieldDictionaryTableAnnotationComposer
    extends Composer<_$AppDatabase, $FieldDictionaryTable> {
  $$FieldDictionaryTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get code =>
      $composableBuilder(column: $table.code, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get valueType =>
      $composableBuilder(column: $table.valueType, builder: (column) => column);
}

class $$FieldDictionaryTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $FieldDictionaryTable,
          FieldDictionaryData,
          $$FieldDictionaryTableFilterComposer,
          $$FieldDictionaryTableOrderingComposer,
          $$FieldDictionaryTableAnnotationComposer,
          $$FieldDictionaryTableCreateCompanionBuilder,
          $$FieldDictionaryTableUpdateCompanionBuilder,
          (
            FieldDictionaryData,
            BaseReferences<
              _$AppDatabase,
              $FieldDictionaryTable,
              FieldDictionaryData
            >,
          ),
          FieldDictionaryData,
          PrefetchHooks Function()
        > {
  $$FieldDictionaryTableTableManager(
    _$AppDatabase db,
    $FieldDictionaryTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$FieldDictionaryTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$FieldDictionaryTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$FieldDictionaryTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> code = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> valueType = const Value.absent(),
              }) => FieldDictionaryCompanion(
                code: code,
                name: name,
                valueType: valueType,
              ),
          createCompanionCallback:
              ({
                Value<int> code = const Value.absent(),
                required String name,
                required String valueType,
              }) => FieldDictionaryCompanion.insert(
                code: code,
                name: name,
                valueType: valueType,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$FieldDictionaryTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $FieldDictionaryTable,
      FieldDictionaryData,
      $$FieldDictionaryTableFilterComposer,
      $$FieldDictionaryTableOrderingComposer,
      $$FieldDictionaryTableAnnotationComposer,
      $$FieldDictionaryTableCreateCompanionBuilder,
      $$FieldDictionaryTableUpdateCompanionBuilder,
      (
        FieldDictionaryData,
        BaseReferences<
          _$AppDatabase,
          $FieldDictionaryTable,
          FieldDictionaryData
        >,
      ),
      FieldDictionaryData,
      PrefetchHooks Function()
    >;
typedef $$NoteAttributesTableCreateCompanionBuilder =
    NoteAttributesCompanion Function({
      required int noteId,
      required int fieldCode,
      required String value,
      Value<int> rowid,
    });
typedef $$NoteAttributesTableUpdateCompanionBuilder =
    NoteAttributesCompanion Function({
      Value<int> noteId,
      Value<int> fieldCode,
      Value<String> value,
      Value<int> rowid,
    });

class $$NoteAttributesTableFilterComposer
    extends Composer<_$AppDatabase, $NoteAttributesTable> {
  $$NoteAttributesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get noteId => $composableBuilder(
    column: $table.noteId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get fieldCode => $composableBuilder(
    column: $table.fieldCode,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnFilters(column),
  );
}

class $$NoteAttributesTableOrderingComposer
    extends Composer<_$AppDatabase, $NoteAttributesTable> {
  $$NoteAttributesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get noteId => $composableBuilder(
    column: $table.noteId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get fieldCode => $composableBuilder(
    column: $table.fieldCode,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$NoteAttributesTableAnnotationComposer
    extends Composer<_$AppDatabase, $NoteAttributesTable> {
  $$NoteAttributesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get noteId =>
      $composableBuilder(column: $table.noteId, builder: (column) => column);

  GeneratedColumn<int> get fieldCode =>
      $composableBuilder(column: $table.fieldCode, builder: (column) => column);

  GeneratedColumn<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => column);
}

class $$NoteAttributesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $NoteAttributesTable,
          NoteAttribute,
          $$NoteAttributesTableFilterComposer,
          $$NoteAttributesTableOrderingComposer,
          $$NoteAttributesTableAnnotationComposer,
          $$NoteAttributesTableCreateCompanionBuilder,
          $$NoteAttributesTableUpdateCompanionBuilder,
          (
            NoteAttribute,
            BaseReferences<_$AppDatabase, $NoteAttributesTable, NoteAttribute>,
          ),
          NoteAttribute,
          PrefetchHooks Function()
        > {
  $$NoteAttributesTableTableManager(
    _$AppDatabase db,
    $NoteAttributesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$NoteAttributesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$NoteAttributesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$NoteAttributesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> noteId = const Value.absent(),
                Value<int> fieldCode = const Value.absent(),
                Value<String> value = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => NoteAttributesCompanion(
                noteId: noteId,
                fieldCode: fieldCode,
                value: value,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required int noteId,
                required int fieldCode,
                required String value,
                Value<int> rowid = const Value.absent(),
              }) => NoteAttributesCompanion.insert(
                noteId: noteId,
                fieldCode: fieldCode,
                value: value,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$NoteAttributesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $NoteAttributesTable,
      NoteAttribute,
      $$NoteAttributesTableFilterComposer,
      $$NoteAttributesTableOrderingComposer,
      $$NoteAttributesTableAnnotationComposer,
      $$NoteAttributesTableCreateCompanionBuilder,
      $$NoteAttributesTableUpdateCompanionBuilder,
      (
        NoteAttribute,
        BaseReferences<_$AppDatabase, $NoteAttributesTable, NoteAttribute>,
      ),
      NoteAttribute,
      PrefetchHooks Function()
    >;
typedef $$OpJournalTableCreateCompanionBuilder = OpJournalCompanion Function({
  Value<int> seq,
  required Uint8List deviceId,
  required String opType,
  required Uint8List entityUuid,
  Value<String> payload,
  required String txId,
  required DateTime createdAt,
});
typedef $$OpJournalTableUpdateCompanionBuilder = OpJournalCompanion Function({
  Value<int> seq,
  Value<Uint8List> deviceId,
  Value<String> opType,
  Value<Uint8List> entityUuid,
  Value<String> payload,
  Value<String> txId,
  Value<DateTime> createdAt,
});

class $$OpJournalTableFilterComposer
    extends Composer<_$AppDatabase, $OpJournalTable> {
  $$OpJournalTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get seq => $composableBuilder(
    column: $table.seq,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<Uint8List> get deviceId => $composableBuilder(
    column: $table.deviceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get opType => $composableBuilder(
    column: $table.opType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<Uint8List> get entityUuid => $composableBuilder(
    column: $table.entityUuid,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payload => $composableBuilder(
    column: $table.payload,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get txId => $composableBuilder(
    column: $table.txId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$OpJournalTableOrderingComposer
    extends Composer<_$AppDatabase, $OpJournalTable> {
  $$OpJournalTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get seq => $composableBuilder(
    column: $table.seq,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<Uint8List> get deviceId => $composableBuilder(
    column: $table.deviceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get opType => $composableBuilder(
    column: $table.opType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<Uint8List> get entityUuid => $composableBuilder(
    column: $table.entityUuid,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payload => $composableBuilder(
    column: $table.payload,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get txId => $composableBuilder(
    column: $table.txId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$OpJournalTableAnnotationComposer
    extends Composer<_$AppDatabase, $OpJournalTable> {
  $$OpJournalTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get seq =>
      $composableBuilder(column: $table.seq, builder: (column) => column);

  GeneratedColumn<Uint8List> get deviceId =>
      $composableBuilder(column: $table.deviceId, builder: (column) => column);

  GeneratedColumn<String> get opType =>
      $composableBuilder(column: $table.opType, builder: (column) => column);

  GeneratedColumn<Uint8List> get entityUuid => $composableBuilder(
    column: $table.entityUuid,
    builder: (column) => column,
  );

  GeneratedColumn<String> get payload =>
      $composableBuilder(column: $table.payload, builder: (column) => column);

  GeneratedColumn<String> get txId =>
      $composableBuilder(column: $table.txId, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$OpJournalTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $OpJournalTable,
          OpJournalData,
          $$OpJournalTableFilterComposer,
          $$OpJournalTableOrderingComposer,
          $$OpJournalTableAnnotationComposer,
          $$OpJournalTableCreateCompanionBuilder,
          $$OpJournalTableUpdateCompanionBuilder,
          (
            OpJournalData,
            BaseReferences<_$AppDatabase, $OpJournalTable, OpJournalData>,
          ),
          OpJournalData,
          PrefetchHooks Function()
        > {
  $$OpJournalTableTableManager(_$AppDatabase db, $OpJournalTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$OpJournalTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$OpJournalTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$OpJournalTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> seq = const Value.absent(),
                Value<Uint8List> deviceId = const Value.absent(),
                Value<String> opType = const Value.absent(),
                Value<Uint8List> entityUuid = const Value.absent(),
                Value<String> payload = const Value.absent(),
                Value<String> txId = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
              }) => OpJournalCompanion(
                seq: seq,
                deviceId: deviceId,
                opType: opType,
                entityUuid: entityUuid,
                payload: payload,
                txId: txId,
                createdAt: createdAt,
              ),
          createCompanionCallback:
              ({
                Value<int> seq = const Value.absent(),
                required Uint8List deviceId,
                required String opType,
                required Uint8List entityUuid,
                Value<String> payload = const Value.absent(),
                required String txId,
                required DateTime createdAt,
              }) => OpJournalCompanion.insert(
                seq: seq,
                deviceId: deviceId,
                opType: opType,
                entityUuid: entityUuid,
                payload: payload,
                txId: txId,
                createdAt: createdAt,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$OpJournalTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $OpJournalTable,
      OpJournalData,
      $$OpJournalTableFilterComposer,
      $$OpJournalTableOrderingComposer,
      $$OpJournalTableAnnotationComposer,
      $$OpJournalTableCreateCompanionBuilder,
      $$OpJournalTableUpdateCompanionBuilder,
      (
        OpJournalData,
        BaseReferences<_$AppDatabase, $OpJournalTable, OpJournalData>,
      ),
      OpJournalData,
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
    extends Composer<_$AppDatabase, $SettingsTable> {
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
    extends Composer<_$AppDatabase, $SettingsTable> {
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
    extends Composer<_$AppDatabase, $SettingsTable> {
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
          _$AppDatabase,
          $SettingsTable,
          Setting,
          $$SettingsTableFilterComposer,
          $$SettingsTableOrderingComposer,
          $$SettingsTableAnnotationComposer,
          $$SettingsTableCreateCompanionBuilder,
          $$SettingsTableUpdateCompanionBuilder,
          (Setting, BaseReferences<_$AppDatabase, $SettingsTable, Setting>),
          Setting,
          PrefetchHooks Function()
        > {
  $$SettingsTableTableManager(_$AppDatabase db, $SettingsTable table)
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
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SettingsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SettingsTable,
      Setting,
      $$SettingsTableFilterComposer,
      $$SettingsTableOrderingComposer,
      $$SettingsTableAnnotationComposer,
      $$SettingsTableCreateCompanionBuilder,
      $$SettingsTableUpdateCompanionBuilder,
      (Setting, BaseReferences<_$AppDatabase, $SettingsTable, Setting>),
      Setting,
      PrefetchHooks Function()
    >;
typedef $$NoteCompletionsTableCreateCompanionBuilder =
    NoteCompletionsCompanion Function({
      Value<int> id,
      required int noteId,
      required DateTime doneAt,
      required DateTime createdAt,
      required int value,
      required String deadlineDate,
    });
typedef $$NoteCompletionsTableUpdateCompanionBuilder =
    NoteCompletionsCompanion Function({
      Value<int> id,
      Value<int> noteId,
      Value<DateTime> doneAt,
      Value<DateTime> createdAt,
      Value<int> value,
      Value<String> deadlineDate,
    });

class $$NoteCompletionsTableFilterComposer
    extends Composer<_$AppDatabase, $NoteCompletionsTable> {
  $$NoteCompletionsTableFilterComposer({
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

  ColumnFilters<int> get noteId => $composableBuilder(
    column: $table.noteId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get doneAt => $composableBuilder(
    column: $table.doneAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get deadlineDate => $composableBuilder(
    column: $table.deadlineDate,
    builder: (column) => ColumnFilters(column),
  );
}

class $$NoteCompletionsTableOrderingComposer
    extends Composer<_$AppDatabase, $NoteCompletionsTable> {
  $$NoteCompletionsTableOrderingComposer({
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

  ColumnOrderings<int> get noteId => $composableBuilder(
    column: $table.noteId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get doneAt => $composableBuilder(
    column: $table.doneAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get deadlineDate => $composableBuilder(
    column: $table.deadlineDate,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$NoteCompletionsTableAnnotationComposer
    extends Composer<_$AppDatabase, $NoteCompletionsTable> {
  $$NoteCompletionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get noteId =>
      $composableBuilder(column: $table.noteId, builder: (column) => column);

  GeneratedColumn<DateTime> get doneAt =>
      $composableBuilder(column: $table.doneAt, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<int> get value =>
      $composableBuilder(column: $table.value, builder: (column) => column);

  GeneratedColumn<String> get deadlineDate => $composableBuilder(
    column: $table.deadlineDate,
    builder: (column) => column,
  );
}

class $$NoteCompletionsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $NoteCompletionsTable,
          NoteCompletion,
          $$NoteCompletionsTableFilterComposer,
          $$NoteCompletionsTableOrderingComposer,
          $$NoteCompletionsTableAnnotationComposer,
          $$NoteCompletionsTableCreateCompanionBuilder,
          $$NoteCompletionsTableUpdateCompanionBuilder,
          (
            NoteCompletion,
            BaseReferences<
              _$AppDatabase,
              $NoteCompletionsTable,
              NoteCompletion
            >,
          ),
          NoteCompletion,
          PrefetchHooks Function()
        > {
  $$NoteCompletionsTableTableManager(
    _$AppDatabase db,
    $NoteCompletionsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$NoteCompletionsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$NoteCompletionsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$NoteCompletionsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> noteId = const Value.absent(),
                Value<DateTime> doneAt = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<int> value = const Value.absent(),
                Value<String> deadlineDate = const Value.absent(),
              }) => NoteCompletionsCompanion(
                id: id,
                noteId: noteId,
                doneAt: doneAt,
                createdAt: createdAt,
                value: value,
                deadlineDate: deadlineDate,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required int noteId,
                required DateTime doneAt,
                required DateTime createdAt,
                required int value,
                required String deadlineDate,
              }) => NoteCompletionsCompanion.insert(
                id: id,
                noteId: noteId,
                doneAt: doneAt,
                createdAt: createdAt,
                value: value,
                deadlineDate: deadlineDate,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$NoteCompletionsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $NoteCompletionsTable,
      NoteCompletion,
      $$NoteCompletionsTableFilterComposer,
      $$NoteCompletionsTableOrderingComposer,
      $$NoteCompletionsTableAnnotationComposer,
      $$NoteCompletionsTableCreateCompanionBuilder,
      $$NoteCompletionsTableUpdateCompanionBuilder,
      (
        NoteCompletion,
        BaseReferences<_$AppDatabase, $NoteCompletionsTable, NoteCompletion>,
      ),
      NoteCompletion,
      PrefetchHooks Function()
    >;
typedef $$FolderAliasesTableCreateCompanionBuilder =
    FolderAliasesCompanion Function({
      required String name,
      Value<bool> isEnabled,
      required DateTime createdAt,
      required DateTime updatedAt,
      Value<int> rowid,
    });
typedef $$FolderAliasesTableUpdateCompanionBuilder =
    FolderAliasesCompanion Function({
      Value<String> name,
      Value<bool> isEnabled,
      Value<DateTime> createdAt,
      Value<DateTime> updatedAt,
      Value<int> rowid,
    });

class $$FolderAliasesTableFilterComposer
    extends Composer<_$AppDatabase, $FolderAliasesTable> {
  $$FolderAliasesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isEnabled => $composableBuilder(
    column: $table.isEnabled,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$FolderAliasesTableOrderingComposer
    extends Composer<_$AppDatabase, $FolderAliasesTable> {
  $$FolderAliasesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isEnabled => $composableBuilder(
    column: $table.isEnabled,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$FolderAliasesTableAnnotationComposer
    extends Composer<_$AppDatabase, $FolderAliasesTable> {
  $$FolderAliasesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<bool> get isEnabled =>
      $composableBuilder(column: $table.isEnabled, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$FolderAliasesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $FolderAliasesTable,
          FolderAlias,
          $$FolderAliasesTableFilterComposer,
          $$FolderAliasesTableOrderingComposer,
          $$FolderAliasesTableAnnotationComposer,
          $$FolderAliasesTableCreateCompanionBuilder,
          $$FolderAliasesTableUpdateCompanionBuilder,
          (
            FolderAlias,
            BaseReferences<_$AppDatabase, $FolderAliasesTable, FolderAlias>,
          ),
          FolderAlias,
          PrefetchHooks Function()
        > {
  $$FolderAliasesTableTableManager(_$AppDatabase db, $FolderAliasesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$FolderAliasesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$FolderAliasesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$FolderAliasesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> name = const Value.absent(),
                Value<bool> isEnabled = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => FolderAliasesCompanion(
                name: name,
                isEnabled: isEnabled,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String name,
                Value<bool> isEnabled = const Value.absent(),
                required DateTime createdAt,
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => FolderAliasesCompanion.insert(
                name: name,
                isEnabled: isEnabled,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$FolderAliasesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $FolderAliasesTable,
      FolderAlias,
      $$FolderAliasesTableFilterComposer,
      $$FolderAliasesTableOrderingComposer,
      $$FolderAliasesTableAnnotationComposer,
      $$FolderAliasesTableCreateCompanionBuilder,
      $$FolderAliasesTableUpdateCompanionBuilder,
      (
        FolderAlias,
        BaseReferences<_$AppDatabase, $FolderAliasesTable, FolderAlias>,
      ),
      FolderAlias,
      PrefetchHooks Function()
    >;
typedef $$FilesStatesTableCreateCompanionBuilder =
    FilesStatesCompanion Function({
      required String fileKey,
      required String fileHash,
      Value<String?> title,
      Value<String?> description,
      Value<int> rating,
      Value<String> stateJson,
      required DateTime createdAt,
      required DateTime updatedAt,
      Value<int> rowid,
    });
typedef $$FilesStatesTableUpdateCompanionBuilder =
    FilesStatesCompanion Function({
      Value<String> fileKey,
      Value<String> fileHash,
      Value<String?> title,
      Value<String?> description,
      Value<int> rating,
      Value<String> stateJson,
      Value<DateTime> createdAt,
      Value<DateTime> updatedAt,
      Value<int> rowid,
    });

class $$FilesStatesTableFilterComposer
    extends Composer<_$AppDatabase, $FilesStatesTable> {
  $$FilesStatesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get fileKey => $composableBuilder(
    column: $table.fileKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get fileHash => $composableBuilder(
    column: $table.fileHash,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get rating => $composableBuilder(
    column: $table.rating,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get stateJson => $composableBuilder(
    column: $table.stateJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$FilesStatesTableOrderingComposer
    extends Composer<_$AppDatabase, $FilesStatesTable> {
  $$FilesStatesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get fileKey => $composableBuilder(
    column: $table.fileKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get fileHash => $composableBuilder(
    column: $table.fileHash,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get rating => $composableBuilder(
    column: $table.rating,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get stateJson => $composableBuilder(
    column: $table.stateJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$FilesStatesTableAnnotationComposer
    extends Composer<_$AppDatabase, $FilesStatesTable> {
  $$FilesStatesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get fileKey =>
      $composableBuilder(column: $table.fileKey, builder: (column) => column);

  GeneratedColumn<String> get fileHash =>
      $composableBuilder(column: $table.fileHash, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => column,
  );

  GeneratedColumn<int> get rating =>
      $composableBuilder(column: $table.rating, builder: (column) => column);

  GeneratedColumn<String> get stateJson =>
      $composableBuilder(column: $table.stateJson, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$FilesStatesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $FilesStatesTable,
          FileState,
          $$FilesStatesTableFilterComposer,
          $$FilesStatesTableOrderingComposer,
          $$FilesStatesTableAnnotationComposer,
          $$FilesStatesTableCreateCompanionBuilder,
          $$FilesStatesTableUpdateCompanionBuilder,
          (
            FileState,
            BaseReferences<_$AppDatabase, $FilesStatesTable, FileState>,
          ),
          FileState,
          PrefetchHooks Function()
        > {
  $$FilesStatesTableTableManager(_$AppDatabase db, $FilesStatesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$FilesStatesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$FilesStatesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$FilesStatesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> fileKey = const Value.absent(),
                Value<String> fileHash = const Value.absent(),
                Value<String?> title = const Value.absent(),
                Value<String?> description = const Value.absent(),
                Value<int> rating = const Value.absent(),
                Value<String> stateJson = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => FilesStatesCompanion(
                fileKey: fileKey,
                fileHash: fileHash,
                title: title,
                description: description,
                rating: rating,
                stateJson: stateJson,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String fileKey,
                required String fileHash,
                Value<String?> title = const Value.absent(),
                Value<String?> description = const Value.absent(),
                Value<int> rating = const Value.absent(),
                Value<String> stateJson = const Value.absent(),
                required DateTime createdAt,
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => FilesStatesCompanion.insert(
                fileKey: fileKey,
                fileHash: fileHash,
                title: title,
                description: description,
                rating: rating,
                stateJson: stateJson,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$FilesStatesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $FilesStatesTable,
      FileState,
      $$FilesStatesTableFilterComposer,
      $$FilesStatesTableOrderingComposer,
      $$FilesStatesTableAnnotationComposer,
      $$FilesStatesTableCreateCompanionBuilder,
      $$FilesStatesTableUpdateCompanionBuilder,
      (FileState, BaseReferences<_$AppDatabase, $FilesStatesTable, FileState>),
      FileState,
      PrefetchHooks Function()
    >;
typedef $$DrawingPreviewsTableCreateCompanionBuilder =
    DrawingPreviewsCompanion Function({
      required Uint8List noteUuid,
      required Uint8List png,
      required DateTime updatedAt,
      Value<int> rowid,
    });
typedef $$DrawingPreviewsTableUpdateCompanionBuilder =
    DrawingPreviewsCompanion Function({
      Value<Uint8List> noteUuid,
      Value<Uint8List> png,
      Value<DateTime> updatedAt,
      Value<int> rowid,
    });

class $$DrawingPreviewsTableFilterComposer
    extends Composer<_$AppDatabase, $DrawingPreviewsTable> {
  $$DrawingPreviewsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<Uint8List> get noteUuid => $composableBuilder(
    column: $table.noteUuid,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<Uint8List> get png => $composableBuilder(
    column: $table.png,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$DrawingPreviewsTableOrderingComposer
    extends Composer<_$AppDatabase, $DrawingPreviewsTable> {
  $$DrawingPreviewsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<Uint8List> get noteUuid => $composableBuilder(
    column: $table.noteUuid,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<Uint8List> get png => $composableBuilder(
    column: $table.png,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$DrawingPreviewsTableAnnotationComposer
    extends Composer<_$AppDatabase, $DrawingPreviewsTable> {
  $$DrawingPreviewsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<Uint8List> get noteUuid =>
      $composableBuilder(column: $table.noteUuid, builder: (column) => column);

  GeneratedColumn<Uint8List> get png =>
      $composableBuilder(column: $table.png, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$DrawingPreviewsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $DrawingPreviewsTable,
          DrawingPreview,
          $$DrawingPreviewsTableFilterComposer,
          $$DrawingPreviewsTableOrderingComposer,
          $$DrawingPreviewsTableAnnotationComposer,
          $$DrawingPreviewsTableCreateCompanionBuilder,
          $$DrawingPreviewsTableUpdateCompanionBuilder,
          (
            DrawingPreview,
            BaseReferences<
              _$AppDatabase,
              $DrawingPreviewsTable,
              DrawingPreview
            >,
          ),
          DrawingPreview,
          PrefetchHooks Function()
        > {
  $$DrawingPreviewsTableTableManager(
    _$AppDatabase db,
    $DrawingPreviewsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$DrawingPreviewsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$DrawingPreviewsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$DrawingPreviewsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<Uint8List> noteUuid = const Value.absent(),
                Value<Uint8List> png = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => DrawingPreviewsCompanion(
                noteUuid: noteUuid,
                png: png,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required Uint8List noteUuid,
                required Uint8List png,
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => DrawingPreviewsCompanion.insert(
                noteUuid: noteUuid,
                png: png,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$DrawingPreviewsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $DrawingPreviewsTable,
      DrawingPreview,
      $$DrawingPreviewsTableFilterComposer,
      $$DrawingPreviewsTableOrderingComposer,
      $$DrawingPreviewsTableAnnotationComposer,
      $$DrawingPreviewsTableCreateCompanionBuilder,
      $$DrawingPreviewsTableUpdateCompanionBuilder,
      (
        DrawingPreview,
        BaseReferences<_$AppDatabase, $DrawingPreviewsTable, DrawingPreview>,
      ),
      DrawingPreview,
      PrefetchHooks Function()
    >;
typedef $$CalendarLayersTableCreateCompanionBuilder =
    CalendarLayersCompanion Function({
      Value<int> id,
      required Uint8List uuid,
      Value<String> name,
      Value<String> sortKey,
      Value<bool> bold,
      Value<String?> textColor,
      Value<String?> backgroundColor,
      Value<bool> showAsBadge,
      Value<String> icon,
      required DateTime createdAt,
      required DateTime updatedAt,
    });
typedef $$CalendarLayersTableUpdateCompanionBuilder =
    CalendarLayersCompanion Function({
      Value<int> id,
      Value<Uint8List> uuid,
      Value<String> name,
      Value<String> sortKey,
      Value<bool> bold,
      Value<String?> textColor,
      Value<String?> backgroundColor,
      Value<bool> showAsBadge,
      Value<String> icon,
      Value<DateTime> createdAt,
      Value<DateTime> updatedAt,
    });

class $$CalendarLayersTableFilterComposer
    extends Composer<_$AppDatabase, $CalendarLayersTable> {
  $$CalendarLayersTableFilterComposer({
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

  ColumnFilters<Uint8List> get uuid => $composableBuilder(
    column: $table.uuid,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sortKey => $composableBuilder(
    column: $table.sortKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get bold => $composableBuilder(
    column: $table.bold,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get textColor => $composableBuilder(
    column: $table.textColor,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get backgroundColor => $composableBuilder(
    column: $table.backgroundColor,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get showAsBadge => $composableBuilder(
    column: $table.showAsBadge,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get icon => $composableBuilder(
    column: $table.icon,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CalendarLayersTableOrderingComposer
    extends Composer<_$AppDatabase, $CalendarLayersTable> {
  $$CalendarLayersTableOrderingComposer({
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

  ColumnOrderings<Uint8List> get uuid => $composableBuilder(
    column: $table.uuid,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sortKey => $composableBuilder(
    column: $table.sortKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get bold => $composableBuilder(
    column: $table.bold,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get textColor => $composableBuilder(
    column: $table.textColor,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get backgroundColor => $composableBuilder(
    column: $table.backgroundColor,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get showAsBadge => $composableBuilder(
    column: $table.showAsBadge,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get icon => $composableBuilder(
    column: $table.icon,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CalendarLayersTableAnnotationComposer
    extends Composer<_$AppDatabase, $CalendarLayersTable> {
  $$CalendarLayersTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<Uint8List> get uuid =>
      $composableBuilder(column: $table.uuid, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get sortKey =>
      $composableBuilder(column: $table.sortKey, builder: (column) => column);

  GeneratedColumn<bool> get bold =>
      $composableBuilder(column: $table.bold, builder: (column) => column);

  GeneratedColumn<String> get textColor =>
      $composableBuilder(column: $table.textColor, builder: (column) => column);

  GeneratedColumn<String> get backgroundColor => $composableBuilder(
    column: $table.backgroundColor,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get showAsBadge => $composableBuilder(
    column: $table.showAsBadge,
    builder: (column) => column,
  );

  GeneratedColumn<String> get icon =>
      $composableBuilder(column: $table.icon, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$CalendarLayersTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $CalendarLayersTable,
          CalendarLayerRow,
          $$CalendarLayersTableFilterComposer,
          $$CalendarLayersTableOrderingComposer,
          $$CalendarLayersTableAnnotationComposer,
          $$CalendarLayersTableCreateCompanionBuilder,
          $$CalendarLayersTableUpdateCompanionBuilder,
          (
            CalendarLayerRow,
            BaseReferences<
              _$AppDatabase,
              $CalendarLayersTable,
              CalendarLayerRow
            >,
          ),
          CalendarLayerRow,
          PrefetchHooks Function()
        > {
  $$CalendarLayersTableTableManager(
    _$AppDatabase db,
    $CalendarLayersTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CalendarLayersTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CalendarLayersTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CalendarLayersTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<Uint8List> uuid = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> sortKey = const Value.absent(),
                Value<bool> bold = const Value.absent(),
                Value<String?> textColor = const Value.absent(),
                Value<String?> backgroundColor = const Value.absent(),
                Value<bool> showAsBadge = const Value.absent(),
                Value<String> icon = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
              }) => CalendarLayersCompanion(
                id: id,
                uuid: uuid,
                name: name,
                sortKey: sortKey,
                bold: bold,
                textColor: textColor,
                backgroundColor: backgroundColor,
                showAsBadge: showAsBadge,
                icon: icon,
                createdAt: createdAt,
                updatedAt: updatedAt,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required Uint8List uuid,
                Value<String> name = const Value.absent(),
                Value<String> sortKey = const Value.absent(),
                Value<bool> bold = const Value.absent(),
                Value<String?> textColor = const Value.absent(),
                Value<String?> backgroundColor = const Value.absent(),
                Value<bool> showAsBadge = const Value.absent(),
                Value<String> icon = const Value.absent(),
                required DateTime createdAt,
                required DateTime updatedAt,
              }) => CalendarLayersCompanion.insert(
                id: id,
                uuid: uuid,
                name: name,
                sortKey: sortKey,
                bold: bold,
                textColor: textColor,
                backgroundColor: backgroundColor,
                showAsBadge: showAsBadge,
                icon: icon,
                createdAt: createdAt,
                updatedAt: updatedAt,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CalendarLayersTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $CalendarLayersTable,
      CalendarLayerRow,
      $$CalendarLayersTableFilterComposer,
      $$CalendarLayersTableOrderingComposer,
      $$CalendarLayersTableAnnotationComposer,
      $$CalendarLayersTableCreateCompanionBuilder,
      $$CalendarLayersTableUpdateCompanionBuilder,
      (
        CalendarLayerRow,
        BaseReferences<_$AppDatabase, $CalendarLayersTable, CalendarLayerRow>,
      ),
      CalendarLayerRow,
      PrefetchHooks Function()
    >;
typedef $$CalendarEntriesTableCreateCompanionBuilder =
    CalendarEntriesCompanion Function({
      Value<int> id,
      required Uint8List layerUuid,
      required String date,
      Value<String?> title,
    });
typedef $$CalendarEntriesTableUpdateCompanionBuilder =
    CalendarEntriesCompanion Function({
      Value<int> id,
      Value<Uint8List> layerUuid,
      Value<String> date,
      Value<String?> title,
    });

class $$CalendarEntriesTableFilterComposer
    extends Composer<_$AppDatabase, $CalendarEntriesTable> {
  $$CalendarEntriesTableFilterComposer({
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

  ColumnFilters<Uint8List> get layerUuid => $composableBuilder(
    column: $table.layerUuid,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get date => $composableBuilder(
    column: $table.date,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CalendarEntriesTableOrderingComposer
    extends Composer<_$AppDatabase, $CalendarEntriesTable> {
  $$CalendarEntriesTableOrderingComposer({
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

  ColumnOrderings<Uint8List> get layerUuid => $composableBuilder(
    column: $table.layerUuid,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get date => $composableBuilder(
    column: $table.date,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CalendarEntriesTableAnnotationComposer
    extends Composer<_$AppDatabase, $CalendarEntriesTable> {
  $$CalendarEntriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<Uint8List> get layerUuid =>
      $composableBuilder(column: $table.layerUuid, builder: (column) => column);

  GeneratedColumn<String> get date =>
      $composableBuilder(column: $table.date, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);
}

class $$CalendarEntriesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $CalendarEntriesTable,
          CalendarEntryRow,
          $$CalendarEntriesTableFilterComposer,
          $$CalendarEntriesTableOrderingComposer,
          $$CalendarEntriesTableAnnotationComposer,
          $$CalendarEntriesTableCreateCompanionBuilder,
          $$CalendarEntriesTableUpdateCompanionBuilder,
          (
            CalendarEntryRow,
            BaseReferences<
              _$AppDatabase,
              $CalendarEntriesTable,
              CalendarEntryRow
            >,
          ),
          CalendarEntryRow,
          PrefetchHooks Function()
        > {
  $$CalendarEntriesTableTableManager(
    _$AppDatabase db,
    $CalendarEntriesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CalendarEntriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CalendarEntriesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CalendarEntriesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<Uint8List> layerUuid = const Value.absent(),
                Value<String> date = const Value.absent(),
                Value<String?> title = const Value.absent(),
              }) => CalendarEntriesCompanion(
                id: id,
                layerUuid: layerUuid,
                date: date,
                title: title,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required Uint8List layerUuid,
                required String date,
                Value<String?> title = const Value.absent(),
              }) => CalendarEntriesCompanion.insert(
                id: id,
                layerUuid: layerUuid,
                date: date,
                title: title,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CalendarEntriesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $CalendarEntriesTable,
      CalendarEntryRow,
      $$CalendarEntriesTableFilterComposer,
      $$CalendarEntriesTableOrderingComposer,
      $$CalendarEntriesTableAnnotationComposer,
      $$CalendarEntriesTableCreateCompanionBuilder,
      $$CalendarEntriesTableUpdateCompanionBuilder,
      (
        CalendarEntryRow,
        BaseReferences<_$AppDatabase, $CalendarEntriesTable, CalendarEntryRow>,
      ),
      CalendarEntryRow,
      PrefetchHooks Function()
    >;
typedef $$ReviewTypesTableCreateCompanionBuilder =
    ReviewTypesCompanion Function({
      Value<int> id,
      required Uint8List uuid,
      Value<String> name,
      Value<String> sortKey,
      required DateTime createdAt,
      required DateTime updatedAt,
      Value<DateTime?> deletedAt,
    });
typedef $$ReviewTypesTableUpdateCompanionBuilder =
    ReviewTypesCompanion Function({
      Value<int> id,
      Value<Uint8List> uuid,
      Value<String> name,
      Value<String> sortKey,
      Value<DateTime> createdAt,
      Value<DateTime> updatedAt,
      Value<DateTime?> deletedAt,
    });

class $$ReviewTypesTableFilterComposer
    extends Composer<_$AppDatabase, $ReviewTypesTable> {
  $$ReviewTypesTableFilterComposer({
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

  ColumnFilters<Uint8List> get uuid => $composableBuilder(
    column: $table.uuid,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sortKey => $composableBuilder(
    column: $table.sortKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ReviewTypesTableOrderingComposer
    extends Composer<_$AppDatabase, $ReviewTypesTable> {
  $$ReviewTypesTableOrderingComposer({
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

  ColumnOrderings<Uint8List> get uuid => $composableBuilder(
    column: $table.uuid,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sortKey => $composableBuilder(
    column: $table.sortKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ReviewTypesTableAnnotationComposer
    extends Composer<_$AppDatabase, $ReviewTypesTable> {
  $$ReviewTypesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<Uint8List> get uuid =>
      $composableBuilder(column: $table.uuid, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get sortKey =>
      $composableBuilder(column: $table.sortKey, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);
}

class $$ReviewTypesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ReviewTypesTable,
          ReviewType,
          $$ReviewTypesTableFilterComposer,
          $$ReviewTypesTableOrderingComposer,
          $$ReviewTypesTableAnnotationComposer,
          $$ReviewTypesTableCreateCompanionBuilder,
          $$ReviewTypesTableUpdateCompanionBuilder,
          (
            ReviewType,
            BaseReferences<_$AppDatabase, $ReviewTypesTable, ReviewType>,
          ),
          ReviewType,
          PrefetchHooks Function()
        > {
  $$ReviewTypesTableTableManager(_$AppDatabase db, $ReviewTypesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ReviewTypesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ReviewTypesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ReviewTypesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<Uint8List> uuid = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> sortKey = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<DateTime?> deletedAt = const Value.absent(),
              }) => ReviewTypesCompanion(
                id: id,
                uuid: uuid,
                name: name,
                sortKey: sortKey,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required Uint8List uuid,
                Value<String> name = const Value.absent(),
                Value<String> sortKey = const Value.absent(),
                required DateTime createdAt,
                required DateTime updatedAt,
                Value<DateTime?> deletedAt = const Value.absent(),
              }) => ReviewTypesCompanion.insert(
                id: id,
                uuid: uuid,
                name: name,
                sortKey: sortKey,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ReviewTypesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ReviewTypesTable,
      ReviewType,
      $$ReviewTypesTableFilterComposer,
      $$ReviewTypesTableOrderingComposer,
      $$ReviewTypesTableAnnotationComposer,
      $$ReviewTypesTableCreateCompanionBuilder,
      $$ReviewTypesTableUpdateCompanionBuilder,
      (
        ReviewType,
        BaseReferences<_$AppDatabase, $ReviewTypesTable, ReviewType>,
      ),
      ReviewType,
      PrefetchHooks Function()
    >;
typedef $$ReviewHeadingsTableCreateCompanionBuilder =
    ReviewHeadingsCompanion Function({
      Value<int> id,
      required Uint8List uuid,
      Value<String> name,
      Value<String> sortKey,
      required DateTime createdAt,
      required DateTime updatedAt,
      Value<DateTime?> deletedAt,
    });
typedef $$ReviewHeadingsTableUpdateCompanionBuilder =
    ReviewHeadingsCompanion Function({
      Value<int> id,
      Value<Uint8List> uuid,
      Value<String> name,
      Value<String> sortKey,
      Value<DateTime> createdAt,
      Value<DateTime> updatedAt,
      Value<DateTime?> deletedAt,
    });

class $$ReviewHeadingsTableFilterComposer
    extends Composer<_$AppDatabase, $ReviewHeadingsTable> {
  $$ReviewHeadingsTableFilterComposer({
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

  ColumnFilters<Uint8List> get uuid => $composableBuilder(
    column: $table.uuid,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sortKey => $composableBuilder(
    column: $table.sortKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ReviewHeadingsTableOrderingComposer
    extends Composer<_$AppDatabase, $ReviewHeadingsTable> {
  $$ReviewHeadingsTableOrderingComposer({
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

  ColumnOrderings<Uint8List> get uuid => $composableBuilder(
    column: $table.uuid,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sortKey => $composableBuilder(
    column: $table.sortKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ReviewHeadingsTableAnnotationComposer
    extends Composer<_$AppDatabase, $ReviewHeadingsTable> {
  $$ReviewHeadingsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<Uint8List> get uuid =>
      $composableBuilder(column: $table.uuid, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get sortKey =>
      $composableBuilder(column: $table.sortKey, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);
}

class $$ReviewHeadingsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ReviewHeadingsTable,
          ReviewHeading,
          $$ReviewHeadingsTableFilterComposer,
          $$ReviewHeadingsTableOrderingComposer,
          $$ReviewHeadingsTableAnnotationComposer,
          $$ReviewHeadingsTableCreateCompanionBuilder,
          $$ReviewHeadingsTableUpdateCompanionBuilder,
          (
            ReviewHeading,
            BaseReferences<_$AppDatabase, $ReviewHeadingsTable, ReviewHeading>,
          ),
          ReviewHeading,
          PrefetchHooks Function()
        > {
  $$ReviewHeadingsTableTableManager(
    _$AppDatabase db,
    $ReviewHeadingsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ReviewHeadingsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ReviewHeadingsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ReviewHeadingsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<Uint8List> uuid = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> sortKey = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<DateTime?> deletedAt = const Value.absent(),
              }) => ReviewHeadingsCompanion(
                id: id,
                uuid: uuid,
                name: name,
                sortKey: sortKey,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required Uint8List uuid,
                Value<String> name = const Value.absent(),
                Value<String> sortKey = const Value.absent(),
                required DateTime createdAt,
                required DateTime updatedAt,
                Value<DateTime?> deletedAt = const Value.absent(),
              }) => ReviewHeadingsCompanion.insert(
                id: id,
                uuid: uuid,
                name: name,
                sortKey: sortKey,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ReviewHeadingsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ReviewHeadingsTable,
      ReviewHeading,
      $$ReviewHeadingsTableFilterComposer,
      $$ReviewHeadingsTableOrderingComposer,
      $$ReviewHeadingsTableAnnotationComposer,
      $$ReviewHeadingsTableCreateCompanionBuilder,
      $$ReviewHeadingsTableUpdateCompanionBuilder,
      (
        ReviewHeading,
        BaseReferences<_$AppDatabase, $ReviewHeadingsTable, ReviewHeading>,
      ),
      ReviewHeading,
      PrefetchHooks Function()
    >;
typedef $$ReviewsTableCreateCompanionBuilder = ReviewsCompanion Function({
  Value<int> id,
  required Uint8List uuid,
  required Uint8List typeUuid,
  required String date,
  required DateTime createdAt,
  required DateTime updatedAt,
  Value<DateTime?> deletedAt,
  Value<int> version,
});
typedef $$ReviewsTableUpdateCompanionBuilder = ReviewsCompanion Function({
  Value<int> id,
  Value<Uint8List> uuid,
  Value<Uint8List> typeUuid,
  Value<String> date,
  Value<DateTime> createdAt,
  Value<DateTime> updatedAt,
  Value<DateTime?> deletedAt,
  Value<int> version,
});

class $$ReviewsTableFilterComposer
    extends Composer<_$AppDatabase, $ReviewsTable> {
  $$ReviewsTableFilterComposer({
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

  ColumnFilters<Uint8List> get uuid => $composableBuilder(
    column: $table.uuid,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<Uint8List> get typeUuid => $composableBuilder(
    column: $table.typeUuid,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get date => $composableBuilder(
    column: $table.date,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ReviewsTableOrderingComposer
    extends Composer<_$AppDatabase, $ReviewsTable> {
  $$ReviewsTableOrderingComposer({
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

  ColumnOrderings<Uint8List> get uuid => $composableBuilder(
    column: $table.uuid,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<Uint8List> get typeUuid => $composableBuilder(
    column: $table.typeUuid,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get date => $composableBuilder(
    column: $table.date,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ReviewsTableAnnotationComposer
    extends Composer<_$AppDatabase, $ReviewsTable> {
  $$ReviewsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<Uint8List> get uuid =>
      $composableBuilder(column: $table.uuid, builder: (column) => column);

  GeneratedColumn<Uint8List> get typeUuid =>
      $composableBuilder(column: $table.typeUuid, builder: (column) => column);

  GeneratedColumn<String> get date =>
      $composableBuilder(column: $table.date, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);

  GeneratedColumn<int> get version =>
      $composableBuilder(column: $table.version, builder: (column) => column);
}

class $$ReviewsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ReviewsTable,
          Review,
          $$ReviewsTableFilterComposer,
          $$ReviewsTableOrderingComposer,
          $$ReviewsTableAnnotationComposer,
          $$ReviewsTableCreateCompanionBuilder,
          $$ReviewsTableUpdateCompanionBuilder,
          (Review, BaseReferences<_$AppDatabase, $ReviewsTable, Review>),
          Review,
          PrefetchHooks Function()
        > {
  $$ReviewsTableTableManager(_$AppDatabase db, $ReviewsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ReviewsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ReviewsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ReviewsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<Uint8List> uuid = const Value.absent(),
                Value<Uint8List> typeUuid = const Value.absent(),
                Value<String> date = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<int> version = const Value.absent(),
              }) => ReviewsCompanion(
                id: id,
                uuid: uuid,
                typeUuid: typeUuid,
                date: date,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                version: version,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required Uint8List uuid,
                required Uint8List typeUuid,
                required String date,
                required DateTime createdAt,
                required DateTime updatedAt,
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<int> version = const Value.absent(),
              }) => ReviewsCompanion.insert(
                id: id,
                uuid: uuid,
                typeUuid: typeUuid,
                date: date,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                version: version,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ReviewsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ReviewsTable,
      Review,
      $$ReviewsTableFilterComposer,
      $$ReviewsTableOrderingComposer,
      $$ReviewsTableAnnotationComposer,
      $$ReviewsTableCreateCompanionBuilder,
      $$ReviewsTableUpdateCompanionBuilder,
      (Review, BaseReferences<_$AppDatabase, $ReviewsTable, Review>),
      Review,
      PrefetchHooks Function()
    >;
typedef $$ReviewBlocksTableCreateCompanionBuilder =
    ReviewBlocksCompanion Function({
      Value<int> id,
      required Uint8List uuid,
      required Uint8List reviewUuid,
      required String kind,
      Value<String> value,
      Value<String> sortKey,
      Value<bool> selected,
      required DateTime createdAt,
      required DateTime updatedAt,
    });
typedef $$ReviewBlocksTableUpdateCompanionBuilder =
    ReviewBlocksCompanion Function({
      Value<int> id,
      Value<Uint8List> uuid,
      Value<Uint8List> reviewUuid,
      Value<String> kind,
      Value<String> value,
      Value<String> sortKey,
      Value<bool> selected,
      Value<DateTime> createdAt,
      Value<DateTime> updatedAt,
    });

class $$ReviewBlocksTableFilterComposer
    extends Composer<_$AppDatabase, $ReviewBlocksTable> {
  $$ReviewBlocksTableFilterComposer({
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

  ColumnFilters<Uint8List> get uuid => $composableBuilder(
    column: $table.uuid,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<Uint8List> get reviewUuid => $composableBuilder(
    column: $table.reviewUuid,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sortKey => $composableBuilder(
    column: $table.sortKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get selected => $composableBuilder(
    column: $table.selected,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ReviewBlocksTableOrderingComposer
    extends Composer<_$AppDatabase, $ReviewBlocksTable> {
  $$ReviewBlocksTableOrderingComposer({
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

  ColumnOrderings<Uint8List> get uuid => $composableBuilder(
    column: $table.uuid,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<Uint8List> get reviewUuid => $composableBuilder(
    column: $table.reviewUuid,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sortKey => $composableBuilder(
    column: $table.sortKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get selected => $composableBuilder(
    column: $table.selected,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ReviewBlocksTableAnnotationComposer
    extends Composer<_$AppDatabase, $ReviewBlocksTable> {
  $$ReviewBlocksTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<Uint8List> get uuid =>
      $composableBuilder(column: $table.uuid, builder: (column) => column);

  GeneratedColumn<Uint8List> get reviewUuid => $composableBuilder(
    column: $table.reviewUuid,
    builder: (column) => column,
  );

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => column);

  GeneratedColumn<String> get sortKey =>
      $composableBuilder(column: $table.sortKey, builder: (column) => column);

  GeneratedColumn<bool> get selected =>
      $composableBuilder(column: $table.selected, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$ReviewBlocksTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ReviewBlocksTable,
          ReviewBlock,
          $$ReviewBlocksTableFilterComposer,
          $$ReviewBlocksTableOrderingComposer,
          $$ReviewBlocksTableAnnotationComposer,
          $$ReviewBlocksTableCreateCompanionBuilder,
          $$ReviewBlocksTableUpdateCompanionBuilder,
          (
            ReviewBlock,
            BaseReferences<_$AppDatabase, $ReviewBlocksTable, ReviewBlock>,
          ),
          ReviewBlock,
          PrefetchHooks Function()
        > {
  $$ReviewBlocksTableTableManager(_$AppDatabase db, $ReviewBlocksTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ReviewBlocksTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ReviewBlocksTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ReviewBlocksTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<Uint8List> uuid = const Value.absent(),
                Value<Uint8List> reviewUuid = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<String> value = const Value.absent(),
                Value<String> sortKey = const Value.absent(),
                Value<bool> selected = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
              }) => ReviewBlocksCompanion(
                id: id,
                uuid: uuid,
                reviewUuid: reviewUuid,
                kind: kind,
                value: value,
                sortKey: sortKey,
                selected: selected,
                createdAt: createdAt,
                updatedAt: updatedAt,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required Uint8List uuid,
                required Uint8List reviewUuid,
                required String kind,
                Value<String> value = const Value.absent(),
                Value<String> sortKey = const Value.absent(),
                Value<bool> selected = const Value.absent(),
                required DateTime createdAt,
                required DateTime updatedAt,
              }) => ReviewBlocksCompanion.insert(
                id: id,
                uuid: uuid,
                reviewUuid: reviewUuid,
                kind: kind,
                value: value,
                sortKey: sortKey,
                selected: selected,
                createdAt: createdAt,
                updatedAt: updatedAt,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ReviewBlocksTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ReviewBlocksTable,
      ReviewBlock,
      $$ReviewBlocksTableFilterComposer,
      $$ReviewBlocksTableOrderingComposer,
      $$ReviewBlocksTableAnnotationComposer,
      $$ReviewBlocksTableCreateCompanionBuilder,
      $$ReviewBlocksTableUpdateCompanionBuilder,
      (
        ReviewBlock,
        BaseReferences<_$AppDatabase, $ReviewBlocksTable, ReviewBlock>,
      ),
      ReviewBlock,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$NotesTableTableManager get notes =>
      $$NotesTableTableManager(_db, _db.notes);
  $$FieldDictionaryTableTableManager get fieldDictionary =>
      $$FieldDictionaryTableTableManager(_db, _db.fieldDictionary);
  $$NoteAttributesTableTableManager get noteAttributes =>
      $$NoteAttributesTableTableManager(_db, _db.noteAttributes);
  $$OpJournalTableTableManager get opJournal =>
      $$OpJournalTableTableManager(_db, _db.opJournal);
  $$SettingsTableTableManager get settings =>
      $$SettingsTableTableManager(_db, _db.settings);
  $$NoteCompletionsTableTableManager get noteCompletions =>
      $$NoteCompletionsTableTableManager(_db, _db.noteCompletions);
  $$FolderAliasesTableTableManager get folderAliases =>
      $$FolderAliasesTableTableManager(_db, _db.folderAliases);
  $$FilesStatesTableTableManager get filesStates =>
      $$FilesStatesTableTableManager(_db, _db.filesStates);
  $$DrawingPreviewsTableTableManager get drawingPreviews =>
      $$DrawingPreviewsTableTableManager(_db, _db.drawingPreviews);
  $$CalendarLayersTableTableManager get calendarLayers =>
      $$CalendarLayersTableTableManager(_db, _db.calendarLayers);
  $$CalendarEntriesTableTableManager get calendarEntries =>
      $$CalendarEntriesTableTableManager(_db, _db.calendarEntries);
  $$ReviewTypesTableTableManager get reviewTypes =>
      $$ReviewTypesTableTableManager(_db, _db.reviewTypes);
  $$ReviewHeadingsTableTableManager get reviewHeadings =>
      $$ReviewHeadingsTableTableManager(_db, _db.reviewHeadings);
  $$ReviewsTableTableManager get reviews =>
      $$ReviewsTableTableManager(_db, _db.reviews);
  $$ReviewBlocksTableTableManager get reviewBlocks =>
      $$ReviewBlocksTableTableManager(_db, _db.reviewBlocks);
}
