import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/util.dart';
import '../data/api.dart';
import '../data/db.dart';
import 'settings.dart';

final dbProvider = Provider<AppDb>((ref) {
  final db = AppDb.offen();
  ref.onDispose(db.close);
  return db;
});

/* ------------------------------------------------------------- Garmin */

int? _i(Object? v) => v == null ? null : (v is int ? v : num.tryParse('$v')?.toInt());
double? _d(Object? v) =>
    v == null ? null : (v is num ? v.toDouble() : num.tryParse('$v')?.toDouble());
String? _t(Object? v) => v == null ? null : v.toString();

/// Heutiger Gesundheitswert: vom Server holen (der hält die Garmin-Verbindung),
/// in die lokale Datenbank cachen und den Ortsbestand zurückgeben.
final gesundheitHeuteProvider = FutureProvider<HealthDay?>((ref) async {
  final db = ref.watch(dbProvider);
  final api = ref.watch(apiClientProvider);
  final heute = ymd(DateTime.now());
  try {
    final antwort = await api.garminTag(heute);
    final tag = antwort['tag'] as Map<String, dynamic>?;
    final schlaf = antwort['schlaf'] as Map<String, dynamic>?;
    if (tag != null) {
      final eintrag = HealthDaysCompanion.insert(
        tagYmd: Value(heute),
        datenBis: Value(_t(tag['daten_bis'])),
        schritte: Value(_i(tag['schritte'])),
        distanzM: Value(_i(tag['distanz_m'])),
        etagen: Value(_i(tag['etagen'])),
        kcalAktiv: Value(_i(tag['kcal_aktiv'])),
        kcalGesamt: Value(_i(tag['kcal_gesamt'])),
        kcalRuhe: Value(_i(tag['kcal_ruhe'])),
        hfRuhe: Value(_i(tag['hf_ruhe'])),
        hfMin: Value(_i(tag['hf_min'])),
        hfMax: Value(_i(tag['hf_max'])),
        stressAvg: Value(_i(tag['stress_avg'])),
        stressMax: Value(_i(tag['stress_max'])),
        bbMax: Value(_i(tag['body_battery_max'])),
        bbMin: Value(_i(tag['body_battery_min'])),
        spo2: Value(_d(tag['spo2_tag'])),
        atem: Value(_d(tag['atem_tag'])),
        hrv: Value(_d(tag['hrv'])),
        vo2max: Value(_d(tag['vo2max'])),
        fitnessAlter: Value(_i(tag['fitness_alter'])),
        readiness: Value(_i(tag['readiness'])),
        readinessLevel: Value(_t(tag['readiness_level'])),
        trainingsStatus: Value(_t(tag['training_status'])),
        schlafDauerS: Value(_i(schlaf?['dauer_s'])),
        schlafScore: Value(_i(schlaf?['score'])),
        tiefS: Value(_i(schlaf?['tief_s'])),
        leichtS: Value(_i(schlaf?['leicht_s'])),
        remS: Value(_i(schlaf?['rem_s'])),
        wachS: Value(_i(schlaf?['wach_s'])),
        spo2Nacht: Value(_d(schlaf?['spo2_nacht'])),
        atemNacht: Value(_d(schlaf?['atem_nacht'])),
        aktualisiert: Value(DateTime.now()),
      );
      await db.gesundheitTagSpeichern(eintrag);
    }
  } catch (_) {
    /* Offline: Ortsbestand zeigen. */
  }
  final reihe =
      await (db.select(db.healthDays)..where((t) => t.tagYmd.equals(heute))).get();
  return reihe.isEmpty ? null : reihe.first;
});

/// Gesundheitsreihe der letzten 30 Tage aus der Ortsdatenbank.
final gesundheitReiheProvider = StreamProvider<List<HealthDay>>((ref) {
  final db = ref.watch(dbProvider);
  final von = ymd(DateTime.now().subtract(const Duration(days: 30)));
  final query = db.select(db.healthDays)
    ..where((t) => t.tagYmd.isBiggerOrEqualValue(von))
    ..orderBy([(t) => OrderingTerm.asc(t.tagYmd)]);
  return query.watch();
});

/* --------------------------------------------------------- Trainings */

class PlanMitTagen {
  final WorkoutPlan plan;
  final List<PlanDay> tage;
  PlanMitTagen(this.plan, this.tage);
}

final plaeneProvider = StreamProvider<List<PlanMitTagen>>((ref) {
  final db = ref.watch(dbProvider);
  return db.select(db.workoutPlans).watch().asyncMap((plaene) async {
    final ergebnis = <PlanMitTagen>[];
    for (final plan in plaene) {
      final tage =
          await (db.select(db.planDays)..where((t) => t.planId.equals(plan.id))).get();
      ergebnis.add(PlanMitTagen(plan, tage));
    }
    return ergebnis;
  });
});

final planUebungenProvider =
    FutureProvider.family<List<PlanExercise>, int>((ref, dayId) async {
  final db = ref.watch(dbProvider);
  final query = db.select(db.planExercises)
    ..where((t) => t.dayId.equals(dayId))
    ..orderBy([(t) => OrderingTerm.asc(t.sortIndex)]);
  return query.get();
});

final sessionsVerlaufProvider = StreamProvider<List<WorkoutSession>>((ref) {
  final db = ref.watch(dbProvider);
  final query = db.select(db.workoutSessions)
    ..orderBy([(t) => OrderingTerm.desc(t.startedAt)])
    ..limit(100);
  return query.watch();
});

/* ------------------------------------------------------------- Sync */

/// Schiebt noch nicht gesicherte Daten als Sicherung auf den eigenen Server.
/// Läuft still: Fehler stören die lokale Nutzung nicht.
Future<void> pushUngesichert(WidgetRef ref) async {
  final db = ref.read(dbProvider);
  final api = ref.read(apiClientProvider);
  if (!api.bereit) return;

  final sessionen =
      await (db.select(db.workoutSessions)..where((t) => t.synced.equals(false))).get();
  if (sessionen.isNotEmpty) {
    final daten = <Map<String, dynamic>>[];
    for (final s in sessionen) {
      final saetze =
          await (db.select(db.sessionSets)..where((t) => t.sessionId.equals(s.id))).get();
      daten.add({
        'clientId': s.clientId,
        'name': s.name,
        'planTag': s.planTag,
        'startIso': s.startedAt.toIso8601String(),
        'endIso': s.endedAt?.toIso8601String(),
        'dauerS': s.endedAt?.difference(s.startedAt).inSeconds,
        'notizen': s.notes,
        'saetze': saetze
            .map((x) => {
                  'uebung': x.exercise,
                  'satzNr': x.setNr,
                  'wiederholungen': x.reps,
                  'gewichtKg': x.weightKg,
                  'rpe': x.rpe,
                  'erledigt': x.done,
                })
            .toList(),
      });
    }
    try {
      await api.pushTraining(daten);
      for (final s in sessionen) {
        await (db.update(db.workoutSessions)..where((t) => t.id.equals(s.id)))
            .write(const WorkoutSessionsCompanion(synced: Value(true)));
      }
    } on ApiException {
      return;
    }
  }

  final cardio =
      await (db.select(db.cardioActivities)..where((t) => t.synced.equals(false))).get();
  if (cardio.isNotEmpty) {
    final daten = cardio
        .map((a) => {
              'clientId': a.clientId,
              'typ': a.typ,
              'startIso': a.startedAt.toIso8601String(),
              'dauerS': a.dauerS,
              'distanzM': a.distanzM,
              'kcal': a.kcal,
              'notizen': a.notizen,
              'track': a.trackJson == null
                  ? <List<double>>[]
                  : (jsonDecode(a.trackJson!) as List)
                      .map((e) => (e as List)
                          .map((n) => (n as num).toDouble())
                          .toList())
                      .toList(),
            })
        .toList();
    try {
      await api.pushCardio(daten);
      for (final a in cardio) {
        await (db.update(db.cardioActivities)..where((t) => t.id.equals(a.id)))
            .write(const CardioActivitiesCompanion(synced: Value(true)));
      }
    } on ApiException {
      return;
    }
  }

  final eintraege =
      await (db.select(db.diaryEntries)..where((t) => t.synced.equals(false))).get();
  if (eintraege.isNotEmpty) {
    final daten = eintraege
        .map((e) => {
              'clientId': e.clientId,
              'datum': e.tagYmd,
              'mahlzeit': e.mahlzeit,
              'name': e.name,
              'gramm': e.gramm,
              'kcal': e.kcal,
              'eiweiss': e.eiweiss,
              'kohlenhydrate': e.kohlenhydrate,
              'fett': e.fett,
            })
        .toList();
    try {
      await api.pushErnaehrung(daten);
      for (final e in eintraege) {
        await (db.update(db.diaryEntries)..where((t) => t.id.equals(e.id)))
            .write(const DiaryEntriesCompanion(synced: Value(true)));
      }
    } on ApiException {
      return;
    }
  }
}

/* --------------------------------------------------------- Ernährung */

final tagebuchProvider =
    StreamProvider.family<List<DiaryEntry>, String>((ref, tagYmd) {
  final db = ref.watch(dbProvider);
  final query = db.select(db.diaryEntries)
    ..where((t) => t.tagYmd.equals(tagYmd))
    ..orderBy([(t) => OrderingTerm.asc(t.id)]);
  return query.watch();
});

/* ------------------------------------------------------------ Cardio */

final cardioVerlaufProvider = StreamProvider<List<CardioActivity>>((ref) {
  final db = ref.watch(dbProvider);
  final query = db.select(db.cardioActivities)
    ..orderBy([(t) => OrderingTerm.desc(t.startedAt)]);
  return query.watch();
});

final koerperProvider = StreamProvider<KoerperLog?>((ref) {
  final db = ref.watch(dbProvider);
  final heute = ymd(DateTime.now());
  final query = db.select(db.koerperLogs)..where((t) => t.tagYmd.equals(heute));
  return query.watchSingleOrNull();
});
