import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vrtx_tracker/data/db.dart';

class _AltSchemaUser extends QueryExecutorUser {
  final List<String> tabellen;
  _AltSchemaUser(this.tabellen);

  @override
  int get schemaVersion => 1;

  @override
  Future<void> beforeOpen(
    QueryExecutor executor,
    OpeningDetails details,
  ) async {
    await executor.ensureOpen(this);
    for (final sql in tabellen) {
      await executor.runCustom(sql);
    }
    await executor.runCustom(
      "INSERT INTO workout_plans (name, notizen) VALUES ('Altplan', 'Bleibt erhalten')",
    );
  }
}

void main() {
  test('Version-1-Bestand bleibt erhalten und alle Version-2-Tabellen werden angelegt', () async {
    const altTabellen = [
      '''CREATE TABLE workout_plans (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        notizen TEXT,
        created_at INTEGER NOT NULL DEFAULT (CAST(strftime('%s', CURRENT_TIMESTAMP) AS DATETIME))
      )''',
      '''CREATE TABLE plan_days (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        plan_id INTEGER NOT NULL REFERENCES workout_plans(id),
        weekday INTEGER NOT NULL,
        label TEXT
      )''',
      '''CREATE TABLE plan_exercises (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        day_id INTEGER NOT NULL REFERENCES plan_days(id),
        name TEXT NOT NULL,
        sort_index INTEGER NOT NULL,
        sets INTEGER NOT NULL DEFAULT 3,
        reps INTEGER NOT NULL DEFAULT 10,
        weight_kg REAL,
        rest_sec INTEGER NOT NULL DEFAULT 90
      )''',
      '''CREATE TABLE workout_sessions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        client_id TEXT NOT NULL,
        name TEXT NOT NULL,
        plan_id INTEGER REFERENCES workout_plans(id),
        plan_tag TEXT,
        started_at INTEGER NOT NULL,
        ended_at INTEGER,
        notes TEXT,
        synced INTEGER NOT NULL DEFAULT 0
      )''',
      '''CREATE TABLE session_sets (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        session_id INTEGER NOT NULL REFERENCES workout_sessions(id),
        exercise TEXT NOT NULL,
        set_nr INTEGER NOT NULL,
        reps INTEGER,
        weight_kg REAL,
        rpe REAL,
        done INTEGER NOT NULL DEFAULT 0
      )''',
      '''CREATE TABLE cardio_activities (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        client_id TEXT NOT NULL,
        typ TEXT NOT NULL,
        started_at INTEGER NOT NULL,
        dauer_s INTEGER NOT NULL,
        distanz_m REAL NOT NULL,
        kcal INTEGER,
        notizen TEXT,
        track_json TEXT,
        synced INTEGER NOT NULL DEFAULT 0
      )''',
      '''CREATE TABLE foods (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        marke TEXT,
        barcode TEXT,
        kcal100 REAL NOT NULL,
        eiweiss100 REAL,
        kohlen100 REAL,
        fett100 REAL,
        portion_g REAL,
        quelle TEXT NOT NULL DEFAULT 'manuell',
        updated_at INTEGER NOT NULL
      )''',
      '''CREATE TABLE diary_entries (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        client_id TEXT NOT NULL,
        tag_ymd TEXT NOT NULL,
        mahlzeit TEXT NOT NULL,
        name TEXT NOT NULL,
        gramm REAL,
        kcal REAL NOT NULL,
        eiweiss REAL,
        kohlenhydrate REAL,
        fett REAL,
        synced INTEGER NOT NULL DEFAULT 0
      )''',
      '''CREATE TABLE health_days (
        tag_ymd TEXT NOT NULL PRIMARY KEY,
        daten_bis TEXT,
        schritte INTEGER,
        distanz_m INTEGER,
        etagen INTEGER,
        kcal_aktiv INTEGER,
        kcal_gesamt INTEGER,
        kcal_ruhe INTEGER,
        hf_ruhe INTEGER,
        hf_min INTEGER,
        hf_max INTEGER,
        stress_avg INTEGER,
        stress_max INTEGER,
        bb_max INTEGER,
        bb_min INTEGER,
        spo2 REAL,
        atem REAL,
        hrv REAL,
        vo2max REAL,
        fitness_alter INTEGER,
        readiness INTEGER,
        readiness_level TEXT,
        trainings_status TEXT,
        schlaf_dauer_s INTEGER,
        schlaf_score INTEGER,
        tief_s INTEGER,
        leicht_s INTEGER,
        rem_s INTEGER,
        wach_s INTEGER,
        spo2_nacht REAL,
        atem_nacht REAL,
        aktualisiert INTEGER NOT NULL
      )''',
      '''CREATE TABLE koerper_logs (
        tag_ymd TEXT NOT NULL PRIMARY KEY,
        gewicht_kg REAL,
        wasser_ml INTEGER,
        updated_at INTEGER NOT NULL
      )''',
    ];
    final verzeichnis = await Directory.systemTemp.createTemp(
      'vrtx-migration-test-',
    );
    addTearDown(() => verzeichnis.delete(recursive: true));
    final datei = File('${verzeichnis.path}/vrtx-alt.sqlite');
    final altExecutor = NativeDatabase(datei);
    await altExecutor.ensureOpen(_AltSchemaUser(altTabellen));
    await altExecutor.close();

    final db = AppDb(
      DatabaseConnection(
        NativeDatabase(datei),
        closeStreamsSynchronously: true,
      ),
    );
    addTearDown(db.close);
    final plan = await db.select(db.workoutPlans).getSingle();
    expect(plan.name, 'Altplan');
    expect(plan.notizen, 'Bleibt erhalten');

    await db
        .into(db.exercises)
        .insert(
          ExercisesCompanion.insert(
            name: 'Kniebeuge',
            muscleGroup: 'Beine',
            equipment: 'Langhantel',
          ),
        );
    final templateId = await db
        .into(db.workoutTemplates)
        .insert(
          WorkoutTemplatesCompanion.insert(
            clientId: 'template-alt',
            name: 'Ganzkörper',
          ),
        );
    await db
        .into(db.templateExercises)
        .insert(
          TemplateExercisesCompanion.insert(
            templateId: templateId,
            name: 'Kniebeuge',
            sortIndex: 0,
          ),
        );
    final mealTemplateId = await db
        .into(db.mealTemplates)
        .insert(
          MealTemplatesCompanion.insert(
            clientId: 'meal-alt',
            name: 'Frühstück',
            mahlzeit: 'fruehstueck',
          ),
        );
    await db
        .into(db.mealTemplateItems)
        .insert(
          MealTemplateItemsCompanion.insert(
            templateId: mealTemplateId,
            name: 'Haferflocken',
            kcal: 300,
          ),
        );
    await db.tombstone('diary', 'entry-alt');

    expect(await db.select(db.exercises).get(), hasLength(1));
    expect(await db.select(db.templateExercises).get(), hasLength(1));
    expect(await db.select(db.mealTemplateItems).get(), hasLength(1));
    expect(await db.select(db.syncTombstones).get(), hasLength(1));
    expect((await db.select(db.workoutPlans).getSingle()).name, 'Altplan');

    expect(await db.select(db.supplements).get(), hasLength(0));
    expect(await db.select(db.koerperUmfange).get(), hasLength(0));
    expect(await db.select(db.verletzungen).get(), hasLength(0));

    final version = await db.customSelect('PRAGMA user_version').getSingle();
    expect(version.data.values.first, 5);
  });

  test('Schema-4-Migration ergaenzt Tagesvorlagen additiv und erhaelt Bestandsdaten', () async {
    final verzeichnis = await Directory.systemTemp.createTemp(
      'vrtx-tagesvorlagen-migration-',
    );
    addTearDown(() => verzeichnis.delete(recursive: true));
    final datei = File('${verzeichnis.path}/vrtx-schema-4.sqlite');
    var db = AppDb(NativeDatabase(datei));
    await db
        .into(db.mealTemplates)
        .insert(
          MealTemplatesCompanion.insert(
            clientId: 'meal-alt',
            name: 'Bestehende Mahlzeit',
            mahlzeit: 'fruehstueck',
          ),
        );
    await db
        .into(db.diaryEntries)
        .insert(
          DiaryEntriesCompanion.insert(
            clientId: 'diary-alt',
            tagYmd: '2026-12-28',
            mahlzeit: 'fruehstueck',
            name: 'Bestehender Eintrag',
            kcal: 321,
          ),
        );
    await db.customStatement('DROP TABLE day_template_items');
    await db.customStatement('DROP TABLE day_templates');
    await db.customStatement('PRAGMA user_version = 4');
    await db.close();

    db = AppDb(
      DatabaseConnection(
        NativeDatabase(datei),
        closeStreamsSynchronously: true,
      ),
    );
    addTearDown(db.close);

    expect(await db.select(db.mealTemplates).get(), hasLength(1));
    expect(await db.select(db.diaryEntries).get(), hasLength(1));
    expect(
      (await db.select(db.mealTemplates).getSingle()).clientId,
      'meal-alt',
    );
    expect((await db.select(db.diaryEntries).getSingle()).kcal, 321);
    expect(await db.select(db.dayTemplates).get(), isEmpty);
    expect(await db.select(db.dayTemplateItems).get(), isEmpty);
    final version = await db.customSelect('PRAGMA user_version').getSingle();
    expect(version.data.values.first, 5);
  });

  test(
    'Schema-3-Migration vereinigt ISO-Datumsschlüssel ohne Datenverlust',
    () async {
      final verzeichnis = await Directory.systemTemp.createTemp(
        'vrtx-datum-migration-',
      );
      addTearDown(() => verzeichnis.delete(recursive: true));
      final datei = File('${verzeichnis.path}/vrtx-datum.sqlite');
      var db = AppDb(NativeDatabase(datei));
      final alt = DateTime.utc(2026, 12, 28, 8);
      final neu = DateTime.utc(2026, 12, 28, 9);
      await db
          .into(db.healthDays)
          .insert(
            HealthDaysCompanion.insert(
              tagYmd: '2026-12-28',
              schritte: const Value(1000),
              aktualisiert: alt,
            ),
          );
      await db
          .into(db.healthDays)
          .insert(
            HealthDaysCompanion.insert(
              tagYmd: '2026-12-28T00:00:00.000Z',
              hfRuhe: const Value(52),
              schlafDauerS: const Value(25200),
              aktualisiert: neu,
            ),
          );
      await db
          .into(db.healthDays)
          .insert(
            HealthDaysCompanion.insert(
              tagYmd: '2026-12-27T00:00:00.000Z',
              schritte: const Value(8000),
              aktualisiert: alt,
            ),
          );
      await db.customStatement('PRAGMA user_version = 3');
      await db.close();

      db = AppDb(
        DatabaseConnection(
          NativeDatabase(datei),
          closeStreamsSynchronously: true,
        ),
      );
      addTearDown(db.close);
      final tage = await (db.select(
        db.healthDays,
      )..orderBy([(t) => OrderingTerm.asc(t.tagYmd)])).get();
      expect(tage.map((tag) => tag.tagYmd), ['2026-12-27', '2026-12-28']);
      expect(tage[0].schritte, 8000);
      expect(tage[1].schritte, 1000);
      expect(tage[1].hfRuhe, 52);
      expect(tage[1].schlafDauerS, 25200);
      expect(
        tage[1].aktualisiert.microsecondsSinceEpoch,
        neu.microsecondsSinceEpoch,
      );
      final version = await db.customSelect('PRAGMA user_version').getSingle();
      expect(version.data.values.first, 5);
    },
  );
}
