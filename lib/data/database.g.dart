// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'database.dart';

// ignore_for_file: type=lint
class $ChildrenTable extends Children with TableInfo<$ChildrenTable, ChildRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ChildrenTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'),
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
  @override
  List<GeneratedColumn> get $columns => [id, name];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'children';
  @override
  VerificationContext validateIntegrity(Insertable<ChildRow> instance, {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('name')) {
      context.handle(_nameMeta, name.isAcceptableOrUnknown(data['name']!, _nameMeta));
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ChildRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ChildRow(
      id: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      name: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}name'])!,
    );
  }

  @override
  $ChildrenTable createAlias(String alias) {
    return $ChildrenTable(attachedDatabase, alias);
  }
}

class ChildRow extends DataClass implements Insertable<ChildRow> {
  final int id;
  final String name;
  const ChildRow({required this.id, required this.name});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['name'] = Variable<String>(name);
    return map;
  }

  ChildrenCompanion toCompanion(bool nullToAbsent) {
    return ChildrenCompanion(id: Value(id), name: Value(name));
  }

  factory ChildRow.fromJson(Map<String, dynamic> json, {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ChildRow(
      id: serializer.fromJson<int>(json['id']),
      name: serializer.fromJson<String>(json['name']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'name': serializer.toJson<String>(name),
    };
  }

  ChildRow copyWith({int? id, String? name}) =>
      ChildRow(id: id ?? this.id, name: name ?? this.name);
  ChildRow copyWithCompanion(ChildrenCompanion data) {
    return ChildRow(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ChildRow(')
          ..write('id: $id, ')
          ..write('name: $name')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, name);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ChildRow && other.id == this.id && other.name == this.name);
}

class ChildrenCompanion extends UpdateCompanion<ChildRow> {
  final Value<int> id;
  final Value<String> name;
  const ChildrenCompanion({this.id = const Value.absent(), this.name = const Value.absent()});
  ChildrenCompanion.insert({this.id = const Value.absent(), required String name})
    : name = Value(name);
  static Insertable<ChildRow> custom({Expression<int>? id, Expression<String>? name}) {
    return RawValuesInsertable({if (id != null) 'id': id, if (name != null) 'name': name});
  }

  ChildrenCompanion copyWith({Value<int>? id, Value<String>? name}) {
    return ChildrenCompanion(id: id ?? this.id, name: name ?? this.name);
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
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ChildrenCompanion(')
          ..write('id: $id, ')
          ..write('name: $name')
          ..write(')'))
        .toString();
  }
}

class $MonthsTable extends Months with TableInfo<$MonthsTable, MonthRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $MonthsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'),
  );
  static const VerificationMeta _childIdMeta = const VerificationMeta('childId');
  @override
  late final GeneratedColumn<int> childId = GeneratedColumn<int>(
    'child_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways('REFERENCES children (id)'),
  );
  static const VerificationMeta _yearMeta = const VerificationMeta('year');
  @override
  late final GeneratedColumn<int> year = GeneratedColumn<int>(
    'year',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _monthMeta = const VerificationMeta('month');
  @override
  late final GeneratedColumn<int> month = GeneratedColumn<int>(
    'month',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _outputPathMeta = const VerificationMeta('outputPath');
  @override
  late final GeneratedColumn<String> outputPath = GeneratedColumn<String>(
    'output_path',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _exportCountMeta = const VerificationMeta('exportCount');
  @override
  late final GeneratedColumn<int> exportCount = GeneratedColumn<int>(
    'export_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _lastExportAtMeta = const VerificationMeta('lastExportAt');
  @override
  late final GeneratedColumn<String> lastExportAt = GeneratedColumn<String>(
    'last_export_at',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _lastExportKindMeta = const VerificationMeta('lastExportKind');
  @override
  late final GeneratedColumn<String> lastExportKind = GeneratedColumn<String>(
    'last_export_kind',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    childId,
    year,
    month,
    status,
    outputPath,
    exportCount,
    lastExportAt,
    lastExportKind,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'months';
  @override
  VerificationContext validateIntegrity(Insertable<MonthRow> instance, {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('child_id')) {
      context.handle(_childIdMeta, childId.isAcceptableOrUnknown(data['child_id']!, _childIdMeta));
    } else if (isInserting) {
      context.missing(_childIdMeta);
    }
    if (data.containsKey('year')) {
      context.handle(_yearMeta, year.isAcceptableOrUnknown(data['year']!, _yearMeta));
    } else if (isInserting) {
      context.missing(_yearMeta);
    }
    if (data.containsKey('month')) {
      context.handle(_monthMeta, month.isAcceptableOrUnknown(data['month']!, _monthMeta));
    } else if (isInserting) {
      context.missing(_monthMeta);
    }
    if (data.containsKey('status')) {
      context.handle(_statusMeta, status.isAcceptableOrUnknown(data['status']!, _statusMeta));
    } else if (isInserting) {
      context.missing(_statusMeta);
    }
    if (data.containsKey('output_path')) {
      context.handle(
        _outputPathMeta,
        outputPath.isAcceptableOrUnknown(data['output_path']!, _outputPathMeta),
      );
    }
    if (data.containsKey('export_count')) {
      context.handle(
        _exportCountMeta,
        exportCount.isAcceptableOrUnknown(data['export_count']!, _exportCountMeta),
      );
    }
    if (data.containsKey('last_export_at')) {
      context.handle(
        _lastExportAtMeta,
        lastExportAt.isAcceptableOrUnknown(data['last_export_at']!, _lastExportAtMeta),
      );
    }
    if (data.containsKey('last_export_kind')) {
      context.handle(
        _lastExportKindMeta,
        lastExportKind.isAcceptableOrUnknown(data['last_export_kind']!, _lastExportKindMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  MonthRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return MonthRow(
      id: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      childId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}child_id'],
      )!,
      year: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}year'])!,
      month: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}month'])!,
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      outputPath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}output_path'],
      ),
      exportCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}export_count'],
      )!,
      lastExportAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}last_export_at'],
      ),
      lastExportKind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}last_export_kind'],
      ),
    );
  }

  @override
  $MonthsTable createAlias(String alias) {
    return $MonthsTable(attachedDatabase, alias);
  }
}

class MonthRow extends DataClass implements Insertable<MonthRow> {
  final int id;
  final int childId;
  final int year;
  final int month;

  /// Enum name (MonthStatus), not its index, so reordering the enum can't corrupt rows.
  final String status;
  final String? outputPath;
  final int exportCount;

  /// ISO-8601 UTC, like [MonthItems.createTimeUtc]; null until the month was first exported.
  final String? lastExportAt;

  /// Enum name (ExportKind) of the latest export; null until the month was first exported.
  final String? lastExportKind;
  const MonthRow({
    required this.id,
    required this.childId,
    required this.year,
    required this.month,
    required this.status,
    this.outputPath,
    required this.exportCount,
    this.lastExportAt,
    this.lastExportKind,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['child_id'] = Variable<int>(childId);
    map['year'] = Variable<int>(year);
    map['month'] = Variable<int>(month);
    map['status'] = Variable<String>(status);
    if (!nullToAbsent || outputPath != null) {
      map['output_path'] = Variable<String>(outputPath);
    }
    map['export_count'] = Variable<int>(exportCount);
    if (!nullToAbsent || lastExportAt != null) {
      map['last_export_at'] = Variable<String>(lastExportAt);
    }
    if (!nullToAbsent || lastExportKind != null) {
      map['last_export_kind'] = Variable<String>(lastExportKind);
    }
    return map;
  }

  MonthsCompanion toCompanion(bool nullToAbsent) {
    return MonthsCompanion(
      id: Value(id),
      childId: Value(childId),
      year: Value(year),
      month: Value(month),
      status: Value(status),
      outputPath: outputPath == null && nullToAbsent ? const Value.absent() : Value(outputPath),
      exportCount: Value(exportCount),
      lastExportAt: lastExportAt == null && nullToAbsent
          ? const Value.absent()
          : Value(lastExportAt),
      lastExportKind: lastExportKind == null && nullToAbsent
          ? const Value.absent()
          : Value(lastExportKind),
    );
  }

  factory MonthRow.fromJson(Map<String, dynamic> json, {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return MonthRow(
      id: serializer.fromJson<int>(json['id']),
      childId: serializer.fromJson<int>(json['childId']),
      year: serializer.fromJson<int>(json['year']),
      month: serializer.fromJson<int>(json['month']),
      status: serializer.fromJson<String>(json['status']),
      outputPath: serializer.fromJson<String?>(json['outputPath']),
      exportCount: serializer.fromJson<int>(json['exportCount']),
      lastExportAt: serializer.fromJson<String?>(json['lastExportAt']),
      lastExportKind: serializer.fromJson<String?>(json['lastExportKind']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'childId': serializer.toJson<int>(childId),
      'year': serializer.toJson<int>(year),
      'month': serializer.toJson<int>(month),
      'status': serializer.toJson<String>(status),
      'outputPath': serializer.toJson<String?>(outputPath),
      'exportCount': serializer.toJson<int>(exportCount),
      'lastExportAt': serializer.toJson<String?>(lastExportAt),
      'lastExportKind': serializer.toJson<String?>(lastExportKind),
    };
  }

  MonthRow copyWith({
    int? id,
    int? childId,
    int? year,
    int? month,
    String? status,
    Value<String?> outputPath = const Value.absent(),
    int? exportCount,
    Value<String?> lastExportAt = const Value.absent(),
    Value<String?> lastExportKind = const Value.absent(),
  }) => MonthRow(
    id: id ?? this.id,
    childId: childId ?? this.childId,
    year: year ?? this.year,
    month: month ?? this.month,
    status: status ?? this.status,
    outputPath: outputPath.present ? outputPath.value : this.outputPath,
    exportCount: exportCount ?? this.exportCount,
    lastExportAt: lastExportAt.present ? lastExportAt.value : this.lastExportAt,
    lastExportKind: lastExportKind.present ? lastExportKind.value : this.lastExportKind,
  );
  MonthRow copyWithCompanion(MonthsCompanion data) {
    return MonthRow(
      id: data.id.present ? data.id.value : this.id,
      childId: data.childId.present ? data.childId.value : this.childId,
      year: data.year.present ? data.year.value : this.year,
      month: data.month.present ? data.month.value : this.month,
      status: data.status.present ? data.status.value : this.status,
      outputPath: data.outputPath.present ? data.outputPath.value : this.outputPath,
      exportCount: data.exportCount.present ? data.exportCount.value : this.exportCount,
      lastExportAt: data.lastExportAt.present ? data.lastExportAt.value : this.lastExportAt,
      lastExportKind: data.lastExportKind.present ? data.lastExportKind.value : this.lastExportKind,
    );
  }

  @override
  String toString() {
    return (StringBuffer('MonthRow(')
          ..write('id: $id, ')
          ..write('childId: $childId, ')
          ..write('year: $year, ')
          ..write('month: $month, ')
          ..write('status: $status, ')
          ..write('outputPath: $outputPath, ')
          ..write('exportCount: $exportCount, ')
          ..write('lastExportAt: $lastExportAt, ')
          ..write('lastExportKind: $lastExportKind')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    childId,
    year,
    month,
    status,
    outputPath,
    exportCount,
    lastExportAt,
    lastExportKind,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is MonthRow &&
          other.id == this.id &&
          other.childId == this.childId &&
          other.year == this.year &&
          other.month == this.month &&
          other.status == this.status &&
          other.outputPath == this.outputPath &&
          other.exportCount == this.exportCount &&
          other.lastExportAt == this.lastExportAt &&
          other.lastExportKind == this.lastExportKind);
}

class MonthsCompanion extends UpdateCompanion<MonthRow> {
  final Value<int> id;
  final Value<int> childId;
  final Value<int> year;
  final Value<int> month;
  final Value<String> status;
  final Value<String?> outputPath;
  final Value<int> exportCount;
  final Value<String?> lastExportAt;
  final Value<String?> lastExportKind;
  const MonthsCompanion({
    this.id = const Value.absent(),
    this.childId = const Value.absent(),
    this.year = const Value.absent(),
    this.month = const Value.absent(),
    this.status = const Value.absent(),
    this.outputPath = const Value.absent(),
    this.exportCount = const Value.absent(),
    this.lastExportAt = const Value.absent(),
    this.lastExportKind = const Value.absent(),
  });
  MonthsCompanion.insert({
    this.id = const Value.absent(),
    required int childId,
    required int year,
    required int month,
    required String status,
    this.outputPath = const Value.absent(),
    this.exportCount = const Value.absent(),
    this.lastExportAt = const Value.absent(),
    this.lastExportKind = const Value.absent(),
  }) : childId = Value(childId),
       year = Value(year),
       month = Value(month),
       status = Value(status);
  static Insertable<MonthRow> custom({
    Expression<int>? id,
    Expression<int>? childId,
    Expression<int>? year,
    Expression<int>? month,
    Expression<String>? status,
    Expression<String>? outputPath,
    Expression<int>? exportCount,
    Expression<String>? lastExportAt,
    Expression<String>? lastExportKind,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (childId != null) 'child_id': childId,
      if (year != null) 'year': year,
      if (month != null) 'month': month,
      if (status != null) 'status': status,
      if (outputPath != null) 'output_path': outputPath,
      if (exportCount != null) 'export_count': exportCount,
      if (lastExportAt != null) 'last_export_at': lastExportAt,
      if (lastExportKind != null) 'last_export_kind': lastExportKind,
    });
  }

  MonthsCompanion copyWith({
    Value<int>? id,
    Value<int>? childId,
    Value<int>? year,
    Value<int>? month,
    Value<String>? status,
    Value<String?>? outputPath,
    Value<int>? exportCount,
    Value<String?>? lastExportAt,
    Value<String?>? lastExportKind,
  }) {
    return MonthsCompanion(
      id: id ?? this.id,
      childId: childId ?? this.childId,
      year: year ?? this.year,
      month: month ?? this.month,
      status: status ?? this.status,
      outputPath: outputPath ?? this.outputPath,
      exportCount: exportCount ?? this.exportCount,
      lastExportAt: lastExportAt ?? this.lastExportAt,
      lastExportKind: lastExportKind ?? this.lastExportKind,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (childId.present) {
      map['child_id'] = Variable<int>(childId.value);
    }
    if (year.present) {
      map['year'] = Variable<int>(year.value);
    }
    if (month.present) {
      map['month'] = Variable<int>(month.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (outputPath.present) {
      map['output_path'] = Variable<String>(outputPath.value);
    }
    if (exportCount.present) {
      map['export_count'] = Variable<int>(exportCount.value);
    }
    if (lastExportAt.present) {
      map['last_export_at'] = Variable<String>(lastExportAt.value);
    }
    if (lastExportKind.present) {
      map['last_export_kind'] = Variable<String>(lastExportKind.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('MonthsCompanion(')
          ..write('id: $id, ')
          ..write('childId: $childId, ')
          ..write('year: $year, ')
          ..write('month: $month, ')
          ..write('status: $status, ')
          ..write('outputPath: $outputPath, ')
          ..write('exportCount: $exportCount, ')
          ..write('lastExportAt: $lastExportAt, ')
          ..write('lastExportKind: $lastExportKind')
          ..write(')'))
        .toString();
  }
}

class $MonthItemsTable extends MonthItems with TableInfo<$MonthItemsTable, MonthItemRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $MonthItemsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _monthIdMeta = const VerificationMeta('monthId');
  @override
  late final GeneratedColumn<int> monthId = GeneratedColumn<int>(
    'month_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways('REFERENCES months (id)'),
  );
  static const VerificationMeta _keyMeta = const VerificationMeta('key');
  @override
  late final GeneratedColumn<String> key = GeneratedColumn<String>(
    'key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createTimeUtcMeta = const VerificationMeta('createTimeUtc');
  @override
  late final GeneratedColumn<String> createTimeUtc = GeneratedColumn<String>(
    'create_time_utc',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _captureDayMeta = const VerificationMeta('captureDay');
  @override
  late final GeneratedColumn<String> captureDay = GeneratedColumn<String>(
    'capture_day',
    aliasedName,
    false,
    type: DriftSqlType.string,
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
  static const VerificationMeta _filenameMeta = const VerificationMeta('filename');
  @override
  late final GeneratedColumn<String> filename = GeneratedColumn<String>(
    'filename',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _widthMeta = const VerificationMeta('width');
  @override
  late final GeneratedColumn<int> width = GeneratedColumn<int>(
    'width',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _heightMeta = const VerificationMeta('height');
  @override
  late final GeneratedColumn<int> height = GeneratedColumn<int>(
    'height',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _durationMsMeta = const VerificationMeta('durationMs');
  @override
  late final GeneratedColumn<int> durationMs = GeneratedColumn<int>(
    'duration_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _scoresJsonMeta = const VerificationMeta('scoresJson');
  @override
  late final GeneratedColumn<String> scoresJson = GeneratedColumn<String>(
    'scores_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _videoPathMeta = const VerificationMeta('videoPath');
  @override
  late final GeneratedColumn<String> videoPath = GeneratedColumn<String>(
    'video_path',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _stillPathMeta = const VerificationMeta('stillPath');
  @override
  late final GeneratedColumn<String> stillPath = GeneratedColumn<String>(
    'still_path',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dateUncertainMeta = const VerificationMeta('dateUncertain');
  @override
  late final GeneratedColumn<bool> dateUncertain = GeneratedColumn<bool>(
    'date_uncertain',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways('CHECK ("date_uncertain" IN (0, 1))'),
    defaultValue: const Constant(false),
  );
  @override
  List<GeneratedColumn> get $columns => [
    monthId,
    key,
    createTimeUtc,
    captureDay,
    kind,
    filename,
    width,
    height,
    durationMs,
    scoresJson,
    videoPath,
    stillPath,
    dateUncertain,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'month_items';
  @override
  VerificationContext validateIntegrity(
    Insertable<MonthItemRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('month_id')) {
      context.handle(_monthIdMeta, monthId.isAcceptableOrUnknown(data['month_id']!, _monthIdMeta));
    } else if (isInserting) {
      context.missing(_monthIdMeta);
    }
    if (data.containsKey('key')) {
      context.handle(_keyMeta, key.isAcceptableOrUnknown(data['key']!, _keyMeta));
    } else if (isInserting) {
      context.missing(_keyMeta);
    }
    if (data.containsKey('create_time_utc')) {
      context.handle(
        _createTimeUtcMeta,
        createTimeUtc.isAcceptableOrUnknown(data['create_time_utc']!, _createTimeUtcMeta),
      );
    } else if (isInserting) {
      context.missing(_createTimeUtcMeta);
    }
    if (data.containsKey('capture_day')) {
      context.handle(
        _captureDayMeta,
        captureDay.isAcceptableOrUnknown(data['capture_day']!, _captureDayMeta),
      );
    } else if (isInserting) {
      context.missing(_captureDayMeta);
    }
    if (data.containsKey('kind')) {
      context.handle(_kindMeta, kind.isAcceptableOrUnknown(data['kind']!, _kindMeta));
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('filename')) {
      context.handle(
        _filenameMeta,
        filename.isAcceptableOrUnknown(data['filename']!, _filenameMeta),
      );
    } else if (isInserting) {
      context.missing(_filenameMeta);
    }
    if (data.containsKey('width')) {
      context.handle(_widthMeta, width.isAcceptableOrUnknown(data['width']!, _widthMeta));
    } else if (isInserting) {
      context.missing(_widthMeta);
    }
    if (data.containsKey('height')) {
      context.handle(_heightMeta, height.isAcceptableOrUnknown(data['height']!, _heightMeta));
    } else if (isInserting) {
      context.missing(_heightMeta);
    }
    if (data.containsKey('duration_ms')) {
      context.handle(
        _durationMsMeta,
        durationMs.isAcceptableOrUnknown(data['duration_ms']!, _durationMsMeta),
      );
    } else if (isInserting) {
      context.missing(_durationMsMeta);
    }
    if (data.containsKey('scores_json')) {
      context.handle(
        _scoresJsonMeta,
        scoresJson.isAcceptableOrUnknown(data['scores_json']!, _scoresJsonMeta),
      );
    } else if (isInserting) {
      context.missing(_scoresJsonMeta);
    }
    if (data.containsKey('video_path')) {
      context.handle(
        _videoPathMeta,
        videoPath.isAcceptableOrUnknown(data['video_path']!, _videoPathMeta),
      );
    }
    if (data.containsKey('still_path')) {
      context.handle(
        _stillPathMeta,
        stillPath.isAcceptableOrUnknown(data['still_path']!, _stillPathMeta),
      );
    } else if (isInserting) {
      context.missing(_stillPathMeta);
    }
    if (data.containsKey('date_uncertain')) {
      context.handle(
        _dateUncertainMeta,
        dateUncertain.isAcceptableOrUnknown(data['date_uncertain']!, _dateUncertainMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {monthId, key};
  @override
  MonthItemRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return MonthItemRow(
      monthId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}month_id'],
      )!,
      key: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}key'])!,
      createTimeUtc: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}create_time_utc'],
      )!,
      captureDay: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}capture_day'],
      )!,
      kind: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}kind'])!,
      filename: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}filename'],
      )!,
      width: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}width'])!,
      height: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}height'],
      )!,
      durationMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}duration_ms'],
      )!,
      scoresJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}scores_json'],
      )!,
      videoPath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}video_path'],
      ),
      stillPath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}still_path'],
      )!,
      dateUncertain: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}date_uncertain'],
      )!,
    );
  }

  @override
  $MonthItemsTable createAlias(String alias) {
    return $MonthItemsTable(attachedDatabase, alias);
  }
}

class MonthItemRow extends DataClass implements Insertable<MonthItemRow> {
  final int monthId;
  final String key;

  /// ISO-8601 UTC, to keep millisecond precision.
  final String createTimeUtc;

  /// Local day (yyyy-mm-dd) as computed at import, so a later time-zone change can't move items.
  final String captureDay;

  /// Enum name (MediaKind).
  final String kind;
  final String filename;
  final int width;
  final int height;
  final int durationMs;
  final String scoresJson;
  final String? videoPath;
  final String stillPath;

  /// Whether the capture time is a guess the parent should confirm, e.g. from a WhatsApp name.
  final bool dateUncertain;
  const MonthItemRow({
    required this.monthId,
    required this.key,
    required this.createTimeUtc,
    required this.captureDay,
    required this.kind,
    required this.filename,
    required this.width,
    required this.height,
    required this.durationMs,
    required this.scoresJson,
    this.videoPath,
    required this.stillPath,
    required this.dateUncertain,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['month_id'] = Variable<int>(monthId);
    map['key'] = Variable<String>(key);
    map['create_time_utc'] = Variable<String>(createTimeUtc);
    map['capture_day'] = Variable<String>(captureDay);
    map['kind'] = Variable<String>(kind);
    map['filename'] = Variable<String>(filename);
    map['width'] = Variable<int>(width);
    map['height'] = Variable<int>(height);
    map['duration_ms'] = Variable<int>(durationMs);
    map['scores_json'] = Variable<String>(scoresJson);
    if (!nullToAbsent || videoPath != null) {
      map['video_path'] = Variable<String>(videoPath);
    }
    map['still_path'] = Variable<String>(stillPath);
    map['date_uncertain'] = Variable<bool>(dateUncertain);
    return map;
  }

  MonthItemsCompanion toCompanion(bool nullToAbsent) {
    return MonthItemsCompanion(
      monthId: Value(monthId),
      key: Value(key),
      createTimeUtc: Value(createTimeUtc),
      captureDay: Value(captureDay),
      kind: Value(kind),
      filename: Value(filename),
      width: Value(width),
      height: Value(height),
      durationMs: Value(durationMs),
      scoresJson: Value(scoresJson),
      videoPath: videoPath == null && nullToAbsent ? const Value.absent() : Value(videoPath),
      stillPath: Value(stillPath),
      dateUncertain: Value(dateUncertain),
    );
  }

  factory MonthItemRow.fromJson(Map<String, dynamic> json, {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return MonthItemRow(
      monthId: serializer.fromJson<int>(json['monthId']),
      key: serializer.fromJson<String>(json['key']),
      createTimeUtc: serializer.fromJson<String>(json['createTimeUtc']),
      captureDay: serializer.fromJson<String>(json['captureDay']),
      kind: serializer.fromJson<String>(json['kind']),
      filename: serializer.fromJson<String>(json['filename']),
      width: serializer.fromJson<int>(json['width']),
      height: serializer.fromJson<int>(json['height']),
      durationMs: serializer.fromJson<int>(json['durationMs']),
      scoresJson: serializer.fromJson<String>(json['scoresJson']),
      videoPath: serializer.fromJson<String?>(json['videoPath']),
      stillPath: serializer.fromJson<String>(json['stillPath']),
      dateUncertain: serializer.fromJson<bool>(json['dateUncertain']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'monthId': serializer.toJson<int>(monthId),
      'key': serializer.toJson<String>(key),
      'createTimeUtc': serializer.toJson<String>(createTimeUtc),
      'captureDay': serializer.toJson<String>(captureDay),
      'kind': serializer.toJson<String>(kind),
      'filename': serializer.toJson<String>(filename),
      'width': serializer.toJson<int>(width),
      'height': serializer.toJson<int>(height),
      'durationMs': serializer.toJson<int>(durationMs),
      'scoresJson': serializer.toJson<String>(scoresJson),
      'videoPath': serializer.toJson<String?>(videoPath),
      'stillPath': serializer.toJson<String>(stillPath),
      'dateUncertain': serializer.toJson<bool>(dateUncertain),
    };
  }

  MonthItemRow copyWith({
    int? monthId,
    String? key,
    String? createTimeUtc,
    String? captureDay,
    String? kind,
    String? filename,
    int? width,
    int? height,
    int? durationMs,
    String? scoresJson,
    Value<String?> videoPath = const Value.absent(),
    String? stillPath,
    bool? dateUncertain,
  }) => MonthItemRow(
    monthId: monthId ?? this.monthId,
    key: key ?? this.key,
    createTimeUtc: createTimeUtc ?? this.createTimeUtc,
    captureDay: captureDay ?? this.captureDay,
    kind: kind ?? this.kind,
    filename: filename ?? this.filename,
    width: width ?? this.width,
    height: height ?? this.height,
    durationMs: durationMs ?? this.durationMs,
    scoresJson: scoresJson ?? this.scoresJson,
    videoPath: videoPath.present ? videoPath.value : this.videoPath,
    stillPath: stillPath ?? this.stillPath,
    dateUncertain: dateUncertain ?? this.dateUncertain,
  );
  MonthItemRow copyWithCompanion(MonthItemsCompanion data) {
    return MonthItemRow(
      monthId: data.monthId.present ? data.monthId.value : this.monthId,
      key: data.key.present ? data.key.value : this.key,
      createTimeUtc: data.createTimeUtc.present ? data.createTimeUtc.value : this.createTimeUtc,
      captureDay: data.captureDay.present ? data.captureDay.value : this.captureDay,
      kind: data.kind.present ? data.kind.value : this.kind,
      filename: data.filename.present ? data.filename.value : this.filename,
      width: data.width.present ? data.width.value : this.width,
      height: data.height.present ? data.height.value : this.height,
      durationMs: data.durationMs.present ? data.durationMs.value : this.durationMs,
      scoresJson: data.scoresJson.present ? data.scoresJson.value : this.scoresJson,
      videoPath: data.videoPath.present ? data.videoPath.value : this.videoPath,
      stillPath: data.stillPath.present ? data.stillPath.value : this.stillPath,
      dateUncertain: data.dateUncertain.present ? data.dateUncertain.value : this.dateUncertain,
    );
  }

  @override
  String toString() {
    return (StringBuffer('MonthItemRow(')
          ..write('monthId: $monthId, ')
          ..write('key: $key, ')
          ..write('createTimeUtc: $createTimeUtc, ')
          ..write('captureDay: $captureDay, ')
          ..write('kind: $kind, ')
          ..write('filename: $filename, ')
          ..write('width: $width, ')
          ..write('height: $height, ')
          ..write('durationMs: $durationMs, ')
          ..write('scoresJson: $scoresJson, ')
          ..write('videoPath: $videoPath, ')
          ..write('stillPath: $stillPath, ')
          ..write('dateUncertain: $dateUncertain')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    monthId,
    key,
    createTimeUtc,
    captureDay,
    kind,
    filename,
    width,
    height,
    durationMs,
    scoresJson,
    videoPath,
    stillPath,
    dateUncertain,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is MonthItemRow &&
          other.monthId == this.monthId &&
          other.key == this.key &&
          other.createTimeUtc == this.createTimeUtc &&
          other.captureDay == this.captureDay &&
          other.kind == this.kind &&
          other.filename == this.filename &&
          other.width == this.width &&
          other.height == this.height &&
          other.durationMs == this.durationMs &&
          other.scoresJson == this.scoresJson &&
          other.videoPath == this.videoPath &&
          other.stillPath == this.stillPath &&
          other.dateUncertain == this.dateUncertain);
}

class MonthItemsCompanion extends UpdateCompanion<MonthItemRow> {
  final Value<int> monthId;
  final Value<String> key;
  final Value<String> createTimeUtc;
  final Value<String> captureDay;
  final Value<String> kind;
  final Value<String> filename;
  final Value<int> width;
  final Value<int> height;
  final Value<int> durationMs;
  final Value<String> scoresJson;
  final Value<String?> videoPath;
  final Value<String> stillPath;
  final Value<bool> dateUncertain;
  final Value<int> rowid;
  const MonthItemsCompanion({
    this.monthId = const Value.absent(),
    this.key = const Value.absent(),
    this.createTimeUtc = const Value.absent(),
    this.captureDay = const Value.absent(),
    this.kind = const Value.absent(),
    this.filename = const Value.absent(),
    this.width = const Value.absent(),
    this.height = const Value.absent(),
    this.durationMs = const Value.absent(),
    this.scoresJson = const Value.absent(),
    this.videoPath = const Value.absent(),
    this.stillPath = const Value.absent(),
    this.dateUncertain = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  MonthItemsCompanion.insert({
    required int monthId,
    required String key,
    required String createTimeUtc,
    required String captureDay,
    required String kind,
    required String filename,
    required int width,
    required int height,
    required int durationMs,
    required String scoresJson,
    this.videoPath = const Value.absent(),
    required String stillPath,
    this.dateUncertain = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : monthId = Value(monthId),
       key = Value(key),
       createTimeUtc = Value(createTimeUtc),
       captureDay = Value(captureDay),
       kind = Value(kind),
       filename = Value(filename),
       width = Value(width),
       height = Value(height),
       durationMs = Value(durationMs),
       scoresJson = Value(scoresJson),
       stillPath = Value(stillPath);
  static Insertable<MonthItemRow> custom({
    Expression<int>? monthId,
    Expression<String>? key,
    Expression<String>? createTimeUtc,
    Expression<String>? captureDay,
    Expression<String>? kind,
    Expression<String>? filename,
    Expression<int>? width,
    Expression<int>? height,
    Expression<int>? durationMs,
    Expression<String>? scoresJson,
    Expression<String>? videoPath,
    Expression<String>? stillPath,
    Expression<bool>? dateUncertain,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (monthId != null) 'month_id': monthId,
      if (key != null) 'key': key,
      if (createTimeUtc != null) 'create_time_utc': createTimeUtc,
      if (captureDay != null) 'capture_day': captureDay,
      if (kind != null) 'kind': kind,
      if (filename != null) 'filename': filename,
      if (width != null) 'width': width,
      if (height != null) 'height': height,
      if (durationMs != null) 'duration_ms': durationMs,
      if (scoresJson != null) 'scores_json': scoresJson,
      if (videoPath != null) 'video_path': videoPath,
      if (stillPath != null) 'still_path': stillPath,
      if (dateUncertain != null) 'date_uncertain': dateUncertain,
      if (rowid != null) 'rowid': rowid,
    });
  }

  MonthItemsCompanion copyWith({
    Value<int>? monthId,
    Value<String>? key,
    Value<String>? createTimeUtc,
    Value<String>? captureDay,
    Value<String>? kind,
    Value<String>? filename,
    Value<int>? width,
    Value<int>? height,
    Value<int>? durationMs,
    Value<String>? scoresJson,
    Value<String?>? videoPath,
    Value<String>? stillPath,
    Value<bool>? dateUncertain,
    Value<int>? rowid,
  }) {
    return MonthItemsCompanion(
      monthId: monthId ?? this.monthId,
      key: key ?? this.key,
      createTimeUtc: createTimeUtc ?? this.createTimeUtc,
      captureDay: captureDay ?? this.captureDay,
      kind: kind ?? this.kind,
      filename: filename ?? this.filename,
      width: width ?? this.width,
      height: height ?? this.height,
      durationMs: durationMs ?? this.durationMs,
      scoresJson: scoresJson ?? this.scoresJson,
      videoPath: videoPath ?? this.videoPath,
      stillPath: stillPath ?? this.stillPath,
      dateUncertain: dateUncertain ?? this.dateUncertain,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (monthId.present) {
      map['month_id'] = Variable<int>(monthId.value);
    }
    if (key.present) {
      map['key'] = Variable<String>(key.value);
    }
    if (createTimeUtc.present) {
      map['create_time_utc'] = Variable<String>(createTimeUtc.value);
    }
    if (captureDay.present) {
      map['capture_day'] = Variable<String>(captureDay.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (filename.present) {
      map['filename'] = Variable<String>(filename.value);
    }
    if (width.present) {
      map['width'] = Variable<int>(width.value);
    }
    if (height.present) {
      map['height'] = Variable<int>(height.value);
    }
    if (durationMs.present) {
      map['duration_ms'] = Variable<int>(durationMs.value);
    }
    if (scoresJson.present) {
      map['scores_json'] = Variable<String>(scoresJson.value);
    }
    if (videoPath.present) {
      map['video_path'] = Variable<String>(videoPath.value);
    }
    if (stillPath.present) {
      map['still_path'] = Variable<String>(stillPath.value);
    }
    if (dateUncertain.present) {
      map['date_uncertain'] = Variable<bool>(dateUncertain.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('MonthItemsCompanion(')
          ..write('monthId: $monthId, ')
          ..write('key: $key, ')
          ..write('createTimeUtc: $createTimeUtc, ')
          ..write('captureDay: $captureDay, ')
          ..write('kind: $kind, ')
          ..write('filename: $filename, ')
          ..write('width: $width, ')
          ..write('height: $height, ')
          ..write('durationMs: $durationMs, ')
          ..write('scoresJson: $scoresJson, ')
          ..write('videoPath: $videoPath, ')
          ..write('stillPath: $stillPath, ')
          ..write('dateUncertain: $dateUncertain, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SlotsTable extends Slots with TableInfo<$SlotsTable, SlotRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SlotsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _monthIdMeta = const VerificationMeta('monthId');
  @override
  late final GeneratedColumn<int> monthId = GeneratedColumn<int>(
    'month_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways('REFERENCES months (id)'),
  );
  static const VerificationMeta _dayMeta = const VerificationMeta('day');
  @override
  late final GeneratedColumn<int> day = GeneratedColumn<int>(
    'day',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _itemKeyMeta = const VerificationMeta('itemKey');
  @override
  late final GeneratedColumn<String> itemKey = GeneratedColumn<String>(
    'item_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _startMsMeta = const VerificationMeta('startMs');
  @override
  late final GeneratedColumn<int> startMs = GeneratedColumn<int>(
    'start_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _cropXMeta = const VerificationMeta('cropX');
  @override
  late final GeneratedColumn<double> cropX = GeneratedColumn<double>(
    'crop_x',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _originMeta = const VerificationMeta('origin');
  @override
  late final GeneratedColumn<String> origin = GeneratedColumn<String>(
    'origin',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _isAutomaticMeta = const VerificationMeta('isAutomatic');
  @override
  late final GeneratedColumn<bool> isAutomatic = GeneratedColumn<bool>(
    'is_automatic',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways('CHECK ("is_automatic" IN (0, 1))'),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _isViewedMeta = const VerificationMeta('isViewed');
  @override
  late final GeneratedColumn<bool> isViewed = GeneratedColumn<bool>(
    'is_viewed',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways('CHECK ("is_viewed" IN (0, 1))'),
    defaultValue: const Constant(false),
  );
  @override
  List<GeneratedColumn> get $columns => [
    monthId,
    day,
    itemKey,
    startMs,
    cropX,
    origin,
    isAutomatic,
    isViewed,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'slots';
  @override
  VerificationContext validateIntegrity(Insertable<SlotRow> instance, {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('month_id')) {
      context.handle(_monthIdMeta, monthId.isAcceptableOrUnknown(data['month_id']!, _monthIdMeta));
    } else if (isInserting) {
      context.missing(_monthIdMeta);
    }
    if (data.containsKey('day')) {
      context.handle(_dayMeta, day.isAcceptableOrUnknown(data['day']!, _dayMeta));
    } else if (isInserting) {
      context.missing(_dayMeta);
    }
    if (data.containsKey('item_key')) {
      context.handle(_itemKeyMeta, itemKey.isAcceptableOrUnknown(data['item_key']!, _itemKeyMeta));
    } else if (isInserting) {
      context.missing(_itemKeyMeta);
    }
    if (data.containsKey('start_ms')) {
      context.handle(_startMsMeta, startMs.isAcceptableOrUnknown(data['start_ms']!, _startMsMeta));
    } else if (isInserting) {
      context.missing(_startMsMeta);
    }
    if (data.containsKey('crop_x')) {
      context.handle(_cropXMeta, cropX.isAcceptableOrUnknown(data['crop_x']!, _cropXMeta));
    } else if (isInserting) {
      context.missing(_cropXMeta);
    }
    if (data.containsKey('origin')) {
      context.handle(_originMeta, origin.isAcceptableOrUnknown(data['origin']!, _originMeta));
    } else if (isInserting) {
      context.missing(_originMeta);
    }
    if (data.containsKey('is_automatic')) {
      context.handle(
        _isAutomaticMeta,
        isAutomatic.isAcceptableOrUnknown(data['is_automatic']!, _isAutomaticMeta),
      );
    }
    if (data.containsKey('is_viewed')) {
      context.handle(
        _isViewedMeta,
        isViewed.isAcceptableOrUnknown(data['is_viewed']!, _isViewedMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {monthId, day};
  @override
  SlotRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SlotRow(
      monthId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}month_id'],
      )!,
      day: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}day'])!,
      itemKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}item_key'],
      )!,
      startMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}start_ms'],
      )!,
      cropX: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}crop_x'],
      )!,
      origin: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}origin'],
      )!,
      isAutomatic: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_automatic'],
      )!,
      isViewed: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_viewed'],
      )!,
    );
  }

  @override
  $SlotsTable createAlias(String alias) {
    return $SlotsTable(attachedDatabase, alias);
  }
}

class SlotRow extends DataClass implements Insertable<SlotRow> {
  final int monthId;

  /// Day of the month.
  final int day;
  final String itemKey;
  final int startMs;
  final double cropX;

  /// Enum name (SlotOrigin).
  final String origin;
  final bool isAutomatic;

  /// The parent looked at this clip in the day editor.
  final bool isViewed;
  const SlotRow({
    required this.monthId,
    required this.day,
    required this.itemKey,
    required this.startMs,
    required this.cropX,
    required this.origin,
    required this.isAutomatic,
    required this.isViewed,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['month_id'] = Variable<int>(monthId);
    map['day'] = Variable<int>(day);
    map['item_key'] = Variable<String>(itemKey);
    map['start_ms'] = Variable<int>(startMs);
    map['crop_x'] = Variable<double>(cropX);
    map['origin'] = Variable<String>(origin);
    map['is_automatic'] = Variable<bool>(isAutomatic);
    map['is_viewed'] = Variable<bool>(isViewed);
    return map;
  }

  SlotsCompanion toCompanion(bool nullToAbsent) {
    return SlotsCompanion(
      monthId: Value(monthId),
      day: Value(day),
      itemKey: Value(itemKey),
      startMs: Value(startMs),
      cropX: Value(cropX),
      origin: Value(origin),
      isAutomatic: Value(isAutomatic),
      isViewed: Value(isViewed),
    );
  }

  factory SlotRow.fromJson(Map<String, dynamic> json, {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SlotRow(
      monthId: serializer.fromJson<int>(json['monthId']),
      day: serializer.fromJson<int>(json['day']),
      itemKey: serializer.fromJson<String>(json['itemKey']),
      startMs: serializer.fromJson<int>(json['startMs']),
      cropX: serializer.fromJson<double>(json['cropX']),
      origin: serializer.fromJson<String>(json['origin']),
      isAutomatic: serializer.fromJson<bool>(json['isAutomatic']),
      isViewed: serializer.fromJson<bool>(json['isViewed']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'monthId': serializer.toJson<int>(monthId),
      'day': serializer.toJson<int>(day),
      'itemKey': serializer.toJson<String>(itemKey),
      'startMs': serializer.toJson<int>(startMs),
      'cropX': serializer.toJson<double>(cropX),
      'origin': serializer.toJson<String>(origin),
      'isAutomatic': serializer.toJson<bool>(isAutomatic),
      'isViewed': serializer.toJson<bool>(isViewed),
    };
  }

  SlotRow copyWith({
    int? monthId,
    int? day,
    String? itemKey,
    int? startMs,
    double? cropX,
    String? origin,
    bool? isAutomatic,
    bool? isViewed,
  }) => SlotRow(
    monthId: monthId ?? this.monthId,
    day: day ?? this.day,
    itemKey: itemKey ?? this.itemKey,
    startMs: startMs ?? this.startMs,
    cropX: cropX ?? this.cropX,
    origin: origin ?? this.origin,
    isAutomatic: isAutomatic ?? this.isAutomatic,
    isViewed: isViewed ?? this.isViewed,
  );
  SlotRow copyWithCompanion(SlotsCompanion data) {
    return SlotRow(
      monthId: data.monthId.present ? data.monthId.value : this.monthId,
      day: data.day.present ? data.day.value : this.day,
      itemKey: data.itemKey.present ? data.itemKey.value : this.itemKey,
      startMs: data.startMs.present ? data.startMs.value : this.startMs,
      cropX: data.cropX.present ? data.cropX.value : this.cropX,
      origin: data.origin.present ? data.origin.value : this.origin,
      isAutomatic: data.isAutomatic.present ? data.isAutomatic.value : this.isAutomatic,
      isViewed: data.isViewed.present ? data.isViewed.value : this.isViewed,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SlotRow(')
          ..write('monthId: $monthId, ')
          ..write('day: $day, ')
          ..write('itemKey: $itemKey, ')
          ..write('startMs: $startMs, ')
          ..write('cropX: $cropX, ')
          ..write('origin: $origin, ')
          ..write('isAutomatic: $isAutomatic, ')
          ..write('isViewed: $isViewed')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(monthId, day, itemKey, startMs, cropX, origin, isAutomatic, isViewed);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SlotRow &&
          other.monthId == this.monthId &&
          other.day == this.day &&
          other.itemKey == this.itemKey &&
          other.startMs == this.startMs &&
          other.cropX == this.cropX &&
          other.origin == this.origin &&
          other.isAutomatic == this.isAutomatic &&
          other.isViewed == this.isViewed);
}

class SlotsCompanion extends UpdateCompanion<SlotRow> {
  final Value<int> monthId;
  final Value<int> day;
  final Value<String> itemKey;
  final Value<int> startMs;
  final Value<double> cropX;
  final Value<String> origin;
  final Value<bool> isAutomatic;
  final Value<bool> isViewed;
  final Value<int> rowid;
  const SlotsCompanion({
    this.monthId = const Value.absent(),
    this.day = const Value.absent(),
    this.itemKey = const Value.absent(),
    this.startMs = const Value.absent(),
    this.cropX = const Value.absent(),
    this.origin = const Value.absent(),
    this.isAutomatic = const Value.absent(),
    this.isViewed = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SlotsCompanion.insert({
    required int monthId,
    required int day,
    required String itemKey,
    required int startMs,
    required double cropX,
    required String origin,
    this.isAutomatic = const Value.absent(),
    this.isViewed = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : monthId = Value(monthId),
       day = Value(day),
       itemKey = Value(itemKey),
       startMs = Value(startMs),
       cropX = Value(cropX),
       origin = Value(origin);
  static Insertable<SlotRow> custom({
    Expression<int>? monthId,
    Expression<int>? day,
    Expression<String>? itemKey,
    Expression<int>? startMs,
    Expression<double>? cropX,
    Expression<String>? origin,
    Expression<bool>? isAutomatic,
    Expression<bool>? isViewed,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (monthId != null) 'month_id': monthId,
      if (day != null) 'day': day,
      if (itemKey != null) 'item_key': itemKey,
      if (startMs != null) 'start_ms': startMs,
      if (cropX != null) 'crop_x': cropX,
      if (origin != null) 'origin': origin,
      if (isAutomatic != null) 'is_automatic': isAutomatic,
      if (isViewed != null) 'is_viewed': isViewed,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SlotsCompanion copyWith({
    Value<int>? monthId,
    Value<int>? day,
    Value<String>? itemKey,
    Value<int>? startMs,
    Value<double>? cropX,
    Value<String>? origin,
    Value<bool>? isAutomatic,
    Value<bool>? isViewed,
    Value<int>? rowid,
  }) {
    return SlotsCompanion(
      monthId: monthId ?? this.monthId,
      day: day ?? this.day,
      itemKey: itemKey ?? this.itemKey,
      startMs: startMs ?? this.startMs,
      cropX: cropX ?? this.cropX,
      origin: origin ?? this.origin,
      isAutomatic: isAutomatic ?? this.isAutomatic,
      isViewed: isViewed ?? this.isViewed,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (monthId.present) {
      map['month_id'] = Variable<int>(monthId.value);
    }
    if (day.present) {
      map['day'] = Variable<int>(day.value);
    }
    if (itemKey.present) {
      map['item_key'] = Variable<String>(itemKey.value);
    }
    if (startMs.present) {
      map['start_ms'] = Variable<int>(startMs.value);
    }
    if (cropX.present) {
      map['crop_x'] = Variable<double>(cropX.value);
    }
    if (origin.present) {
      map['origin'] = Variable<String>(origin.value);
    }
    if (isAutomatic.present) {
      map['is_automatic'] = Variable<bool>(isAutomatic.value);
    }
    if (isViewed.present) {
      map['is_viewed'] = Variable<bool>(isViewed.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SlotsCompanion(')
          ..write('monthId: $monthId, ')
          ..write('day: $day, ')
          ..write('itemKey: $itemKey, ')
          ..write('startMs: $startMs, ')
          ..write('cropX: $cropX, ')
          ..write('origin: $origin, ')
          ..write('isAutomatic: $isAutomatic, ')
          ..write('isViewed: $isViewed, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $DismissedDaysTable extends DismissedDays
    with TableInfo<$DismissedDaysTable, DismissedDayRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DismissedDaysTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _monthIdMeta = const VerificationMeta('monthId');
  @override
  late final GeneratedColumn<int> monthId = GeneratedColumn<int>(
    'month_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways('REFERENCES months (id)'),
  );
  static const VerificationMeta _dayMeta = const VerificationMeta('day');
  @override
  late final GeneratedColumn<int> day = GeneratedColumn<int>(
    'day',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [monthId, day];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'dismissed_days';
  @override
  VerificationContext validateIntegrity(
    Insertable<DismissedDayRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('month_id')) {
      context.handle(_monthIdMeta, monthId.isAcceptableOrUnknown(data['month_id']!, _monthIdMeta));
    } else if (isInserting) {
      context.missing(_monthIdMeta);
    }
    if (data.containsKey('day')) {
      context.handle(_dayMeta, day.isAcceptableOrUnknown(data['day']!, _dayMeta));
    } else if (isInserting) {
      context.missing(_dayMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {monthId, day};
  @override
  DismissedDayRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DismissedDayRow(
      monthId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}month_id'],
      )!,
      day: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}day'])!,
    );
  }

  @override
  $DismissedDaysTable createAlias(String alias) {
    return $DismissedDaysTable(attachedDatabase, alias);
  }
}

class DismissedDayRow extends DataClass implements Insertable<DismissedDayRow> {
  final int monthId;

  /// Day of the month.
  final int day;
  const DismissedDayRow({required this.monthId, required this.day});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['month_id'] = Variable<int>(monthId);
    map['day'] = Variable<int>(day);
    return map;
  }

  DismissedDaysCompanion toCompanion(bool nullToAbsent) {
    return DismissedDaysCompanion(monthId: Value(monthId), day: Value(day));
  }

  factory DismissedDayRow.fromJson(Map<String, dynamic> json, {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DismissedDayRow(
      monthId: serializer.fromJson<int>(json['monthId']),
      day: serializer.fromJson<int>(json['day']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'monthId': serializer.toJson<int>(monthId),
      'day': serializer.toJson<int>(day),
    };
  }

  DismissedDayRow copyWith({int? monthId, int? day}) =>
      DismissedDayRow(monthId: monthId ?? this.monthId, day: day ?? this.day);
  DismissedDayRow copyWithCompanion(DismissedDaysCompanion data) {
    return DismissedDayRow(
      monthId: data.monthId.present ? data.monthId.value : this.monthId,
      day: data.day.present ? data.day.value : this.day,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DismissedDayRow(')
          ..write('monthId: $monthId, ')
          ..write('day: $day')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(monthId, day);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DismissedDayRow && other.monthId == this.monthId && other.day == this.day);
}

class DismissedDaysCompanion extends UpdateCompanion<DismissedDayRow> {
  final Value<int> monthId;
  final Value<int> day;
  final Value<int> rowid;
  const DismissedDaysCompanion({
    this.monthId = const Value.absent(),
    this.day = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  DismissedDaysCompanion.insert({
    required int monthId,
    required int day,
    this.rowid = const Value.absent(),
  }) : monthId = Value(monthId),
       day = Value(day);
  static Insertable<DismissedDayRow> custom({
    Expression<int>? monthId,
    Expression<int>? day,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (monthId != null) 'month_id': monthId,
      if (day != null) 'day': day,
      if (rowid != null) 'rowid': rowid,
    });
  }

  DismissedDaysCompanion copyWith({Value<int>? monthId, Value<int>? day, Value<int>? rowid}) {
    return DismissedDaysCompanion(
      monthId: monthId ?? this.monthId,
      day: day ?? this.day,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (monthId.present) {
      map['month_id'] = Variable<int>(monthId.value);
    }
    if (day.present) {
      map['day'] = Variable<int>(day.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('DismissedDaysCompanion(')
          ..write('monthId: $monthId, ')
          ..write('day: $day, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $ChildrenTable children = $ChildrenTable(this);
  late final $MonthsTable months = $MonthsTable(this);
  late final $MonthItemsTable monthItems = $MonthItemsTable(this);
  late final $SlotsTable slots = $SlotsTable(this);
  late final $DismissedDaysTable dismissedDays = $DismissedDaysTable(this);
  late final Index monthsChildYearMonth = Index(
    'months_child_year_month',
    'CREATE UNIQUE INDEX months_child_year_month ON months (child_id, year, month)',
  );
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    children,
    months,
    monthItems,
    slots,
    dismissedDays,
    monthsChildYearMonth,
  ];
}

typedef $$ChildrenTableCreateCompanionBuilder = ChildrenCompanion Function({
  Value<int> id,
  required String name,
});
typedef $$ChildrenTableUpdateCompanionBuilder = ChildrenCompanion Function({
  Value<int> id,
  Value<String> name,
});

final class $$ChildrenTableReferences
    extends BaseReferences<_$AppDatabase, $ChildrenTable, ChildRow> {
  $$ChildrenTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$MonthsTable, List<MonthRow>> _monthsRefsTable(_$AppDatabase db) =>
      MultiTypedResultKey.fromTable(db.months, aliasName: 'children__id__months__child_id');

  $$MonthsTableProcessedTableManager get monthsRefs {
    final manager = $$MonthsTableTableManager(
      $_db,
      $_db.months,
    ).filter((f) => f.childId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_monthsRefsTable($_db));
    return ProcessedTableManager(manager.$state.copyWith(prefetchedData: cache));
  }
}

class $$ChildrenTableFilterComposer extends Composer<_$AppDatabase, $ChildrenTable> {
  $$ChildrenTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => ColumnFilters(column));

  Expression<bool> monthsRefs(Expression<bool> Function($$MonthsTableFilterComposer f) f) {
    final $$MonthsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.months,
      getReferencedColumn: (t) => t.childId,
      builder: (joinBuilder, {$addJoinBuilderToRootComposer, $removeJoinBuilderFromRootComposer}) =>
          $$MonthsTableFilterComposer(
            $db: $db,
            $table: $db.months,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer: $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$ChildrenTableOrderingComposer extends Composer<_$AppDatabase, $ChildrenTable> {
  $$ChildrenTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => ColumnOrderings(column));
}

class $$ChildrenTableAnnotationComposer extends Composer<_$AppDatabase, $ChildrenTable> {
  $$ChildrenTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id => $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  Expression<T> monthsRefs<T extends Object>(
    Expression<T> Function($$MonthsTableAnnotationComposer a) f,
  ) {
    final $$MonthsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.months,
      getReferencedColumn: (t) => t.childId,
      builder: (joinBuilder, {$addJoinBuilderToRootComposer, $removeJoinBuilderFromRootComposer}) =>
          $$MonthsTableAnnotationComposer(
            $db: $db,
            $table: $db.months,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer: $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$ChildrenTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ChildrenTable,
          ChildRow,
          $$ChildrenTableFilterComposer,
          $$ChildrenTableOrderingComposer,
          $$ChildrenTableAnnotationComposer,
          $$ChildrenTableCreateCompanionBuilder,
          $$ChildrenTableUpdateCompanionBuilder,
          (ChildRow, $$ChildrenTableReferences),
          ChildRow,
          PrefetchHooks Function({bool monthsRefs})
        > {
  $$ChildrenTableTableManager(_$AppDatabase db, $ChildrenTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () => $$ChildrenTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () => $$ChildrenTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ChildrenTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<String> name = const Value.absent(),
          }) => ChildrenCompanion(id: id, name: name),
          createCompanionCallback: ({Value<int> id = const Value.absent(), required String name}) =>
              ChildrenCompanion.insert(id: id, name: name),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ChildrenTable, ChildRow>(table),
                  $$ChildrenTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({monthsRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [if (monthsRefs) db.months],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (monthsRefs)
                    await $_getPrefetchedDataByColumns<
                      ChildRow,
                      $ChildrenTable,
                      MonthRow,
                      $MonthsTable
                    >(
                      currentTable: table,
                      referencedTable: $$ChildrenTableReferences._monthsRefsTable(db),
                      managerFromTypedResult: (p0) =>
                          $$ChildrenTableReferences(db, table, p0).monthsRefs,
                      currentColumn: 'id',
                      referencedColumn: 'child_id',
                      typedResults: items,
                    ),
                ];
              },
            );
          },
        ),
      );
}

typedef $$ChildrenTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ChildrenTable,
      ChildRow,
      $$ChildrenTableFilterComposer,
      $$ChildrenTableOrderingComposer,
      $$ChildrenTableAnnotationComposer,
      $$ChildrenTableCreateCompanionBuilder,
      $$ChildrenTableUpdateCompanionBuilder,
      (ChildRow, $$ChildrenTableReferences),
      ChildRow,
      PrefetchHooks Function({bool monthsRefs})
    >;
typedef $$MonthsTableCreateCompanionBuilder = MonthsCompanion Function({
  Value<int> id,
  required int childId,
  required int year,
  required int month,
  required String status,
  Value<String?> outputPath,
  Value<int> exportCount,
  Value<String?> lastExportAt,
  Value<String?> lastExportKind,
});
typedef $$MonthsTableUpdateCompanionBuilder = MonthsCompanion Function({
  Value<int> id,
  Value<int> childId,
  Value<int> year,
  Value<int> month,
  Value<String> status,
  Value<String?> outputPath,
  Value<int> exportCount,
  Value<String?> lastExportAt,
  Value<String?> lastExportKind,
});

final class $$MonthsTableReferences extends BaseReferences<_$AppDatabase, $MonthsTable, MonthRow> {
  $$MonthsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $ChildrenTable _childIdTable(_$AppDatabase db) =>
      db.children.createAlias('months__child_id__children__id');

  $$ChildrenTableProcessedTableManager get childId {
    final $_column = $_itemColumn<int>('child_id')!;

    final manager = $$ChildrenTableTableManager(
      $_db,
      $_db.children,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_childIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(manager.$state.copyWith(prefetchedData: [item]));
  }

  static MultiTypedResultKey<$MonthItemsTable, List<MonthItemRow>> _monthItemsRefsTable(
    _$AppDatabase db,
  ) => MultiTypedResultKey.fromTable(db.monthItems, aliasName: 'months__id__month_items__month_id');

  $$MonthItemsTableProcessedTableManager get monthItemsRefs {
    final manager = $$MonthItemsTableTableManager(
      $_db,
      $_db.monthItems,
    ).filter((f) => f.monthId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_monthItemsRefsTable($_db));
    return ProcessedTableManager(manager.$state.copyWith(prefetchedData: cache));
  }

  static MultiTypedResultKey<$SlotsTable, List<SlotRow>> _slotsRefsTable(_$AppDatabase db) =>
      MultiTypedResultKey.fromTable(db.slots, aliasName: 'months__id__slots__month_id');

  $$SlotsTableProcessedTableManager get slotsRefs {
    final manager = $$SlotsTableTableManager(
      $_db,
      $_db.slots,
    ).filter((f) => f.monthId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_slotsRefsTable($_db));
    return ProcessedTableManager(manager.$state.copyWith(prefetchedData: cache));
  }

  static MultiTypedResultKey<$DismissedDaysTable, List<DismissedDayRow>> _dismissedDaysRefsTable(
    _$AppDatabase db,
  ) => MultiTypedResultKey.fromTable(
    db.dismissedDays,
    aliasName: 'months__id__dismissed_days__month_id',
  );

  $$DismissedDaysTableProcessedTableManager get dismissedDaysRefs {
    final manager = $$DismissedDaysTableTableManager(
      $_db,
      $_db.dismissedDays,
    ).filter((f) => f.monthId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_dismissedDaysRefsTable($_db));
    return ProcessedTableManager(manager.$state.copyWith(prefetchedData: cache));
  }
}

class $$MonthsTableFilterComposer extends Composer<_$AppDatabase, $MonthsTable> {
  $$MonthsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get year =>
      $composableBuilder(column: $table.year, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get month =>
      $composableBuilder(column: $table.month, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get outputPath =>
      $composableBuilder(column: $table.outputPath, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get exportCount =>
      $composableBuilder(column: $table.exportCount, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get lastExportAt =>
      $composableBuilder(column: $table.lastExportAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get lastExportKind =>
      $composableBuilder(column: $table.lastExportKind, builder: (column) => ColumnFilters(column));

  $$ChildrenTableFilterComposer get childId {
    final $$ChildrenTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.childId,
      referencedTable: $db.children,
      getReferencedColumn: (t) => t.id,
      builder: (joinBuilder, {$addJoinBuilderToRootComposer, $removeJoinBuilderFromRootComposer}) =>
          $$ChildrenTableFilterComposer(
            $db: $db,
            $table: $db.children,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer: $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<bool> monthItemsRefs(Expression<bool> Function($$MonthItemsTableFilterComposer f) f) {
    final $$MonthItemsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.monthItems,
      getReferencedColumn: (t) => t.monthId,
      builder: (joinBuilder, {$addJoinBuilderToRootComposer, $removeJoinBuilderFromRootComposer}) =>
          $$MonthItemsTableFilterComposer(
            $db: $db,
            $table: $db.monthItems,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer: $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> slotsRefs(Expression<bool> Function($$SlotsTableFilterComposer f) f) {
    final $$SlotsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.slots,
      getReferencedColumn: (t) => t.monthId,
      builder: (joinBuilder, {$addJoinBuilderToRootComposer, $removeJoinBuilderFromRootComposer}) =>
          $$SlotsTableFilterComposer(
            $db: $db,
            $table: $db.slots,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer: $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> dismissedDaysRefs(
    Expression<bool> Function($$DismissedDaysTableFilterComposer f) f,
  ) {
    final $$DismissedDaysTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.dismissedDays,
      getReferencedColumn: (t) => t.monthId,
      builder: (joinBuilder, {$addJoinBuilderToRootComposer, $removeJoinBuilderFromRootComposer}) =>
          $$DismissedDaysTableFilterComposer(
            $db: $db,
            $table: $db.dismissedDays,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer: $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$MonthsTableOrderingComposer extends Composer<_$AppDatabase, $MonthsTable> {
  $$MonthsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get year =>
      $composableBuilder(column: $table.year, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get month =>
      $composableBuilder(column: $table.month, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get outputPath =>
      $composableBuilder(column: $table.outputPath, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get exportCount =>
      $composableBuilder(column: $table.exportCount, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get lastExportAt =>
      $composableBuilder(column: $table.lastExportAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get lastExportKind => $composableBuilder(
    column: $table.lastExportKind,
    builder: (column) => ColumnOrderings(column),
  );

  $$ChildrenTableOrderingComposer get childId {
    final $$ChildrenTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.childId,
      referencedTable: $db.children,
      getReferencedColumn: (t) => t.id,
      builder: (joinBuilder, {$addJoinBuilderToRootComposer, $removeJoinBuilderFromRootComposer}) =>
          $$ChildrenTableOrderingComposer(
            $db: $db,
            $table: $db.children,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer: $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$MonthsTableAnnotationComposer extends Composer<_$AppDatabase, $MonthsTable> {
  $$MonthsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id => $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get year =>
      $composableBuilder(column: $table.year, builder: (column) => column);

  GeneratedColumn<int> get month =>
      $composableBuilder(column: $table.month, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<String> get outputPath =>
      $composableBuilder(column: $table.outputPath, builder: (column) => column);

  GeneratedColumn<int> get exportCount =>
      $composableBuilder(column: $table.exportCount, builder: (column) => column);

  GeneratedColumn<String> get lastExportAt =>
      $composableBuilder(column: $table.lastExportAt, builder: (column) => column);

  GeneratedColumn<String> get lastExportKind =>
      $composableBuilder(column: $table.lastExportKind, builder: (column) => column);

  $$ChildrenTableAnnotationComposer get childId {
    final $$ChildrenTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.childId,
      referencedTable: $db.children,
      getReferencedColumn: (t) => t.id,
      builder: (joinBuilder, {$addJoinBuilderToRootComposer, $removeJoinBuilderFromRootComposer}) =>
          $$ChildrenTableAnnotationComposer(
            $db: $db,
            $table: $db.children,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer: $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<T> monthItemsRefs<T extends Object>(
    Expression<T> Function($$MonthItemsTableAnnotationComposer a) f,
  ) {
    final $$MonthItemsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.monthItems,
      getReferencedColumn: (t) => t.monthId,
      builder: (joinBuilder, {$addJoinBuilderToRootComposer, $removeJoinBuilderFromRootComposer}) =>
          $$MonthItemsTableAnnotationComposer(
            $db: $db,
            $table: $db.monthItems,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer: $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> slotsRefs<T extends Object>(
    Expression<T> Function($$SlotsTableAnnotationComposer a) f,
  ) {
    final $$SlotsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.slots,
      getReferencedColumn: (t) => t.monthId,
      builder: (joinBuilder, {$addJoinBuilderToRootComposer, $removeJoinBuilderFromRootComposer}) =>
          $$SlotsTableAnnotationComposer(
            $db: $db,
            $table: $db.slots,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer: $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> dismissedDaysRefs<T extends Object>(
    Expression<T> Function($$DismissedDaysTableAnnotationComposer a) f,
  ) {
    final $$DismissedDaysTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.dismissedDays,
      getReferencedColumn: (t) => t.monthId,
      builder: (joinBuilder, {$addJoinBuilderToRootComposer, $removeJoinBuilderFromRootComposer}) =>
          $$DismissedDaysTableAnnotationComposer(
            $db: $db,
            $table: $db.dismissedDays,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer: $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$MonthsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $MonthsTable,
          MonthRow,
          $$MonthsTableFilterComposer,
          $$MonthsTableOrderingComposer,
          $$MonthsTableAnnotationComposer,
          $$MonthsTableCreateCompanionBuilder,
          $$MonthsTableUpdateCompanionBuilder,
          (MonthRow, $$MonthsTableReferences),
          MonthRow,
          PrefetchHooks Function({
            bool childId,
            bool monthItemsRefs,
            bool slotsRefs,
            bool dismissedDaysRefs,
          })
        > {
  $$MonthsTableTableManager(_$AppDatabase db, $MonthsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () => $$MonthsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () => $$MonthsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$MonthsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> childId = const Value.absent(),
                Value<int> year = const Value.absent(),
                Value<int> month = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<String?> outputPath = const Value.absent(),
                Value<int> exportCount = const Value.absent(),
                Value<String?> lastExportAt = const Value.absent(),
                Value<String?> lastExportKind = const Value.absent(),
              }) => MonthsCompanion(
                id: id,
                childId: childId,
                year: year,
                month: month,
                status: status,
                outputPath: outputPath,
                exportCount: exportCount,
                lastExportAt: lastExportAt,
                lastExportKind: lastExportKind,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required int childId,
                required int year,
                required int month,
                required String status,
                Value<String?> outputPath = const Value.absent(),
                Value<int> exportCount = const Value.absent(),
                Value<String?> lastExportAt = const Value.absent(),
                Value<String?> lastExportKind = const Value.absent(),
              }) => MonthsCompanion.insert(
                id: id,
                childId: childId,
                year: year,
                month: month,
                status: status,
                outputPath: outputPath,
                exportCount: exportCount,
                lastExportAt: lastExportAt,
                lastExportKind: lastExportKind,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$MonthsTable, MonthRow>(table),
                  $$MonthsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                childId = false,
                monthItemsRefs = false,
                slotsRefs = false,
                dismissedDaysRefs = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (monthItemsRefs) db.monthItems,
                    if (slotsRefs) db.slots,
                    if (dismissedDaysRefs) db.dismissedDays,
                  ],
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
                        if (childId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.childId,
                            referencedTable: $$MonthsTableReferences._childIdTable(db),
                            referencedColumn: $$MonthsTableReferences._childIdTable(db).id,
                          ) as T;
                        }

                        return state;
                      },
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (monthItemsRefs)
                        await $_getPrefetchedDataByColumns<
                          MonthRow,
                          $MonthsTable,
                          MonthItemRow,
                          $MonthItemsTable
                        >(
                          currentTable: table,
                          referencedTable: $$MonthsTableReferences._monthItemsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$MonthsTableReferences(db, table, p0).monthItemsRefs,
                          currentColumn: 'id',
                          referencedColumn: 'month_id',
                          typedResults: items,
                        ),
                      if (slotsRefs)
                        await $_getPrefetchedDataByColumns<
                          MonthRow,
                          $MonthsTable,
                          SlotRow,
                          $SlotsTable
                        >(
                          currentTable: table,
                          referencedTable: $$MonthsTableReferences._slotsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$MonthsTableReferences(db, table, p0).slotsRefs,
                          currentColumn: 'id',
                          referencedColumn: 'month_id',
                          typedResults: items,
                        ),
                      if (dismissedDaysRefs)
                        await $_getPrefetchedDataByColumns<
                          MonthRow,
                          $MonthsTable,
                          DismissedDayRow,
                          $DismissedDaysTable
                        >(
                          currentTable: table,
                          referencedTable: $$MonthsTableReferences._dismissedDaysRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$MonthsTableReferences(db, table, p0).dismissedDaysRefs,
                          currentColumn: 'id',
                          referencedColumn: 'month_id',
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$MonthsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $MonthsTable,
      MonthRow,
      $$MonthsTableFilterComposer,
      $$MonthsTableOrderingComposer,
      $$MonthsTableAnnotationComposer,
      $$MonthsTableCreateCompanionBuilder,
      $$MonthsTableUpdateCompanionBuilder,
      (MonthRow, $$MonthsTableReferences),
      MonthRow,
      PrefetchHooks Function({
        bool childId,
        bool monthItemsRefs,
        bool slotsRefs,
        bool dismissedDaysRefs,
      })
    >;
typedef $$MonthItemsTableCreateCompanionBuilder = MonthItemsCompanion Function({
  required int monthId,
  required String key,
  required String createTimeUtc,
  required String captureDay,
  required String kind,
  required String filename,
  required int width,
  required int height,
  required int durationMs,
  required String scoresJson,
  Value<String?> videoPath,
  required String stillPath,
  Value<bool> dateUncertain,
  Value<int> rowid,
});
typedef $$MonthItemsTableUpdateCompanionBuilder = MonthItemsCompanion Function({
  Value<int> monthId,
  Value<String> key,
  Value<String> createTimeUtc,
  Value<String> captureDay,
  Value<String> kind,
  Value<String> filename,
  Value<int> width,
  Value<int> height,
  Value<int> durationMs,
  Value<String> scoresJson,
  Value<String?> videoPath,
  Value<String> stillPath,
  Value<bool> dateUncertain,
  Value<int> rowid,
});

final class $$MonthItemsTableReferences
    extends BaseReferences<_$AppDatabase, $MonthItemsTable, MonthItemRow> {
  $$MonthItemsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $MonthsTable _monthIdTable(_$AppDatabase db) =>
      db.months.createAlias('month_items__month_id__months__id');

  $$MonthsTableProcessedTableManager get monthId {
    final $_column = $_itemColumn<int>('month_id')!;

    final manager = $$MonthsTableTableManager(
      $_db,
      $_db.months,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_monthIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(manager.$state.copyWith(prefetchedData: [item]));
  }
}

class $$MonthItemsTableFilterComposer extends Composer<_$AppDatabase, $MonthItemsTable> {
  $$MonthItemsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get createTimeUtc =>
      $composableBuilder(column: $table.createTimeUtc, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get captureDay =>
      $composableBuilder(column: $table.captureDay, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get filename =>
      $composableBuilder(column: $table.filename, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get width =>
      $composableBuilder(column: $table.width, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get height =>
      $composableBuilder(column: $table.height, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get durationMs =>
      $composableBuilder(column: $table.durationMs, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get scoresJson =>
      $composableBuilder(column: $table.scoresJson, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get videoPath =>
      $composableBuilder(column: $table.videoPath, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get stillPath =>
      $composableBuilder(column: $table.stillPath, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get dateUncertain =>
      $composableBuilder(column: $table.dateUncertain, builder: (column) => ColumnFilters(column));

  $$MonthsTableFilterComposer get monthId {
    final $$MonthsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.monthId,
      referencedTable: $db.months,
      getReferencedColumn: (t) => t.id,
      builder: (joinBuilder, {$addJoinBuilderToRootComposer, $removeJoinBuilderFromRootComposer}) =>
          $$MonthsTableFilterComposer(
            $db: $db,
            $table: $db.months,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer: $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$MonthItemsTableOrderingComposer extends Composer<_$AppDatabase, $MonthItemsTable> {
  $$MonthItemsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get createTimeUtc => $composableBuilder(
    column: $table.createTimeUtc,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get captureDay =>
      $composableBuilder(column: $table.captureDay, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get filename =>
      $composableBuilder(column: $table.filename, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get width =>
      $composableBuilder(column: $table.width, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get height =>
      $composableBuilder(column: $table.height, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get durationMs =>
      $composableBuilder(column: $table.durationMs, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get scoresJson =>
      $composableBuilder(column: $table.scoresJson, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get videoPath =>
      $composableBuilder(column: $table.videoPath, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get stillPath =>
      $composableBuilder(column: $table.stillPath, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get dateUncertain => $composableBuilder(
    column: $table.dateUncertain,
    builder: (column) => ColumnOrderings(column),
  );

  $$MonthsTableOrderingComposer get monthId {
    final $$MonthsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.monthId,
      referencedTable: $db.months,
      getReferencedColumn: (t) => t.id,
      builder: (joinBuilder, {$addJoinBuilderToRootComposer, $removeJoinBuilderFromRootComposer}) =>
          $$MonthsTableOrderingComposer(
            $db: $db,
            $table: $db.months,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer: $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$MonthItemsTableAnnotationComposer extends Composer<_$AppDatabase, $MonthItemsTable> {
  $$MonthItemsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<String> get createTimeUtc =>
      $composableBuilder(column: $table.createTimeUtc, builder: (column) => column);

  GeneratedColumn<String> get captureDay =>
      $composableBuilder(column: $table.captureDay, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get filename =>
      $composableBuilder(column: $table.filename, builder: (column) => column);

  GeneratedColumn<int> get width =>
      $composableBuilder(column: $table.width, builder: (column) => column);

  GeneratedColumn<int> get height =>
      $composableBuilder(column: $table.height, builder: (column) => column);

  GeneratedColumn<int> get durationMs =>
      $composableBuilder(column: $table.durationMs, builder: (column) => column);

  GeneratedColumn<String> get scoresJson =>
      $composableBuilder(column: $table.scoresJson, builder: (column) => column);

  GeneratedColumn<String> get videoPath =>
      $composableBuilder(column: $table.videoPath, builder: (column) => column);

  GeneratedColumn<String> get stillPath =>
      $composableBuilder(column: $table.stillPath, builder: (column) => column);

  GeneratedColumn<bool> get dateUncertain =>
      $composableBuilder(column: $table.dateUncertain, builder: (column) => column);

  $$MonthsTableAnnotationComposer get monthId {
    final $$MonthsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.monthId,
      referencedTable: $db.months,
      getReferencedColumn: (t) => t.id,
      builder: (joinBuilder, {$addJoinBuilderToRootComposer, $removeJoinBuilderFromRootComposer}) =>
          $$MonthsTableAnnotationComposer(
            $db: $db,
            $table: $db.months,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer: $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$MonthItemsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $MonthItemsTable,
          MonthItemRow,
          $$MonthItemsTableFilterComposer,
          $$MonthItemsTableOrderingComposer,
          $$MonthItemsTableAnnotationComposer,
          $$MonthItemsTableCreateCompanionBuilder,
          $$MonthItemsTableUpdateCompanionBuilder,
          (MonthItemRow, $$MonthItemsTableReferences),
          MonthItemRow,
          PrefetchHooks Function({bool monthId})
        > {
  $$MonthItemsTableTableManager(_$AppDatabase db, $MonthItemsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () => $$MonthItemsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () => $$MonthItemsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$MonthItemsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> monthId = const Value.absent(),
                Value<String> key = const Value.absent(),
                Value<String> createTimeUtc = const Value.absent(),
                Value<String> captureDay = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<String> filename = const Value.absent(),
                Value<int> width = const Value.absent(),
                Value<int> height = const Value.absent(),
                Value<int> durationMs = const Value.absent(),
                Value<String> scoresJson = const Value.absent(),
                Value<String?> videoPath = const Value.absent(),
                Value<String> stillPath = const Value.absent(),
                Value<bool> dateUncertain = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => MonthItemsCompanion(
                monthId: monthId,
                key: key,
                createTimeUtc: createTimeUtc,
                captureDay: captureDay,
                kind: kind,
                filename: filename,
                width: width,
                height: height,
                durationMs: durationMs,
                scoresJson: scoresJson,
                videoPath: videoPath,
                stillPath: stillPath,
                dateUncertain: dateUncertain,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required int monthId,
                required String key,
                required String createTimeUtc,
                required String captureDay,
                required String kind,
                required String filename,
                required int width,
                required int height,
                required int durationMs,
                required String scoresJson,
                Value<String?> videoPath = const Value.absent(),
                required String stillPath,
                Value<bool> dateUncertain = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => MonthItemsCompanion.insert(
                monthId: monthId,
                key: key,
                createTimeUtc: createTimeUtc,
                captureDay: captureDay,
                kind: kind,
                filename: filename,
                width: width,
                height: height,
                durationMs: durationMs,
                scoresJson: scoresJson,
                videoPath: videoPath,
                stillPath: stillPath,
                dateUncertain: dateUncertain,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$MonthItemsTable, MonthItemRow>(table),
                  $$MonthItemsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({monthId = false}) {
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
                    if (monthId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.monthId,
                        referencedTable: $$MonthItemsTableReferences._monthIdTable(db),
                        referencedColumn: $$MonthItemsTableReferences._monthIdTable(db).id,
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

typedef $$MonthItemsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $MonthItemsTable,
      MonthItemRow,
      $$MonthItemsTableFilterComposer,
      $$MonthItemsTableOrderingComposer,
      $$MonthItemsTableAnnotationComposer,
      $$MonthItemsTableCreateCompanionBuilder,
      $$MonthItemsTableUpdateCompanionBuilder,
      (MonthItemRow, $$MonthItemsTableReferences),
      MonthItemRow,
      PrefetchHooks Function({bool monthId})
    >;
typedef $$SlotsTableCreateCompanionBuilder = SlotsCompanion Function({
  required int monthId,
  required int day,
  required String itemKey,
  required int startMs,
  required double cropX,
  required String origin,
  Value<bool> isAutomatic,
  Value<bool> isViewed,
  Value<int> rowid,
});
typedef $$SlotsTableUpdateCompanionBuilder = SlotsCompanion Function({
  Value<int> monthId,
  Value<int> day,
  Value<String> itemKey,
  Value<int> startMs,
  Value<double> cropX,
  Value<String> origin,
  Value<bool> isAutomatic,
  Value<bool> isViewed,
  Value<int> rowid,
});

final class $$SlotsTableReferences extends BaseReferences<_$AppDatabase, $SlotsTable, SlotRow> {
  $$SlotsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $MonthsTable _monthIdTable(_$AppDatabase db) =>
      db.months.createAlias('slots__month_id__months__id');

  $$MonthsTableProcessedTableManager get monthId {
    final $_column = $_itemColumn<int>('month_id')!;

    final manager = $$MonthsTableTableManager(
      $_db,
      $_db.months,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_monthIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(manager.$state.copyWith(prefetchedData: [item]));
  }
}

class $$SlotsTableFilterComposer extends Composer<_$AppDatabase, $SlotsTable> {
  $$SlotsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get day =>
      $composableBuilder(column: $table.day, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get itemKey =>
      $composableBuilder(column: $table.itemKey, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get startMs =>
      $composableBuilder(column: $table.startMs, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get cropX =>
      $composableBuilder(column: $table.cropX, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get origin =>
      $composableBuilder(column: $table.origin, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get isAutomatic =>
      $composableBuilder(column: $table.isAutomatic, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get isViewed =>
      $composableBuilder(column: $table.isViewed, builder: (column) => ColumnFilters(column));

  $$MonthsTableFilterComposer get monthId {
    final $$MonthsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.monthId,
      referencedTable: $db.months,
      getReferencedColumn: (t) => t.id,
      builder: (joinBuilder, {$addJoinBuilderToRootComposer, $removeJoinBuilderFromRootComposer}) =>
          $$MonthsTableFilterComposer(
            $db: $db,
            $table: $db.months,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer: $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$SlotsTableOrderingComposer extends Composer<_$AppDatabase, $SlotsTable> {
  $$SlotsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get day =>
      $composableBuilder(column: $table.day, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get itemKey =>
      $composableBuilder(column: $table.itemKey, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get startMs =>
      $composableBuilder(column: $table.startMs, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get cropX =>
      $composableBuilder(column: $table.cropX, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get origin =>
      $composableBuilder(column: $table.origin, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get isAutomatic =>
      $composableBuilder(column: $table.isAutomatic, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get isViewed =>
      $composableBuilder(column: $table.isViewed, builder: (column) => ColumnOrderings(column));

  $$MonthsTableOrderingComposer get monthId {
    final $$MonthsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.monthId,
      referencedTable: $db.months,
      getReferencedColumn: (t) => t.id,
      builder: (joinBuilder, {$addJoinBuilderToRootComposer, $removeJoinBuilderFromRootComposer}) =>
          $$MonthsTableOrderingComposer(
            $db: $db,
            $table: $db.months,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer: $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$SlotsTableAnnotationComposer extends Composer<_$AppDatabase, $SlotsTable> {
  $$SlotsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get day =>
      $composableBuilder(column: $table.day, builder: (column) => column);

  GeneratedColumn<String> get itemKey =>
      $composableBuilder(column: $table.itemKey, builder: (column) => column);

  GeneratedColumn<int> get startMs =>
      $composableBuilder(column: $table.startMs, builder: (column) => column);

  GeneratedColumn<double> get cropX =>
      $composableBuilder(column: $table.cropX, builder: (column) => column);

  GeneratedColumn<String> get origin =>
      $composableBuilder(column: $table.origin, builder: (column) => column);

  GeneratedColumn<bool> get isAutomatic =>
      $composableBuilder(column: $table.isAutomatic, builder: (column) => column);

  GeneratedColumn<bool> get isViewed =>
      $composableBuilder(column: $table.isViewed, builder: (column) => column);

  $$MonthsTableAnnotationComposer get monthId {
    final $$MonthsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.monthId,
      referencedTable: $db.months,
      getReferencedColumn: (t) => t.id,
      builder: (joinBuilder, {$addJoinBuilderToRootComposer, $removeJoinBuilderFromRootComposer}) =>
          $$MonthsTableAnnotationComposer(
            $db: $db,
            $table: $db.months,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer: $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$SlotsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SlotsTable,
          SlotRow,
          $$SlotsTableFilterComposer,
          $$SlotsTableOrderingComposer,
          $$SlotsTableAnnotationComposer,
          $$SlotsTableCreateCompanionBuilder,
          $$SlotsTableUpdateCompanionBuilder,
          (SlotRow, $$SlotsTableReferences),
          SlotRow,
          PrefetchHooks Function({bool monthId})
        > {
  $$SlotsTableTableManager(_$AppDatabase db, $SlotsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () => $$SlotsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () => $$SlotsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () => $$SlotsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> monthId = const Value.absent(),
                Value<int> day = const Value.absent(),
                Value<String> itemKey = const Value.absent(),
                Value<int> startMs = const Value.absent(),
                Value<double> cropX = const Value.absent(),
                Value<String> origin = const Value.absent(),
                Value<bool> isAutomatic = const Value.absent(),
                Value<bool> isViewed = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SlotsCompanion(
                monthId: monthId,
                day: day,
                itemKey: itemKey,
                startMs: startMs,
                cropX: cropX,
                origin: origin,
                isAutomatic: isAutomatic,
                isViewed: isViewed,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required int monthId,
                required int day,
                required String itemKey,
                required int startMs,
                required double cropX,
                required String origin,
                Value<bool> isAutomatic = const Value.absent(),
                Value<bool> isViewed = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SlotsCompanion.insert(
                monthId: monthId,
                day: day,
                itemKey: itemKey,
                startMs: startMs,
                cropX: cropX,
                origin: origin,
                isAutomatic: isAutomatic,
                isViewed: isViewed,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SlotsTable, SlotRow>(table),
                  $$SlotsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({monthId = false}) {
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
                    if (monthId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.monthId,
                        referencedTable: $$SlotsTableReferences._monthIdTable(db),
                        referencedColumn: $$SlotsTableReferences._monthIdTable(db).id,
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

typedef $$SlotsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SlotsTable,
      SlotRow,
      $$SlotsTableFilterComposer,
      $$SlotsTableOrderingComposer,
      $$SlotsTableAnnotationComposer,
      $$SlotsTableCreateCompanionBuilder,
      $$SlotsTableUpdateCompanionBuilder,
      (SlotRow, $$SlotsTableReferences),
      SlotRow,
      PrefetchHooks Function({bool monthId})
    >;
typedef $$DismissedDaysTableCreateCompanionBuilder = DismissedDaysCompanion Function({
  required int monthId,
  required int day,
  Value<int> rowid,
});
typedef $$DismissedDaysTableUpdateCompanionBuilder = DismissedDaysCompanion Function({
  Value<int> monthId,
  Value<int> day,
  Value<int> rowid,
});

final class $$DismissedDaysTableReferences
    extends BaseReferences<_$AppDatabase, $DismissedDaysTable, DismissedDayRow> {
  $$DismissedDaysTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $MonthsTable _monthIdTable(_$AppDatabase db) =>
      db.months.createAlias('dismissed_days__month_id__months__id');

  $$MonthsTableProcessedTableManager get monthId {
    final $_column = $_itemColumn<int>('month_id')!;

    final manager = $$MonthsTableTableManager(
      $_db,
      $_db.months,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_monthIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(manager.$state.copyWith(prefetchedData: [item]));
  }
}

class $$DismissedDaysTableFilterComposer extends Composer<_$AppDatabase, $DismissedDaysTable> {
  $$DismissedDaysTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get day =>
      $composableBuilder(column: $table.day, builder: (column) => ColumnFilters(column));

  $$MonthsTableFilterComposer get monthId {
    final $$MonthsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.monthId,
      referencedTable: $db.months,
      getReferencedColumn: (t) => t.id,
      builder: (joinBuilder, {$addJoinBuilderToRootComposer, $removeJoinBuilderFromRootComposer}) =>
          $$MonthsTableFilterComposer(
            $db: $db,
            $table: $db.months,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer: $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$DismissedDaysTableOrderingComposer extends Composer<_$AppDatabase, $DismissedDaysTable> {
  $$DismissedDaysTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get day =>
      $composableBuilder(column: $table.day, builder: (column) => ColumnOrderings(column));

  $$MonthsTableOrderingComposer get monthId {
    final $$MonthsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.monthId,
      referencedTable: $db.months,
      getReferencedColumn: (t) => t.id,
      builder: (joinBuilder, {$addJoinBuilderToRootComposer, $removeJoinBuilderFromRootComposer}) =>
          $$MonthsTableOrderingComposer(
            $db: $db,
            $table: $db.months,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer: $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$DismissedDaysTableAnnotationComposer extends Composer<_$AppDatabase, $DismissedDaysTable> {
  $$DismissedDaysTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get day =>
      $composableBuilder(column: $table.day, builder: (column) => column);

  $$MonthsTableAnnotationComposer get monthId {
    final $$MonthsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.monthId,
      referencedTable: $db.months,
      getReferencedColumn: (t) => t.id,
      builder: (joinBuilder, {$addJoinBuilderToRootComposer, $removeJoinBuilderFromRootComposer}) =>
          $$MonthsTableAnnotationComposer(
            $db: $db,
            $table: $db.months,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer: $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$DismissedDaysTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $DismissedDaysTable,
          DismissedDayRow,
          $$DismissedDaysTableFilterComposer,
          $$DismissedDaysTableOrderingComposer,
          $$DismissedDaysTableAnnotationComposer,
          $$DismissedDaysTableCreateCompanionBuilder,
          $$DismissedDaysTableUpdateCompanionBuilder,
          (DismissedDayRow, $$DismissedDaysTableReferences),
          DismissedDayRow,
          PrefetchHooks Function({bool monthId})
        > {
  $$DismissedDaysTableTableManager(_$AppDatabase db, $DismissedDaysTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () => $$DismissedDaysTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$DismissedDaysTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$DismissedDaysTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> monthId = const Value.absent(),
            Value<int> day = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) => DismissedDaysCompanion(monthId: monthId, day: day, rowid: rowid),
          createCompanionCallback: ({
            required int monthId,
            required int day,
            Value<int> rowid = const Value.absent(),
          }) => DismissedDaysCompanion.insert(monthId: monthId, day: day, rowid: rowid),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$DismissedDaysTable, DismissedDayRow>(table),
                  $$DismissedDaysTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({monthId = false}) {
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
                    if (monthId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.monthId,
                        referencedTable: $$DismissedDaysTableReferences._monthIdTable(db),
                        referencedColumn: $$DismissedDaysTableReferences._monthIdTable(db).id,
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

typedef $$DismissedDaysTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $DismissedDaysTable,
      DismissedDayRow,
      $$DismissedDaysTableFilterComposer,
      $$DismissedDaysTableOrderingComposer,
      $$DismissedDaysTableAnnotationComposer,
      $$DismissedDaysTableCreateCompanionBuilder,
      $$DismissedDaysTableUpdateCompanionBuilder,
      (DismissedDayRow, $$DismissedDaysTableReferences),
      DismissedDayRow,
      PrefetchHooks Function({bool monthId})
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$ChildrenTableTableManager get children => $$ChildrenTableTableManager(_db, _db.children);
  $$MonthsTableTableManager get months => $$MonthsTableTableManager(_db, _db.months);
  $$MonthItemsTableTableManager get monthItems =>
      $$MonthItemsTableTableManager(_db, _db.monthItems);
  $$SlotsTableTableManager get slots => $$SlotsTableTableManager(_db, _db.slots);
  $$DismissedDaysTableTableManager get dismissedDays =>
      $$DismissedDaysTableTableManager(_db, _db.dismissedDays);
}
