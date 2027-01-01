import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:drift/drift.dart' show OrderingTerm;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/backup.dart';
import '../data/db.dart';
import 'app_state.dart';
import 'pull_sync.dart';
import 'settings.dart';

/// Lokales JSON-Backup (C3): Export und Import ohne Konto und Server.
///
/// Der Export bildet alle lokalen Tabellen, die auch der Server-Pull
/// kennt, auf exakt das `daten`-Format von `server/src/pull-export.ts`
/// ab (Gruppen-Schlüssel und snake_case-Feldnamen der Server-Spalten).
/// Der Import spielt die Daten deshalb über denselben Pfad ein wie ein
/// Server-Pull ([pullDatenEinspielen]) — inklusive der F7-Konfliktregel:
/// Ein älteres Backup überschreibt neuere lokale Daten nicht, lokale
/// Löschungen bleiben bestehen. Reine Format-Logik (Validierung, Zählen,
/// GPX) liegt in `lib/core/backup.dart`.
///
/// Bewusste Grenzen (wie beim Server-Pull/-Export): Trainingspläne,
/// Übungsbibliothek und App-Einstellungen sind nicht enthalten;
/// Garmin-Aktivitäten haben keine lokale Tabelle. IDs im Backup sind die
/// lokalen Datenbank-IDs; sie sind nur innerhalb eines Backups konsistent
/// (Lebensmittel-Verweise von Tagebuch/Items und Supplement-Logs lösen
/// über sie auf, genau wie beim Pull über die Server-IDs).

String? _iso(DateTime? zeit) => zeit?.toIso8601String();

/// Lokaler JSON-Text (Drift-Textspalte) als JSON-Wert: Text wird defensiv
/// dekodiert, nicht dekodierbarer Text bleibt Text (der Pull-Pfad kodiert
/// ihn beim Einspielen unverändert zurück).
Object? _jsonWert(String? text) {
  if (text == null) return null;
  final roh = text.trim();
  if (roh.isEmpty) return null;
  try {
    return jsonDecode(roh);
  } on FormatException {
    return text;
  }
}

/// Liest die lokale Datenbank vollständig und erzeugt den Backup-Text.
Future<String> backupExportieren(WidgetRef ref) async {
  final db = ref.read(dbProvider);
  final daten = await _backupDatenSammeln(db);
  return backupJsonErstellen(daten: daten, exportiertAm: clock.now());
}

/// Spielt ein Backup (JSON-Text) lokal ein. Die Format-Prüfung läuft vor
/// jedem Schreiben: Bei fremdem oder kaputtem Inhalt wirft
/// [backupParsen] eine [BackupFormatException] und es wird nichts
/// verändert. Das Ergebnis entspricht dem Pull-Ergebnis (übernommen /
/// übersprungen / Löschungen) und wird auch im Sync-Status vermerkt.
Future<PullErgebnis> backupImportieren(WidgetRef ref, String jsonText) async {
  final inhalt = backupParsen(jsonText);
  final db = ref.read(dbProvider);
  final e = ref.read(einstellungenProvider);
  final ergebnis = await pullDatenEinspielen(db, e.userId, inhalt.daten);
  ref.read(syncStatusProvider.notifier).state =
      'Backup-Wiederherstellung: ${ergebnis.zusammenfassung}';
  return ergebnis;
}

Future<Map<String, dynamic>> _backupDatenSammeln(AppDb db) async {
  final lebensmittel = await db.select(db.foods).get();
  final sessions = await db.select(db.workoutSessions).get();
  final cardio = await db.select(db.cardioActivities).get();
  final tagebuch = await db.select(db.diaryEntries).get();
  final trainingsvorlagen = await db.select(db.workoutTemplates).get();
  final mahlzeitenvorlagen = await db.select(db.mealTemplates).get();
  final tagesvorlagen = await db.select(db.dayTemplates).get();
  final supplements = await db.select(db.supplements).get();
  final supplementLogs = await db.select(db.supplementLogs).get();
  final koerper = await db.select(db.koerperLogs).get();
  final umfaenge = await db.select(db.koerperUmfange).get();
  final verletzungen = await db.select(db.verletzungen).get();
  final cardioPlaene = await db.select(db.cardioPlans).get();
  final cardioRouten = await db.select(db.cardioRoutes).get();
  final readiness = await db.select(db.readinessChecks).get();
  final gesundheit = await db.select(db.healthDays).get();
  final tombstones = await db.select(db.syncTombstones).get();

  final sessionZeilen = <Map<String, dynamic>>[];
  for (final s in sessions) {
    final saetze =
        await (db.select(db.sessionSets)
              ..where((t) => t.sessionId.equals(s.id)))
            .get();
    sessionZeilen.add({
      'client_id': s.clientId,
      'name': s.name,
      'plan_tag': s.planTag,
      'start_ts': _iso(s.startedAt),
      'end_ts': _iso(s.endedAt),
      'notizen': s.notes,
      'feedback_json': _jsonWert(s.feedbackJson),
      'struktur_json': _jsonWert(s.strukturJson),
      'updated_at': _iso(s.updatedAt),
      'deleted_at': _iso(s.deletedAt),
      'saetze': [
        for (final x in saetze)
          {
            'client_id': x.clientId,
            'template_exercise_id': x.templateExerciseId,
            'uebung': x.exercise,
            'satz_nr': x.setNr,
            'wiederholungen': x.reps,
            'gewicht_kg': x.weightKg,
            'rpe': x.rpe,
            'dauer_s': x.durationS,
            'rest_sec': x.restSec,
            'notes': x.notes,
            'erledigt': x.done,
            'updated_at': _iso(x.updatedAt),
            'block_client_id': x.blockClientId,
            'block_typ': x.blockTyp,
            'runde': x.runde,
            'gruppe_key': x.gruppeKey,
            'satz_typ': x.satzTyp,
            'completed_at': _iso(x.completedAt),
          },
      ],
    });
  }

  final trainingsvorlagenZeilen = <Map<String, dynamic>>[];
  for (final v in trainingsvorlagen) {
    final uebungen =
        await (db.select(db.templateExercises)
              ..where((t) => t.templateId.equals(v.id))
              ..orderBy([(t) => OrderingTerm.asc(t.sortIndex)]))
            .get();
    trainingsvorlagenZeilen.add({
      'client_id': v.clientId,
      'name': v.name,
      'description': v.description,
      'focus': v.focus,
      'estimated_minutes': v.estimatedMinutes,
      'created_at': _iso(v.createdAt),
      'updated_at': _iso(v.updatedAt),
      'deleted_at': _iso(v.deletedAt),
      'uebungen': [
        for (final u in uebungen)
          {
            'name': u.name,
            'muscle_group': u.muscleGroup,
            'sort_index': u.sortIndex,
            'target_sets': u.targetSets,
            'reps_min': u.repsMin,
            'reps_max': u.repsMax,
            'weight_kg': u.weightKg,
            'rpe': u.rpe,
            'rest_sec': u.restSec,
            'notes': u.notes,
            'block_client_id': u.blockClientId,
            'block_typ': u.blockTyp,
            'block_position': u.blockPosition,
            'gruppe_key': u.gruppeKey,
            'satz_typ': u.satzTyp,
            'work_sec': u.workSec,
            'interval_sec': u.intervalSec,
            'rounds': u.rounds,
            'duration_min': u.durationMin,
            'coach_text': u.coachText,
          },
      ],
    });
  }

  final mahlzeitenvorlagenZeilen = <Map<String, dynamic>>[];
  for (final v in mahlzeitenvorlagen) {
    final items =
        await (db.select(db.mealTemplateItems)
              ..where((t) => t.templateId.equals(v.id))
              ..orderBy([(t) => OrderingTerm.asc(t.sortIndex)]))
            .get();
    mahlzeitenvorlagenZeilen.add({
      'client_id': v.clientId,
      'name': v.name,
      'mahlzeit': v.mahlzeit,
      'portionen': v.portionen,
      'anleitung': v.anleitung,
      'quelle': v.quelle,
      'ki_konfidenz': v.kiKonfidenz,
      'ki_hinweis': v.kiHinweis,
      'created_at': _iso(v.createdAt),
      'updated_at': _iso(v.updatedAt),
      'deleted_at': _iso(v.deletedAt),
      'items': [
        for (final i in items)
          {
            'food_id': i.foodId,
            'name': i.name,
            'gramm': i.gramm,
            'portion_amount': i.portionAmount,
            'portion_unit': i.portionUnit,
            'kcal': i.kcal,
            'eiweiss': i.eiweiss,
            'kohlenhydrate': i.kohlenhydrate,
            'fett': i.fett,
            'ballaststoffe': i.ballaststoffe,
            'zucker': i.zucker,
            'salz': i.salz,
            'quelle': i.quelle,
            'ki_konfidenz': i.kiKonfidenz,
            'ki_hinweis': i.kiHinweis,
            'sort_index': i.sortIndex,
          },
      ],
    });
  }

  final tagesvorlagenZeilen = <Map<String, dynamic>>[];
  for (final v in tagesvorlagen) {
    final items =
        await (db.select(db.dayTemplateItems)
              ..where((t) => t.templateId.equals(v.id))
              ..orderBy([(t) => OrderingTerm.asc(t.sortIndex)]))
            .get();
    tagesvorlagenZeilen.add({
      'client_id': v.clientId,
      'name': v.name,
      'created_at': _iso(v.createdAt),
      'updated_at': _iso(v.updatedAt),
      'deleted_at': _iso(v.deletedAt),
      'items': [
        for (final i in items)
          {
            'food_id': i.foodId,
            'mahlzeit': i.mahlzeit,
            'name': i.name,
            'gramm': i.gramm,
            'portion_amount': i.portionAmount,
            'portion_unit': i.portionUnit,
            'kcal': i.kcal,
            'eiweiss': i.eiweiss,
            'kohlenhydrate': i.kohlenhydrate,
            'fett': i.fett,
            'ballaststoffe': i.ballaststoffe,
            'zucker': i.zucker,
            'salz': i.salz,
            'sort_index': i.sortIndex,
          },
      ],
    });
  }

  return {
    'lebensmittel': [
      for (final f in lebensmittel)
        {
          'id': f.id,
          'name': f.name,
          'marke': f.marke,
          'barcode': f.barcode,
          'kcal100': f.kcal100,
          'eiweiss100': f.eiweiss100,
          'kohlen100': f.kohlen100,
          'fett100': f.fett100,
          'ballaststoffe100': f.ballaststoffe100,
          'zucker100': f.zucker100,
          'salz100': f.salz100,
          'portion_g': f.portionG,
          'portion_label': f.portionLabel,
          'quelle': f.quelle,
          'updated_at': _iso(f.updatedAt),
          'deleted_at': _iso(f.deletedAt),
        },
    ],
    'sessions': sessionZeilen,
    'cardio': [
      for (final a in cardio)
        {
          'client_id': a.clientId,
          'typ': a.typ,
          'start_ts': _iso(a.startedAt),
          'dauer_s': a.dauerS,
          'distanz_m': a.distanzM,
          'kcal': a.kcal,
          'hf_avg': a.hfAvg,
          'hf_max': a.hfMax,
          'notizen': a.notizen,
          'track': _jsonWert(a.trackJson),
          'route_client_id': a.routeClientId,
          'garmin_activity_id': a.garminActivityId,
          'updated_at': _iso(a.updatedAt),
          'deleted_at': _iso(a.deletedAt),
        },
    ],
    'tagebuch': [
      for (final e in tagebuch)
        {
          'client_id': e.clientId,
          'datum': e.tagYmd,
          'mahlzeit': e.mahlzeit,
          'name': e.name,
          'food_id': e.foodId,
          'gramm': e.gramm,
          'portion_amount': e.portionAmount,
          'portion_unit': e.portionUnit,
          'kcal': e.kcal,
          'eiweiss': e.eiweiss,
          'kohlenhydrate': e.kohlenhydrate,
          'fett': e.fett,
          'ballaststoffe': e.ballaststoffe,
          'zucker': e.zucker,
          'salz': e.salz,
          'rezept_client_id': e.rezeptClientId,
          'quelle': e.quelle,
          'ki_konfidenz': e.kiKonfidenz,
          'ki_hinweis': e.kiHinweis,
          'updated_at': _iso(e.updatedAt),
          'deleted_at': _iso(e.deletedAt),
        },
    ],
    'trainingsvorlagen': trainingsvorlagenZeilen,
    'mahlzeitenvorlagen': mahlzeitenvorlagenZeilen,
    'tagesvorlagen': tagesvorlagenZeilen,
    'supplements': [
      for (final s in supplements)
        {
          'id': s.id,
          'client_id': s.clientId,
          'name': s.name,
          'dosis_mg': s.dosisMg,
          'aktiv': s.aktiv,
          'updated_at': _iso(s.updatedAt),
          'deleted_at': _iso(s.deletedAt),
        },
    ],
    'supplementLogs': [
      for (final l in supplementLogs)
        {
          'supplement_id': l.supplementId,
          'tag_ymd': l.tagYmd,
          'genommen': l.genommen,
          'updated_at': _iso(l.updatedAt),
        },
    ],
    'koerper': [
      for (final k in koerper)
        {
          'datum': k.tagYmd,
          'gewicht_kg': k.gewichtKg,
          'wasser_ml': k.wasserMl,
          'aktualisiert': _iso(k.updatedAt),
        },
    ],
    'koerperUmfaenge': [
      for (final u in umfaenge)
        {
          'tag_ymd': u.tagYmd,
          'bauch_cm': u.bauchCm,
          'brust_cm': u.brustCm,
          'bizeps_cm': u.bizepsCm,
          'oberschenkel_cm': u.oberschenkelCm,
          'wade_cm': u.wadeCm,
          'hals_cm': u.halsCm,
          'kfa_prozent': u.kfaProzent,
          'updated_at': _iso(u.updatedAt),
        },
    ],
    'verletzungen': [
      for (final v in verletzungen)
        {
          'client_id': v.clientId,
          'bereich': v.bereich,
          'von_ymd': v.vonYmd,
          'bis_ymd': v.bisYmd,
          'notiz': v.notiz,
          'updated_at': _iso(v.updatedAt),
          'deleted_at': _iso(v.deletedAt),
        },
    ],
    'cardioPlaene': [
      for (final p in cardioPlaene)
        {
          'client_id': p.clientId,
          'name': p.name,
          'typ': p.typ,
          'tag_ymd': p.tagYmd,
          'zieldistanz_m': p.zieldistanzM,
          'zieldauer_s': p.zieldauerS,
          'intensitaet_json': _jsonWert(p.intensitaetJson),
          'status': p.status,
          'quelle': p.quelle,
          'readiness_hinweis': p.readinessHinweis,
          'created_at': _iso(p.createdAt),
          'updated_at': _iso(p.updatedAt),
          'deleted_at': _iso(p.deletedAt),
        },
    ],
    'cardioRouten': [
      for (final r in cardioRouten)
        {
          'client_id': r.clientId,
          'name': r.name,
          'profil': r.profil,
          'start_und_ziel_koordinaten': _jsonWert(r.startUndZielKoordinaten),
          'waypoints_json': _jsonWert(r.waypointsJson),
          'ziel_distanz_m': r.zielDistanzM,
          'tatsaechliche_distanz_m': r.tatsaechlicheDistanzM,
          'dauer_s': r.dauerS,
          'shape': _jsonWert(r.shape),
          'manoever_json': _jsonWert(r.manoeverJson),
          'attribution': r.attribution,
          'created_at': _iso(r.createdAt),
          'updated_at': _iso(r.updatedAt),
          'deleted_at': _iso(r.deletedAt),
        },
    ],
    'readinessChecks': [
      for (final c in readiness)
        {
          'client_id': c.clientId,
          'tag_ymd': c.tagYmd,
          'schlaf_dauer_s': c.schlafDauerS,
          'schlaf_qualitaet': c.schlafQualitaet,
          'symptome_json': _jsonWert(c.symptomeJson),
          'stress': c.stress,
          'muskelkater': c.muskelkater,
          'score': c.score,
          'empfehlung': c.empfehlung,
          'erklaerung': c.erklaerung,
          'nutzer_entscheidung': c.nutzerEntscheidung,
          'created_at': _iso(c.createdAt),
          'updated_at': _iso(c.updatedAt),
          'deleted_at': _iso(c.deletedAt),
        },
    ],
    'garminTage': [
      for (final t in gesundheit)
        {
          'datum': t.tagYmd,
          'daten_bis': t.datenBis,
          'schritte': t.schritte,
          'distanz_m': t.distanzM,
          'etagen': t.etagen,
          'kcal_aktiv': t.kcalAktiv,
          'kcal_gesamt': t.kcalGesamt,
          'kcal_ruhe': t.kcalRuhe,
          'hf_ruhe': t.hfRuhe,
          'hf_min': t.hfMin,
          'hf_max': t.hfMax,
          'stress_avg': t.stressAvg,
          'stress_max': t.stressMax,
          'body_battery_max': t.bbMax,
          'body_battery_min': t.bbMin,
          'spo2_tag': t.spo2,
          'atem_tag': t.atem,
          'hrv': t.hrv,
          'hrv_status': t.hrvStatus,
          'vo2max': t.vo2max,
          'fitness_alter': t.fitnessAlter,
          'readiness': t.readiness,
          'readiness_level': t.readinessLevel,
          'training_status': t.trainingsStatus,
          'fitness_trend': t.fitnessTrend,
          'aktualisiert': _iso(t.aktualisiert),
        },
    ],
    // Schlaf liegt lokal in derselben Tabelle wie die Garmin-Tage; nur
    // Tage mit Schlafwerten bekommen eine eigene Schlaf-Zeile.
    'garminSchlaf': [
      for (final t in gesundheit)
        if (t.schlafDauerS != null || t.schlafScore != null)
          {
            'datum': t.tagYmd,
            'dauer_s': t.schlafDauerS,
            'score': t.schlafScore,
            'qualitaet': t.schlafQualitaet,
            'tief_s': t.tiefS,
            'leicht_s': t.leichtS,
            'rem_s': t.remS,
            'wach_s': t.wachS,
            'schlaf_stress': t.schlafStress,
            'schlaf_hf': t.schlafHf,
            'spo2_nacht': t.spo2Nacht,
            'atem_nacht': t.atemNacht,
            'aktualisiert': _iso(t.aktualisiert),
          },
    ],
    // Keine lokale Tabelle (Anzeige läuft über die Server-API); die leere
    // Gruppe hält das Format zum Pull vollständig.
    'garminAktivitaeten': const <Map<String, dynamic>>[],
    'tombstones': [
      for (final t in tombstones)
        {
          'entity_type': t.entityType,
          'entity_id': t.entityId,
          'deleted_at': _iso(t.deletedAt),
        },
    ],
  };
}
