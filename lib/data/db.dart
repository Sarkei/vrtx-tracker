import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:clock/clock.dart';

import '../core/gesundheit_merge.dart';
import '../core/training_engine.dart';
import '../core/util.dart';

part 'db.g.dart';

class WorkoutPlans extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get clientId => text().nullable()();
  TextColumn get name => text()();
  TextColumn get notizen => text().nullable()();
  TextColumn get ziel => text().nullable()();
  BoolColumn get adaptive => boolean().withDefault(const Constant(true))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().nullable()();
  DateTimeColumn get deletedAt => dateTime().nullable()();
  BoolColumn get synced => boolean().withDefault(const Constant(false))();
}

class PlanDays extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get planId => integer().references(WorkoutPlans, #id)();
  IntColumn get weekday => integer()();
  IntColumn get sortIndex => integer().withDefault(const Constant(0))();
  TextColumn get label => text().nullable()();
}

class PlanExercises extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get dayId => integer().references(PlanDays, #id)();
  IntColumn get exerciseId => integer().nullable()();
  TextColumn get name => text()();
  IntColumn get sortIndex => integer()();
  IntColumn get sets => integer().withDefault(const Constant(3))();
  IntColumn get reps => integer().withDefault(const Constant(10))();
  IntColumn get repsMin => integer().nullable()();
  IntColumn get repsMax => integer().nullable()();
  RealColumn get weightKg => real().nullable()();
  RealColumn get rpe => real().nullable()();
  IntColumn get restSec => integer().withDefault(const Constant(90))();
  TextColumn get notizen => text().nullable()();
  TextColumn get alternativeGruppe => text().nullable()();
}

class Exercises extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get clientId => text().nullable()();
  TextColumn get name => text()();
  TextColumn get muscleGroup => text()();
  TextColumn get equipment => text()();
  TextColumn get instructions => text().nullable()();
  TextColumn get alternativesJson => text().nullable()();
  BoolColumn get isCustom => boolean().withDefault(const Constant(false))();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
}

class WorkoutTemplates extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get clientId => text()();
  TextColumn get name => text()();
  TextColumn get description => text().nullable()();
  TextColumn get focus => text().nullable()();
  IntColumn get estimatedMinutes => integer().withDefault(const Constant(45))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get deletedAt => dateTime().nullable()();
  BoolColumn get synced => boolean().withDefault(const Constant(false))();
}

class TemplateExercises extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get templateId => integer().references(
    WorkoutTemplates,
    #id,
    onDelete: KeyAction.cascade,
  )();
  IntColumn get exerciseId => integer().nullable()();
  TextColumn get name => text()();
  TextColumn get muscleGroup => text().nullable()();
  IntColumn get sortIndex => integer()();
  IntColumn get targetSets => integer().withDefault(const Constant(3))();
  IntColumn get repsMin => integer().withDefault(const Constant(8))();
  IntColumn get repsMax => integer().withDefault(const Constant(12))();
  RealColumn get weightKg => real().nullable()();
  RealColumn get rpe => real().nullable()();
  IntColumn get restSec => integer().withDefault(const Constant(90))();
  TextColumn get notes => text().nullable()();
  TextColumn get blockClientId => text().nullable()();
  TextColumn get blockTyp => text().withDefault(const Constant('single'))();
  IntColumn get blockPosition => integer().withDefault(const Constant(0))();
  TextColumn get gruppeKey => text().nullable()();
  TextColumn get satzTyp => text().withDefault(const Constant('normal'))();
  IntColumn get workSec => integer().nullable()();
  IntColumn get intervalSec => integer().nullable()();
  IntColumn get rounds => integer().nullable()();
  RealColumn get durationMin => real().nullable()();
  TextColumn get coachText => text().nullable()();
}

class WorkoutSessions extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get clientId => text()();
  TextColumn get name => text()();
  IntColumn get planId => integer().nullable()();
  IntColumn get planDayId => integer().nullable()();
  IntColumn get templateId => integer().nullable()();
  TextColumn get planTag => text().nullable()();
  DateTimeColumn get startedAt => dateTime()();
  DateTimeColumn get endedAt => dateTime().nullable()();
  TextColumn get notes => text().nullable()();
  TextColumn get feedbackJson => text().nullable()();
  TextColumn get strukturJson => text().nullable()();
  DateTimeColumn get updatedAt => dateTime().nullable()();
  DateTimeColumn get deletedAt => dateTime().nullable()();
  BoolColumn get synced => boolean().withDefault(const Constant(false))();
}

class SessionSets extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get clientId => text().nullable()();
  IntColumn get sessionId =>
      integer().references(WorkoutSessions, #id, onDelete: KeyAction.cascade)();
  IntColumn get templateExerciseId => integer().nullable()();
  TextColumn get exercise => text()();
  IntColumn get setNr => integer()();
  IntColumn get reps => integer().nullable()();
  RealColumn get weightKg => real().nullable()();
  RealColumn get rpe => real().nullable()();
  IntColumn get durationS => integer().nullable()();
  IntColumn get restSec => integer().withDefault(const Constant(90))();
  TextColumn get notes => text().nullable()();
  BoolColumn get done => boolean().withDefault(const Constant(false))();
  DateTimeColumn get updatedAt => dateTime().nullable()();
  TextColumn get blockClientId => text().nullable()();
  TextColumn get blockTyp => text().withDefault(const Constant('single'))();
  IntColumn get runde => integer().nullable()();
  TextColumn get gruppeKey => text().nullable()();
  TextColumn get satzTyp => text().withDefault(const Constant('normal'))();
  DateTimeColumn get completedAt => dateTime().nullable()();
}

class CardioActivities extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get clientId => text()();
  TextColumn get typ => text()();
  DateTimeColumn get startedAt => dateTime()();
  IntColumn get dauerS => integer()();
  RealColumn get distanzM => real()();
  IntColumn get kcal => integer().nullable()();
  IntColumn get hfAvg => integer().nullable()();
  IntColumn get hfMax => integer().nullable()();
  TextColumn get notizen => text().nullable()();
  TextColumn get trackJson => text().nullable()();
  TextColumn get routeClientId => text().nullable()();
  TextColumn get garminActivityId => text().nullable()();
  DateTimeColumn get updatedAt => dateTime().nullable()();
  DateTimeColumn get deletedAt => dateTime().nullable()();
  BoolColumn get synced => boolean().withDefault(const Constant(false))();
}

class CardioPlans extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get userId => integer().nullable()();
  TextColumn get clientId => text()();
  TextColumn get name => text()();
  TextColumn get typ => text()();
  TextColumn get tagYmd => text().nullable()();
  RealColumn get zieldistanzM => real().nullable()();
  IntColumn get zieldauerS => integer().nullable()();
  TextColumn get intensitaetJson => text().nullable()();
  TextColumn get status => text().withDefault(const Constant('geplant'))();
  TextColumn get quelle => text().withDefault(const Constant('manuell'))();
  TextColumn get readinessHinweis => text().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get deletedAt => dateTime().nullable()();
  BoolColumn get synced => boolean().withDefault(const Constant(false))();
}

class CardioRoutes extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get userId => integer().nullable()();
  TextColumn get clientId => text()();
  TextColumn get name => text()();
  TextColumn get profil => text()();
  TextColumn get startUndZielKoordinaten => text().nullable()();
  TextColumn get waypointsJson => text().nullable()();
  RealColumn get zielDistanzM => real().nullable()();
  RealColumn get tatsaechlicheDistanzM => real().nullable()();
  IntColumn get dauerS => integer().nullable()();
  TextColumn get shape => text().nullable()();
  TextColumn get manoeverJson => text().nullable()();
  TextColumn get attribution =>
      text().withDefault(const Constant('OpenStreetMap contributors'))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get deletedAt => dateTime().nullable()();
  BoolColumn get synced => boolean().withDefault(const Constant(false))();
}

class ReadinessChecks extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get userId => integer().nullable()();
  TextColumn get clientId => text()();
  TextColumn get tagYmd => text()();
  IntColumn get schlafDauerS => integer().nullable()();
  IntColumn get schlafQualitaet => integer().nullable()();
  TextColumn get symptomeJson => text().nullable()();
  IntColumn get stress => integer().nullable()();
  IntColumn get muskelkater => integer().nullable()();
  IntColumn get score => integer().nullable()();
  TextColumn get empfehlung => text().nullable()();
  TextColumn get erklaerung => text().nullable()();
  TextColumn get nutzerEntscheidung => text().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get deletedAt => dateTime().nullable()();
  BoolColumn get synced => boolean().withDefault(const Constant(false))();
}

class Foods extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get clientId => text().nullable()();
  TextColumn get name => text()();
  TextColumn get marke => text().nullable()();
  TextColumn get barcode => text().nullable()();
  RealColumn get kcal100 => real()();
  RealColumn get eiweiss100 => real().nullable()();
  RealColumn get kohlen100 => real().nullable()();
  RealColumn get fett100 => real().nullable()();
  RealColumn get ballaststoffe100 => real().nullable()();
  RealColumn get zucker100 => real().nullable()();
  RealColumn get salz100 => real().nullable()();
  RealColumn get portionG => real().nullable()();
  TextColumn get portionLabel => text().nullable()();
  TextColumn get quelle => text().withDefault(const Constant('manuell'))();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();
}

class DiaryEntries extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get clientId => text()();
  IntColumn get foodId => integer().nullable()();
  TextColumn get tagYmd => text()();
  TextColumn get mahlzeit => text()();
  TextColumn get name => text()();
  RealColumn get gramm => real().nullable()();
  RealColumn get portionAmount => real().nullable()();
  TextColumn get portionUnit => text().nullable()();
  RealColumn get kcal => real()();
  RealColumn get eiweiss => real().nullable()();
  RealColumn get kohlenhydrate => real().nullable()();
  RealColumn get fett => real().nullable()();
  RealColumn get ballaststoffe => real().nullable()();
  RealColumn get zucker => real().nullable()();
  RealColumn get salz => real().nullable()();
  TextColumn get rezeptClientId => text().nullable()();
  TextColumn get quelle => text().withDefault(const Constant('manuell'))();
  RealColumn get kiKonfidenz => real().nullable()();
  TextColumn get kiHinweis => text().nullable()();
  DateTimeColumn get updatedAt => dateTime().nullable()();
  DateTimeColumn get deletedAt => dateTime().nullable()();
  BoolColumn get synced => boolean().withDefault(const Constant(false))();
}

class MealTemplates extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get clientId => text()();
  TextColumn get name => text()();
  TextColumn get mahlzeit => text()();
  RealColumn get portionen => real().withDefault(const Constant(1.0))();
  TextColumn get anleitung => text().nullable()();
  TextColumn get quelle => text().withDefault(const Constant('manuell'))();
  RealColumn get kiKonfidenz => real().nullable()();
  TextColumn get kiHinweis => text().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get deletedAt => dateTime().nullable()();
  BoolColumn get synced => boolean().withDefault(const Constant(false))();
}

class MealTemplateItems extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get templateId =>
      integer().references(MealTemplates, #id, onDelete: KeyAction.cascade)();
  IntColumn get foodId => integer().nullable()();
  TextColumn get name => text()();
  RealColumn get gramm => real().nullable()();
  RealColumn get portionAmount => real().nullable()();
  TextColumn get portionUnit => text().nullable()();
  RealColumn get kcal => real()();
  RealColumn get eiweiss => real().nullable()();
  RealColumn get kohlenhydrate => real().nullable()();
  RealColumn get fett => real().nullable()();
  RealColumn get ballaststoffe => real().nullable()();
  RealColumn get zucker => real().nullable()();
  RealColumn get salz => real().nullable()();
  TextColumn get quelle => text().withDefault(const Constant('manuell'))();
  RealColumn get kiKonfidenz => real().nullable()();
  TextColumn get kiHinweis => text().nullable()();
  IntColumn get sortIndex => integer().withDefault(const Constant(0))();
}

class DayTemplates extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get clientId => text()();
  TextColumn get name => text()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get deletedAt => dateTime().nullable()();
  BoolColumn get synced => boolean().withDefault(const Constant(false))();
}

class DayTemplateItems extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get templateId =>
      integer().references(DayTemplates, #id, onDelete: KeyAction.cascade)();
  IntColumn get foodId => integer().nullable()();
  TextColumn get mahlzeit => text()();
  TextColumn get name => text()();
  RealColumn get gramm => real().nullable()();
  RealColumn get portionAmount => real().nullable()();
  TextColumn get portionUnit => text().nullable()();
  RealColumn get kcal => real()();
  RealColumn get eiweiss => real().nullable()();
  RealColumn get kohlenhydrate => real().nullable()();
  RealColumn get fett => real().nullable()();
  RealColumn get ballaststoffe => real().nullable()();
  RealColumn get zucker => real().nullable()();
  RealColumn get salz => real().nullable()();
  IntColumn get sortIndex => integer().withDefault(const Constant(0))();
}

class SyncTombstones extends Table {
  TextColumn get entityType => text()();
  TextColumn get entityId => text()();
  DateTimeColumn get deletedAt => dateTime()();
  BoolColumn get synced => boolean().withDefault(const Constant(false))();
  @override
  Set<Column> get primaryKey => {entityType, entityId};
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
  TextColumn get hrvStatus => text().nullable()();
  RealColumn get vo2max => real().nullable()();
  IntColumn get fitnessAlter => integer().nullable()();
  IntColumn get readiness => integer().nullable()();
  TextColumn get readinessLevel => text().nullable()();
  TextColumn get trainingsStatus => text().nullable()();
  RealColumn get fitnessTrend => real().nullable()();
  IntColumn get schlafDauerS => integer().nullable()();
  IntColumn get schlafScore => integer().nullable()();
  TextColumn get schlafQualitaet => text().nullable()();
  IntColumn get tiefS => integer().nullable()();
  IntColumn get leichtS => integer().nullable()();
  IntColumn get remS => integer().nullable()();
  IntColumn get wachS => integer().nullable()();
  RealColumn get schlafStress => real().nullable()();
  RealColumn get schlafHf => real().nullable()();
  RealColumn get spo2Nacht => real().nullable()();
  RealColumn get atemNacht => real().nullable()();
  TextColumn get syncStatusJson => text().nullable()();
  DateTimeColumn get aktualisiert => dateTime()();
  @override
  Set<Column> get primaryKey => {tagYmd};
}

class KoerperLogs extends Table {
  TextColumn get tagYmd => text()();
  RealColumn get gewichtKg => real().nullable()();
  IntColumn get wasserMl => integer().nullable()();
  // Lokal aus Health Connect (Hybrid 2.4). Wird NICHT per Server-Sync
  // übertragen — das Server-Schema kennt das Feld nicht (Payload in
  // push_sync.dart bleibt unverändert).
  RealColumn get koerperFettProzent => real().nullable()();
  DateTimeColumn get updatedAt => dateTime()();
  @override
  Set<Column> get primaryKey => {tagYmd};
}

class Supplements extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get clientId => text()();
  TextColumn get name => text()();
  RealColumn get dosisMg => real().nullable()();
  BoolColumn get aktiv => boolean().withDefault(const Constant(true))();
  BoolColumn get synced => boolean().withDefault(const Constant(false))();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get deletedAt => dateTime().nullable()();
}

class SupplementLogs extends Table {
  IntColumn get supplementId => integer()();
  TextColumn get tagYmd => text()();
  BoolColumn get genommen => boolean().withDefault(const Constant(false))();
  BoolColumn get synced => boolean().withDefault(const Constant(false))();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  @override
  Set<Column> get primaryKey => {supplementId, tagYmd};
}

@DataClassName('KoerperUmfang')
class KoerperUmfange extends Table {
  TextColumn get tagYmd => text()();
  RealColumn get bauchCm => real().nullable()();
  RealColumn get brustCm => real().nullable()();
  RealColumn get bizepsCm => real().nullable()();
  RealColumn get oberschenkelCm => real().nullable()();
  RealColumn get wadeCm => real().nullable()();
  RealColumn get halsCm => real().nullable()();
  RealColumn get kfaProzent => real().nullable()();
  BoolColumn get synced => boolean().withDefault(const Constant(false))();
  DateTimeColumn get updatedAt => dateTime()();
  @override
  Set<Column> get primaryKey => {tagYmd};
}

@DataClassName('Verletzung')
class Verletzungen extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get clientId => text()();
  TextColumn get bereich => text()();
  TextColumn get vonYmd => text()();
  TextColumn get bisYmd => text().nullable()();
  TextColumn get notiz => text().nullable()();
  BoolColumn get synced => boolean().withDefault(const Constant(false))();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get deletedAt => dateTime().nullable()();
}

class Einstellungen extends Table {
  TextColumn get schluessel => text()();
  TextColumn get wert => text()();
  @override
  Set<Column> get primaryKey => {schluessel};
}

/// Entwurf einer laufenden GPS-Aufzeichnung (Paket 2.4, F8a). Es gibt
/// höchstens einen offenen Draft: Er wird periodisch aus dem
/// Tracking-Screen fortgeschrieben und beim normalen Speichern/Verwerfen
/// gelöscht. Punkte und Segment-Starts liegen als JSON-Text vor
/// (Serialisierung in `lib/core/gps_draft.dart`).
class TrackingDrafts extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get typ => text()();
  DateTimeColumn get startedAt => dateTime()();
  TextColumn get punkteJson => text()();
  TextColumn get segmentStartsJson =>
      text().withDefault(const Constant('[]'))();
  RealColumn get distanzM => real().withDefault(const Constant(0))();
  IntColumn get pausiertSek => integer().withDefault(const Constant(0))();
  TextColumn get routeClientId => text().nullable()();
  DateTimeColumn get updatedAt => dateTime()();
}

@DriftDatabase(
  tables: [
    WorkoutPlans,
    PlanDays,
    PlanExercises,
    Exercises,
    WorkoutTemplates,
    TemplateExercises,
    WorkoutSessions,
    SessionSets,
    CardioActivities,
    CardioPlans,
    CardioRoutes,
    ReadinessChecks,
    Foods,
    DiaryEntries,
    MealTemplates,
    MealTemplateItems,
    DayTemplates,
    DayTemplateItems,
    SyncTombstones,
    HealthDays,
    KoerperLogs,
    Supplements,
    SupplementLogs,
    KoerperUmfange,
    Verletzungen,
    Einstellungen,
    TrackingDrafts,
  ],
)
class AppDb extends _$AppDb {
  AppDb(super.e);
  AppDb.offen({String dateiName = 'vrtx_local.sqlite'})
    : super(_oeffnen(dateiName));

  static QueryExecutor _oeffnen(String dateiName) {
    if (!RegExp(r'^[A-Za-z0-9_.-]+$').hasMatch(dateiName) ||
        dateiName.contains('..')) {
      throw ArgumentError.value(
        dateiName,
        'dateiName',
        'Ungültiger Datenbankname',
      );
    }
    return LazyDatabase(() async {
      final dir = await getApplicationDocumentsDirectory();
      final datei = File(p.join(dir.path, dateiName));
      return NativeDatabase.createInBackground(datei);
    });
  }

  @override
  int get schemaVersion => 9;

  /// F10: Leistungs-Indizes ausschließlich per SQL, ohne
  /// Drift-Annotationen, damit kein Generator-Lauf (db.g.dart) nötig
  /// ist. [session_sets]-Index deckt die gefilterten Satz-Abfragen der
  /// Last-/Muskel-Provider (Session-ID, bei der Muskelkarte plus done);
  /// der Sessions-Index deckt Datumsfenster über nicht gelöschte
  /// Sessions. IF NOT EXISTS macht den Helfer idempotent.
  Future<void> _leistungsIndizesAnlegen() async {
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_session_sets_session_done '
      'ON session_sets (session_id, done)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_workout_sessions_deleted_started '
      'ON workout_sessions (deleted_at, started_at)',
    );
  }

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
      await _leistungsIndizesAnlegen();
    },
    onUpgrade: (m, from, to) async {
      if (from < 3) {
        await m.createTable(supplements);
        await m.createTable(supplementLogs);
        await m.createTable(koerperUmfange);
        await m.createTable(verletzungen);
        await m.createTable(einstellungen);
      }
      if (from < 2) {
        await m.addColumn(workoutPlans, workoutPlans.clientId);
        await m.addColumn(workoutPlans, workoutPlans.ziel);
        await m.addColumn(workoutPlans, workoutPlans.adaptive);
        await m.addColumn(workoutPlans, workoutPlans.updatedAt);
        await m.addColumn(workoutPlans, workoutPlans.deletedAt);
        await m.addColumn(workoutPlans, workoutPlans.synced);
        await m.addColumn(planDays, planDays.sortIndex);
        await m.addColumn(planExercises, planExercises.exerciseId);
        await m.addColumn(planExercises, planExercises.repsMin);
        await m.addColumn(planExercises, planExercises.repsMax);
        await m.addColumn(planExercises, planExercises.rpe);
        await m.addColumn(planExercises, planExercises.notizen);
        await m.addColumn(planExercises, planExercises.alternativeGruppe);
        await m.addColumn(workoutSessions, workoutSessions.planDayId);
        await m.addColumn(workoutSessions, workoutSessions.templateId);
        await m.addColumn(workoutSessions, workoutSessions.feedbackJson);
        await m.addColumn(workoutSessions, workoutSessions.updatedAt);
        await m.addColumn(workoutSessions, workoutSessions.deletedAt);
        await m.addColumn(sessionSets, sessionSets.clientId);
        await m.addColumn(sessionSets, sessionSets.templateExerciseId);
        await m.addColumn(sessionSets, sessionSets.durationS);
        await m.addColumn(sessionSets, sessionSets.restSec);
        await m.addColumn(sessionSets, sessionSets.notes);
        await m.addColumn(sessionSets, sessionSets.updatedAt);
        await m.addColumn(cardioActivities, cardioActivities.hfAvg);
        await m.addColumn(cardioActivities, cardioActivities.hfMax);
        await m.addColumn(cardioActivities, cardioActivities.updatedAt);
        await m.addColumn(cardioActivities, cardioActivities.deletedAt);
        await m.addColumn(foods, foods.clientId);
        await m.addColumn(foods, foods.ballaststoffe100);
        await m.addColumn(foods, foods.zucker100);
        await m.addColumn(foods, foods.salz100);
        await m.addColumn(foods, foods.portionLabel);
        await m.addColumn(foods, foods.deletedAt);
        await m.addColumn(diaryEntries, diaryEntries.foodId);
        await m.addColumn(diaryEntries, diaryEntries.portionAmount);
        await m.addColumn(diaryEntries, diaryEntries.portionUnit);
        await m.addColumn(diaryEntries, diaryEntries.ballaststoffe);
        await m.addColumn(diaryEntries, diaryEntries.zucker);
        await m.addColumn(diaryEntries, diaryEntries.salz);
        await m.addColumn(diaryEntries, diaryEntries.updatedAt);
        await m.addColumn(diaryEntries, diaryEntries.deletedAt);
        await m.addColumn(healthDays, healthDays.hrvStatus);
        await m.addColumn(healthDays, healthDays.fitnessTrend);
        await m.addColumn(healthDays, healthDays.schlafQualitaet);
        await m.addColumn(healthDays, healthDays.schlafStress);
        await m.addColumn(healthDays, healthDays.schlafHf);
        await m.addColumn(healthDays, healthDays.syncStatusJson);
        await m.createTable(exercises);
        await m.createTable(workoutTemplates);
        await m.createTable(templateExercises);
        await m.createTable(mealTemplates);
        await m.createTable(mealTemplateItems);
        await m.createTable(syncTombstones);
      }
      if (from < 4) {
        await gesundheitsDatumNormalisieren();
      }
      if (from < 5) {
        await m.createTable(dayTemplates);
        await m.createTable(dayTemplateItems);
      }
      if (from < 6) {
        await _addColumnWennFehlt(
          m,
          templateExercises,
          templateExercises.blockClientId,
        );
        await _addColumnWennFehlt(
          m,
          templateExercises,
          templateExercises.blockTyp,
        );
        await _addColumnWennFehlt(
          m,
          templateExercises,
          templateExercises.blockPosition,
        );
        await _addColumnWennFehlt(
          m,
          templateExercises,
          templateExercises.gruppeKey,
        );
        await _addColumnWennFehlt(
          m,
          templateExercises,
          templateExercises.satzTyp,
        );
        await _addColumnWennFehlt(
          m,
          templateExercises,
          templateExercises.workSec,
        );
        await _addColumnWennFehlt(
          m,
          templateExercises,
          templateExercises.intervalSec,
        );
        await _addColumnWennFehlt(
          m,
          templateExercises,
          templateExercises.rounds,
        );
        await _addColumnWennFehlt(
          m,
          templateExercises,
          templateExercises.durationMin,
        );
        await _addColumnWennFehlt(
          m,
          templateExercises,
          templateExercises.coachText,
        );
        await _addColumnWennFehlt(
          m,
          workoutSessions,
          workoutSessions.strukturJson,
        );
        await _addColumnWennFehlt(m, sessionSets, sessionSets.blockClientId);
        await _addColumnWennFehlt(m, sessionSets, sessionSets.blockTyp);
        await _addColumnWennFehlt(m, sessionSets, sessionSets.runde);
        await _addColumnWennFehlt(m, sessionSets, sessionSets.gruppeKey);
        await _addColumnWennFehlt(m, sessionSets, sessionSets.satzTyp);
        await _addColumnWennFehlt(m, sessionSets, sessionSets.completedAt);
        await _addColumnWennFehlt(
          m,
          cardioActivities,
          cardioActivities.routeClientId,
        );
        await _addColumnWennFehlt(
          m,
          cardioActivities,
          cardioActivities.garminActivityId,
        );
        await _addColumnWennFehlt(m, mealTemplates, mealTemplates.portionen);
        await _addColumnWennFehlt(m, mealTemplates, mealTemplates.anleitung);
        await _addColumnWennFehlt(m, mealTemplates, mealTemplates.quelle);
        await _addColumnWennFehlt(m, mealTemplates, mealTemplates.kiKonfidenz);
        await _addColumnWennFehlt(m, mealTemplates, mealTemplates.kiHinweis);
        await _addColumnWennFehlt(m, diaryEntries, diaryEntries.rezeptClientId);
        await _addColumnWennFehlt(m, diaryEntries, diaryEntries.quelle);
        await _addColumnWennFehlt(m, diaryEntries, diaryEntries.kiKonfidenz);
        await _addColumnWennFehlt(m, diaryEntries, diaryEntries.kiHinweis);
        await _addColumnWennFehlt(
          m,
          mealTemplateItems,
          mealTemplateItems.quelle,
        );
        await _addColumnWennFehlt(
          m,
          mealTemplateItems,
          mealTemplateItems.kiKonfidenz,
        );
        await _addColumnWennFehlt(
          m,
          mealTemplateItems,
          mealTemplateItems.kiHinweis,
        );
        await m.createTable(cardioPlans);
        await m.createTable(cardioRoutes);
        await m.createTable(readinessChecks);
      }
      if (from < 7) {
        // F10: Nur Indizes anlegen, keine Datenänderung. Läuft bewusst
        // zuletzt, damit die Spalten aus den älteren Schritten
        // (u. a. workout_sessions.deleted_at ab Schema 2) existieren.
        await _leistungsIndizesAnlegen();
      }
      if (from < 8) {
        // F8a (Paket 2.4): GPS-Draft-Tabelle, rein additiv.
        await m.createTable(trackingDrafts);
      }
      if (from < 9) {
        // Hybrid 2.4: Körperfett-Spalte in koerper_logs, rein additiv.
        // Guard über sqlite_master: Altbestände ohne koerper_logs
        // (z. B. alte Test-Fixtures) dürfen die Migration nicht kippen.
        final tabellen = await customSelect(
          "SELECT name FROM sqlite_master WHERE type = 'table' "
          "AND name = 'koerper_logs'",
        ).get();
        if (tabellen.isNotEmpty) {
          await _addColumnWennFehlt(
            m,
            koerperLogs,
            koerperLogs.koerperFettProzent,
          );
        }
      }
    },
    beforeOpen: (details) async => customStatement('PRAGMA foreign_keys = ON'),
  );

  Future<void> _addColumnWennFehlt(
    Migrator m,
    TableInfo table,
    GeneratedColumn column,
  ) async {
    final spalten = await m.database
        .customSelect('PRAGMA table_info(${table.aliasedName})')
        .get();
    if (spalten.any((zeile) => zeile.data['name'] == column.$name)) return;
    await m.addColumn(table, column);
  }

  Future<void> gesundheitsDatumNormalisieren() async {
    final roh = await customSelect(
      'SELECT * FROM health_days WHERE length(tag_ymd) > 10',
      readsFrom: {healthDays},
    ).get();
    final gruppen = <String, List<HealthDay>>{};
    for (final zeile in roh) {
      final tag = healthDays.map(zeile.data);
      final datum = datumKurz(tag.tagYmd);
      if (datum == null || datum == tag.tagYmd) continue;
      gruppen.putIfAbsent(datum, () => []).add(tag);
    }
    for (final eintrag in gruppen.entries) {
      final datum = eintrag.key;
      final vorhanden = await (select(
        healthDays,
      )..where((t) => t.tagYmd.equals(datum))).get();
      final alteSchluessel = eintrag.value.map((tag) => tag.tagYmd).toSet();
      final alle = [...vorhanden, ...eintrag.value];
      await (delete(healthDays)..where(
            (t) => t.tagYmd.equals(datum) | t.tagYmd.isIn(alteSchluessel),
          ))
          .go();
      await into(healthDays).insert(_vereinigeGesundheitstage(alle, datum));
    }
  }

  HealthDaysCompanion _vereinigeGesundheitstage(
    List<HealthDay> tage,
    String datum, {
    bool reihungBeibehalten = false,
  }) {
    if (!reihungBeibehalten) {
      tage.sort((a, b) => a.aktualisiert.compareTo(b.aktualisiert));
    }
    final letzterStand = tage
        .map((tag) => tag.aktualisiert)
        .reduce((a, b) => a.isAfter(b) ? a : b);
    T? wert<T>(T? Function(HealthDay tag) auswahl) {
      for (final tag in tage.reversed) {
        final gefundenerWert = auswahl(tag);
        if (gefundenerWert != null) return gefundenerWert;
      }
      return null;
    }

    return HealthDaysCompanion.insert(
      tagYmd: datum,
      datenBis: Value(wert((tag) => tag.datenBis)),
      schritte: Value(wert((tag) => tag.schritte)),
      distanzM: Value(wert((tag) => tag.distanzM)),
      etagen: Value(wert((tag) => tag.etagen)),
      kcalAktiv: Value(wert((tag) => tag.kcalAktiv)),
      kcalGesamt: Value(wert((tag) => tag.kcalGesamt)),
      kcalRuhe: Value(wert((tag) => tag.kcalRuhe)),
      hfRuhe: Value(wert((tag) => tag.hfRuhe)),
      hfMin: Value(wert((tag) => tag.hfMin)),
      hfMax: Value(wert((tag) => tag.hfMax)),
      stressAvg: Value(wert((tag) => tag.stressAvg)),
      stressMax: Value(wert((tag) => tag.stressMax)),
      bbMax: Value(wert((tag) => tag.bbMax)),
      bbMin: Value(wert((tag) => tag.bbMin)),
      spo2: Value(wert((tag) => tag.spo2)),
      atem: Value(wert((tag) => tag.atem)),
      hrv: Value(wert((tag) => tag.hrv)),
      hrvStatus: Value(wert((tag) => tag.hrvStatus)),
      vo2max: Value(wert((tag) => tag.vo2max)),
      fitnessAlter: Value(wert((tag) => tag.fitnessAlter)),
      readiness: Value(wert((tag) => tag.readiness)),
      readinessLevel: Value(wert((tag) => tag.readinessLevel)),
      trainingsStatus: Value(wert((tag) => tag.trainingsStatus)),
      fitnessTrend: Value(wert((tag) => tag.fitnessTrend)),
      schlafDauerS: Value(wert((tag) => tag.schlafDauerS)),
      schlafScore: Value(wert((tag) => tag.schlafScore)),
      schlafQualitaet: Value(wert((tag) => tag.schlafQualitaet)),
      tiefS: Value(wert((tag) => tag.tiefS)),
      leichtS: Value(wert((tag) => tag.leichtS)),
      remS: Value(wert((tag) => tag.remS)),
      wachS: Value(wert((tag) => tag.wachS)),
      schlafStress: Value(wert((tag) => tag.schlafStress)),
      schlafHf: Value(wert((tag) => tag.schlafHf)),
      spo2Nacht: Value(wert((tag) => tag.spo2Nacht)),
      atemNacht: Value(wert((tag) => tag.atemNacht)),
      syncStatusJson: Value(wert((tag) => tag.syncStatusJson)),
      aktualisiert: letzterStand,
    );
  }

  /// Feldname → Wert eines Bestandstags (alle Matrix-Felder).
  Map<String, Object?> _healthDayWerteMap(HealthDay tag) => {
    'datenBis': tag.datenBis,
    'schritte': tag.schritte,
    'distanzM': tag.distanzM,
    'etagen': tag.etagen,
    'kcalAktiv': tag.kcalAktiv,
    'kcalGesamt': tag.kcalGesamt,
    'kcalRuhe': tag.kcalRuhe,
    'hfRuhe': tag.hfRuhe,
    'hfMin': tag.hfMin,
    'hfMax': tag.hfMax,
    'stressAvg': tag.stressAvg,
    'stressMax': tag.stressMax,
    'bbMax': tag.bbMax,
    'bbMin': tag.bbMin,
    'spo2': tag.spo2,
    'atem': tag.atem,
    'hrv': tag.hrv,
    'hrvStatus': tag.hrvStatus,
    'vo2max': tag.vo2max,
    'fitnessAlter': tag.fitnessAlter,
    'readiness': tag.readiness,
    'readinessLevel': tag.readinessLevel,
    'trainingsStatus': tag.trainingsStatus,
    'fitnessTrend': tag.fitnessTrend,
    'schlafDauerS': tag.schlafDauerS,
    'schlafScore': tag.schlafScore,
    'schlafQualitaet': tag.schlafQualitaet,
    'tiefS': tag.tiefS,
    'leichtS': tag.leichtS,
    'remS': tag.remS,
    'wachS': tag.wachS,
    'schlafStress': tag.schlafStress,
    'schlafHf': tag.schlafHf,
    'spo2Nacht': tag.spo2Nacht,
    'atemNacht': tag.atemNacht,
  };

  HealthDaysCompanion _healthDayCompanionAusMap(
    String datum,
    Map<String, Object?> werte, {
    required String? syncStatusJson,
    required DateTime aktualisiert,
  }) => HealthDaysCompanion.insert(
    tagYmd: datum,
    datenBis: Value(werte['datenBis'] as String?),
    schritte: Value(werte['schritte'] as int?),
    distanzM: Value(werte['distanzM'] as int?),
    etagen: Value(werte['etagen'] as int?),
    kcalAktiv: Value(werte['kcalAktiv'] as int?),
    kcalGesamt: Value(werte['kcalGesamt'] as int?),
    kcalRuhe: Value(werte['kcalRuhe'] as int?),
    hfRuhe: Value(werte['hfRuhe'] as int?),
    hfMin: Value(werte['hfMin'] as int?),
    hfMax: Value(werte['hfMax'] as int?),
    stressAvg: Value(werte['stressAvg'] as int?),
    stressMax: Value(werte['stressMax'] as int?),
    bbMax: Value(werte['bbMax'] as int?),
    bbMin: Value(werte['bbMin'] as int?),
    spo2: Value(werte['spo2'] as double?),
    atem: Value(werte['atem'] as double?),
    hrv: Value(werte['hrv'] as double?),
    hrvStatus: Value(werte['hrvStatus'] as String?),
    vo2max: Value(werte['vo2max'] as double?),
    fitnessAlter: Value(werte['fitnessAlter'] as int?),
    readiness: Value(werte['readiness'] as int?),
    readinessLevel: Value(werte['readinessLevel'] as String?),
    trainingsStatus: Value(werte['trainingsStatus'] as String?),
    fitnessTrend: Value(werte['fitnessTrend'] as double?),
    schlafDauerS: Value(werte['schlafDauerS'] as int?),
    schlafScore: Value(werte['schlafScore'] as int?),
    schlafQualitaet: Value(werte['schlafQualitaet'] as String?),
    tiefS: Value(werte['tiefS'] as int?),
    leichtS: Value(werte['leichtS'] as int?),
    remS: Value(werte['remS'] as int?),
    wachS: Value(werte['wachS'] as int?),
    schlafStress: Value(werte['schlafStress'] as double?),
    schlafHf: Value(werte['schlafHf'] as double?),
    spo2Nacht: Value(werte['spo2Nacht'] as double?),
    atemNacht: Value(werte['atemNacht'] as double?),
    syncStatusJson: Value(syncStatusJson),
    aktualisiert: aktualisiert,
  );

  Future<void> gesundheitTagSpeichern(
    HealthDaysCompanion eintrag, {
    String? quelle,
    Map<String, dynamic>? syncStatusZusatz,
  }) async {
    final datum = datumKurz(eintrag.tagYmd.value);
    if (datum == null) {
      throw FormatException(
        'Ungültiges Gesundheitsdatum',
        eintrag.tagYmd.value,
      );
    }
    final normalisiert = eintrag.copyWith(tagYmd: Value(datum));
    await transaction(() async {
      final vorher = await (select(
        healthDays,
      )..where((t) => t.tagYmd.equals(datum))).getSingleOrNull();
      await into(healthDays).insertOnConflictUpdate(normalisiert);
      if (quelle == null) {
        if (vorher == null) return;
        final nachher = await (select(
          healthDays,
        )..where((t) => t.tagYmd.equals(datum))).getSingle();
        final vereinigt = _vereinigeGesundheitstage(
          [vorher, nachher],
          datum,
          reihungBeibehalten: true,
        );
        await (update(
          healthDays,
        )..where((t) => t.tagYmd.equals(datum))).write(vereinigt);
        return;
      }
      final nachher = await (select(
        healthDays,
      )..where((t) => t.tagYmd.equals(datum))).getSingle();
      final bestandMap = vorher == null
          ? <String, Object?>{}
          : _healthDayWerteMap(vorher);
      final ergebnis = gesundheitAufloesen(
        bestand: bestandMap,
        bestandsQuellen: quellenAusJson(vorher?.syncStatusJson),
        quelle: quelle,
        eingehend: _healthDayWerteMap(nachher),
      );
      // Ziel-Bestand = Bestand, überlagert mit den Zielwerten.
      final zielMap = <String, Object?>{...bestandMap, ...ergebnis.zielWerte};
      // Alt-Schlüssel und zusätzliche Statusangaben bleiben erhalten.
      var status = <String, dynamic>{};
      final altJson = vorher?.syncStatusJson;
      if (altJson != null && altJson.trim().isNotEmpty) {
        try {
          final decoded = jsonDecode(altJson);
          if (decoded is Map<String, dynamic>) status = decoded;
        } catch (_) {
          status = <String, dynamic>{};
        }
      }
      if (syncStatusZusatz != null) status.addAll(syncStatusZusatz);
      status['quellen'] = ergebnis.quellen;
      final vereinigt = _healthDayCompanionAusMap(
        datum,
        zielMap,
        syncStatusJson: jsonEncode(status),
        aktualisiert: nachher.aktualisiert,
      );
      await (update(
        healthDays,
      )..where((t) => t.tagYmd.equals(datum))).write(vereinigt);
    });
  }

  Future<void> koerperSpeichern(KoerperLogsCompanion eintrag) =>
      into(koerperLogs).insertOnConflictUpdate(eintrag);

  Future<List<HealthDay>> gesundheitReihe(int tage) {
    final von = clock.now().subtract(Duration(days: tage));
    final query = select(healthDays)
      ..where((t) => t.tagYmd.isBiggerOrEqualValue(ymdString(von)))
      ..orderBy([(t) => OrderingTerm.asc(t.tagYmd)]);
    return query.get();
  }

  Future<List<Food>> lebensmittelSuchen(String begriff) {
    final query = select(foods)..where((t) => t.deletedAt.isNull());
    final suchbegriff = begriff.trim();
    if (suchbegriff.isEmpty) {
      query.orderBy([(t) => OrderingTerm.desc(t.updatedAt)]);
    } else {
      query
        ..where(
          (t) => t.name.contains(suchbegriff) | t.barcode.equals(suchbegriff),
        )
        ..orderBy([(t) => OrderingTerm.asc(t.name)]);
    }
    query.limit(50);
    return query.get();
  }

  Future<void> lebensmittelSpeichern({
    required String name,
    String? marke,
    String? barcode,
    required double kcal100,
    double? eiweiss100,
    double? kohlen100,
    double? fett100,
    double? ballaststoffe100,
    double? zucker100,
    double? salz100,
    double? portionG,
    String? portionLabel,
    String quelle = 'manuell',
  }) async {
    final vorhanden =
        await (select(foods)
              ..where((t) => t.name.equals(name) & t.deletedAt.isNull()))
            .getSingleOrNull();
    final eintrag = FoodsCompanion.insert(
      name: name,
      marke: Value(marke),
      barcode: Value(barcode),
      kcal100: kcal100,
      eiweiss100: Value(eiweiss100),
      kohlen100: Value(kohlen100),
      fett100: Value(fett100),
      ballaststoffe100: Value(ballaststoffe100),
      zucker100: Value(zucker100),
      salz100: Value(salz100),
      portionG: Value(portionG),
      portionLabel: Value(portionLabel),
      quelle: Value(quelle),
      updatedAt: clock.now(),
    );
    if (vorhanden == null) {
      await into(foods).insert(eintrag);
    } else {
      await (update(
        foods,
      )..where((t) => t.id.equals(vorhanden.id))).write(eintrag);
    }
  }

  Future<void> standardbibliothekSeed() async {
    final vorhanden = await select(exercises).get();
    final namen = vorhanden.map((e) => e.name).toSet();
    for (final u in standardUebungen) {
      if (namen.contains(u.name)) continue;
      await into(exercises).insert(
        ExercisesCompanion.insert(
          name: u.name,
          muscleGroup: u.muskelgruppe,
          equipment: u.equipment,
          instructions: Value(u.hinweis),
          alternativesJson: Value(jsonEncode(u.alternativen)),
          isCustom: const Value(false),
        ),
      );
    }
  }

  Future<void> tombstone(String entityType, String entityId) async {
    await into(syncTombstones).insertOnConflictUpdate(
      SyncTombstonesCompanion.insert(
        entityType: entityType,
        entityId: entityId,
        deletedAt: clock.now(),
        synced: const Value(false),
      ),
    );
  }

  /// Entfernt einen Tombstone wieder (Undo eines Soft-Delete, F15). Die
  /// zugehörige Zeile stellt der Aufrufer selbst wieder her
  /// (deletedAt=null, updatedAt=jetzt, synced=false).
  Future<void> tombstoneEntfernen(String entityType, String entityId) async {
    await (delete(syncTombstones)..where(
          (t) => t.entityType.equals(entityType) & t.entityId.equals(entityId),
        ))
        .go();
  }

  static String ymdString(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}
