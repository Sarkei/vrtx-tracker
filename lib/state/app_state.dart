import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:clock/clock.dart';
import '../core/util.dart';
import '../data/api.dart';
import '../data/db.dart';
import 'settings.dart';

final dbProvider = Provider<AppDb>((ref) {
  final e = ref.watch(einstellungenProvider);
  final datei = e.authModus == AuthModus.unbestimmt
      ? 'vrtx_local.sqlite'
      : e.datenbankDatei;
  final db = AppDb.offen(dateiName: datei);
  ref.onDispose(db.close);
  return db;
});

/* ------------------------------------------------------------- Garmin */

int? _i(Object? v) =>
    v == null ? null : (v is int ? v : num.tryParse('$v')?.toInt());
double? _d(Object? v) => v == null
    ? null
    : (v is num ? v.toDouble() : num.tryParse('$v')?.toDouble());
String? _t(Object? v) => v?.toString();

final garminFehlerProvider = StateProvider<String?>((ref) => null);
final syncStatusProvider = StateProvider<String>((ref) => '');

/// Übernimmt einen Garmin-Tag aus der Server-API in die lokale Datenbank.
/// Die Schlüssel entsprechen den Server-Spalten von garmin_tage und
/// garmin_schlaf; sie sind für Einzelabruf und Reihe identisch.
HealthDaysCompanion healthTagAusServer(
  Map<String, dynamic> tag,
  Map<String, dynamic>? schlaf, [
  DateTime? jetzt,
]) {
  final zeit = jetzt ?? clock.now();
  return HealthDaysCompanion.insert(
    tagYmd: _t(tag['datum']) ?? ymd(zeit),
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
    hrvStatus: Value(_t(tag['hrv_status'])),
    vo2max: Value(_d(tag['vo2max'])),
    fitnessAlter: Value(_i(tag['fitness_alter'])),
    readiness: Value(_i(tag['readiness'])),
    readinessLevel: Value(_t(tag['readiness_level'])),
    trainingsStatus: Value(_t(tag['training_status'])),
    fitnessTrend: Value(_d(tag['fitness_trend'])),
    schlafDauerS: Value(_i(schlaf?['dauer_s'])),
    schlafScore: Value(_i(schlaf?['score'])),
    schlafQualitaet: Value(_t(schlaf?['qualitaet'])),
    tiefS: Value(_i(schlaf?['tief_s'])),
    leichtS: Value(_i(schlaf?['leicht_s'])),
    remS: Value(_i(schlaf?['rem_s'])),
    wachS: Value(_i(schlaf?['wach_s'])),
    schlafStress: Value(_d(schlaf?['schlaf_stress'])),
    schlafHf: Value(_d(schlaf?['schlaf_hf'])),
    spo2Nacht: Value(_d(schlaf?['spo2_nacht'])),
    atemNacht: Value(_d(schlaf?['atem_nacht'])),
    aktualisiert: zeit,
  );
}

/// Heutiger Gesundheitswert: vom Server holen (der hält die Garmin-Verbindung),
/// in die lokale Datenbank cachen und den Ortsbestand zurückgeben.
final gesundheitHeuteProvider = FutureProvider<HealthDay?>((ref) async {
  final db = ref.watch(dbProvider);
  final api = ref.watch(apiClientProvider);
  final heute = ymd(clock.now());
  final e = ref.watch(einstellungenProvider);
  if (e.garminVerbunden && api.bereit) {
    try {
      final antwort = await api.garminTag(heute);
      final tag = antwort['tag'] as Map<String, dynamic>?;
      final schlaf = antwort['schlaf'] as Map<String, dynamic>?;
      if (tag != null) {
        await db.gesundheitTagSpeichern(
          healthTagAusServer(tag, schlaf, clock.now()),
        );
      }
    } catch (e) {
      ref.read(garminFehlerProvider.notifier).state =
          'Garmin-Daten konnten nicht aktualisiert werden. Der lokale Cache bleibt verfügbar.';
    }
  }
  final reihe = await (db.select(db.healthDays)
        ..where((t) => t.tagYmd.equals(heute)))
      .get();
  return reihe.isEmpty ? null : reihe.first;
});

/// Gesundheitsreihe der letzten 30 Tage aus der Ortsdatenbank.
final gesundheitReiheProvider = StreamProvider<List<HealthDay>>((ref) {
  final db = ref.watch(dbProvider);
  final von = ymd(clock.now().subtract(const Duration(days: 365)));
  final query = db.select(db.healthDays)
    ..where((t) => t.tagYmd.isBiggerOrEqualValue(von))
    ..orderBy([(t) => OrderingTerm.asc(t.tagYmd)]);
  return query.watch();
});

/// Gemessener Alltagverbrauch: Durchschnitt der Gesamt-Kalorien
/// vollständiger Vergangenheitstage (ohne heute) aus der lokalen Datenbank.
/// Null, solange weniger als drei Messwerte vorliegen. Grundlage für das
/// dynamische Kalorienziel; ohne Messung greift die Mifflin-Schätzung.
final umsatzMessungProvider = StreamProvider<double?>((ref) {
  final db = ref.watch(dbProvider);
  final heute = ymd(clock.now());
  final query = db.select(db.healthDays)
    ..where((t) =>
        t.tagYmd.isSmallerThanValue(heute) & t.kcalGesamt.isBiggerThanValue(0))
    ..orderBy([(t) => OrderingTerm.desc(t.tagYmd)])
    ..limit(7);
  return query.watch().map((tage) {
    if (tage.length < 3) return null;
    final summe = tage.fold<double>(0, (s, tag) => s + (tag.kcalGesamt ?? 0));
    return summe / tage.length;
  });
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
      final tage = await (db.select(db.planDays)
            ..where((t) => t.planId.equals(plan.id)))
          .get();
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
    ..where((t) => t.deletedAt.isNull())
    ..orderBy([(t) => OrderingTerm.desc(t.startedAt)])
    ..limit(100);
  return query.watch();
});

/* ------------------------------------------- Bibliothek und Vorlagen */

final uebungenProvider = StreamProvider<List<Exercise>>((ref) async* {
  final db = ref.watch(dbProvider);
  await db.standardbibliothekSeed();
  final query = db.select(db.exercises)
    ..orderBy([(t) => OrderingTerm.asc(t.name)]);
  yield* query.watch();
});

class VorlageMitUebungen {
  final WorkoutTemplate vorlage;
  final List<TemplateExercise> uebungen;
  const VorlageMitUebungen(this.vorlage, this.uebungen);
}

final trainingsVorlagenProvider =
    StreamProvider<List<VorlageMitUebungen>>((ref) async* {
  final db = ref.watch(dbProvider);
  final query = db.select(db.workoutTemplates)
    ..where((t) => t.deletedAt.isNull())
    ..orderBy([(t) => OrderingTerm.desc(t.updatedAt)]);
  await for (final vorlagen in query.watch()) {
    final ergebnis = <VorlageMitUebungen>[];
    for (final vorlage in vorlagen) {
      final uebungen = await (db.select(db.templateExercises)
            ..where((t) => t.templateId.equals(vorlage.id))
            ..orderBy([(t) => OrderingTerm.asc(t.sortIndex)]))
          .get();
      ergebnis.add(VorlageMitUebungen(vorlage, uebungen));
    }
    yield ergebnis;
  }
});

final aktiveSessionProvider = StreamProvider<WorkoutSession?>((ref) {
  final db = ref.watch(dbProvider);
  final query = db.select(db.workoutSessions)
    ..where((t) => t.endedAt.isNull() & t.deletedAt.isNull())
    ..orderBy([(t) => OrderingTerm.desc(t.startedAt)])
    ..limit(1);
  return query.watchSingleOrNull();
});

final sessionSetsProvider =
    StreamProvider.family<List<SessionSet>, int>((ref, id) {
  final db = ref.watch(dbProvider);
  final query = db.select(db.sessionSets)
    ..where((t) => t.sessionId.equals(id))
    ..orderBy([(t) => OrderingTerm.asc(t.id)]);
  return query.watch();
});

class MahlzeitVorlageMitItems {
  final MealTemplate vorlage;
  final List<MealTemplateItem> items;
  const MahlzeitVorlageMitItems(this.vorlage, this.items);
}

final mahlzeitenVorlagenProvider =
    StreamProvider<List<MahlzeitVorlageMitItems>>((ref) async* {
  final db = ref.watch(dbProvider);
  final query = db.select(db.mealTemplates)
    ..where((t) => t.deletedAt.isNull())
    ..orderBy([(t) => OrderingTerm.asc(t.name)]);
  await for (final vorlagen in query.watch()) {
    final ergebnis = <MahlzeitVorlageMitItems>[];
    for (final vorlage in vorlagen) {
      final items = await (db.select(db.mealTemplateItems)
            ..where((t) => t.templateId.equals(vorlage.id))
            ..orderBy([(t) => OrderingTerm.asc(t.sortIndex)]))
          .get();
      ergebnis.add(MahlzeitVorlageMitItems(vorlage, items));
    }
    yield ergebnis;
  }
});

/* ------------------------------------------------------------- Sync */

/// Schiebt noch nicht gesicherte Daten als Sicherung auf den eigenen Server.
/// Fehler werden im Sync-Status sichtbar; lokale Daten bleiben nutzbar.
Future<void> _pushBestandSync(WidgetRef ref) async {
  final db = ref.read(dbProvider);
  final api = ref.read(apiClientProvider);
  if (!api.bereit) return;

  final sessionen = await (db.select(db.workoutSessions)
        ..where((t) => t.synced.equals(false)))
      .get();
  if (sessionen.isNotEmpty) {
    final daten = <Map<String, dynamic>>[];
    for (final s in sessionen) {
      final saetze = await (db.select(db.sessionSets)
            ..where((t) => t.sessionId.equals(s.id)))
          .get();
      daten.add({
        'clientId': s.clientId,
        'name': s.name,
        'planTag': s.planTag,
        'startIso': s.startedAt.toIso8601String(),
        'endIso': s.endedAt?.toIso8601String(),
        'dauerS': s.endedAt?.difference(s.startedAt).inSeconds,
        'notizen': s.notes,
        'feedbackJson': s.feedbackJson,
        'updatedIso': s.updatedAt?.toIso8601String(),
        'saetze': saetze
            .map((x) => {
                  'clientId': x.clientId,
                  'uebung': x.exercise,
                  'satzNr': x.setNr,
                  'wiederholungen': x.reps,
                  'gewichtKg': x.weightKg,
                  'rpe': x.rpe,
                  'dauerS': x.durationS,
                  'erledigt': x.done,
                  'templateExerciseId': x.templateExerciseId,
                  'restSec': x.restSec,
                  'notes': x.notes,
                  'updatedIso': x.updatedAt?.toIso8601String(),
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
    } on ApiException catch (e) {
      ref.read(syncStatusProvider.notifier).state = e.meldung;
      return;
    }
  }

  final cardio = await (db.select(db.cardioActivities)
        ..where((t) => t.synced.equals(false)))
      .get();
  if (cardio.isNotEmpty) {
    final daten = cardio
        .map((a) => {
              'clientId': a.clientId,
              'typ': a.typ,
              'startIso': a.startedAt.toIso8601String(),
              'dauerS': a.dauerS,
              'distanzM': a.distanzM,
              'kcal': a.kcal,
              'hfAvg': a.hfAvg,
              'hfMax': a.hfMax,
              'notizen': a.notizen,
              'updatedIso': a.updatedAt?.toIso8601String(),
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
    } on ApiException catch (e) {
      ref.read(syncStatusProvider.notifier).state = e.meldung;
      return;
    }
  }

  final eintraege = await (db.select(db.diaryEntries)
        ..where((t) => t.synced.equals(false)))
      .get();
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
              'foodId': e.foodId,
              'portionAmount': e.portionAmount,
              'portionUnit': e.portionUnit,
              'ballaststoffe': e.ballaststoffe,
              'zucker': e.zucker,
              'salz': e.salz,
              'updatedIso': e.updatedAt?.toIso8601String(),
            })
        .toList();
    try {
      await api.pushErnaehrung(daten);
      for (final e in eintraege) {
        await (db.update(db.diaryEntries)..where((t) => t.id.equals(e.id)))
            .write(const DiaryEntriesCompanion(synced: Value(true)));
      }
    } on ApiException catch (e) {
      ref.read(syncStatusProvider.notifier).state = e.meldung;
      return;
    }
  }
}

Future<void> pushUngesichert(WidgetRef ref) async {
  ref.read(syncStatusProvider.notifier).state = '';
  await _pushBestandSync(ref);
  final db = ref.read(dbProvider);
  final api = ref.read(apiClientProvider);
  if (!api.bereit) return;

  final vorlagen = await (db.select(db.workoutTemplates)
        ..where((t) => t.synced.equals(false) & t.deletedAt.isNull()))
      .get();
  if (vorlagen.isNotEmpty) {
    try {
      final daten = <Map<String, dynamic>>[];
      for (final v in vorlagen) {
        final uebungen = await (db.select(db.templateExercises)
              ..where((t) => t.templateId.equals(v.id))
              ..orderBy([(t) => OrderingTerm.asc(t.sortIndex)]))
            .get();
        daten.add({
          'clientId': v.clientId,
          'name': v.name,
          'description': v.description,
          'focus': v.focus,
          'estimatedMinutes': v.estimatedMinutes,
          'updatedIso': v.updatedAt.toIso8601String(),
          'uebungen': uebungen
              .map((u) => {
                    'name': u.name,
                    'muscleGroup': u.muscleGroup,
                    'sortIndex': u.sortIndex,
                    'targetSets': u.targetSets,
                    'repsMin': u.repsMin,
                    'repsMax': u.repsMax,
                    'weightKg': u.weightKg,
                    'rpe': u.rpe,
                    'restSec': u.restSec,
                    'notes': u.notes,
                  })
              .toList(),
        });
      }
      await api.pushTrainingsVorlagen(daten);
      for (final v in vorlagen) {
        await (db.update(db.workoutTemplates)..where((t) => t.id.equals(v.id)))
            .write(const WorkoutTemplatesCompanion(synced: Value(true)));
      }
    } on ApiException catch (e) {
      ref.read(syncStatusProvider.notifier).state = e.meldung;
    }
  }

  final mahlzeiten = await (db.select(db.mealTemplates)
        ..where((t) => t.synced.equals(false) & t.deletedAt.isNull()))
      .get();
  if (mahlzeiten.isNotEmpty) {
    try {
      final daten = <Map<String, dynamic>>[];
      for (final v in mahlzeiten) {
        final items = await (db.select(db.mealTemplateItems)
              ..where((t) => t.templateId.equals(v.id))
              ..orderBy([(t) => OrderingTerm.asc(t.sortIndex)]))
            .get();
        daten.add({
          'clientId': v.clientId,
          'name': v.name,
          'mahlzeit': v.mahlzeit,
          'updatedIso': v.updatedAt.toIso8601String(),
          'items': items
              .map((i) => {
                    'name': i.name,
                    'gramm': i.gramm,
                    'portionAmount': i.portionAmount,
                    'portionUnit': i.portionUnit,
                    'kcal': i.kcal,
                    'eiweiss': i.eiweiss,
                    'kohlenhydrate': i.kohlenhydrate,
                    'fett': i.fett,
                    'ballaststoffe': i.ballaststoffe,
                    'zucker': i.zucker,
                    'salz': i.salz,
                    'sortIndex': i.sortIndex,
                  })
              .toList(),
        });
      }
      await api.pushMahlzeitenVorlagen(daten);
      for (final v in mahlzeiten) {
        await (db.update(db.mealTemplates)..where((t) => t.id.equals(v.id)))
            .write(const MealTemplatesCompanion(synced: Value(true)));
      }
    } on ApiException catch (e) {
      ref.read(syncStatusProvider.notifier).state = e.meldung;
    }
  }

  final loeschungen = await (db.select(db.syncTombstones)
        ..where((t) => t.synced.equals(false)))
      .get();
  if (loeschungen.isNotEmpty) {
    try {
      await api.pushSyncLoeschungen(loeschungen
          .map((t) => {
                'entityType': t.entityType,
                'entityId': t.entityId,
                'deletedIso': t.deletedAt.toIso8601String(),
              })
          .toList());
      for (final t in loeschungen) {
        await (db.update(db.syncTombstones)
              ..where((x) =>
                  x.entityType.equals(t.entityType) &
                  x.entityId.equals(t.entityId)))
            .write(const SyncTombstonesCompanion(synced: Value(true)));
      }
    } on ApiException catch (e) {
      ref.read(syncStatusProvider.notifier).state = e.meldung;
    }
  }
  if (ref.read(syncStatusProvider).isEmpty) {
    ref.read(syncStatusProvider.notifier).state =
        'Lokale Daten sind synchronisiert.';
  }
}

/* --------------------------------------------------------- Ernährung */

final tagebuchProvider =
    StreamProvider.family<List<DiaryEntry>, String>((ref, tagYmd) {
  final db = ref.watch(dbProvider);
  final query = db.select(db.diaryEntries)
    ..where((t) => t.tagYmd.equals(tagYmd) & t.deletedAt.isNull())
    ..orderBy([(t) => OrderingTerm.asc(t.id)]);
  return query.watch();
});

/* ------------------------------------------------------------ Cardio */

final cardioVerlaufProvider = StreamProvider<List<CardioActivity>>((ref) {
  final db = ref.watch(dbProvider);
  final query = db.select(db.cardioActivities)
    ..where((t) => t.deletedAt.isNull())
    ..orderBy([(t) => OrderingTerm.desc(t.startedAt)]);
  return query.watch();
});

final koerperProvider = StreamProvider<KoerperLog?>((ref) {
  final db = ref.watch(dbProvider);
  final heute = ymd(clock.now());
  final query = db.select(db.koerperLogs)..where((t) => t.tagYmd.equals(heute));
  return query.watchSingleOrNull();
});
