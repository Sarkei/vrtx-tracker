import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:drift/drift.dart' show OrderingTerm, Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/backup.dart';
import '../core/sync_pull.dart';
import '../data/db.dart';
import 'app_state.dart';
import 'pull_sync.dart';
import 'settings.dart';

/// Lokales JSON-Backup (C3): Export und Import ohne Konto und Server.
///
/// Der Export bildet alle lokalen Tabellen, die auch der Server-Pull
/// kennt, auf exakt das `daten`-Format von `server/src/pull-export.ts`
/// ab (Gruppen-Schlüssel und snake_case-Feldnamen der Server-Spalten).
/// Der Import spielt diese Gruppen deshalb über denselben Pfad ein wie
/// ein Server-Pull ([pullDatenEinspielen]) — inklusive der
/// F7-Konfliktregel: Ein älteres Backup überschreibt neuere lokale Daten
/// nicht, lokale Löschungen bleiben bestehen. Reine Format-Logik
/// (Validierung, Zählen, GPX) liegt in `lib/core/backup.dart`.
///
/// Format-Version 2 (Paket 2.3) ergänzt drei Gruppen, die der Server-Pull
/// nicht kennt: `trainingsplaene` (WorkoutPlans + PlanDays +
/// PlanExercises), `uebungsbibliothek` (Exercises) und `einstellungen`
/// (Einstellungen-Tabelle ohne sensible Schlüssel). Sie spielt
/// [backupZusatzgruppenEinspielen] additiv ein — mit derselben
/// F7-artigen Konfliktregel über `updated_at`, wo die Tabelle eines
/// führt. IDs im Backup sind die lokalen Datenbank-IDs; sie sind nur
/// innerhalb eines Backups konsistent (Lebensmittel-Verweise von
/// Tagebuch/Items, Supplement-Logs und Plan-Übungs-Verweise lösen über
/// sie auf, genau wie beim Pull über die Server-IDs).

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
  final pull = await pullDatenEinspielen(db, e.userId, inhalt.daten);
  // Zusatzgruppen der Format-Version 2 (in v1-Backups und im
  // Server-Konto-Export fehlen sie — dann ist das ein No-op).
  final zusatz = await backupZusatzgruppenEinspielen(db, inhalt.daten);
  final ergebnis = PullErgebnis(
    uebernommen: pull.uebernommen + zusatz.uebernommen,
    uebersprungen: pull.uebersprungen + zusatz.uebersprungen,
    loeschungen: pull.loeschungen + zusatz.loeschungen,
    serverZeit: pull.serverZeit,
  );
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
  final plaene = await db.select(db.workoutPlans).get();
  final bibliothek = await db.select(db.exercises).get();
  final einstellungenDb = await db.select(db.einstellungen).get();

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

  final planZeilen = <Map<String, dynamic>>[];
  for (final plan in plaene) {
    final tage =
        await (db.select(db.planDays)
              ..where((t) => t.planId.equals(plan.id))
              ..orderBy([(t) => OrderingTerm.asc(t.sortIndex)]))
            .get();
    final tageZeilen = <Map<String, dynamic>>[];
    for (final tag in tage) {
      final uebungen =
          await (db.select(db.planExercises)
                ..where((t) => t.dayId.equals(tag.id))
                ..orderBy([(t) => OrderingTerm.asc(t.sortIndex)]))
              .get();
      tageZeilen.add({
        'weekday': tag.weekday,
        'sort_index': tag.sortIndex,
        'label': tag.label,
        'uebungen': [
          for (final u in uebungen)
            {
              'exercise_id': u.exerciseId,
              'name': u.name,
              'sort_index': u.sortIndex,
              'sets': u.sets,
              'reps': u.reps,
              'reps_min': u.repsMin,
              'reps_max': u.repsMax,
              'weight_kg': u.weightKg,
              'rpe': u.rpe,
              'rest_sec': u.restSec,
              'notizen': u.notizen,
              'alternative_gruppe': u.alternativeGruppe,
            },
        ],
      });
    }
    planZeilen.add({
      'client_id': plan.clientId,
      'name': plan.name,
      'notizen': plan.notizen,
      'ziel': plan.ziel,
      'adaptive': plan.adaptive,
      'created_at': _iso(plan.createdAt),
      'updated_at': _iso(plan.updatedAt),
      'deleted_at': _iso(plan.deletedAt),
      'tage': tageZeilen,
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
    // Zusatzgruppen der Format-Version 2 (Paket 2.3). Die IDs sind die
    // lokalen Datenbank-IDs des Export-Geräts und lösen nur innerhalb
    // dieses Backups auf (Plan-Übungen → Übungsbibliothek).
    'trainingsplaene': planZeilen,
    'uebungsbibliothek': [
      for (final u in bibliothek)
        {
          'id': u.id,
          'client_id': u.clientId,
          'name': u.name,
          'muscle_group': u.muscleGroup,
          'equipment': u.equipment,
          'instructions': u.instructions,
          'alternatives_json': _jsonWert(u.alternativesJson),
          'is_custom': u.isCustom,
          'updated_at': _iso(u.updatedAt),
        },
    ],
    // Sensible Schlüssel (Token/Passwort/Secret …) werden nie exportiert.
    'einstellungen': [
      for (final e in einstellungenDb)
        if (!einstellungIstSensibel(e.schluessel))
          {'schluessel': e.schluessel, 'wert': e.wert},
    ],
  };
}

/* ------------------------------------------- Zusatzgruppen (Version 2) */

int? _zi(Object? v) =>
    v == null ? null : (v is int ? v : num.tryParse('$v')?.toInt());
double? _zd(Object? v) =>
    v == null ? null : (v is num ? v.toDouble() : num.tryParse('$v')?.toDouble());
String? _zt(Object? v) => v?.toString();
bool? _zb(Object? v) => v is bool ? v : null;
DateTime? _zZeit(Object? v) => v is String ? DateTime.tryParse(v) : null;

List<Map<String, dynamic>> _zListe(Object? wert) {
  if (wert is! List) return const [];
  return [
    for (final e in wert)
      if (e is Map) Map<String, dynamic>.from(e),
  ];
}

String? _zJsonText(Object? wert) {
  if (wert == null) return null;
  if (wert is String) return wert;
  return jsonEncode(wert);
}

/// Spielt die Zusatzgruppen der Backup-Version 2 additiv ein
/// (Übungsbibliothek, Trainingspläne, Einstellungen). Konfliktverhalten
/// analog F7: Eine eingehende Zeile gewinnt nur, wenn ihr `updated_at`
/// strikt neuer ist als der lokale Stand; lokale Löschungen bleiben
/// bestehen. Einstellungen haben keinen Zeitstempel und werden additiv
/// per Schlüssel übernommen (sensible Schlüssel ausgenommen). Fehlende
/// Gruppen (v1-Backup, Konto-Export) sind ein No-op.
Future<PullErgebnis> backupZusatzgruppenEinspielen(
  AppDb db,
  Map<String, dynamic> daten,
) async {
  var uebernommen = 0;
  var uebersprungen = 0;
  var loeschungen = 0;

  // 1) Übungsbibliothek: Abgleich über client_id, ersatzweise Name.
  //    Liefert die Zuordnung Backup-ID → lokale ID für Plan-Übungen.
  final uebungIds = <int, int>{};
  for (final z in _zListe(daten['uebungsbibliothek'])) {
    final name = _zt(z['name']);
    final muskel = _zt(z['muscle_group']);
    final geraet = _zt(z['equipment']);
    if (name == null || muskel == null || geraet == null) {
      uebersprungen++;
      continue;
    }
    final clientId = _zt(z['client_id']);
    Exercise? bestand;
    if (clientId != null) {
      bestand =
          await (db.select(db.exercises)
                ..where((t) => t.clientId.equals(clientId)))
              .getSingleOrNull();
    }
    bestand ??=
        await (db.select(db.exercises)..where((t) => t.name.equals(name)))
            .getSingleOrNull();
    final eingehend = _zZeit(z['updated_at']);
    if (bestand != null &&
        eingehend != null &&
        !eingehend.isAfter(bestand.updatedAt)) {
      // Lokaler Stand ist neuer oder gleich alt: nicht überschreiben.
      uebersprungen++;
      final backupId = _zi(z['id']);
      if (backupId != null) uebungIds[backupId] = bestand!.id;
      continue;
    }
    final eintrag = ExercisesCompanion.insert(
      clientId: Value(clientId),
      name: name,
      muscleGroup: muskel,
      equipment: geraet,
      instructions: Value(_zt(z['instructions'])),
      alternativesJson: Value(_zJsonText(z['alternatives_json'])),
      isCustom: Value(_zb(z['is_custom']) ?? false),
      updatedAt: Value(eingehend ?? clock.now()),
    );
    final int id;
    if (bestand == null) {
      id = await db.into(db.exercises).insert(eintrag);
    } else {
      await (db.update(
        db.exercises,
      )..where((t) => t.id.equals(bestand!.id))).write(eintrag);
      id = bestand.id;
    }
    final backupId = _zi(z['id']);
    if (backupId != null) uebungIds[backupId] = id;
    uebernommen++;
  }

  // 2) Trainingspläne mit Tagen und Übungen: Abgleich über client_id,
  //    Kindzeilen werden bei Übernahme vollständig ersetzt (wie die
  //    Sätze einer Session beim Pull).
  for (final z in _zListe(daten['trainingsplaene'])) {
    final name = _zt(z['name']);
    if (name == null) {
      uebersprungen++;
      continue;
    }
    final clientId = _zt(z['client_id']);
    WorkoutPlan? bestand;
    if (clientId != null) {
      bestand =
          await (db.select(db.workoutPlans)
                ..where((t) => t.clientId.equals(clientId)))
              .getSingleOrNull();
    }
    final eingehend = _zZeit(z['updated_at']) ?? _zZeit(z['created_at']);
    final geloeschtAm = _zZeit(z['deleted_at']);
    if (bestand == null && geloeschtAm != null) {
      // Gelöschter Plan ohne lokalen Bestand: nichts anzulegen.
      uebersprungen++;
      continue;
    }
    if (bestand != null) {
      final entscheidung = entscheideSyncKonflikt(
        eingehend: eingehend,
        bestandUpdated: bestand.updatedAt ?? bestand.createdAt,
        bestandDeleted: bestand.deletedAt,
      );
      if (entscheidung != SyncKonfliktErgebnis.speichern) {
        uebersprungen++;
        continue;
      }
    }
    final eintrag = WorkoutPlansCompanion.insert(
      clientId: Value(clientId),
      name: name,
      notizen: Value(_zt(z['notizen'])),
      ziel: Value(_zt(z['ziel'])),
      adaptive: Value(_zb(z['adaptive']) ?? true),
      createdAt: Value(_zZeit(z['created_at']) ?? clock.now()),
      updatedAt: Value(eingehend),
      deletedAt: Value(geloeschtAm),
      synced: const Value(false),
    );
    final int planId;
    if (bestand == null) {
      planId = await db.into(db.workoutPlans).insert(eintrag);
    } else {
      await (db.update(
        db.workoutPlans,
      )..where((t) => t.id.equals(bestand!.id))).write(eintrag);
      planId = bestand!.id;
      final alteTage = await (db.select(
        db.planDays,
      )..where((t) => t.planId.equals(planId))).get();
      for (final tag in alteTage) {
        await (db.delete(
          db.planExercises,
        )..where((t) => t.dayId.equals(tag.id))).go();
      }
      await (db.delete(
        db.planDays,
      )..where((t) => t.planId.equals(planId))).go();
    }
    if (geloeschtAm != null) {
      loeschungen++;
      continue;
    }
    for (final tagZeile in _zListe(z['tage'])) {
      final wochentag = _zi(tagZeile['weekday']);
      if (wochentag == null) continue;
      final tagId = await db
          .into(db.planDays)
          .insert(
            PlanDaysCompanion.insert(
              planId: planId,
              weekday: wochentag,
              sortIndex: Value(_zi(tagZeile['sort_index']) ?? 0),
              label: Value(_zt(tagZeile['label'])),
            ),
          );
      for (final u in _zListe(tagZeile['uebungen'])) {
        final uName = _zt(u['name']);
        if (uName == null) continue;
        final backupUebungId = _zi(u['exercise_id']);
        await db
            .into(db.planExercises)
            .insert(
              PlanExercisesCompanion.insert(
                dayId: tagId,
                exerciseId: Value(
                  backupUebungId == null
                      ? null
                      : uebungIds[backupUebungId],
                ),
                name: uName,
                sortIndex: _zi(u['sort_index']) ?? 0,
                sets: Value(_zi(u['sets']) ?? 3),
                reps: Value(_zi(u['reps']) ?? 10),
                repsMin: Value(_zi(u['reps_min'])),
                repsMax: Value(_zi(u['reps_max'])),
                weightKg: Value(_zd(u['weight_kg'])),
                rpe: Value(_zd(u['rpe'])),
                restSec: Value(_zi(u['rest_sec']) ?? 90),
                notizen: Value(_zt(u['notizen'])),
                alternativeGruppe: Value(_zt(u['alternative_gruppe'])),
              ),
            );
      }
    }
    uebernommen++;
  }

  // 3) Einstellungen: additiv per Schlüssel, sensible Schlüssel nie.
  for (final z in _zListe(daten['einstellungen'])) {
    final schluessel = _zt(z['schluessel']);
    final wert = _zt(z['wert']);
    if (schluessel == null || wert == null) {
      uebersprungen++;
      continue;
    }
    if (einstellungIstSensibel(schluessel)) {
      uebersprungen++;
      continue;
    }
    await db
        .into(db.einstellungen)
        .insertOnConflictUpdate(
          EinstellungenCompanion.insert(schluessel: schluessel, wert: wert),
        );
    uebernommen++;
  }

  return PullErgebnis(
    uebernommen: uebernommen,
    uebersprungen: uebersprungen,
    loeschungen: loeschungen,
  );
}
