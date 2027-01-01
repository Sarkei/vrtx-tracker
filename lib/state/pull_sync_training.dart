/// Trainings-nahe Pull-Gruppen: Sessions, Cardio, Trainingsvorlagen, Cardio-Plaene und -Routen.
///
/// Teil der Pull-Sync-Bibliothek (F9-Schnitt) - die privaten
/// Helfer und der Pull-Kontext stehen in `pull_sync.dart`.
part of 'pull_sync.dart';

/* -------------------------------------------------------------- Sessions */

Future<void> _pullSessions(
  _PullKontext k,
  List<Map<String, dynamic>> zeilen,
) async {
  final db = k.db;
  for (final z in zeilen) {
    final clientId = _t(z['client_id']);
    final name = _t(z['name']);
    final start = pullZeit(z['start_ts']);
    if (clientId == null || name == null || start == null) {
      k.uebersprungen++;
      continue;
    }
    final bestand = await (db.select(
      db.workoutSessions,
    )..where((t) => t.clientId.equals(clientId))).getSingleOrNull();
    final entscheidung = _entscheidung(
      k,
      entityTyp: 'session',
      clientId: clientId,
      zeile: z,
      bestandUpdated: bestand?.updatedAt,
      bestandDeleted: bestand?.deletedAt,
    );
    if (entscheidung != SyncKonfliktErgebnis.speichern) {
      k.uebersprungen++;
      continue;
    }
    final eintrag = WorkoutSessionsCompanion.insert(
      clientId: clientId,
      name: name,
      planTag: Value(_t(z['plan_tag'])),
      startedAt: start,
      endedAt: Value(pullZeit(z['end_ts'])),
      notes: Value(_t(z['notizen'])),
      feedbackJson: Value(_jsonText(z['feedback_json'])),
      strukturJson: Value(_jsonText(z['struktur_json'])),
      updatedAt: Value(pullZeit(z['updated_at']) ?? pullZeit(z['created_at'])),
      deletedAt: Value(pullZeit(z['deleted_at'])),
      synced: const Value(true),
    );
    int id;
    if (bestand == null) {
      id = await db.into(db.workoutSessions).insert(eintrag);
    } else {
      await (db.update(
        db.workoutSessions,
      )..where((t) => t.id.equals(bestand.id))).write(eintrag);
      id = bestand.id;
    }
    // Sätze werden wie beim Push als vollständiger Satz der Session ersetzt.
    await (db.delete(
      db.sessionSets,
    )..where((t) => t.sessionId.equals(id))).go();
    for (final s in _liste(z['saetze'])) {
      final uebung = _t(s['uebung']);
      final nr = _i(s['satz_nr']);
      if (uebung == null || nr == null) continue;
      await db
          .into(db.sessionSets)
          .insert(
            SessionSetsCompanion.insert(
              sessionId: id,
              clientId: Value(_t(s['client_id'])),
              templateExerciseId: Value(_i(s['template_exercise_id'])),
              exercise: uebung,
              setNr: nr,
              reps: Value(_i(s['wiederholungen'])),
              weightKg: Value(_d(s['gewicht_kg'])),
              rpe: Value(_d(s['rpe'])),
              durationS: Value(_i(s['dauer_s'])),
              restSec: Value(_i(s['rest_sec']) ?? 90),
              notes: Value(_t(s['notes'])),
              done: Value(_b(s['erledigt']) ?? false),
              updatedAt: Value(pullZeit(s['updated_at'])),
              blockClientId: Value(_t(s['block_client_id'])),
              blockTyp: Value(_t(s['block_typ']) ?? 'single'),
              runde: Value(_i(s['runde'])),
              gruppeKey: Value(_t(s['gruppe_key'])),
              satzTyp: Value(_t(s['satz_typ']) ?? 'normal'),
              completedAt: Value(pullZeit(s['completed_at'])),
            ),
          );
    }
    k.uebernommen++;
  }
}

/* ---------------------------------------------------------------- Cardio */

Future<void> _pullCardio(
  _PullKontext k,
  List<Map<String, dynamic>> zeilen,
) async {
  final db = k.db;
  for (final z in zeilen) {
    final clientId = _t(z['client_id']);
    final typ = _t(z['typ']);
    final start = pullZeit(z['start_ts']);
    if (clientId == null || typ == null || start == null) {
      k.uebersprungen++;
      continue;
    }
    final bestand = await (db.select(
      db.cardioActivities,
    )..where((t) => t.clientId.equals(clientId))).getSingleOrNull();
    final entscheidung = _entscheidung(
      k,
      entityTyp: 'cardio',
      clientId: clientId,
      zeile: z,
      bestandUpdated: bestand?.updatedAt,
      bestandDeleted: bestand?.deletedAt,
    );
    if (entscheidung != SyncKonfliktErgebnis.speichern) {
      k.uebersprungen++;
      continue;
    }
    final eintrag = CardioActivitiesCompanion.insert(
      clientId: clientId,
      typ: typ,
      startedAt: start,
      dauerS: _i(z['dauer_s']) ?? 0,
      distanzM: _d(z['distanz_m']) ?? 0,
      kcal: Value(_i(z['kcal'])),
      hfAvg: Value(_i(z['hf_avg'])),
      hfMax: Value(_i(z['hf_max'])),
      notizen: Value(_t(z['notizen'])),
      trackJson: Value(_jsonText(z['track'])),
      routeClientId: Value(_t(z['route_client_id'])),
      garminActivityId: Value(_t(z['garmin_activity_id'])),
      updatedAt: Value(pullZeit(z['updated_at']) ?? pullZeit(z['created_at'])),
      deletedAt: Value(pullZeit(z['deleted_at'])),
      synced: const Value(true),
    );
    if (bestand == null) {
      await db.into(db.cardioActivities).insert(eintrag);
    } else {
      await (db.update(
        db.cardioActivities,
      )..where((t) => t.id.equals(bestand.id))).write(eintrag);
    }
    k.uebernommen++;
  }
}

/* ------------------------------------------------------ Trainingsvorlagen */

Future<void> _pullTrainingsvorlagen(
  _PullKontext k,
  List<Map<String, dynamic>> zeilen,
) async {
  final db = k.db;
  for (final z in zeilen) {
    final clientId = _t(z['client_id']);
    final name = _t(z['name']);
    if (clientId == null || name == null) {
      k.uebersprungen++;
      continue;
    }
    final bestand = await (db.select(
      db.workoutTemplates,
    )..where((t) => t.clientId.equals(clientId))).getSingleOrNull();
    final entscheidung = _entscheidung(
      k,
      entityTyp: 'training_template',
      clientId: clientId,
      zeile: z,
      bestandUpdated: bestand?.updatedAt,
      bestandDeleted: bestand?.deletedAt,
    );
    if (entscheidung != SyncKonfliktErgebnis.speichern) {
      k.uebersprungen++;
      continue;
    }
    final eintrag = WorkoutTemplatesCompanion.insert(
      clientId: clientId,
      name: name,
      description: Value(_t(z['description'])),
      focus: Value(_t(z['focus'])),
      estimatedMinutes: Value(_i(z['estimated_minutes']) ?? 45),
      createdAt: _wert(pullZeit(z['created_at'])),
      updatedAt: Value(
        pullZeit(z['updated_at']) ?? pullZeit(z['created_at']) ?? clock.now(),
      ),
      deletedAt: Value(pullZeit(z['deleted_at'])),
      synced: const Value(true),
    );
    int id;
    if (bestand == null) {
      id = await db.into(db.workoutTemplates).insert(eintrag);
    } else {
      await (db.update(
        db.workoutTemplates,
      )..where((t) => t.id.equals(bestand.id))).write(eintrag);
      id = bestand.id;
    }
    await (db.delete(
      db.templateExercises,
    )..where((t) => t.templateId.equals(id))).go();
    for (final u in _liste(z['uebungen'])) {
      final uName = _t(u['name']);
      if (uName == null) continue;
      await db
          .into(db.templateExercises)
          .insert(
            TemplateExercisesCompanion.insert(
              templateId: id,
              name: uName,
              muscleGroup: Value(_t(u['muscle_group'])),
              sortIndex: _i(u['sort_index']) ?? 0,
              targetSets: _wert(_i(u['target_sets'])),
              repsMin: _wert(_i(u['reps_min'])),
              repsMax: _wert(_i(u['reps_max'])),
              weightKg: Value(_d(u['weight_kg'])),
              rpe: Value(_d(u['rpe'])),
              restSec: _wert(_i(u['rest_sec'])),
              notes: Value(_t(u['notes'])),
              blockClientId: Value(_t(u['block_client_id'])),
              blockTyp: Value(_t(u['block_typ']) ?? 'single'),
              blockPosition: Value(_i(u['block_position']) ?? 0),
              gruppeKey: Value(_t(u['gruppe_key'])),
              satzTyp: Value(_t(u['satz_typ']) ?? 'normal'),
              workSec: Value(_i(u['work_sec'])),
              intervalSec: Value(_i(u['interval_sec'])),
              rounds: Value(_i(u['rounds'])),
              durationMin: Value(_d(u['duration_min'])),
              coachText: Value(_t(u['coach_text'])),
            ),
          );
    }
    k.uebernommen++;
  }
}

/* ------------------------------------------------- Cardio-Pläne und Routen */

Future<void> _pullCardioPlaene(
  _PullKontext k,
  List<Map<String, dynamic>> zeilen,
) async {
  final db = k.db;
  for (final z in zeilen) {
    final clientId = _t(z['client_id']);
    final name = _t(z['name']);
    final typ = _t(z['typ']);
    if (clientId == null || name == null || typ == null) {
      k.uebersprungen++;
      continue;
    }
    final bestand = await (db.select(
      db.cardioPlans,
    )..where((t) => t.clientId.equals(clientId))).getSingleOrNull();
    final entscheidung = _entscheidung(
      k,
      entityTyp: 'cardio_plan',
      clientId: clientId,
      zeile: z,
      bestandUpdated: bestand?.updatedAt,
      bestandDeleted: bestand?.deletedAt,
    );
    if (entscheidung != SyncKonfliktErgebnis.speichern) {
      k.uebersprungen++;
      continue;
    }
    final eintrag = CardioPlansCompanion.insert(
      userId: Value(k.userId),
      clientId: clientId,
      name: name,
      typ: typ,
      tagYmd: Value(datumKurz(z['tag_ymd']) ?? _t(z['tag_ymd'])),
      zieldistanzM: Value(_d(z['zieldistanz_m'])),
      zieldauerS: Value(_i(z['zieldauer_s'])),
      intensitaetJson: Value(_jsonText(z['intensitaet_json'])),
      status: Value(_t(z['status']) ?? 'geplant'),
      quelle: Value(_t(z['quelle']) ?? 'manuell'),
      readinessHinweis: Value(_t(z['readiness_hinweis'])),
      createdAt: _wert(pullZeit(z['created_at'])),
      updatedAt: Value(
        pullZeit(z['updated_at']) ?? pullZeit(z['created_at']) ?? clock.now(),
      ),
      deletedAt: Value(pullZeit(z['deleted_at'])),
      synced: const Value(true),
    );
    if (bestand == null) {
      await db.into(db.cardioPlans).insert(eintrag);
    } else {
      await (db.update(
        db.cardioPlans,
      )..where((t) => t.id.equals(bestand.id))).write(eintrag);
    }
    k.uebernommen++;
  }
}

Future<void> _pullCardioRouten(
  _PullKontext k,
  List<Map<String, dynamic>> zeilen,
) async {
  final db = k.db;
  for (final z in zeilen) {
    final clientId = _t(z['client_id']);
    final name = _t(z['name']);
    final profil = _t(z['profil']);
    if (clientId == null || name == null || profil == null) {
      k.uebersprungen++;
      continue;
    }
    final bestand = await (db.select(
      db.cardioRoutes,
    )..where((t) => t.clientId.equals(clientId))).getSingleOrNull();
    final entscheidung = _entscheidung(
      k,
      entityTyp: 'cardio_route',
      clientId: clientId,
      zeile: z,
      bestandUpdated: bestand?.updatedAt,
      bestandDeleted: bestand?.deletedAt,
    );
    if (entscheidung != SyncKonfliktErgebnis.speichern) {
      k.uebersprungen++;
      continue;
    }
    final eintrag = CardioRoutesCompanion.insert(
      userId: Value(k.userId),
      clientId: clientId,
      name: name,
      profil: profil,
      startUndZielKoordinaten: Value(
        _jsonText(z['start_und_ziel_koordinaten']),
      ),
      waypointsJson: Value(_jsonText(z['waypoints_json'])),
      zielDistanzM: Value(_d(z['ziel_distanz_m'])),
      tatsaechlicheDistanzM: Value(_d(z['tatsaechliche_distanz_m'])),
      dauerS: Value(_i(z['dauer_s'])),
      shape: Value(_jsonText(z['shape'])),
      manoeverJson: Value(_jsonText(z['manoever_json'])),
      attribution: Value(_t(z['attribution']) ?? 'OpenStreetMap contributors'),
      createdAt: _wert(pullZeit(z['created_at'])),
      updatedAt: Value(
        pullZeit(z['updated_at']) ?? pullZeit(z['created_at']) ?? clock.now(),
      ),
      deletedAt: Value(pullZeit(z['deleted_at'])),
      synced: const Value(true),
    );
    if (bestand == null) {
      await db.into(db.cardioRoutes).insert(eintrag);
    } else {
      await (db.update(
        db.cardioRoutes,
      )..where((t) => t.id.equals(bestand.id))).write(eintrag);
    }
    k.uebernommen++;
  }
}
