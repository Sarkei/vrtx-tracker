import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vrtx_tracker/data/db.dart';

class _AltSchemaUser extends QueryExecutorUser {
  final List<String> tabellen;
  final int version;
  _AltSchemaUser(this.tabellen, [this.version = 1]);

  @override
  int get schemaVersion => version;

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
    expect(version.data.values.first, 9);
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
    expect(version.data.values.first, 9);
  });

  test(
    'Schema-5-Bestand erhält bei Migration auf 9 alle neuen Defaults',
    () async {
      final verzeichnis = await Directory.systemTemp.createTemp(
        'vrtx-schema-5-migration-',
      );
      addTearDown(() => verzeichnis.delete(recursive: true));
      final datei = File('${verzeichnis.path}/vrtx-schema-5.sqlite');
      const altTabellen = [
        '''CREATE TABLE workout_plans (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        notizen TEXT,
        created_at INTEGER NOT NULL DEFAULT 0
      )''',
        '''CREATE TABLE workout_templates (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        client_id TEXT NOT NULL,
        name TEXT NOT NULL,
        description TEXT,
        focus TEXT,
        estimated_minutes INTEGER NOT NULL DEFAULT 45,
        created_at INTEGER NOT NULL DEFAULT 0,
        updated_at INTEGER NOT NULL DEFAULT 0,
        deleted_at INTEGER,
        synced INTEGER NOT NULL DEFAULT 0
      )''',
        '''CREATE TABLE template_exercises (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        template_id INTEGER NOT NULL,
        exercise_id INTEGER,
        name TEXT NOT NULL,
        muscle_group TEXT,
        sort_index INTEGER NOT NULL,
        target_sets INTEGER NOT NULL DEFAULT 3,
        reps_min INTEGER NOT NULL DEFAULT 8,
        reps_max INTEGER NOT NULL DEFAULT 12,
        weight_kg REAL,
        rpe REAL,
        rest_sec INTEGER NOT NULL DEFAULT 90,
        notes TEXT
      )''',
        '''CREATE TABLE workout_sessions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        client_id TEXT NOT NULL,
        name TEXT NOT NULL,
        plan_id INTEGER,
        plan_day_id INTEGER,
        template_id INTEGER,
        plan_tag TEXT,
        started_at INTEGER NOT NULL,
        ended_at INTEGER,
        notes TEXT,
        feedback_json TEXT,
        updated_at INTEGER,
        deleted_at INTEGER,
        synced INTEGER NOT NULL DEFAULT 0
      )''',
        '''CREATE TABLE session_sets (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        client_id TEXT,
        session_id INTEGER NOT NULL,
        template_exercise_id INTEGER,
        exercise TEXT NOT NULL,
        set_nr INTEGER NOT NULL,
        reps INTEGER,
        weight_kg REAL,
        rpe REAL,
        duration_s INTEGER,
        rest_sec INTEGER NOT NULL DEFAULT 90,
        notes TEXT,
        done INTEGER NOT NULL DEFAULT 0,
        updated_at INTEGER
      )''',
        '''CREATE TABLE cardio_activities (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        client_id TEXT NOT NULL,
        typ TEXT NOT NULL,
        started_at INTEGER NOT NULL,
        dauer_s INTEGER NOT NULL,
        distanz_m REAL NOT NULL,
        kcal INTEGER,
        hf_avg INTEGER,
        hf_max INTEGER,
        notizen TEXT,
        track_json TEXT,
        updated_at INTEGER,
        deleted_at INTEGER,
        synced INTEGER NOT NULL DEFAULT 0
      )''',
        '''CREATE TABLE meal_templates (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        client_id TEXT NOT NULL,
        name TEXT NOT NULL,
        mahlzeit TEXT NOT NULL,
        created_at INTEGER NOT NULL DEFAULT 0,
        updated_at INTEGER NOT NULL DEFAULT 0,
        deleted_at INTEGER,
        synced INTEGER NOT NULL DEFAULT 0
      )''',
        '''CREATE TABLE diary_entries (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        client_id TEXT NOT NULL,
        food_id INTEGER,
        tag_ymd TEXT NOT NULL,
        mahlzeit TEXT NOT NULL,
        name TEXT NOT NULL,
        gramm REAL,
        portion_amount REAL,
        portion_unit TEXT,
        kcal REAL NOT NULL,
        eiweiss REAL,
        kohlenhydrate REAL,
        fett REAL,
        ballaststoffe REAL,
        zucker REAL,
        salz REAL,
        updated_at INTEGER,
        deleted_at INTEGER,
        synced INTEGER NOT NULL DEFAULT 0
      )''',
        '''CREATE TABLE meal_template_items (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        template_id INTEGER NOT NULL,
        food_id INTEGER,
        name TEXT NOT NULL,
        gramm REAL,
        portion_amount REAL,
        portion_unit TEXT,
        kcal REAL NOT NULL,
        eiweiss REAL,
        kohlenhydrate REAL,
        fett REAL,
        ballaststoffe REAL,
        zucker REAL,
        salz REAL,
        sort_index INTEGER NOT NULL DEFAULT 0
      )''',
      ];
      final altExecutor = NativeDatabase(datei);
      await altExecutor.ensureOpen(_AltSchemaUser(altTabellen, 5));
      await altExecutor.runCustom(
        "INSERT INTO workout_templates (client_id, name) VALUES ('template-alt', 'Altvorlage')",
      );
      await altExecutor.runCustom(
        "INSERT INTO template_exercises (template_id, name, sort_index) VALUES (1, 'Alte Übung', 0)",
      );
      await altExecutor.runCustom(
        "INSERT INTO workout_sessions (client_id, name, started_at) VALUES ('session-alt', 'Alte Session', 1767225600)",
      );
      await altExecutor.runCustom(
        "INSERT INTO session_sets (session_id, exercise, set_nr) VALUES (1, 'Alte Übung', 1)",
      );
      await altExecutor.runCustom(
        "INSERT INTO cardio_activities (client_id, typ, started_at, dauer_s, distanz_m) VALUES ('cardio-alt', 'laufen', 1767225600, 600, 1000)",
      );
      await altExecutor.runCustom(
        "INSERT INTO meal_templates (client_id, name, mahlzeit) VALUES ('meal-alt', 'Altmahlzeit', 'mittag')",
      );
      await altExecutor.runCustom(
        "INSERT INTO diary_entries (client_id, tag_ymd, mahlzeit, name, kcal) VALUES ('diary-alt', '2026-12-30', 'abend', 'Alter Tagebucheintrag', 222)",
      );
      await altExecutor.runCustom(
        "INSERT INTO meal_template_items (template_id, name, kcal) VALUES (1, 'Alte Zutat', 111)",
      );
      await altExecutor.close();

      final db = AppDb(
        DatabaseConnection(
          NativeDatabase(datei),
          closeStreamsSynchronously: true,
        ),
      );
      addTearDown(db.close);
      final uebung = await db.select(db.templateExercises).getSingle();
      expect(uebung.name, 'Alte Übung');
      expect(uebung.blockTyp, 'single');
      expect(uebung.satzTyp, 'normal');
      expect(uebung.blockPosition, 0);
      final session = await db.select(db.workoutSessions).getSingle();
      expect(session.name, 'Alte Session');
      expect(session.strukturJson, equals(null));
      final satz = await db.select(db.sessionSets).getSingle();
      expect(satz.exercise, 'Alte Übung');
      expect(satz.blockTyp, 'single');
      expect(satz.satzTyp, 'normal');
      final cardio = await db.select(db.cardioActivities).getSingle();
      expect(cardio.distanzM, 1000);
      expect(cardio.routeClientId, equals(null));
      expect(cardio.garminActivityId, equals(null));
      final mahlzeit = await db.select(db.mealTemplates).getSingle();
      expect(mahlzeit.name, 'Altmahlzeit');
      expect(mahlzeit.portionen, 1);
      expect(mahlzeit.quelle, 'manuell');
      final diary = await db.select(db.diaryEntries).getSingle();
      expect(diary.name, 'Alter Tagebucheintrag');
      expect(diary.kcal, 222);
      expect(diary.rezeptClientId, equals(null));
      expect(diary.quelle, 'manuell');
      expect(diary.kiKonfidenz, equals(null));
      expect(diary.kiHinweis, equals(null));
      final item = await db.select(db.mealTemplateItems).getSingle();
      expect(item.name, 'Alte Zutat');
      expect(item.kcal, 111);
      expect(item.quelle, 'manuell');
      expect(item.kiKonfidenz, equals(null));
      expect(item.kiHinweis, equals(null));
      expect(await db.select(db.cardioPlans).get(), isEmpty);
      expect(await db.select(db.cardioRoutes).get(), isEmpty);
      expect(await db.select(db.readinessChecks).get(), isEmpty);
      final version = await db.customSelect('PRAGMA user_version').getSingle();
      expect(version.data.values.first, 9);
    },
  );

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
      expect(version.data.values.first, 9);
    },
  );

  test(
    'Schema-6-Upgrade auf 7 legt nur die F10-Indizes an und erhält Daten',
    () async {
      final verzeichnis = await Directory.systemTemp.createTemp(
        'vrtx-schema-6-migration-',
      );
      addTearDown(() => verzeichnis.delete(recursive: true));
      final datei = File('${verzeichnis.path}/vrtx-schema-6.sqlite');
      var db = AppDb(NativeDatabase(datei));
      final sessionId = await db
          .into(db.workoutSessions)
          .insert(
            WorkoutSessionsCompanion.insert(
              clientId: 'session-alt',
              name: 'Alte Session',
              startedAt: DateTime(2026, 12, 28, 10),
            ),
          );
      await db
          .into(db.sessionSets)
          .insert(
            SessionSetsCompanion.insert(
              sessionId: sessionId,
              exercise: 'Kniebeuge',
              setNr: 1,
              done: const Value(true),
            ),
          );
      // Schema-6-Zustand simulieren: Indizes entfernen, Version zurücksetzen.
      await db.customStatement('DROP INDEX idx_session_sets_session_done');
      await db.customStatement(
        'DROP INDEX idx_workout_sessions_deleted_started',
      );
      await db.customStatement('PRAGMA user_version = 6');
      await db.close();

      db = AppDb(
        DatabaseConnection(
          NativeDatabase(datei),
          closeStreamsSynchronously: true,
        ),
      );
      addTearDown(db.close);

      final session = await db.select(db.workoutSessions).getSingle();
      expect(session.clientId, 'session-alt');
      expect(session.name, 'Alte Session');
      final satz = await db.select(db.sessionSets).getSingle();
      expect(satz.exercise, 'Kniebeuge');
      expect(satz.done, isTrue);
      final indizes = await db
          .customSelect(
            "SELECT name FROM sqlite_master WHERE type = 'index' "
            "AND name IN ('idx_session_sets_session_done', "
            "'idx_workout_sessions_deleted_started')",
          )
          .get();
      expect(indizes.map((zeile) => zeile.data['name']).toSet(), {
        'idx_session_sets_session_done',
        'idx_workout_sessions_deleted_started',
      });
      final version = await db.customSelect('PRAGMA user_version').getSingle();
      expect(version.data.values.first, 9);
    },
  );

  test(
    'Schema-7-Upgrade auf 8 legt die Tracking-Draft-Tabelle additiv an',
    () async {
      final verzeichnis = await Directory.systemTemp.createTemp(
        'vrtx-schema-7-migration-',
      );
      addTearDown(() => verzeichnis.delete(recursive: true));
      final datei = File('${verzeichnis.path}/vrtx-schema-7.sqlite');
      var db = AppDb(NativeDatabase(datei));
      await db
          .into(db.workoutSessions)
          .insert(
            WorkoutSessionsCompanion.insert(
              clientId: 'session-alt',
              name: 'Alte Session',
              startedAt: DateTime(2026, 12, 28, 10),
            ),
          );
      // Schema-7-Zustand simulieren: Draft-Tabelle entfernen, Version
      // zurücksetzen.
      await db.customStatement('DROP TABLE tracking_drafts');
      await db.customStatement('PRAGMA user_version = 7');
      await db.close();

      db = AppDb(
        DatabaseConnection(
          NativeDatabase(datei),
          closeStreamsSynchronously: true,
        ),
      );
      addTearDown(db.close);

      final session = await db.select(db.workoutSessions).getSingle();
      expect(session.clientId, 'session-alt');
      expect(await db.select(db.trackingDrafts).get(), isEmpty);
      final version = await db.customSelect('PRAGMA user_version').getSingle();
      expect(version.data.values.first, 9);
    },
  );

  test(
    'Schema-8-Upgrade auf 9 ergänzt Körperfett additiv und erhält Daten',
    () async {
      final verzeichnis = await Directory.systemTemp.createTemp(
        'vrtx-schema-8-migration-',
      );
      addTearDown(() => verzeichnis.delete(recursive: true));
      final datei = File('${verzeichnis.path}/vrtx-schema-8.sqlite');
      const altTabellen = [
        '''CREATE TABLE workout_plans (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        notizen TEXT
      )''',
        '''CREATE TABLE koerper_logs (
        tag_ymd TEXT NOT NULL PRIMARY KEY,
        gewicht_kg REAL,
        wasser_ml INTEGER,
        updated_at INTEGER NOT NULL
      )''',
      ];
      final altExecutor = NativeDatabase(datei);
      await altExecutor.ensureOpen(_AltSchemaUser(altTabellen, 8));
      await altExecutor.runCustom(
        "INSERT INTO koerper_logs (tag_ymd, gewicht_kg, wasser_ml, updated_at) VALUES ('2027-01-02', 82.5, 1500, 1767225600)",
      );
      await altExecutor.close();

      final db = AppDb(
        DatabaseConnection(
          NativeDatabase(datei),
          closeStreamsSynchronously: true,
        ),
      );
      addTearDown(db.close);

      final eintrag = await db.select(db.koerperLogs).getSingle();
      expect(eintrag.tagYmd, '2027-01-02');
      expect(eintrag.gewichtKg, 82.5);
      expect(eintrag.wasserMl, 1500);
      expect(eintrag.koerperFettProzent, equals(null));

      await (db.update(db.koerperLogs)
            ..where((t) => t.tagYmd.equals('2027-01-02')))
          .write(const KoerperLogsCompanion(koerperFettProzent: Value(19.5)));
      final aktualisiert = await db.select(db.koerperLogs).getSingle();
      expect(aktualisiert.gewichtKg, 82.5);
      expect(aktualisiert.koerperFettProzent, 19.5);
      final version = await db.customSelect('PRAGMA user_version').getSingle();
      expect(version.data.values.first, 9);
    },
  );
}
