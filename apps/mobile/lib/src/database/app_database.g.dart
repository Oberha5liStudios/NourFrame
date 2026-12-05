// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database.dart';

// ignore_for_file: type=lint
class $LocalPlannedMealsTable extends LocalPlannedMeals
    with TableInfo<$LocalPlannedMealsTable, LocalPlannedMeal> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocalPlannedMealsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _mealPlanIdMeta = const VerificationMeta(
    'mealPlanId',
  );
  @override
  late final GeneratedColumn<String> mealPlanId = GeneratedColumn<String>(
    'meal_plan_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _scheduledAtMeta = const VerificationMeta(
    'scheduledAt',
  );
  @override
  late final GeneratedColumn<DateTime> scheduledAt = GeneratedColumn<DateTime>(
    'scheduled_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _timeZoneMeta = const VerificationMeta(
    'timeZone',
  );
  @override
  late final GeneratedColumn<String> timeZone = GeneratedColumn<String>(
    'time_zone',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _categoryMeta = const VerificationMeta(
    'category',
  );
  @override
  late final GeneratedColumn<String> category = GeneratedColumn<String>(
    'category',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    additionalChecks: GeneratedColumn.checkTextLength(
      minTextLength: 1,
      maxTextLength: 180,
    ),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _portionDescriptionMeta =
      const VerificationMeta('portionDescription');
  @override
  late final GeneratedColumn<String> portionDescription =
      GeneratedColumn<String>(
        'portion_description',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      );
  static const VerificationMeta _nutrientsJsonMeta = const VerificationMeta(
    'nutrientsJson',
  );
  @override
  late final GeneratedColumn<String> nutrientsJson = GeneratedColumn<String>(
    'nutrients_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _detailsJsonMeta = const VerificationMeta(
    'detailsJson',
  );
  @override
  late final GeneratedColumn<String> detailsJson = GeneratedColumn<String>(
    'details_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('{}'),
  );
  static const VerificationMeta _publishedMeta = const VerificationMeta(
    'published',
  );
  @override
  late final GeneratedColumn<bool> published = GeneratedColumn<bool>(
    'published',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("published" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('planned'),
  );
  static const VerificationMeta _revisionMeta = const VerificationMeta(
    'revision',
  );
  @override
  late final GeneratedColumn<int> revision = GeneratedColumn<int>(
    'revision',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    mealPlanId,
    scheduledAt,
    timeZone,
    category,
    name,
    portionDescription,
    nutrientsJson,
    detailsJson,
    published,
    status,
    revision,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_planned_meals';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalPlannedMeal> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('meal_plan_id')) {
      context.handle(
        _mealPlanIdMeta,
        mealPlanId.isAcceptableOrUnknown(
          data['meal_plan_id']!,
          _mealPlanIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_mealPlanIdMeta);
    }
    if (data.containsKey('scheduled_at')) {
      context.handle(
        _scheduledAtMeta,
        scheduledAt.isAcceptableOrUnknown(
          data['scheduled_at']!,
          _scheduledAtMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_scheduledAtMeta);
    }
    if (data.containsKey('time_zone')) {
      context.handle(
        _timeZoneMeta,
        timeZone.isAcceptableOrUnknown(data['time_zone']!, _timeZoneMeta),
      );
    } else if (isInserting) {
      context.missing(_timeZoneMeta);
    }
    if (data.containsKey('category')) {
      context.handle(
        _categoryMeta,
        category.isAcceptableOrUnknown(data['category']!, _categoryMeta),
      );
    } else if (isInserting) {
      context.missing(_categoryMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('portion_description')) {
      context.handle(
        _portionDescriptionMeta,
        portionDescription.isAcceptableOrUnknown(
          data['portion_description']!,
          _portionDescriptionMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_portionDescriptionMeta);
    }
    if (data.containsKey('nutrients_json')) {
      context.handle(
        _nutrientsJsonMeta,
        nutrientsJson.isAcceptableOrUnknown(
          data['nutrients_json']!,
          _nutrientsJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_nutrientsJsonMeta);
    }
    if (data.containsKey('details_json')) {
      context.handle(
        _detailsJsonMeta,
        detailsJson.isAcceptableOrUnknown(
          data['details_json']!,
          _detailsJsonMeta,
        ),
      );
    }
    if (data.containsKey('published')) {
      context.handle(
        _publishedMeta,
        published.isAcceptableOrUnknown(data['published']!, _publishedMeta),
      );
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    }
    if (data.containsKey('revision')) {
      context.handle(
        _revisionMeta,
        revision.isAcceptableOrUnknown(data['revision']!, _revisionMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  LocalPlannedMeal map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalPlannedMeal(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      mealPlanId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}meal_plan_id'],
      )!,
      scheduledAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}scheduled_at'],
      )!,
      timeZone: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}time_zone'],
      )!,
      category: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}category'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      portionDescription: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}portion_description'],
      )!,
      nutrientsJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}nutrients_json'],
      )!,
      detailsJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}details_json'],
      )!,
      published: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}published'],
      )!,
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      revision: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}revision'],
      )!,
    );
  }

  @override
  $LocalPlannedMealsTable createAlias(String alias) {
    return $LocalPlannedMealsTable(attachedDatabase, alias);
  }
}

class LocalPlannedMeal extends DataClass
    implements Insertable<LocalPlannedMeal> {
  final String id;
  final String mealPlanId;
  final DateTime scheduledAt;
  final String timeZone;
  final String category;
  final String name;
  final String portionDescription;
  final String nutrientsJson;
  final String detailsJson;
  final bool published;
  final String status;
  final int revision;
  const LocalPlannedMeal({
    required this.id,
    required this.mealPlanId,
    required this.scheduledAt,
    required this.timeZone,
    required this.category,
    required this.name,
    required this.portionDescription,
    required this.nutrientsJson,
    required this.detailsJson,
    required this.published,
    required this.status,
    required this.revision,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['meal_plan_id'] = Variable<String>(mealPlanId);
    map['scheduled_at'] = Variable<DateTime>(scheduledAt);
    map['time_zone'] = Variable<String>(timeZone);
    map['category'] = Variable<String>(category);
    map['name'] = Variable<String>(name);
    map['portion_description'] = Variable<String>(portionDescription);
    map['nutrients_json'] = Variable<String>(nutrientsJson);
    map['details_json'] = Variable<String>(detailsJson);
    map['published'] = Variable<bool>(published);
    map['status'] = Variable<String>(status);
    map['revision'] = Variable<int>(revision);
    return map;
  }

  LocalPlannedMealsCompanion toCompanion(bool nullToAbsent) {
    return LocalPlannedMealsCompanion(
      id: Value(id),
      mealPlanId: Value(mealPlanId),
      scheduledAt: Value(scheduledAt),
      timeZone: Value(timeZone),
      category: Value(category),
      name: Value(name),
      portionDescription: Value(portionDescription),
      nutrientsJson: Value(nutrientsJson),
      detailsJson: Value(detailsJson),
      published: Value(published),
      status: Value(status),
      revision: Value(revision),
    );
  }

  factory LocalPlannedMeal.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalPlannedMeal(
      id: serializer.fromJson<String>(json['id']),
      mealPlanId: serializer.fromJson<String>(json['mealPlanId']),
      scheduledAt: serializer.fromJson<DateTime>(json['scheduledAt']),
      timeZone: serializer.fromJson<String>(json['timeZone']),
      category: serializer.fromJson<String>(json['category']),
      name: serializer.fromJson<String>(json['name']),
      portionDescription: serializer.fromJson<String>(
        json['portionDescription'],
      ),
      nutrientsJson: serializer.fromJson<String>(json['nutrientsJson']),
      detailsJson: serializer.fromJson<String>(json['detailsJson']),
      published: serializer.fromJson<bool>(json['published']),
      status: serializer.fromJson<String>(json['status']),
      revision: serializer.fromJson<int>(json['revision']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'mealPlanId': serializer.toJson<String>(mealPlanId),
      'scheduledAt': serializer.toJson<DateTime>(scheduledAt),
      'timeZone': serializer.toJson<String>(timeZone),
      'category': serializer.toJson<String>(category),
      'name': serializer.toJson<String>(name),
      'portionDescription': serializer.toJson<String>(portionDescription),
      'nutrientsJson': serializer.toJson<String>(nutrientsJson),
      'detailsJson': serializer.toJson<String>(detailsJson),
      'published': serializer.toJson<bool>(published),
      'status': serializer.toJson<String>(status),
      'revision': serializer.toJson<int>(revision),
    };
  }

  LocalPlannedMeal copyWith({
    String? id,
    String? mealPlanId,
    DateTime? scheduledAt,
    String? timeZone,
    String? category,
    String? name,
    String? portionDescription,
    String? nutrientsJson,
    String? detailsJson,
    bool? published,
    String? status,
    int? revision,
  }) => LocalPlannedMeal(
    id: id ?? this.id,
    mealPlanId: mealPlanId ?? this.mealPlanId,
    scheduledAt: scheduledAt ?? this.scheduledAt,
    timeZone: timeZone ?? this.timeZone,
    category: category ?? this.category,
    name: name ?? this.name,
    portionDescription: portionDescription ?? this.portionDescription,
    nutrientsJson: nutrientsJson ?? this.nutrientsJson,
    detailsJson: detailsJson ?? this.detailsJson,
    published: published ?? this.published,
    status: status ?? this.status,
    revision: revision ?? this.revision,
  );
  LocalPlannedMeal copyWithCompanion(LocalPlannedMealsCompanion data) {
    return LocalPlannedMeal(
      id: data.id.present ? data.id.value : this.id,
      mealPlanId: data.mealPlanId.present
          ? data.mealPlanId.value
          : this.mealPlanId,
      scheduledAt: data.scheduledAt.present
          ? data.scheduledAt.value
          : this.scheduledAt,
      timeZone: data.timeZone.present ? data.timeZone.value : this.timeZone,
      category: data.category.present ? data.category.value : this.category,
      name: data.name.present ? data.name.value : this.name,
      portionDescription: data.portionDescription.present
          ? data.portionDescription.value
          : this.portionDescription,
      nutrientsJson: data.nutrientsJson.present
          ? data.nutrientsJson.value
          : this.nutrientsJson,
      detailsJson: data.detailsJson.present
          ? data.detailsJson.value
          : this.detailsJson,
      published: data.published.present ? data.published.value : this.published,
      status: data.status.present ? data.status.value : this.status,
      revision: data.revision.present ? data.revision.value : this.revision,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalPlannedMeal(')
          ..write('id: $id, ')
          ..write('mealPlanId: $mealPlanId, ')
          ..write('scheduledAt: $scheduledAt, ')
          ..write('timeZone: $timeZone, ')
          ..write('category: $category, ')
          ..write('name: $name, ')
          ..write('portionDescription: $portionDescription, ')
          ..write('nutrientsJson: $nutrientsJson, ')
          ..write('detailsJson: $detailsJson, ')
          ..write('published: $published, ')
          ..write('status: $status, ')
          ..write('revision: $revision')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    mealPlanId,
    scheduledAt,
    timeZone,
    category,
    name,
    portionDescription,
    nutrientsJson,
    detailsJson,
    published,
    status,
    revision,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalPlannedMeal &&
          other.id == this.id &&
          other.mealPlanId == this.mealPlanId &&
          other.scheduledAt == this.scheduledAt &&
          other.timeZone == this.timeZone &&
          other.category == this.category &&
          other.name == this.name &&
          other.portionDescription == this.portionDescription &&
          other.nutrientsJson == this.nutrientsJson &&
          other.detailsJson == this.detailsJson &&
          other.published == this.published &&
          other.status == this.status &&
          other.revision == this.revision);
}

class LocalPlannedMealsCompanion extends UpdateCompanion<LocalPlannedMeal> {
  final Value<String> id;
  final Value<String> mealPlanId;
  final Value<DateTime> scheduledAt;
  final Value<String> timeZone;
  final Value<String> category;
  final Value<String> name;
  final Value<String> portionDescription;
  final Value<String> nutrientsJson;
  final Value<String> detailsJson;
  final Value<bool> published;
  final Value<String> status;
  final Value<int> revision;
  final Value<int> rowid;
  const LocalPlannedMealsCompanion({
    this.id = const Value.absent(),
    this.mealPlanId = const Value.absent(),
    this.scheduledAt = const Value.absent(),
    this.timeZone = const Value.absent(),
    this.category = const Value.absent(),
    this.name = const Value.absent(),
    this.portionDescription = const Value.absent(),
    this.nutrientsJson = const Value.absent(),
    this.detailsJson = const Value.absent(),
    this.published = const Value.absent(),
    this.status = const Value.absent(),
    this.revision = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalPlannedMealsCompanion.insert({
    required String id,
    required String mealPlanId,
    required DateTime scheduledAt,
    required String timeZone,
    required String category,
    required String name,
    required String portionDescription,
    required String nutrientsJson,
    this.detailsJson = const Value.absent(),
    this.published = const Value.absent(),
    this.status = const Value.absent(),
    this.revision = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       mealPlanId = Value(mealPlanId),
       scheduledAt = Value(scheduledAt),
       timeZone = Value(timeZone),
       category = Value(category),
       name = Value(name),
       portionDescription = Value(portionDescription),
       nutrientsJson = Value(nutrientsJson);
  static Insertable<LocalPlannedMeal> custom({
    Expression<String>? id,
    Expression<String>? mealPlanId,
    Expression<DateTime>? scheduledAt,
    Expression<String>? timeZone,
    Expression<String>? category,
    Expression<String>? name,
    Expression<String>? portionDescription,
    Expression<String>? nutrientsJson,
    Expression<String>? detailsJson,
    Expression<bool>? published,
    Expression<String>? status,
    Expression<int>? revision,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (mealPlanId != null) 'meal_plan_id': mealPlanId,
      if (scheduledAt != null) 'scheduled_at': scheduledAt,
      if (timeZone != null) 'time_zone': timeZone,
      if (category != null) 'category': category,
      if (name != null) 'name': name,
      if (portionDescription != null) 'portion_description': portionDescription,
      if (nutrientsJson != null) 'nutrients_json': nutrientsJson,
      if (detailsJson != null) 'details_json': detailsJson,
      if (published != null) 'published': published,
      if (status != null) 'status': status,
      if (revision != null) 'revision': revision,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalPlannedMealsCompanion copyWith({
    Value<String>? id,
    Value<String>? mealPlanId,
    Value<DateTime>? scheduledAt,
    Value<String>? timeZone,
    Value<String>? category,
    Value<String>? name,
    Value<String>? portionDescription,
    Value<String>? nutrientsJson,
    Value<String>? detailsJson,
    Value<bool>? published,
    Value<String>? status,
    Value<int>? revision,
    Value<int>? rowid,
  }) {
    return LocalPlannedMealsCompanion(
      id: id ?? this.id,
      mealPlanId: mealPlanId ?? this.mealPlanId,
      scheduledAt: scheduledAt ?? this.scheduledAt,
      timeZone: timeZone ?? this.timeZone,
      category: category ?? this.category,
      name: name ?? this.name,
      portionDescription: portionDescription ?? this.portionDescription,
      nutrientsJson: nutrientsJson ?? this.nutrientsJson,
      detailsJson: detailsJson ?? this.detailsJson,
      published: published ?? this.published,
      status: status ?? this.status,
      revision: revision ?? this.revision,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (mealPlanId.present) {
      map['meal_plan_id'] = Variable<String>(mealPlanId.value);
    }
    if (scheduledAt.present) {
      map['scheduled_at'] = Variable<DateTime>(scheduledAt.value);
    }
    if (timeZone.present) {
      map['time_zone'] = Variable<String>(timeZone.value);
    }
    if (category.present) {
      map['category'] = Variable<String>(category.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (portionDescription.present) {
      map['portion_description'] = Variable<String>(portionDescription.value);
    }
    if (nutrientsJson.present) {
      map['nutrients_json'] = Variable<String>(nutrientsJson.value);
    }
    if (detailsJson.present) {
      map['details_json'] = Variable<String>(detailsJson.value);
    }
    if (published.present) {
      map['published'] = Variable<bool>(published.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (revision.present) {
      map['revision'] = Variable<int>(revision.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LocalPlannedMealsCompanion(')
          ..write('id: $id, ')
          ..write('mealPlanId: $mealPlanId, ')
          ..write('scheduledAt: $scheduledAt, ')
          ..write('timeZone: $timeZone, ')
          ..write('category: $category, ')
          ..write('name: $name, ')
          ..write('portionDescription: $portionDescription, ')
          ..write('nutrientsJson: $nutrientsJson, ')
          ..write('detailsJson: $detailsJson, ')
          ..write('published: $published, ')
          ..write('status: $status, ')
          ..write('revision: $revision, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PlannerDocumentsTable extends PlannerDocuments
    with TableInfo<$PlannerDocumentsTable, PlannerDocument> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PlannerDocumentsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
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
  static const VerificationMeta _weekMeta = const VerificationMeta('week');
  @override
  late final GeneratedColumn<String> week = GeneratedColumn<String>(
    'week',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _documentMeta = const VerificationMeta(
    'document',
  );
  @override
  late final GeneratedColumn<String> document = GeneratedColumn<String>(
    'document',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [id, kind, week, document];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'planner_documents';
  @override
  VerificationContext validateIntegrity(
    Insertable<PlannerDocument> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('week')) {
      context.handle(
        _weekMeta,
        week.isAcceptableOrUnknown(data['week']!, _weekMeta),
      );
    } else if (isInserting) {
      context.missing(_weekMeta);
    }
    if (data.containsKey('document')) {
      context.handle(
        _documentMeta,
        document.isAcceptableOrUnknown(data['document']!, _documentMeta),
      );
    } else if (isInserting) {
      context.missing(_documentMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  PlannerDocument map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PlannerDocument(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      week: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}week'],
      )!,
      document: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}document'],
      )!,
    );
  }

  @override
  $PlannerDocumentsTable createAlias(String alias) {
    return $PlannerDocumentsTable(attachedDatabase, alias);
  }
}

class PlannerDocument extends DataClass implements Insertable<PlannerDocument> {
  final String id;
  final String kind;
  final String week;
  final String document;
  const PlannerDocument({
    required this.id,
    required this.kind,
    required this.week,
    required this.document,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['kind'] = Variable<String>(kind);
    map['week'] = Variable<String>(week);
    map['document'] = Variable<String>(document);
    return map;
  }

  PlannerDocumentsCompanion toCompanion(bool nullToAbsent) {
    return PlannerDocumentsCompanion(
      id: Value(id),
      kind: Value(kind),
      week: Value(week),
      document: Value(document),
    );
  }

  factory PlannerDocument.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PlannerDocument(
      id: serializer.fromJson<String>(json['id']),
      kind: serializer.fromJson<String>(json['kind']),
      week: serializer.fromJson<String>(json['week']),
      document: serializer.fromJson<String>(json['document']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'kind': serializer.toJson<String>(kind),
      'week': serializer.toJson<String>(week),
      'document': serializer.toJson<String>(document),
    };
  }

  PlannerDocument copyWith({
    String? id,
    String? kind,
    String? week,
    String? document,
  }) => PlannerDocument(
    id: id ?? this.id,
    kind: kind ?? this.kind,
    week: week ?? this.week,
    document: document ?? this.document,
  );
  PlannerDocument copyWithCompanion(PlannerDocumentsCompanion data) {
    return PlannerDocument(
      id: data.id.present ? data.id.value : this.id,
      kind: data.kind.present ? data.kind.value : this.kind,
      week: data.week.present ? data.week.value : this.week,
      document: data.document.present ? data.document.value : this.document,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PlannerDocument(')
          ..write('id: $id, ')
          ..write('kind: $kind, ')
          ..write('week: $week, ')
          ..write('document: $document')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, kind, week, document);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PlannerDocument &&
          other.id == this.id &&
          other.kind == this.kind &&
          other.week == this.week &&
          other.document == this.document);
}

class PlannerDocumentsCompanion extends UpdateCompanion<PlannerDocument> {
  final Value<String> id;
  final Value<String> kind;
  final Value<String> week;
  final Value<String> document;
  final Value<int> rowid;
  const PlannerDocumentsCompanion({
    this.id = const Value.absent(),
    this.kind = const Value.absent(),
    this.week = const Value.absent(),
    this.document = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PlannerDocumentsCompanion.insert({
    required String id,
    required String kind,
    required String week,
    required String document,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       kind = Value(kind),
       week = Value(week),
       document = Value(document);
  static Insertable<PlannerDocument> custom({
    Expression<String>? id,
    Expression<String>? kind,
    Expression<String>? week,
    Expression<String>? document,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (kind != null) 'kind': kind,
      if (week != null) 'week': week,
      if (document != null) 'document': document,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PlannerDocumentsCompanion copyWith({
    Value<String>? id,
    Value<String>? kind,
    Value<String>? week,
    Value<String>? document,
    Value<int>? rowid,
  }) {
    return PlannerDocumentsCompanion(
      id: id ?? this.id,
      kind: kind ?? this.kind,
      week: week ?? this.week,
      document: document ?? this.document,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (week.present) {
      map['week'] = Variable<String>(week.value);
    }
    if (document.present) {
      map['document'] = Variable<String>(document.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PlannerDocumentsCompanion(')
          ..write('id: $id, ')
          ..write('kind: $kind, ')
          ..write('week: $week, ')
          ..write('document: $document, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LocalFoodLogsTable extends LocalFoodLogs
    with TableInfo<$LocalFoodLogsTable, LocalFoodLog> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocalFoodLogsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _sourceJsonMeta = const VerificationMeta(
    'sourceJson',
  );
  @override
  late final GeneratedColumn<String> sourceJson = GeneratedColumn<String>(
    'source_json',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _plannedMealIdMeta = const VerificationMeta(
    'plannedMealId',
  );
  @override
  late final GeneratedColumn<String> plannedMealId = GeneratedColumn<String>(
    'planned_meal_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _consumedAtMeta = const VerificationMeta(
    'consumedAt',
  );
  @override
  late final GeneratedColumn<DateTime> consumedAt = GeneratedColumn<DateTime>(
    'consumed_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameSnapshotMeta = const VerificationMeta(
    'nameSnapshot',
  );
  @override
  late final GeneratedColumn<String> nameSnapshot = GeneratedColumn<String>(
    'name_snapshot',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _portionSnapshotMeta = const VerificationMeta(
    'portionSnapshot',
  );
  @override
  late final GeneratedColumn<String> portionSnapshot = GeneratedColumn<String>(
    'portion_snapshot',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nutrientsSnapshotJsonMeta =
      const VerificationMeta('nutrientsSnapshotJson');
  @override
  late final GeneratedColumn<String> nutrientsSnapshotJson =
      GeneratedColumn<String>(
        'nutrients_snapshot_json',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      );
  static const VerificationMeta _servingsMeta = const VerificationMeta(
    'servings',
  );
  @override
  late final GeneratedColumn<double> servings = GeneratedColumn<double>(
    'servings',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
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
    sourceJson,
    id,
    plannedMealId,
    consumedAt,
    nameSnapshot,
    portionSnapshot,
    nutrientsSnapshotJson,
    servings,
    note,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_food_logs';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalFoodLog> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('source_json')) {
      context.handle(
        _sourceJsonMeta,
        sourceJson.isAcceptableOrUnknown(data['source_json']!, _sourceJsonMeta),
      );
    }
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('planned_meal_id')) {
      context.handle(
        _plannedMealIdMeta,
        plannedMealId.isAcceptableOrUnknown(
          data['planned_meal_id']!,
          _plannedMealIdMeta,
        ),
      );
    }
    if (data.containsKey('consumed_at')) {
      context.handle(
        _consumedAtMeta,
        consumedAt.isAcceptableOrUnknown(data['consumed_at']!, _consumedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_consumedAtMeta);
    }
    if (data.containsKey('name_snapshot')) {
      context.handle(
        _nameSnapshotMeta,
        nameSnapshot.isAcceptableOrUnknown(
          data['name_snapshot']!,
          _nameSnapshotMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_nameSnapshotMeta);
    }
    if (data.containsKey('portion_snapshot')) {
      context.handle(
        _portionSnapshotMeta,
        portionSnapshot.isAcceptableOrUnknown(
          data['portion_snapshot']!,
          _portionSnapshotMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_portionSnapshotMeta);
    }
    if (data.containsKey('nutrients_snapshot_json')) {
      context.handle(
        _nutrientsSnapshotJsonMeta,
        nutrientsSnapshotJson.isAcceptableOrUnknown(
          data['nutrients_snapshot_json']!,
          _nutrientsSnapshotJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_nutrientsSnapshotJsonMeta);
    }
    if (data.containsKey('servings')) {
      context.handle(
        _servingsMeta,
        servings.isAcceptableOrUnknown(data['servings']!, _servingsMeta),
      );
    } else if (isInserting) {
      context.missing(_servingsMeta);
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
  LocalFoodLog map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalFoodLog(
      sourceJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_json'],
      ),
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      plannedMealId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}planned_meal_id'],
      ),
      consumedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}consumed_at'],
      )!,
      nameSnapshot: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name_snapshot'],
      )!,
      portionSnapshot: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}portion_snapshot'],
      )!,
      nutrientsSnapshotJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}nutrients_snapshot_json'],
      )!,
      servings: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}servings'],
      )!,
      note: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}note'],
      ),
    );
  }

  @override
  $LocalFoodLogsTable createAlias(String alias) {
    return $LocalFoodLogsTable(attachedDatabase, alias);
  }
}

class LocalFoodLog extends DataClass implements Insertable<LocalFoodLog> {
  final String? sourceJson;
  final String id;
  final String? plannedMealId;
  final DateTime consumedAt;
  final String nameSnapshot;
  final String portionSnapshot;
  final String nutrientsSnapshotJson;
  final double servings;
  final String? note;
  const LocalFoodLog({
    this.sourceJson,
    required this.id,
    this.plannedMealId,
    required this.consumedAt,
    required this.nameSnapshot,
    required this.portionSnapshot,
    required this.nutrientsSnapshotJson,
    required this.servings,
    this.note,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (!nullToAbsent || sourceJson != null) {
      map['source_json'] = Variable<String>(sourceJson);
    }
    map['id'] = Variable<String>(id);
    if (!nullToAbsent || plannedMealId != null) {
      map['planned_meal_id'] = Variable<String>(plannedMealId);
    }
    map['consumed_at'] = Variable<DateTime>(consumedAt);
    map['name_snapshot'] = Variable<String>(nameSnapshot);
    map['portion_snapshot'] = Variable<String>(portionSnapshot);
    map['nutrients_snapshot_json'] = Variable<String>(nutrientsSnapshotJson);
    map['servings'] = Variable<double>(servings);
    if (!nullToAbsent || note != null) {
      map['note'] = Variable<String>(note);
    }
    return map;
  }

  LocalFoodLogsCompanion toCompanion(bool nullToAbsent) {
    return LocalFoodLogsCompanion(
      sourceJson: sourceJson == null && nullToAbsent
          ? const Value.absent()
          : Value(sourceJson),
      id: Value(id),
      plannedMealId: plannedMealId == null && nullToAbsent
          ? const Value.absent()
          : Value(plannedMealId),
      consumedAt: Value(consumedAt),
      nameSnapshot: Value(nameSnapshot),
      portionSnapshot: Value(portionSnapshot),
      nutrientsSnapshotJson: Value(nutrientsSnapshotJson),
      servings: Value(servings),
      note: note == null && nullToAbsent ? const Value.absent() : Value(note),
    );
  }

  factory LocalFoodLog.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalFoodLog(
      sourceJson: serializer.fromJson<String?>(json['sourceJson']),
      id: serializer.fromJson<String>(json['id']),
      plannedMealId: serializer.fromJson<String?>(json['plannedMealId']),
      consumedAt: serializer.fromJson<DateTime>(json['consumedAt']),
      nameSnapshot: serializer.fromJson<String>(json['nameSnapshot']),
      portionSnapshot: serializer.fromJson<String>(json['portionSnapshot']),
      nutrientsSnapshotJson: serializer.fromJson<String>(
        json['nutrientsSnapshotJson'],
      ),
      servings: serializer.fromJson<double>(json['servings']),
      note: serializer.fromJson<String?>(json['note']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'sourceJson': serializer.toJson<String?>(sourceJson),
      'id': serializer.toJson<String>(id),
      'plannedMealId': serializer.toJson<String?>(plannedMealId),
      'consumedAt': serializer.toJson<DateTime>(consumedAt),
      'nameSnapshot': serializer.toJson<String>(nameSnapshot),
      'portionSnapshot': serializer.toJson<String>(portionSnapshot),
      'nutrientsSnapshotJson': serializer.toJson<String>(nutrientsSnapshotJson),
      'servings': serializer.toJson<double>(servings),
      'note': serializer.toJson<String?>(note),
    };
  }

  LocalFoodLog copyWith({
    Value<String?> sourceJson = const Value.absent(),
    String? id,
    Value<String?> plannedMealId = const Value.absent(),
    DateTime? consumedAt,
    String? nameSnapshot,
    String? portionSnapshot,
    String? nutrientsSnapshotJson,
    double? servings,
    Value<String?> note = const Value.absent(),
  }) => LocalFoodLog(
    sourceJson: sourceJson.present ? sourceJson.value : this.sourceJson,
    id: id ?? this.id,
    plannedMealId: plannedMealId.present
        ? plannedMealId.value
        : this.plannedMealId,
    consumedAt: consumedAt ?? this.consumedAt,
    nameSnapshot: nameSnapshot ?? this.nameSnapshot,
    portionSnapshot: portionSnapshot ?? this.portionSnapshot,
    nutrientsSnapshotJson: nutrientsSnapshotJson ?? this.nutrientsSnapshotJson,
    servings: servings ?? this.servings,
    note: note.present ? note.value : this.note,
  );
  LocalFoodLog copyWithCompanion(LocalFoodLogsCompanion data) {
    return LocalFoodLog(
      sourceJson: data.sourceJson.present
          ? data.sourceJson.value
          : this.sourceJson,
      id: data.id.present ? data.id.value : this.id,
      plannedMealId: data.plannedMealId.present
          ? data.plannedMealId.value
          : this.plannedMealId,
      consumedAt: data.consumedAt.present
          ? data.consumedAt.value
          : this.consumedAt,
      nameSnapshot: data.nameSnapshot.present
          ? data.nameSnapshot.value
          : this.nameSnapshot,
      portionSnapshot: data.portionSnapshot.present
          ? data.portionSnapshot.value
          : this.portionSnapshot,
      nutrientsSnapshotJson: data.nutrientsSnapshotJson.present
          ? data.nutrientsSnapshotJson.value
          : this.nutrientsSnapshotJson,
      servings: data.servings.present ? data.servings.value : this.servings,
      note: data.note.present ? data.note.value : this.note,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalFoodLog(')
          ..write('sourceJson: $sourceJson, ')
          ..write('id: $id, ')
          ..write('plannedMealId: $plannedMealId, ')
          ..write('consumedAt: $consumedAt, ')
          ..write('nameSnapshot: $nameSnapshot, ')
          ..write('portionSnapshot: $portionSnapshot, ')
          ..write('nutrientsSnapshotJson: $nutrientsSnapshotJson, ')
          ..write('servings: $servings, ')
          ..write('note: $note')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    sourceJson,
    id,
    plannedMealId,
    consumedAt,
    nameSnapshot,
    portionSnapshot,
    nutrientsSnapshotJson,
    servings,
    note,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalFoodLog &&
          other.sourceJson == this.sourceJson &&
          other.id == this.id &&
          other.plannedMealId == this.plannedMealId &&
          other.consumedAt == this.consumedAt &&
          other.nameSnapshot == this.nameSnapshot &&
          other.portionSnapshot == this.portionSnapshot &&
          other.nutrientsSnapshotJson == this.nutrientsSnapshotJson &&
          other.servings == this.servings &&
          other.note == this.note);
}

class LocalFoodLogsCompanion extends UpdateCompanion<LocalFoodLog> {
  final Value<String?> sourceJson;
  final Value<String> id;
  final Value<String?> plannedMealId;
  final Value<DateTime> consumedAt;
  final Value<String> nameSnapshot;
  final Value<String> portionSnapshot;
  final Value<String> nutrientsSnapshotJson;
  final Value<double> servings;
  final Value<String?> note;
  final Value<int> rowid;
  const LocalFoodLogsCompanion({
    this.sourceJson = const Value.absent(),
    this.id = const Value.absent(),
    this.plannedMealId = const Value.absent(),
    this.consumedAt = const Value.absent(),
    this.nameSnapshot = const Value.absent(),
    this.portionSnapshot = const Value.absent(),
    this.nutrientsSnapshotJson = const Value.absent(),
    this.servings = const Value.absent(),
    this.note = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalFoodLogsCompanion.insert({
    this.sourceJson = const Value.absent(),
    required String id,
    this.plannedMealId = const Value.absent(),
    required DateTime consumedAt,
    required String nameSnapshot,
    required String portionSnapshot,
    required String nutrientsSnapshotJson,
    required double servings,
    this.note = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       consumedAt = Value(consumedAt),
       nameSnapshot = Value(nameSnapshot),
       portionSnapshot = Value(portionSnapshot),
       nutrientsSnapshotJson = Value(nutrientsSnapshotJson),
       servings = Value(servings);
  static Insertable<LocalFoodLog> custom({
    Expression<String>? sourceJson,
    Expression<String>? id,
    Expression<String>? plannedMealId,
    Expression<DateTime>? consumedAt,
    Expression<String>? nameSnapshot,
    Expression<String>? portionSnapshot,
    Expression<String>? nutrientsSnapshotJson,
    Expression<double>? servings,
    Expression<String>? note,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (sourceJson != null) 'source_json': sourceJson,
      if (id != null) 'id': id,
      if (plannedMealId != null) 'planned_meal_id': plannedMealId,
      if (consumedAt != null) 'consumed_at': consumedAt,
      if (nameSnapshot != null) 'name_snapshot': nameSnapshot,
      if (portionSnapshot != null) 'portion_snapshot': portionSnapshot,
      if (nutrientsSnapshotJson != null)
        'nutrients_snapshot_json': nutrientsSnapshotJson,
      if (servings != null) 'servings': servings,
      if (note != null) 'note': note,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalFoodLogsCompanion copyWith({
    Value<String?>? sourceJson,
    Value<String>? id,
    Value<String?>? plannedMealId,
    Value<DateTime>? consumedAt,
    Value<String>? nameSnapshot,
    Value<String>? portionSnapshot,
    Value<String>? nutrientsSnapshotJson,
    Value<double>? servings,
    Value<String?>? note,
    Value<int>? rowid,
  }) {
    return LocalFoodLogsCompanion(
      sourceJson: sourceJson ?? this.sourceJson,
      id: id ?? this.id,
      plannedMealId: plannedMealId ?? this.plannedMealId,
      consumedAt: consumedAt ?? this.consumedAt,
      nameSnapshot: nameSnapshot ?? this.nameSnapshot,
      portionSnapshot: portionSnapshot ?? this.portionSnapshot,
      nutrientsSnapshotJson:
          nutrientsSnapshotJson ?? this.nutrientsSnapshotJson,
      servings: servings ?? this.servings,
      note: note ?? this.note,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (sourceJson.present) {
      map['source_json'] = Variable<String>(sourceJson.value);
    }
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (plannedMealId.present) {
      map['planned_meal_id'] = Variable<String>(plannedMealId.value);
    }
    if (consumedAt.present) {
      map['consumed_at'] = Variable<DateTime>(consumedAt.value);
    }
    if (nameSnapshot.present) {
      map['name_snapshot'] = Variable<String>(nameSnapshot.value);
    }
    if (portionSnapshot.present) {
      map['portion_snapshot'] = Variable<String>(portionSnapshot.value);
    }
    if (nutrientsSnapshotJson.present) {
      map['nutrients_snapshot_json'] = Variable<String>(
        nutrientsSnapshotJson.value,
      );
    }
    if (servings.present) {
      map['servings'] = Variable<double>(servings.value);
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
    return (StringBuffer('LocalFoodLogsCompanion(')
          ..write('sourceJson: $sourceJson, ')
          ..write('id: $id, ')
          ..write('plannedMealId: $plannedMealId, ')
          ..write('consumedAt: $consumedAt, ')
          ..write('nameSnapshot: $nameSnapshot, ')
          ..write('portionSnapshot: $portionSnapshot, ')
          ..write('nutrientsSnapshotJson: $nutrientsSnapshotJson, ')
          ..write('servings: $servings, ')
          ..write('note: $note, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SyncOutboxTable extends SyncOutbox
    with TableInfo<$SyncOutboxTable, SyncOutboxData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SyncOutboxTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _operationMeta = const VerificationMeta(
    'operation',
  );
  @override
  late final GeneratedColumn<String> operation = GeneratedColumn<String>(
    'operation',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _payloadJsonMeta = const VerificationMeta(
    'payloadJson',
  );
  @override
  late final GeneratedColumn<String> payloadJson = GeneratedColumn<String>(
    'payload_json',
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
    requiredDuringInsert: false,
    defaultValue: currentDateAndTime,
  );
  static const VerificationMeta _attemptsMeta = const VerificationMeta(
    'attempts',
  );
  @override
  late final GeneratedColumn<int> attempts = GeneratedColumn<int>(
    'attempts',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    operation,
    payloadJson,
    createdAt,
    attempts,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'sync_outbox';
  @override
  VerificationContext validateIntegrity(
    Insertable<SyncOutboxData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('operation')) {
      context.handle(
        _operationMeta,
        operation.isAcceptableOrUnknown(data['operation']!, _operationMeta),
      );
    } else if (isInserting) {
      context.missing(_operationMeta);
    }
    if (data.containsKey('payload_json')) {
      context.handle(
        _payloadJsonMeta,
        payloadJson.isAcceptableOrUnknown(
          data['payload_json']!,
          _payloadJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_payloadJsonMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    }
    if (data.containsKey('attempts')) {
      context.handle(
        _attemptsMeta,
        attempts.isAcceptableOrUnknown(data['attempts']!, _attemptsMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  SyncOutboxData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SyncOutboxData(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      operation: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}operation'],
      )!,
      payloadJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload_json'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      attempts: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}attempts'],
      )!,
    );
  }

  @override
  $SyncOutboxTable createAlias(String alias) {
    return $SyncOutboxTable(attachedDatabase, alias);
  }
}

class SyncOutboxData extends DataClass implements Insertable<SyncOutboxData> {
  final String id;
  final String operation;
  final String payloadJson;
  final DateTime createdAt;
  final int attempts;
  const SyncOutboxData({
    required this.id,
    required this.operation,
    required this.payloadJson,
    required this.createdAt,
    required this.attempts,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['operation'] = Variable<String>(operation);
    map['payload_json'] = Variable<String>(payloadJson);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['attempts'] = Variable<int>(attempts);
    return map;
  }

  SyncOutboxCompanion toCompanion(bool nullToAbsent) {
    return SyncOutboxCompanion(
      id: Value(id),
      operation: Value(operation),
      payloadJson: Value(payloadJson),
      createdAt: Value(createdAt),
      attempts: Value(attempts),
    );
  }

  factory SyncOutboxData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SyncOutboxData(
      id: serializer.fromJson<String>(json['id']),
      operation: serializer.fromJson<String>(json['operation']),
      payloadJson: serializer.fromJson<String>(json['payloadJson']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      attempts: serializer.fromJson<int>(json['attempts']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'operation': serializer.toJson<String>(operation),
      'payloadJson': serializer.toJson<String>(payloadJson),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'attempts': serializer.toJson<int>(attempts),
    };
  }

  SyncOutboxData copyWith({
    String? id,
    String? operation,
    String? payloadJson,
    DateTime? createdAt,
    int? attempts,
  }) => SyncOutboxData(
    id: id ?? this.id,
    operation: operation ?? this.operation,
    payloadJson: payloadJson ?? this.payloadJson,
    createdAt: createdAt ?? this.createdAt,
    attempts: attempts ?? this.attempts,
  );
  SyncOutboxData copyWithCompanion(SyncOutboxCompanion data) {
    return SyncOutboxData(
      id: data.id.present ? data.id.value : this.id,
      operation: data.operation.present ? data.operation.value : this.operation,
      payloadJson: data.payloadJson.present
          ? data.payloadJson.value
          : this.payloadJson,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      attempts: data.attempts.present ? data.attempts.value : this.attempts,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SyncOutboxData(')
          ..write('id: $id, ')
          ..write('operation: $operation, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('createdAt: $createdAt, ')
          ..write('attempts: $attempts')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, operation, payloadJson, createdAt, attempts);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SyncOutboxData &&
          other.id == this.id &&
          other.operation == this.operation &&
          other.payloadJson == this.payloadJson &&
          other.createdAt == this.createdAt &&
          other.attempts == this.attempts);
}

class SyncOutboxCompanion extends UpdateCompanion<SyncOutboxData> {
  final Value<String> id;
  final Value<String> operation;
  final Value<String> payloadJson;
  final Value<DateTime> createdAt;
  final Value<int> attempts;
  final Value<int> rowid;
  const SyncOutboxCompanion({
    this.id = const Value.absent(),
    this.operation = const Value.absent(),
    this.payloadJson = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.attempts = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SyncOutboxCompanion.insert({
    required String id,
    required String operation,
    required String payloadJson,
    this.createdAt = const Value.absent(),
    this.attempts = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       operation = Value(operation),
       payloadJson = Value(payloadJson);
  static Insertable<SyncOutboxData> custom({
    Expression<String>? id,
    Expression<String>? operation,
    Expression<String>? payloadJson,
    Expression<DateTime>? createdAt,
    Expression<int>? attempts,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (operation != null) 'operation': operation,
      if (payloadJson != null) 'payload_json': payloadJson,
      if (createdAt != null) 'created_at': createdAt,
      if (attempts != null) 'attempts': attempts,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SyncOutboxCompanion copyWith({
    Value<String>? id,
    Value<String>? operation,
    Value<String>? payloadJson,
    Value<DateTime>? createdAt,
    Value<int>? attempts,
    Value<int>? rowid,
  }) {
    return SyncOutboxCompanion(
      id: id ?? this.id,
      operation: operation ?? this.operation,
      payloadJson: payloadJson ?? this.payloadJson,
      createdAt: createdAt ?? this.createdAt,
      attempts: attempts ?? this.attempts,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (operation.present) {
      map['operation'] = Variable<String>(operation.value);
    }
    if (payloadJson.present) {
      map['payload_json'] = Variable<String>(payloadJson.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (attempts.present) {
      map['attempts'] = Variable<int>(attempts.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SyncOutboxCompanion(')
          ..write('id: $id, ')
          ..write('operation: $operation, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('createdAt: $createdAt, ')
          ..write('attempts: $attempts, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LocalWeighInsTable extends LocalWeighIns
    with TableInfo<$LocalWeighInsTable, LocalWeighIn> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocalWeighInsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _revisionMeta = const VerificationMeta(
    'revision',
  );
  @override
  late final GeneratedColumn<int> revision = GeneratedColumn<int>(
    'revision',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _measuredAtMeta = const VerificationMeta(
    'measuredAt',
  );
  @override
  late final GeneratedColumn<DateTime> measuredAt = GeneratedColumn<DateTime>(
    'measured_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _kilogramsMeta = const VerificationMeta(
    'kilograms',
  );
  @override
  late final GeneratedColumn<double> kilograms = GeneratedColumn<double>(
    'kilograms',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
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
    revision,
    id,
    measuredAt,
    kilograms,
    note,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_weigh_ins';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalWeighIn> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('revision')) {
      context.handle(
        _revisionMeta,
        revision.isAcceptableOrUnknown(data['revision']!, _revisionMeta),
      );
    }
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('measured_at')) {
      context.handle(
        _measuredAtMeta,
        measuredAt.isAcceptableOrUnknown(data['measured_at']!, _measuredAtMeta),
      );
    } else if (isInserting) {
      context.missing(_measuredAtMeta);
    }
    if (data.containsKey('kilograms')) {
      context.handle(
        _kilogramsMeta,
        kilograms.isAcceptableOrUnknown(data['kilograms']!, _kilogramsMeta),
      );
    } else if (isInserting) {
      context.missing(_kilogramsMeta);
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
  LocalWeighIn map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalWeighIn(
      revision: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}revision'],
      )!,
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      measuredAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}measured_at'],
      )!,
      kilograms: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}kilograms'],
      )!,
      note: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}note'],
      ),
    );
  }

  @override
  $LocalWeighInsTable createAlias(String alias) {
    return $LocalWeighInsTable(attachedDatabase, alias);
  }
}

class LocalWeighIn extends DataClass implements Insertable<LocalWeighIn> {
  final int revision;
  final String id;
  final DateTime measuredAt;
  final double kilograms;
  final String? note;
  const LocalWeighIn({
    required this.revision,
    required this.id,
    required this.measuredAt,
    required this.kilograms,
    this.note,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['revision'] = Variable<int>(revision);
    map['id'] = Variable<String>(id);
    map['measured_at'] = Variable<DateTime>(measuredAt);
    map['kilograms'] = Variable<double>(kilograms);
    if (!nullToAbsent || note != null) {
      map['note'] = Variable<String>(note);
    }
    return map;
  }

  LocalWeighInsCompanion toCompanion(bool nullToAbsent) {
    return LocalWeighInsCompanion(
      revision: Value(revision),
      id: Value(id),
      measuredAt: Value(measuredAt),
      kilograms: Value(kilograms),
      note: note == null && nullToAbsent ? const Value.absent() : Value(note),
    );
  }

  factory LocalWeighIn.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalWeighIn(
      revision: serializer.fromJson<int>(json['revision']),
      id: serializer.fromJson<String>(json['id']),
      measuredAt: serializer.fromJson<DateTime>(json['measuredAt']),
      kilograms: serializer.fromJson<double>(json['kilograms']),
      note: serializer.fromJson<String?>(json['note']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'revision': serializer.toJson<int>(revision),
      'id': serializer.toJson<String>(id),
      'measuredAt': serializer.toJson<DateTime>(measuredAt),
      'kilograms': serializer.toJson<double>(kilograms),
      'note': serializer.toJson<String?>(note),
    };
  }

  LocalWeighIn copyWith({
    int? revision,
    String? id,
    DateTime? measuredAt,
    double? kilograms,
    Value<String?> note = const Value.absent(),
  }) => LocalWeighIn(
    revision: revision ?? this.revision,
    id: id ?? this.id,
    measuredAt: measuredAt ?? this.measuredAt,
    kilograms: kilograms ?? this.kilograms,
    note: note.present ? note.value : this.note,
  );
  LocalWeighIn copyWithCompanion(LocalWeighInsCompanion data) {
    return LocalWeighIn(
      revision: data.revision.present ? data.revision.value : this.revision,
      id: data.id.present ? data.id.value : this.id,
      measuredAt: data.measuredAt.present
          ? data.measuredAt.value
          : this.measuredAt,
      kilograms: data.kilograms.present ? data.kilograms.value : this.kilograms,
      note: data.note.present ? data.note.value : this.note,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalWeighIn(')
          ..write('revision: $revision, ')
          ..write('id: $id, ')
          ..write('measuredAt: $measuredAt, ')
          ..write('kilograms: $kilograms, ')
          ..write('note: $note')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(revision, id, measuredAt, kilograms, note);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalWeighIn &&
          other.revision == this.revision &&
          other.id == this.id &&
          other.measuredAt == this.measuredAt &&
          other.kilograms == this.kilograms &&
          other.note == this.note);
}

class LocalWeighInsCompanion extends UpdateCompanion<LocalWeighIn> {
  final Value<int> revision;
  final Value<String> id;
  final Value<DateTime> measuredAt;
  final Value<double> kilograms;
  final Value<String?> note;
  final Value<int> rowid;
  const LocalWeighInsCompanion({
    this.revision = const Value.absent(),
    this.id = const Value.absent(),
    this.measuredAt = const Value.absent(),
    this.kilograms = const Value.absent(),
    this.note = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalWeighInsCompanion.insert({
    this.revision = const Value.absent(),
    required String id,
    required DateTime measuredAt,
    required double kilograms,
    this.note = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       measuredAt = Value(measuredAt),
       kilograms = Value(kilograms);
  static Insertable<LocalWeighIn> custom({
    Expression<int>? revision,
    Expression<String>? id,
    Expression<DateTime>? measuredAt,
    Expression<double>? kilograms,
    Expression<String>? note,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (revision != null) 'revision': revision,
      if (id != null) 'id': id,
      if (measuredAt != null) 'measured_at': measuredAt,
      if (kilograms != null) 'kilograms': kilograms,
      if (note != null) 'note': note,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalWeighInsCompanion copyWith({
    Value<int>? revision,
    Value<String>? id,
    Value<DateTime>? measuredAt,
    Value<double>? kilograms,
    Value<String?>? note,
    Value<int>? rowid,
  }) {
    return LocalWeighInsCompanion(
      revision: revision ?? this.revision,
      id: id ?? this.id,
      measuredAt: measuredAt ?? this.measuredAt,
      kilograms: kilograms ?? this.kilograms,
      note: note ?? this.note,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (revision.present) {
      map['revision'] = Variable<int>(revision.value);
    }
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (measuredAt.present) {
      map['measured_at'] = Variable<DateTime>(measuredAt.value);
    }
    if (kilograms.present) {
      map['kilograms'] = Variable<double>(kilograms.value);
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
    return (StringBuffer('LocalWeighInsCompanion(')
          ..write('revision: $revision, ')
          ..write('id: $id, ')
          ..write('measuredAt: $measuredAt, ')
          ..write('kilograms: $kilograms, ')
          ..write('note: $note, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LibraryItemsTable extends LibraryItems
    with TableInfo<$LibraryItemsTable, LibraryItem> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LibraryItemsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _revisionMeta = const VerificationMeta(
    'revision',
  );
  @override
  late final GeneratedColumn<int> revision = GeneratedColumn<int>(
    'revision',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _documentMeta = const VerificationMeta(
    'document',
  );
  @override
  late final GeneratedColumn<String> document = GeneratedColumn<String>(
    'document',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [id, revision, document];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'library_items';
  @override
  VerificationContext validateIntegrity(
    Insertable<LibraryItem> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('revision')) {
      context.handle(
        _revisionMeta,
        revision.isAcceptableOrUnknown(data['revision']!, _revisionMeta),
      );
    } else if (isInserting) {
      context.missing(_revisionMeta);
    }
    if (data.containsKey('document')) {
      context.handle(
        _documentMeta,
        document.isAcceptableOrUnknown(data['document']!, _documentMeta),
      );
    } else if (isInserting) {
      context.missing(_documentMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  LibraryItem map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LibraryItem(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      revision: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}revision'],
      )!,
      document: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}document'],
      )!,
    );
  }

  @override
  $LibraryItemsTable createAlias(String alias) {
    return $LibraryItemsTable(attachedDatabase, alias);
  }
}

class LibraryItem extends DataClass implements Insertable<LibraryItem> {
  final String id;
  final int revision;
  final String document;
  const LibraryItem({
    required this.id,
    required this.revision,
    required this.document,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['revision'] = Variable<int>(revision);
    map['document'] = Variable<String>(document);
    return map;
  }

  LibraryItemsCompanion toCompanion(bool nullToAbsent) {
    return LibraryItemsCompanion(
      id: Value(id),
      revision: Value(revision),
      document: Value(document),
    );
  }

  factory LibraryItem.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LibraryItem(
      id: serializer.fromJson<String>(json['id']),
      revision: serializer.fromJson<int>(json['revision']),
      document: serializer.fromJson<String>(json['document']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'revision': serializer.toJson<int>(revision),
      'document': serializer.toJson<String>(document),
    };
  }

  LibraryItem copyWith({String? id, int? revision, String? document}) =>
      LibraryItem(
        id: id ?? this.id,
        revision: revision ?? this.revision,
        document: document ?? this.document,
      );
  LibraryItem copyWithCompanion(LibraryItemsCompanion data) {
    return LibraryItem(
      id: data.id.present ? data.id.value : this.id,
      revision: data.revision.present ? data.revision.value : this.revision,
      document: data.document.present ? data.document.value : this.document,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LibraryItem(')
          ..write('id: $id, ')
          ..write('revision: $revision, ')
          ..write('document: $document')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, revision, document);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LibraryItem &&
          other.id == this.id &&
          other.revision == this.revision &&
          other.document == this.document);
}

class LibraryItemsCompanion extends UpdateCompanion<LibraryItem> {
  final Value<String> id;
  final Value<int> revision;
  final Value<String> document;
  final Value<int> rowid;
  const LibraryItemsCompanion({
    this.id = const Value.absent(),
    this.revision = const Value.absent(),
    this.document = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LibraryItemsCompanion.insert({
    required String id,
    required int revision,
    required String document,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       revision = Value(revision),
       document = Value(document);
  static Insertable<LibraryItem> custom({
    Expression<String>? id,
    Expression<int>? revision,
    Expression<String>? document,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (revision != null) 'revision': revision,
      if (document != null) 'document': document,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LibraryItemsCompanion copyWith({
    Value<String>? id,
    Value<int>? revision,
    Value<String>? document,
    Value<int>? rowid,
  }) {
    return LibraryItemsCompanion(
      id: id ?? this.id,
      revision: revision ?? this.revision,
      document: document ?? this.document,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (revision.present) {
      map['revision'] = Variable<int>(revision.value);
    }
    if (document.present) {
      map['document'] = Variable<String>(document.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LibraryItemsCompanion(')
          ..write('id: $id, ')
          ..write('revision: $revision, ')
          ..write('document: $document, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $DailyTargetsTable extends DailyTargets
    with TableInfo<$DailyTargetsTable, DailyTarget> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DailyTargetsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _revisionMeta = const VerificationMeta(
    'revision',
  );
  @override
  late final GeneratedColumn<int> revision = GeneratedColumn<int>(
    'revision',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _documentMeta = const VerificationMeta(
    'document',
  );
  @override
  late final GeneratedColumn<String> document = GeneratedColumn<String>(
    'document',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [id, revision, document];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'daily_targets';
  @override
  VerificationContext validateIntegrity(
    Insertable<DailyTarget> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('revision')) {
      context.handle(
        _revisionMeta,
        revision.isAcceptableOrUnknown(data['revision']!, _revisionMeta),
      );
    } else if (isInserting) {
      context.missing(_revisionMeta);
    }
    if (data.containsKey('document')) {
      context.handle(
        _documentMeta,
        document.isAcceptableOrUnknown(data['document']!, _documentMeta),
      );
    } else if (isInserting) {
      context.missing(_documentMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  DailyTarget map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DailyTarget(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      revision: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}revision'],
      )!,
      document: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}document'],
      )!,
    );
  }

  @override
  $DailyTargetsTable createAlias(String alias) {
    return $DailyTargetsTable(attachedDatabase, alias);
  }
}

class DailyTarget extends DataClass implements Insertable<DailyTarget> {
  final int id;
  final int revision;
  final String document;
  const DailyTarget({
    required this.id,
    required this.revision,
    required this.document,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['revision'] = Variable<int>(revision);
    map['document'] = Variable<String>(document);
    return map;
  }

  DailyTargetsCompanion toCompanion(bool nullToAbsent) {
    return DailyTargetsCompanion(
      id: Value(id),
      revision: Value(revision),
      document: Value(document),
    );
  }

  factory DailyTarget.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DailyTarget(
      id: serializer.fromJson<int>(json['id']),
      revision: serializer.fromJson<int>(json['revision']),
      document: serializer.fromJson<String>(json['document']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'revision': serializer.toJson<int>(revision),
      'document': serializer.toJson<String>(document),
    };
  }

  DailyTarget copyWith({int? id, int? revision, String? document}) =>
      DailyTarget(
        id: id ?? this.id,
        revision: revision ?? this.revision,
        document: document ?? this.document,
      );
  DailyTarget copyWithCompanion(DailyTargetsCompanion data) {
    return DailyTarget(
      id: data.id.present ? data.id.value : this.id,
      revision: data.revision.present ? data.revision.value : this.revision,
      document: data.document.present ? data.document.value : this.document,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DailyTarget(')
          ..write('id: $id, ')
          ..write('revision: $revision, ')
          ..write('document: $document')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, revision, document);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DailyTarget &&
          other.id == this.id &&
          other.revision == this.revision &&
          other.document == this.document);
}

class DailyTargetsCompanion extends UpdateCompanion<DailyTarget> {
  final Value<int> id;
  final Value<int> revision;
  final Value<String> document;
  const DailyTargetsCompanion({
    this.id = const Value.absent(),
    this.revision = const Value.absent(),
    this.document = const Value.absent(),
  });
  DailyTargetsCompanion.insert({
    this.id = const Value.absent(),
    required int revision,
    required String document,
  }) : revision = Value(revision),
       document = Value(document);
  static Insertable<DailyTarget> custom({
    Expression<int>? id,
    Expression<int>? revision,
    Expression<String>? document,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (revision != null) 'revision': revision,
      if (document != null) 'document': document,
    });
  }

  DailyTargetsCompanion copyWith({
    Value<int>? id,
    Value<int>? revision,
    Value<String>? document,
  }) {
    return DailyTargetsCompanion(
      id: id ?? this.id,
      revision: revision ?? this.revision,
      document: document ?? this.document,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (revision.present) {
      map['revision'] = Variable<int>(revision.value);
    }
    if (document.present) {
      map['document'] = Variable<String>(document.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('DailyTargetsCompanion(')
          ..write('id: $id, ')
          ..write('revision: $revision, ')
          ..write('document: $document')
          ..write(')'))
        .toString();
  }
}

class $ProgressRecordsTable extends ProgressRecords
    with TableInfo<$ProgressRecordsTable, ProgressRecord> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ProgressRecordsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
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
  static const VerificationMeta _dayMeta = const VerificationMeta('day');
  @override
  late final GeneratedColumn<String> day = GeneratedColumn<String>(
    'day',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _revisionMeta = const VerificationMeta(
    'revision',
  );
  @override
  late final GeneratedColumn<int> revision = GeneratedColumn<int>(
    'revision',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _documentMeta = const VerificationMeta(
    'document',
  );
  @override
  late final GeneratedColumn<String> document = GeneratedColumn<String>(
    'document',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [id, kind, day, revision, document];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'progress_records';
  @override
  VerificationContext validateIntegrity(
    Insertable<ProgressRecord> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('day')) {
      context.handle(
        _dayMeta,
        day.isAcceptableOrUnknown(data['day']!, _dayMeta),
      );
    } else if (isInserting) {
      context.missing(_dayMeta);
    }
    if (data.containsKey('revision')) {
      context.handle(
        _revisionMeta,
        revision.isAcceptableOrUnknown(data['revision']!, _revisionMeta),
      );
    } else if (isInserting) {
      context.missing(_revisionMeta);
    }
    if (data.containsKey('document')) {
      context.handle(
        _documentMeta,
        document.isAcceptableOrUnknown(data['document']!, _documentMeta),
      );
    } else if (isInserting) {
      context.missing(_documentMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ProgressRecord map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ProgressRecord(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      day: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}day'],
      )!,
      revision: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}revision'],
      )!,
      document: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}document'],
      )!,
    );
  }

  @override
  $ProgressRecordsTable createAlias(String alias) {
    return $ProgressRecordsTable(attachedDatabase, alias);
  }
}

class ProgressRecord extends DataClass implements Insertable<ProgressRecord> {
  final String id;
  final String kind;
  final String day;
  final int revision;
  final String document;
  const ProgressRecord({
    required this.id,
    required this.kind,
    required this.day,
    required this.revision,
    required this.document,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['kind'] = Variable<String>(kind);
    map['day'] = Variable<String>(day);
    map['revision'] = Variable<int>(revision);
    map['document'] = Variable<String>(document);
    return map;
  }

  ProgressRecordsCompanion toCompanion(bool nullToAbsent) {
    return ProgressRecordsCompanion(
      id: Value(id),
      kind: Value(kind),
      day: Value(day),
      revision: Value(revision),
      document: Value(document),
    );
  }

  factory ProgressRecord.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ProgressRecord(
      id: serializer.fromJson<String>(json['id']),
      kind: serializer.fromJson<String>(json['kind']),
      day: serializer.fromJson<String>(json['day']),
      revision: serializer.fromJson<int>(json['revision']),
      document: serializer.fromJson<String>(json['document']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'kind': serializer.toJson<String>(kind),
      'day': serializer.toJson<String>(day),
      'revision': serializer.toJson<int>(revision),
      'document': serializer.toJson<String>(document),
    };
  }

  ProgressRecord copyWith({
    String? id,
    String? kind,
    String? day,
    int? revision,
    String? document,
  }) => ProgressRecord(
    id: id ?? this.id,
    kind: kind ?? this.kind,
    day: day ?? this.day,
    revision: revision ?? this.revision,
    document: document ?? this.document,
  );
  ProgressRecord copyWithCompanion(ProgressRecordsCompanion data) {
    return ProgressRecord(
      id: data.id.present ? data.id.value : this.id,
      kind: data.kind.present ? data.kind.value : this.kind,
      day: data.day.present ? data.day.value : this.day,
      revision: data.revision.present ? data.revision.value : this.revision,
      document: data.document.present ? data.document.value : this.document,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ProgressRecord(')
          ..write('id: $id, ')
          ..write('kind: $kind, ')
          ..write('day: $day, ')
          ..write('revision: $revision, ')
          ..write('document: $document')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, kind, day, revision, document);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ProgressRecord &&
          other.id == this.id &&
          other.kind == this.kind &&
          other.day == this.day &&
          other.revision == this.revision &&
          other.document == this.document);
}

class ProgressRecordsCompanion extends UpdateCompanion<ProgressRecord> {
  final Value<String> id;
  final Value<String> kind;
  final Value<String> day;
  final Value<int> revision;
  final Value<String> document;
  final Value<int> rowid;
  const ProgressRecordsCompanion({
    this.id = const Value.absent(),
    this.kind = const Value.absent(),
    this.day = const Value.absent(),
    this.revision = const Value.absent(),
    this.document = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ProgressRecordsCompanion.insert({
    required String id,
    required String kind,
    required String day,
    required int revision,
    required String document,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       kind = Value(kind),
       day = Value(day),
       revision = Value(revision),
       document = Value(document);
  static Insertable<ProgressRecord> custom({
    Expression<String>? id,
    Expression<String>? kind,
    Expression<String>? day,
    Expression<int>? revision,
    Expression<String>? document,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (kind != null) 'kind': kind,
      if (day != null) 'day': day,
      if (revision != null) 'revision': revision,
      if (document != null) 'document': document,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ProgressRecordsCompanion copyWith({
    Value<String>? id,
    Value<String>? kind,
    Value<String>? day,
    Value<int>? revision,
    Value<String>? document,
    Value<int>? rowid,
  }) {
    return ProgressRecordsCompanion(
      id: id ?? this.id,
      kind: kind ?? this.kind,
      day: day ?? this.day,
      revision: revision ?? this.revision,
      document: document ?? this.document,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (day.present) {
      map['day'] = Variable<String>(day.value);
    }
    if (revision.present) {
      map['revision'] = Variable<int>(revision.value);
    }
    if (document.present) {
      map['document'] = Variable<String>(document.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ProgressRecordsCompanion(')
          ..write('id: $id, ')
          ..write('kind: $kind, ')
          ..write('day: $day, ')
          ..write('revision: $revision, ')
          ..write('document: $document, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ProgressFilesTable extends ProgressFiles
    with TableInfo<$ProgressFilesTable, ProgressFile> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ProgressFilesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _bytesMeta = const VerificationMeta('bytes');
  @override
  late final GeneratedColumn<Uint8List> bytes = GeneratedColumn<Uint8List>(
    'bytes',
    aliasedName,
    false,
    type: DriftSqlType.blob,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [id, bytes];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'progress_files';
  @override
  VerificationContext validateIntegrity(
    Insertable<ProgressFile> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('bytes')) {
      context.handle(
        _bytesMeta,
        bytes.isAcceptableOrUnknown(data['bytes']!, _bytesMeta),
      );
    } else if (isInserting) {
      context.missing(_bytesMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ProgressFile map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ProgressFile(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      bytes: attachedDatabase.typeMapping.read(
        DriftSqlType.blob,
        data['${effectivePrefix}bytes'],
      )!,
    );
  }

  @override
  $ProgressFilesTable createAlias(String alias) {
    return $ProgressFilesTable(attachedDatabase, alias);
  }
}

class ProgressFile extends DataClass implements Insertable<ProgressFile> {
  final String id;
  final Uint8List bytes;
  const ProgressFile({required this.id, required this.bytes});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['bytes'] = Variable<Uint8List>(bytes);
    return map;
  }

  ProgressFilesCompanion toCompanion(bool nullToAbsent) {
    return ProgressFilesCompanion(id: Value(id), bytes: Value(bytes));
  }

  factory ProgressFile.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ProgressFile(
      id: serializer.fromJson<String>(json['id']),
      bytes: serializer.fromJson<Uint8List>(json['bytes']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'bytes': serializer.toJson<Uint8List>(bytes),
    };
  }

  ProgressFile copyWith({String? id, Uint8List? bytes}) =>
      ProgressFile(id: id ?? this.id, bytes: bytes ?? this.bytes);
  ProgressFile copyWithCompanion(ProgressFilesCompanion data) {
    return ProgressFile(
      id: data.id.present ? data.id.value : this.id,
      bytes: data.bytes.present ? data.bytes.value : this.bytes,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ProgressFile(')
          ..write('id: $id, ')
          ..write('bytes: $bytes')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, $driftBlobEquality.hash(bytes));
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ProgressFile &&
          other.id == this.id &&
          $driftBlobEquality.equals(other.bytes, this.bytes));
}

class ProgressFilesCompanion extends UpdateCompanion<ProgressFile> {
  final Value<String> id;
  final Value<Uint8List> bytes;
  final Value<int> rowid;
  const ProgressFilesCompanion({
    this.id = const Value.absent(),
    this.bytes = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ProgressFilesCompanion.insert({
    required String id,
    required Uint8List bytes,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       bytes = Value(bytes);
  static Insertable<ProgressFile> custom({
    Expression<String>? id,
    Expression<Uint8List>? bytes,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (bytes != null) 'bytes': bytes,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ProgressFilesCompanion copyWith({
    Value<String>? id,
    Value<Uint8List>? bytes,
    Value<int>? rowid,
  }) {
    return ProgressFilesCompanion(
      id: id ?? this.id,
      bytes: bytes ?? this.bytes,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (bytes.present) {
      map['bytes'] = Variable<Uint8List>(bytes.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ProgressFilesCompanion(')
          ..write('id: $id, ')
          ..write('bytes: $bytes, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $HealthSamplesTable extends HealthSamples
    with TableInfo<$HealthSamplesTable, HealthSample> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $HealthSamplesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _metricMeta = const VerificationMeta('metric');
  @override
  late final GeneratedColumn<String> metric = GeneratedColumn<String>(
    'metric',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sourceMeta = const VerificationMeta('source');
  @override
  late final GeneratedColumn<String> source = GeneratedColumn<String>(
    'source',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _externalIdMeta = const VerificationMeta(
    'externalId',
  );
  @override
  late final GeneratedColumn<String> externalId = GeneratedColumn<String>(
    'external_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _startMsMeta = const VerificationMeta(
    'startMs',
  );
  @override
  late final GeneratedColumn<int> startMs = GeneratedColumn<int>(
    'start_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _endMsMeta = const VerificationMeta('endMs');
  @override
  late final GeneratedColumn<int> endMs = GeneratedColumn<int>(
    'end_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _amountMeta = const VerificationMeta('amount');
  @override
  late final GeneratedColumn<double> amount = GeneratedColumn<double>(
    'amount',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _labelMeta = const VerificationMeta('label');
  @override
  late final GeneratedColumn<String> label = GeneratedColumn<String>(
    'label',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    metric,
    source,
    externalId,
    startMs,
    endMs,
    amount,
    label,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'health_samples';
  @override
  VerificationContext validateIntegrity(
    Insertable<HealthSample> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('metric')) {
      context.handle(
        _metricMeta,
        metric.isAcceptableOrUnknown(data['metric']!, _metricMeta),
      );
    } else if (isInserting) {
      context.missing(_metricMeta);
    }
    if (data.containsKey('source')) {
      context.handle(
        _sourceMeta,
        source.isAcceptableOrUnknown(data['source']!, _sourceMeta),
      );
    } else if (isInserting) {
      context.missing(_sourceMeta);
    }
    if (data.containsKey('external_id')) {
      context.handle(
        _externalIdMeta,
        externalId.isAcceptableOrUnknown(data['external_id']!, _externalIdMeta),
      );
    } else if (isInserting) {
      context.missing(_externalIdMeta);
    }
    if (data.containsKey('start_ms')) {
      context.handle(
        _startMsMeta,
        startMs.isAcceptableOrUnknown(data['start_ms']!, _startMsMeta),
      );
    } else if (isInserting) {
      context.missing(_startMsMeta);
    }
    if (data.containsKey('end_ms')) {
      context.handle(
        _endMsMeta,
        endMs.isAcceptableOrUnknown(data['end_ms']!, _endMsMeta),
      );
    } else if (isInserting) {
      context.missing(_endMsMeta);
    }
    if (data.containsKey('amount')) {
      context.handle(
        _amountMeta,
        amount.isAcceptableOrUnknown(data['amount']!, _amountMeta),
      );
    } else if (isInserting) {
      context.missing(_amountMeta);
    }
    if (data.containsKey('label')) {
      context.handle(
        _labelMeta,
        label.isAcceptableOrUnknown(data['label']!, _labelMeta),
      );
    } else if (isInserting) {
      context.missing(_labelMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {metric, source, externalId};
  @override
  HealthSample map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return HealthSample(
      metric: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}metric'],
      )!,
      source: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source'],
      )!,
      externalId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}external_id'],
      )!,
      startMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}start_ms'],
      )!,
      endMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}end_ms'],
      )!,
      amount: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}amount'],
      )!,
      label: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}label'],
      )!,
    );
  }

  @override
  $HealthSamplesTable createAlias(String alias) {
    return $HealthSamplesTable(attachedDatabase, alias);
  }
}

class HealthSample extends DataClass implements Insertable<HealthSample> {
  final String metric;
  final String source;
  final String externalId;
  final int startMs;
  final int endMs;
  final double amount;
  final String label;
  const HealthSample({
    required this.metric,
    required this.source,
    required this.externalId,
    required this.startMs,
    required this.endMs,
    required this.amount,
    required this.label,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['metric'] = Variable<String>(metric);
    map['source'] = Variable<String>(source);
    map['external_id'] = Variable<String>(externalId);
    map['start_ms'] = Variable<int>(startMs);
    map['end_ms'] = Variable<int>(endMs);
    map['amount'] = Variable<double>(amount);
    map['label'] = Variable<String>(label);
    return map;
  }

  HealthSamplesCompanion toCompanion(bool nullToAbsent) {
    return HealthSamplesCompanion(
      metric: Value(metric),
      source: Value(source),
      externalId: Value(externalId),
      startMs: Value(startMs),
      endMs: Value(endMs),
      amount: Value(amount),
      label: Value(label),
    );
  }

  factory HealthSample.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return HealthSample(
      metric: serializer.fromJson<String>(json['metric']),
      source: serializer.fromJson<String>(json['source']),
      externalId: serializer.fromJson<String>(json['externalId']),
      startMs: serializer.fromJson<int>(json['startMs']),
      endMs: serializer.fromJson<int>(json['endMs']),
      amount: serializer.fromJson<double>(json['amount']),
      label: serializer.fromJson<String>(json['label']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'metric': serializer.toJson<String>(metric),
      'source': serializer.toJson<String>(source),
      'externalId': serializer.toJson<String>(externalId),
      'startMs': serializer.toJson<int>(startMs),
      'endMs': serializer.toJson<int>(endMs),
      'amount': serializer.toJson<double>(amount),
      'label': serializer.toJson<String>(label),
    };
  }

  HealthSample copyWith({
    String? metric,
    String? source,
    String? externalId,
    int? startMs,
    int? endMs,
    double? amount,
    String? label,
  }) => HealthSample(
    metric: metric ?? this.metric,
    source: source ?? this.source,
    externalId: externalId ?? this.externalId,
    startMs: startMs ?? this.startMs,
    endMs: endMs ?? this.endMs,
    amount: amount ?? this.amount,
    label: label ?? this.label,
  );
  HealthSample copyWithCompanion(HealthSamplesCompanion data) {
    return HealthSample(
      metric: data.metric.present ? data.metric.value : this.metric,
      source: data.source.present ? data.source.value : this.source,
      externalId: data.externalId.present
          ? data.externalId.value
          : this.externalId,
      startMs: data.startMs.present ? data.startMs.value : this.startMs,
      endMs: data.endMs.present ? data.endMs.value : this.endMs,
      amount: data.amount.present ? data.amount.value : this.amount,
      label: data.label.present ? data.label.value : this.label,
    );
  }

  @override
  String toString() {
    return (StringBuffer('HealthSample(')
          ..write('metric: $metric, ')
          ..write('source: $source, ')
          ..write('externalId: $externalId, ')
          ..write('startMs: $startMs, ')
          ..write('endMs: $endMs, ')
          ..write('amount: $amount, ')
          ..write('label: $label')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(metric, source, externalId, startMs, endMs, amount, label);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is HealthSample &&
          other.metric == this.metric &&
          other.source == this.source &&
          other.externalId == this.externalId &&
          other.startMs == this.startMs &&
          other.endMs == this.endMs &&
          other.amount == this.amount &&
          other.label == this.label);
}

class HealthSamplesCompanion extends UpdateCompanion<HealthSample> {
  final Value<String> metric;
  final Value<String> source;
  final Value<String> externalId;
  final Value<int> startMs;
  final Value<int> endMs;
  final Value<double> amount;
  final Value<String> label;
  final Value<int> rowid;
  const HealthSamplesCompanion({
    this.metric = const Value.absent(),
    this.source = const Value.absent(),
    this.externalId = const Value.absent(),
    this.startMs = const Value.absent(),
    this.endMs = const Value.absent(),
    this.amount = const Value.absent(),
    this.label = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  HealthSamplesCompanion.insert({
    required String metric,
    required String source,
    required String externalId,
    required int startMs,
    required int endMs,
    required double amount,
    required String label,
    this.rowid = const Value.absent(),
  }) : metric = Value(metric),
       source = Value(source),
       externalId = Value(externalId),
       startMs = Value(startMs),
       endMs = Value(endMs),
       amount = Value(amount),
       label = Value(label);
  static Insertable<HealthSample> custom({
    Expression<String>? metric,
    Expression<String>? source,
    Expression<String>? externalId,
    Expression<int>? startMs,
    Expression<int>? endMs,
    Expression<double>? amount,
    Expression<String>? label,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (metric != null) 'metric': metric,
      if (source != null) 'source': source,
      if (externalId != null) 'external_id': externalId,
      if (startMs != null) 'start_ms': startMs,
      if (endMs != null) 'end_ms': endMs,
      if (amount != null) 'amount': amount,
      if (label != null) 'label': label,
      if (rowid != null) 'rowid': rowid,
    });
  }

  HealthSamplesCompanion copyWith({
    Value<String>? metric,
    Value<String>? source,
    Value<String>? externalId,
    Value<int>? startMs,
    Value<int>? endMs,
    Value<double>? amount,
    Value<String>? label,
    Value<int>? rowid,
  }) {
    return HealthSamplesCompanion(
      metric: metric ?? this.metric,
      source: source ?? this.source,
      externalId: externalId ?? this.externalId,
      startMs: startMs ?? this.startMs,
      endMs: endMs ?? this.endMs,
      amount: amount ?? this.amount,
      label: label ?? this.label,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (metric.present) {
      map['metric'] = Variable<String>(metric.value);
    }
    if (source.present) {
      map['source'] = Variable<String>(source.value);
    }
    if (externalId.present) {
      map['external_id'] = Variable<String>(externalId.value);
    }
    if (startMs.present) {
      map['start_ms'] = Variable<int>(startMs.value);
    }
    if (endMs.present) {
      map['end_ms'] = Variable<int>(endMs.value);
    }
    if (amount.present) {
      map['amount'] = Variable<double>(amount.value);
    }
    if (label.present) {
      map['label'] = Variable<String>(label.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('HealthSamplesCompanion(')
          ..write('metric: $metric, ')
          ..write('source: $source, ')
          ..write('externalId: $externalId, ')
          ..write('startMs: $startMs, ')
          ..write('endMs: $endMs, ')
          ..write('amount: $amount, ')
          ..write('label: $label, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $HealthSettingsTable extends HealthSettings
    with TableInfo<$HealthSettingsTable, HealthSetting> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $HealthSettingsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _keyMeta = const VerificationMeta('key');
  @override
  late final GeneratedColumn<String> key = GeneratedColumn<String>(
    'key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _documentMeta = const VerificationMeta(
    'document',
  );
  @override
  late final GeneratedColumn<String> document = GeneratedColumn<String>(
    'document',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [key, document];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'health_settings';
  @override
  VerificationContext validateIntegrity(
    Insertable<HealthSetting> instance, {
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
    if (data.containsKey('document')) {
      context.handle(
        _documentMeta,
        document.isAcceptableOrUnknown(data['document']!, _documentMeta),
      );
    } else if (isInserting) {
      context.missing(_documentMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {key};
  @override
  HealthSetting map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return HealthSetting(
      key: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}key'],
      )!,
      document: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}document'],
      )!,
    );
  }

  @override
  $HealthSettingsTable createAlias(String alias) {
    return $HealthSettingsTable(attachedDatabase, alias);
  }
}

class HealthSetting extends DataClass implements Insertable<HealthSetting> {
  final String key;
  final String document;
  const HealthSetting({required this.key, required this.document});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['key'] = Variable<String>(key);
    map['document'] = Variable<String>(document);
    return map;
  }

  HealthSettingsCompanion toCompanion(bool nullToAbsent) {
    return HealthSettingsCompanion(key: Value(key), document: Value(document));
  }

  factory HealthSetting.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return HealthSetting(
      key: serializer.fromJson<String>(json['key']),
      document: serializer.fromJson<String>(json['document']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'key': serializer.toJson<String>(key),
      'document': serializer.toJson<String>(document),
    };
  }

  HealthSetting copyWith({String? key, String? document}) =>
      HealthSetting(key: key ?? this.key, document: document ?? this.document);
  HealthSetting copyWithCompanion(HealthSettingsCompanion data) {
    return HealthSetting(
      key: data.key.present ? data.key.value : this.key,
      document: data.document.present ? data.document.value : this.document,
    );
  }

  @override
  String toString() {
    return (StringBuffer('HealthSetting(')
          ..write('key: $key, ')
          ..write('document: $document')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(key, document);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is HealthSetting &&
          other.key == this.key &&
          other.document == this.document);
}

class HealthSettingsCompanion extends UpdateCompanion<HealthSetting> {
  final Value<String> key;
  final Value<String> document;
  final Value<int> rowid;
  const HealthSettingsCompanion({
    this.key = const Value.absent(),
    this.document = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  HealthSettingsCompanion.insert({
    required String key,
    required String document,
    this.rowid = const Value.absent(),
  }) : key = Value(key),
       document = Value(document);
  static Insertable<HealthSetting> custom({
    Expression<String>? key,
    Expression<String>? document,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (key != null) 'key': key,
      if (document != null) 'document': document,
      if (rowid != null) 'rowid': rowid,
    });
  }

  HealthSettingsCompanion copyWith({
    Value<String>? key,
    Value<String>? document,
    Value<int>? rowid,
  }) {
    return HealthSettingsCompanion(
      key: key ?? this.key,
      document: document ?? this.document,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (key.present) {
      map['key'] = Variable<String>(key.value);
    }
    if (document.present) {
      map['document'] = Variable<String>(document.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('HealthSettingsCompanion(')
          ..write('key: $key, ')
          ..write('document: $document, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $WellnessEntriesTable extends WellnessEntries
    with TableInfo<$WellnessEntriesTable, WellnessEntry> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $WellnessEntriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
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
  static const VerificationMeta _dayMeta = const VerificationMeta('day');
  @override
  late final GeneratedColumn<String> day = GeneratedColumn<String>(
    'day',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _revisionMeta = const VerificationMeta(
    'revision',
  );
  @override
  late final GeneratedColumn<int> revision = GeneratedColumn<int>(
    'revision',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _documentMeta = const VerificationMeta(
    'document',
  );
  @override
  late final GeneratedColumn<String> document = GeneratedColumn<String>(
    'document',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _conflictMeta = const VerificationMeta(
    'conflict',
  );
  @override
  late final GeneratedColumn<String> conflict = GeneratedColumn<String>(
    'conflict',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    kind,
    day,
    revision,
    document,
    conflict,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'wellness_entries';
  @override
  VerificationContext validateIntegrity(
    Insertable<WellnessEntry> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('day')) {
      context.handle(
        _dayMeta,
        day.isAcceptableOrUnknown(data['day']!, _dayMeta),
      );
    } else if (isInserting) {
      context.missing(_dayMeta);
    }
    if (data.containsKey('revision')) {
      context.handle(
        _revisionMeta,
        revision.isAcceptableOrUnknown(data['revision']!, _revisionMeta),
      );
    } else if (isInserting) {
      context.missing(_revisionMeta);
    }
    if (data.containsKey('document')) {
      context.handle(
        _documentMeta,
        document.isAcceptableOrUnknown(data['document']!, _documentMeta),
      );
    }
    if (data.containsKey('conflict')) {
      context.handle(
        _conflictMeta,
        conflict.isAcceptableOrUnknown(data['conflict']!, _conflictMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  WellnessEntry map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return WellnessEntry(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      day: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}day'],
      )!,
      revision: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}revision'],
      )!,
      document: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}document'],
      ),
      conflict: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}conflict'],
      ),
    );
  }

  @override
  $WellnessEntriesTable createAlias(String alias) {
    return $WellnessEntriesTable(attachedDatabase, alias);
  }
}

class WellnessEntry extends DataClass implements Insertable<WellnessEntry> {
  final String id;
  final String kind;
  final String day;
  final int revision;
  final String? document;
  final String? conflict;
  const WellnessEntry({
    required this.id,
    required this.kind,
    required this.day,
    required this.revision,
    this.document,
    this.conflict,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['kind'] = Variable<String>(kind);
    map['day'] = Variable<String>(day);
    map['revision'] = Variable<int>(revision);
    if (!nullToAbsent || document != null) {
      map['document'] = Variable<String>(document);
    }
    if (!nullToAbsent || conflict != null) {
      map['conflict'] = Variable<String>(conflict);
    }
    return map;
  }

  WellnessEntriesCompanion toCompanion(bool nullToAbsent) {
    return WellnessEntriesCompanion(
      id: Value(id),
      kind: Value(kind),
      day: Value(day),
      revision: Value(revision),
      document: document == null && nullToAbsent
          ? const Value.absent()
          : Value(document),
      conflict: conflict == null && nullToAbsent
          ? const Value.absent()
          : Value(conflict),
    );
  }

  factory WellnessEntry.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return WellnessEntry(
      id: serializer.fromJson<String>(json['id']),
      kind: serializer.fromJson<String>(json['kind']),
      day: serializer.fromJson<String>(json['day']),
      revision: serializer.fromJson<int>(json['revision']),
      document: serializer.fromJson<String?>(json['document']),
      conflict: serializer.fromJson<String?>(json['conflict']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'kind': serializer.toJson<String>(kind),
      'day': serializer.toJson<String>(day),
      'revision': serializer.toJson<int>(revision),
      'document': serializer.toJson<String?>(document),
      'conflict': serializer.toJson<String?>(conflict),
    };
  }

  WellnessEntry copyWith({
    String? id,
    String? kind,
    String? day,
    int? revision,
    Value<String?> document = const Value.absent(),
    Value<String?> conflict = const Value.absent(),
  }) => WellnessEntry(
    id: id ?? this.id,
    kind: kind ?? this.kind,
    day: day ?? this.day,
    revision: revision ?? this.revision,
    document: document.present ? document.value : this.document,
    conflict: conflict.present ? conflict.value : this.conflict,
  );
  WellnessEntry copyWithCompanion(WellnessEntriesCompanion data) {
    return WellnessEntry(
      id: data.id.present ? data.id.value : this.id,
      kind: data.kind.present ? data.kind.value : this.kind,
      day: data.day.present ? data.day.value : this.day,
      revision: data.revision.present ? data.revision.value : this.revision,
      document: data.document.present ? data.document.value : this.document,
      conflict: data.conflict.present ? data.conflict.value : this.conflict,
    );
  }

  @override
  String toString() {
    return (StringBuffer('WellnessEntry(')
          ..write('id: $id, ')
          ..write('kind: $kind, ')
          ..write('day: $day, ')
          ..write('revision: $revision, ')
          ..write('document: $document, ')
          ..write('conflict: $conflict')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, kind, day, revision, document, conflict);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is WellnessEntry &&
          other.id == this.id &&
          other.kind == this.kind &&
          other.day == this.day &&
          other.revision == this.revision &&
          other.document == this.document &&
          other.conflict == this.conflict);
}

class WellnessEntriesCompanion extends UpdateCompanion<WellnessEntry> {
  final Value<String> id;
  final Value<String> kind;
  final Value<String> day;
  final Value<int> revision;
  final Value<String?> document;
  final Value<String?> conflict;
  final Value<int> rowid;
  const WellnessEntriesCompanion({
    this.id = const Value.absent(),
    this.kind = const Value.absent(),
    this.day = const Value.absent(),
    this.revision = const Value.absent(),
    this.document = const Value.absent(),
    this.conflict = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  WellnessEntriesCompanion.insert({
    required String id,
    required String kind,
    required String day,
    required int revision,
    this.document = const Value.absent(),
    this.conflict = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       kind = Value(kind),
       day = Value(day),
       revision = Value(revision);
  static Insertable<WellnessEntry> custom({
    Expression<String>? id,
    Expression<String>? kind,
    Expression<String>? day,
    Expression<int>? revision,
    Expression<String>? document,
    Expression<String>? conflict,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (kind != null) 'kind': kind,
      if (day != null) 'day': day,
      if (revision != null) 'revision': revision,
      if (document != null) 'document': document,
      if (conflict != null) 'conflict': conflict,
      if (rowid != null) 'rowid': rowid,
    });
  }

  WellnessEntriesCompanion copyWith({
    Value<String>? id,
    Value<String>? kind,
    Value<String>? day,
    Value<int>? revision,
    Value<String?>? document,
    Value<String?>? conflict,
    Value<int>? rowid,
  }) {
    return WellnessEntriesCompanion(
      id: id ?? this.id,
      kind: kind ?? this.kind,
      day: day ?? this.day,
      revision: revision ?? this.revision,
      document: document ?? this.document,
      conflict: conflict ?? this.conflict,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (day.present) {
      map['day'] = Variable<String>(day.value);
    }
    if (revision.present) {
      map['revision'] = Variable<int>(revision.value);
    }
    if (document.present) {
      map['document'] = Variable<String>(document.value);
    }
    if (conflict.present) {
      map['conflict'] = Variable<String>(conflict.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('WellnessEntriesCompanion(')
          ..write('id: $id, ')
          ..write('kind: $kind, ')
          ..write('day: $day, ')
          ..write('revision: $revision, ')
          ..write('document: $document, ')
          ..write('conflict: $conflict, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $WalkFixesTable extends WalkFixes
    with TableInfo<$WalkFixesTable, WalkFix> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $WalkFixesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _walkIdMeta = const VerificationMeta('walkId');
  @override
  late final GeneratedColumn<String> walkId = GeneratedColumn<String>(
    'walk_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _stampMeta = const VerificationMeta('stamp');
  @override
  late final GeneratedColumn<int> stamp = GeneratedColumn<int>(
    'stamp',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _legMeta = const VerificationMeta('leg');
  @override
  late final GeneratedColumn<int> leg = GeneratedColumn<int>(
    'leg',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _latitudeMeta = const VerificationMeta(
    'latitude',
  );
  @override
  late final GeneratedColumn<double> latitude = GeneratedColumn<double>(
    'latitude',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _longitudeMeta = const VerificationMeta(
    'longitude',
  );
  @override
  late final GeneratedColumn<double> longitude = GeneratedColumn<double>(
    'longitude',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _altitudeMeta = const VerificationMeta(
    'altitude',
  );
  @override
  late final GeneratedColumn<double> altitude = GeneratedColumn<double>(
    'altitude',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    walkId,
    stamp,
    leg,
    latitude,
    longitude,
    altitude,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'walk_fixes';
  @override
  VerificationContext validateIntegrity(
    Insertable<WalkFix> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('walk_id')) {
      context.handle(
        _walkIdMeta,
        walkId.isAcceptableOrUnknown(data['walk_id']!, _walkIdMeta),
      );
    } else if (isInserting) {
      context.missing(_walkIdMeta);
    }
    if (data.containsKey('stamp')) {
      context.handle(
        _stampMeta,
        stamp.isAcceptableOrUnknown(data['stamp']!, _stampMeta),
      );
    } else if (isInserting) {
      context.missing(_stampMeta);
    }
    if (data.containsKey('leg')) {
      context.handle(
        _legMeta,
        leg.isAcceptableOrUnknown(data['leg']!, _legMeta),
      );
    } else if (isInserting) {
      context.missing(_legMeta);
    }
    if (data.containsKey('latitude')) {
      context.handle(
        _latitudeMeta,
        latitude.isAcceptableOrUnknown(data['latitude']!, _latitudeMeta),
      );
    } else if (isInserting) {
      context.missing(_latitudeMeta);
    }
    if (data.containsKey('longitude')) {
      context.handle(
        _longitudeMeta,
        longitude.isAcceptableOrUnknown(data['longitude']!, _longitudeMeta),
      );
    } else if (isInserting) {
      context.missing(_longitudeMeta);
    }
    if (data.containsKey('altitude')) {
      context.handle(
        _altitudeMeta,
        altitude.isAcceptableOrUnknown(data['altitude']!, _altitudeMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {walkId, stamp};
  @override
  WalkFix map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return WalkFix(
      walkId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}walk_id'],
      )!,
      stamp: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}stamp'],
      )!,
      leg: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}leg'],
      )!,
      latitude: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}latitude'],
      )!,
      longitude: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}longitude'],
      )!,
      altitude: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}altitude'],
      ),
    );
  }

  @override
  $WalkFixesTable createAlias(String alias) {
    return $WalkFixesTable(attachedDatabase, alias);
  }
}

class WalkFix extends DataClass implements Insertable<WalkFix> {
  final String walkId;
  final int stamp;
  final int leg;
  final double latitude;
  final double longitude;
  final double? altitude;
  const WalkFix({
    required this.walkId,
    required this.stamp,
    required this.leg,
    required this.latitude,
    required this.longitude,
    this.altitude,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['walk_id'] = Variable<String>(walkId);
    map['stamp'] = Variable<int>(stamp);
    map['leg'] = Variable<int>(leg);
    map['latitude'] = Variable<double>(latitude);
    map['longitude'] = Variable<double>(longitude);
    if (!nullToAbsent || altitude != null) {
      map['altitude'] = Variable<double>(altitude);
    }
    return map;
  }

  WalkFixesCompanion toCompanion(bool nullToAbsent) {
    return WalkFixesCompanion(
      walkId: Value(walkId),
      stamp: Value(stamp),
      leg: Value(leg),
      latitude: Value(latitude),
      longitude: Value(longitude),
      altitude: altitude == null && nullToAbsent
          ? const Value.absent()
          : Value(altitude),
    );
  }

  factory WalkFix.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return WalkFix(
      walkId: serializer.fromJson<String>(json['walkId']),
      stamp: serializer.fromJson<int>(json['stamp']),
      leg: serializer.fromJson<int>(json['leg']),
      latitude: serializer.fromJson<double>(json['latitude']),
      longitude: serializer.fromJson<double>(json['longitude']),
      altitude: serializer.fromJson<double?>(json['altitude']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'walkId': serializer.toJson<String>(walkId),
      'stamp': serializer.toJson<int>(stamp),
      'leg': serializer.toJson<int>(leg),
      'latitude': serializer.toJson<double>(latitude),
      'longitude': serializer.toJson<double>(longitude),
      'altitude': serializer.toJson<double?>(altitude),
    };
  }

  WalkFix copyWith({
    String? walkId,
    int? stamp,
    int? leg,
    double? latitude,
    double? longitude,
    Value<double?> altitude = const Value.absent(),
  }) => WalkFix(
    walkId: walkId ?? this.walkId,
    stamp: stamp ?? this.stamp,
    leg: leg ?? this.leg,
    latitude: latitude ?? this.latitude,
    longitude: longitude ?? this.longitude,
    altitude: altitude.present ? altitude.value : this.altitude,
  );
  WalkFix copyWithCompanion(WalkFixesCompanion data) {
    return WalkFix(
      walkId: data.walkId.present ? data.walkId.value : this.walkId,
      stamp: data.stamp.present ? data.stamp.value : this.stamp,
      leg: data.leg.present ? data.leg.value : this.leg,
      latitude: data.latitude.present ? data.latitude.value : this.latitude,
      longitude: data.longitude.present ? data.longitude.value : this.longitude,
      altitude: data.altitude.present ? data.altitude.value : this.altitude,
    );
  }

  @override
  String toString() {
    return (StringBuffer('WalkFix(')
          ..write('walkId: $walkId, ')
          ..write('stamp: $stamp, ')
          ..write('leg: $leg, ')
          ..write('latitude: $latitude, ')
          ..write('longitude: $longitude, ')
          ..write('altitude: $altitude')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(walkId, stamp, leg, latitude, longitude, altitude);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is WalkFix &&
          other.walkId == this.walkId &&
          other.stamp == this.stamp &&
          other.leg == this.leg &&
          other.latitude == this.latitude &&
          other.longitude == this.longitude &&
          other.altitude == this.altitude);
}

class WalkFixesCompanion extends UpdateCompanion<WalkFix> {
  final Value<String> walkId;
  final Value<int> stamp;
  final Value<int> leg;
  final Value<double> latitude;
  final Value<double> longitude;
  final Value<double?> altitude;
  final Value<int> rowid;
  const WalkFixesCompanion({
    this.walkId = const Value.absent(),
    this.stamp = const Value.absent(),
    this.leg = const Value.absent(),
    this.latitude = const Value.absent(),
    this.longitude = const Value.absent(),
    this.altitude = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  WalkFixesCompanion.insert({
    required String walkId,
    required int stamp,
    required int leg,
    required double latitude,
    required double longitude,
    this.altitude = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : walkId = Value(walkId),
       stamp = Value(stamp),
       leg = Value(leg),
       latitude = Value(latitude),
       longitude = Value(longitude);
  static Insertable<WalkFix> custom({
    Expression<String>? walkId,
    Expression<int>? stamp,
    Expression<int>? leg,
    Expression<double>? latitude,
    Expression<double>? longitude,
    Expression<double>? altitude,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (walkId != null) 'walk_id': walkId,
      if (stamp != null) 'stamp': stamp,
      if (leg != null) 'leg': leg,
      if (latitude != null) 'latitude': latitude,
      if (longitude != null) 'longitude': longitude,
      if (altitude != null) 'altitude': altitude,
      if (rowid != null) 'rowid': rowid,
    });
  }

  WalkFixesCompanion copyWith({
    Value<String>? walkId,
    Value<int>? stamp,
    Value<int>? leg,
    Value<double>? latitude,
    Value<double>? longitude,
    Value<double?>? altitude,
    Value<int>? rowid,
  }) {
    return WalkFixesCompanion(
      walkId: walkId ?? this.walkId,
      stamp: stamp ?? this.stamp,
      leg: leg ?? this.leg,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      altitude: altitude ?? this.altitude,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (walkId.present) {
      map['walk_id'] = Variable<String>(walkId.value);
    }
    if (stamp.present) {
      map['stamp'] = Variable<int>(stamp.value);
    }
    if (leg.present) {
      map['leg'] = Variable<int>(leg.value);
    }
    if (latitude.present) {
      map['latitude'] = Variable<double>(latitude.value);
    }
    if (longitude.present) {
      map['longitude'] = Variable<double>(longitude.value);
    }
    if (altitude.present) {
      map['altitude'] = Variable<double>(altitude.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('WalkFixesCompanion(')
          ..write('walkId: $walkId, ')
          ..write('stamp: $stamp, ')
          ..write('leg: $leg, ')
          ..write('latitude: $latitude, ')
          ..write('longitude: $longitude, ')
          ..write('altitude: $altitude, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $LocalPlannedMealsTable localPlannedMeals =
      $LocalPlannedMealsTable(this);
  late final $PlannerDocumentsTable plannerDocuments = $PlannerDocumentsTable(
    this,
  );
  late final $LocalFoodLogsTable localFoodLogs = $LocalFoodLogsTable(this);
  late final $SyncOutboxTable syncOutbox = $SyncOutboxTable(this);
  late final $LocalWeighInsTable localWeighIns = $LocalWeighInsTable(this);
  late final $LibraryItemsTable libraryItems = $LibraryItemsTable(this);
  late final $DailyTargetsTable dailyTargets = $DailyTargetsTable(this);
  late final $ProgressRecordsTable progressRecords = $ProgressRecordsTable(
    this,
  );
  late final $ProgressFilesTable progressFiles = $ProgressFilesTable(this);
  late final $HealthSamplesTable healthSamples = $HealthSamplesTable(this);
  late final $HealthSettingsTable healthSettings = $HealthSettingsTable(this);
  late final $WellnessEntriesTable wellnessEntries = $WellnessEntriesTable(
    this,
  );
  late final $WalkFixesTable walkFixes = $WalkFixesTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    localPlannedMeals,
    plannerDocuments,
    localFoodLogs,
    syncOutbox,
    localWeighIns,
    libraryItems,
    dailyTargets,
    progressRecords,
    progressFiles,
    healthSamples,
    healthSettings,
    wellnessEntries,
    walkFixes,
  ];
}

typedef $$LocalPlannedMealsTableCreateCompanionBuilder =
    LocalPlannedMealsCompanion Function({
      required String id,
      required String mealPlanId,
      required DateTime scheduledAt,
      required String timeZone,
      required String category,
      required String name,
      required String portionDescription,
      required String nutrientsJson,
      Value<String> detailsJson,
      Value<bool> published,
      Value<String> status,
      Value<int> revision,
      Value<int> rowid,
    });
typedef $$LocalPlannedMealsTableUpdateCompanionBuilder =
    LocalPlannedMealsCompanion Function({
      Value<String> id,
      Value<String> mealPlanId,
      Value<DateTime> scheduledAt,
      Value<String> timeZone,
      Value<String> category,
      Value<String> name,
      Value<String> portionDescription,
      Value<String> nutrientsJson,
      Value<String> detailsJson,
      Value<bool> published,
      Value<String> status,
      Value<int> revision,
      Value<int> rowid,
    });

class $$LocalPlannedMealsTableFilterComposer
    extends Composer<_$AppDatabase, $LocalPlannedMealsTable> {
  $$LocalPlannedMealsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get mealPlanId => $composableBuilder(
    column: $table.mealPlanId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get scheduledAt => $composableBuilder(
    column: $table.scheduledAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get timeZone => $composableBuilder(
    column: $table.timeZone,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get portionDescription => $composableBuilder(
    column: $table.portionDescription,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get nutrientsJson => $composableBuilder(
    column: $table.nutrientsJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get detailsJson => $composableBuilder(
    column: $table.detailsJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get published => $composableBuilder(
    column: $table.published,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get revision => $composableBuilder(
    column: $table.revision,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LocalPlannedMealsTableOrderingComposer
    extends Composer<_$AppDatabase, $LocalPlannedMealsTable> {
  $$LocalPlannedMealsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get mealPlanId => $composableBuilder(
    column: $table.mealPlanId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get scheduledAt => $composableBuilder(
    column: $table.scheduledAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get timeZone => $composableBuilder(
    column: $table.timeZone,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get portionDescription => $composableBuilder(
    column: $table.portionDescription,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get nutrientsJson => $composableBuilder(
    column: $table.nutrientsJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get detailsJson => $composableBuilder(
    column: $table.detailsJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get published => $composableBuilder(
    column: $table.published,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get revision => $composableBuilder(
    column: $table.revision,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LocalPlannedMealsTableAnnotationComposer
    extends Composer<_$AppDatabase, $LocalPlannedMealsTable> {
  $$LocalPlannedMealsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get mealPlanId => $composableBuilder(
    column: $table.mealPlanId,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get scheduledAt => $composableBuilder(
    column: $table.scheduledAt,
    builder: (column) => column,
  );

  GeneratedColumn<String> get timeZone =>
      $composableBuilder(column: $table.timeZone, builder: (column) => column);

  GeneratedColumn<String> get category =>
      $composableBuilder(column: $table.category, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get portionDescription => $composableBuilder(
    column: $table.portionDescription,
    builder: (column) => column,
  );

  GeneratedColumn<String> get nutrientsJson => $composableBuilder(
    column: $table.nutrientsJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get detailsJson => $composableBuilder(
    column: $table.detailsJson,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get published =>
      $composableBuilder(column: $table.published, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<int> get revision =>
      $composableBuilder(column: $table.revision, builder: (column) => column);
}

class $$LocalPlannedMealsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $LocalPlannedMealsTable,
          LocalPlannedMeal,
          $$LocalPlannedMealsTableFilterComposer,
          $$LocalPlannedMealsTableOrderingComposer,
          $$LocalPlannedMealsTableAnnotationComposer,
          $$LocalPlannedMealsTableCreateCompanionBuilder,
          $$LocalPlannedMealsTableUpdateCompanionBuilder,
          (
            LocalPlannedMeal,
            BaseReferences<
              _$AppDatabase,
              $LocalPlannedMealsTable,
              LocalPlannedMeal
            >,
          ),
          LocalPlannedMeal,
          PrefetchHooks Function()
        > {
  $$LocalPlannedMealsTableTableManager(
    _$AppDatabase db,
    $LocalPlannedMealsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocalPlannedMealsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LocalPlannedMealsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LocalPlannedMealsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> mealPlanId = const Value.absent(),
                Value<DateTime> scheduledAt = const Value.absent(),
                Value<String> timeZone = const Value.absent(),
                Value<String> category = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> portionDescription = const Value.absent(),
                Value<String> nutrientsJson = const Value.absent(),
                Value<String> detailsJson = const Value.absent(),
                Value<bool> published = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<int> revision = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalPlannedMealsCompanion(
                id: id,
                mealPlanId: mealPlanId,
                scheduledAt: scheduledAt,
                timeZone: timeZone,
                category: category,
                name: name,
                portionDescription: portionDescription,
                nutrientsJson: nutrientsJson,
                detailsJson: detailsJson,
                published: published,
                status: status,
                revision: revision,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String mealPlanId,
                required DateTime scheduledAt,
                required String timeZone,
                required String category,
                required String name,
                required String portionDescription,
                required String nutrientsJson,
                Value<String> detailsJson = const Value.absent(),
                Value<bool> published = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<int> revision = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalPlannedMealsCompanion.insert(
                id: id,
                mealPlanId: mealPlanId,
                scheduledAt: scheduledAt,
                timeZone: timeZone,
                category: category,
                name: name,
                portionDescription: portionDescription,
                nutrientsJson: nutrientsJson,
                detailsJson: detailsJson,
                published: published,
                status: status,
                revision: revision,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$LocalPlannedMealsTable, LocalPlannedMeal>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $LocalPlannedMealsTable,
                    LocalPlannedMeal
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LocalPlannedMealsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $LocalPlannedMealsTable,
      LocalPlannedMeal,
      $$LocalPlannedMealsTableFilterComposer,
      $$LocalPlannedMealsTableOrderingComposer,
      $$LocalPlannedMealsTableAnnotationComposer,
      $$LocalPlannedMealsTableCreateCompanionBuilder,
      $$LocalPlannedMealsTableUpdateCompanionBuilder,
      (
        LocalPlannedMeal,
        BaseReferences<
          _$AppDatabase,
          $LocalPlannedMealsTable,
          LocalPlannedMeal
        >,
      ),
      LocalPlannedMeal,
      PrefetchHooks Function()
    >;
typedef $$PlannerDocumentsTableCreateCompanionBuilder =
    PlannerDocumentsCompanion Function({
      required String id,
      required String kind,
      required String week,
      required String document,
      Value<int> rowid,
    });
typedef $$PlannerDocumentsTableUpdateCompanionBuilder =
    PlannerDocumentsCompanion Function({
      Value<String> id,
      Value<String> kind,
      Value<String> week,
      Value<String> document,
      Value<int> rowid,
    });

class $$PlannerDocumentsTableFilterComposer
    extends Composer<_$AppDatabase, $PlannerDocumentsTable> {
  $$PlannerDocumentsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get week => $composableBuilder(
    column: $table.week,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get document => $composableBuilder(
    column: $table.document,
    builder: (column) => ColumnFilters(column),
  );
}

class $$PlannerDocumentsTableOrderingComposer
    extends Composer<_$AppDatabase, $PlannerDocumentsTable> {
  $$PlannerDocumentsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get week => $composableBuilder(
    column: $table.week,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get document => $composableBuilder(
    column: $table.document,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$PlannerDocumentsTableAnnotationComposer
    extends Composer<_$AppDatabase, $PlannerDocumentsTable> {
  $$PlannerDocumentsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get week =>
      $composableBuilder(column: $table.week, builder: (column) => column);

  GeneratedColumn<String> get document =>
      $composableBuilder(column: $table.document, builder: (column) => column);
}

class $$PlannerDocumentsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $PlannerDocumentsTable,
          PlannerDocument,
          $$PlannerDocumentsTableFilterComposer,
          $$PlannerDocumentsTableOrderingComposer,
          $$PlannerDocumentsTableAnnotationComposer,
          $$PlannerDocumentsTableCreateCompanionBuilder,
          $$PlannerDocumentsTableUpdateCompanionBuilder,
          (
            PlannerDocument,
            BaseReferences<
              _$AppDatabase,
              $PlannerDocumentsTable,
              PlannerDocument
            >,
          ),
          PlannerDocument,
          PrefetchHooks Function()
        > {
  $$PlannerDocumentsTableTableManager(
    _$AppDatabase db,
    $PlannerDocumentsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PlannerDocumentsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PlannerDocumentsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PlannerDocumentsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<String> week = const Value.absent(),
                Value<String> document = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PlannerDocumentsCompanion(
                id: id,
                kind: kind,
                week: week,
                document: document,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String kind,
                required String week,
                required String document,
                Value<int> rowid = const Value.absent(),
              }) => PlannerDocumentsCompanion.insert(
                id: id,
                kind: kind,
                week: week,
                document: document,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PlannerDocumentsTable, PlannerDocument>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $PlannerDocumentsTable,
                    PlannerDocument
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$PlannerDocumentsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $PlannerDocumentsTable,
      PlannerDocument,
      $$PlannerDocumentsTableFilterComposer,
      $$PlannerDocumentsTableOrderingComposer,
      $$PlannerDocumentsTableAnnotationComposer,
      $$PlannerDocumentsTableCreateCompanionBuilder,
      $$PlannerDocumentsTableUpdateCompanionBuilder,
      (
        PlannerDocument,
        BaseReferences<_$AppDatabase, $PlannerDocumentsTable, PlannerDocument>,
      ),
      PlannerDocument,
      PrefetchHooks Function()
    >;
typedef $$LocalFoodLogsTableCreateCompanionBuilder =
    LocalFoodLogsCompanion Function({
      Value<String?> sourceJson,
      required String id,
      Value<String?> plannedMealId,
      required DateTime consumedAt,
      required String nameSnapshot,
      required String portionSnapshot,
      required String nutrientsSnapshotJson,
      required double servings,
      Value<String?> note,
      Value<int> rowid,
    });
typedef $$LocalFoodLogsTableUpdateCompanionBuilder =
    LocalFoodLogsCompanion Function({
      Value<String?> sourceJson,
      Value<String> id,
      Value<String?> plannedMealId,
      Value<DateTime> consumedAt,
      Value<String> nameSnapshot,
      Value<String> portionSnapshot,
      Value<String> nutrientsSnapshotJson,
      Value<double> servings,
      Value<String?> note,
      Value<int> rowid,
    });

class $$LocalFoodLogsTableFilterComposer
    extends Composer<_$AppDatabase, $LocalFoodLogsTable> {
  $$LocalFoodLogsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get sourceJson => $composableBuilder(
    column: $table.sourceJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get plannedMealId => $composableBuilder(
    column: $table.plannedMealId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get consumedAt => $composableBuilder(
    column: $table.consumedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get nameSnapshot => $composableBuilder(
    column: $table.nameSnapshot,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get portionSnapshot => $composableBuilder(
    column: $table.portionSnapshot,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get nutrientsSnapshotJson => $composableBuilder(
    column: $table.nutrientsSnapshotJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get servings => $composableBuilder(
    column: $table.servings,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LocalFoodLogsTableOrderingComposer
    extends Composer<_$AppDatabase, $LocalFoodLogsTable> {
  $$LocalFoodLogsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get sourceJson => $composableBuilder(
    column: $table.sourceJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get plannedMealId => $composableBuilder(
    column: $table.plannedMealId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get consumedAt => $composableBuilder(
    column: $table.consumedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get nameSnapshot => $composableBuilder(
    column: $table.nameSnapshot,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get portionSnapshot => $composableBuilder(
    column: $table.portionSnapshot,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get nutrientsSnapshotJson => $composableBuilder(
    column: $table.nutrientsSnapshotJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get servings => $composableBuilder(
    column: $table.servings,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LocalFoodLogsTableAnnotationComposer
    extends Composer<_$AppDatabase, $LocalFoodLogsTable> {
  $$LocalFoodLogsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get sourceJson => $composableBuilder(
    column: $table.sourceJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get plannedMealId => $composableBuilder(
    column: $table.plannedMealId,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get consumedAt => $composableBuilder(
    column: $table.consumedAt,
    builder: (column) => column,
  );

  GeneratedColumn<String> get nameSnapshot => $composableBuilder(
    column: $table.nameSnapshot,
    builder: (column) => column,
  );

  GeneratedColumn<String> get portionSnapshot => $composableBuilder(
    column: $table.portionSnapshot,
    builder: (column) => column,
  );

  GeneratedColumn<String> get nutrientsSnapshotJson => $composableBuilder(
    column: $table.nutrientsSnapshotJson,
    builder: (column) => column,
  );

  GeneratedColumn<double> get servings =>
      $composableBuilder(column: $table.servings, builder: (column) => column);

  GeneratedColumn<String> get note =>
      $composableBuilder(column: $table.note, builder: (column) => column);
}

class $$LocalFoodLogsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $LocalFoodLogsTable,
          LocalFoodLog,
          $$LocalFoodLogsTableFilterComposer,
          $$LocalFoodLogsTableOrderingComposer,
          $$LocalFoodLogsTableAnnotationComposer,
          $$LocalFoodLogsTableCreateCompanionBuilder,
          $$LocalFoodLogsTableUpdateCompanionBuilder,
          (
            LocalFoodLog,
            BaseReferences<_$AppDatabase, $LocalFoodLogsTable, LocalFoodLog>,
          ),
          LocalFoodLog,
          PrefetchHooks Function()
        > {
  $$LocalFoodLogsTableTableManager(_$AppDatabase db, $LocalFoodLogsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocalFoodLogsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LocalFoodLogsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LocalFoodLogsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String?> sourceJson = const Value.absent(),
                Value<String> id = const Value.absent(),
                Value<String?> plannedMealId = const Value.absent(),
                Value<DateTime> consumedAt = const Value.absent(),
                Value<String> nameSnapshot = const Value.absent(),
                Value<String> portionSnapshot = const Value.absent(),
                Value<String> nutrientsSnapshotJson = const Value.absent(),
                Value<double> servings = const Value.absent(),
                Value<String?> note = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalFoodLogsCompanion(
                sourceJson: sourceJson,
                id: id,
                plannedMealId: plannedMealId,
                consumedAt: consumedAt,
                nameSnapshot: nameSnapshot,
                portionSnapshot: portionSnapshot,
                nutrientsSnapshotJson: nutrientsSnapshotJson,
                servings: servings,
                note: note,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                Value<String?> sourceJson = const Value.absent(),
                required String id,
                Value<String?> plannedMealId = const Value.absent(),
                required DateTime consumedAt,
                required String nameSnapshot,
                required String portionSnapshot,
                required String nutrientsSnapshotJson,
                required double servings,
                Value<String?> note = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalFoodLogsCompanion.insert(
                sourceJson: sourceJson,
                id: id,
                plannedMealId: plannedMealId,
                consumedAt: consumedAt,
                nameSnapshot: nameSnapshot,
                portionSnapshot: portionSnapshot,
                nutrientsSnapshotJson: nutrientsSnapshotJson,
                servings: servings,
                note: note,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$LocalFoodLogsTable, LocalFoodLog>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $LocalFoodLogsTable,
                    LocalFoodLog
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LocalFoodLogsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $LocalFoodLogsTable,
      LocalFoodLog,
      $$LocalFoodLogsTableFilterComposer,
      $$LocalFoodLogsTableOrderingComposer,
      $$LocalFoodLogsTableAnnotationComposer,
      $$LocalFoodLogsTableCreateCompanionBuilder,
      $$LocalFoodLogsTableUpdateCompanionBuilder,
      (
        LocalFoodLog,
        BaseReferences<_$AppDatabase, $LocalFoodLogsTable, LocalFoodLog>,
      ),
      LocalFoodLog,
      PrefetchHooks Function()
    >;
typedef $$SyncOutboxTableCreateCompanionBuilder = SyncOutboxCompanion Function({
  required String id,
  required String operation,
  required String payloadJson,
  Value<DateTime> createdAt,
  Value<int> attempts,
  Value<int> rowid,
});
typedef $$SyncOutboxTableUpdateCompanionBuilder = SyncOutboxCompanion Function({
  Value<String> id,
  Value<String> operation,
  Value<String> payloadJson,
  Value<DateTime> createdAt,
  Value<int> attempts,
  Value<int> rowid,
});

class $$SyncOutboxTableFilterComposer
    extends Composer<_$AppDatabase, $SyncOutboxTable> {
  $$SyncOutboxTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get operation => $composableBuilder(
    column: $table.operation,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get attempts => $composableBuilder(
    column: $table.attempts,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SyncOutboxTableOrderingComposer
    extends Composer<_$AppDatabase, $SyncOutboxTable> {
  $$SyncOutboxTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get operation => $composableBuilder(
    column: $table.operation,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get attempts => $composableBuilder(
    column: $table.attempts,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SyncOutboxTableAnnotationComposer
    extends Composer<_$AppDatabase, $SyncOutboxTable> {
  $$SyncOutboxTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get operation =>
      $composableBuilder(column: $table.operation, builder: (column) => column);

  GeneratedColumn<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<int> get attempts =>
      $composableBuilder(column: $table.attempts, builder: (column) => column);
}

class $$SyncOutboxTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SyncOutboxTable,
          SyncOutboxData,
          $$SyncOutboxTableFilterComposer,
          $$SyncOutboxTableOrderingComposer,
          $$SyncOutboxTableAnnotationComposer,
          $$SyncOutboxTableCreateCompanionBuilder,
          $$SyncOutboxTableUpdateCompanionBuilder,
          (
            SyncOutboxData,
            BaseReferences<_$AppDatabase, $SyncOutboxTable, SyncOutboxData>,
          ),
          SyncOutboxData,
          PrefetchHooks Function()
        > {
  $$SyncOutboxTableTableManager(_$AppDatabase db, $SyncOutboxTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SyncOutboxTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SyncOutboxTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SyncOutboxTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> operation = const Value.absent(),
                Value<String> payloadJson = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<int> attempts = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SyncOutboxCompanion(
                id: id,
                operation: operation,
                payloadJson: payloadJson,
                createdAt: createdAt,
                attempts: attempts,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String operation,
                required String payloadJson,
                Value<DateTime> createdAt = const Value.absent(),
                Value<int> attempts = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SyncOutboxCompanion.insert(
                id: id,
                operation: operation,
                payloadJson: payloadJson,
                createdAt: createdAt,
                attempts: attempts,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SyncOutboxTable, SyncOutboxData>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $SyncOutboxTable,
                    SyncOutboxData
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SyncOutboxTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SyncOutboxTable,
      SyncOutboxData,
      $$SyncOutboxTableFilterComposer,
      $$SyncOutboxTableOrderingComposer,
      $$SyncOutboxTableAnnotationComposer,
      $$SyncOutboxTableCreateCompanionBuilder,
      $$SyncOutboxTableUpdateCompanionBuilder,
      (
        SyncOutboxData,
        BaseReferences<_$AppDatabase, $SyncOutboxTable, SyncOutboxData>,
      ),
      SyncOutboxData,
      PrefetchHooks Function()
    >;
typedef $$LocalWeighInsTableCreateCompanionBuilder =
    LocalWeighInsCompanion Function({
      Value<int> revision,
      required String id,
      required DateTime measuredAt,
      required double kilograms,
      Value<String?> note,
      Value<int> rowid,
    });
typedef $$LocalWeighInsTableUpdateCompanionBuilder =
    LocalWeighInsCompanion Function({
      Value<int> revision,
      Value<String> id,
      Value<DateTime> measuredAt,
      Value<double> kilograms,
      Value<String?> note,
      Value<int> rowid,
    });

class $$LocalWeighInsTableFilterComposer
    extends Composer<_$AppDatabase, $LocalWeighInsTable> {
  $$LocalWeighInsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get revision => $composableBuilder(
    column: $table.revision,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get measuredAt => $composableBuilder(
    column: $table.measuredAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get kilograms => $composableBuilder(
    column: $table.kilograms,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LocalWeighInsTableOrderingComposer
    extends Composer<_$AppDatabase, $LocalWeighInsTable> {
  $$LocalWeighInsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get revision => $composableBuilder(
    column: $table.revision,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get measuredAt => $composableBuilder(
    column: $table.measuredAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get kilograms => $composableBuilder(
    column: $table.kilograms,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LocalWeighInsTableAnnotationComposer
    extends Composer<_$AppDatabase, $LocalWeighInsTable> {
  $$LocalWeighInsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get revision =>
      $composableBuilder(column: $table.revision, builder: (column) => column);

  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<DateTime> get measuredAt => $composableBuilder(
    column: $table.measuredAt,
    builder: (column) => column,
  );

  GeneratedColumn<double> get kilograms =>
      $composableBuilder(column: $table.kilograms, builder: (column) => column);

  GeneratedColumn<String> get note =>
      $composableBuilder(column: $table.note, builder: (column) => column);
}

class $$LocalWeighInsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $LocalWeighInsTable,
          LocalWeighIn,
          $$LocalWeighInsTableFilterComposer,
          $$LocalWeighInsTableOrderingComposer,
          $$LocalWeighInsTableAnnotationComposer,
          $$LocalWeighInsTableCreateCompanionBuilder,
          $$LocalWeighInsTableUpdateCompanionBuilder,
          (
            LocalWeighIn,
            BaseReferences<_$AppDatabase, $LocalWeighInsTable, LocalWeighIn>,
          ),
          LocalWeighIn,
          PrefetchHooks Function()
        > {
  $$LocalWeighInsTableTableManager(_$AppDatabase db, $LocalWeighInsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocalWeighInsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LocalWeighInsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LocalWeighInsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> revision = const Value.absent(),
                Value<String> id = const Value.absent(),
                Value<DateTime> measuredAt = const Value.absent(),
                Value<double> kilograms = const Value.absent(),
                Value<String?> note = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalWeighInsCompanion(
                revision: revision,
                id: id,
                measuredAt: measuredAt,
                kilograms: kilograms,
                note: note,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                Value<int> revision = const Value.absent(),
                required String id,
                required DateTime measuredAt,
                required double kilograms,
                Value<String?> note = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalWeighInsCompanion.insert(
                revision: revision,
                id: id,
                measuredAt: measuredAt,
                kilograms: kilograms,
                note: note,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$LocalWeighInsTable, LocalWeighIn>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $LocalWeighInsTable,
                    LocalWeighIn
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LocalWeighInsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $LocalWeighInsTable,
      LocalWeighIn,
      $$LocalWeighInsTableFilterComposer,
      $$LocalWeighInsTableOrderingComposer,
      $$LocalWeighInsTableAnnotationComposer,
      $$LocalWeighInsTableCreateCompanionBuilder,
      $$LocalWeighInsTableUpdateCompanionBuilder,
      (
        LocalWeighIn,
        BaseReferences<_$AppDatabase, $LocalWeighInsTable, LocalWeighIn>,
      ),
      LocalWeighIn,
      PrefetchHooks Function()
    >;
typedef $$LibraryItemsTableCreateCompanionBuilder =
    LibraryItemsCompanion Function({
      required String id,
      required int revision,
      required String document,
      Value<int> rowid,
    });
typedef $$LibraryItemsTableUpdateCompanionBuilder =
    LibraryItemsCompanion Function({
      Value<String> id,
      Value<int> revision,
      Value<String> document,
      Value<int> rowid,
    });

class $$LibraryItemsTableFilterComposer
    extends Composer<_$AppDatabase, $LibraryItemsTable> {
  $$LibraryItemsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get revision => $composableBuilder(
    column: $table.revision,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get document => $composableBuilder(
    column: $table.document,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LibraryItemsTableOrderingComposer
    extends Composer<_$AppDatabase, $LibraryItemsTable> {
  $$LibraryItemsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get revision => $composableBuilder(
    column: $table.revision,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get document => $composableBuilder(
    column: $table.document,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LibraryItemsTableAnnotationComposer
    extends Composer<_$AppDatabase, $LibraryItemsTable> {
  $$LibraryItemsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get revision =>
      $composableBuilder(column: $table.revision, builder: (column) => column);

  GeneratedColumn<String> get document =>
      $composableBuilder(column: $table.document, builder: (column) => column);
}

class $$LibraryItemsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $LibraryItemsTable,
          LibraryItem,
          $$LibraryItemsTableFilterComposer,
          $$LibraryItemsTableOrderingComposer,
          $$LibraryItemsTableAnnotationComposer,
          $$LibraryItemsTableCreateCompanionBuilder,
          $$LibraryItemsTableUpdateCompanionBuilder,
          (
            LibraryItem,
            BaseReferences<_$AppDatabase, $LibraryItemsTable, LibraryItem>,
          ),
          LibraryItem,
          PrefetchHooks Function()
        > {
  $$LibraryItemsTableTableManager(_$AppDatabase db, $LibraryItemsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LibraryItemsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LibraryItemsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LibraryItemsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<int> revision = const Value.absent(),
                Value<String> document = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LibraryItemsCompanion(
                id: id,
                revision: revision,
                document: document,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required int revision,
                required String document,
                Value<int> rowid = const Value.absent(),
              }) => LibraryItemsCompanion.insert(
                id: id,
                revision: revision,
                document: document,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$LibraryItemsTable, LibraryItem>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $LibraryItemsTable,
                    LibraryItem
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LibraryItemsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $LibraryItemsTable,
      LibraryItem,
      $$LibraryItemsTableFilterComposer,
      $$LibraryItemsTableOrderingComposer,
      $$LibraryItemsTableAnnotationComposer,
      $$LibraryItemsTableCreateCompanionBuilder,
      $$LibraryItemsTableUpdateCompanionBuilder,
      (
        LibraryItem,
        BaseReferences<_$AppDatabase, $LibraryItemsTable, LibraryItem>,
      ),
      LibraryItem,
      PrefetchHooks Function()
    >;
typedef $$DailyTargetsTableCreateCompanionBuilder =
    DailyTargetsCompanion Function({
      Value<int> id,
      required int revision,
      required String document,
    });
typedef $$DailyTargetsTableUpdateCompanionBuilder =
    DailyTargetsCompanion Function({
      Value<int> id,
      Value<int> revision,
      Value<String> document,
    });

class $$DailyTargetsTableFilterComposer
    extends Composer<_$AppDatabase, $DailyTargetsTable> {
  $$DailyTargetsTableFilterComposer({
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

  ColumnFilters<int> get revision => $composableBuilder(
    column: $table.revision,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get document => $composableBuilder(
    column: $table.document,
    builder: (column) => ColumnFilters(column),
  );
}

class $$DailyTargetsTableOrderingComposer
    extends Composer<_$AppDatabase, $DailyTargetsTable> {
  $$DailyTargetsTableOrderingComposer({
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

  ColumnOrderings<int> get revision => $composableBuilder(
    column: $table.revision,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get document => $composableBuilder(
    column: $table.document,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$DailyTargetsTableAnnotationComposer
    extends Composer<_$AppDatabase, $DailyTargetsTable> {
  $$DailyTargetsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get revision =>
      $composableBuilder(column: $table.revision, builder: (column) => column);

  GeneratedColumn<String> get document =>
      $composableBuilder(column: $table.document, builder: (column) => column);
}

class $$DailyTargetsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $DailyTargetsTable,
          DailyTarget,
          $$DailyTargetsTableFilterComposer,
          $$DailyTargetsTableOrderingComposer,
          $$DailyTargetsTableAnnotationComposer,
          $$DailyTargetsTableCreateCompanionBuilder,
          $$DailyTargetsTableUpdateCompanionBuilder,
          (
            DailyTarget,
            BaseReferences<_$AppDatabase, $DailyTargetsTable, DailyTarget>,
          ),
          DailyTarget,
          PrefetchHooks Function()
        > {
  $$DailyTargetsTableTableManager(_$AppDatabase db, $DailyTargetsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$DailyTargetsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$DailyTargetsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$DailyTargetsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> revision = const Value.absent(),
                Value<String> document = const Value.absent(),
              }) => DailyTargetsCompanion(
                id: id,
                revision: revision,
                document: document,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required int revision,
                required String document,
              }) => DailyTargetsCompanion.insert(
                id: id,
                revision: revision,
                document: document,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$DailyTargetsTable, DailyTarget>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $DailyTargetsTable,
                    DailyTarget
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$DailyTargetsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $DailyTargetsTable,
      DailyTarget,
      $$DailyTargetsTableFilterComposer,
      $$DailyTargetsTableOrderingComposer,
      $$DailyTargetsTableAnnotationComposer,
      $$DailyTargetsTableCreateCompanionBuilder,
      $$DailyTargetsTableUpdateCompanionBuilder,
      (
        DailyTarget,
        BaseReferences<_$AppDatabase, $DailyTargetsTable, DailyTarget>,
      ),
      DailyTarget,
      PrefetchHooks Function()
    >;
typedef $$ProgressRecordsTableCreateCompanionBuilder =
    ProgressRecordsCompanion Function({
      required String id,
      required String kind,
      required String day,
      required int revision,
      required String document,
      Value<int> rowid,
    });
typedef $$ProgressRecordsTableUpdateCompanionBuilder =
    ProgressRecordsCompanion Function({
      Value<String> id,
      Value<String> kind,
      Value<String> day,
      Value<int> revision,
      Value<String> document,
      Value<int> rowid,
    });

class $$ProgressRecordsTableFilterComposer
    extends Composer<_$AppDatabase, $ProgressRecordsTable> {
  $$ProgressRecordsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get day => $composableBuilder(
    column: $table.day,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get revision => $composableBuilder(
    column: $table.revision,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get document => $composableBuilder(
    column: $table.document,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ProgressRecordsTableOrderingComposer
    extends Composer<_$AppDatabase, $ProgressRecordsTable> {
  $$ProgressRecordsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get day => $composableBuilder(
    column: $table.day,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get revision => $composableBuilder(
    column: $table.revision,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get document => $composableBuilder(
    column: $table.document,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ProgressRecordsTableAnnotationComposer
    extends Composer<_$AppDatabase, $ProgressRecordsTable> {
  $$ProgressRecordsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get day =>
      $composableBuilder(column: $table.day, builder: (column) => column);

  GeneratedColumn<int> get revision =>
      $composableBuilder(column: $table.revision, builder: (column) => column);

  GeneratedColumn<String> get document =>
      $composableBuilder(column: $table.document, builder: (column) => column);
}

class $$ProgressRecordsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ProgressRecordsTable,
          ProgressRecord,
          $$ProgressRecordsTableFilterComposer,
          $$ProgressRecordsTableOrderingComposer,
          $$ProgressRecordsTableAnnotationComposer,
          $$ProgressRecordsTableCreateCompanionBuilder,
          $$ProgressRecordsTableUpdateCompanionBuilder,
          (
            ProgressRecord,
            BaseReferences<
              _$AppDatabase,
              $ProgressRecordsTable,
              ProgressRecord
            >,
          ),
          ProgressRecord,
          PrefetchHooks Function()
        > {
  $$ProgressRecordsTableTableManager(
    _$AppDatabase db,
    $ProgressRecordsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ProgressRecordsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ProgressRecordsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ProgressRecordsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<String> day = const Value.absent(),
                Value<int> revision = const Value.absent(),
                Value<String> document = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ProgressRecordsCompanion(
                id: id,
                kind: kind,
                day: day,
                revision: revision,
                document: document,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String kind,
                required String day,
                required int revision,
                required String document,
                Value<int> rowid = const Value.absent(),
              }) => ProgressRecordsCompanion.insert(
                id: id,
                kind: kind,
                day: day,
                revision: revision,
                document: document,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ProgressRecordsTable, ProgressRecord>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $ProgressRecordsTable,
                    ProgressRecord
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ProgressRecordsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ProgressRecordsTable,
      ProgressRecord,
      $$ProgressRecordsTableFilterComposer,
      $$ProgressRecordsTableOrderingComposer,
      $$ProgressRecordsTableAnnotationComposer,
      $$ProgressRecordsTableCreateCompanionBuilder,
      $$ProgressRecordsTableUpdateCompanionBuilder,
      (
        ProgressRecord,
        BaseReferences<_$AppDatabase, $ProgressRecordsTable, ProgressRecord>,
      ),
      ProgressRecord,
      PrefetchHooks Function()
    >;
typedef $$ProgressFilesTableCreateCompanionBuilder =
    ProgressFilesCompanion Function({
      required String id,
      required Uint8List bytes,
      Value<int> rowid,
    });
typedef $$ProgressFilesTableUpdateCompanionBuilder =
    ProgressFilesCompanion Function({
      Value<String> id,
      Value<Uint8List> bytes,
      Value<int> rowid,
    });

class $$ProgressFilesTableFilterComposer
    extends Composer<_$AppDatabase, $ProgressFilesTable> {
  $$ProgressFilesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<Uint8List> get bytes => $composableBuilder(
    column: $table.bytes,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ProgressFilesTableOrderingComposer
    extends Composer<_$AppDatabase, $ProgressFilesTable> {
  $$ProgressFilesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<Uint8List> get bytes => $composableBuilder(
    column: $table.bytes,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ProgressFilesTableAnnotationComposer
    extends Composer<_$AppDatabase, $ProgressFilesTable> {
  $$ProgressFilesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<Uint8List> get bytes =>
      $composableBuilder(column: $table.bytes, builder: (column) => column);
}

class $$ProgressFilesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ProgressFilesTable,
          ProgressFile,
          $$ProgressFilesTableFilterComposer,
          $$ProgressFilesTableOrderingComposer,
          $$ProgressFilesTableAnnotationComposer,
          $$ProgressFilesTableCreateCompanionBuilder,
          $$ProgressFilesTableUpdateCompanionBuilder,
          (
            ProgressFile,
            BaseReferences<_$AppDatabase, $ProgressFilesTable, ProgressFile>,
          ),
          ProgressFile,
          PrefetchHooks Function()
        > {
  $$ProgressFilesTableTableManager(_$AppDatabase db, $ProgressFilesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ProgressFilesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ProgressFilesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ProgressFilesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<Uint8List> bytes = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) => ProgressFilesCompanion(id: id, bytes: bytes, rowid: rowid),
          createCompanionCallback:
              ({
                required String id,
                required Uint8List bytes,
                Value<int> rowid = const Value.absent(),
              }) => ProgressFilesCompanion.insert(
                id: id,
                bytes: bytes,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ProgressFilesTable, ProgressFile>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $ProgressFilesTable,
                    ProgressFile
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ProgressFilesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ProgressFilesTable,
      ProgressFile,
      $$ProgressFilesTableFilterComposer,
      $$ProgressFilesTableOrderingComposer,
      $$ProgressFilesTableAnnotationComposer,
      $$ProgressFilesTableCreateCompanionBuilder,
      $$ProgressFilesTableUpdateCompanionBuilder,
      (
        ProgressFile,
        BaseReferences<_$AppDatabase, $ProgressFilesTable, ProgressFile>,
      ),
      ProgressFile,
      PrefetchHooks Function()
    >;
typedef $$HealthSamplesTableCreateCompanionBuilder =
    HealthSamplesCompanion Function({
      required String metric,
      required String source,
      required String externalId,
      required int startMs,
      required int endMs,
      required double amount,
      required String label,
      Value<int> rowid,
    });
typedef $$HealthSamplesTableUpdateCompanionBuilder =
    HealthSamplesCompanion Function({
      Value<String> metric,
      Value<String> source,
      Value<String> externalId,
      Value<int> startMs,
      Value<int> endMs,
      Value<double> amount,
      Value<String> label,
      Value<int> rowid,
    });

class $$HealthSamplesTableFilterComposer
    extends Composer<_$AppDatabase, $HealthSamplesTable> {
  $$HealthSamplesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get metric => $composableBuilder(
    column: $table.metric,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get externalId => $composableBuilder(
    column: $table.externalId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get startMs => $composableBuilder(
    column: $table.startMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get endMs => $composableBuilder(
    column: $table.endMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get amount => $composableBuilder(
    column: $table.amount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get label => $composableBuilder(
    column: $table.label,
    builder: (column) => ColumnFilters(column),
  );
}

class $$HealthSamplesTableOrderingComposer
    extends Composer<_$AppDatabase, $HealthSamplesTable> {
  $$HealthSamplesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get metric => $composableBuilder(
    column: $table.metric,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get externalId => $composableBuilder(
    column: $table.externalId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get startMs => $composableBuilder(
    column: $table.startMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get endMs => $composableBuilder(
    column: $table.endMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get amount => $composableBuilder(
    column: $table.amount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get label => $composableBuilder(
    column: $table.label,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$HealthSamplesTableAnnotationComposer
    extends Composer<_$AppDatabase, $HealthSamplesTable> {
  $$HealthSamplesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get metric =>
      $composableBuilder(column: $table.metric, builder: (column) => column);

  GeneratedColumn<String> get source =>
      $composableBuilder(column: $table.source, builder: (column) => column);

  GeneratedColumn<String> get externalId => $composableBuilder(
    column: $table.externalId,
    builder: (column) => column,
  );

  GeneratedColumn<int> get startMs =>
      $composableBuilder(column: $table.startMs, builder: (column) => column);

  GeneratedColumn<int> get endMs =>
      $composableBuilder(column: $table.endMs, builder: (column) => column);

  GeneratedColumn<double> get amount =>
      $composableBuilder(column: $table.amount, builder: (column) => column);

  GeneratedColumn<String> get label =>
      $composableBuilder(column: $table.label, builder: (column) => column);
}

class $$HealthSamplesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $HealthSamplesTable,
          HealthSample,
          $$HealthSamplesTableFilterComposer,
          $$HealthSamplesTableOrderingComposer,
          $$HealthSamplesTableAnnotationComposer,
          $$HealthSamplesTableCreateCompanionBuilder,
          $$HealthSamplesTableUpdateCompanionBuilder,
          (
            HealthSample,
            BaseReferences<_$AppDatabase, $HealthSamplesTable, HealthSample>,
          ),
          HealthSample,
          PrefetchHooks Function()
        > {
  $$HealthSamplesTableTableManager(_$AppDatabase db, $HealthSamplesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$HealthSamplesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$HealthSamplesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$HealthSamplesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> metric = const Value.absent(),
                Value<String> source = const Value.absent(),
                Value<String> externalId = const Value.absent(),
                Value<int> startMs = const Value.absent(),
                Value<int> endMs = const Value.absent(),
                Value<double> amount = const Value.absent(),
                Value<String> label = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => HealthSamplesCompanion(
                metric: metric,
                source: source,
                externalId: externalId,
                startMs: startMs,
                endMs: endMs,
                amount: amount,
                label: label,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String metric,
                required String source,
                required String externalId,
                required int startMs,
                required int endMs,
                required double amount,
                required String label,
                Value<int> rowid = const Value.absent(),
              }) => HealthSamplesCompanion.insert(
                metric: metric,
                source: source,
                externalId: externalId,
                startMs: startMs,
                endMs: endMs,
                amount: amount,
                label: label,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$HealthSamplesTable, HealthSample>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $HealthSamplesTable,
                    HealthSample
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$HealthSamplesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $HealthSamplesTable,
      HealthSample,
      $$HealthSamplesTableFilterComposer,
      $$HealthSamplesTableOrderingComposer,
      $$HealthSamplesTableAnnotationComposer,
      $$HealthSamplesTableCreateCompanionBuilder,
      $$HealthSamplesTableUpdateCompanionBuilder,
      (
        HealthSample,
        BaseReferences<_$AppDatabase, $HealthSamplesTable, HealthSample>,
      ),
      HealthSample,
      PrefetchHooks Function()
    >;
typedef $$HealthSettingsTableCreateCompanionBuilder =
    HealthSettingsCompanion Function({
      required String key,
      required String document,
      Value<int> rowid,
    });
typedef $$HealthSettingsTableUpdateCompanionBuilder =
    HealthSettingsCompanion Function({
      Value<String> key,
      Value<String> document,
      Value<int> rowid,
    });

class $$HealthSettingsTableFilterComposer
    extends Composer<_$AppDatabase, $HealthSettingsTable> {
  $$HealthSettingsTableFilterComposer({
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

  ColumnFilters<String> get document => $composableBuilder(
    column: $table.document,
    builder: (column) => ColumnFilters(column),
  );
}

class $$HealthSettingsTableOrderingComposer
    extends Composer<_$AppDatabase, $HealthSettingsTable> {
  $$HealthSettingsTableOrderingComposer({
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

  ColumnOrderings<String> get document => $composableBuilder(
    column: $table.document,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$HealthSettingsTableAnnotationComposer
    extends Composer<_$AppDatabase, $HealthSettingsTable> {
  $$HealthSettingsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<String> get document =>
      $composableBuilder(column: $table.document, builder: (column) => column);
}

class $$HealthSettingsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $HealthSettingsTable,
          HealthSetting,
          $$HealthSettingsTableFilterComposer,
          $$HealthSettingsTableOrderingComposer,
          $$HealthSettingsTableAnnotationComposer,
          $$HealthSettingsTableCreateCompanionBuilder,
          $$HealthSettingsTableUpdateCompanionBuilder,
          (
            HealthSetting,
            BaseReferences<_$AppDatabase, $HealthSettingsTable, HealthSetting>,
          ),
          HealthSetting,
          PrefetchHooks Function()
        > {
  $$HealthSettingsTableTableManager(
    _$AppDatabase db,
    $HealthSettingsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$HealthSettingsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$HealthSettingsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$HealthSettingsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> key = const Value.absent(),
                Value<String> document = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => HealthSettingsCompanion(
                key: key,
                document: document,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String key,
                required String document,
                Value<int> rowid = const Value.absent(),
              }) => HealthSettingsCompanion.insert(
                key: key,
                document: document,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$HealthSettingsTable, HealthSetting>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $HealthSettingsTable,
                    HealthSetting
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$HealthSettingsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $HealthSettingsTable,
      HealthSetting,
      $$HealthSettingsTableFilterComposer,
      $$HealthSettingsTableOrderingComposer,
      $$HealthSettingsTableAnnotationComposer,
      $$HealthSettingsTableCreateCompanionBuilder,
      $$HealthSettingsTableUpdateCompanionBuilder,
      (
        HealthSetting,
        BaseReferences<_$AppDatabase, $HealthSettingsTable, HealthSetting>,
      ),
      HealthSetting,
      PrefetchHooks Function()
    >;
typedef $$WellnessEntriesTableCreateCompanionBuilder =
    WellnessEntriesCompanion Function({
      required String id,
      required String kind,
      required String day,
      required int revision,
      Value<String?> document,
      Value<String?> conflict,
      Value<int> rowid,
    });
typedef $$WellnessEntriesTableUpdateCompanionBuilder =
    WellnessEntriesCompanion Function({
      Value<String> id,
      Value<String> kind,
      Value<String> day,
      Value<int> revision,
      Value<String?> document,
      Value<String?> conflict,
      Value<int> rowid,
    });

class $$WellnessEntriesTableFilterComposer
    extends Composer<_$AppDatabase, $WellnessEntriesTable> {
  $$WellnessEntriesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get day => $composableBuilder(
    column: $table.day,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get revision => $composableBuilder(
    column: $table.revision,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get document => $composableBuilder(
    column: $table.document,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get conflict => $composableBuilder(
    column: $table.conflict,
    builder: (column) => ColumnFilters(column),
  );
}

class $$WellnessEntriesTableOrderingComposer
    extends Composer<_$AppDatabase, $WellnessEntriesTable> {
  $$WellnessEntriesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get day => $composableBuilder(
    column: $table.day,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get revision => $composableBuilder(
    column: $table.revision,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get document => $composableBuilder(
    column: $table.document,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get conflict => $composableBuilder(
    column: $table.conflict,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$WellnessEntriesTableAnnotationComposer
    extends Composer<_$AppDatabase, $WellnessEntriesTable> {
  $$WellnessEntriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get day =>
      $composableBuilder(column: $table.day, builder: (column) => column);

  GeneratedColumn<int> get revision =>
      $composableBuilder(column: $table.revision, builder: (column) => column);

  GeneratedColumn<String> get document =>
      $composableBuilder(column: $table.document, builder: (column) => column);

  GeneratedColumn<String> get conflict =>
      $composableBuilder(column: $table.conflict, builder: (column) => column);
}

class $$WellnessEntriesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $WellnessEntriesTable,
          WellnessEntry,
          $$WellnessEntriesTableFilterComposer,
          $$WellnessEntriesTableOrderingComposer,
          $$WellnessEntriesTableAnnotationComposer,
          $$WellnessEntriesTableCreateCompanionBuilder,
          $$WellnessEntriesTableUpdateCompanionBuilder,
          (
            WellnessEntry,
            BaseReferences<_$AppDatabase, $WellnessEntriesTable, WellnessEntry>,
          ),
          WellnessEntry,
          PrefetchHooks Function()
        > {
  $$WellnessEntriesTableTableManager(
    _$AppDatabase db,
    $WellnessEntriesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$WellnessEntriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$WellnessEntriesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$WellnessEntriesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<String> day = const Value.absent(),
                Value<int> revision = const Value.absent(),
                Value<String?> document = const Value.absent(),
                Value<String?> conflict = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => WellnessEntriesCompanion(
                id: id,
                kind: kind,
                day: day,
                revision: revision,
                document: document,
                conflict: conflict,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String kind,
                required String day,
                required int revision,
                Value<String?> document = const Value.absent(),
                Value<String?> conflict = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => WellnessEntriesCompanion.insert(
                id: id,
                kind: kind,
                day: day,
                revision: revision,
                document: document,
                conflict: conflict,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$WellnessEntriesTable, WellnessEntry>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $WellnessEntriesTable,
                    WellnessEntry
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$WellnessEntriesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $WellnessEntriesTable,
      WellnessEntry,
      $$WellnessEntriesTableFilterComposer,
      $$WellnessEntriesTableOrderingComposer,
      $$WellnessEntriesTableAnnotationComposer,
      $$WellnessEntriesTableCreateCompanionBuilder,
      $$WellnessEntriesTableUpdateCompanionBuilder,
      (
        WellnessEntry,
        BaseReferences<_$AppDatabase, $WellnessEntriesTable, WellnessEntry>,
      ),
      WellnessEntry,
      PrefetchHooks Function()
    >;
typedef $$WalkFixesTableCreateCompanionBuilder = WalkFixesCompanion Function({
  required String walkId,
  required int stamp,
  required int leg,
  required double latitude,
  required double longitude,
  Value<double?> altitude,
  Value<int> rowid,
});
typedef $$WalkFixesTableUpdateCompanionBuilder = WalkFixesCompanion Function({
  Value<String> walkId,
  Value<int> stamp,
  Value<int> leg,
  Value<double> latitude,
  Value<double> longitude,
  Value<double?> altitude,
  Value<int> rowid,
});

class $$WalkFixesTableFilterComposer
    extends Composer<_$AppDatabase, $WalkFixesTable> {
  $$WalkFixesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get walkId => $composableBuilder(
    column: $table.walkId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get stamp => $composableBuilder(
    column: $table.stamp,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get leg => $composableBuilder(
    column: $table.leg,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get latitude => $composableBuilder(
    column: $table.latitude,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get longitude => $composableBuilder(
    column: $table.longitude,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get altitude => $composableBuilder(
    column: $table.altitude,
    builder: (column) => ColumnFilters(column),
  );
}

class $$WalkFixesTableOrderingComposer
    extends Composer<_$AppDatabase, $WalkFixesTable> {
  $$WalkFixesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get walkId => $composableBuilder(
    column: $table.walkId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get stamp => $composableBuilder(
    column: $table.stamp,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get leg => $composableBuilder(
    column: $table.leg,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get latitude => $composableBuilder(
    column: $table.latitude,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get longitude => $composableBuilder(
    column: $table.longitude,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get altitude => $composableBuilder(
    column: $table.altitude,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$WalkFixesTableAnnotationComposer
    extends Composer<_$AppDatabase, $WalkFixesTable> {
  $$WalkFixesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get walkId =>
      $composableBuilder(column: $table.walkId, builder: (column) => column);

  GeneratedColumn<int> get stamp =>
      $composableBuilder(column: $table.stamp, builder: (column) => column);

  GeneratedColumn<int> get leg =>
      $composableBuilder(column: $table.leg, builder: (column) => column);

  GeneratedColumn<double> get latitude =>
      $composableBuilder(column: $table.latitude, builder: (column) => column);

  GeneratedColumn<double> get longitude =>
      $composableBuilder(column: $table.longitude, builder: (column) => column);

  GeneratedColumn<double> get altitude =>
      $composableBuilder(column: $table.altitude, builder: (column) => column);
}

class $$WalkFixesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $WalkFixesTable,
          WalkFix,
          $$WalkFixesTableFilterComposer,
          $$WalkFixesTableOrderingComposer,
          $$WalkFixesTableAnnotationComposer,
          $$WalkFixesTableCreateCompanionBuilder,
          $$WalkFixesTableUpdateCompanionBuilder,
          (WalkFix, BaseReferences<_$AppDatabase, $WalkFixesTable, WalkFix>),
          WalkFix,
          PrefetchHooks Function()
        > {
  $$WalkFixesTableTableManager(_$AppDatabase db, $WalkFixesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$WalkFixesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$WalkFixesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$WalkFixesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> walkId = const Value.absent(),
                Value<int> stamp = const Value.absent(),
                Value<int> leg = const Value.absent(),
                Value<double> latitude = const Value.absent(),
                Value<double> longitude = const Value.absent(),
                Value<double?> altitude = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => WalkFixesCompanion(
                walkId: walkId,
                stamp: stamp,
                leg: leg,
                latitude: latitude,
                longitude: longitude,
                altitude: altitude,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String walkId,
                required int stamp,
                required int leg,
                required double latitude,
                required double longitude,
                Value<double?> altitude = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => WalkFixesCompanion.insert(
                walkId: walkId,
                stamp: stamp,
                leg: leg,
                latitude: latitude,
                longitude: longitude,
                altitude: altitude,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$WalkFixesTable, WalkFix>(table),
                  BaseReferences<_$AppDatabase, $WalkFixesTable, WalkFix>(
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

typedef $$WalkFixesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $WalkFixesTable,
      WalkFix,
      $$WalkFixesTableFilterComposer,
      $$WalkFixesTableOrderingComposer,
      $$WalkFixesTableAnnotationComposer,
      $$WalkFixesTableCreateCompanionBuilder,
      $$WalkFixesTableUpdateCompanionBuilder,
      (WalkFix, BaseReferences<_$AppDatabase, $WalkFixesTable, WalkFix>),
      WalkFix,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$LocalPlannedMealsTableTableManager get localPlannedMeals =>
      $$LocalPlannedMealsTableTableManager(_db, _db.localPlannedMeals);
  $$PlannerDocumentsTableTableManager get plannerDocuments =>
      $$PlannerDocumentsTableTableManager(_db, _db.plannerDocuments);
  $$LocalFoodLogsTableTableManager get localFoodLogs =>
      $$LocalFoodLogsTableTableManager(_db, _db.localFoodLogs);
  $$SyncOutboxTableTableManager get syncOutbox =>
      $$SyncOutboxTableTableManager(_db, _db.syncOutbox);
  $$LocalWeighInsTableTableManager get localWeighIns =>
      $$LocalWeighInsTableTableManager(_db, _db.localWeighIns);
  $$LibraryItemsTableTableManager get libraryItems =>
      $$LibraryItemsTableTableManager(_db, _db.libraryItems);
  $$DailyTargetsTableTableManager get dailyTargets =>
      $$DailyTargetsTableTableManager(_db, _db.dailyTargets);
  $$ProgressRecordsTableTableManager get progressRecords =>
      $$ProgressRecordsTableTableManager(_db, _db.progressRecords);
  $$ProgressFilesTableTableManager get progressFiles =>
      $$ProgressFilesTableTableManager(_db, _db.progressFiles);
  $$HealthSamplesTableTableManager get healthSamples =>
      $$HealthSamplesTableTableManager(_db, _db.healthSamples);
  $$HealthSettingsTableTableManager get healthSettings =>
      $$HealthSettingsTableTableManager(_db, _db.healthSettings);
  $$WellnessEntriesTableTableManager get wellnessEntries =>
      $$WellnessEntriesTableTableManager(_db, _db.wellnessEntries);
  $$WalkFixesTableTableManager get walkFixes =>
      $$WalkFixesTableTableManager(_db, _db.walkFixes);
}
