import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/sync_pull.dart';
import '../core/util.dart';
import '../data/api.dart';
import '../data/db.dart';
import 'app_state.dart';
import 'settings.dart';

/// Ergebnis eines Sync-Pulls (F4): Zähler für die Rückmeldung an den Nutzer.
class PullErgebnis {
  final int uebernommen;
  final int uebersprungen;
  final int loeschungen;
  final String? serverZeit;

  const PullErgebnis({
    required this.uebernommen,
    required this.uebersprungen,
    required this.loeschungen,
    this.serverZeit,
  });

  String get zusammenfassung =>
      '$uebernommen Einträge übernommen, $loeschungen Löschungen angewendet, '
      '$uebersprungen Einträge übersprungen (lokaler Stand neuer oder bereits gelöscht).';
}

int? _i(Object? v) =>
    v == null ? null : (v is int ? v : num.tryParse('$v')?.toInt());
double? _d(Object? v) => v == null
    ? null
    : (v is num ? v.toDouble() : num.tryParse('$v')?.toDouble());
String? _t(Object? v) => v?.toString();
bool? _b(Object? v) => v is bool ? v : null;

/// JSON-Wert der Serverantwort als lokaler JSON-Text: Text bleibt Text,
/// Objekte/Listen (Postgres `jsonb`) werden kodiert.
String? _jsonText(Object? v) {
  if (v == null) return null;
  if (v is String) return v;
  if (v is Map || v is List) return jsonEncode(v);
  return v.toString();
}

/// Defensives Lesen einer Entitätsgruppe: Nur Map-Zeilen zählen,
/// unbekannte oder falsch typisierte Gruppen ergeben eine leere Liste.
List<Map<String, dynamic>> _liste(Object? v) => v is List
    ? [for (final e in v) if (e is Map<String, dynamic>) e]
    : const [];

/// Value nur setzen, wenn ein Wert vorliegt (sonst greift der
/// Spalten-Standard bzw. bleibt der Bestand unverändert).
Value<T> _wert<T>(T? v) => v == null ? Value.absent() : Value(v);

class _PullKontext {
  final AppDb db;
  final int? userId;

  /// Tombstones der Antwort: Schlüssel `entity_type|entity_id`.
  final Map<String, DateTime> tombstones;

  /// Server-ID → lokale ID der eigenen Lebensmittel (für Tagebuch/Items).
  final Map<int, int> lebensmittelIds = {};

  /// Server-ID → clientId der Supplements (für Supplement-Logs).
  final Map<int, String> supplementClientIds = {};

  int uebernommen = 0;
  int uebersprungen = 0;
  int loeschungen = 0;

  _PullKontext(this.db, this.userId, this.tombstones);
}

/// F7-Konfliktentscheidung für eine eingehende Zeile (siehe
/// `lib/core/sync_pull.dart`): eingehende Zeit ist `updated_at`,
/// ersatzweise `created_at` bzw. `aktualisiert`.
SyncKonfliktErgebnis _entscheidung(
  _PullKontext k, {
  required String entityTyp,
  required String clientId,
  required Map<String, dynamic> zeile,
  DateTime? bestandUpdated,
  DateTime? bestandDeleted,
}) {
  return entscheideSyncKonflikt(
    eingehend:
        pullZeit(zeile['updated_at']) ??
        pullZeit(zeile['created_at']) ??
        pullZeit(zeile['aktualisiert']),
    bestandUpdated: bestandUpdated,
    bestandDeleted: bestandDeleted,
    tombstone: k.tombstones['$entityTyp|$clientId'],
  );
}

/// Holt Daten vom eigenen Server und spielt sie lokal ein (F4).
///
/// Mit `voll: true` wird der vollständige Stand geholt (Wiederherstellung),
/// sonst ab dem in den Einstellungen gespeicherten `seit`-Wert
/// (`Einstellungen.letzterPullSeit`). Jede Zeile durchläuft die
/// F7-Konfliktregel: Lokale neuere Daten und lokale Löschungen gewinnen
/// gegen ältere Serverstände. Nach Erfolg wird die `serverZeit` der
/// Antwort als neuer `seit`-Wert persistiert.
Future<PullErgebnis> datenVomServerHolen(
  WidgetRef ref, {
  bool voll = false,
}) async {
  final db = ref.read(dbProvider);
  final api = ref.read(apiClientProvider);
  final e = ref.read(einstellungenProvider);
  if (!api.bereit) {
    throw const ApiException(
      'Für die Wiederherstellung wird ein VRTX-Konto benötigt.',
      0,
    );
  }
  final seit = voll || e.letzterPullSeit.isEmpty ? null : e.letzterPullSeit;
  final antwort = await api.pullSync(seit: seit);
  final serverZeit = _t(antwort['serverZeit']) ?? _t(antwort['seit']);
  final daten = antwort['daten'];
  if (daten is! Map<String, dynamic>) {
    throw const ApiException(
      'Die Serverantwort enthält keine Pull-Daten.',
      0,
    );
  }

  final ergebnis = await pullDatenEinspielen(db, e.userId, daten);

  if (serverZeit != null && serverZeit.isNotEmpty) {
    await ref
        .read(einstellungenProvider.notifier)
        .pullSeitSpeichern(serverZeit);
  }
  final mitServerZeit = PullErgebnis(
    uebernommen: ergebnis.uebernommen,
    uebersprungen: ergebnis.uebersprungen,
    loeschungen: ergebnis.loeschungen,
    serverZeit: serverZeit,
  );
  ref.read(syncStatusProvider.notifier).state =
      'Wiederherstellung: ${mitServerZeit.zusammenfassung}';
  return mitServerZeit;
}

/// Spielt eine vollständige Pull-Datenmenge (`daten`-Objekt im Format von
/// `server/src/pull-export.ts`) lokal ein: jede Zeile durchläuft die
/// F7-Konfliktregel, Kindzeilen werden vollständig ersetzt, Tombstones
/// zuletzt angewendet. Wird vom Server-Pull ([datenVomServerHolen]) und
/// vom lokalen Backup-Import (C3, `lib/state/backup_sync.dart`) gemeinsam
/// genutzt, damit beide Wege exakt dieselbe Einspiel-Logik teilen.
Future<PullErgebnis> pullDatenEinspielen(
  AppDb db,
  int? userId,
  Map<String, dynamic> daten,
) async {
  final tombstoneZeilen = _liste(daten['tombstones']);
  final tombstones = <String, DateTime>{};
  for (final z in tombstoneZeilen) {
    final typ = _t(z['entity_type']);
    final id = _t(z['entity_id']);
    final zeit = pullZeit(z['deleted_at']);
    if (typ == null || id == null || zeit == null) continue;
    final schluessel = '$typ|$id';
    final alt = tombstones[schluessel];
    if (alt == null || zeit.isAfter(alt)) tombstones[schluessel] = zeit;
  }

  final k = _PullKontext(db, userId, tombstones);
  // Reihenfolge: Lebensmittel zuerst (IDs für Tagebuch/Items), Supplements
  // vor ihren Logs (Server-ID → clientId), Garmin-Schlaf wird über das
  // Datum mit den Garmin-Tagen zusammengeführt. Unbekannte Gruppen der
  // Antwort werden ignoriert.
  await _pullLebensmittel(k, _liste(daten['lebensmittel']));
  await _pullSessions(k, _liste(daten['sessions']));
  await _pullCardio(k, _liste(daten['cardio']));
  await _pullTagebuch(k, _liste(daten['tagebuch']));
  await _pullTrainingsvorlagen(k, _liste(daten['trainingsvorlagen']));
  await _pullMahlzeitenvorlagen(k, _liste(daten['mahlzeitenvorlagen']));
  await _pullTagesvorlagen(k, _liste(daten['tagesvorlagen']));
  await _pullSupplements(k, _liste(daten['supplements']));
  await _pullSupplementLogs(k, _liste(daten['supplementLogs']));
  await _pullKoerper(k, _liste(daten['koerper']));
  await _pullUmfaenge(k, _liste(daten['koerperUmfaenge']));
  await _pullVerletzungen(k, _liste(daten['verletzungen']));
  await _pullCardioPlaene(k, _liste(daten['cardioPlaene']));
  await _pullCardioRouten(k, _liste(daten['cardioRouten']));
  await _pullReadiness(k, _liste(daten['readinessChecks']));
  await _pullGarmin(k, _liste(daten['garminTage']), _liste(daten['garminSchlaf']));
  // Garmin-Aktivitäten haben keine lokale Tabelle (die Anzeige läuft über
  // die Garmin-API des Servers) und werden nicht übernommen.
  k.uebersprungen += _liste(daten['garminAktivitaeten']).length;
  await _pullTombstonesAnwenden(k, tombstoneZeilen);

  return PullErgebnis(
    uebernommen: k.uebernommen,
    uebersprungen: k.uebersprungen,
    loeschungen: k.loeschungen,
  );
}

/* ---------------------------------------------------------- Lebensmittel */

/// Eigene Lebensmittel haben serverseitig keine client_id; der Abgleich
/// läuft über Barcode, ersatzweise über den Namen. Die Server-ID wird für
/// die food_id-Zuordnung von Tagebuch- und Vorlagen-Zeilen gemerkt.
Future<void> _pullLebensmittel(
  _PullKontext k,
  List<Map<String, dynamic>> zeilen,
) async {
  final db = k.db;
  var bestand = await db.select(db.foods).get();
  for (final z in zeilen) {
    final name = _t(z['name']);
    final kcal = _d(z['kcal100']);
    if (name == null || kcal == null) {
      k.uebersprungen++;
      continue;
    }
    final barcode = _t(z['barcode']);
    Food? treffer;
    if (barcode != null && barcode.isNotEmpty) {
      for (final f in bestand) {
        if (f.barcode == barcode) {
          treffer = f;
          break;
        }
      }
    }
    if (treffer == null) {
      for (final f in bestand) {
        if (f.name == name && (barcode == null || f.barcode == null)) {
          treffer = f;
          break;
        }
      }
    }
    final serverId = _i(z['id']);
    if (serverId != null && treffer != null) {
      k.lebensmittelIds[serverId] = treffer.id;
    }
    final eingehend =
        pullZeit(z['updated_at']) ?? pullZeit(z['created_at']);
    final entscheidung = entscheideSyncKonflikt(
      eingehend: eingehend,
      bestandUpdated: treffer?.updatedAt,
      bestandDeleted: treffer?.deletedAt,
    );
    if (entscheidung != SyncKonfliktErgebnis.speichern) {
      k.uebersprungen++;
      continue;
    }
    final eintrag = FoodsCompanion.insert(
      name: name,
      marke: Value(_t(z['marke'])),
      barcode: Value(barcode),
      kcal100: kcal,
      eiweiss100: Value(_d(z['eiweiss100'])),
      kohlen100: Value(_d(z['kohlen100'])),
      fett100: Value(_d(z['fett100'])),
      ballaststoffe100: Value(_d(z['ballaststoffe100'])),
      zucker100: Value(_d(z['zucker100'])),
      salz100: Value(_d(z['salz100'])),
      portionG: Value(_d(z['portion_g'])),
      portionLabel: Value(_t(z['portion_label'])),
      quelle: Value(_t(z['quelle']) ?? 'manuell'),
      updatedAt: eingehend ?? clock.now(),
      deletedAt: Value(pullZeit(z['deleted_at'])),
    );
    int id;
    if (treffer == null) {
      id = await db.into(db.foods).insert(eintrag);
    } else {
      await (db.update(db.foods)
            ..where((t) => t.id.equals(treffer!.id)))
          .write(eintrag);
      id = treffer.id;
    }
    if (serverId != null) k.lebensmittelIds[serverId] = id;
    final frisch = await (db.select(
      db.foods,
    )..where((t) => t.id.equals(id))).getSingle();
    bestand = [...bestand.where((f) => f.id != id), frisch];
    k.uebernommen++;
  }
}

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
    final bestand =
        await (db.select(db.workoutSessions)
              ..where((t) => t.clientId.equals(clientId)))
            .getSingleOrNull();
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
      updatedAt: Value(
        pullZeit(z['updated_at']) ?? pullZeit(z['created_at']),
      ),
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
    final bestand =
        await (db.select(db.cardioActivities)
              ..where((t) => t.clientId.equals(clientId)))
            .getSingleOrNull();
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
      updatedAt: Value(
        pullZeit(z['updated_at']) ?? pullZeit(z['created_at']),
      ),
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

/* -------------------------------------------------------------- Tagebuch */

Future<void> _pullTagebuch(
  _PullKontext k,
  List<Map<String, dynamic>> zeilen,
) async {
  final db = k.db;
  for (final z in zeilen) {
    final clientId = _t(z['client_id']);
    final tag = datumKurz(z['datum']);
    final mahlzeit = _t(z['mahlzeit']);
    final name = _t(z['name']);
    if (clientId == null || tag == null || mahlzeit == null || name == null) {
      k.uebersprungen++;
      continue;
    }
    final bestand =
        await (db.select(db.diaryEntries)
              ..where((t) => t.clientId.equals(clientId)))
            .getSingleOrNull();
    final entscheidung = _entscheidung(
      k,
      entityTyp: 'diary',
      clientId: clientId,
      zeile: z,
      bestandUpdated: bestand?.updatedAt,
      bestandDeleted: bestand?.deletedAt,
    );
    if (entscheidung != SyncKonfliktErgebnis.speichern) {
      k.uebersprungen++;
      continue;
    }
    final serverFoodId = _i(z['food_id']);
    final eintrag = DiaryEntriesCompanion.insert(
      clientId: clientId,
      // food_id ist die Server-ID des Lebensmittels; ohne bekannte
      // Zuordnung aus diesem Pull bleibt der Verweis leer (Name und
      // Nährwerte stehen an der Tagebuchzeile selbst).
      foodId: Value(
        serverFoodId == null ? null : k.lebensmittelIds[serverFoodId],
      ),
      tagYmd: tag,
      mahlzeit: mahlzeit,
      name: name,
      gramm: Value(_d(z['gramm'])),
      portionAmount: Value(_d(z['portion_amount'])),
      portionUnit: Value(_t(z['portion_unit'])),
      kcal: _d(z['kcal']) ?? 0,
      eiweiss: Value(_d(z['eiweiss'])),
      kohlenhydrate: Value(_d(z['kohlenhydrate'])),
      fett: Value(_d(z['fett'])),
      ballaststoffe: Value(_d(z['ballaststoffe'])),
      zucker: Value(_d(z['zucker'])),
      salz: Value(_d(z['salz'])),
      rezeptClientId: Value(_t(z['rezept_client_id'])),
      quelle: Value(_t(z['quelle']) ?? 'manuell'),
      kiKonfidenz: Value(_d(z['ki_konfidenz'])),
      kiHinweis: Value(_t(z['ki_hinweis'])),
      updatedAt: Value(
        pullZeit(z['updated_at']) ?? pullZeit(z['created_at']),
      ),
      deletedAt: Value(pullZeit(z['deleted_at'])),
      synced: const Value(true),
    );
    if (bestand == null) {
      await db.into(db.diaryEntries).insert(eintrag);
    } else {
      await (db.update(
        db.diaryEntries,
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
    final bestand =
        await (db.select(db.workoutTemplates)
              ..where((t) => t.clientId.equals(clientId)))
            .getSingleOrNull();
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

/* ----------------------------------------------------- Mahlzeitenvorlagen */

Future<void> _pullMahlzeitenvorlagen(
  _PullKontext k,
  List<Map<String, dynamic>> zeilen,
) async {
  final db = k.db;
  for (final z in zeilen) {
    final clientId = _t(z['client_id']);
    final name = _t(z['name']);
    final mahlzeit = _t(z['mahlzeit']);
    if (clientId == null || name == null || mahlzeit == null) {
      k.uebersprungen++;
      continue;
    }
    final bestand =
        await (db.select(db.mealTemplates)
              ..where((t) => t.clientId.equals(clientId)))
            .getSingleOrNull();
    final entscheidung = _entscheidung(
      k,
      entityTyp: 'meal_template',
      clientId: clientId,
      zeile: z,
      bestandUpdated: bestand?.updatedAt,
      bestandDeleted: bestand?.deletedAt,
    );
    if (entscheidung != SyncKonfliktErgebnis.speichern) {
      k.uebersprungen++;
      continue;
    }
    final eintrag = MealTemplatesCompanion.insert(
      clientId: clientId,
      name: name,
      mahlzeit: mahlzeit,
      portionen: Value(_d(z['portionen']) ?? 1.0),
      anleitung: Value(_t(z['anleitung'])),
      quelle: Value(_t(z['quelle']) ?? 'manuell'),
      kiKonfidenz: Value(_d(z['ki_konfidenz'])),
      kiHinweis: Value(_t(z['ki_hinweis'])),
      createdAt: _wert(pullZeit(z['created_at'])),
      updatedAt: Value(
        pullZeit(z['updated_at']) ?? pullZeit(z['created_at']) ?? clock.now(),
      ),
      deletedAt: Value(pullZeit(z['deleted_at'])),
      synced: const Value(true),
    );
    int id;
    if (bestand == null) {
      id = await db.into(db.mealTemplates).insert(eintrag);
    } else {
      await (db.update(
        db.mealTemplates,
      )..where((t) => t.id.equals(bestand.id))).write(eintrag);
      id = bestand.id;
    }
    await (db.delete(
      db.mealTemplateItems,
    )..where((t) => t.templateId.equals(id))).go();
    for (final i in _liste(z['items'])) {
      final iName = _t(i['name']);
      if (iName == null) continue;
      final serverFoodId = _i(i['food_id']);
      await db
          .into(db.mealTemplateItems)
          .insert(
            MealTemplateItemsCompanion.insert(
              templateId: id,
              foodId: Value(
                serverFoodId == null
                    ? null
                    : k.lebensmittelIds[serverFoodId],
              ),
              name: iName,
              gramm: Value(_d(i['gramm'])),
              portionAmount: Value(_d(i['portion_amount'])),
              portionUnit: Value(_t(i['portion_unit'])),
              kcal: _d(i['kcal']) ?? 0,
              eiweiss: Value(_d(i['eiweiss'])),
              kohlenhydrate: Value(_d(i['kohlenhydrate'])),
              fett: Value(_d(i['fett'])),
              ballaststoffe: Value(_d(i['ballaststoffe'])),
              zucker: Value(_d(i['zucker'])),
              salz: Value(_d(i['salz'])),
              quelle: Value(_t(i['quelle']) ?? 'manuell'),
              kiKonfidenz: Value(_d(i['ki_konfidenz'])),
              kiHinweis: Value(_t(i['ki_hinweis'])),
              sortIndex: _wert(_i(i['sort_index'])),
            ),
          );
    }
    k.uebernommen++;
  }
}

/* --------------------------------------------------------- Tagesvorlagen */

Future<void> _pullTagesvorlagen(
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
    final bestand =
        await (db.select(db.dayTemplates)
              ..where((t) => t.clientId.equals(clientId)))
            .getSingleOrNull();
    final entscheidung = _entscheidung(
      k,
      entityTyp: 'day_template',
      clientId: clientId,
      zeile: z,
      bestandUpdated: bestand?.updatedAt,
      bestandDeleted: bestand?.deletedAt,
    );
    if (entscheidung != SyncKonfliktErgebnis.speichern) {
      k.uebersprungen++;
      continue;
    }
    final eintrag = DayTemplatesCompanion.insert(
      clientId: clientId,
      name: name,
      createdAt: _wert(pullZeit(z['created_at'])),
      updatedAt: Value(
        pullZeit(z['updated_at']) ?? pullZeit(z['created_at']) ?? clock.now(),
      ),
      deletedAt: Value(pullZeit(z['deleted_at'])),
      synced: const Value(true),
    );
    int id;
    if (bestand == null) {
      id = await db.into(db.dayTemplates).insert(eintrag);
    } else {
      await (db.update(
        db.dayTemplates,
      )..where((t) => t.id.equals(bestand.id))).write(eintrag);
      id = bestand.id;
    }
    await (db.delete(
      db.dayTemplateItems,
    )..where((t) => t.templateId.equals(id))).go();
    for (final i in _liste(z['items'])) {
      final iName = _t(i['name']);
      final iMahlzeit = _t(i['mahlzeit']);
      if (iName == null || iMahlzeit == null) continue;
      final serverFoodId = _i(i['food_id']);
      await db
          .into(db.dayTemplateItems)
          .insert(
            DayTemplateItemsCompanion.insert(
              templateId: id,
              foodId: Value(
                serverFoodId == null
                    ? null
                    : k.lebensmittelIds[serverFoodId],
              ),
              mahlzeit: iMahlzeit,
              name: iName,
              gramm: Value(_d(i['gramm'])),
              portionAmount: Value(_d(i['portion_amount'])),
              portionUnit: Value(_t(i['portion_unit'])),
              kcal: _d(i['kcal']) ?? 0,
              eiweiss: Value(_d(i['eiweiss'])),
              kohlenhydrate: Value(_d(i['kohlenhydrate'])),
              fett: Value(_d(i['fett'])),
              ballaststoffe: Value(_d(i['ballaststoffe'])),
              zucker: Value(_d(i['zucker'])),
              salz: Value(_d(i['salz'])),
              sortIndex: _wert(_i(i['sort_index'])),
            ),
          );
    }
    k.uebernommen++;
  }
}

/* ------------------------------------------------------------ Supplements */

Future<void> _pullSupplements(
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
    // Zuordnung Server-ID → clientId schon vor der Konfliktentscheidung
    // merken, damit Supplement-Logs desselben Pulls auflösbar sind.
    final serverId = _i(z['id']);
    if (serverId != null) k.supplementClientIds[serverId] = clientId;
    final bestand =
        await (db.select(db.supplements)
              ..where((t) => t.clientId.equals(clientId)))
            .getSingleOrNull();
    final entscheidung = _entscheidung(
      k,
      entityTyp: 'supplement',
      clientId: clientId,
      zeile: z,
      bestandUpdated: bestand?.updatedAt,
      bestandDeleted: bestand?.deletedAt,
    );
    if (entscheidung != SyncKonfliktErgebnis.speichern) {
      k.uebersprungen++;
      continue;
    }
    final eintrag = SupplementsCompanion.insert(
      clientId: clientId,
      name: name,
      dosisMg: Value(_d(z['dosis_mg'])),
      aktiv: Value(_b(z['aktiv']) ?? true),
      updatedAt: Value(pullZeit(z['updated_at']) ?? clock.now()),
      deletedAt: Value(pullZeit(z['deleted_at'])),
      synced: const Value(true),
    );
    if (bestand == null) {
      await db.into(db.supplements).insert(eintrag);
    } else {
      await (db.update(
        db.supplements,
      )..where((t) => t.id.equals(bestand.id))).write(eintrag);
    }
    k.uebernommen++;
  }
}

Future<void> _pullSupplementLogs(
  _PullKontext k,
  List<Map<String, dynamic>> zeilen,
) async {
  final db = k.db;
  for (final z in zeilen) {
    final serverId = _i(z['supplement_id']);
    final clientId = serverId == null ? null : k.supplementClientIds[serverId];
    final tag = datumKurz(z['tag_ymd']) ?? _t(z['tag_ymd']);
    if (clientId == null || tag == null) {
      // Ohne das Supplement in derselben Antwort ist die Server-ID nicht
      // auf eine lokale clientId auflösbar (Logs tragen keine clientId).
      k.uebersprungen++;
      continue;
    }
    final supplement =
        await (db.select(db.supplements)
              ..where((t) => t.clientId.equals(clientId)))
            .getSingleOrNull();
    if (supplement == null) {
      k.uebersprungen++;
      continue;
    }
    final bestand =
        await (db.select(db.supplementLogs)..where(
              (t) =>
                  t.supplementId.equals(supplement.id) & t.tagYmd.equals(tag),
            ))
            .getSingleOrNull();
    final entscheidung = entscheideSyncKonflikt(
      eingehend: pullZeit(z['updated_at']),
      bestandUpdated: bestand?.updatedAt,
    );
    if (entscheidung != SyncKonfliktErgebnis.speichern) {
      k.uebersprungen++;
      continue;
    }
    await db
        .into(db.supplementLogs)
        .insertOnConflictUpdate(
          SupplementLogsCompanion.insert(
            supplementId: supplement.id,
            tagYmd: tag,
            genommen: Value(_b(z['genommen']) ?? false),
            updatedAt: Value(pullZeit(z['updated_at']) ?? clock.now()),
            synced: const Value(true),
          ),
        );
    k.uebernommen++;
  }
}

/* ----------------------------------------------------------------- Körper */

Future<void> _pullKoerper(
  _PullKontext k,
  List<Map<String, dynamic>> zeilen,
) async {
  final db = k.db;
  for (final z in zeilen) {
    final tag = datumKurz(z['datum']);
    if (tag == null) {
      k.uebersprungen++;
      continue;
    }
    final bestand = await (db.select(
      db.koerperLogs,
    )..where((t) => t.tagYmd.equals(tag))).getSingleOrNull();
    final eingehend = pullZeit(z['aktualisiert']);
    final entscheidung = entscheideSyncKonflikt(
      eingehend: eingehend,
      bestandUpdated: bestand?.updatedAt,
    );
    if (entscheidung != SyncKonfliktErgebnis.speichern) {
      k.uebersprungen++;
      continue;
    }
    await db.koerperSpeichern(
      KoerperLogsCompanion(
        tagYmd: Value(tag),
        gewichtKg: Value(_d(z['gewicht_kg'])),
        wasserMl: Value(_i(z['wasser_ml'])),
        updatedAt: Value(eingehend ?? clock.now()),
      ),
    );
    k.uebernommen++;
  }
}

Future<void> _pullUmfaenge(
  _PullKontext k,
  List<Map<String, dynamic>> zeilen,
) async {
  final db = k.db;
  for (final z in zeilen) {
    final tag = datumKurz(z['tag_ymd']) ?? _t(z['tag_ymd']);
    if (tag == null) {
      k.uebersprungen++;
      continue;
    }
    final bestand = await (db.select(
      db.koerperUmfange,
    )..where((t) => t.tagYmd.equals(tag))).getSingleOrNull();
    final eingehend = pullZeit(z['updated_at']);
    final entscheidung = entscheideSyncKonflikt(
      eingehend: eingehend,
      bestandUpdated: bestand?.updatedAt,
    );
    if (entscheidung != SyncKonfliktErgebnis.speichern) {
      k.uebersprungen++;
      continue;
    }
    await db
        .into(db.koerperUmfange)
        .insertOnConflictUpdate(
          KoerperUmfangeCompanion.insert(
            tagYmd: tag,
            updatedAt: eingehend ?? clock.now(),
            bauchCm: Value(_d(z['bauch_cm'])),
            brustCm: Value(_d(z['brust_cm'])),
            bizepsCm: Value(_d(z['bizeps_cm'])),
            oberschenkelCm: Value(_d(z['oberschenkel_cm'])),
            wadeCm: Value(_d(z['wade_cm'])),
            halsCm: Value(_d(z['hals_cm'])),
            kfaProzent: Value(_d(z['kfa_prozent'])),
            synced: const Value(true),
          ),
        );
    k.uebernommen++;
  }
}

/* ------------------------------------------------------------ Verletzungen */

Future<void> _pullVerletzungen(
  _PullKontext k,
  List<Map<String, dynamic>> zeilen,
) async {
  final db = k.db;
  for (final z in zeilen) {
    final clientId = _t(z['client_id']);
    final bereich = _t(z['bereich']);
    final von = datumKurz(z['von_ymd']) ?? _t(z['von_ymd']);
    if (clientId == null || bereich == null || von == null) {
      k.uebersprungen++;
      continue;
    }
    final bestand =
        await (db.select(db.verletzungen)
              ..where((t) => t.clientId.equals(clientId)))
            .getSingleOrNull();
    final entscheidung = _entscheidung(
      k,
      entityTyp: 'verletzung',
      clientId: clientId,
      zeile: z,
      bestandUpdated: bestand?.updatedAt,
      bestandDeleted: bestand?.deletedAt,
    );
    if (entscheidung != SyncKonfliktErgebnis.speichern) {
      k.uebersprungen++;
      continue;
    }
    final eintrag = VerletzungenCompanion.insert(
      clientId: clientId,
      bereich: bereich,
      vonYmd: von,
      bisYmd: Value(datumKurz(z['bis_ymd']) ?? _t(z['bis_ymd'])),
      notiz: Value(_t(z['notiz'])),
      updatedAt: Value(pullZeit(z['updated_at']) ?? clock.now()),
      deletedAt: Value(pullZeit(z['deleted_at'])),
      synced: const Value(true),
    );
    if (bestand == null) {
      await db.into(db.verletzungen).insert(eintrag);
    } else {
      await (db.update(
        db.verletzungen,
      )..where((t) => t.id.equals(bestand.id))).write(eintrag);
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
    final bestand =
        await (db.select(db.cardioPlans)
              ..where((t) => t.clientId.equals(clientId)))
            .getSingleOrNull();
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
    final bestand =
        await (db.select(db.cardioRoutes)
              ..where((t) => t.clientId.equals(clientId)))
            .getSingleOrNull();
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
      attribution: Value(
        _t(z['attribution']) ?? 'OpenStreetMap contributors',
      ),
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

/* --------------------------------------------------------------- Readiness */

Future<void> _pullReadiness(
  _PullKontext k,
  List<Map<String, dynamic>> zeilen,
) async {
  final db = k.db;
  for (final z in zeilen) {
    final clientId = _t(z['client_id']);
    final tag = datumKurz(z['tag_ymd']) ?? _t(z['tag_ymd']);
    if (clientId == null || tag == null) {
      k.uebersprungen++;
      continue;
    }
    final bestand =
        await (db.select(db.readinessChecks)
              ..where((t) => t.clientId.equals(clientId)))
            .getSingleOrNull();
    final entscheidung = _entscheidung(
      k,
      entityTyp: 'readiness_check',
      clientId: clientId,
      zeile: z,
      bestandUpdated: bestand?.updatedAt,
      bestandDeleted: bestand?.deletedAt,
    );
    if (entscheidung != SyncKonfliktErgebnis.speichern) {
      k.uebersprungen++;
      continue;
    }
    final eintrag = ReadinessChecksCompanion.insert(
      userId: Value(k.userId),
      clientId: clientId,
      tagYmd: tag,
      schlafDauerS: Value(_i(z['schlaf_dauer_s'])),
      schlafQualitaet: Value(_i(z['schlaf_qualitaet'])),
      symptomeJson: Value(_jsonText(z['symptome_json'])),
      stress: Value(_i(z['stress'])),
      muskelkater: Value(_i(z['muskelkater'])),
      score: Value(_i(z['score'])),
      empfehlung: Value(_t(z['empfehlung'])),
      erklaerung: Value(_t(z['erklaerung'])),
      nutzerEntscheidung: Value(_t(z['nutzer_entscheidung'])),
      createdAt: _wert(pullZeit(z['created_at'])),
      updatedAt: Value(
        pullZeit(z['updated_at']) ?? pullZeit(z['created_at']) ?? clock.now(),
      ),
      deletedAt: Value(pullZeit(z['deleted_at'])),
      synced: const Value(true),
    );
    if (bestand == null) {
      await db.into(db.readinessChecks).insert(eintrag);
    } else {
      await (db.update(
        db.readinessChecks,
      )..where((t) => t.id.equals(bestand.id))).write(eintrag);
    }
    k.uebernommen++;
  }
}

/* ------------------------------------------------------------------ Garmin */

/// Garmin-Tage und -Schlaf teilen sich lokal die Tabelle `healthDays`;
/// die Zusammenführung nutzt denselben Mapper wie der Garmin-Einzelabruf
/// (`healthTagAusServer`). Ein Tag wird nur übernommen, wenn der
/// Serverstand (`aktualisiert`) strikt neuer ist als der lokale.
Future<void> _pullGarmin(
  _PullKontext k,
  List<Map<String, dynamic>> tage,
  List<Map<String, dynamic>> schlafZeilen,
) async {
  final db = k.db;
  final schlafNachDatum = <String, Map<String, dynamic>>{};
  for (final s in schlafZeilen) {
    final datum = datumKurz(s['datum']);
    if (datum != null) schlafNachDatum[datum] = s;
  }
  final tagNachDatum = <String, Map<String, dynamic>>{};
  for (final z in tage) {
    final datum = datumKurz(z['datum']);
    if (datum != null) tagNachDatum[datum] = z;
  }
  final daten = {...tagNachDatum.keys, ...schlafNachDatum.keys};
  for (final datum in daten) {
    final tag = tagNachDatum[datum];
    final schlaf = schlafNachDatum[datum];
    final eingehend =
        pullZeit(tag?['aktualisiert']) ?? pullZeit(schlaf?['aktualisiert']);
    final bestand = await (db.select(
      db.healthDays,
    )..where((t) => t.tagYmd.equals(datum))).getSingleOrNull();
    if (bestand != null &&
        eingehend != null &&
        !eingehend.isAfter(bestand.aktualisiert)) {
      k.uebersprungen++;
      continue;
    }
    try {
      await db.gesundheitTagSpeichern(
        healthTagAusServer(
          tag ?? <String, dynamic>{'datum': datum},
          schlaf,
          eingehend ?? clock.now(),
        ),
      );
      k.uebernommen++;
    } catch (_) {
      // Einzelner fehlerhafter Tag blockiert den restlichen Pull nicht.
      k.uebersprungen++;
    }
  }
}

/* -------------------------------------------------------------- Tombstones */

Future<bool> _loescheLokal({
  required DateTime zeit,
  required Future<({DateTime? updatedAt, DateTime? deletedAt})?> Function()
      lade,
  required Future<void> Function(DateTime zeit) schreibe,
}) async {
  final bestand = await lade();
  if (bestand == null) return false;
  if (!pullTombstoneGewinnt(
    tombstone: zeit,
    bestandUpdated: bestand.updatedAt,
    bestandDeleted: bestand.deletedAt,
  )) {
    return false;
  }
  await schreibe(zeit);
  return true;
}

/// Wendet die Tombstones der Antwort lokal an: Sie werden in der lokalen
/// Tombstone-Tabelle als bereits synchronisiert vermerkt und setzen an der
/// betroffenen Zeile `deletedAt` (so bildet der Bestand Löschungen ab),
/// sofern der Tombstone nicht älter ist als der lokale Stand.
Future<void> _pullTombstonesAnwenden(
  _PullKontext k,
  List<Map<String, dynamic>> zeilen,
) async {
  final db = k.db;
  for (final z in zeilen) {
    final typ = _t(z['entity_type']);
    final id = _t(z['entity_id']);
    final zeit = pullZeit(z['deleted_at']);
    if (typ == null || id == null || zeit == null) continue;

    final vorhanden =
        await (db.select(db.syncTombstones)..where(
              (t) => t.entityType.equals(typ) & t.entityId.equals(id),
            ))
            .getSingleOrNull();
    if (vorhanden == null || zeit.isAfter(vorhanden.deletedAt)) {
      await db
          .into(db.syncTombstones)
          .insertOnConflictUpdate(
            SyncTombstonesCompanion.insert(
              entityType: typ,
              entityId: id,
              deletedAt: zeit,
              synced: const Value(true),
            ),
          );
    }

    var angewendet = false;
    switch (typ) {
      case 'session':
        angewendet = await _loescheLokal(
          zeit: zeit,
          lade: () async {
            final r =
                await (db.select(db.workoutSessions)
                      ..where((t) => t.clientId.equals(id)))
                    .getSingleOrNull();
            return r == null
                ? null
                : (updatedAt: r.updatedAt, deletedAt: r.deletedAt);
          },
          schreibe: (z) =>
              (db.update(db.workoutSessions)
                    ..where((t) => t.clientId.equals(id)))
                  .write(
                    WorkoutSessionsCompanion(
                      deletedAt: Value(z),
                      updatedAt: Value(z),
                      synced: const Value(true),
                    ),
                  ),
        );
      case 'cardio':
        angewendet = await _loescheLokal(
          zeit: zeit,
          lade: () async {
            final r =
                await (db.select(db.cardioActivities)
                      ..where((t) => t.clientId.equals(id)))
                    .getSingleOrNull();
            return r == null
                ? null
                : (updatedAt: r.updatedAt, deletedAt: r.deletedAt);
          },
          schreibe: (z) =>
              (db.update(db.cardioActivities)
                    ..where((t) => t.clientId.equals(id)))
                  .write(
                    CardioActivitiesCompanion(
                      deletedAt: Value(z),
                      updatedAt: Value(z),
                      synced: const Value(true),
                    ),
                  ),
        );
      case 'diary':
        angewendet = await _loescheLokal(
          zeit: zeit,
          lade: () async {
            final r =
                await (db.select(db.diaryEntries)
                      ..where((t) => t.clientId.equals(id)))
                    .getSingleOrNull();
            return r == null
                ? null
                : (updatedAt: r.updatedAt, deletedAt: r.deletedAt);
          },
          schreibe: (z) =>
              (db.update(db.diaryEntries)
                    ..where((t) => t.clientId.equals(id)))
                  .write(
                    DiaryEntriesCompanion(
                      deletedAt: Value(z),
                      updatedAt: Value(z),
                      synced: const Value(true),
                    ),
                  ),
        );
      case 'training_template':
        angewendet = await _loescheLokal(
          zeit: zeit,
          lade: () async {
            final r =
                await (db.select(db.workoutTemplates)
                      ..where((t) => t.clientId.equals(id)))
                    .getSingleOrNull();
            return r == null
                ? null
                : (updatedAt: r.updatedAt, deletedAt: r.deletedAt);
          },
          schreibe: (z) =>
              (db.update(db.workoutTemplates)
                    ..where((t) => t.clientId.equals(id)))
                  .write(
                    WorkoutTemplatesCompanion(
                      deletedAt: Value(z),
                      updatedAt: Value(z),
                      synced: const Value(true),
                    ),
                  ),
        );
      case 'meal_template':
        angewendet = await _loescheLokal(
          zeit: zeit,
          lade: () async {
            final r =
                await (db.select(db.mealTemplates)
                      ..where((t) => t.clientId.equals(id)))
                    .getSingleOrNull();
            return r == null
                ? null
                : (updatedAt: r.updatedAt, deletedAt: r.deletedAt);
          },
          schreibe: (z) =>
              (db.update(db.mealTemplates)
                    ..where((t) => t.clientId.equals(id)))
                  .write(
                    MealTemplatesCompanion(
                      deletedAt: Value(z),
                      updatedAt: Value(z),
                      synced: const Value(true),
                    ),
                  ),
        );
      case 'day_template':
        angewendet = await _loescheLokal(
          zeit: zeit,
          lade: () async {
            final r =
                await (db.select(db.dayTemplates)
                      ..where((t) => t.clientId.equals(id)))
                    .getSingleOrNull();
            return r == null
                ? null
                : (updatedAt: r.updatedAt, deletedAt: r.deletedAt);
          },
          schreibe: (z) =>
              (db.update(db.dayTemplates)
                    ..where((t) => t.clientId.equals(id)))
                  .write(
                    DayTemplatesCompanion(
                      deletedAt: Value(z),
                      updatedAt: Value(z),
                      synced: const Value(true),
                    ),
                  ),
        );
      case 'cardio_plan':
        angewendet = await _loescheLokal(
          zeit: zeit,
          lade: () async {
            final r =
                await (db.select(db.cardioPlans)
                      ..where((t) => t.clientId.equals(id)))
                    .getSingleOrNull();
            return r == null
                ? null
                : (updatedAt: r.updatedAt, deletedAt: r.deletedAt);
          },
          schreibe: (z) =>
              (db.update(db.cardioPlans)
                    ..where((t) => t.clientId.equals(id)))
                  .write(
                    CardioPlansCompanion(
                      deletedAt: Value(z),
                      updatedAt: Value(z),
                      synced: const Value(true),
                    ),
                  ),
        );
      case 'cardio_route':
        angewendet = await _loescheLokal(
          zeit: zeit,
          lade: () async {
            final r =
                await (db.select(db.cardioRoutes)
                      ..where((t) => t.clientId.equals(id)))
                    .getSingleOrNull();
            return r == null
                ? null
                : (updatedAt: r.updatedAt, deletedAt: r.deletedAt);
          },
          schreibe: (z) =>
              (db.update(db.cardioRoutes)
                    ..where((t) => t.clientId.equals(id)))
                  .write(
                    CardioRoutesCompanion(
                      deletedAt: Value(z),
                      updatedAt: Value(z),
                      synced: const Value(true),
                    ),
                  ),
        );
      case 'readiness_check':
        angewendet = await _loescheLokal(
          zeit: zeit,
          lade: () async {
            final r =
                await (db.select(db.readinessChecks)
                      ..where((t) => t.clientId.equals(id)))
                    .getSingleOrNull();
            return r == null
                ? null
                : (updatedAt: r.updatedAt, deletedAt: r.deletedAt);
          },
          schreibe: (z) =>
              (db.update(db.readinessChecks)
                    ..where((t) => t.clientId.equals(id)))
                  .write(
                    ReadinessChecksCompanion(
                      deletedAt: Value(z),
                      updatedAt: Value(z),
                      synced: const Value(true),
                    ),
                  ),
        );
      case 'supplement':
        angewendet = await _loescheLokal(
          zeit: zeit,
          lade: () async {
            final r =
                await (db.select(db.supplements)
                      ..where((t) => t.clientId.equals(id)))
                    .getSingleOrNull();
            return r == null
                ? null
                : (updatedAt: r.updatedAt, deletedAt: r.deletedAt);
          },
          // Wie supplementLoeschen im Bestand: Löschung deaktiviert zusätzlich.
          schreibe: (z) =>
              (db.update(db.supplements)
                    ..where((t) => t.clientId.equals(id)))
                  .write(
                    SupplementsCompanion(
                      deletedAt: Value(z),
                      updatedAt: Value(z),
                      aktiv: const Value(false),
                      synced: const Value(true),
                    ),
                  ),
        );
      case 'verletzung':
        angewendet = await _loescheLokal(
          zeit: zeit,
          lade: () async {
            final r =
                await (db.select(db.verletzungen)
                      ..where((t) => t.clientId.equals(id)))
                    .getSingleOrNull();
            return r == null
                ? null
                : (updatedAt: r.updatedAt, deletedAt: r.deletedAt);
          },
          schreibe: (z) =>
              (db.update(db.verletzungen)
                    ..where((t) => t.clientId.equals(id)))
                  .write(
                    VerletzungenCompanion(
                      deletedAt: Value(z),
                      updatedAt: Value(z),
                      synced: const Value(true),
                    ),
                  ),
        );
    }
    if (angewendet) k.loeschungen++;
  }
}
