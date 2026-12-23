import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

part 'db.g.dart';

/// Lokale Datenbank (führend): Trainingspläne, Einheiten, Cardio,
/// Ernährungstagebuch, gecachte Garmin-Tageswerte, Körperdaten.

class WorkoutPlans extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
  TextColumn get notizen => text().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

class PlanDays extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get planId => integer().references(() => WorkoutPlans, #id)();
  IntColumn get weekday => integer()();
  TextColumn get label => text().nullable()();
}

class PlanExercises extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get dayId => integer().references(() => PlanDays, #id)();
  TextColumn get name => text()();
  IntColumn get sortIndex => integer()();
  IntColumn get sets => integer().withDefault(const Constant(3))();
  IntColumn get reps => integer().withDefault(const Constant(10))();
  RealColumn get weightKg => real().nullable()();
  IntColumn get restSec => integer().withDefault(const Constant(90))();
}

class WorkoutSessions extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get clientId => text()();
  TextColumn get name => text()();
  IntColumn get planId => integer().nullable()();
  TextColumn get planTag => text().nullable()();
  DateTimeColumn get startedAt => dateTime()();
  DateTimeColumn get endedAt => dateTime().nullable()();
  TextColumn get notes => text().nullable()();
  BoolColumn get synced => boolean().withDefault(const Constant(false))();
}

class SessionSets extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get sessionId => integer().references(() => WorkoutSessions, #id)();
  TextColumn get exercise => text()();
  IntColumn get setNr => integer()();
  IntColumn get reps => integer().nullable()();
  RealColumn get weightKg => real().nullable()();
  RealColumn get rpe => real().nullable()();
  BoolColumn get done => boolean().withDefault(const Constant(false))();
}

class CardioActivities extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get clientId => text()();
  TextColumn get typ => text()();
  DateTimeColumn get startedAt => dateTime()();
  IntColumn get dauerS => integer()();
  RealColumn get distanzM => real()();
  IntColumn get kcal => integer().nullable()();
  TextColumn get notizen => text().nullable()();
  TextColumn get trackJson => text().nullable()();
  BoolColumn get synced => boolean().withDefault(const Constant(false))();
}

class Foods extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
  TextColumn get marke => text().nullable()();
  TextColumn get barcode => text().nullable()();
  RealColumn get kcal100 => real()();
  RealColumn get eiweiss100 => real().nullable()();
  RealColumn get kohlen100 => real().nullable()();
  RealColumn get fett100 => real().nullable()();
  RealColumn get portionG => real().nullable()();
  TextColumn get quelle => text().withDefault(const Constant('manuell'))();
  DateTimeColumn get updatedAt => dateTime()();
}

class DiaryEntries extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get clientId => text()();
  TextColumn get tagYmd => text()();
  TextColumn get mahlzeit => text()();
  TextColumn get name => text()();
  RealColumn get gramm => real().nullable()();
  RealColumn get kcal => real()();
  RealColumn get eiweiss => real().nullable()();
  RealColumn get kohlenhydrate => real().nullable()();
  RealColumn get fett => real().nullable()();
  BoolColumn get synced => boolean().withDefault(const Constant(false))();
}

class HealthDays extends Table {
  TextColumn get tagYmd => text()();
  TextColumn get datenBis => text().nullable()();
  IntColumn get schritte => integer().nullable()();
  IntColumn get distanzM => integer().nullable()();
  IntColumn get etagen => integer().nullable()();
  IntColumn get kcalAktiv => integer().nullable()();
  IntColumn get kcalGesamt => integer().nullable()();
  IntColumn get kcalRuhe => integer().nullable()();
  IntColumn get hfRuhe => integer().nullable()();
  IntColumn get hfMin => integer().nullable()();
  IntColumn get hfMax => integer().nullable()();
  IntColumn get stressAvg => integer().nullable()();
  IntColumn get stressMax => integer().nullable()();
  IntColumn get bbMax => integer().nullable()();
  IntColumn get bbMin => integer().nullable()();
  RealColumn get spo2 => real().nullable()();
  RealColumn get atem => real().nullable()();
  RealColumn get hrv => real().nullable()();
  RealColumn get vo2max => real().nullable()();
  IntColumn get fitnessAlter => integer().nullable()();
  IntColumn get readiness => integer().nullable()();
  TextColumn get readinessLevel => text().nullable()();
  TextColumn get trainingsStatus => text().nullable()();
  IntColumn get schlafDauerS => integer().nullable()();
  IntColumn get schlafScore => integer().nullable()();
  IntColumn get tiefS => integer().nullable()();
  IntColumn get leichtS => integer().nullable()();
  IntColumn get remS => integer().nullable()();
  IntColumn get wachS => integer().nullable()();
  RealColumn get spo2Nacht => real().nullable()();
  RealColumn get atemNacht => real().nullable()();
  DateTimeColumn get aktualisiert => dateTime()();

  @override
  Set<Column> get primaryKey => {tagYmd};
}

class KoerperLogs extends Table {
  TextColumn get tagYmd => text()();
  RealColumn get gewichtKg => real().nullable()();
  IntColumn get wasserMl => integer().nullable()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {tagYmd};
}

@DriftDatabase(tables: [
  WorkoutPlans,
  PlanDays,
  PlanExercises,
  WorkoutSessions,
  SessionSets,
  CardioActivities,
  Foods,
  DiaryEntries,
  HealthDays,
  KoerperLogs,
])
class AppDb extends _$AppDb {
  AppDb(super.e);

  AppDb.offen() : super(_oeffnen());

  static QueryExecutor _oeffnen() {
    return LazyDatabase(() async {
      final dir = await getApplicationDocumentsDirectory();
      final datei = File(p.join(dir.path, 'vrtx.sqlite'));
      return NativeDatabase.createInBackground(datei);
    });
  }

  @override
  int get schemaVersion => 1;

  /* ---- Abfrage-Helfer, damit die Oberfläche kompakt bleibt ---- */

  Future<void> gesundheitTagSpeichern(HealthDaysCompanion eintrag) {
    return into(healthDays).insertOnConflictUpdate(eintrag);
  }

  Future<void> koerperSpeichern(KoerperLogsCompanion eintrag) {
    return into(koerperLogs).insertOnConflictUpdate(eintrag);
  }

  Future<List<HealthDay>> gesundheitReihe(int tage) async {
    final von = DateTime.now().subtract(Duration(days: tage));
    final query = select(healthDays)
      ..where((t) => t.tagYmd.isBiggerOrEqualValue(ymdString(von)))
      ..orderBy([(t) => OrderingTerm.asc(t.tagYmd)]);
    return query.get();
  }

  static String ymdString(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}
