// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'db.dart';

// ignore_for_file: type=lint
class $WorkoutPlansTable extends WorkoutPlans
    with TableInfo<$WorkoutPlansTable, WorkoutPlan> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $WorkoutPlansTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      hasAutoIncrement: true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'));
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
      'name', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _notizenMeta =
      const VerificationMeta('notizen');
  @override
  late final GeneratedColumn<String> notizen = GeneratedColumn<String>(
      'notizen', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _createdAtMeta =
      const VerificationMeta('createdAt');
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
      'created_at', aliasedName, false,
      type: DriftSqlType.dateTime,
      requiredDuringInsert: false,
      defaultValue: currentDateAndTime);
  @override
  List<GeneratedColumn> get $columns => [id, name, notizen, createdAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'workout_plans';
  @override
  VerificationContext validateIntegrity(Insertable<WorkoutPlan> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('name')) {
      context.handle(
          _nameMeta, name.isAcceptableOrUnknown(data['name']!, _nameMeta));
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('notizen')) {
      context.handle(_notizenMeta,
          notizen.isAcceptableOrUnknown(data['notizen']!, _notizenMeta));
    }
    if (data.containsKey('created_at')) {
      context.handle(_createdAtMeta,
          createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  WorkoutPlan map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return WorkoutPlan(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      name: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}name'])!,
      notizen: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}notizen']),
      createdAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}created_at'])!,
    );
  }

  @override
  $WorkoutPlansTable createAlias(String alias) {
    return $WorkoutPlansTable(attachedDatabase, alias);
  }
}

class WorkoutPlan extends DataClass implements Insertable<WorkoutPlan> {
  final int id;
  final String name;
  final String? notizen;
  final DateTime createdAt;
  const WorkoutPlan(
      {required this.id,
      required this.name,
      this.notizen,
      required this.createdAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['name'] = Variable<String>(name);
    if (!nullToAbsent || notizen != null) {
      map['notizen'] = Variable<String>(notizen);
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  WorkoutPlansCompanion toCompanion(bool nullToAbsent) {
    return WorkoutPlansCompanion(
      id: Value(id),
      name: Value(name),
      notizen: notizen == null && nullToAbsent
          ? const Value.absent()
          : Value(notizen),
      createdAt: Value(createdAt),
    );
  }

  factory WorkoutPlan.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return WorkoutPlan(
      id: serializer.fromJson<int>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      notizen: serializer.fromJson<String?>(json['notizen']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'name': serializer.toJson<String>(name),
      'notizen': serializer.toJson<String?>(notizen),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  WorkoutPlan copyWith(
          {int? id,
          String? name,
          Value<String?> notizen = const Value.absent(),
          DateTime? createdAt}) =>
      WorkoutPlan(
        id: id ?? this.id,
        name: name ?? this.name,
        notizen: notizen.present ? notizen.value : this.notizen,
        createdAt: createdAt ?? this.createdAt,
      );
  WorkoutPlan copyWithCompanion(WorkoutPlansCompanion data) {
    return WorkoutPlan(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      notizen: data.notizen.present ? data.notizen.value : this.notizen,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('WorkoutPlan(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('notizen: $notizen, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, name, notizen, createdAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is WorkoutPlan &&
          other.id == this.id &&
          other.name == this.name &&
          other.notizen == this.notizen &&
          other.createdAt == this.createdAt);
}

class WorkoutPlansCompanion extends UpdateCompanion<WorkoutPlan> {
  final Value<int> id;
  final Value<String> name;
  final Value<String?> notizen;
  final Value<DateTime> createdAt;
  const WorkoutPlansCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.notizen = const Value.absent(),
    this.createdAt = const Value.absent(),
  });
  WorkoutPlansCompanion.insert({
    this.id = const Value.absent(),
    required String name,
    this.notizen = const Value.absent(),
    this.createdAt = const Value.absent(),
  }) : name = Value(name);
  static Insertable<WorkoutPlan> custom({
    Expression<int>? id,
    Expression<String>? name,
    Expression<String>? notizen,
    Expression<DateTime>? createdAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (notizen != null) 'notizen': notizen,
      if (createdAt != null) 'created_at': createdAt,
    });
  }

  WorkoutPlansCompanion copyWith(
      {Value<int>? id,
      Value<String>? name,
      Value<String?>? notizen,
      Value<DateTime>? createdAt}) {
    return WorkoutPlansCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      notizen: notizen ?? this.notizen,
      createdAt: createdAt ?? this.createdAt,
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
    if (notizen.present) {
      map['notizen'] = Variable<String>(notizen.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('WorkoutPlansCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('notizen: $notizen, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }
}

class $PlanDaysTable extends PlanDays with TableInfo<$PlanDaysTable, PlanDay> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PlanDaysTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      hasAutoIncrement: true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'));
  static const VerificationMeta _planIdMeta = const VerificationMeta('planId');
  @override
  late final GeneratedColumn<int> planId = GeneratedColumn<int>(
      'plan_id', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: true,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('REFERENCES workout_plans (id)'));
  static const VerificationMeta _weekdayMeta =
      const VerificationMeta('weekday');
  @override
  late final GeneratedColumn<int> weekday = GeneratedColumn<int>(
      'weekday', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _labelMeta = const VerificationMeta('label');
  @override
  late final GeneratedColumn<String> label = GeneratedColumn<String>(
      'label', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  @override
  List<GeneratedColumn> get $columns => [id, planId, weekday, label];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'plan_days';
  @override
  VerificationContext validateIntegrity(Insertable<PlanDay> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('plan_id')) {
      context.handle(_planIdMeta,
          planId.isAcceptableOrUnknown(data['plan_id']!, _planIdMeta));
    } else if (isInserting) {
      context.missing(_planIdMeta);
    }
    if (data.containsKey('weekday')) {
      context.handle(_weekdayMeta,
          weekday.isAcceptableOrUnknown(data['weekday']!, _weekdayMeta));
    } else if (isInserting) {
      context.missing(_weekdayMeta);
    }
    if (data.containsKey('label')) {
      context.handle(
          _labelMeta, label.isAcceptableOrUnknown(data['label']!, _labelMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  PlanDay map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PlanDay(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      planId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}plan_id'])!,
      weekday: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}weekday'])!,
      label: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}label']),
    );
  }

  @override
  $PlanDaysTable createAlias(String alias) {
    return $PlanDaysTable(attachedDatabase, alias);
  }
}

class PlanDay extends DataClass implements Insertable<PlanDay> {
  final int id;
  final int planId;
  final int weekday;
  final String? label;
  const PlanDay(
      {required this.id,
      required this.planId,
      required this.weekday,
      this.label});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['plan_id'] = Variable<int>(planId);
    map['weekday'] = Variable<int>(weekday);
    if (!nullToAbsent || label != null) {
      map['label'] = Variable<String>(label);
    }
    return map;
  }

  PlanDaysCompanion toCompanion(bool nullToAbsent) {
    return PlanDaysCompanion(
      id: Value(id),
      planId: Value(planId),
      weekday: Value(weekday),
      label:
          label == null && nullToAbsent ? const Value.absent() : Value(label),
    );
  }

  factory PlanDay.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PlanDay(
      id: serializer.fromJson<int>(json['id']),
      planId: serializer.fromJson<int>(json['planId']),
      weekday: serializer.fromJson<int>(json['weekday']),
      label: serializer.fromJson<String?>(json['label']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'planId': serializer.toJson<int>(planId),
      'weekday': serializer.toJson<int>(weekday),
      'label': serializer.toJson<String?>(label),
    };
  }

  PlanDay copyWith(
          {int? id,
          int? planId,
          int? weekday,
          Value<String?> label = const Value.absent()}) =>
      PlanDay(
        id: id ?? this.id,
        planId: planId ?? this.planId,
        weekday: weekday ?? this.weekday,
        label: label.present ? label.value : this.label,
      );
  PlanDay copyWithCompanion(PlanDaysCompanion data) {
    return PlanDay(
      id: data.id.present ? data.id.value : this.id,
      planId: data.planId.present ? data.planId.value : this.planId,
      weekday: data.weekday.present ? data.weekday.value : this.weekday,
      label: data.label.present ? data.label.value : this.label,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PlanDay(')
          ..write('id: $id, ')
          ..write('planId: $planId, ')
          ..write('weekday: $weekday, ')
          ..write('label: $label')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, planId, weekday, label);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PlanDay &&
          other.id == this.id &&
          other.planId == this.planId &&
          other.weekday == this.weekday &&
          other.label == this.label);
}

class PlanDaysCompanion extends UpdateCompanion<PlanDay> {
  final Value<int> id;
  final Value<int> planId;
  final Value<int> weekday;
  final Value<String?> label;
  const PlanDaysCompanion({
    this.id = const Value.absent(),
    this.planId = const Value.absent(),
    this.weekday = const Value.absent(),
    this.label = const Value.absent(),
  });
  PlanDaysCompanion.insert({
    this.id = const Value.absent(),
    required int planId,
    required int weekday,
    this.label = const Value.absent(),
  })  : planId = Value(planId),
        weekday = Value(weekday);
  static Insertable<PlanDay> custom({
    Expression<int>? id,
    Expression<int>? planId,
    Expression<int>? weekday,
    Expression<String>? label,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (planId != null) 'plan_id': planId,
      if (weekday != null) 'weekday': weekday,
      if (label != null) 'label': label,
    });
  }

  PlanDaysCompanion copyWith(
      {Value<int>? id,
      Value<int>? planId,
      Value<int>? weekday,
      Value<String?>? label}) {
    return PlanDaysCompanion(
      id: id ?? this.id,
      planId: planId ?? this.planId,
      weekday: weekday ?? this.weekday,
      label: label ?? this.label,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (planId.present) {
      map['plan_id'] = Variable<int>(planId.value);
    }
    if (weekday.present) {
      map['weekday'] = Variable<int>(weekday.value);
    }
    if (label.present) {
      map['label'] = Variable<String>(label.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PlanDaysCompanion(')
          ..write('id: $id, ')
          ..write('planId: $planId, ')
          ..write('weekday: $weekday, ')
          ..write('label: $label')
          ..write(')'))
        .toString();
  }
}

class $PlanExercisesTable extends PlanExercises
    with TableInfo<$PlanExercisesTable, PlanExercise> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PlanExercisesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      hasAutoIncrement: true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'));
  static const VerificationMeta _dayIdMeta = const VerificationMeta('dayId');
  @override
  late final GeneratedColumn<int> dayId = GeneratedColumn<int>(
      'day_id', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: true,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('REFERENCES plan_days (id)'));
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
      'name', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _sortIndexMeta =
      const VerificationMeta('sortIndex');
  @override
  late final GeneratedColumn<int> sortIndex = GeneratedColumn<int>(
      'sort_index', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _setsMeta = const VerificationMeta('sets');
  @override
  late final GeneratedColumn<int> sets = GeneratedColumn<int>(
      'sets', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(3));
  static const VerificationMeta _repsMeta = const VerificationMeta('reps');
  @override
  late final GeneratedColumn<int> reps = GeneratedColumn<int>(
      'reps', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(10));
  static const VerificationMeta _weightKgMeta =
      const VerificationMeta('weightKg');
  @override
  late final GeneratedColumn<double> weightKg = GeneratedColumn<double>(
      'weight_kg', aliasedName, true,
      type: DriftSqlType.double, requiredDuringInsert: false);
  static const VerificationMeta _restSecMeta =
      const VerificationMeta('restSec');
  @override
  late final GeneratedColumn<int> restSec = GeneratedColumn<int>(
      'rest_sec', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(90));
  @override
  List<GeneratedColumn> get $columns =>
      [id, dayId, name, sortIndex, sets, reps, weightKg, restSec];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'plan_exercises';
  @override
  VerificationContext validateIntegrity(Insertable<PlanExercise> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('day_id')) {
      context.handle(
          _dayIdMeta, dayId.isAcceptableOrUnknown(data['day_id']!, _dayIdMeta));
    } else if (isInserting) {
      context.missing(_dayIdMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
          _nameMeta, name.isAcceptableOrUnknown(data['name']!, _nameMeta));
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('sort_index')) {
      context.handle(_sortIndexMeta,
          sortIndex.isAcceptableOrUnknown(data['sort_index']!, _sortIndexMeta));
    } else if (isInserting) {
      context.missing(_sortIndexMeta);
    }
    if (data.containsKey('sets')) {
      context.handle(
          _setsMeta, sets.isAcceptableOrUnknown(data['sets']!, _setsMeta));
    }
    if (data.containsKey('reps')) {
      context.handle(
          _repsMeta, reps.isAcceptableOrUnknown(data['reps']!, _repsMeta));
    }
    if (data.containsKey('weight_kg')) {
      context.handle(_weightKgMeta,
          weightKg.isAcceptableOrUnknown(data['weight_kg']!, _weightKgMeta));
    }
    if (data.containsKey('rest_sec')) {
      context.handle(_restSecMeta,
          restSec.isAcceptableOrUnknown(data['rest_sec']!, _restSecMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  PlanExercise map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PlanExercise(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      dayId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}day_id'])!,
      name: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}name'])!,
      sortIndex: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}sort_index'])!,
      sets: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}sets'])!,
      reps: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}reps'])!,
      weightKg: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}weight_kg']),
      restSec: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}rest_sec'])!,
    );
  }

  @override
  $PlanExercisesTable createAlias(String alias) {
    return $PlanExercisesTable(attachedDatabase, alias);
  }
}

class PlanExercise extends DataClass implements Insertable<PlanExercise> {
  final int id;
  final int dayId;
  final String name;
  final int sortIndex;
  final int sets;
  final int reps;
  final double? weightKg;
  final int restSec;
  const PlanExercise(
      {required this.id,
      required this.dayId,
      required this.name,
      required this.sortIndex,
      required this.sets,
      required this.reps,
      this.weightKg,
      required this.restSec});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['day_id'] = Variable<int>(dayId);
    map['name'] = Variable<String>(name);
    map['sort_index'] = Variable<int>(sortIndex);
    map['sets'] = Variable<int>(sets);
    map['reps'] = Variable<int>(reps);
    if (!nullToAbsent || weightKg != null) {
      map['weight_kg'] = Variable<double>(weightKg);
    }
    map['rest_sec'] = Variable<int>(restSec);
    return map;
  }

  PlanExercisesCompanion toCompanion(bool nullToAbsent) {
    return PlanExercisesCompanion(
      id: Value(id),
      dayId: Value(dayId),
      name: Value(name),
      sortIndex: Value(sortIndex),
      sets: Value(sets),
      reps: Value(reps),
      weightKg: weightKg == null && nullToAbsent
          ? const Value.absent()
          : Value(weightKg),
      restSec: Value(restSec),
    );
  }

  factory PlanExercise.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PlanExercise(
      id: serializer.fromJson<int>(json['id']),
      dayId: serializer.fromJson<int>(json['dayId']),
      name: serializer.fromJson<String>(json['name']),
      sortIndex: serializer.fromJson<int>(json['sortIndex']),
      sets: serializer.fromJson<int>(json['sets']),
      reps: serializer.fromJson<int>(json['reps']),
      weightKg: serializer.fromJson<double?>(json['weightKg']),
      restSec: serializer.fromJson<int>(json['restSec']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'dayId': serializer.toJson<int>(dayId),
      'name': serializer.toJson<String>(name),
      'sortIndex': serializer.toJson<int>(sortIndex),
      'sets': serializer.toJson<int>(sets),
      'reps': serializer.toJson<int>(reps),
      'weightKg': serializer.toJson<double?>(weightKg),
      'restSec': serializer.toJson<int>(restSec),
    };
  }

  PlanExercise copyWith(
          {int? id,
          int? dayId,
          String? name,
          int? sortIndex,
          int? sets,
          int? reps,
          Value<double?> weightKg = const Value.absent(),
          int? restSec}) =>
      PlanExercise(
        id: id ?? this.id,
        dayId: dayId ?? this.dayId,
        name: name ?? this.name,
        sortIndex: sortIndex ?? this.sortIndex,
        sets: sets ?? this.sets,
        reps: reps ?? this.reps,
        weightKg: weightKg.present ? weightKg.value : this.weightKg,
        restSec: restSec ?? this.restSec,
      );
  PlanExercise copyWithCompanion(PlanExercisesCompanion data) {
    return PlanExercise(
      id: data.id.present ? data.id.value : this.id,
      dayId: data.dayId.present ? data.dayId.value : this.dayId,
      name: data.name.present ? data.name.value : this.name,
      sortIndex: data.sortIndex.present ? data.sortIndex.value : this.sortIndex,
      sets: data.sets.present ? data.sets.value : this.sets,
      reps: data.reps.present ? data.reps.value : this.reps,
      weightKg: data.weightKg.present ? data.weightKg.value : this.weightKg,
      restSec: data.restSec.present ? data.restSec.value : this.restSec,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PlanExercise(')
          ..write('id: $id, ')
          ..write('dayId: $dayId, ')
          ..write('name: $name, ')
          ..write('sortIndex: $sortIndex, ')
          ..write('sets: $sets, ')
          ..write('reps: $reps, ')
          ..write('weightKg: $weightKg, ')
          ..write('restSec: $restSec')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, dayId, name, sortIndex, sets, reps, weightKg, restSec);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PlanExercise &&
          other.id == this.id &&
          other.dayId == this.dayId &&
          other.name == this.name &&
          other.sortIndex == this.sortIndex &&
          other.sets == this.sets &&
          other.reps == this.reps &&
          other.weightKg == this.weightKg &&
          other.restSec == this.restSec);
}

class PlanExercisesCompanion extends UpdateCompanion<PlanExercise> {
  final Value<int> id;
  final Value<int> dayId;
  final Value<String> name;
  final Value<int> sortIndex;
  final Value<int> sets;
  final Value<int> reps;
  final Value<double?> weightKg;
  final Value<int> restSec;
  const PlanExercisesCompanion({
    this.id = const Value.absent(),
    this.dayId = const Value.absent(),
    this.name = const Value.absent(),
    this.sortIndex = const Value.absent(),
    this.sets = const Value.absent(),
    this.reps = const Value.absent(),
    this.weightKg = const Value.absent(),
    this.restSec = const Value.absent(),
  });
  PlanExercisesCompanion.insert({
    this.id = const Value.absent(),
    required int dayId,
    required String name,
    required int sortIndex,
    this.sets = const Value.absent(),
    this.reps = const Value.absent(),
    this.weightKg = const Value.absent(),
    this.restSec = const Value.absent(),
  })  : dayId = Value(dayId),
        name = Value(name),
        sortIndex = Value(sortIndex);
  static Insertable<PlanExercise> custom({
    Expression<int>? id,
    Expression<int>? dayId,
    Expression<String>? name,
    Expression<int>? sortIndex,
    Expression<int>? sets,
    Expression<int>? reps,
    Expression<double>? weightKg,
    Expression<int>? restSec,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (dayId != null) 'day_id': dayId,
      if (name != null) 'name': name,
      if (sortIndex != null) 'sort_index': sortIndex,
      if (sets != null) 'sets': sets,
      if (reps != null) 'reps': reps,
      if (weightKg != null) 'weight_kg': weightKg,
      if (restSec != null) 'rest_sec': restSec,
    });
  }

  PlanExercisesCompanion copyWith(
      {Value<int>? id,
      Value<int>? dayId,
      Value<String>? name,
      Value<int>? sortIndex,
      Value<int>? sets,
      Value<int>? reps,
      Value<double?>? weightKg,
      Value<int>? restSec}) {
    return PlanExercisesCompanion(
      id: id ?? this.id,
      dayId: dayId ?? this.dayId,
      name: name ?? this.name,
      sortIndex: sortIndex ?? this.sortIndex,
      sets: sets ?? this.sets,
      reps: reps ?? this.reps,
      weightKg: weightKg ?? this.weightKg,
      restSec: restSec ?? this.restSec,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (dayId.present) {
      map['day_id'] = Variable<int>(dayId.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (sortIndex.present) {
      map['sort_index'] = Variable<int>(sortIndex.value);
    }
    if (sets.present) {
      map['sets'] = Variable<int>(sets.value);
    }
    if (reps.present) {
      map['reps'] = Variable<int>(reps.value);
    }
    if (weightKg.present) {
      map['weight_kg'] = Variable<double>(weightKg.value);
    }
    if (restSec.present) {
      map['rest_sec'] = Variable<int>(restSec.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PlanExercisesCompanion(')
          ..write('id: $id, ')
          ..write('dayId: $dayId, ')
          ..write('name: $name, ')
          ..write('sortIndex: $sortIndex, ')
          ..write('sets: $sets, ')
          ..write('reps: $reps, ')
          ..write('weightKg: $weightKg, ')
          ..write('restSec: $restSec')
          ..write(')'))
        .toString();
  }
}

class $WorkoutSessionsTable extends WorkoutSessions
    with TableInfo<$WorkoutSessionsTable, WorkoutSession> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $WorkoutSessionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      hasAutoIncrement: true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'));
  static const VerificationMeta _clientIdMeta =
      const VerificationMeta('clientId');
  @override
  late final GeneratedColumn<String> clientId = GeneratedColumn<String>(
      'client_id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
      'name', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _planIdMeta = const VerificationMeta('planId');
  @override
  late final GeneratedColumn<int> planId = GeneratedColumn<int>(
      'plan_id', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _planTagMeta =
      const VerificationMeta('planTag');
  @override
  late final GeneratedColumn<String> planTag = GeneratedColumn<String>(
      'plan_tag', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _startedAtMeta =
      const VerificationMeta('startedAt');
  @override
  late final GeneratedColumn<DateTime> startedAt = GeneratedColumn<DateTime>(
      'started_at', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  static const VerificationMeta _endedAtMeta =
      const VerificationMeta('endedAt');
  @override
  late final GeneratedColumn<DateTime> endedAt = GeneratedColumn<DateTime>(
      'ended_at', aliasedName, true,
      type: DriftSqlType.dateTime, requiredDuringInsert: false);
  static const VerificationMeta _notesMeta = const VerificationMeta('notes');
  @override
  late final GeneratedColumn<String> notes = GeneratedColumn<String>(
      'notes', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _syncedMeta = const VerificationMeta('synced');
  @override
  late final GeneratedColumn<bool> synced = GeneratedColumn<bool>(
      'synced', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("synced" IN (0, 1))'),
      defaultValue: const Constant(false));
  @override
  List<GeneratedColumn> get $columns =>
      [id, clientId, name, planId, planTag, startedAt, endedAt, notes, synced];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'workout_sessions';
  @override
  VerificationContext validateIntegrity(Insertable<WorkoutSession> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('client_id')) {
      context.handle(_clientIdMeta,
          clientId.isAcceptableOrUnknown(data['client_id']!, _clientIdMeta));
    } else if (isInserting) {
      context.missing(_clientIdMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
          _nameMeta, name.isAcceptableOrUnknown(data['name']!, _nameMeta));
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('plan_id')) {
      context.handle(_planIdMeta,
          planId.isAcceptableOrUnknown(data['plan_id']!, _planIdMeta));
    }
    if (data.containsKey('plan_tag')) {
      context.handle(_planTagMeta,
          planTag.isAcceptableOrUnknown(data['plan_tag']!, _planTagMeta));
    }
    if (data.containsKey('started_at')) {
      context.handle(_startedAtMeta,
          startedAt.isAcceptableOrUnknown(data['started_at']!, _startedAtMeta));
    } else if (isInserting) {
      context.missing(_startedAtMeta);
    }
    if (data.containsKey('ended_at')) {
      context.handle(_endedAtMeta,
          endedAt.isAcceptableOrUnknown(data['ended_at']!, _endedAtMeta));
    }
    if (data.containsKey('notes')) {
      context.handle(
          _notesMeta, notes.isAcceptableOrUnknown(data['notes']!, _notesMeta));
    }
    if (data.containsKey('synced')) {
      context.handle(_syncedMeta,
          synced.isAcceptableOrUnknown(data['synced']!, _syncedMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  WorkoutSession map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return WorkoutSession(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      clientId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}client_id'])!,
      name: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}name'])!,
      planId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}plan_id']),
      planTag: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}plan_tag']),
      startedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}started_at'])!,
      endedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}ended_at']),
      notes: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}notes']),
      synced: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}synced'])!,
    );
  }

  @override
  $WorkoutSessionsTable createAlias(String alias) {
    return $WorkoutSessionsTable(attachedDatabase, alias);
  }
}

class WorkoutSession extends DataClass implements Insertable<WorkoutSession> {
  final int id;
  final String clientId;
  final String name;
  final int? planId;
  final String? planTag;
  final DateTime startedAt;
  final DateTime? endedAt;
  final String? notes;
  final bool synced;
  const WorkoutSession(
      {required this.id,
      required this.clientId,
      required this.name,
      this.planId,
      this.planTag,
      required this.startedAt,
      this.endedAt,
      this.notes,
      required this.synced});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['client_id'] = Variable<String>(clientId);
    map['name'] = Variable<String>(name);
    if (!nullToAbsent || planId != null) {
      map['plan_id'] = Variable<int>(planId);
    }
    if (!nullToAbsent || planTag != null) {
      map['plan_tag'] = Variable<String>(planTag);
    }
    map['started_at'] = Variable<DateTime>(startedAt);
    if (!nullToAbsent || endedAt != null) {
      map['ended_at'] = Variable<DateTime>(endedAt);
    }
    if (!nullToAbsent || notes != null) {
      map['notes'] = Variable<String>(notes);
    }
    map['synced'] = Variable<bool>(synced);
    return map;
  }

  WorkoutSessionsCompanion toCompanion(bool nullToAbsent) {
    return WorkoutSessionsCompanion(
      id: Value(id),
      clientId: Value(clientId),
      name: Value(name),
      planId:
          planId == null && nullToAbsent ? const Value.absent() : Value(planId),
      planTag: planTag == null && nullToAbsent
          ? const Value.absent()
          : Value(planTag),
      startedAt: Value(startedAt),
      endedAt: endedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(endedAt),
      notes:
          notes == null && nullToAbsent ? const Value.absent() : Value(notes),
      synced: Value(synced),
    );
  }

  factory WorkoutSession.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return WorkoutSession(
      id: serializer.fromJson<int>(json['id']),
      clientId: serializer.fromJson<String>(json['clientId']),
      name: serializer.fromJson<String>(json['name']),
      planId: serializer.fromJson<int?>(json['planId']),
      planTag: serializer.fromJson<String?>(json['planTag']),
      startedAt: serializer.fromJson<DateTime>(json['startedAt']),
      endedAt: serializer.fromJson<DateTime?>(json['endedAt']),
      notes: serializer.fromJson<String?>(json['notes']),
      synced: serializer.fromJson<bool>(json['synced']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'clientId': serializer.toJson<String>(clientId),
      'name': serializer.toJson<String>(name),
      'planId': serializer.toJson<int?>(planId),
      'planTag': serializer.toJson<String?>(planTag),
      'startedAt': serializer.toJson<DateTime>(startedAt),
      'endedAt': serializer.toJson<DateTime?>(endedAt),
      'notes': serializer.toJson<String?>(notes),
      'synced': serializer.toJson<bool>(synced),
    };
  }

  WorkoutSession copyWith(
          {int? id,
          String? clientId,
          String? name,
          Value<int?> planId = const Value.absent(),
          Value<String?> planTag = const Value.absent(),
          DateTime? startedAt,
          Value<DateTime?> endedAt = const Value.absent(),
          Value<String?> notes = const Value.absent(),
          bool? synced}) =>
      WorkoutSession(
        id: id ?? this.id,
        clientId: clientId ?? this.clientId,
        name: name ?? this.name,
        planId: planId.present ? planId.value : this.planId,
        planTag: planTag.present ? planTag.value : this.planTag,
        startedAt: startedAt ?? this.startedAt,
        endedAt: endedAt.present ? endedAt.value : this.endedAt,
        notes: notes.present ? notes.value : this.notes,
        synced: synced ?? this.synced,
      );
  WorkoutSession copyWithCompanion(WorkoutSessionsCompanion data) {
    return WorkoutSession(
      id: data.id.present ? data.id.value : this.id,
      clientId: data.clientId.present ? data.clientId.value : this.clientId,
      name: data.name.present ? data.name.value : this.name,
      planId: data.planId.present ? data.planId.value : this.planId,
      planTag: data.planTag.present ? data.planTag.value : this.planTag,
      startedAt: data.startedAt.present ? data.startedAt.value : this.startedAt,
      endedAt: data.endedAt.present ? data.endedAt.value : this.endedAt,
      notes: data.notes.present ? data.notes.value : this.notes,
      synced: data.synced.present ? data.synced.value : this.synced,
    );
  }

  @override
  String toString() {
    return (StringBuffer('WorkoutSession(')
          ..write('id: $id, ')
          ..write('clientId: $clientId, ')
          ..write('name: $name, ')
          ..write('planId: $planId, ')
          ..write('planTag: $planTag, ')
          ..write('startedAt: $startedAt, ')
          ..write('endedAt: $endedAt, ')
          ..write('notes: $notes, ')
          ..write('synced: $synced')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
      id, clientId, name, planId, planTag, startedAt, endedAt, notes, synced);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is WorkoutSession &&
          other.id == this.id &&
          other.clientId == this.clientId &&
          other.name == this.name &&
          other.planId == this.planId &&
          other.planTag == this.planTag &&
          other.startedAt == this.startedAt &&
          other.endedAt == this.endedAt &&
          other.notes == this.notes &&
          other.synced == this.synced);
}

class WorkoutSessionsCompanion extends UpdateCompanion<WorkoutSession> {
  final Value<int> id;
  final Value<String> clientId;
  final Value<String> name;
  final Value<int?> planId;
  final Value<String?> planTag;
  final Value<DateTime> startedAt;
  final Value<DateTime?> endedAt;
  final Value<String?> notes;
  final Value<bool> synced;
  const WorkoutSessionsCompanion({
    this.id = const Value.absent(),
    this.clientId = const Value.absent(),
    this.name = const Value.absent(),
    this.planId = const Value.absent(),
    this.planTag = const Value.absent(),
    this.startedAt = const Value.absent(),
    this.endedAt = const Value.absent(),
    this.notes = const Value.absent(),
    this.synced = const Value.absent(),
  });
  WorkoutSessionsCompanion.insert({
    this.id = const Value.absent(),
    required String clientId,
    required String name,
    this.planId = const Value.absent(),
    this.planTag = const Value.absent(),
    required DateTime startedAt,
    this.endedAt = const Value.absent(),
    this.notes = const Value.absent(),
    this.synced = const Value.absent(),
  })  : clientId = Value(clientId),
        name = Value(name),
        startedAt = Value(startedAt);
  static Insertable<WorkoutSession> custom({
    Expression<int>? id,
    Expression<String>? clientId,
    Expression<String>? name,
    Expression<int>? planId,
    Expression<String>? planTag,
    Expression<DateTime>? startedAt,
    Expression<DateTime>? endedAt,
    Expression<String>? notes,
    Expression<bool>? synced,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (clientId != null) 'client_id': clientId,
      if (name != null) 'name': name,
      if (planId != null) 'plan_id': planId,
      if (planTag != null) 'plan_tag': planTag,
      if (startedAt != null) 'started_at': startedAt,
      if (endedAt != null) 'ended_at': endedAt,
      if (notes != null) 'notes': notes,
      if (synced != null) 'synced': synced,
    });
  }

  WorkoutSessionsCompanion copyWith(
      {Value<int>? id,
      Value<String>? clientId,
      Value<String>? name,
      Value<int?>? planId,
      Value<String?>? planTag,
      Value<DateTime>? startedAt,
      Value<DateTime?>? endedAt,
      Value<String?>? notes,
      Value<bool>? synced}) {
    return WorkoutSessionsCompanion(
      id: id ?? this.id,
      clientId: clientId ?? this.clientId,
      name: name ?? this.name,
      planId: planId ?? this.planId,
      planTag: planTag ?? this.planTag,
      startedAt: startedAt ?? this.startedAt,
      endedAt: endedAt ?? this.endedAt,
      notes: notes ?? this.notes,
      synced: synced ?? this.synced,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (clientId.present) {
      map['client_id'] = Variable<String>(clientId.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (planId.present) {
      map['plan_id'] = Variable<int>(planId.value);
    }
    if (planTag.present) {
      map['plan_tag'] = Variable<String>(planTag.value);
    }
    if (startedAt.present) {
      map['started_at'] = Variable<DateTime>(startedAt.value);
    }
    if (endedAt.present) {
      map['ended_at'] = Variable<DateTime>(endedAt.value);
    }
    if (notes.present) {
      map['notes'] = Variable<String>(notes.value);
    }
    if (synced.present) {
      map['synced'] = Variable<bool>(synced.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('WorkoutSessionsCompanion(')
          ..write('id: $id, ')
          ..write('clientId: $clientId, ')
          ..write('name: $name, ')
          ..write('planId: $planId, ')
          ..write('planTag: $planTag, ')
          ..write('startedAt: $startedAt, ')
          ..write('endedAt: $endedAt, ')
          ..write('notes: $notes, ')
          ..write('synced: $synced')
          ..write(')'))
        .toString();
  }
}

class $SessionSetsTable extends SessionSets
    with TableInfo<$SessionSetsTable, SessionSet> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SessionSetsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      hasAutoIncrement: true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'));
  static const VerificationMeta _sessionIdMeta =
      const VerificationMeta('sessionId');
  @override
  late final GeneratedColumn<int> sessionId = GeneratedColumn<int>(
      'session_id', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: true,
      defaultConstraints: GeneratedColumn.constraintIsAlways(
          'REFERENCES workout_sessions (id)'));
  static const VerificationMeta _exerciseMeta =
      const VerificationMeta('exercise');
  @override
  late final GeneratedColumn<String> exercise = GeneratedColumn<String>(
      'exercise', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _setNrMeta = const VerificationMeta('setNr');
  @override
  late final GeneratedColumn<int> setNr = GeneratedColumn<int>(
      'set_nr', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _repsMeta = const VerificationMeta('reps');
  @override
  late final GeneratedColumn<int> reps = GeneratedColumn<int>(
      'reps', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _weightKgMeta =
      const VerificationMeta('weightKg');
  @override
  late final GeneratedColumn<double> weightKg = GeneratedColumn<double>(
      'weight_kg', aliasedName, true,
      type: DriftSqlType.double, requiredDuringInsert: false);
  static const VerificationMeta _rpeMeta = const VerificationMeta('rpe');
  @override
  late final GeneratedColumn<double> rpe = GeneratedColumn<double>(
      'rpe', aliasedName, true,
      type: DriftSqlType.double, requiredDuringInsert: false);
  static const VerificationMeta _doneMeta = const VerificationMeta('done');
  @override
  late final GeneratedColumn<bool> done = GeneratedColumn<bool>(
      'done', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("done" IN (0, 1))'),
      defaultValue: const Constant(false));
  @override
  List<GeneratedColumn> get $columns =>
      [id, sessionId, exercise, setNr, reps, weightKg, rpe, done];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'session_sets';
  @override
  VerificationContext validateIntegrity(Insertable<SessionSet> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('session_id')) {
      context.handle(_sessionIdMeta,
          sessionId.isAcceptableOrUnknown(data['session_id']!, _sessionIdMeta));
    } else if (isInserting) {
      context.missing(_sessionIdMeta);
    }
    if (data.containsKey('exercise')) {
      context.handle(_exerciseMeta,
          exercise.isAcceptableOrUnknown(data['exercise']!, _exerciseMeta));
    } else if (isInserting) {
      context.missing(_exerciseMeta);
    }
    if (data.containsKey('set_nr')) {
      context.handle(
          _setNrMeta, setNr.isAcceptableOrUnknown(data['set_nr']!, _setNrMeta));
    } else if (isInserting) {
      context.missing(_setNrMeta);
    }
    if (data.containsKey('reps')) {
      context.handle(
          _repsMeta, reps.isAcceptableOrUnknown(data['reps']!, _repsMeta));
    }
    if (data.containsKey('weight_kg')) {
      context.handle(_weightKgMeta,
          weightKg.isAcceptableOrUnknown(data['weight_kg']!, _weightKgMeta));
    }
    if (data.containsKey('rpe')) {
      context.handle(
          _rpeMeta, rpe.isAcceptableOrUnknown(data['rpe']!, _rpeMeta));
    }
    if (data.containsKey('done')) {
      context.handle(
          _doneMeta, done.isAcceptableOrUnknown(data['done']!, _doneMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  SessionSet map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SessionSet(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      sessionId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}session_id'])!,
      exercise: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}exercise'])!,
      setNr: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}set_nr'])!,
      reps: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}reps']),
      weightKg: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}weight_kg']),
      rpe: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}rpe']),
      done: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}done'])!,
    );
  }

  @override
  $SessionSetsTable createAlias(String alias) {
    return $SessionSetsTable(attachedDatabase, alias);
  }
}

class SessionSet extends DataClass implements Insertable<SessionSet> {
  final int id;
  final int sessionId;
  final String exercise;
  final int setNr;
  final int? reps;
  final double? weightKg;
  final double? rpe;
  final bool done;
  const SessionSet(
      {required this.id,
      required this.sessionId,
      required this.exercise,
      required this.setNr,
      this.reps,
      this.weightKg,
      this.rpe,
      required this.done});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['session_id'] = Variable<int>(sessionId);
    map['exercise'] = Variable<String>(exercise);
    map['set_nr'] = Variable<int>(setNr);
    if (!nullToAbsent || reps != null) {
      map['reps'] = Variable<int>(reps);
    }
    if (!nullToAbsent || weightKg != null) {
      map['weight_kg'] = Variable<double>(weightKg);
    }
    if (!nullToAbsent || rpe != null) {
      map['rpe'] = Variable<double>(rpe);
    }
    map['done'] = Variable<bool>(done);
    return map;
  }

  SessionSetsCompanion toCompanion(bool nullToAbsent) {
    return SessionSetsCompanion(
      id: Value(id),
      sessionId: Value(sessionId),
      exercise: Value(exercise),
      setNr: Value(setNr),
      reps: reps == null && nullToAbsent ? const Value.absent() : Value(reps),
      weightKg: weightKg == null && nullToAbsent
          ? const Value.absent()
          : Value(weightKg),
      rpe: rpe == null && nullToAbsent ? const Value.absent() : Value(rpe),
      done: Value(done),
    );
  }

  factory SessionSet.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SessionSet(
      id: serializer.fromJson<int>(json['id']),
      sessionId: serializer.fromJson<int>(json['sessionId']),
      exercise: serializer.fromJson<String>(json['exercise']),
      setNr: serializer.fromJson<int>(json['setNr']),
      reps: serializer.fromJson<int?>(json['reps']),
      weightKg: serializer.fromJson<double?>(json['weightKg']),
      rpe: serializer.fromJson<double?>(json['rpe']),
      done: serializer.fromJson<bool>(json['done']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'sessionId': serializer.toJson<int>(sessionId),
      'exercise': serializer.toJson<String>(exercise),
      'setNr': serializer.toJson<int>(setNr),
      'reps': serializer.toJson<int?>(reps),
      'weightKg': serializer.toJson<double?>(weightKg),
      'rpe': serializer.toJson<double?>(rpe),
      'done': serializer.toJson<bool>(done),
    };
  }

  SessionSet copyWith(
          {int? id,
          int? sessionId,
          String? exercise,
          int? setNr,
          Value<int?> reps = const Value.absent(),
          Value<double?> weightKg = const Value.absent(),
          Value<double?> rpe = const Value.absent(),
          bool? done}) =>
      SessionSet(
        id: id ?? this.id,
        sessionId: sessionId ?? this.sessionId,
        exercise: exercise ?? this.exercise,
        setNr: setNr ?? this.setNr,
        reps: reps.present ? reps.value : this.reps,
        weightKg: weightKg.present ? weightKg.value : this.weightKg,
        rpe: rpe.present ? rpe.value : this.rpe,
        done: done ?? this.done,
      );
  SessionSet copyWithCompanion(SessionSetsCompanion data) {
    return SessionSet(
      id: data.id.present ? data.id.value : this.id,
      sessionId: data.sessionId.present ? data.sessionId.value : this.sessionId,
      exercise: data.exercise.present ? data.exercise.value : this.exercise,
      setNr: data.setNr.present ? data.setNr.value : this.setNr,
      reps: data.reps.present ? data.reps.value : this.reps,
      weightKg: data.weightKg.present ? data.weightKg.value : this.weightKg,
      rpe: data.rpe.present ? data.rpe.value : this.rpe,
      done: data.done.present ? data.done.value : this.done,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SessionSet(')
          ..write('id: $id, ')
          ..write('sessionId: $sessionId, ')
          ..write('exercise: $exercise, ')
          ..write('setNr: $setNr, ')
          ..write('reps: $reps, ')
          ..write('weightKg: $weightKg, ')
          ..write('rpe: $rpe, ')
          ..write('done: $done')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, sessionId, exercise, setNr, reps, weightKg, rpe, done);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SessionSet &&
          other.id == this.id &&
          other.sessionId == this.sessionId &&
          other.exercise == this.exercise &&
          other.setNr == this.setNr &&
          other.reps == this.reps &&
          other.weightKg == this.weightKg &&
          other.rpe == this.rpe &&
          other.done == this.done);
}

class SessionSetsCompanion extends UpdateCompanion<SessionSet> {
  final Value<int> id;
  final Value<int> sessionId;
  final Value<String> exercise;
  final Value<int> setNr;
  final Value<int?> reps;
  final Value<double?> weightKg;
  final Value<double?> rpe;
  final Value<bool> done;
  const SessionSetsCompanion({
    this.id = const Value.absent(),
    this.sessionId = const Value.absent(),
    this.exercise = const Value.absent(),
    this.setNr = const Value.absent(),
    this.reps = const Value.absent(),
    this.weightKg = const Value.absent(),
    this.rpe = const Value.absent(),
    this.done = const Value.absent(),
  });
  SessionSetsCompanion.insert({
    this.id = const Value.absent(),
    required int sessionId,
    required String exercise,
    required int setNr,
    this.reps = const Value.absent(),
    this.weightKg = const Value.absent(),
    this.rpe = const Value.absent(),
    this.done = const Value.absent(),
  })  : sessionId = Value(sessionId),
        exercise = Value(exercise),
        setNr = Value(setNr);
  static Insertable<SessionSet> custom({
    Expression<int>? id,
    Expression<int>? sessionId,
    Expression<String>? exercise,
    Expression<int>? setNr,
    Expression<int>? reps,
    Expression<double>? weightKg,
    Expression<double>? rpe,
    Expression<bool>? done,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (sessionId != null) 'session_id': sessionId,
      if (exercise != null) 'exercise': exercise,
      if (setNr != null) 'set_nr': setNr,
      if (reps != null) 'reps': reps,
      if (weightKg != null) 'weight_kg': weightKg,
      if (rpe != null) 'rpe': rpe,
      if (done != null) 'done': done,
    });
  }

  SessionSetsCompanion copyWith(
      {Value<int>? id,
      Value<int>? sessionId,
      Value<String>? exercise,
      Value<int>? setNr,
      Value<int?>? reps,
      Value<double?>? weightKg,
      Value<double?>? rpe,
      Value<bool>? done}) {
    return SessionSetsCompanion(
      id: id ?? this.id,
      sessionId: sessionId ?? this.sessionId,
      exercise: exercise ?? this.exercise,
      setNr: setNr ?? this.setNr,
      reps: reps ?? this.reps,
      weightKg: weightKg ?? this.weightKg,
      rpe: rpe ?? this.rpe,
      done: done ?? this.done,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (sessionId.present) {
      map['session_id'] = Variable<int>(sessionId.value);
    }
    if (exercise.present) {
      map['exercise'] = Variable<String>(exercise.value);
    }
    if (setNr.present) {
      map['set_nr'] = Variable<int>(setNr.value);
    }
    if (reps.present) {
      map['reps'] = Variable<int>(reps.value);
    }
    if (weightKg.present) {
      map['weight_kg'] = Variable<double>(weightKg.value);
    }
    if (rpe.present) {
      map['rpe'] = Variable<double>(rpe.value);
    }
    if (done.present) {
      map['done'] = Variable<bool>(done.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SessionSetsCompanion(')
          ..write('id: $id, ')
          ..write('sessionId: $sessionId, ')
          ..write('exercise: $exercise, ')
          ..write('setNr: $setNr, ')
          ..write('reps: $reps, ')
          ..write('weightKg: $weightKg, ')
          ..write('rpe: $rpe, ')
          ..write('done: $done')
          ..write(')'))
        .toString();
  }
}

class $CardioActivitiesTable extends CardioActivities
    with TableInfo<$CardioActivitiesTable, CardioActivity> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CardioActivitiesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      hasAutoIncrement: true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'));
  static const VerificationMeta _clientIdMeta =
      const VerificationMeta('clientId');
  @override
  late final GeneratedColumn<String> clientId = GeneratedColumn<String>(
      'client_id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _typMeta = const VerificationMeta('typ');
  @override
  late final GeneratedColumn<String> typ = GeneratedColumn<String>(
      'typ', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _startedAtMeta =
      const VerificationMeta('startedAt');
  @override
  late final GeneratedColumn<DateTime> startedAt = GeneratedColumn<DateTime>(
      'started_at', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  static const VerificationMeta _dauerSMeta = const VerificationMeta('dauerS');
  @override
  late final GeneratedColumn<int> dauerS = GeneratedColumn<int>(
      'dauer_s', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _distanzMMeta =
      const VerificationMeta('distanzM');
  @override
  late final GeneratedColumn<double> distanzM = GeneratedColumn<double>(
      'distanz_m', aliasedName, false,
      type: DriftSqlType.double, requiredDuringInsert: true);
  static const VerificationMeta _kcalMeta = const VerificationMeta('kcal');
  @override
  late final GeneratedColumn<int> kcal = GeneratedColumn<int>(
      'kcal', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _notizenMeta =
      const VerificationMeta('notizen');
  @override
  late final GeneratedColumn<String> notizen = GeneratedColumn<String>(
      'notizen', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _trackJsonMeta =
      const VerificationMeta('trackJson');
  @override
  late final GeneratedColumn<String> trackJson = GeneratedColumn<String>(
      'track_json', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _syncedMeta = const VerificationMeta('synced');
  @override
  late final GeneratedColumn<bool> synced = GeneratedColumn<bool>(
      'synced', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("synced" IN (0, 1))'),
      defaultValue: const Constant(false));
  @override
  List<GeneratedColumn> get $columns => [
        id,
        clientId,
        typ,
        startedAt,
        dauerS,
        distanzM,
        kcal,
        notizen,
        trackJson,
        synced
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'cardio_activities';
  @override
  VerificationContext validateIntegrity(Insertable<CardioActivity> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('client_id')) {
      context.handle(_clientIdMeta,
          clientId.isAcceptableOrUnknown(data['client_id']!, _clientIdMeta));
    } else if (isInserting) {
      context.missing(_clientIdMeta);
    }
    if (data.containsKey('typ')) {
      context.handle(
          _typMeta, typ.isAcceptableOrUnknown(data['typ']!, _typMeta));
    } else if (isInserting) {
      context.missing(_typMeta);
    }
    if (data.containsKey('started_at')) {
      context.handle(_startedAtMeta,
          startedAt.isAcceptableOrUnknown(data['started_at']!, _startedAtMeta));
    } else if (isInserting) {
      context.missing(_startedAtMeta);
    }
    if (data.containsKey('dauer_s')) {
      context.handle(_dauerSMeta,
          dauerS.isAcceptableOrUnknown(data['dauer_s']!, _dauerSMeta));
    } else if (isInserting) {
      context.missing(_dauerSMeta);
    }
    if (data.containsKey('distanz_m')) {
      context.handle(_distanzMMeta,
          distanzM.isAcceptableOrUnknown(data['distanz_m']!, _distanzMMeta));
    } else if (isInserting) {
      context.missing(_distanzMMeta);
    }
    if (data.containsKey('kcal')) {
      context.handle(
          _kcalMeta, kcal.isAcceptableOrUnknown(data['kcal']!, _kcalMeta));
    }
    if (data.containsKey('notizen')) {
      context.handle(_notizenMeta,
          notizen.isAcceptableOrUnknown(data['notizen']!, _notizenMeta));
    }
    if (data.containsKey('track_json')) {
      context.handle(_trackJsonMeta,
          trackJson.isAcceptableOrUnknown(data['track_json']!, _trackJsonMeta));
    }
    if (data.containsKey('synced')) {
      context.handle(_syncedMeta,
          synced.isAcceptableOrUnknown(data['synced']!, _syncedMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  CardioActivity map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CardioActivity(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      clientId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}client_id'])!,
      typ: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}typ'])!,
      startedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}started_at'])!,
      dauerS: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}dauer_s'])!,
      distanzM: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}distanz_m'])!,
      kcal: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}kcal']),
      notizen: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}notizen']),
      trackJson: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}track_json']),
      synced: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}synced'])!,
    );
  }

  @override
  $CardioActivitiesTable createAlias(String alias) {
    return $CardioActivitiesTable(attachedDatabase, alias);
  }
}

class CardioActivity extends DataClass implements Insertable<CardioActivity> {
  final int id;
  final String clientId;
  final String typ;
  final DateTime startedAt;
  final int dauerS;
  final double distanzM;
  final int? kcal;
  final String? notizen;
  final String? trackJson;
  final bool synced;
  const CardioActivity(
      {required this.id,
      required this.clientId,
      required this.typ,
      required this.startedAt,
      required this.dauerS,
      required this.distanzM,
      this.kcal,
      this.notizen,
      this.trackJson,
      required this.synced});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['client_id'] = Variable<String>(clientId);
    map['typ'] = Variable<String>(typ);
    map['started_at'] = Variable<DateTime>(startedAt);
    map['dauer_s'] = Variable<int>(dauerS);
    map['distanz_m'] = Variable<double>(distanzM);
    if (!nullToAbsent || kcal != null) {
      map['kcal'] = Variable<int>(kcal);
    }
    if (!nullToAbsent || notizen != null) {
      map['notizen'] = Variable<String>(notizen);
    }
    if (!nullToAbsent || trackJson != null) {
      map['track_json'] = Variable<String>(trackJson);
    }
    map['synced'] = Variable<bool>(synced);
    return map;
  }

  CardioActivitiesCompanion toCompanion(bool nullToAbsent) {
    return CardioActivitiesCompanion(
      id: Value(id),
      clientId: Value(clientId),
      typ: Value(typ),
      startedAt: Value(startedAt),
      dauerS: Value(dauerS),
      distanzM: Value(distanzM),
      kcal: kcal == null && nullToAbsent ? const Value.absent() : Value(kcal),
      notizen: notizen == null && nullToAbsent
          ? const Value.absent()
          : Value(notizen),
      trackJson: trackJson == null && nullToAbsent
          ? const Value.absent()
          : Value(trackJson),
      synced: Value(synced),
    );
  }

  factory CardioActivity.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CardioActivity(
      id: serializer.fromJson<int>(json['id']),
      clientId: serializer.fromJson<String>(json['clientId']),
      typ: serializer.fromJson<String>(json['typ']),
      startedAt: serializer.fromJson<DateTime>(json['startedAt']),
      dauerS: serializer.fromJson<int>(json['dauerS']),
      distanzM: serializer.fromJson<double>(json['distanzM']),
      kcal: serializer.fromJson<int?>(json['kcal']),
      notizen: serializer.fromJson<String?>(json['notizen']),
      trackJson: serializer.fromJson<String?>(json['trackJson']),
      synced: serializer.fromJson<bool>(json['synced']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'clientId': serializer.toJson<String>(clientId),
      'typ': serializer.toJson<String>(typ),
      'startedAt': serializer.toJson<DateTime>(startedAt),
      'dauerS': serializer.toJson<int>(dauerS),
      'distanzM': serializer.toJson<double>(distanzM),
      'kcal': serializer.toJson<int?>(kcal),
      'notizen': serializer.toJson<String?>(notizen),
      'trackJson': serializer.toJson<String?>(trackJson),
      'synced': serializer.toJson<bool>(synced),
    };
  }

  CardioActivity copyWith(
          {int? id,
          String? clientId,
          String? typ,
          DateTime? startedAt,
          int? dauerS,
          double? distanzM,
          Value<int?> kcal = const Value.absent(),
          Value<String?> notizen = const Value.absent(),
          Value<String?> trackJson = const Value.absent(),
          bool? synced}) =>
      CardioActivity(
        id: id ?? this.id,
        clientId: clientId ?? this.clientId,
        typ: typ ?? this.typ,
        startedAt: startedAt ?? this.startedAt,
        dauerS: dauerS ?? this.dauerS,
        distanzM: distanzM ?? this.distanzM,
        kcal: kcal.present ? kcal.value : this.kcal,
        notizen: notizen.present ? notizen.value : this.notizen,
        trackJson: trackJson.present ? trackJson.value : this.trackJson,
        synced: synced ?? this.synced,
      );
  CardioActivity copyWithCompanion(CardioActivitiesCompanion data) {
    return CardioActivity(
      id: data.id.present ? data.id.value : this.id,
      clientId: data.clientId.present ? data.clientId.value : this.clientId,
      typ: data.typ.present ? data.typ.value : this.typ,
      startedAt: data.startedAt.present ? data.startedAt.value : this.startedAt,
      dauerS: data.dauerS.present ? data.dauerS.value : this.dauerS,
      distanzM: data.distanzM.present ? data.distanzM.value : this.distanzM,
      kcal: data.kcal.present ? data.kcal.value : this.kcal,
      notizen: data.notizen.present ? data.notizen.value : this.notizen,
      trackJson: data.trackJson.present ? data.trackJson.value : this.trackJson,
      synced: data.synced.present ? data.synced.value : this.synced,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CardioActivity(')
          ..write('id: $id, ')
          ..write('clientId: $clientId, ')
          ..write('typ: $typ, ')
          ..write('startedAt: $startedAt, ')
          ..write('dauerS: $dauerS, ')
          ..write('distanzM: $distanzM, ')
          ..write('kcal: $kcal, ')
          ..write('notizen: $notizen, ')
          ..write('trackJson: $trackJson, ')
          ..write('synced: $synced')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, clientId, typ, startedAt, dauerS,
      distanzM, kcal, notizen, trackJson, synced);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CardioActivity &&
          other.id == this.id &&
          other.clientId == this.clientId &&
          other.typ == this.typ &&
          other.startedAt == this.startedAt &&
          other.dauerS == this.dauerS &&
          other.distanzM == this.distanzM &&
          other.kcal == this.kcal &&
          other.notizen == this.notizen &&
          other.trackJson == this.trackJson &&
          other.synced == this.synced);
}

class CardioActivitiesCompanion extends UpdateCompanion<CardioActivity> {
  final Value<int> id;
  final Value<String> clientId;
  final Value<String> typ;
  final Value<DateTime> startedAt;
  final Value<int> dauerS;
  final Value<double> distanzM;
  final Value<int?> kcal;
  final Value<String?> notizen;
  final Value<String?> trackJson;
  final Value<bool> synced;
  const CardioActivitiesCompanion({
    this.id = const Value.absent(),
    this.clientId = const Value.absent(),
    this.typ = const Value.absent(),
    this.startedAt = const Value.absent(),
    this.dauerS = const Value.absent(),
    this.distanzM = const Value.absent(),
    this.kcal = const Value.absent(),
    this.notizen = const Value.absent(),
    this.trackJson = const Value.absent(),
    this.synced = const Value.absent(),
  });
  CardioActivitiesCompanion.insert({
    this.id = const Value.absent(),
    required String clientId,
    required String typ,
    required DateTime startedAt,
    required int dauerS,
    required double distanzM,
    this.kcal = const Value.absent(),
    this.notizen = const Value.absent(),
    this.trackJson = const Value.absent(),
    this.synced = const Value.absent(),
  })  : clientId = Value(clientId),
        typ = Value(typ),
        startedAt = Value(startedAt),
        dauerS = Value(dauerS),
        distanzM = Value(distanzM);
  static Insertable<CardioActivity> custom({
    Expression<int>? id,
    Expression<String>? clientId,
    Expression<String>? typ,
    Expression<DateTime>? startedAt,
    Expression<int>? dauerS,
    Expression<double>? distanzM,
    Expression<int>? kcal,
    Expression<String>? notizen,
    Expression<String>? trackJson,
    Expression<bool>? synced,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (clientId != null) 'client_id': clientId,
      if (typ != null) 'typ': typ,
      if (startedAt != null) 'started_at': startedAt,
      if (dauerS != null) 'dauer_s': dauerS,
      if (distanzM != null) 'distanz_m': distanzM,
      if (kcal != null) 'kcal': kcal,
      if (notizen != null) 'notizen': notizen,
      if (trackJson != null) 'track_json': trackJson,
      if (synced != null) 'synced': synced,
    });
  }

  CardioActivitiesCompanion copyWith(
      {Value<int>? id,
      Value<String>? clientId,
      Value<String>? typ,
      Value<DateTime>? startedAt,
      Value<int>? dauerS,
      Value<double>? distanzM,
      Value<int?>? kcal,
      Value<String?>? notizen,
      Value<String?>? trackJson,
      Value<bool>? synced}) {
    return CardioActivitiesCompanion(
      id: id ?? this.id,
      clientId: clientId ?? this.clientId,
      typ: typ ?? this.typ,
      startedAt: startedAt ?? this.startedAt,
      dauerS: dauerS ?? this.dauerS,
      distanzM: distanzM ?? this.distanzM,
      kcal: kcal ?? this.kcal,
      notizen: notizen ?? this.notizen,
      trackJson: trackJson ?? this.trackJson,
      synced: synced ?? this.synced,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (clientId.present) {
      map['client_id'] = Variable<String>(clientId.value);
    }
    if (typ.present) {
      map['typ'] = Variable<String>(typ.value);
    }
    if (startedAt.present) {
      map['started_at'] = Variable<DateTime>(startedAt.value);
    }
    if (dauerS.present) {
      map['dauer_s'] = Variable<int>(dauerS.value);
    }
    if (distanzM.present) {
      map['distanz_m'] = Variable<double>(distanzM.value);
    }
    if (kcal.present) {
      map['kcal'] = Variable<int>(kcal.value);
    }
    if (notizen.present) {
      map['notizen'] = Variable<String>(notizen.value);
    }
    if (trackJson.present) {
      map['track_json'] = Variable<String>(trackJson.value);
    }
    if (synced.present) {
      map['synced'] = Variable<bool>(synced.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CardioActivitiesCompanion(')
          ..write('id: $id, ')
          ..write('clientId: $clientId, ')
          ..write('typ: $typ, ')
          ..write('startedAt: $startedAt, ')
          ..write('dauerS: $dauerS, ')
          ..write('distanzM: $distanzM, ')
          ..write('kcal: $kcal, ')
          ..write('notizen: $notizen, ')
          ..write('trackJson: $trackJson, ')
          ..write('synced: $synced')
          ..write(')'))
        .toString();
  }
}

class $FoodsTable extends Foods with TableInfo<$FoodsTable, Food> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $FoodsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      hasAutoIncrement: true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'));
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
      'name', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _markeMeta = const VerificationMeta('marke');
  @override
  late final GeneratedColumn<String> marke = GeneratedColumn<String>(
      'marke', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _barcodeMeta =
      const VerificationMeta('barcode');
  @override
  late final GeneratedColumn<String> barcode = GeneratedColumn<String>(
      'barcode', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _kcal100Meta =
      const VerificationMeta('kcal100');
  @override
  late final GeneratedColumn<double> kcal100 = GeneratedColumn<double>(
      'kcal100', aliasedName, false,
      type: DriftSqlType.double, requiredDuringInsert: true);
  static const VerificationMeta _eiweiss100Meta =
      const VerificationMeta('eiweiss100');
  @override
  late final GeneratedColumn<double> eiweiss100 = GeneratedColumn<double>(
      'eiweiss100', aliasedName, true,
      type: DriftSqlType.double, requiredDuringInsert: false);
  static const VerificationMeta _kohlen100Meta =
      const VerificationMeta('kohlen100');
  @override
  late final GeneratedColumn<double> kohlen100 = GeneratedColumn<double>(
      'kohlen100', aliasedName, true,
      type: DriftSqlType.double, requiredDuringInsert: false);
  static const VerificationMeta _fett100Meta =
      const VerificationMeta('fett100');
  @override
  late final GeneratedColumn<double> fett100 = GeneratedColumn<double>(
      'fett100', aliasedName, true,
      type: DriftSqlType.double, requiredDuringInsert: false);
  static const VerificationMeta _portionGMeta =
      const VerificationMeta('portionG');
  @override
  late final GeneratedColumn<double> portionG = GeneratedColumn<double>(
      'portion_g', aliasedName, true,
      type: DriftSqlType.double, requiredDuringInsert: false);
  static const VerificationMeta _quelleMeta = const VerificationMeta('quelle');
  @override
  late final GeneratedColumn<String> quelle = GeneratedColumn<String>(
      'quelle', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('manuell'));
  static const VerificationMeta _updatedAtMeta =
      const VerificationMeta('updatedAt');
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
      'updated_at', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [
        id,
        name,
        marke,
        barcode,
        kcal100,
        eiweiss100,
        kohlen100,
        fett100,
        portionG,
        quelle,
        updatedAt
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'foods';
  @override
  VerificationContext validateIntegrity(Insertable<Food> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('name')) {
      context.handle(
          _nameMeta, name.isAcceptableOrUnknown(data['name']!, _nameMeta));
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('marke')) {
      context.handle(
          _markeMeta, marke.isAcceptableOrUnknown(data['marke']!, _markeMeta));
    }
    if (data.containsKey('barcode')) {
      context.handle(_barcodeMeta,
          barcode.isAcceptableOrUnknown(data['barcode']!, _barcodeMeta));
    }
    if (data.containsKey('kcal100')) {
      context.handle(_kcal100Meta,
          kcal100.isAcceptableOrUnknown(data['kcal100']!, _kcal100Meta));
    } else if (isInserting) {
      context.missing(_kcal100Meta);
    }
    if (data.containsKey('eiweiss100')) {
      context.handle(
          _eiweiss100Meta,
          eiweiss100.isAcceptableOrUnknown(
              data['eiweiss100']!, _eiweiss100Meta));
    }
    if (data.containsKey('kohlen100')) {
      context.handle(_kohlen100Meta,
          kohlen100.isAcceptableOrUnknown(data['kohlen100']!, _kohlen100Meta));
    }
    if (data.containsKey('fett100')) {
      context.handle(_fett100Meta,
          fett100.isAcceptableOrUnknown(data['fett100']!, _fett100Meta));
    }
    if (data.containsKey('portion_g')) {
      context.handle(_portionGMeta,
          portionG.isAcceptableOrUnknown(data['portion_g']!, _portionGMeta));
    }
    if (data.containsKey('quelle')) {
      context.handle(_quelleMeta,
          quelle.isAcceptableOrUnknown(data['quelle']!, _quelleMeta));
    }
    if (data.containsKey('updated_at')) {
      context.handle(_updatedAtMeta,
          updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta));
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Food map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Food(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      name: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}name'])!,
      marke: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}marke']),
      barcode: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}barcode']),
      kcal100: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}kcal100'])!,
      eiweiss100: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}eiweiss100']),
      kohlen100: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}kohlen100']),
      fett100: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}fett100']),
      portionG: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}portion_g']),
      quelle: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}quelle'])!,
      updatedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}updated_at'])!,
    );
  }

  @override
  $FoodsTable createAlias(String alias) {
    return $FoodsTable(attachedDatabase, alias);
  }
}

class Food extends DataClass implements Insertable<Food> {
  final int id;
  final String name;
  final String? marke;
  final String? barcode;
  final double kcal100;
  final double? eiweiss100;
  final double? kohlen100;
  final double? fett100;
  final double? portionG;
  final String quelle;
  final DateTime updatedAt;
  const Food(
      {required this.id,
      required this.name,
      this.marke,
      this.barcode,
      required this.kcal100,
      this.eiweiss100,
      this.kohlen100,
      this.fett100,
      this.portionG,
      required this.quelle,
      required this.updatedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['name'] = Variable<String>(name);
    if (!nullToAbsent || marke != null) {
      map['marke'] = Variable<String>(marke);
    }
    if (!nullToAbsent || barcode != null) {
      map['barcode'] = Variable<String>(barcode);
    }
    map['kcal100'] = Variable<double>(kcal100);
    if (!nullToAbsent || eiweiss100 != null) {
      map['eiweiss100'] = Variable<double>(eiweiss100);
    }
    if (!nullToAbsent || kohlen100 != null) {
      map['kohlen100'] = Variable<double>(kohlen100);
    }
    if (!nullToAbsent || fett100 != null) {
      map['fett100'] = Variable<double>(fett100);
    }
    if (!nullToAbsent || portionG != null) {
      map['portion_g'] = Variable<double>(portionG);
    }
    map['quelle'] = Variable<String>(quelle);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  FoodsCompanion toCompanion(bool nullToAbsent) {
    return FoodsCompanion(
      id: Value(id),
      name: Value(name),
      marke:
          marke == null && nullToAbsent ? const Value.absent() : Value(marke),
      barcode: barcode == null && nullToAbsent
          ? const Value.absent()
          : Value(barcode),
      kcal100: Value(kcal100),
      eiweiss100: eiweiss100 == null && nullToAbsent
          ? const Value.absent()
          : Value(eiweiss100),
      kohlen100: kohlen100 == null && nullToAbsent
          ? const Value.absent()
          : Value(kohlen100),
      fett100: fett100 == null && nullToAbsent
          ? const Value.absent()
          : Value(fett100),
      portionG: portionG == null && nullToAbsent
          ? const Value.absent()
          : Value(portionG),
      quelle: Value(quelle),
      updatedAt: Value(updatedAt),
    );
  }

  factory Food.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Food(
      id: serializer.fromJson<int>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      marke: serializer.fromJson<String?>(json['marke']),
      barcode: serializer.fromJson<String?>(json['barcode']),
      kcal100: serializer.fromJson<double>(json['kcal100']),
      eiweiss100: serializer.fromJson<double?>(json['eiweiss100']),
      kohlen100: serializer.fromJson<double?>(json['kohlen100']),
      fett100: serializer.fromJson<double?>(json['fett100']),
      portionG: serializer.fromJson<double?>(json['portionG']),
      quelle: serializer.fromJson<String>(json['quelle']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'name': serializer.toJson<String>(name),
      'marke': serializer.toJson<String?>(marke),
      'barcode': serializer.toJson<String?>(barcode),
      'kcal100': serializer.toJson<double>(kcal100),
      'eiweiss100': serializer.toJson<double?>(eiweiss100),
      'kohlen100': serializer.toJson<double?>(kohlen100),
      'fett100': serializer.toJson<double?>(fett100),
      'portionG': serializer.toJson<double?>(portionG),
      'quelle': serializer.toJson<String>(quelle),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  Food copyWith(
          {int? id,
          String? name,
          Value<String?> marke = const Value.absent(),
          Value<String?> barcode = const Value.absent(),
          double? kcal100,
          Value<double?> eiweiss100 = const Value.absent(),
          Value<double?> kohlen100 = const Value.absent(),
          Value<double?> fett100 = const Value.absent(),
          Value<double?> portionG = const Value.absent(),
          String? quelle,
          DateTime? updatedAt}) =>
      Food(
        id: id ?? this.id,
        name: name ?? this.name,
        marke: marke.present ? marke.value : this.marke,
        barcode: barcode.present ? barcode.value : this.barcode,
        kcal100: kcal100 ?? this.kcal100,
        eiweiss100: eiweiss100.present ? eiweiss100.value : this.eiweiss100,
        kohlen100: kohlen100.present ? kohlen100.value : this.kohlen100,
        fett100: fett100.present ? fett100.value : this.fett100,
        portionG: portionG.present ? portionG.value : this.portionG,
        quelle: quelle ?? this.quelle,
        updatedAt: updatedAt ?? this.updatedAt,
      );
  Food copyWithCompanion(FoodsCompanion data) {
    return Food(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      marke: data.marke.present ? data.marke.value : this.marke,
      barcode: data.barcode.present ? data.barcode.value : this.barcode,
      kcal100: data.kcal100.present ? data.kcal100.value : this.kcal100,
      eiweiss100:
          data.eiweiss100.present ? data.eiweiss100.value : this.eiweiss100,
      kohlen100: data.kohlen100.present ? data.kohlen100.value : this.kohlen100,
      fett100: data.fett100.present ? data.fett100.value : this.fett100,
      portionG: data.portionG.present ? data.portionG.value : this.portionG,
      quelle: data.quelle.present ? data.quelle.value : this.quelle,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Food(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('marke: $marke, ')
          ..write('barcode: $barcode, ')
          ..write('kcal100: $kcal100, ')
          ..write('eiweiss100: $eiweiss100, ')
          ..write('kohlen100: $kohlen100, ')
          ..write('fett100: $fett100, ')
          ..write('portionG: $portionG, ')
          ..write('quelle: $quelle, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, name, marke, barcode, kcal100, eiweiss100,
      kohlen100, fett100, portionG, quelle, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Food &&
          other.id == this.id &&
          other.name == this.name &&
          other.marke == this.marke &&
          other.barcode == this.barcode &&
          other.kcal100 == this.kcal100 &&
          other.eiweiss100 == this.eiweiss100 &&
          other.kohlen100 == this.kohlen100 &&
          other.fett100 == this.fett100 &&
          other.portionG == this.portionG &&
          other.quelle == this.quelle &&
          other.updatedAt == this.updatedAt);
}

class FoodsCompanion extends UpdateCompanion<Food> {
  final Value<int> id;
  final Value<String> name;
  final Value<String?> marke;
  final Value<String?> barcode;
  final Value<double> kcal100;
  final Value<double?> eiweiss100;
  final Value<double?> kohlen100;
  final Value<double?> fett100;
  final Value<double?> portionG;
  final Value<String> quelle;
  final Value<DateTime> updatedAt;
  const FoodsCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.marke = const Value.absent(),
    this.barcode = const Value.absent(),
    this.kcal100 = const Value.absent(),
    this.eiweiss100 = const Value.absent(),
    this.kohlen100 = const Value.absent(),
    this.fett100 = const Value.absent(),
    this.portionG = const Value.absent(),
    this.quelle = const Value.absent(),
    this.updatedAt = const Value.absent(),
  });
  FoodsCompanion.insert({
    this.id = const Value.absent(),
    required String name,
    this.marke = const Value.absent(),
    this.barcode = const Value.absent(),
    required double kcal100,
    this.eiweiss100 = const Value.absent(),
    this.kohlen100 = const Value.absent(),
    this.fett100 = const Value.absent(),
    this.portionG = const Value.absent(),
    this.quelle = const Value.absent(),
    required DateTime updatedAt,
  })  : name = Value(name),
        kcal100 = Value(kcal100),
        updatedAt = Value(updatedAt);
  static Insertable<Food> custom({
    Expression<int>? id,
    Expression<String>? name,
    Expression<String>? marke,
    Expression<String>? barcode,
    Expression<double>? kcal100,
    Expression<double>? eiweiss100,
    Expression<double>? kohlen100,
    Expression<double>? fett100,
    Expression<double>? portionG,
    Expression<String>? quelle,
    Expression<DateTime>? updatedAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (marke != null) 'marke': marke,
      if (barcode != null) 'barcode': barcode,
      if (kcal100 != null) 'kcal100': kcal100,
      if (eiweiss100 != null) 'eiweiss100': eiweiss100,
      if (kohlen100 != null) 'kohlen100': kohlen100,
      if (fett100 != null) 'fett100': fett100,
      if (portionG != null) 'portion_g': portionG,
      if (quelle != null) 'quelle': quelle,
      if (updatedAt != null) 'updated_at': updatedAt,
    });
  }

  FoodsCompanion copyWith(
      {Value<int>? id,
      Value<String>? name,
      Value<String?>? marke,
      Value<String?>? barcode,
      Value<double>? kcal100,
      Value<double?>? eiweiss100,
      Value<double?>? kohlen100,
      Value<double?>? fett100,
      Value<double?>? portionG,
      Value<String>? quelle,
      Value<DateTime>? updatedAt}) {
    return FoodsCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      marke: marke ?? this.marke,
      barcode: barcode ?? this.barcode,
      kcal100: kcal100 ?? this.kcal100,
      eiweiss100: eiweiss100 ?? this.eiweiss100,
      kohlen100: kohlen100 ?? this.kohlen100,
      fett100: fett100 ?? this.fett100,
      portionG: portionG ?? this.portionG,
      quelle: quelle ?? this.quelle,
      updatedAt: updatedAt ?? this.updatedAt,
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
    if (marke.present) {
      map['marke'] = Variable<String>(marke.value);
    }
    if (barcode.present) {
      map['barcode'] = Variable<String>(barcode.value);
    }
    if (kcal100.present) {
      map['kcal100'] = Variable<double>(kcal100.value);
    }
    if (eiweiss100.present) {
      map['eiweiss100'] = Variable<double>(eiweiss100.value);
    }
    if (kohlen100.present) {
      map['kohlen100'] = Variable<double>(kohlen100.value);
    }
    if (fett100.present) {
      map['fett100'] = Variable<double>(fett100.value);
    }
    if (portionG.present) {
      map['portion_g'] = Variable<double>(portionG.value);
    }
    if (quelle.present) {
      map['quelle'] = Variable<String>(quelle.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('FoodsCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('marke: $marke, ')
          ..write('barcode: $barcode, ')
          ..write('kcal100: $kcal100, ')
          ..write('eiweiss100: $eiweiss100, ')
          ..write('kohlen100: $kohlen100, ')
          ..write('fett100: $fett100, ')
          ..write('portionG: $portionG, ')
          ..write('quelle: $quelle, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }
}

class $DiaryEntriesTable extends DiaryEntries
    with TableInfo<$DiaryEntriesTable, DiaryEntry> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DiaryEntriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      hasAutoIncrement: true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'));
  static const VerificationMeta _clientIdMeta =
      const VerificationMeta('clientId');
  @override
  late final GeneratedColumn<String> clientId = GeneratedColumn<String>(
      'client_id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _tagYmdMeta = const VerificationMeta('tagYmd');
  @override
  late final GeneratedColumn<String> tagYmd = GeneratedColumn<String>(
      'tag_ymd', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _mahlzeitMeta =
      const VerificationMeta('mahlzeit');
  @override
  late final GeneratedColumn<String> mahlzeit = GeneratedColumn<String>(
      'mahlzeit', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
      'name', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _grammMeta = const VerificationMeta('gramm');
  @override
  late final GeneratedColumn<double> gramm = GeneratedColumn<double>(
      'gramm', aliasedName, true,
      type: DriftSqlType.double, requiredDuringInsert: false);
  static const VerificationMeta _kcalMeta = const VerificationMeta('kcal');
  @override
  late final GeneratedColumn<double> kcal = GeneratedColumn<double>(
      'kcal', aliasedName, false,
      type: DriftSqlType.double, requiredDuringInsert: true);
  static const VerificationMeta _eiweissMeta =
      const VerificationMeta('eiweiss');
  @override
  late final GeneratedColumn<double> eiweiss = GeneratedColumn<double>(
      'eiweiss', aliasedName, true,
      type: DriftSqlType.double, requiredDuringInsert: false);
  static const VerificationMeta _kohlenhydrateMeta =
      const VerificationMeta('kohlenhydrate');
  @override
  late final GeneratedColumn<double> kohlenhydrate = GeneratedColumn<double>(
      'kohlenhydrate', aliasedName, true,
      type: DriftSqlType.double, requiredDuringInsert: false);
  static const VerificationMeta _fettMeta = const VerificationMeta('fett');
  @override
  late final GeneratedColumn<double> fett = GeneratedColumn<double>(
      'fett', aliasedName, true,
      type: DriftSqlType.double, requiredDuringInsert: false);
  static const VerificationMeta _syncedMeta = const VerificationMeta('synced');
  @override
  late final GeneratedColumn<bool> synced = GeneratedColumn<bool>(
      'synced', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("synced" IN (0, 1))'),
      defaultValue: const Constant(false));
  @override
  List<GeneratedColumn> get $columns => [
        id,
        clientId,
        tagYmd,
        mahlzeit,
        name,
        gramm,
        kcal,
        eiweiss,
        kohlenhydrate,
        fett,
        synced
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'diary_entries';
  @override
  VerificationContext validateIntegrity(Insertable<DiaryEntry> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('client_id')) {
      context.handle(_clientIdMeta,
          clientId.isAcceptableOrUnknown(data['client_id']!, _clientIdMeta));
    } else if (isInserting) {
      context.missing(_clientIdMeta);
    }
    if (data.containsKey('tag_ymd')) {
      context.handle(_tagYmdMeta,
          tagYmd.isAcceptableOrUnknown(data['tag_ymd']!, _tagYmdMeta));
    } else if (isInserting) {
      context.missing(_tagYmdMeta);
    }
    if (data.containsKey('mahlzeit')) {
      context.handle(_mahlzeitMeta,
          mahlzeit.isAcceptableOrUnknown(data['mahlzeit']!, _mahlzeitMeta));
    } else if (isInserting) {
      context.missing(_mahlzeitMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
          _nameMeta, name.isAcceptableOrUnknown(data['name']!, _nameMeta));
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('gramm')) {
      context.handle(
          _grammMeta, gramm.isAcceptableOrUnknown(data['gramm']!, _grammMeta));
    }
    if (data.containsKey('kcal')) {
      context.handle(
          _kcalMeta, kcal.isAcceptableOrUnknown(data['kcal']!, _kcalMeta));
    } else if (isInserting) {
      context.missing(_kcalMeta);
    }
    if (data.containsKey('eiweiss')) {
      context.handle(_eiweissMeta,
          eiweiss.isAcceptableOrUnknown(data['eiweiss']!, _eiweissMeta));
    }
    if (data.containsKey('kohlenhydrate')) {
      context.handle(
          _kohlenhydrateMeta,
          kohlenhydrate.isAcceptableOrUnknown(
              data['kohlenhydrate']!, _kohlenhydrateMeta));
    }
    if (data.containsKey('fett')) {
      context.handle(
          _fettMeta, fett.isAcceptableOrUnknown(data['fett']!, _fettMeta));
    }
    if (data.containsKey('synced')) {
      context.handle(_syncedMeta,
          synced.isAcceptableOrUnknown(data['synced']!, _syncedMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  DiaryEntry map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DiaryEntry(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      clientId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}client_id'])!,
      tagYmd: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}tag_ymd'])!,
      mahlzeit: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}mahlzeit'])!,
      name: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}name'])!,
      gramm: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}gramm']),
      kcal: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}kcal'])!,
      eiweiss: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}eiweiss']),
      kohlenhydrate: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}kohlenhydrate']),
      fett: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}fett']),
      synced: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}synced'])!,
    );
  }

  @override
  $DiaryEntriesTable createAlias(String alias) {
    return $DiaryEntriesTable(attachedDatabase, alias);
  }
}

class DiaryEntry extends DataClass implements Insertable<DiaryEntry> {
  final int id;
  final String clientId;
  final String tagYmd;
  final String mahlzeit;
  final String name;
  final double? gramm;
  final double kcal;
  final double? eiweiss;
  final double? kohlenhydrate;
  final double? fett;
  final bool synced;
  const DiaryEntry(
      {required this.id,
      required this.clientId,
      required this.tagYmd,
      required this.mahlzeit,
      required this.name,
      this.gramm,
      required this.kcal,
      this.eiweiss,
      this.kohlenhydrate,
      this.fett,
      required this.synced});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['client_id'] = Variable<String>(clientId);
    map['tag_ymd'] = Variable<String>(tagYmd);
    map['mahlzeit'] = Variable<String>(mahlzeit);
    map['name'] = Variable<String>(name);
    if (!nullToAbsent || gramm != null) {
      map['gramm'] = Variable<double>(gramm);
    }
    map['kcal'] = Variable<double>(kcal);
    if (!nullToAbsent || eiweiss != null) {
      map['eiweiss'] = Variable<double>(eiweiss);
    }
    if (!nullToAbsent || kohlenhydrate != null) {
      map['kohlenhydrate'] = Variable<double>(kohlenhydrate);
    }
    if (!nullToAbsent || fett != null) {
      map['fett'] = Variable<double>(fett);
    }
    map['synced'] = Variable<bool>(synced);
    return map;
  }

  DiaryEntriesCompanion toCompanion(bool nullToAbsent) {
    return DiaryEntriesCompanion(
      id: Value(id),
      clientId: Value(clientId),
      tagYmd: Value(tagYmd),
      mahlzeit: Value(mahlzeit),
      name: Value(name),
      gramm:
          gramm == null && nullToAbsent ? const Value.absent() : Value(gramm),
      kcal: Value(kcal),
      eiweiss: eiweiss == null && nullToAbsent
          ? const Value.absent()
          : Value(eiweiss),
      kohlenhydrate: kohlenhydrate == null && nullToAbsent
          ? const Value.absent()
          : Value(kohlenhydrate),
      fett: fett == null && nullToAbsent ? const Value.absent() : Value(fett),
      synced: Value(synced),
    );
  }

  factory DiaryEntry.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DiaryEntry(
      id: serializer.fromJson<int>(json['id']),
      clientId: serializer.fromJson<String>(json['clientId']),
      tagYmd: serializer.fromJson<String>(json['tagYmd']),
      mahlzeit: serializer.fromJson<String>(json['mahlzeit']),
      name: serializer.fromJson<String>(json['name']),
      gramm: serializer.fromJson<double?>(json['gramm']),
      kcal: serializer.fromJson<double>(json['kcal']),
      eiweiss: serializer.fromJson<double?>(json['eiweiss']),
      kohlenhydrate: serializer.fromJson<double?>(json['kohlenhydrate']),
      fett: serializer.fromJson<double?>(json['fett']),
      synced: serializer.fromJson<bool>(json['synced']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'clientId': serializer.toJson<String>(clientId),
      'tagYmd': serializer.toJson<String>(tagYmd),
      'mahlzeit': serializer.toJson<String>(mahlzeit),
      'name': serializer.toJson<String>(name),
      'gramm': serializer.toJson<double?>(gramm),
      'kcal': serializer.toJson<double>(kcal),
      'eiweiss': serializer.toJson<double?>(eiweiss),
      'kohlenhydrate': serializer.toJson<double?>(kohlenhydrate),
      'fett': serializer.toJson<double?>(fett),
      'synced': serializer.toJson<bool>(synced),
    };
  }

  DiaryEntry copyWith(
          {int? id,
          String? clientId,
          String? tagYmd,
          String? mahlzeit,
          String? name,
          Value<double?> gramm = const Value.absent(),
          double? kcal,
          Value<double?> eiweiss = const Value.absent(),
          Value<double?> kohlenhydrate = const Value.absent(),
          Value<double?> fett = const Value.absent(),
          bool? synced}) =>
      DiaryEntry(
        id: id ?? this.id,
        clientId: clientId ?? this.clientId,
        tagYmd: tagYmd ?? this.tagYmd,
        mahlzeit: mahlzeit ?? this.mahlzeit,
        name: name ?? this.name,
        gramm: gramm.present ? gramm.value : this.gramm,
        kcal: kcal ?? this.kcal,
        eiweiss: eiweiss.present ? eiweiss.value : this.eiweiss,
        kohlenhydrate:
            kohlenhydrate.present ? kohlenhydrate.value : this.kohlenhydrate,
        fett: fett.present ? fett.value : this.fett,
        synced: synced ?? this.synced,
      );
  DiaryEntry copyWithCompanion(DiaryEntriesCompanion data) {
    return DiaryEntry(
      id: data.id.present ? data.id.value : this.id,
      clientId: data.clientId.present ? data.clientId.value : this.clientId,
      tagYmd: data.tagYmd.present ? data.tagYmd.value : this.tagYmd,
      mahlzeit: data.mahlzeit.present ? data.mahlzeit.value : this.mahlzeit,
      name: data.name.present ? data.name.value : this.name,
      gramm: data.gramm.present ? data.gramm.value : this.gramm,
      kcal: data.kcal.present ? data.kcal.value : this.kcal,
      eiweiss: data.eiweiss.present ? data.eiweiss.value : this.eiweiss,
      kohlenhydrate: data.kohlenhydrate.present
          ? data.kohlenhydrate.value
          : this.kohlenhydrate,
      fett: data.fett.present ? data.fett.value : this.fett,
      synced: data.synced.present ? data.synced.value : this.synced,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DiaryEntry(')
          ..write('id: $id, ')
          ..write('clientId: $clientId, ')
          ..write('tagYmd: $tagYmd, ')
          ..write('mahlzeit: $mahlzeit, ')
          ..write('name: $name, ')
          ..write('gramm: $gramm, ')
          ..write('kcal: $kcal, ')
          ..write('eiweiss: $eiweiss, ')
          ..write('kohlenhydrate: $kohlenhydrate, ')
          ..write('fett: $fett, ')
          ..write('synced: $synced')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, clientId, tagYmd, mahlzeit, name, gramm,
      kcal, eiweiss, kohlenhydrate, fett, synced);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DiaryEntry &&
          other.id == this.id &&
          other.clientId == this.clientId &&
          other.tagYmd == this.tagYmd &&
          other.mahlzeit == this.mahlzeit &&
          other.name == this.name &&
          other.gramm == this.gramm &&
          other.kcal == this.kcal &&
          other.eiweiss == this.eiweiss &&
          other.kohlenhydrate == this.kohlenhydrate &&
          other.fett == this.fett &&
          other.synced == this.synced);
}

class DiaryEntriesCompanion extends UpdateCompanion<DiaryEntry> {
  final Value<int> id;
  final Value<String> clientId;
  final Value<String> tagYmd;
  final Value<String> mahlzeit;
  final Value<String> name;
  final Value<double?> gramm;
  final Value<double> kcal;
  final Value<double?> eiweiss;
  final Value<double?> kohlenhydrate;
  final Value<double?> fett;
  final Value<bool> synced;
  const DiaryEntriesCompanion({
    this.id = const Value.absent(),
    this.clientId = const Value.absent(),
    this.tagYmd = const Value.absent(),
    this.mahlzeit = const Value.absent(),
    this.name = const Value.absent(),
    this.gramm = const Value.absent(),
    this.kcal = const Value.absent(),
    this.eiweiss = const Value.absent(),
    this.kohlenhydrate = const Value.absent(),
    this.fett = const Value.absent(),
    this.synced = const Value.absent(),
  });
  DiaryEntriesCompanion.insert({
    this.id = const Value.absent(),
    required String clientId,
    required String tagYmd,
    required String mahlzeit,
    required String name,
    this.gramm = const Value.absent(),
    required double kcal,
    this.eiweiss = const Value.absent(),
    this.kohlenhydrate = const Value.absent(),
    this.fett = const Value.absent(),
    this.synced = const Value.absent(),
  })  : clientId = Value(clientId),
        tagYmd = Value(tagYmd),
        mahlzeit = Value(mahlzeit),
        name = Value(name),
        kcal = Value(kcal);
  static Insertable<DiaryEntry> custom({
    Expression<int>? id,
    Expression<String>? clientId,
    Expression<String>? tagYmd,
    Expression<String>? mahlzeit,
    Expression<String>? name,
    Expression<double>? gramm,
    Expression<double>? kcal,
    Expression<double>? eiweiss,
    Expression<double>? kohlenhydrate,
    Expression<double>? fett,
    Expression<bool>? synced,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (clientId != null) 'client_id': clientId,
      if (tagYmd != null) 'tag_ymd': tagYmd,
      if (mahlzeit != null) 'mahlzeit': mahlzeit,
      if (name != null) 'name': name,
      if (gramm != null) 'gramm': gramm,
      if (kcal != null) 'kcal': kcal,
      if (eiweiss != null) 'eiweiss': eiweiss,
      if (kohlenhydrate != null) 'kohlenhydrate': kohlenhydrate,
      if (fett != null) 'fett': fett,
      if (synced != null) 'synced': synced,
    });
  }

  DiaryEntriesCompanion copyWith(
      {Value<int>? id,
      Value<String>? clientId,
      Value<String>? tagYmd,
      Value<String>? mahlzeit,
      Value<String>? name,
      Value<double?>? gramm,
      Value<double>? kcal,
      Value<double?>? eiweiss,
      Value<double?>? kohlenhydrate,
      Value<double?>? fett,
      Value<bool>? synced}) {
    return DiaryEntriesCompanion(
      id: id ?? this.id,
      clientId: clientId ?? this.clientId,
      tagYmd: tagYmd ?? this.tagYmd,
      mahlzeit: mahlzeit ?? this.mahlzeit,
      name: name ?? this.name,
      gramm: gramm ?? this.gramm,
      kcal: kcal ?? this.kcal,
      eiweiss: eiweiss ?? this.eiweiss,
      kohlenhydrate: kohlenhydrate ?? this.kohlenhydrate,
      fett: fett ?? this.fett,
      synced: synced ?? this.synced,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (clientId.present) {
      map['client_id'] = Variable<String>(clientId.value);
    }
    if (tagYmd.present) {
      map['tag_ymd'] = Variable<String>(tagYmd.value);
    }
    if (mahlzeit.present) {
      map['mahlzeit'] = Variable<String>(mahlzeit.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (gramm.present) {
      map['gramm'] = Variable<double>(gramm.value);
    }
    if (kcal.present) {
      map['kcal'] = Variable<double>(kcal.value);
    }
    if (eiweiss.present) {
      map['eiweiss'] = Variable<double>(eiweiss.value);
    }
    if (kohlenhydrate.present) {
      map['kohlenhydrate'] = Variable<double>(kohlenhydrate.value);
    }
    if (fett.present) {
      map['fett'] = Variable<double>(fett.value);
    }
    if (synced.present) {
      map['synced'] = Variable<bool>(synced.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('DiaryEntriesCompanion(')
          ..write('id: $id, ')
          ..write('clientId: $clientId, ')
          ..write('tagYmd: $tagYmd, ')
          ..write('mahlzeit: $mahlzeit, ')
          ..write('name: $name, ')
          ..write('gramm: $gramm, ')
          ..write('kcal: $kcal, ')
          ..write('eiweiss: $eiweiss, ')
          ..write('kohlenhydrate: $kohlenhydrate, ')
          ..write('fett: $fett, ')
          ..write('synced: $synced')
          ..write(')'))
        .toString();
  }
}

class $HealthDaysTable extends HealthDays
    with TableInfo<$HealthDaysTable, HealthDay> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $HealthDaysTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _tagYmdMeta = const VerificationMeta('tagYmd');
  @override
  late final GeneratedColumn<String> tagYmd = GeneratedColumn<String>(
      'tag_ymd', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _datenBisMeta =
      const VerificationMeta('datenBis');
  @override
  late final GeneratedColumn<String> datenBis = GeneratedColumn<String>(
      'daten_bis', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _schritteMeta =
      const VerificationMeta('schritte');
  @override
  late final GeneratedColumn<int> schritte = GeneratedColumn<int>(
      'schritte', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _distanzMMeta =
      const VerificationMeta('distanzM');
  @override
  late final GeneratedColumn<int> distanzM = GeneratedColumn<int>(
      'distanz_m', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _etagenMeta = const VerificationMeta('etagen');
  @override
  late final GeneratedColumn<int> etagen = GeneratedColumn<int>(
      'etagen', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _kcalAktivMeta =
      const VerificationMeta('kcalAktiv');
  @override
  late final GeneratedColumn<int> kcalAktiv = GeneratedColumn<int>(
      'kcal_aktiv', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _kcalGesamtMeta =
      const VerificationMeta('kcalGesamt');
  @override
  late final GeneratedColumn<int> kcalGesamt = GeneratedColumn<int>(
      'kcal_gesamt', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _kcalRuheMeta =
      const VerificationMeta('kcalRuhe');
  @override
  late final GeneratedColumn<int> kcalRuhe = GeneratedColumn<int>(
      'kcal_ruhe', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _hfRuheMeta = const VerificationMeta('hfRuhe');
  @override
  late final GeneratedColumn<int> hfRuhe = GeneratedColumn<int>(
      'hf_ruhe', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _hfMinMeta = const VerificationMeta('hfMin');
  @override
  late final GeneratedColumn<int> hfMin = GeneratedColumn<int>(
      'hf_min', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _hfMaxMeta = const VerificationMeta('hfMax');
  @override
  late final GeneratedColumn<int> hfMax = GeneratedColumn<int>(
      'hf_max', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _stressAvgMeta =
      const VerificationMeta('stressAvg');
  @override
  late final GeneratedColumn<int> stressAvg = GeneratedColumn<int>(
      'stress_avg', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _stressMaxMeta =
      const VerificationMeta('stressMax');
  @override
  late final GeneratedColumn<int> stressMax = GeneratedColumn<int>(
      'stress_max', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _bbMaxMeta = const VerificationMeta('bbMax');
  @override
  late final GeneratedColumn<int> bbMax = GeneratedColumn<int>(
      'bb_max', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _bbMinMeta = const VerificationMeta('bbMin');
  @override
  late final GeneratedColumn<int> bbMin = GeneratedColumn<int>(
      'bb_min', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _spo2Meta = const VerificationMeta('spo2');
  @override
  late final GeneratedColumn<double> spo2 = GeneratedColumn<double>(
      'spo2', aliasedName, true,
      type: DriftSqlType.double, requiredDuringInsert: false);
  static const VerificationMeta _atemMeta = const VerificationMeta('atem');
  @override
  late final GeneratedColumn<double> atem = GeneratedColumn<double>(
      'atem', aliasedName, true,
      type: DriftSqlType.double, requiredDuringInsert: false);
  static const VerificationMeta _hrvMeta = const VerificationMeta('hrv');
  @override
  late final GeneratedColumn<double> hrv = GeneratedColumn<double>(
      'hrv', aliasedName, true,
      type: DriftSqlType.double, requiredDuringInsert: false);
  static const VerificationMeta _vo2maxMeta = const VerificationMeta('vo2max');
  @override
  late final GeneratedColumn<double> vo2max = GeneratedColumn<double>(
      'vo2max', aliasedName, true,
      type: DriftSqlType.double, requiredDuringInsert: false);
  static const VerificationMeta _fitnessAlterMeta =
      const VerificationMeta('fitnessAlter');
  @override
  late final GeneratedColumn<int> fitnessAlter = GeneratedColumn<int>(
      'fitness_alter', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _readinessMeta =
      const VerificationMeta('readiness');
  @override
  late final GeneratedColumn<int> readiness = GeneratedColumn<int>(
      'readiness', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _readinessLevelMeta =
      const VerificationMeta('readinessLevel');
  @override
  late final GeneratedColumn<String> readinessLevel = GeneratedColumn<String>(
      'readiness_level', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _trainingsStatusMeta =
      const VerificationMeta('trainingsStatus');
  @override
  late final GeneratedColumn<String> trainingsStatus = GeneratedColumn<String>(
      'trainings_status', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _schlafDauerSMeta =
      const VerificationMeta('schlafDauerS');
  @override
  late final GeneratedColumn<int> schlafDauerS = GeneratedColumn<int>(
      'schlaf_dauer_s', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _schlafScoreMeta =
      const VerificationMeta('schlafScore');
  @override
  late final GeneratedColumn<int> schlafScore = GeneratedColumn<int>(
      'schlaf_score', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _tiefSMeta = const VerificationMeta('tiefS');
  @override
  late final GeneratedColumn<int> tiefS = GeneratedColumn<int>(
      'tief_s', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _leichtSMeta =
      const VerificationMeta('leichtS');
  @override
  late final GeneratedColumn<int> leichtS = GeneratedColumn<int>(
      'leicht_s', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _remSMeta = const VerificationMeta('remS');
  @override
  late final GeneratedColumn<int> remS = GeneratedColumn<int>(
      'rem_s', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _wachSMeta = const VerificationMeta('wachS');
  @override
  late final GeneratedColumn<int> wachS = GeneratedColumn<int>(
      'wach_s', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _spo2NachtMeta =
      const VerificationMeta('spo2Nacht');
  @override
  late final GeneratedColumn<double> spo2Nacht = GeneratedColumn<double>(
      'spo2_nacht', aliasedName, true,
      type: DriftSqlType.double, requiredDuringInsert: false);
  static const VerificationMeta _atemNachtMeta =
      const VerificationMeta('atemNacht');
  @override
  late final GeneratedColumn<double> atemNacht = GeneratedColumn<double>(
      'atem_nacht', aliasedName, true,
      type: DriftSqlType.double, requiredDuringInsert: false);
  static const VerificationMeta _aktualisiertMeta =
      const VerificationMeta('aktualisiert');
  @override
  late final GeneratedColumn<DateTime> aktualisiert = GeneratedColumn<DateTime>(
      'aktualisiert', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [
        tagYmd,
        datenBis,
        schritte,
        distanzM,
        etagen,
        kcalAktiv,
        kcalGesamt,
        kcalRuhe,
        hfRuhe,
        hfMin,
        hfMax,
        stressAvg,
        stressMax,
        bbMax,
        bbMin,
        spo2,
        atem,
        hrv,
        vo2max,
        fitnessAlter,
        readiness,
        readinessLevel,
        trainingsStatus,
        schlafDauerS,
        schlafScore,
        tiefS,
        leichtS,
        remS,
        wachS,
        spo2Nacht,
        atemNacht,
        aktualisiert
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'health_days';
  @override
  VerificationContext validateIntegrity(Insertable<HealthDay> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('tag_ymd')) {
      context.handle(_tagYmdMeta,
          tagYmd.isAcceptableOrUnknown(data['tag_ymd']!, _tagYmdMeta));
    } else if (isInserting) {
      context.missing(_tagYmdMeta);
    }
    if (data.containsKey('daten_bis')) {
      context.handle(_datenBisMeta,
          datenBis.isAcceptableOrUnknown(data['daten_bis']!, _datenBisMeta));
    }
    if (data.containsKey('schritte')) {
      context.handle(_schritteMeta,
          schritte.isAcceptableOrUnknown(data['schritte']!, _schritteMeta));
    }
    if (data.containsKey('distanz_m')) {
      context.handle(_distanzMMeta,
          distanzM.isAcceptableOrUnknown(data['distanz_m']!, _distanzMMeta));
    }
    if (data.containsKey('etagen')) {
      context.handle(_etagenMeta,
          etagen.isAcceptableOrUnknown(data['etagen']!, _etagenMeta));
    }
    if (data.containsKey('kcal_aktiv')) {
      context.handle(_kcalAktivMeta,
          kcalAktiv.isAcceptableOrUnknown(data['kcal_aktiv']!, _kcalAktivMeta));
    }
    if (data.containsKey('kcal_gesamt')) {
      context.handle(
          _kcalGesamtMeta,
          kcalGesamt.isAcceptableOrUnknown(
              data['kcal_gesamt']!, _kcalGesamtMeta));
    }
    if (data.containsKey('kcal_ruhe')) {
      context.handle(_kcalRuheMeta,
          kcalRuhe.isAcceptableOrUnknown(data['kcal_ruhe']!, _kcalRuheMeta));
    }
    if (data.containsKey('hf_ruhe')) {
      context.handle(_hfRuheMeta,
          hfRuhe.isAcceptableOrUnknown(data['hf_ruhe']!, _hfRuheMeta));
    }
    if (data.containsKey('hf_min')) {
      context.handle(
          _hfMinMeta, hfMin.isAcceptableOrUnknown(data['hf_min']!, _hfMinMeta));
    }
    if (data.containsKey('hf_max')) {
      context.handle(
          _hfMaxMeta, hfMax.isAcceptableOrUnknown(data['hf_max']!, _hfMaxMeta));
    }
    if (data.containsKey('stress_avg')) {
      context.handle(_stressAvgMeta,
          stressAvg.isAcceptableOrUnknown(data['stress_avg']!, _stressAvgMeta));
    }
    if (data.containsKey('stress_max')) {
      context.handle(_stressMaxMeta,
          stressMax.isAcceptableOrUnknown(data['stress_max']!, _stressMaxMeta));
    }
    if (data.containsKey('bb_max')) {
      context.handle(
          _bbMaxMeta, bbMax.isAcceptableOrUnknown(data['bb_max']!, _bbMaxMeta));
    }
    if (data.containsKey('bb_min')) {
      context.handle(
          _bbMinMeta, bbMin.isAcceptableOrUnknown(data['bb_min']!, _bbMinMeta));
    }
    if (data.containsKey('spo2')) {
      context.handle(
          _spo2Meta, spo2.isAcceptableOrUnknown(data['spo2']!, _spo2Meta));
    }
    if (data.containsKey('atem')) {
      context.handle(
          _atemMeta, atem.isAcceptableOrUnknown(data['atem']!, _atemMeta));
    }
    if (data.containsKey('hrv')) {
      context.handle(
          _hrvMeta, hrv.isAcceptableOrUnknown(data['hrv']!, _hrvMeta));
    }
    if (data.containsKey('vo2max')) {
      context.handle(_vo2maxMeta,
          vo2max.isAcceptableOrUnknown(data['vo2max']!, _vo2maxMeta));
    }
    if (data.containsKey('fitness_alter')) {
      context.handle(
          _fitnessAlterMeta,
          fitnessAlter.isAcceptableOrUnknown(
              data['fitness_alter']!, _fitnessAlterMeta));
    }
    if (data.containsKey('readiness')) {
      context.handle(_readinessMeta,
          readiness.isAcceptableOrUnknown(data['readiness']!, _readinessMeta));
    }
    if (data.containsKey('readiness_level')) {
      context.handle(
          _readinessLevelMeta,
          readinessLevel.isAcceptableOrUnknown(
              data['readiness_level']!, _readinessLevelMeta));
    }
    if (data.containsKey('trainings_status')) {
      context.handle(
          _trainingsStatusMeta,
          trainingsStatus.isAcceptableOrUnknown(
              data['trainings_status']!, _trainingsStatusMeta));
    }
    if (data.containsKey('schlaf_dauer_s')) {
      context.handle(
          _schlafDauerSMeta,
          schlafDauerS.isAcceptableOrUnknown(
              data['schlaf_dauer_s']!, _schlafDauerSMeta));
    }
    if (data.containsKey('schlaf_score')) {
      context.handle(
          _schlafScoreMeta,
          schlafScore.isAcceptableOrUnknown(
              data['schlaf_score']!, _schlafScoreMeta));
    }
    if (data.containsKey('tief_s')) {
      context.handle(
          _tiefSMeta, tiefS.isAcceptableOrUnknown(data['tief_s']!, _tiefSMeta));
    }
    if (data.containsKey('leicht_s')) {
      context.handle(_leichtSMeta,
          leichtS.isAcceptableOrUnknown(data['leicht_s']!, _leichtSMeta));
    }
    if (data.containsKey('rem_s')) {
      context.handle(
          _remSMeta, remS.isAcceptableOrUnknown(data['rem_s']!, _remSMeta));
    }
    if (data.containsKey('wach_s')) {
      context.handle(
          _wachSMeta, wachS.isAcceptableOrUnknown(data['wach_s']!, _wachSMeta));
    }
    if (data.containsKey('spo2_nacht')) {
      context.handle(_spo2NachtMeta,
          spo2Nacht.isAcceptableOrUnknown(data['spo2_nacht']!, _spo2NachtMeta));
    }
    if (data.containsKey('atem_nacht')) {
      context.handle(_atemNachtMeta,
          atemNacht.isAcceptableOrUnknown(data['atem_nacht']!, _atemNachtMeta));
    }
    if (data.containsKey('aktualisiert')) {
      context.handle(
          _aktualisiertMeta,
          aktualisiert.isAcceptableOrUnknown(
              data['aktualisiert']!, _aktualisiertMeta));
    } else if (isInserting) {
      context.missing(_aktualisiertMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {tagYmd};
  @override
  HealthDay map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return HealthDay(
      tagYmd: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}tag_ymd'])!,
      datenBis: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}daten_bis']),
      schritte: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}schritte']),
      distanzM: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}distanz_m']),
      etagen: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}etagen']),
      kcalAktiv: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}kcal_aktiv']),
      kcalGesamt: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}kcal_gesamt']),
      kcalRuhe: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}kcal_ruhe']),
      hfRuhe: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}hf_ruhe']),
      hfMin: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}hf_min']),
      hfMax: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}hf_max']),
      stressAvg: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}stress_avg']),
      stressMax: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}stress_max']),
      bbMax: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}bb_max']),
      bbMin: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}bb_min']),
      spo2: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}spo2']),
      atem: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}atem']),
      hrv: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}hrv']),
      vo2max: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}vo2max']),
      fitnessAlter: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}fitness_alter']),
      readiness: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}readiness']),
      readinessLevel: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}readiness_level']),
      trainingsStatus: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}trainings_status']),
      schlafDauerS: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}schlaf_dauer_s']),
      schlafScore: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}schlaf_score']),
      tiefS: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}tief_s']),
      leichtS: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}leicht_s']),
      remS: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}rem_s']),
      wachS: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}wach_s']),
      spo2Nacht: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}spo2_nacht']),
      atemNacht: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}atem_nacht']),
      aktualisiert: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}aktualisiert'])!,
    );
  }

  @override
  $HealthDaysTable createAlias(String alias) {
    return $HealthDaysTable(attachedDatabase, alias);
  }
}

class HealthDay extends DataClass implements Insertable<HealthDay> {
  final String tagYmd;
  final String? datenBis;
  final int? schritte;
  final int? distanzM;
  final int? etagen;
  final int? kcalAktiv;
  final int? kcalGesamt;
  final int? kcalRuhe;
  final int? hfRuhe;
  final int? hfMin;
  final int? hfMax;
  final int? stressAvg;
  final int? stressMax;
  final int? bbMax;
  final int? bbMin;
  final double? spo2;
  final double? atem;
  final double? hrv;
  final double? vo2max;
  final int? fitnessAlter;
  final int? readiness;
  final String? readinessLevel;
  final String? trainingsStatus;
  final int? schlafDauerS;
  final int? schlafScore;
  final int? tiefS;
  final int? leichtS;
  final int? remS;
  final int? wachS;
  final double? spo2Nacht;
  final double? atemNacht;
  final DateTime aktualisiert;
  const HealthDay(
      {required this.tagYmd,
      this.datenBis,
      this.schritte,
      this.distanzM,
      this.etagen,
      this.kcalAktiv,
      this.kcalGesamt,
      this.kcalRuhe,
      this.hfRuhe,
      this.hfMin,
      this.hfMax,
      this.stressAvg,
      this.stressMax,
      this.bbMax,
      this.bbMin,
      this.spo2,
      this.atem,
      this.hrv,
      this.vo2max,
      this.fitnessAlter,
      this.readiness,
      this.readinessLevel,
      this.trainingsStatus,
      this.schlafDauerS,
      this.schlafScore,
      this.tiefS,
      this.leichtS,
      this.remS,
      this.wachS,
      this.spo2Nacht,
      this.atemNacht,
      required this.aktualisiert});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['tag_ymd'] = Variable<String>(tagYmd);
    if (!nullToAbsent || datenBis != null) {
      map['daten_bis'] = Variable<String>(datenBis);
    }
    if (!nullToAbsent || schritte != null) {
      map['schritte'] = Variable<int>(schritte);
    }
    if (!nullToAbsent || distanzM != null) {
      map['distanz_m'] = Variable<int>(distanzM);
    }
    if (!nullToAbsent || etagen != null) {
      map['etagen'] = Variable<int>(etagen);
    }
    if (!nullToAbsent || kcalAktiv != null) {
      map['kcal_aktiv'] = Variable<int>(kcalAktiv);
    }
    if (!nullToAbsent || kcalGesamt != null) {
      map['kcal_gesamt'] = Variable<int>(kcalGesamt);
    }
    if (!nullToAbsent || kcalRuhe != null) {
      map['kcal_ruhe'] = Variable<int>(kcalRuhe);
    }
    if (!nullToAbsent || hfRuhe != null) {
      map['hf_ruhe'] = Variable<int>(hfRuhe);
    }
    if (!nullToAbsent || hfMin != null) {
      map['hf_min'] = Variable<int>(hfMin);
    }
    if (!nullToAbsent || hfMax != null) {
      map['hf_max'] = Variable<int>(hfMax);
    }
    if (!nullToAbsent || stressAvg != null) {
      map['stress_avg'] = Variable<int>(stressAvg);
    }
    if (!nullToAbsent || stressMax != null) {
      map['stress_max'] = Variable<int>(stressMax);
    }
    if (!nullToAbsent || bbMax != null) {
      map['bb_max'] = Variable<int>(bbMax);
    }
    if (!nullToAbsent || bbMin != null) {
      map['bb_min'] = Variable<int>(bbMin);
    }
    if (!nullToAbsent || spo2 != null) {
      map['spo2'] = Variable<double>(spo2);
    }
    if (!nullToAbsent || atem != null) {
      map['atem'] = Variable<double>(atem);
    }
    if (!nullToAbsent || hrv != null) {
      map['hrv'] = Variable<double>(hrv);
    }
    if (!nullToAbsent || vo2max != null) {
      map['vo2max'] = Variable<double>(vo2max);
    }
    if (!nullToAbsent || fitnessAlter != null) {
      map['fitness_alter'] = Variable<int>(fitnessAlter);
    }
    if (!nullToAbsent || readiness != null) {
      map['readiness'] = Variable<int>(readiness);
    }
    if (!nullToAbsent || readinessLevel != null) {
      map['readiness_level'] = Variable<String>(readinessLevel);
    }
    if (!nullToAbsent || trainingsStatus != null) {
      map['trainings_status'] = Variable<String>(trainingsStatus);
    }
    if (!nullToAbsent || schlafDauerS != null) {
      map['schlaf_dauer_s'] = Variable<int>(schlafDauerS);
    }
    if (!nullToAbsent || schlafScore != null) {
      map['schlaf_score'] = Variable<int>(schlafScore);
    }
    if (!nullToAbsent || tiefS != null) {
      map['tief_s'] = Variable<int>(tiefS);
    }
    if (!nullToAbsent || leichtS != null) {
      map['leicht_s'] = Variable<int>(leichtS);
    }
    if (!nullToAbsent || remS != null) {
      map['rem_s'] = Variable<int>(remS);
    }
    if (!nullToAbsent || wachS != null) {
      map['wach_s'] = Variable<int>(wachS);
    }
    if (!nullToAbsent || spo2Nacht != null) {
      map['spo2_nacht'] = Variable<double>(spo2Nacht);
    }
    if (!nullToAbsent || atemNacht != null) {
      map['atem_nacht'] = Variable<double>(atemNacht);
    }
    map['aktualisiert'] = Variable<DateTime>(aktualisiert);
    return map;
  }

  HealthDaysCompanion toCompanion(bool nullToAbsent) {
    return HealthDaysCompanion(
      tagYmd: Value(tagYmd),
      datenBis: datenBis == null && nullToAbsent
          ? const Value.absent()
          : Value(datenBis),
      schritte: schritte == null && nullToAbsent
          ? const Value.absent()
          : Value(schritte),
      distanzM: distanzM == null && nullToAbsent
          ? const Value.absent()
          : Value(distanzM),
      etagen:
          etagen == null && nullToAbsent ? const Value.absent() : Value(etagen),
      kcalAktiv: kcalAktiv == null && nullToAbsent
          ? const Value.absent()
          : Value(kcalAktiv),
      kcalGesamt: kcalGesamt == null && nullToAbsent
          ? const Value.absent()
          : Value(kcalGesamt),
      kcalRuhe: kcalRuhe == null && nullToAbsent
          ? const Value.absent()
          : Value(kcalRuhe),
      hfRuhe:
          hfRuhe == null && nullToAbsent ? const Value.absent() : Value(hfRuhe),
      hfMin:
          hfMin == null && nullToAbsent ? const Value.absent() : Value(hfMin),
      hfMax:
          hfMax == null && nullToAbsent ? const Value.absent() : Value(hfMax),
      stressAvg: stressAvg == null && nullToAbsent
          ? const Value.absent()
          : Value(stressAvg),
      stressMax: stressMax == null && nullToAbsent
          ? const Value.absent()
          : Value(stressMax),
      bbMax:
          bbMax == null && nullToAbsent ? const Value.absent() : Value(bbMax),
      bbMin:
          bbMin == null && nullToAbsent ? const Value.absent() : Value(bbMin),
      spo2: spo2 == null && nullToAbsent ? const Value.absent() : Value(spo2),
      atem: atem == null && nullToAbsent ? const Value.absent() : Value(atem),
      hrv: hrv == null && nullToAbsent ? const Value.absent() : Value(hrv),
      vo2max:
          vo2max == null && nullToAbsent ? const Value.absent() : Value(vo2max),
      fitnessAlter: fitnessAlter == null && nullToAbsent
          ? const Value.absent()
          : Value(fitnessAlter),
      readiness: readiness == null && nullToAbsent
          ? const Value.absent()
          : Value(readiness),
      readinessLevel: readinessLevel == null && nullToAbsent
          ? const Value.absent()
          : Value(readinessLevel),
      trainingsStatus: trainingsStatus == null && nullToAbsent
          ? const Value.absent()
          : Value(trainingsStatus),
      schlafDauerS: schlafDauerS == null && nullToAbsent
          ? const Value.absent()
          : Value(schlafDauerS),
      schlafScore: schlafScore == null && nullToAbsent
          ? const Value.absent()
          : Value(schlafScore),
      tiefS:
          tiefS == null && nullToAbsent ? const Value.absent() : Value(tiefS),
      leichtS: leichtS == null && nullToAbsent
          ? const Value.absent()
          : Value(leichtS),
      remS: remS == null && nullToAbsent ? const Value.absent() : Value(remS),
      wachS:
          wachS == null && nullToAbsent ? const Value.absent() : Value(wachS),
      spo2Nacht: spo2Nacht == null && nullToAbsent
          ? const Value.absent()
          : Value(spo2Nacht),
      atemNacht: atemNacht == null && nullToAbsent
          ? const Value.absent()
          : Value(atemNacht),
      aktualisiert: Value(aktualisiert),
    );
  }

  factory HealthDay.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return HealthDay(
      tagYmd: serializer.fromJson<String>(json['tagYmd']),
      datenBis: serializer.fromJson<String?>(json['datenBis']),
      schritte: serializer.fromJson<int?>(json['schritte']),
      distanzM: serializer.fromJson<int?>(json['distanzM']),
      etagen: serializer.fromJson<int?>(json['etagen']),
      kcalAktiv: serializer.fromJson<int?>(json['kcalAktiv']),
      kcalGesamt: serializer.fromJson<int?>(json['kcalGesamt']),
      kcalRuhe: serializer.fromJson<int?>(json['kcalRuhe']),
      hfRuhe: serializer.fromJson<int?>(json['hfRuhe']),
      hfMin: serializer.fromJson<int?>(json['hfMin']),
      hfMax: serializer.fromJson<int?>(json['hfMax']),
      stressAvg: serializer.fromJson<int?>(json['stressAvg']),
      stressMax: serializer.fromJson<int?>(json['stressMax']),
      bbMax: serializer.fromJson<int?>(json['bbMax']),
      bbMin: serializer.fromJson<int?>(json['bbMin']),
      spo2: serializer.fromJson<double?>(json['spo2']),
      atem: serializer.fromJson<double?>(json['atem']),
      hrv: serializer.fromJson<double?>(json['hrv']),
      vo2max: serializer.fromJson<double?>(json['vo2max']),
      fitnessAlter: serializer.fromJson<int?>(json['fitnessAlter']),
      readiness: serializer.fromJson<int?>(json['readiness']),
      readinessLevel: serializer.fromJson<String?>(json['readinessLevel']),
      trainingsStatus: serializer.fromJson<String?>(json['trainingsStatus']),
      schlafDauerS: serializer.fromJson<int?>(json['schlafDauerS']),
      schlafScore: serializer.fromJson<int?>(json['schlafScore']),
      tiefS: serializer.fromJson<int?>(json['tiefS']),
      leichtS: serializer.fromJson<int?>(json['leichtS']),
      remS: serializer.fromJson<int?>(json['remS']),
      wachS: serializer.fromJson<int?>(json['wachS']),
      spo2Nacht: serializer.fromJson<double?>(json['spo2Nacht']),
      atemNacht: serializer.fromJson<double?>(json['atemNacht']),
      aktualisiert: serializer.fromJson<DateTime>(json['aktualisiert']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'tagYmd': serializer.toJson<String>(tagYmd),
      'datenBis': serializer.toJson<String?>(datenBis),
      'schritte': serializer.toJson<int?>(schritte),
      'distanzM': serializer.toJson<int?>(distanzM),
      'etagen': serializer.toJson<int?>(etagen),
      'kcalAktiv': serializer.toJson<int?>(kcalAktiv),
      'kcalGesamt': serializer.toJson<int?>(kcalGesamt),
      'kcalRuhe': serializer.toJson<int?>(kcalRuhe),
      'hfRuhe': serializer.toJson<int?>(hfRuhe),
      'hfMin': serializer.toJson<int?>(hfMin),
      'hfMax': serializer.toJson<int?>(hfMax),
      'stressAvg': serializer.toJson<int?>(stressAvg),
      'stressMax': serializer.toJson<int?>(stressMax),
      'bbMax': serializer.toJson<int?>(bbMax),
      'bbMin': serializer.toJson<int?>(bbMin),
      'spo2': serializer.toJson<double?>(spo2),
      'atem': serializer.toJson<double?>(atem),
      'hrv': serializer.toJson<double?>(hrv),
      'vo2max': serializer.toJson<double?>(vo2max),
      'fitnessAlter': serializer.toJson<int?>(fitnessAlter),
      'readiness': serializer.toJson<int?>(readiness),
      'readinessLevel': serializer.toJson<String?>(readinessLevel),
      'trainingsStatus': serializer.toJson<String?>(trainingsStatus),
      'schlafDauerS': serializer.toJson<int?>(schlafDauerS),
      'schlafScore': serializer.toJson<int?>(schlafScore),
      'tiefS': serializer.toJson<int?>(tiefS),
      'leichtS': serializer.toJson<int?>(leichtS),
      'remS': serializer.toJson<int?>(remS),
      'wachS': serializer.toJson<int?>(wachS),
      'spo2Nacht': serializer.toJson<double?>(spo2Nacht),
      'atemNacht': serializer.toJson<double?>(atemNacht),
      'aktualisiert': serializer.toJson<DateTime>(aktualisiert),
    };
  }

  HealthDay copyWith(
          {String? tagYmd,
          Value<String?> datenBis = const Value.absent(),
          Value<int?> schritte = const Value.absent(),
          Value<int?> distanzM = const Value.absent(),
          Value<int?> etagen = const Value.absent(),
          Value<int?> kcalAktiv = const Value.absent(),
          Value<int?> kcalGesamt = const Value.absent(),
          Value<int?> kcalRuhe = const Value.absent(),
          Value<int?> hfRuhe = const Value.absent(),
          Value<int?> hfMin = const Value.absent(),
          Value<int?> hfMax = const Value.absent(),
          Value<int?> stressAvg = const Value.absent(),
          Value<int?> stressMax = const Value.absent(),
          Value<int?> bbMax = const Value.absent(),
          Value<int?> bbMin = const Value.absent(),
          Value<double?> spo2 = const Value.absent(),
          Value<double?> atem = const Value.absent(),
          Value<double?> hrv = const Value.absent(),
          Value<double?> vo2max = const Value.absent(),
          Value<int?> fitnessAlter = const Value.absent(),
          Value<int?> readiness = const Value.absent(),
          Value<String?> readinessLevel = const Value.absent(),
          Value<String?> trainingsStatus = const Value.absent(),
          Value<int?> schlafDauerS = const Value.absent(),
          Value<int?> schlafScore = const Value.absent(),
          Value<int?> tiefS = const Value.absent(),
          Value<int?> leichtS = const Value.absent(),
          Value<int?> remS = const Value.absent(),
          Value<int?> wachS = const Value.absent(),
          Value<double?> spo2Nacht = const Value.absent(),
          Value<double?> atemNacht = const Value.absent(),
          DateTime? aktualisiert}) =>
      HealthDay(
        tagYmd: tagYmd ?? this.tagYmd,
        datenBis: datenBis.present ? datenBis.value : this.datenBis,
        schritte: schritte.present ? schritte.value : this.schritte,
        distanzM: distanzM.present ? distanzM.value : this.distanzM,
        etagen: etagen.present ? etagen.value : this.etagen,
        kcalAktiv: kcalAktiv.present ? kcalAktiv.value : this.kcalAktiv,
        kcalGesamt: kcalGesamt.present ? kcalGesamt.value : this.kcalGesamt,
        kcalRuhe: kcalRuhe.present ? kcalRuhe.value : this.kcalRuhe,
        hfRuhe: hfRuhe.present ? hfRuhe.value : this.hfRuhe,
        hfMin: hfMin.present ? hfMin.value : this.hfMin,
        hfMax: hfMax.present ? hfMax.value : this.hfMax,
        stressAvg: stressAvg.present ? stressAvg.value : this.stressAvg,
        stressMax: stressMax.present ? stressMax.value : this.stressMax,
        bbMax: bbMax.present ? bbMax.value : this.bbMax,
        bbMin: bbMin.present ? bbMin.value : this.bbMin,
        spo2: spo2.present ? spo2.value : this.spo2,
        atem: atem.present ? atem.value : this.atem,
        hrv: hrv.present ? hrv.value : this.hrv,
        vo2max: vo2max.present ? vo2max.value : this.vo2max,
        fitnessAlter:
            fitnessAlter.present ? fitnessAlter.value : this.fitnessAlter,
        readiness: readiness.present ? readiness.value : this.readiness,
        readinessLevel:
            readinessLevel.present ? readinessLevel.value : this.readinessLevel,
        trainingsStatus: trainingsStatus.present
            ? trainingsStatus.value
            : this.trainingsStatus,
        schlafDauerS:
            schlafDauerS.present ? schlafDauerS.value : this.schlafDauerS,
        schlafScore: schlafScore.present ? schlafScore.value : this.schlafScore,
        tiefS: tiefS.present ? tiefS.value : this.tiefS,
        leichtS: leichtS.present ? leichtS.value : this.leichtS,
        remS: remS.present ? remS.value : this.remS,
        wachS: wachS.present ? wachS.value : this.wachS,
        spo2Nacht: spo2Nacht.present ? spo2Nacht.value : this.spo2Nacht,
        atemNacht: atemNacht.present ? atemNacht.value : this.atemNacht,
        aktualisiert: aktualisiert ?? this.aktualisiert,
      );
  HealthDay copyWithCompanion(HealthDaysCompanion data) {
    return HealthDay(
      tagYmd: data.tagYmd.present ? data.tagYmd.value : this.tagYmd,
      datenBis: data.datenBis.present ? data.datenBis.value : this.datenBis,
      schritte: data.schritte.present ? data.schritte.value : this.schritte,
      distanzM: data.distanzM.present ? data.distanzM.value : this.distanzM,
      etagen: data.etagen.present ? data.etagen.value : this.etagen,
      kcalAktiv: data.kcalAktiv.present ? data.kcalAktiv.value : this.kcalAktiv,
      kcalGesamt:
          data.kcalGesamt.present ? data.kcalGesamt.value : this.kcalGesamt,
      kcalRuhe: data.kcalRuhe.present ? data.kcalRuhe.value : this.kcalRuhe,
      hfRuhe: data.hfRuhe.present ? data.hfRuhe.value : this.hfRuhe,
      hfMin: data.hfMin.present ? data.hfMin.value : this.hfMin,
      hfMax: data.hfMax.present ? data.hfMax.value : this.hfMax,
      stressAvg: data.stressAvg.present ? data.stressAvg.value : this.stressAvg,
      stressMax: data.stressMax.present ? data.stressMax.value : this.stressMax,
      bbMax: data.bbMax.present ? data.bbMax.value : this.bbMax,
      bbMin: data.bbMin.present ? data.bbMin.value : this.bbMin,
      spo2: data.spo2.present ? data.spo2.value : this.spo2,
      atem: data.atem.present ? data.atem.value : this.atem,
      hrv: data.hrv.present ? data.hrv.value : this.hrv,
      vo2max: data.vo2max.present ? data.vo2max.value : this.vo2max,
      fitnessAlter: data.fitnessAlter.present
          ? data.fitnessAlter.value
          : this.fitnessAlter,
      readiness: data.readiness.present ? data.readiness.value : this.readiness,
      readinessLevel: data.readinessLevel.present
          ? data.readinessLevel.value
          : this.readinessLevel,
      trainingsStatus: data.trainingsStatus.present
          ? data.trainingsStatus.value
          : this.trainingsStatus,
      schlafDauerS: data.schlafDauerS.present
          ? data.schlafDauerS.value
          : this.schlafDauerS,
      schlafScore:
          data.schlafScore.present ? data.schlafScore.value : this.schlafScore,
      tiefS: data.tiefS.present ? data.tiefS.value : this.tiefS,
      leichtS: data.leichtS.present ? data.leichtS.value : this.leichtS,
      remS: data.remS.present ? data.remS.value : this.remS,
      wachS: data.wachS.present ? data.wachS.value : this.wachS,
      spo2Nacht: data.spo2Nacht.present ? data.spo2Nacht.value : this.spo2Nacht,
      atemNacht: data.atemNacht.present ? data.atemNacht.value : this.atemNacht,
      aktualisiert: data.aktualisiert.present
          ? data.aktualisiert.value
          : this.aktualisiert,
    );
  }

  @override
  String toString() {
    return (StringBuffer('HealthDay(')
          ..write('tagYmd: $tagYmd, ')
          ..write('datenBis: $datenBis, ')
          ..write('schritte: $schritte, ')
          ..write('distanzM: $distanzM, ')
          ..write('etagen: $etagen, ')
          ..write('kcalAktiv: $kcalAktiv, ')
          ..write('kcalGesamt: $kcalGesamt, ')
          ..write('kcalRuhe: $kcalRuhe, ')
          ..write('hfRuhe: $hfRuhe, ')
          ..write('hfMin: $hfMin, ')
          ..write('hfMax: $hfMax, ')
          ..write('stressAvg: $stressAvg, ')
          ..write('stressMax: $stressMax, ')
          ..write('bbMax: $bbMax, ')
          ..write('bbMin: $bbMin, ')
          ..write('spo2: $spo2, ')
          ..write('atem: $atem, ')
          ..write('hrv: $hrv, ')
          ..write('vo2max: $vo2max, ')
          ..write('fitnessAlter: $fitnessAlter, ')
          ..write('readiness: $readiness, ')
          ..write('readinessLevel: $readinessLevel, ')
          ..write('trainingsStatus: $trainingsStatus, ')
          ..write('schlafDauerS: $schlafDauerS, ')
          ..write('schlafScore: $schlafScore, ')
          ..write('tiefS: $tiefS, ')
          ..write('leichtS: $leichtS, ')
          ..write('remS: $remS, ')
          ..write('wachS: $wachS, ')
          ..write('spo2Nacht: $spo2Nacht, ')
          ..write('atemNacht: $atemNacht, ')
          ..write('aktualisiert: $aktualisiert')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hashAll([
        tagYmd,
        datenBis,
        schritte,
        distanzM,
        etagen,
        kcalAktiv,
        kcalGesamt,
        kcalRuhe,
        hfRuhe,
        hfMin,
        hfMax,
        stressAvg,
        stressMax,
        bbMax,
        bbMin,
        spo2,
        atem,
        hrv,
        vo2max,
        fitnessAlter,
        readiness,
        readinessLevel,
        trainingsStatus,
        schlafDauerS,
        schlafScore,
        tiefS,
        leichtS,
        remS,
        wachS,
        spo2Nacht,
        atemNacht,
        aktualisiert
      ]);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is HealthDay &&
          other.tagYmd == this.tagYmd &&
          other.datenBis == this.datenBis &&
          other.schritte == this.schritte &&
          other.distanzM == this.distanzM &&
          other.etagen == this.etagen &&
          other.kcalAktiv == this.kcalAktiv &&
          other.kcalGesamt == this.kcalGesamt &&
          other.kcalRuhe == this.kcalRuhe &&
          other.hfRuhe == this.hfRuhe &&
          other.hfMin == this.hfMin &&
          other.hfMax == this.hfMax &&
          other.stressAvg == this.stressAvg &&
          other.stressMax == this.stressMax &&
          other.bbMax == this.bbMax &&
          other.bbMin == this.bbMin &&
          other.spo2 == this.spo2 &&
          other.atem == this.atem &&
          other.hrv == this.hrv &&
          other.vo2max == this.vo2max &&
          other.fitnessAlter == this.fitnessAlter &&
          other.readiness == this.readiness &&
          other.readinessLevel == this.readinessLevel &&
          other.trainingsStatus == this.trainingsStatus &&
          other.schlafDauerS == this.schlafDauerS &&
          other.schlafScore == this.schlafScore &&
          other.tiefS == this.tiefS &&
          other.leichtS == this.leichtS &&
          other.remS == this.remS &&
          other.wachS == this.wachS &&
          other.spo2Nacht == this.spo2Nacht &&
          other.atemNacht == this.atemNacht &&
          other.aktualisiert == this.aktualisiert);
}

class HealthDaysCompanion extends UpdateCompanion<HealthDay> {
  final Value<String> tagYmd;
  final Value<String?> datenBis;
  final Value<int?> schritte;
  final Value<int?> distanzM;
  final Value<int?> etagen;
  final Value<int?> kcalAktiv;
  final Value<int?> kcalGesamt;
  final Value<int?> kcalRuhe;
  final Value<int?> hfRuhe;
  final Value<int?> hfMin;
  final Value<int?> hfMax;
  final Value<int?> stressAvg;
  final Value<int?> stressMax;
  final Value<int?> bbMax;
  final Value<int?> bbMin;
  final Value<double?> spo2;
  final Value<double?> atem;
  final Value<double?> hrv;
  final Value<double?> vo2max;
  final Value<int?> fitnessAlter;
  final Value<int?> readiness;
  final Value<String?> readinessLevel;
  final Value<String?> trainingsStatus;
  final Value<int?> schlafDauerS;
  final Value<int?> schlafScore;
  final Value<int?> tiefS;
  final Value<int?> leichtS;
  final Value<int?> remS;
  final Value<int?> wachS;
  final Value<double?> spo2Nacht;
  final Value<double?> atemNacht;
  final Value<DateTime> aktualisiert;
  final Value<int> rowid;
  const HealthDaysCompanion({
    this.tagYmd = const Value.absent(),
    this.datenBis = const Value.absent(),
    this.schritte = const Value.absent(),
    this.distanzM = const Value.absent(),
    this.etagen = const Value.absent(),
    this.kcalAktiv = const Value.absent(),
    this.kcalGesamt = const Value.absent(),
    this.kcalRuhe = const Value.absent(),
    this.hfRuhe = const Value.absent(),
    this.hfMin = const Value.absent(),
    this.hfMax = const Value.absent(),
    this.stressAvg = const Value.absent(),
    this.stressMax = const Value.absent(),
    this.bbMax = const Value.absent(),
    this.bbMin = const Value.absent(),
    this.spo2 = const Value.absent(),
    this.atem = const Value.absent(),
    this.hrv = const Value.absent(),
    this.vo2max = const Value.absent(),
    this.fitnessAlter = const Value.absent(),
    this.readiness = const Value.absent(),
    this.readinessLevel = const Value.absent(),
    this.trainingsStatus = const Value.absent(),
    this.schlafDauerS = const Value.absent(),
    this.schlafScore = const Value.absent(),
    this.tiefS = const Value.absent(),
    this.leichtS = const Value.absent(),
    this.remS = const Value.absent(),
    this.wachS = const Value.absent(),
    this.spo2Nacht = const Value.absent(),
    this.atemNacht = const Value.absent(),
    this.aktualisiert = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  HealthDaysCompanion.insert({
    required String tagYmd,
    this.datenBis = const Value.absent(),
    this.schritte = const Value.absent(),
    this.distanzM = const Value.absent(),
    this.etagen = const Value.absent(),
    this.kcalAktiv = const Value.absent(),
    this.kcalGesamt = const Value.absent(),
    this.kcalRuhe = const Value.absent(),
    this.hfRuhe = const Value.absent(),
    this.hfMin = const Value.absent(),
    this.hfMax = const Value.absent(),
    this.stressAvg = const Value.absent(),
    this.stressMax = const Value.absent(),
    this.bbMax = const Value.absent(),
    this.bbMin = const Value.absent(),
    this.spo2 = const Value.absent(),
    this.atem = const Value.absent(),
    this.hrv = const Value.absent(),
    this.vo2max = const Value.absent(),
    this.fitnessAlter = const Value.absent(),
    this.readiness = const Value.absent(),
    this.readinessLevel = const Value.absent(),
    this.trainingsStatus = const Value.absent(),
    this.schlafDauerS = const Value.absent(),
    this.schlafScore = const Value.absent(),
    this.tiefS = const Value.absent(),
    this.leichtS = const Value.absent(),
    this.remS = const Value.absent(),
    this.wachS = const Value.absent(),
    this.spo2Nacht = const Value.absent(),
    this.atemNacht = const Value.absent(),
    required DateTime aktualisiert,
    this.rowid = const Value.absent(),
  })  : tagYmd = Value(tagYmd),
        aktualisiert = Value(aktualisiert);
  static Insertable<HealthDay> custom({
    Expression<String>? tagYmd,
    Expression<String>? datenBis,
    Expression<int>? schritte,
    Expression<int>? distanzM,
    Expression<int>? etagen,
    Expression<int>? kcalAktiv,
    Expression<int>? kcalGesamt,
    Expression<int>? kcalRuhe,
    Expression<int>? hfRuhe,
    Expression<int>? hfMin,
    Expression<int>? hfMax,
    Expression<int>? stressAvg,
    Expression<int>? stressMax,
    Expression<int>? bbMax,
    Expression<int>? bbMin,
    Expression<double>? spo2,
    Expression<double>? atem,
    Expression<double>? hrv,
    Expression<double>? vo2max,
    Expression<int>? fitnessAlter,
    Expression<int>? readiness,
    Expression<String>? readinessLevel,
    Expression<String>? trainingsStatus,
    Expression<int>? schlafDauerS,
    Expression<int>? schlafScore,
    Expression<int>? tiefS,
    Expression<int>? leichtS,
    Expression<int>? remS,
    Expression<int>? wachS,
    Expression<double>? spo2Nacht,
    Expression<double>? atemNacht,
    Expression<DateTime>? aktualisiert,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (tagYmd != null) 'tag_ymd': tagYmd,
      if (datenBis != null) 'daten_bis': datenBis,
      if (schritte != null) 'schritte': schritte,
      if (distanzM != null) 'distanz_m': distanzM,
      if (etagen != null) 'etagen': etagen,
      if (kcalAktiv != null) 'kcal_aktiv': kcalAktiv,
      if (kcalGesamt != null) 'kcal_gesamt': kcalGesamt,
      if (kcalRuhe != null) 'kcal_ruhe': kcalRuhe,
      if (hfRuhe != null) 'hf_ruhe': hfRuhe,
      if (hfMin != null) 'hf_min': hfMin,
      if (hfMax != null) 'hf_max': hfMax,
      if (stressAvg != null) 'stress_avg': stressAvg,
      if (stressMax != null) 'stress_max': stressMax,
      if (bbMax != null) 'bb_max': bbMax,
      if (bbMin != null) 'bb_min': bbMin,
      if (spo2 != null) 'spo2': spo2,
      if (atem != null) 'atem': atem,
      if (hrv != null) 'hrv': hrv,
      if (vo2max != null) 'vo2max': vo2max,
      if (fitnessAlter != null) 'fitness_alter': fitnessAlter,
      if (readiness != null) 'readiness': readiness,
      if (readinessLevel != null) 'readiness_level': readinessLevel,
      if (trainingsStatus != null) 'trainings_status': trainingsStatus,
      if (schlafDauerS != null) 'schlaf_dauer_s': schlafDauerS,
      if (schlafScore != null) 'schlaf_score': schlafScore,
      if (tiefS != null) 'tief_s': tiefS,
      if (leichtS != null) 'leicht_s': leichtS,
      if (remS != null) 'rem_s': remS,
      if (wachS != null) 'wach_s': wachS,
      if (spo2Nacht != null) 'spo2_nacht': spo2Nacht,
      if (atemNacht != null) 'atem_nacht': atemNacht,
      if (aktualisiert != null) 'aktualisiert': aktualisiert,
      if (rowid != null) 'rowid': rowid,
    });
  }

  HealthDaysCompanion copyWith(
      {Value<String>? tagYmd,
      Value<String?>? datenBis,
      Value<int?>? schritte,
      Value<int?>? distanzM,
      Value<int?>? etagen,
      Value<int?>? kcalAktiv,
      Value<int?>? kcalGesamt,
      Value<int?>? kcalRuhe,
      Value<int?>? hfRuhe,
      Value<int?>? hfMin,
      Value<int?>? hfMax,
      Value<int?>? stressAvg,
      Value<int?>? stressMax,
      Value<int?>? bbMax,
      Value<int?>? bbMin,
      Value<double?>? spo2,
      Value<double?>? atem,
      Value<double?>? hrv,
      Value<double?>? vo2max,
      Value<int?>? fitnessAlter,
      Value<int?>? readiness,
      Value<String?>? readinessLevel,
      Value<String?>? trainingsStatus,
      Value<int?>? schlafDauerS,
      Value<int?>? schlafScore,
      Value<int?>? tiefS,
      Value<int?>? leichtS,
      Value<int?>? remS,
      Value<int?>? wachS,
      Value<double?>? spo2Nacht,
      Value<double?>? atemNacht,
      Value<DateTime>? aktualisiert,
      Value<int>? rowid}) {
    return HealthDaysCompanion(
      tagYmd: tagYmd ?? this.tagYmd,
      datenBis: datenBis ?? this.datenBis,
      schritte: schritte ?? this.schritte,
      distanzM: distanzM ?? this.distanzM,
      etagen: etagen ?? this.etagen,
      kcalAktiv: kcalAktiv ?? this.kcalAktiv,
      kcalGesamt: kcalGesamt ?? this.kcalGesamt,
      kcalRuhe: kcalRuhe ?? this.kcalRuhe,
      hfRuhe: hfRuhe ?? this.hfRuhe,
      hfMin: hfMin ?? this.hfMin,
      hfMax: hfMax ?? this.hfMax,
      stressAvg: stressAvg ?? this.stressAvg,
      stressMax: stressMax ?? this.stressMax,
      bbMax: bbMax ?? this.bbMax,
      bbMin: bbMin ?? this.bbMin,
      spo2: spo2 ?? this.spo2,
      atem: atem ?? this.atem,
      hrv: hrv ?? this.hrv,
      vo2max: vo2max ?? this.vo2max,
      fitnessAlter: fitnessAlter ?? this.fitnessAlter,
      readiness: readiness ?? this.readiness,
      readinessLevel: readinessLevel ?? this.readinessLevel,
      trainingsStatus: trainingsStatus ?? this.trainingsStatus,
      schlafDauerS: schlafDauerS ?? this.schlafDauerS,
      schlafScore: schlafScore ?? this.schlafScore,
      tiefS: tiefS ?? this.tiefS,
      leichtS: leichtS ?? this.leichtS,
      remS: remS ?? this.remS,
      wachS: wachS ?? this.wachS,
      spo2Nacht: spo2Nacht ?? this.spo2Nacht,
      atemNacht: atemNacht ?? this.atemNacht,
      aktualisiert: aktualisiert ?? this.aktualisiert,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (tagYmd.present) {
      map['tag_ymd'] = Variable<String>(tagYmd.value);
    }
    if (datenBis.present) {
      map['daten_bis'] = Variable<String>(datenBis.value);
    }
    if (schritte.present) {
      map['schritte'] = Variable<int>(schritte.value);
    }
    if (distanzM.present) {
      map['distanz_m'] = Variable<int>(distanzM.value);
    }
    if (etagen.present) {
      map['etagen'] = Variable<int>(etagen.value);
    }
    if (kcalAktiv.present) {
      map['kcal_aktiv'] = Variable<int>(kcalAktiv.value);
    }
    if (kcalGesamt.present) {
      map['kcal_gesamt'] = Variable<int>(kcalGesamt.value);
    }
    if (kcalRuhe.present) {
      map['kcal_ruhe'] = Variable<int>(kcalRuhe.value);
    }
    if (hfRuhe.present) {
      map['hf_ruhe'] = Variable<int>(hfRuhe.value);
    }
    if (hfMin.present) {
      map['hf_min'] = Variable<int>(hfMin.value);
    }
    if (hfMax.present) {
      map['hf_max'] = Variable<int>(hfMax.value);
    }
    if (stressAvg.present) {
      map['stress_avg'] = Variable<int>(stressAvg.value);
    }
    if (stressMax.present) {
      map['stress_max'] = Variable<int>(stressMax.value);
    }
    if (bbMax.present) {
      map['bb_max'] = Variable<int>(bbMax.value);
    }
    if (bbMin.present) {
      map['bb_min'] = Variable<int>(bbMin.value);
    }
    if (spo2.present) {
      map['spo2'] = Variable<double>(spo2.value);
    }
    if (atem.present) {
      map['atem'] = Variable<double>(atem.value);
    }
    if (hrv.present) {
      map['hrv'] = Variable<double>(hrv.value);
    }
    if (vo2max.present) {
      map['vo2max'] = Variable<double>(vo2max.value);
    }
    if (fitnessAlter.present) {
      map['fitness_alter'] = Variable<int>(fitnessAlter.value);
    }
    if (readiness.present) {
      map['readiness'] = Variable<int>(readiness.value);
    }
    if (readinessLevel.present) {
      map['readiness_level'] = Variable<String>(readinessLevel.value);
    }
    if (trainingsStatus.present) {
      map['trainings_status'] = Variable<String>(trainingsStatus.value);
    }
    if (schlafDauerS.present) {
      map['schlaf_dauer_s'] = Variable<int>(schlafDauerS.value);
    }
    if (schlafScore.present) {
      map['schlaf_score'] = Variable<int>(schlafScore.value);
    }
    if (tiefS.present) {
      map['tief_s'] = Variable<int>(tiefS.value);
    }
    if (leichtS.present) {
      map['leicht_s'] = Variable<int>(leichtS.value);
    }
    if (remS.present) {
      map['rem_s'] = Variable<int>(remS.value);
    }
    if (wachS.present) {
      map['wach_s'] = Variable<int>(wachS.value);
    }
    if (spo2Nacht.present) {
      map['spo2_nacht'] = Variable<double>(spo2Nacht.value);
    }
    if (atemNacht.present) {
      map['atem_nacht'] = Variable<double>(atemNacht.value);
    }
    if (aktualisiert.present) {
      map['aktualisiert'] = Variable<DateTime>(aktualisiert.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('HealthDaysCompanion(')
          ..write('tagYmd: $tagYmd, ')
          ..write('datenBis: $datenBis, ')
          ..write('schritte: $schritte, ')
          ..write('distanzM: $distanzM, ')
          ..write('etagen: $etagen, ')
          ..write('kcalAktiv: $kcalAktiv, ')
          ..write('kcalGesamt: $kcalGesamt, ')
          ..write('kcalRuhe: $kcalRuhe, ')
          ..write('hfRuhe: $hfRuhe, ')
          ..write('hfMin: $hfMin, ')
          ..write('hfMax: $hfMax, ')
          ..write('stressAvg: $stressAvg, ')
          ..write('stressMax: $stressMax, ')
          ..write('bbMax: $bbMax, ')
          ..write('bbMin: $bbMin, ')
          ..write('spo2: $spo2, ')
          ..write('atem: $atem, ')
          ..write('hrv: $hrv, ')
          ..write('vo2max: $vo2max, ')
          ..write('fitnessAlter: $fitnessAlter, ')
          ..write('readiness: $readiness, ')
          ..write('readinessLevel: $readinessLevel, ')
          ..write('trainingsStatus: $trainingsStatus, ')
          ..write('schlafDauerS: $schlafDauerS, ')
          ..write('schlafScore: $schlafScore, ')
          ..write('tiefS: $tiefS, ')
          ..write('leichtS: $leichtS, ')
          ..write('remS: $remS, ')
          ..write('wachS: $wachS, ')
          ..write('spo2Nacht: $spo2Nacht, ')
          ..write('atemNacht: $atemNacht, ')
          ..write('aktualisiert: $aktualisiert, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $KoerperLogsTable extends KoerperLogs
    with TableInfo<$KoerperLogsTable, KoerperLog> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $KoerperLogsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _tagYmdMeta = const VerificationMeta('tagYmd');
  @override
  late final GeneratedColumn<String> tagYmd = GeneratedColumn<String>(
      'tag_ymd', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _gewichtKgMeta =
      const VerificationMeta('gewichtKg');
  @override
  late final GeneratedColumn<double> gewichtKg = GeneratedColumn<double>(
      'gewicht_kg', aliasedName, true,
      type: DriftSqlType.double, requiredDuringInsert: false);
  static const VerificationMeta _wasserMlMeta =
      const VerificationMeta('wasserMl');
  @override
  late final GeneratedColumn<int> wasserMl = GeneratedColumn<int>(
      'wasser_ml', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _updatedAtMeta =
      const VerificationMeta('updatedAt');
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
      'updated_at', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns =>
      [tagYmd, gewichtKg, wasserMl, updatedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'koerper_logs';
  @override
  VerificationContext validateIntegrity(Insertable<KoerperLog> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('tag_ymd')) {
      context.handle(_tagYmdMeta,
          tagYmd.isAcceptableOrUnknown(data['tag_ymd']!, _tagYmdMeta));
    } else if (isInserting) {
      context.missing(_tagYmdMeta);
    }
    if (data.containsKey('gewicht_kg')) {
      context.handle(_gewichtKgMeta,
          gewichtKg.isAcceptableOrUnknown(data['gewicht_kg']!, _gewichtKgMeta));
    }
    if (data.containsKey('wasser_ml')) {
      context.handle(_wasserMlMeta,
          wasserMl.isAcceptableOrUnknown(data['wasser_ml']!, _wasserMlMeta));
    }
    if (data.containsKey('updated_at')) {
      context.handle(_updatedAtMeta,
          updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta));
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {tagYmd};
  @override
  KoerperLog map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return KoerperLog(
      tagYmd: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}tag_ymd'])!,
      gewichtKg: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}gewicht_kg']),
      wasserMl: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}wasser_ml']),
      updatedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}updated_at'])!,
    );
  }

  @override
  $KoerperLogsTable createAlias(String alias) {
    return $KoerperLogsTable(attachedDatabase, alias);
  }
}

class KoerperLog extends DataClass implements Insertable<KoerperLog> {
  final String tagYmd;
  final double? gewichtKg;
  final int? wasserMl;
  final DateTime updatedAt;
  const KoerperLog(
      {required this.tagYmd,
      this.gewichtKg,
      this.wasserMl,
      required this.updatedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['tag_ymd'] = Variable<String>(tagYmd);
    if (!nullToAbsent || gewichtKg != null) {
      map['gewicht_kg'] = Variable<double>(gewichtKg);
    }
    if (!nullToAbsent || wasserMl != null) {
      map['wasser_ml'] = Variable<int>(wasserMl);
    }
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  KoerperLogsCompanion toCompanion(bool nullToAbsent) {
    return KoerperLogsCompanion(
      tagYmd: Value(tagYmd),
      gewichtKg: gewichtKg == null && nullToAbsent
          ? const Value.absent()
          : Value(gewichtKg),
      wasserMl: wasserMl == null && nullToAbsent
          ? const Value.absent()
          : Value(wasserMl),
      updatedAt: Value(updatedAt),
    );
  }

  factory KoerperLog.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return KoerperLog(
      tagYmd: serializer.fromJson<String>(json['tagYmd']),
      gewichtKg: serializer.fromJson<double?>(json['gewichtKg']),
      wasserMl: serializer.fromJson<int?>(json['wasserMl']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'tagYmd': serializer.toJson<String>(tagYmd),
      'gewichtKg': serializer.toJson<double?>(gewichtKg),
      'wasserMl': serializer.toJson<int?>(wasserMl),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  KoerperLog copyWith(
          {String? tagYmd,
          Value<double?> gewichtKg = const Value.absent(),
          Value<int?> wasserMl = const Value.absent(),
          DateTime? updatedAt}) =>
      KoerperLog(
        tagYmd: tagYmd ?? this.tagYmd,
        gewichtKg: gewichtKg.present ? gewichtKg.value : this.gewichtKg,
        wasserMl: wasserMl.present ? wasserMl.value : this.wasserMl,
        updatedAt: updatedAt ?? this.updatedAt,
      );
  KoerperLog copyWithCompanion(KoerperLogsCompanion data) {
    return KoerperLog(
      tagYmd: data.tagYmd.present ? data.tagYmd.value : this.tagYmd,
      gewichtKg: data.gewichtKg.present ? data.gewichtKg.value : this.gewichtKg,
      wasserMl: data.wasserMl.present ? data.wasserMl.value : this.wasserMl,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('KoerperLog(')
          ..write('tagYmd: $tagYmd, ')
          ..write('gewichtKg: $gewichtKg, ')
          ..write('wasserMl: $wasserMl, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(tagYmd, gewichtKg, wasserMl, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is KoerperLog &&
          other.tagYmd == this.tagYmd &&
          other.gewichtKg == this.gewichtKg &&
          other.wasserMl == this.wasserMl &&
          other.updatedAt == this.updatedAt);
}

class KoerperLogsCompanion extends UpdateCompanion<KoerperLog> {
  final Value<String> tagYmd;
  final Value<double?> gewichtKg;
  final Value<int?> wasserMl;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const KoerperLogsCompanion({
    this.tagYmd = const Value.absent(),
    this.gewichtKg = const Value.absent(),
    this.wasserMl = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  KoerperLogsCompanion.insert({
    required String tagYmd,
    this.gewichtKg = const Value.absent(),
    this.wasserMl = const Value.absent(),
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  })  : tagYmd = Value(tagYmd),
        updatedAt = Value(updatedAt);
  static Insertable<KoerperLog> custom({
    Expression<String>? tagYmd,
    Expression<double>? gewichtKg,
    Expression<int>? wasserMl,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (tagYmd != null) 'tag_ymd': tagYmd,
      if (gewichtKg != null) 'gewicht_kg': gewichtKg,
      if (wasserMl != null) 'wasser_ml': wasserMl,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  KoerperLogsCompanion copyWith(
      {Value<String>? tagYmd,
      Value<double?>? gewichtKg,
      Value<int?>? wasserMl,
      Value<DateTime>? updatedAt,
      Value<int>? rowid}) {
    return KoerperLogsCompanion(
      tagYmd: tagYmd ?? this.tagYmd,
      gewichtKg: gewichtKg ?? this.gewichtKg,
      wasserMl: wasserMl ?? this.wasserMl,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (tagYmd.present) {
      map['tag_ymd'] = Variable<String>(tagYmd.value);
    }
    if (gewichtKg.present) {
      map['gewicht_kg'] = Variable<double>(gewichtKg.value);
    }
    if (wasserMl.present) {
      map['wasser_ml'] = Variable<int>(wasserMl.value);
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
    return (StringBuffer('KoerperLogsCompanion(')
          ..write('tagYmd: $tagYmd, ')
          ..write('gewichtKg: $gewichtKg, ')
          ..write('wasserMl: $wasserMl, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDb extends GeneratedDatabase {
  _$AppDb(QueryExecutor e) : super(e);
  $AppDbManager get managers => $AppDbManager(this);
  late final $WorkoutPlansTable workoutPlans = $WorkoutPlansTable(this);
  late final $PlanDaysTable planDays = $PlanDaysTable(this);
  late final $PlanExercisesTable planExercises = $PlanExercisesTable(this);
  late final $WorkoutSessionsTable workoutSessions =
      $WorkoutSessionsTable(this);
  late final $SessionSetsTable sessionSets = $SessionSetsTable(this);
  late final $CardioActivitiesTable cardioActivities =
      $CardioActivitiesTable(this);
  late final $FoodsTable foods = $FoodsTable(this);
  late final $DiaryEntriesTable diaryEntries = $DiaryEntriesTable(this);
  late final $HealthDaysTable healthDays = $HealthDaysTable(this);
  late final $KoerperLogsTable koerperLogs = $KoerperLogsTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
        workoutPlans,
        planDays,
        planExercises,
        workoutSessions,
        sessionSets,
        cardioActivities,
        foods,
        diaryEntries,
        healthDays,
        koerperLogs
      ];
}

typedef $$WorkoutPlansTableCreateCompanionBuilder = WorkoutPlansCompanion
    Function({
  Value<int> id,
  required String name,
  Value<String?> notizen,
  Value<DateTime> createdAt,
});
typedef $$WorkoutPlansTableUpdateCompanionBuilder = WorkoutPlansCompanion
    Function({
  Value<int> id,
  Value<String> name,
  Value<String?> notizen,
  Value<DateTime> createdAt,
});

final class $$WorkoutPlansTableReferences
    extends BaseReferences<_$AppDb, $WorkoutPlansTable, WorkoutPlan> {
  $$WorkoutPlansTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$PlanDaysTable, List<PlanDay>> _planDaysRefsTable(
          _$AppDb db) =>
      MultiTypedResultKey.fromTable(db.planDays,
          aliasName:
              $_aliasNameGenerator(db.workoutPlans.id, db.planDays.planId));

  $$PlanDaysTableProcessedTableManager get planDaysRefs {
    final manager = $$PlanDaysTableTableManager($_db, $_db.planDays)
        .filter((f) => f.planId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_planDaysRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }
}

class $$WorkoutPlansTableFilterComposer
    extends Composer<_$AppDb, $WorkoutPlansTable> {
  $$WorkoutPlansTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get name => $composableBuilder(
      column: $table.name, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get notizen => $composableBuilder(
      column: $table.notizen, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnFilters(column));

  Expression<bool> planDaysRefs(
      Expression<bool> Function($$PlanDaysTableFilterComposer f) f) {
    final $$PlanDaysTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.planDays,
        getReferencedColumn: (t) => t.planId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$PlanDaysTableFilterComposer(
              $db: $db,
              $table: $db.planDays,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }
}

class $$WorkoutPlansTableOrderingComposer
    extends Composer<_$AppDb, $WorkoutPlansTable> {
  $$WorkoutPlansTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get name => $composableBuilder(
      column: $table.name, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get notizen => $composableBuilder(
      column: $table.notizen, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnOrderings(column));
}

class $$WorkoutPlansTableAnnotationComposer
    extends Composer<_$AppDb, $WorkoutPlansTable> {
  $$WorkoutPlansTableAnnotationComposer({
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

  GeneratedColumn<String> get notizen =>
      $composableBuilder(column: $table.notizen, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  Expression<T> planDaysRefs<T extends Object>(
      Expression<T> Function($$PlanDaysTableAnnotationComposer a) f) {
    final $$PlanDaysTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.planDays,
        getReferencedColumn: (t) => t.planId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$PlanDaysTableAnnotationComposer(
              $db: $db,
              $table: $db.planDays,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }
}

class $$WorkoutPlansTableTableManager extends RootTableManager<
    _$AppDb,
    $WorkoutPlansTable,
    WorkoutPlan,
    $$WorkoutPlansTableFilterComposer,
    $$WorkoutPlansTableOrderingComposer,
    $$WorkoutPlansTableAnnotationComposer,
    $$WorkoutPlansTableCreateCompanionBuilder,
    $$WorkoutPlansTableUpdateCompanionBuilder,
    (WorkoutPlan, $$WorkoutPlansTableReferences),
    WorkoutPlan,
    PrefetchHooks Function({bool planDaysRefs})> {
  $$WorkoutPlansTableTableManager(_$AppDb db, $WorkoutPlansTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$WorkoutPlansTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$WorkoutPlansTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$WorkoutPlansTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<String> name = const Value.absent(),
            Value<String?> notizen = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
          }) =>
              WorkoutPlansCompanion(
            id: id,
            name: name,
            notizen: notizen,
            createdAt: createdAt,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required String name,
            Value<String?> notizen = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
          }) =>
              WorkoutPlansCompanion.insert(
            id: id,
            name: name,
            notizen: notizen,
            createdAt: createdAt,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable(table),
                    $$WorkoutPlansTableReferences(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: ({planDaysRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [if (planDaysRefs) db.planDays],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (planDaysRefs)
                    await $_getPrefetchedData<WorkoutPlan, $WorkoutPlansTable,
                            PlanDay>(
                        currentTable: table,
                        referencedTable: $$WorkoutPlansTableReferences
                            ._planDaysRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$WorkoutPlansTableReferences(db, table, p0)
                                .planDaysRefs,
                        referencedItemsForCurrentItem: (item,
                                referencedItems) =>
                            referencedItems.where((e) => e.planId == item.id),
                        typedResults: items)
                ];
              },
            );
          },
        ));
}

typedef $$WorkoutPlansTableProcessedTableManager = ProcessedTableManager<
    _$AppDb,
    $WorkoutPlansTable,
    WorkoutPlan,
    $$WorkoutPlansTableFilterComposer,
    $$WorkoutPlansTableOrderingComposer,
    $$WorkoutPlansTableAnnotationComposer,
    $$WorkoutPlansTableCreateCompanionBuilder,
    $$WorkoutPlansTableUpdateCompanionBuilder,
    (WorkoutPlan, $$WorkoutPlansTableReferences),
    WorkoutPlan,
    PrefetchHooks Function({bool planDaysRefs})>;
typedef $$PlanDaysTableCreateCompanionBuilder = PlanDaysCompanion Function({
  Value<int> id,
  required int planId,
  required int weekday,
  Value<String?> label,
});
typedef $$PlanDaysTableUpdateCompanionBuilder = PlanDaysCompanion Function({
  Value<int> id,
  Value<int> planId,
  Value<int> weekday,
  Value<String?> label,
});

final class $$PlanDaysTableReferences
    extends BaseReferences<_$AppDb, $PlanDaysTable, PlanDay> {
  $$PlanDaysTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $WorkoutPlansTable _planIdTable(_$AppDb db) =>
      db.workoutPlans.createAlias(
          $_aliasNameGenerator(db.planDays.planId, db.workoutPlans.id));

  $$WorkoutPlansTableProcessedTableManager get planId {
    final $_column = $_itemColumn<int>('plan_id')!;

    final manager = $$WorkoutPlansTableTableManager($_db, $_db.workoutPlans)
        .filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_planIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }

  static MultiTypedResultKey<$PlanExercisesTable, List<PlanExercise>>
      _planExercisesRefsTable(_$AppDb db) =>
          MultiTypedResultKey.fromTable(db.planExercises,
              aliasName:
                  $_aliasNameGenerator(db.planDays.id, db.planExercises.dayId));

  $$PlanExercisesTableProcessedTableManager get planExercisesRefs {
    final manager = $$PlanExercisesTableTableManager($_db, $_db.planExercises)
        .filter((f) => f.dayId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_planExercisesRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }
}

class $$PlanDaysTableFilterComposer extends Composer<_$AppDb, $PlanDaysTable> {
  $$PlanDaysTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get weekday => $composableBuilder(
      column: $table.weekday, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get label => $composableBuilder(
      column: $table.label, builder: (column) => ColumnFilters(column));

  $$WorkoutPlansTableFilterComposer get planId {
    final $$WorkoutPlansTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.planId,
        referencedTable: $db.workoutPlans,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$WorkoutPlansTableFilterComposer(
              $db: $db,
              $table: $db.workoutPlans,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  Expression<bool> planExercisesRefs(
      Expression<bool> Function($$PlanExercisesTableFilterComposer f) f) {
    final $$PlanExercisesTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.planExercises,
        getReferencedColumn: (t) => t.dayId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$PlanExercisesTableFilterComposer(
              $db: $db,
              $table: $db.planExercises,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }
}

class $$PlanDaysTableOrderingComposer
    extends Composer<_$AppDb, $PlanDaysTable> {
  $$PlanDaysTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get weekday => $composableBuilder(
      column: $table.weekday, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get label => $composableBuilder(
      column: $table.label, builder: (column) => ColumnOrderings(column));

  $$WorkoutPlansTableOrderingComposer get planId {
    final $$WorkoutPlansTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.planId,
        referencedTable: $db.workoutPlans,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$WorkoutPlansTableOrderingComposer(
              $db: $db,
              $table: $db.workoutPlans,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$PlanDaysTableAnnotationComposer
    extends Composer<_$AppDb, $PlanDaysTable> {
  $$PlanDaysTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get weekday =>
      $composableBuilder(column: $table.weekday, builder: (column) => column);

  GeneratedColumn<String> get label =>
      $composableBuilder(column: $table.label, builder: (column) => column);

  $$WorkoutPlansTableAnnotationComposer get planId {
    final $$WorkoutPlansTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.planId,
        referencedTable: $db.workoutPlans,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$WorkoutPlansTableAnnotationComposer(
              $db: $db,
              $table: $db.workoutPlans,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  Expression<T> planExercisesRefs<T extends Object>(
      Expression<T> Function($$PlanExercisesTableAnnotationComposer a) f) {
    final $$PlanExercisesTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.planExercises,
        getReferencedColumn: (t) => t.dayId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$PlanExercisesTableAnnotationComposer(
              $db: $db,
              $table: $db.planExercises,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }
}

class $$PlanDaysTableTableManager extends RootTableManager<
    _$AppDb,
    $PlanDaysTable,
    PlanDay,
    $$PlanDaysTableFilterComposer,
    $$PlanDaysTableOrderingComposer,
    $$PlanDaysTableAnnotationComposer,
    $$PlanDaysTableCreateCompanionBuilder,
    $$PlanDaysTableUpdateCompanionBuilder,
    (PlanDay, $$PlanDaysTableReferences),
    PlanDay,
    PrefetchHooks Function({bool planId, bool planExercisesRefs})> {
  $$PlanDaysTableTableManager(_$AppDb db, $PlanDaysTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PlanDaysTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PlanDaysTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PlanDaysTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<int> planId = const Value.absent(),
            Value<int> weekday = const Value.absent(),
            Value<String?> label = const Value.absent(),
          }) =>
              PlanDaysCompanion(
            id: id,
            planId: planId,
            weekday: weekday,
            label: label,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required int planId,
            required int weekday,
            Value<String?> label = const Value.absent(),
          }) =>
              PlanDaysCompanion.insert(
            id: id,
            planId: planId,
            weekday: weekday,
            label: label,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) =>
                  (e.readTable(table), $$PlanDaysTableReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: ({planId = false, planExercisesRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [
                if (planExercisesRefs) db.planExercises
              ],
              addJoins: <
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
                      dynamic>>(state) {
                if (planId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.planId,
                    referencedTable: $$PlanDaysTableReferences._planIdTable(db),
                    referencedColumn:
                        $$PlanDaysTableReferences._planIdTable(db).id,
                  ) as T;
                }

                return state;
              },
              getPrefetchedDataCallback: (items) async {
                return [
                  if (planExercisesRefs)
                    await $_getPrefetchedData<PlanDay, $PlanDaysTable,
                            PlanExercise>(
                        currentTable: table,
                        referencedTable: $$PlanDaysTableReferences
                            ._planExercisesRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$PlanDaysTableReferences(db, table, p0)
                                .planExercisesRefs,
                        referencedItemsForCurrentItem: (item,
                                referencedItems) =>
                            referencedItems.where((e) => e.dayId == item.id),
                        typedResults: items)
                ];
              },
            );
          },
        ));
}

typedef $$PlanDaysTableProcessedTableManager = ProcessedTableManager<
    _$AppDb,
    $PlanDaysTable,
    PlanDay,
    $$PlanDaysTableFilterComposer,
    $$PlanDaysTableOrderingComposer,
    $$PlanDaysTableAnnotationComposer,
    $$PlanDaysTableCreateCompanionBuilder,
    $$PlanDaysTableUpdateCompanionBuilder,
    (PlanDay, $$PlanDaysTableReferences),
    PlanDay,
    PrefetchHooks Function({bool planId, bool planExercisesRefs})>;
typedef $$PlanExercisesTableCreateCompanionBuilder = PlanExercisesCompanion
    Function({
  Value<int> id,
  required int dayId,
  required String name,
  required int sortIndex,
  Value<int> sets,
  Value<int> reps,
  Value<double?> weightKg,
  Value<int> restSec,
});
typedef $$PlanExercisesTableUpdateCompanionBuilder = PlanExercisesCompanion
    Function({
  Value<int> id,
  Value<int> dayId,
  Value<String> name,
  Value<int> sortIndex,
  Value<int> sets,
  Value<int> reps,
  Value<double?> weightKg,
  Value<int> restSec,
});

final class $$PlanExercisesTableReferences
    extends BaseReferences<_$AppDb, $PlanExercisesTable, PlanExercise> {
  $$PlanExercisesTableReferences(
      super.$_db, super.$_table, super.$_typedResult);

  static $PlanDaysTable _dayIdTable(_$AppDb db) => db.planDays.createAlias(
      $_aliasNameGenerator(db.planExercises.dayId, db.planDays.id));

  $$PlanDaysTableProcessedTableManager get dayId {
    final $_column = $_itemColumn<int>('day_id')!;

    final manager = $$PlanDaysTableTableManager($_db, $_db.planDays)
        .filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_dayIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }
}

class $$PlanExercisesTableFilterComposer
    extends Composer<_$AppDb, $PlanExercisesTable> {
  $$PlanExercisesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get name => $composableBuilder(
      column: $table.name, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get sortIndex => $composableBuilder(
      column: $table.sortIndex, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get sets => $composableBuilder(
      column: $table.sets, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get reps => $composableBuilder(
      column: $table.reps, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get weightKg => $composableBuilder(
      column: $table.weightKg, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get restSec => $composableBuilder(
      column: $table.restSec, builder: (column) => ColumnFilters(column));

  $$PlanDaysTableFilterComposer get dayId {
    final $$PlanDaysTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.dayId,
        referencedTable: $db.planDays,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$PlanDaysTableFilterComposer(
              $db: $db,
              $table: $db.planDays,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$PlanExercisesTableOrderingComposer
    extends Composer<_$AppDb, $PlanExercisesTable> {
  $$PlanExercisesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get name => $composableBuilder(
      column: $table.name, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get sortIndex => $composableBuilder(
      column: $table.sortIndex, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get sets => $composableBuilder(
      column: $table.sets, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get reps => $composableBuilder(
      column: $table.reps, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get weightKg => $composableBuilder(
      column: $table.weightKg, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get restSec => $composableBuilder(
      column: $table.restSec, builder: (column) => ColumnOrderings(column));

  $$PlanDaysTableOrderingComposer get dayId {
    final $$PlanDaysTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.dayId,
        referencedTable: $db.planDays,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$PlanDaysTableOrderingComposer(
              $db: $db,
              $table: $db.planDays,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$PlanExercisesTableAnnotationComposer
    extends Composer<_$AppDb, $PlanExercisesTable> {
  $$PlanExercisesTableAnnotationComposer({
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

  GeneratedColumn<int> get sortIndex =>
      $composableBuilder(column: $table.sortIndex, builder: (column) => column);

  GeneratedColumn<int> get sets =>
      $composableBuilder(column: $table.sets, builder: (column) => column);

  GeneratedColumn<int> get reps =>
      $composableBuilder(column: $table.reps, builder: (column) => column);

  GeneratedColumn<double> get weightKg =>
      $composableBuilder(column: $table.weightKg, builder: (column) => column);

  GeneratedColumn<int> get restSec =>
      $composableBuilder(column: $table.restSec, builder: (column) => column);

  $$PlanDaysTableAnnotationComposer get dayId {
    final $$PlanDaysTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.dayId,
        referencedTable: $db.planDays,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$PlanDaysTableAnnotationComposer(
              $db: $db,
              $table: $db.planDays,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$PlanExercisesTableTableManager extends RootTableManager<
    _$AppDb,
    $PlanExercisesTable,
    PlanExercise,
    $$PlanExercisesTableFilterComposer,
    $$PlanExercisesTableOrderingComposer,
    $$PlanExercisesTableAnnotationComposer,
    $$PlanExercisesTableCreateCompanionBuilder,
    $$PlanExercisesTableUpdateCompanionBuilder,
    (PlanExercise, $$PlanExercisesTableReferences),
    PlanExercise,
    PrefetchHooks Function({bool dayId})> {
  $$PlanExercisesTableTableManager(_$AppDb db, $PlanExercisesTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PlanExercisesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PlanExercisesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PlanExercisesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<int> dayId = const Value.absent(),
            Value<String> name = const Value.absent(),
            Value<int> sortIndex = const Value.absent(),
            Value<int> sets = const Value.absent(),
            Value<int> reps = const Value.absent(),
            Value<double?> weightKg = const Value.absent(),
            Value<int> restSec = const Value.absent(),
          }) =>
              PlanExercisesCompanion(
            id: id,
            dayId: dayId,
            name: name,
            sortIndex: sortIndex,
            sets: sets,
            reps: reps,
            weightKg: weightKg,
            restSec: restSec,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required int dayId,
            required String name,
            required int sortIndex,
            Value<int> sets = const Value.absent(),
            Value<int> reps = const Value.absent(),
            Value<double?> weightKg = const Value.absent(),
            Value<int> restSec = const Value.absent(),
          }) =>
              PlanExercisesCompanion.insert(
            id: id,
            dayId: dayId,
            name: name,
            sortIndex: sortIndex,
            sets: sets,
            reps: reps,
            weightKg: weightKg,
            restSec: restSec,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable(table),
                    $$PlanExercisesTableReferences(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: ({dayId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins: <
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
                      dynamic>>(state) {
                if (dayId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.dayId,
                    referencedTable:
                        $$PlanExercisesTableReferences._dayIdTable(db),
                    referencedColumn:
                        $$PlanExercisesTableReferences._dayIdTable(db).id,
                  ) as T;
                }

                return state;
              },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ));
}

typedef $$PlanExercisesTableProcessedTableManager = ProcessedTableManager<
    _$AppDb,
    $PlanExercisesTable,
    PlanExercise,
    $$PlanExercisesTableFilterComposer,
    $$PlanExercisesTableOrderingComposer,
    $$PlanExercisesTableAnnotationComposer,
    $$PlanExercisesTableCreateCompanionBuilder,
    $$PlanExercisesTableUpdateCompanionBuilder,
    (PlanExercise, $$PlanExercisesTableReferences),
    PlanExercise,
    PrefetchHooks Function({bool dayId})>;
typedef $$WorkoutSessionsTableCreateCompanionBuilder = WorkoutSessionsCompanion
    Function({
  Value<int> id,
  required String clientId,
  required String name,
  Value<int?> planId,
  Value<String?> planTag,
  required DateTime startedAt,
  Value<DateTime?> endedAt,
  Value<String?> notes,
  Value<bool> synced,
});
typedef $$WorkoutSessionsTableUpdateCompanionBuilder = WorkoutSessionsCompanion
    Function({
  Value<int> id,
  Value<String> clientId,
  Value<String> name,
  Value<int?> planId,
  Value<String?> planTag,
  Value<DateTime> startedAt,
  Value<DateTime?> endedAt,
  Value<String?> notes,
  Value<bool> synced,
});

final class $$WorkoutSessionsTableReferences
    extends BaseReferences<_$AppDb, $WorkoutSessionsTable, WorkoutSession> {
  $$WorkoutSessionsTableReferences(
      super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$SessionSetsTable, List<SessionSet>>
      _sessionSetsRefsTable(_$AppDb db) =>
          MultiTypedResultKey.fromTable(db.sessionSets,
              aliasName: $_aliasNameGenerator(
                  db.workoutSessions.id, db.sessionSets.sessionId));

  $$SessionSetsTableProcessedTableManager get sessionSetsRefs {
    final manager = $$SessionSetsTableTableManager($_db, $_db.sessionSets)
        .filter((f) => f.sessionId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_sessionSetsRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }
}

class $$WorkoutSessionsTableFilterComposer
    extends Composer<_$AppDb, $WorkoutSessionsTable> {
  $$WorkoutSessionsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get clientId => $composableBuilder(
      column: $table.clientId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get name => $composableBuilder(
      column: $table.name, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get planId => $composableBuilder(
      column: $table.planId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get planTag => $composableBuilder(
      column: $table.planTag, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get startedAt => $composableBuilder(
      column: $table.startedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get endedAt => $composableBuilder(
      column: $table.endedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get notes => $composableBuilder(
      column: $table.notes, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get synced => $composableBuilder(
      column: $table.synced, builder: (column) => ColumnFilters(column));

  Expression<bool> sessionSetsRefs(
      Expression<bool> Function($$SessionSetsTableFilterComposer f) f) {
    final $$SessionSetsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.sessionSets,
        getReferencedColumn: (t) => t.sessionId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$SessionSetsTableFilterComposer(
              $db: $db,
              $table: $db.sessionSets,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }
}

class $$WorkoutSessionsTableOrderingComposer
    extends Composer<_$AppDb, $WorkoutSessionsTable> {
  $$WorkoutSessionsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get clientId => $composableBuilder(
      column: $table.clientId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get name => $composableBuilder(
      column: $table.name, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get planId => $composableBuilder(
      column: $table.planId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get planTag => $composableBuilder(
      column: $table.planTag, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get startedAt => $composableBuilder(
      column: $table.startedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get endedAt => $composableBuilder(
      column: $table.endedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get notes => $composableBuilder(
      column: $table.notes, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get synced => $composableBuilder(
      column: $table.synced, builder: (column) => ColumnOrderings(column));
}

class $$WorkoutSessionsTableAnnotationComposer
    extends Composer<_$AppDb, $WorkoutSessionsTable> {
  $$WorkoutSessionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get clientId =>
      $composableBuilder(column: $table.clientId, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<int> get planId =>
      $composableBuilder(column: $table.planId, builder: (column) => column);

  GeneratedColumn<String> get planTag =>
      $composableBuilder(column: $table.planTag, builder: (column) => column);

  GeneratedColumn<DateTime> get startedAt =>
      $composableBuilder(column: $table.startedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get endedAt =>
      $composableBuilder(column: $table.endedAt, builder: (column) => column);

  GeneratedColumn<String> get notes =>
      $composableBuilder(column: $table.notes, builder: (column) => column);

  GeneratedColumn<bool> get synced =>
      $composableBuilder(column: $table.synced, builder: (column) => column);

  Expression<T> sessionSetsRefs<T extends Object>(
      Expression<T> Function($$SessionSetsTableAnnotationComposer a) f) {
    final $$SessionSetsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.sessionSets,
        getReferencedColumn: (t) => t.sessionId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$SessionSetsTableAnnotationComposer(
              $db: $db,
              $table: $db.sessionSets,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }
}

class $$WorkoutSessionsTableTableManager extends RootTableManager<
    _$AppDb,
    $WorkoutSessionsTable,
    WorkoutSession,
    $$WorkoutSessionsTableFilterComposer,
    $$WorkoutSessionsTableOrderingComposer,
    $$WorkoutSessionsTableAnnotationComposer,
    $$WorkoutSessionsTableCreateCompanionBuilder,
    $$WorkoutSessionsTableUpdateCompanionBuilder,
    (WorkoutSession, $$WorkoutSessionsTableReferences),
    WorkoutSession,
    PrefetchHooks Function({bool sessionSetsRefs})> {
  $$WorkoutSessionsTableTableManager(_$AppDb db, $WorkoutSessionsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$WorkoutSessionsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$WorkoutSessionsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$WorkoutSessionsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<String> clientId = const Value.absent(),
            Value<String> name = const Value.absent(),
            Value<int?> planId = const Value.absent(),
            Value<String?> planTag = const Value.absent(),
            Value<DateTime> startedAt = const Value.absent(),
            Value<DateTime?> endedAt = const Value.absent(),
            Value<String?> notes = const Value.absent(),
            Value<bool> synced = const Value.absent(),
          }) =>
              WorkoutSessionsCompanion(
            id: id,
            clientId: clientId,
            name: name,
            planId: planId,
            planTag: planTag,
            startedAt: startedAt,
            endedAt: endedAt,
            notes: notes,
            synced: synced,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required String clientId,
            required String name,
            Value<int?> planId = const Value.absent(),
            Value<String?> planTag = const Value.absent(),
            required DateTime startedAt,
            Value<DateTime?> endedAt = const Value.absent(),
            Value<String?> notes = const Value.absent(),
            Value<bool> synced = const Value.absent(),
          }) =>
              WorkoutSessionsCompanion.insert(
            id: id,
            clientId: clientId,
            name: name,
            planId: planId,
            planTag: planTag,
            startedAt: startedAt,
            endedAt: endedAt,
            notes: notes,
            synced: synced,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable(table),
                    $$WorkoutSessionsTableReferences(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: ({sessionSetsRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [if (sessionSetsRefs) db.sessionSets],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (sessionSetsRefs)
                    await $_getPrefetchedData<WorkoutSession, $WorkoutSessionsTable,
                            SessionSet>(
                        currentTable: table,
                        referencedTable: $$WorkoutSessionsTableReferences
                            ._sessionSetsRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$WorkoutSessionsTableReferences(db, table, p0)
                                .sessionSetsRefs,
                        referencedItemsForCurrentItem:
                            (item, referencedItems) => referencedItems
                                .where((e) => e.sessionId == item.id),
                        typedResults: items)
                ];
              },
            );
          },
        ));
}

typedef $$WorkoutSessionsTableProcessedTableManager = ProcessedTableManager<
    _$AppDb,
    $WorkoutSessionsTable,
    WorkoutSession,
    $$WorkoutSessionsTableFilterComposer,
    $$WorkoutSessionsTableOrderingComposer,
    $$WorkoutSessionsTableAnnotationComposer,
    $$WorkoutSessionsTableCreateCompanionBuilder,
    $$WorkoutSessionsTableUpdateCompanionBuilder,
    (WorkoutSession, $$WorkoutSessionsTableReferences),
    WorkoutSession,
    PrefetchHooks Function({bool sessionSetsRefs})>;
typedef $$SessionSetsTableCreateCompanionBuilder = SessionSetsCompanion
    Function({
  Value<int> id,
  required int sessionId,
  required String exercise,
  required int setNr,
  Value<int?> reps,
  Value<double?> weightKg,
  Value<double?> rpe,
  Value<bool> done,
});
typedef $$SessionSetsTableUpdateCompanionBuilder = SessionSetsCompanion
    Function({
  Value<int> id,
  Value<int> sessionId,
  Value<String> exercise,
  Value<int> setNr,
  Value<int?> reps,
  Value<double?> weightKg,
  Value<double?> rpe,
  Value<bool> done,
});

final class $$SessionSetsTableReferences
    extends BaseReferences<_$AppDb, $SessionSetsTable, SessionSet> {
  $$SessionSetsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $WorkoutSessionsTable _sessionIdTable(_$AppDb db) =>
      db.workoutSessions.createAlias($_aliasNameGenerator(
          db.sessionSets.sessionId, db.workoutSessions.id));

  $$WorkoutSessionsTableProcessedTableManager get sessionId {
    final $_column = $_itemColumn<int>('session_id')!;

    final manager =
        $$WorkoutSessionsTableTableManager($_db, $_db.workoutSessions)
            .filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_sessionIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }
}

class $$SessionSetsTableFilterComposer
    extends Composer<_$AppDb, $SessionSetsTable> {
  $$SessionSetsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get exercise => $composableBuilder(
      column: $table.exercise, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get setNr => $composableBuilder(
      column: $table.setNr, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get reps => $composableBuilder(
      column: $table.reps, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get weightKg => $composableBuilder(
      column: $table.weightKg, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get rpe => $composableBuilder(
      column: $table.rpe, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get done => $composableBuilder(
      column: $table.done, builder: (column) => ColumnFilters(column));

  $$WorkoutSessionsTableFilterComposer get sessionId {
    final $$WorkoutSessionsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.sessionId,
        referencedTable: $db.workoutSessions,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$WorkoutSessionsTableFilterComposer(
              $db: $db,
              $table: $db.workoutSessions,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$SessionSetsTableOrderingComposer
    extends Composer<_$AppDb, $SessionSetsTable> {
  $$SessionSetsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get exercise => $composableBuilder(
      column: $table.exercise, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get setNr => $composableBuilder(
      column: $table.setNr, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get reps => $composableBuilder(
      column: $table.reps, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get weightKg => $composableBuilder(
      column: $table.weightKg, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get rpe => $composableBuilder(
      column: $table.rpe, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get done => $composableBuilder(
      column: $table.done, builder: (column) => ColumnOrderings(column));

  $$WorkoutSessionsTableOrderingComposer get sessionId {
    final $$WorkoutSessionsTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.sessionId,
        referencedTable: $db.workoutSessions,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$WorkoutSessionsTableOrderingComposer(
              $db: $db,
              $table: $db.workoutSessions,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$SessionSetsTableAnnotationComposer
    extends Composer<_$AppDb, $SessionSetsTable> {
  $$SessionSetsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get exercise =>
      $composableBuilder(column: $table.exercise, builder: (column) => column);

  GeneratedColumn<int> get setNr =>
      $composableBuilder(column: $table.setNr, builder: (column) => column);

  GeneratedColumn<int> get reps =>
      $composableBuilder(column: $table.reps, builder: (column) => column);

  GeneratedColumn<double> get weightKg =>
      $composableBuilder(column: $table.weightKg, builder: (column) => column);

  GeneratedColumn<double> get rpe =>
      $composableBuilder(column: $table.rpe, builder: (column) => column);

  GeneratedColumn<bool> get done =>
      $composableBuilder(column: $table.done, builder: (column) => column);

  $$WorkoutSessionsTableAnnotationComposer get sessionId {
    final $$WorkoutSessionsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.sessionId,
        referencedTable: $db.workoutSessions,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$WorkoutSessionsTableAnnotationComposer(
              $db: $db,
              $table: $db.workoutSessions,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$SessionSetsTableTableManager extends RootTableManager<
    _$AppDb,
    $SessionSetsTable,
    SessionSet,
    $$SessionSetsTableFilterComposer,
    $$SessionSetsTableOrderingComposer,
    $$SessionSetsTableAnnotationComposer,
    $$SessionSetsTableCreateCompanionBuilder,
    $$SessionSetsTableUpdateCompanionBuilder,
    (SessionSet, $$SessionSetsTableReferences),
    SessionSet,
    PrefetchHooks Function({bool sessionId})> {
  $$SessionSetsTableTableManager(_$AppDb db, $SessionSetsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SessionSetsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SessionSetsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SessionSetsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<int> sessionId = const Value.absent(),
            Value<String> exercise = const Value.absent(),
            Value<int> setNr = const Value.absent(),
            Value<int?> reps = const Value.absent(),
            Value<double?> weightKg = const Value.absent(),
            Value<double?> rpe = const Value.absent(),
            Value<bool> done = const Value.absent(),
          }) =>
              SessionSetsCompanion(
            id: id,
            sessionId: sessionId,
            exercise: exercise,
            setNr: setNr,
            reps: reps,
            weightKg: weightKg,
            rpe: rpe,
            done: done,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required int sessionId,
            required String exercise,
            required int setNr,
            Value<int?> reps = const Value.absent(),
            Value<double?> weightKg = const Value.absent(),
            Value<double?> rpe = const Value.absent(),
            Value<bool> done = const Value.absent(),
          }) =>
              SessionSetsCompanion.insert(
            id: id,
            sessionId: sessionId,
            exercise: exercise,
            setNr: setNr,
            reps: reps,
            weightKg: weightKg,
            rpe: rpe,
            done: done,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable(table),
                    $$SessionSetsTableReferences(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: ({sessionId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins: <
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
                      dynamic>>(state) {
                if (sessionId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.sessionId,
                    referencedTable:
                        $$SessionSetsTableReferences._sessionIdTable(db),
                    referencedColumn:
                        $$SessionSetsTableReferences._sessionIdTable(db).id,
                  ) as T;
                }

                return state;
              },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ));
}

typedef $$SessionSetsTableProcessedTableManager = ProcessedTableManager<
    _$AppDb,
    $SessionSetsTable,
    SessionSet,
    $$SessionSetsTableFilterComposer,
    $$SessionSetsTableOrderingComposer,
    $$SessionSetsTableAnnotationComposer,
    $$SessionSetsTableCreateCompanionBuilder,
    $$SessionSetsTableUpdateCompanionBuilder,
    (SessionSet, $$SessionSetsTableReferences),
    SessionSet,
    PrefetchHooks Function({bool sessionId})>;
typedef $$CardioActivitiesTableCreateCompanionBuilder
    = CardioActivitiesCompanion Function({
  Value<int> id,
  required String clientId,
  required String typ,
  required DateTime startedAt,
  required int dauerS,
  required double distanzM,
  Value<int?> kcal,
  Value<String?> notizen,
  Value<String?> trackJson,
  Value<bool> synced,
});
typedef $$CardioActivitiesTableUpdateCompanionBuilder
    = CardioActivitiesCompanion Function({
  Value<int> id,
  Value<String> clientId,
  Value<String> typ,
  Value<DateTime> startedAt,
  Value<int> dauerS,
  Value<double> distanzM,
  Value<int?> kcal,
  Value<String?> notizen,
  Value<String?> trackJson,
  Value<bool> synced,
});

class $$CardioActivitiesTableFilterComposer
    extends Composer<_$AppDb, $CardioActivitiesTable> {
  $$CardioActivitiesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get clientId => $composableBuilder(
      column: $table.clientId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get typ => $composableBuilder(
      column: $table.typ, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get startedAt => $composableBuilder(
      column: $table.startedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get dauerS => $composableBuilder(
      column: $table.dauerS, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get distanzM => $composableBuilder(
      column: $table.distanzM, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get kcal => $composableBuilder(
      column: $table.kcal, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get notizen => $composableBuilder(
      column: $table.notizen, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get trackJson => $composableBuilder(
      column: $table.trackJson, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get synced => $composableBuilder(
      column: $table.synced, builder: (column) => ColumnFilters(column));
}

class $$CardioActivitiesTableOrderingComposer
    extends Composer<_$AppDb, $CardioActivitiesTable> {
  $$CardioActivitiesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get clientId => $composableBuilder(
      column: $table.clientId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get typ => $composableBuilder(
      column: $table.typ, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get startedAt => $composableBuilder(
      column: $table.startedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get dauerS => $composableBuilder(
      column: $table.dauerS, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get distanzM => $composableBuilder(
      column: $table.distanzM, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get kcal => $composableBuilder(
      column: $table.kcal, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get notizen => $composableBuilder(
      column: $table.notizen, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get trackJson => $composableBuilder(
      column: $table.trackJson, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get synced => $composableBuilder(
      column: $table.synced, builder: (column) => ColumnOrderings(column));
}

class $$CardioActivitiesTableAnnotationComposer
    extends Composer<_$AppDb, $CardioActivitiesTable> {
  $$CardioActivitiesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get clientId =>
      $composableBuilder(column: $table.clientId, builder: (column) => column);

  GeneratedColumn<String> get typ =>
      $composableBuilder(column: $table.typ, builder: (column) => column);

  GeneratedColumn<DateTime> get startedAt =>
      $composableBuilder(column: $table.startedAt, builder: (column) => column);

  GeneratedColumn<int> get dauerS =>
      $composableBuilder(column: $table.dauerS, builder: (column) => column);

  GeneratedColumn<double> get distanzM =>
      $composableBuilder(column: $table.distanzM, builder: (column) => column);

  GeneratedColumn<int> get kcal =>
      $composableBuilder(column: $table.kcal, builder: (column) => column);

  GeneratedColumn<String> get notizen =>
      $composableBuilder(column: $table.notizen, builder: (column) => column);

  GeneratedColumn<String> get trackJson =>
      $composableBuilder(column: $table.trackJson, builder: (column) => column);

  GeneratedColumn<bool> get synced =>
      $composableBuilder(column: $table.synced, builder: (column) => column);
}

class $$CardioActivitiesTableTableManager extends RootTableManager<
    _$AppDb,
    $CardioActivitiesTable,
    CardioActivity,
    $$CardioActivitiesTableFilterComposer,
    $$CardioActivitiesTableOrderingComposer,
    $$CardioActivitiesTableAnnotationComposer,
    $$CardioActivitiesTableCreateCompanionBuilder,
    $$CardioActivitiesTableUpdateCompanionBuilder,
    (
      CardioActivity,
      BaseReferences<_$AppDb, $CardioActivitiesTable, CardioActivity>
    ),
    CardioActivity,
    PrefetchHooks Function()> {
  $$CardioActivitiesTableTableManager(_$AppDb db, $CardioActivitiesTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CardioActivitiesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CardioActivitiesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CardioActivitiesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<String> clientId = const Value.absent(),
            Value<String> typ = const Value.absent(),
            Value<DateTime> startedAt = const Value.absent(),
            Value<int> dauerS = const Value.absent(),
            Value<double> distanzM = const Value.absent(),
            Value<int?> kcal = const Value.absent(),
            Value<String?> notizen = const Value.absent(),
            Value<String?> trackJson = const Value.absent(),
            Value<bool> synced = const Value.absent(),
          }) =>
              CardioActivitiesCompanion(
            id: id,
            clientId: clientId,
            typ: typ,
            startedAt: startedAt,
            dauerS: dauerS,
            distanzM: distanzM,
            kcal: kcal,
            notizen: notizen,
            trackJson: trackJson,
            synced: synced,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required String clientId,
            required String typ,
            required DateTime startedAt,
            required int dauerS,
            required double distanzM,
            Value<int?> kcal = const Value.absent(),
            Value<String?> notizen = const Value.absent(),
            Value<String?> trackJson = const Value.absent(),
            Value<bool> synced = const Value.absent(),
          }) =>
              CardioActivitiesCompanion.insert(
            id: id,
            clientId: clientId,
            typ: typ,
            startedAt: startedAt,
            dauerS: dauerS,
            distanzM: distanzM,
            kcal: kcal,
            notizen: notizen,
            trackJson: trackJson,
            synced: synced,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$CardioActivitiesTableProcessedTableManager = ProcessedTableManager<
    _$AppDb,
    $CardioActivitiesTable,
    CardioActivity,
    $$CardioActivitiesTableFilterComposer,
    $$CardioActivitiesTableOrderingComposer,
    $$CardioActivitiesTableAnnotationComposer,
    $$CardioActivitiesTableCreateCompanionBuilder,
    $$CardioActivitiesTableUpdateCompanionBuilder,
    (
      CardioActivity,
      BaseReferences<_$AppDb, $CardioActivitiesTable, CardioActivity>
    ),
    CardioActivity,
    PrefetchHooks Function()>;
typedef $$FoodsTableCreateCompanionBuilder = FoodsCompanion Function({
  Value<int> id,
  required String name,
  Value<String?> marke,
  Value<String?> barcode,
  required double kcal100,
  Value<double?> eiweiss100,
  Value<double?> kohlen100,
  Value<double?> fett100,
  Value<double?> portionG,
  Value<String> quelle,
  required DateTime updatedAt,
});
typedef $$FoodsTableUpdateCompanionBuilder = FoodsCompanion Function({
  Value<int> id,
  Value<String> name,
  Value<String?> marke,
  Value<String?> barcode,
  Value<double> kcal100,
  Value<double?> eiweiss100,
  Value<double?> kohlen100,
  Value<double?> fett100,
  Value<double?> portionG,
  Value<String> quelle,
  Value<DateTime> updatedAt,
});

class $$FoodsTableFilterComposer extends Composer<_$AppDb, $FoodsTable> {
  $$FoodsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get name => $composableBuilder(
      column: $table.name, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get marke => $composableBuilder(
      column: $table.marke, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get barcode => $composableBuilder(
      column: $table.barcode, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get kcal100 => $composableBuilder(
      column: $table.kcal100, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get eiweiss100 => $composableBuilder(
      column: $table.eiweiss100, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get kohlen100 => $composableBuilder(
      column: $table.kohlen100, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get fett100 => $composableBuilder(
      column: $table.fett100, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get portionG => $composableBuilder(
      column: $table.portionG, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get quelle => $composableBuilder(
      column: $table.quelle, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnFilters(column));
}

class $$FoodsTableOrderingComposer extends Composer<_$AppDb, $FoodsTable> {
  $$FoodsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get name => $composableBuilder(
      column: $table.name, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get marke => $composableBuilder(
      column: $table.marke, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get barcode => $composableBuilder(
      column: $table.barcode, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get kcal100 => $composableBuilder(
      column: $table.kcal100, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get eiweiss100 => $composableBuilder(
      column: $table.eiweiss100, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get kohlen100 => $composableBuilder(
      column: $table.kohlen100, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get fett100 => $composableBuilder(
      column: $table.fett100, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get portionG => $composableBuilder(
      column: $table.portionG, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get quelle => $composableBuilder(
      column: $table.quelle, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnOrderings(column));
}

class $$FoodsTableAnnotationComposer extends Composer<_$AppDb, $FoodsTable> {
  $$FoodsTableAnnotationComposer({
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

  GeneratedColumn<String> get marke =>
      $composableBuilder(column: $table.marke, builder: (column) => column);

  GeneratedColumn<String> get barcode =>
      $composableBuilder(column: $table.barcode, builder: (column) => column);

  GeneratedColumn<double> get kcal100 =>
      $composableBuilder(column: $table.kcal100, builder: (column) => column);

  GeneratedColumn<double> get eiweiss100 => $composableBuilder(
      column: $table.eiweiss100, builder: (column) => column);

  GeneratedColumn<double> get kohlen100 =>
      $composableBuilder(column: $table.kohlen100, builder: (column) => column);

  GeneratedColumn<double> get fett100 =>
      $composableBuilder(column: $table.fett100, builder: (column) => column);

  GeneratedColumn<double> get portionG =>
      $composableBuilder(column: $table.portionG, builder: (column) => column);

  GeneratedColumn<String> get quelle =>
      $composableBuilder(column: $table.quelle, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$FoodsTableTableManager extends RootTableManager<
    _$AppDb,
    $FoodsTable,
    Food,
    $$FoodsTableFilterComposer,
    $$FoodsTableOrderingComposer,
    $$FoodsTableAnnotationComposer,
    $$FoodsTableCreateCompanionBuilder,
    $$FoodsTableUpdateCompanionBuilder,
    (Food, BaseReferences<_$AppDb, $FoodsTable, Food>),
    Food,
    PrefetchHooks Function()> {
  $$FoodsTableTableManager(_$AppDb db, $FoodsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$FoodsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$FoodsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$FoodsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<String> name = const Value.absent(),
            Value<String?> marke = const Value.absent(),
            Value<String?> barcode = const Value.absent(),
            Value<double> kcal100 = const Value.absent(),
            Value<double?> eiweiss100 = const Value.absent(),
            Value<double?> kohlen100 = const Value.absent(),
            Value<double?> fett100 = const Value.absent(),
            Value<double?> portionG = const Value.absent(),
            Value<String> quelle = const Value.absent(),
            Value<DateTime> updatedAt = const Value.absent(),
          }) =>
              FoodsCompanion(
            id: id,
            name: name,
            marke: marke,
            barcode: barcode,
            kcal100: kcal100,
            eiweiss100: eiweiss100,
            kohlen100: kohlen100,
            fett100: fett100,
            portionG: portionG,
            quelle: quelle,
            updatedAt: updatedAt,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required String name,
            Value<String?> marke = const Value.absent(),
            Value<String?> barcode = const Value.absent(),
            required double kcal100,
            Value<double?> eiweiss100 = const Value.absent(),
            Value<double?> kohlen100 = const Value.absent(),
            Value<double?> fett100 = const Value.absent(),
            Value<double?> portionG = const Value.absent(),
            Value<String> quelle = const Value.absent(),
            required DateTime updatedAt,
          }) =>
              FoodsCompanion.insert(
            id: id,
            name: name,
            marke: marke,
            barcode: barcode,
            kcal100: kcal100,
            eiweiss100: eiweiss100,
            kohlen100: kohlen100,
            fett100: fett100,
            portionG: portionG,
            quelle: quelle,
            updatedAt: updatedAt,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$FoodsTableProcessedTableManager = ProcessedTableManager<
    _$AppDb,
    $FoodsTable,
    Food,
    $$FoodsTableFilterComposer,
    $$FoodsTableOrderingComposer,
    $$FoodsTableAnnotationComposer,
    $$FoodsTableCreateCompanionBuilder,
    $$FoodsTableUpdateCompanionBuilder,
    (Food, BaseReferences<_$AppDb, $FoodsTable, Food>),
    Food,
    PrefetchHooks Function()>;
typedef $$DiaryEntriesTableCreateCompanionBuilder = DiaryEntriesCompanion
    Function({
  Value<int> id,
  required String clientId,
  required String tagYmd,
  required String mahlzeit,
  required String name,
  Value<double?> gramm,
  required double kcal,
  Value<double?> eiweiss,
  Value<double?> kohlenhydrate,
  Value<double?> fett,
  Value<bool> synced,
});
typedef $$DiaryEntriesTableUpdateCompanionBuilder = DiaryEntriesCompanion
    Function({
  Value<int> id,
  Value<String> clientId,
  Value<String> tagYmd,
  Value<String> mahlzeit,
  Value<String> name,
  Value<double?> gramm,
  Value<double> kcal,
  Value<double?> eiweiss,
  Value<double?> kohlenhydrate,
  Value<double?> fett,
  Value<bool> synced,
});

class $$DiaryEntriesTableFilterComposer
    extends Composer<_$AppDb, $DiaryEntriesTable> {
  $$DiaryEntriesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get clientId => $composableBuilder(
      column: $table.clientId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get tagYmd => $composableBuilder(
      column: $table.tagYmd, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get mahlzeit => $composableBuilder(
      column: $table.mahlzeit, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get name => $composableBuilder(
      column: $table.name, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get gramm => $composableBuilder(
      column: $table.gramm, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get kcal => $composableBuilder(
      column: $table.kcal, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get eiweiss => $composableBuilder(
      column: $table.eiweiss, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get kohlenhydrate => $composableBuilder(
      column: $table.kohlenhydrate, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get fett => $composableBuilder(
      column: $table.fett, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get synced => $composableBuilder(
      column: $table.synced, builder: (column) => ColumnFilters(column));
}

class $$DiaryEntriesTableOrderingComposer
    extends Composer<_$AppDb, $DiaryEntriesTable> {
  $$DiaryEntriesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get clientId => $composableBuilder(
      column: $table.clientId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get tagYmd => $composableBuilder(
      column: $table.tagYmd, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get mahlzeit => $composableBuilder(
      column: $table.mahlzeit, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get name => $composableBuilder(
      column: $table.name, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get gramm => $composableBuilder(
      column: $table.gramm, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get kcal => $composableBuilder(
      column: $table.kcal, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get eiweiss => $composableBuilder(
      column: $table.eiweiss, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get kohlenhydrate => $composableBuilder(
      column: $table.kohlenhydrate,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get fett => $composableBuilder(
      column: $table.fett, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get synced => $composableBuilder(
      column: $table.synced, builder: (column) => ColumnOrderings(column));
}

class $$DiaryEntriesTableAnnotationComposer
    extends Composer<_$AppDb, $DiaryEntriesTable> {
  $$DiaryEntriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get clientId =>
      $composableBuilder(column: $table.clientId, builder: (column) => column);

  GeneratedColumn<String> get tagYmd =>
      $composableBuilder(column: $table.tagYmd, builder: (column) => column);

  GeneratedColumn<String> get mahlzeit =>
      $composableBuilder(column: $table.mahlzeit, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<double> get gramm =>
      $composableBuilder(column: $table.gramm, builder: (column) => column);

  GeneratedColumn<double> get kcal =>
      $composableBuilder(column: $table.kcal, builder: (column) => column);

  GeneratedColumn<double> get eiweiss =>
      $composableBuilder(column: $table.eiweiss, builder: (column) => column);

  GeneratedColumn<double> get kohlenhydrate => $composableBuilder(
      column: $table.kohlenhydrate, builder: (column) => column);

  GeneratedColumn<double> get fett =>
      $composableBuilder(column: $table.fett, builder: (column) => column);

  GeneratedColumn<bool> get synced =>
      $composableBuilder(column: $table.synced, builder: (column) => column);
}

class $$DiaryEntriesTableTableManager extends RootTableManager<
    _$AppDb,
    $DiaryEntriesTable,
    DiaryEntry,
    $$DiaryEntriesTableFilterComposer,
    $$DiaryEntriesTableOrderingComposer,
    $$DiaryEntriesTableAnnotationComposer,
    $$DiaryEntriesTableCreateCompanionBuilder,
    $$DiaryEntriesTableUpdateCompanionBuilder,
    (DiaryEntry, BaseReferences<_$AppDb, $DiaryEntriesTable, DiaryEntry>),
    DiaryEntry,
    PrefetchHooks Function()> {
  $$DiaryEntriesTableTableManager(_$AppDb db, $DiaryEntriesTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$DiaryEntriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$DiaryEntriesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$DiaryEntriesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<String> clientId = const Value.absent(),
            Value<String> tagYmd = const Value.absent(),
            Value<String> mahlzeit = const Value.absent(),
            Value<String> name = const Value.absent(),
            Value<double?> gramm = const Value.absent(),
            Value<double> kcal = const Value.absent(),
            Value<double?> eiweiss = const Value.absent(),
            Value<double?> kohlenhydrate = const Value.absent(),
            Value<double?> fett = const Value.absent(),
            Value<bool> synced = const Value.absent(),
          }) =>
              DiaryEntriesCompanion(
            id: id,
            clientId: clientId,
            tagYmd: tagYmd,
            mahlzeit: mahlzeit,
            name: name,
            gramm: gramm,
            kcal: kcal,
            eiweiss: eiweiss,
            kohlenhydrate: kohlenhydrate,
            fett: fett,
            synced: synced,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required String clientId,
            required String tagYmd,
            required String mahlzeit,
            required String name,
            Value<double?> gramm = const Value.absent(),
            required double kcal,
            Value<double?> eiweiss = const Value.absent(),
            Value<double?> kohlenhydrate = const Value.absent(),
            Value<double?> fett = const Value.absent(),
            Value<bool> synced = const Value.absent(),
          }) =>
              DiaryEntriesCompanion.insert(
            id: id,
            clientId: clientId,
            tagYmd: tagYmd,
            mahlzeit: mahlzeit,
            name: name,
            gramm: gramm,
            kcal: kcal,
            eiweiss: eiweiss,
            kohlenhydrate: kohlenhydrate,
            fett: fett,
            synced: synced,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$DiaryEntriesTableProcessedTableManager = ProcessedTableManager<
    _$AppDb,
    $DiaryEntriesTable,
    DiaryEntry,
    $$DiaryEntriesTableFilterComposer,
    $$DiaryEntriesTableOrderingComposer,
    $$DiaryEntriesTableAnnotationComposer,
    $$DiaryEntriesTableCreateCompanionBuilder,
    $$DiaryEntriesTableUpdateCompanionBuilder,
    (DiaryEntry, BaseReferences<_$AppDb, $DiaryEntriesTable, DiaryEntry>),
    DiaryEntry,
    PrefetchHooks Function()>;
typedef $$HealthDaysTableCreateCompanionBuilder = HealthDaysCompanion Function({
  required String tagYmd,
  Value<String?> datenBis,
  Value<int?> schritte,
  Value<int?> distanzM,
  Value<int?> etagen,
  Value<int?> kcalAktiv,
  Value<int?> kcalGesamt,
  Value<int?> kcalRuhe,
  Value<int?> hfRuhe,
  Value<int?> hfMin,
  Value<int?> hfMax,
  Value<int?> stressAvg,
  Value<int?> stressMax,
  Value<int?> bbMax,
  Value<int?> bbMin,
  Value<double?> spo2,
  Value<double?> atem,
  Value<double?> hrv,
  Value<double?> vo2max,
  Value<int?> fitnessAlter,
  Value<int?> readiness,
  Value<String?> readinessLevel,
  Value<String?> trainingsStatus,
  Value<int?> schlafDauerS,
  Value<int?> schlafScore,
  Value<int?> tiefS,
  Value<int?> leichtS,
  Value<int?> remS,
  Value<int?> wachS,
  Value<double?> spo2Nacht,
  Value<double?> atemNacht,
  required DateTime aktualisiert,
  Value<int> rowid,
});
typedef $$HealthDaysTableUpdateCompanionBuilder = HealthDaysCompanion Function({
  Value<String> tagYmd,
  Value<String?> datenBis,
  Value<int?> schritte,
  Value<int?> distanzM,
  Value<int?> etagen,
  Value<int?> kcalAktiv,
  Value<int?> kcalGesamt,
  Value<int?> kcalRuhe,
  Value<int?> hfRuhe,
  Value<int?> hfMin,
  Value<int?> hfMax,
  Value<int?> stressAvg,
  Value<int?> stressMax,
  Value<int?> bbMax,
  Value<int?> bbMin,
  Value<double?> spo2,
  Value<double?> atem,
  Value<double?> hrv,
  Value<double?> vo2max,
  Value<int?> fitnessAlter,
  Value<int?> readiness,
  Value<String?> readinessLevel,
  Value<String?> trainingsStatus,
  Value<int?> schlafDauerS,
  Value<int?> schlafScore,
  Value<int?> tiefS,
  Value<int?> leichtS,
  Value<int?> remS,
  Value<int?> wachS,
  Value<double?> spo2Nacht,
  Value<double?> atemNacht,
  Value<DateTime> aktualisiert,
  Value<int> rowid,
});

class $$HealthDaysTableFilterComposer
    extends Composer<_$AppDb, $HealthDaysTable> {
  $$HealthDaysTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get tagYmd => $composableBuilder(
      column: $table.tagYmd, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get datenBis => $composableBuilder(
      column: $table.datenBis, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get schritte => $composableBuilder(
      column: $table.schritte, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get distanzM => $composableBuilder(
      column: $table.distanzM, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get etagen => $composableBuilder(
      column: $table.etagen, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get kcalAktiv => $composableBuilder(
      column: $table.kcalAktiv, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get kcalGesamt => $composableBuilder(
      column: $table.kcalGesamt, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get kcalRuhe => $composableBuilder(
      column: $table.kcalRuhe, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get hfRuhe => $composableBuilder(
      column: $table.hfRuhe, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get hfMin => $composableBuilder(
      column: $table.hfMin, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get hfMax => $composableBuilder(
      column: $table.hfMax, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get stressAvg => $composableBuilder(
      column: $table.stressAvg, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get stressMax => $composableBuilder(
      column: $table.stressMax, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get bbMax => $composableBuilder(
      column: $table.bbMax, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get bbMin => $composableBuilder(
      column: $table.bbMin, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get spo2 => $composableBuilder(
      column: $table.spo2, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get atem => $composableBuilder(
      column: $table.atem, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get hrv => $composableBuilder(
      column: $table.hrv, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get vo2max => $composableBuilder(
      column: $table.vo2max, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get fitnessAlter => $composableBuilder(
      column: $table.fitnessAlter, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get readiness => $composableBuilder(
      column: $table.readiness, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get readinessLevel => $composableBuilder(
      column: $table.readinessLevel,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get trainingsStatus => $composableBuilder(
      column: $table.trainingsStatus,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get schlafDauerS => $composableBuilder(
      column: $table.schlafDauerS, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get schlafScore => $composableBuilder(
      column: $table.schlafScore, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get tiefS => $composableBuilder(
      column: $table.tiefS, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get leichtS => $composableBuilder(
      column: $table.leichtS, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get remS => $composableBuilder(
      column: $table.remS, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get wachS => $composableBuilder(
      column: $table.wachS, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get spo2Nacht => $composableBuilder(
      column: $table.spo2Nacht, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get atemNacht => $composableBuilder(
      column: $table.atemNacht, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get aktualisiert => $composableBuilder(
      column: $table.aktualisiert, builder: (column) => ColumnFilters(column));
}

class $$HealthDaysTableOrderingComposer
    extends Composer<_$AppDb, $HealthDaysTable> {
  $$HealthDaysTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get tagYmd => $composableBuilder(
      column: $table.tagYmd, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get datenBis => $composableBuilder(
      column: $table.datenBis, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get schritte => $composableBuilder(
      column: $table.schritte, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get distanzM => $composableBuilder(
      column: $table.distanzM, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get etagen => $composableBuilder(
      column: $table.etagen, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get kcalAktiv => $composableBuilder(
      column: $table.kcalAktiv, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get kcalGesamt => $composableBuilder(
      column: $table.kcalGesamt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get kcalRuhe => $composableBuilder(
      column: $table.kcalRuhe, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get hfRuhe => $composableBuilder(
      column: $table.hfRuhe, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get hfMin => $composableBuilder(
      column: $table.hfMin, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get hfMax => $composableBuilder(
      column: $table.hfMax, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get stressAvg => $composableBuilder(
      column: $table.stressAvg, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get stressMax => $composableBuilder(
      column: $table.stressMax, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get bbMax => $composableBuilder(
      column: $table.bbMax, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get bbMin => $composableBuilder(
      column: $table.bbMin, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get spo2 => $composableBuilder(
      column: $table.spo2, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get atem => $composableBuilder(
      column: $table.atem, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get hrv => $composableBuilder(
      column: $table.hrv, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get vo2max => $composableBuilder(
      column: $table.vo2max, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get fitnessAlter => $composableBuilder(
      column: $table.fitnessAlter,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get readiness => $composableBuilder(
      column: $table.readiness, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get readinessLevel => $composableBuilder(
      column: $table.readinessLevel,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get trainingsStatus => $composableBuilder(
      column: $table.trainingsStatus,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get schlafDauerS => $composableBuilder(
      column: $table.schlafDauerS,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get schlafScore => $composableBuilder(
      column: $table.schlafScore, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get tiefS => $composableBuilder(
      column: $table.tiefS, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get leichtS => $composableBuilder(
      column: $table.leichtS, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get remS => $composableBuilder(
      column: $table.remS, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get wachS => $composableBuilder(
      column: $table.wachS, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get spo2Nacht => $composableBuilder(
      column: $table.spo2Nacht, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get atemNacht => $composableBuilder(
      column: $table.atemNacht, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get aktualisiert => $composableBuilder(
      column: $table.aktualisiert,
      builder: (column) => ColumnOrderings(column));
}

class $$HealthDaysTableAnnotationComposer
    extends Composer<_$AppDb, $HealthDaysTable> {
  $$HealthDaysTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get tagYmd =>
      $composableBuilder(column: $table.tagYmd, builder: (column) => column);

  GeneratedColumn<String> get datenBis =>
      $composableBuilder(column: $table.datenBis, builder: (column) => column);

  GeneratedColumn<int> get schritte =>
      $composableBuilder(column: $table.schritte, builder: (column) => column);

  GeneratedColumn<int> get distanzM =>
      $composableBuilder(column: $table.distanzM, builder: (column) => column);

  GeneratedColumn<int> get etagen =>
      $composableBuilder(column: $table.etagen, builder: (column) => column);

  GeneratedColumn<int> get kcalAktiv =>
      $composableBuilder(column: $table.kcalAktiv, builder: (column) => column);

  GeneratedColumn<int> get kcalGesamt => $composableBuilder(
      column: $table.kcalGesamt, builder: (column) => column);

  GeneratedColumn<int> get kcalRuhe =>
      $composableBuilder(column: $table.kcalRuhe, builder: (column) => column);

  GeneratedColumn<int> get hfRuhe =>
      $composableBuilder(column: $table.hfRuhe, builder: (column) => column);

  GeneratedColumn<int> get hfMin =>
      $composableBuilder(column: $table.hfMin, builder: (column) => column);

  GeneratedColumn<int> get hfMax =>
      $composableBuilder(column: $table.hfMax, builder: (column) => column);

  GeneratedColumn<int> get stressAvg =>
      $composableBuilder(column: $table.stressAvg, builder: (column) => column);

  GeneratedColumn<int> get stressMax =>
      $composableBuilder(column: $table.stressMax, builder: (column) => column);

  GeneratedColumn<int> get bbMax =>
      $composableBuilder(column: $table.bbMax, builder: (column) => column);

  GeneratedColumn<int> get bbMin =>
      $composableBuilder(column: $table.bbMin, builder: (column) => column);

  GeneratedColumn<double> get spo2 =>
      $composableBuilder(column: $table.spo2, builder: (column) => column);

  GeneratedColumn<double> get atem =>
      $composableBuilder(column: $table.atem, builder: (column) => column);

  GeneratedColumn<double> get hrv =>
      $composableBuilder(column: $table.hrv, builder: (column) => column);

  GeneratedColumn<double> get vo2max =>
      $composableBuilder(column: $table.vo2max, builder: (column) => column);

  GeneratedColumn<int> get fitnessAlter => $composableBuilder(
      column: $table.fitnessAlter, builder: (column) => column);

  GeneratedColumn<int> get readiness =>
      $composableBuilder(column: $table.readiness, builder: (column) => column);

  GeneratedColumn<String> get readinessLevel => $composableBuilder(
      column: $table.readinessLevel, builder: (column) => column);

  GeneratedColumn<String> get trainingsStatus => $composableBuilder(
      column: $table.trainingsStatus, builder: (column) => column);

  GeneratedColumn<int> get schlafDauerS => $composableBuilder(
      column: $table.schlafDauerS, builder: (column) => column);

  GeneratedColumn<int> get schlafScore => $composableBuilder(
      column: $table.schlafScore, builder: (column) => column);

  GeneratedColumn<int> get tiefS =>
      $composableBuilder(column: $table.tiefS, builder: (column) => column);

  GeneratedColumn<int> get leichtS =>
      $composableBuilder(column: $table.leichtS, builder: (column) => column);

  GeneratedColumn<int> get remS =>
      $composableBuilder(column: $table.remS, builder: (column) => column);

  GeneratedColumn<int> get wachS =>
      $composableBuilder(column: $table.wachS, builder: (column) => column);

  GeneratedColumn<double> get spo2Nacht =>
      $composableBuilder(column: $table.spo2Nacht, builder: (column) => column);

  GeneratedColumn<double> get atemNacht =>
      $composableBuilder(column: $table.atemNacht, builder: (column) => column);

  GeneratedColumn<DateTime> get aktualisiert => $composableBuilder(
      column: $table.aktualisiert, builder: (column) => column);
}

class $$HealthDaysTableTableManager extends RootTableManager<
    _$AppDb,
    $HealthDaysTable,
    HealthDay,
    $$HealthDaysTableFilterComposer,
    $$HealthDaysTableOrderingComposer,
    $$HealthDaysTableAnnotationComposer,
    $$HealthDaysTableCreateCompanionBuilder,
    $$HealthDaysTableUpdateCompanionBuilder,
    (HealthDay, BaseReferences<_$AppDb, $HealthDaysTable, HealthDay>),
    HealthDay,
    PrefetchHooks Function()> {
  $$HealthDaysTableTableManager(_$AppDb db, $HealthDaysTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$HealthDaysTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$HealthDaysTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$HealthDaysTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> tagYmd = const Value.absent(),
            Value<String?> datenBis = const Value.absent(),
            Value<int?> schritte = const Value.absent(),
            Value<int?> distanzM = const Value.absent(),
            Value<int?> etagen = const Value.absent(),
            Value<int?> kcalAktiv = const Value.absent(),
            Value<int?> kcalGesamt = const Value.absent(),
            Value<int?> kcalRuhe = const Value.absent(),
            Value<int?> hfRuhe = const Value.absent(),
            Value<int?> hfMin = const Value.absent(),
            Value<int?> hfMax = const Value.absent(),
            Value<int?> stressAvg = const Value.absent(),
            Value<int?> stressMax = const Value.absent(),
            Value<int?> bbMax = const Value.absent(),
            Value<int?> bbMin = const Value.absent(),
            Value<double?> spo2 = const Value.absent(),
            Value<double?> atem = const Value.absent(),
            Value<double?> hrv = const Value.absent(),
            Value<double?> vo2max = const Value.absent(),
            Value<int?> fitnessAlter = const Value.absent(),
            Value<int?> readiness = const Value.absent(),
            Value<String?> readinessLevel = const Value.absent(),
            Value<String?> trainingsStatus = const Value.absent(),
            Value<int?> schlafDauerS = const Value.absent(),
            Value<int?> schlafScore = const Value.absent(),
            Value<int?> tiefS = const Value.absent(),
            Value<int?> leichtS = const Value.absent(),
            Value<int?> remS = const Value.absent(),
            Value<int?> wachS = const Value.absent(),
            Value<double?> spo2Nacht = const Value.absent(),
            Value<double?> atemNacht = const Value.absent(),
            Value<DateTime> aktualisiert = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              HealthDaysCompanion(
            tagYmd: tagYmd,
            datenBis: datenBis,
            schritte: schritte,
            distanzM: distanzM,
            etagen: etagen,
            kcalAktiv: kcalAktiv,
            kcalGesamt: kcalGesamt,
            kcalRuhe: kcalRuhe,
            hfRuhe: hfRuhe,
            hfMin: hfMin,
            hfMax: hfMax,
            stressAvg: stressAvg,
            stressMax: stressMax,
            bbMax: bbMax,
            bbMin: bbMin,
            spo2: spo2,
            atem: atem,
            hrv: hrv,
            vo2max: vo2max,
            fitnessAlter: fitnessAlter,
            readiness: readiness,
            readinessLevel: readinessLevel,
            trainingsStatus: trainingsStatus,
            schlafDauerS: schlafDauerS,
            schlafScore: schlafScore,
            tiefS: tiefS,
            leichtS: leichtS,
            remS: remS,
            wachS: wachS,
            spo2Nacht: spo2Nacht,
            atemNacht: atemNacht,
            aktualisiert: aktualisiert,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String tagYmd,
            Value<String?> datenBis = const Value.absent(),
            Value<int?> schritte = const Value.absent(),
            Value<int?> distanzM = const Value.absent(),
            Value<int?> etagen = const Value.absent(),
            Value<int?> kcalAktiv = const Value.absent(),
            Value<int?> kcalGesamt = const Value.absent(),
            Value<int?> kcalRuhe = const Value.absent(),
            Value<int?> hfRuhe = const Value.absent(),
            Value<int?> hfMin = const Value.absent(),
            Value<int?> hfMax = const Value.absent(),
            Value<int?> stressAvg = const Value.absent(),
            Value<int?> stressMax = const Value.absent(),
            Value<int?> bbMax = const Value.absent(),
            Value<int?> bbMin = const Value.absent(),
            Value<double?> spo2 = const Value.absent(),
            Value<double?> atem = const Value.absent(),
            Value<double?> hrv = const Value.absent(),
            Value<double?> vo2max = const Value.absent(),
            Value<int?> fitnessAlter = const Value.absent(),
            Value<int?> readiness = const Value.absent(),
            Value<String?> readinessLevel = const Value.absent(),
            Value<String?> trainingsStatus = const Value.absent(),
            Value<int?> schlafDauerS = const Value.absent(),
            Value<int?> schlafScore = const Value.absent(),
            Value<int?> tiefS = const Value.absent(),
            Value<int?> leichtS = const Value.absent(),
            Value<int?> remS = const Value.absent(),
            Value<int?> wachS = const Value.absent(),
            Value<double?> spo2Nacht = const Value.absent(),
            Value<double?> atemNacht = const Value.absent(),
            required DateTime aktualisiert,
            Value<int> rowid = const Value.absent(),
          }) =>
              HealthDaysCompanion.insert(
            tagYmd: tagYmd,
            datenBis: datenBis,
            schritte: schritte,
            distanzM: distanzM,
            etagen: etagen,
            kcalAktiv: kcalAktiv,
            kcalGesamt: kcalGesamt,
            kcalRuhe: kcalRuhe,
            hfRuhe: hfRuhe,
            hfMin: hfMin,
            hfMax: hfMax,
            stressAvg: stressAvg,
            stressMax: stressMax,
            bbMax: bbMax,
            bbMin: bbMin,
            spo2: spo2,
            atem: atem,
            hrv: hrv,
            vo2max: vo2max,
            fitnessAlter: fitnessAlter,
            readiness: readiness,
            readinessLevel: readinessLevel,
            trainingsStatus: trainingsStatus,
            schlafDauerS: schlafDauerS,
            schlafScore: schlafScore,
            tiefS: tiefS,
            leichtS: leichtS,
            remS: remS,
            wachS: wachS,
            spo2Nacht: spo2Nacht,
            atemNacht: atemNacht,
            aktualisiert: aktualisiert,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$HealthDaysTableProcessedTableManager = ProcessedTableManager<
    _$AppDb,
    $HealthDaysTable,
    HealthDay,
    $$HealthDaysTableFilterComposer,
    $$HealthDaysTableOrderingComposer,
    $$HealthDaysTableAnnotationComposer,
    $$HealthDaysTableCreateCompanionBuilder,
    $$HealthDaysTableUpdateCompanionBuilder,
    (HealthDay, BaseReferences<_$AppDb, $HealthDaysTable, HealthDay>),
    HealthDay,
    PrefetchHooks Function()>;
typedef $$KoerperLogsTableCreateCompanionBuilder = KoerperLogsCompanion
    Function({
  required String tagYmd,
  Value<double?> gewichtKg,
  Value<int?> wasserMl,
  required DateTime updatedAt,
  Value<int> rowid,
});
typedef $$KoerperLogsTableUpdateCompanionBuilder = KoerperLogsCompanion
    Function({
  Value<String> tagYmd,
  Value<double?> gewichtKg,
  Value<int?> wasserMl,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});

class $$KoerperLogsTableFilterComposer
    extends Composer<_$AppDb, $KoerperLogsTable> {
  $$KoerperLogsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get tagYmd => $composableBuilder(
      column: $table.tagYmd, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get gewichtKg => $composableBuilder(
      column: $table.gewichtKg, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get wasserMl => $composableBuilder(
      column: $table.wasserMl, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnFilters(column));
}

class $$KoerperLogsTableOrderingComposer
    extends Composer<_$AppDb, $KoerperLogsTable> {
  $$KoerperLogsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get tagYmd => $composableBuilder(
      column: $table.tagYmd, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get gewichtKg => $composableBuilder(
      column: $table.gewichtKg, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get wasserMl => $composableBuilder(
      column: $table.wasserMl, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnOrderings(column));
}

class $$KoerperLogsTableAnnotationComposer
    extends Composer<_$AppDb, $KoerperLogsTable> {
  $$KoerperLogsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get tagYmd =>
      $composableBuilder(column: $table.tagYmd, builder: (column) => column);

  GeneratedColumn<double> get gewichtKg =>
      $composableBuilder(column: $table.gewichtKg, builder: (column) => column);

  GeneratedColumn<int> get wasserMl =>
      $composableBuilder(column: $table.wasserMl, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$KoerperLogsTableTableManager extends RootTableManager<
    _$AppDb,
    $KoerperLogsTable,
    KoerperLog,
    $$KoerperLogsTableFilterComposer,
    $$KoerperLogsTableOrderingComposer,
    $$KoerperLogsTableAnnotationComposer,
    $$KoerperLogsTableCreateCompanionBuilder,
    $$KoerperLogsTableUpdateCompanionBuilder,
    (KoerperLog, BaseReferences<_$AppDb, $KoerperLogsTable, KoerperLog>),
    KoerperLog,
    PrefetchHooks Function()> {
  $$KoerperLogsTableTableManager(_$AppDb db, $KoerperLogsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$KoerperLogsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$KoerperLogsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$KoerperLogsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> tagYmd = const Value.absent(),
            Value<double?> gewichtKg = const Value.absent(),
            Value<int?> wasserMl = const Value.absent(),
            Value<DateTime> updatedAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              KoerperLogsCompanion(
            tagYmd: tagYmd,
            gewichtKg: gewichtKg,
            wasserMl: wasserMl,
            updatedAt: updatedAt,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String tagYmd,
            Value<double?> gewichtKg = const Value.absent(),
            Value<int?> wasserMl = const Value.absent(),
            required DateTime updatedAt,
            Value<int> rowid = const Value.absent(),
          }) =>
              KoerperLogsCompanion.insert(
            tagYmd: tagYmd,
            gewichtKg: gewichtKg,
            wasserMl: wasserMl,
            updatedAt: updatedAt,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$KoerperLogsTableProcessedTableManager = ProcessedTableManager<
    _$AppDb,
    $KoerperLogsTable,
    KoerperLog,
    $$KoerperLogsTableFilterComposer,
    $$KoerperLogsTableOrderingComposer,
    $$KoerperLogsTableAnnotationComposer,
    $$KoerperLogsTableCreateCompanionBuilder,
    $$KoerperLogsTableUpdateCompanionBuilder,
    (KoerperLog, BaseReferences<_$AppDb, $KoerperLogsTable, KoerperLog>),
    KoerperLog,
    PrefetchHooks Function()>;

class $AppDbManager {
  final _$AppDb _db;
  $AppDbManager(this._db);
  $$WorkoutPlansTableTableManager get workoutPlans =>
      $$WorkoutPlansTableTableManager(_db, _db.workoutPlans);
  $$PlanDaysTableTableManager get planDays =>
      $$PlanDaysTableTableManager(_db, _db.planDays);
  $$PlanExercisesTableTableManager get planExercises =>
      $$PlanExercisesTableTableManager(_db, _db.planExercises);
  $$WorkoutSessionsTableTableManager get workoutSessions =>
      $$WorkoutSessionsTableTableManager(_db, _db.workoutSessions);
  $$SessionSetsTableTableManager get sessionSets =>
      $$SessionSetsTableTableManager(_db, _db.sessionSets);
  $$CardioActivitiesTableTableManager get cardioActivities =>
      $$CardioActivitiesTableTableManager(_db, _db.cardioActivities);
  $$FoodsTableTableManager get foods =>
      $$FoodsTableTableManager(_db, _db.foods);
  $$DiaryEntriesTableTableManager get diaryEntries =>
      $$DiaryEntriesTableTableManager(_db, _db.diaryEntries);
  $$HealthDaysTableTableManager get healthDays =>
      $$HealthDaysTableTableManager(_db, _db.healthDays);
  $$KoerperLogsTableTableManager get koerperLogs =>
      $$KoerperLogsTableTableManager(_db, _db.koerperLogs);
}
