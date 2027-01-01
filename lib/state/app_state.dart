import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:clock/clock.dart';

import '../core/pr_verlauf.dart';
import '../core/trainingslast.dart';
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
  final datum = datumKurz(tag['datum']);
  if (datum == null) {
    throw FormatException('Ungültiges Garmin-Datum', tag['datum']);
  }
  return HealthDaysCompanion.insert(
    tagYmd: datum,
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
      ref.read(garminFehlerProvider.notifier).state = 'Der heutige Serverstand konnte nicht geladen werden. Gespeicherte lokale Werte bleiben sichtbar.';
    }
  }
  final reihe = await (db.select(
    db.healthDays,
  )..where((t) => t.tagYmd.equals(heute))).get();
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
    ..where(
      (t) =>
          t.tagYmd.isSmallerThanValue(heute) &
          t.kcalGesamt.isBiggerThanValue(0),
    )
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
      final tage = await (db.select(
        db.planDays,
      )..where((t) => t.planId.equals(plan.id))).get();
      ergebnis.add(PlanMitTagen(plan, tage));
    }
    return ergebnis;
  });
});

final planUebungenProvider = FutureProvider.family<List<PlanExercise>, int>((
  ref,
  dayId,
) async {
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
    ..orderBy([(t) => OrderingTerm.desc(t.startedAt)]);
  return query.watch();
});

/// Trainingslast aus erledigten Sätzen nicht gelöschter Sessions.
/// Der Sessions-Provider liefert Startzeit und Löschstatus und
/// invalidiert die Auswertung bei Änderungen. F10: Geladen werden nur
/// Sätze der Sessions im Auswertungsfenster [von, heute] (Filter über
/// die Session-IDs, weil session_sets kein eigenes Datum trägt);
/// trainingslastBerechnen wendet dasselbe Fenster ohnehin an und
/// zählt die Ausschlüsse, das Ergebnis bleibt daher unverändert.
final trainingslastProvider = StreamProvider.family<TrainingslastDaten, int>((
  ref,
  tage,
) {
  final db = ref.watch(dbProvider);
  final sessions =
      ref.watch(sessionsVerlaufProvider).valueOrNull ??
      const <WorkoutSession>[];
  final jetzt = clock.now().toLocal();
  final heute = DateTime(jetzt.year, jetzt.month, jetzt.day);
  final von = heute.subtract(Duration(days: tage - 1));
  final ende = heute.add(const Duration(days: 1));
  // Dasselbe Fenster wie in trainingslastBerechnen (lokale Kalendertage,
  // von/bis einschließlich): nur Sessions mit Start in [von, ende).
  final fensterSessions = [
    for (final session in sessions)
      if (!session.startedAt.toLocal().isBefore(von) &&
          session.startedAt.toLocal().isBefore(ende))
        session,
  ];
  final sessionNachId = {
    for (final session in fensterSessions) session.id: session,
  };
  final query = db.select(db.sessionSets);
  if (sessionNachId.isEmpty) {
    // Kein Treffer möglich; -1 ist keine vergebene Session-ID
    // (autoIncrement ab 1). isIn mit leerer Liste wird vermieden.
    query.where((t) => t.sessionId.equals(-1));
  } else {
    query.where((t) => t.sessionId.isIn(sessionNachId.keys));
  }
  return query.watch().map((sets) {
    return trainingslastBerechnen(
      [
        for (final satz in sets)
          TrainingslastSatz(
            sessionId: satz.sessionId,
            startedAt: sessionNachId[satz.sessionId]!.startedAt,
            done: satz.done,
            gewichtKg: satz.weightKg,
            wiederholungen: satz.reps,
          ),
      ],
      von: von,
      bis: heute,
    );
  });
});

/// PR-Historien pro Übung (C6) aus allen nicht gelöschten Sessions.
/// Wie bei der Trainingslast (C5) werden die Sätze in einer Abfrage über
/// die Session-IDs geladen (session_sets trägt kein eigenes Datum; das
/// Tagesdatum kommt aus startedAt der Session). Die Aggregation selbst
/// liegt als reine Funktion in `pr_verlauf.dart`.
final prHistorienProvider = StreamProvider<Map<String, PrHistorie>>((ref) {
  final db = ref.watch(dbProvider);
  final sessions =
      ref.watch(sessionsVerlaufProvider).valueOrNull ??
      const <WorkoutSession>[];
  final sessionNachId = {for (final session in sessions) session.id: session};
  final query = db.select(db.sessionSets);
  if (sessionNachId.isEmpty) {
    query.where((t) => t.sessionId.equals(-1));
  } else {
    query.where((t) => t.sessionId.isIn(sessionNachId.keys));
  }
  return query.watch().map((sets) {
    return prHistorienBerechnen([
      for (final satz in sets)
        PrSatzEintrag(
          uebung: satz.exercise,
          startedAt: sessionNachId[satz.sessionId]!.startedAt,
          done: satz.done,
          gewichtKg: satz.weightKg,
          wiederholungen: satz.reps,
        ),
    ]);
  });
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

final trainingsVorlagenProvider = StreamProvider<List<VorlageMitUebungen>>((
  ref,
) async* {
  final db = ref.watch(dbProvider);
  final query = db.select(db.workoutTemplates)
    ..where((t) => t.deletedAt.isNull())
    ..orderBy([(t) => OrderingTerm.desc(t.updatedAt)]);
  await for (final vorlagen in query.watch()) {
    final ergebnis = <VorlageMitUebungen>[];
    for (final vorlage in vorlagen) {
      final uebungen =
          await (db.select(db.templateExercises)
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

final sessionSetsProvider = StreamProvider.family<List<SessionSet>, int>((
  ref,
  id,
) {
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
          final items =
              await (db.select(db.mealTemplateItems)
                    ..where((t) => t.templateId.equals(vorlage.id))
                    ..orderBy([(t) => OrderingTerm.asc(t.sortIndex)]))
                  .get();
          ergebnis.add(MahlzeitVorlageMitItems(vorlage, items));
        }
        yield ergebnis;
      }
    });

class TagesvorlageMitItems {
  final DayTemplate vorlage;
  final List<DayTemplateItem> items;
  const TagesvorlageMitItems(this.vorlage, this.items);
}

final tagesvorlagenProvider = StreamProvider<List<TagesvorlageMitItems>>((
  ref,
) async* {
  final db = ref.watch(dbProvider);
  final query = db.select(db.dayTemplates)
    ..where((t) => t.deletedAt.isNull())
    ..orderBy([(t) => OrderingTerm.asc(t.name)]);
  await for (final vorlagen in query.watch()) {
    final ergebnis = <TagesvorlageMitItems>[];
    for (final vorlage in vorlagen) {
      final items =
          await (db.select(db.dayTemplateItems)
                ..where((t) => t.templateId.equals(vorlage.id))
                ..orderBy([(t) => OrderingTerm.asc(t.sortIndex)]))
              .get();
      ergebnis.add(TagesvorlageMitItems(vorlage, items));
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

  final sessionen = await (db.select(
    db.workoutSessions,
  )..where((t) => t.synced.equals(false))).get();
  if (sessionen.isNotEmpty) {
    final daten = <Map<String, dynamic>>[];
    for (final s in sessionen) {
      final saetze = await (db.select(
        db.sessionSets,
      )..where((t) => t.sessionId.equals(s.id))).get();
      daten.add({
        'clientId': s.clientId,
        'name': s.name,
        'planTag': s.planTag,
        'startIso': s.startedAt.toIso8601String(),
        'endIso': s.endedAt?.toIso8601String(),
        'dauerS': s.endedAt?.difference(s.startedAt).inSeconds,
        'notizen': s.notes,
        'feedbackJson': s.feedbackJson,
        'strukturJson': s.strukturJson,
        'updatedIso': s.updatedAt?.toIso8601String(),
        'saetze': saetze
            .map(
              (x) => {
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
                'blockClientId': x.blockClientId,
                'blockTyp': x.blockTyp,
                'runde': x.runde,
                'gruppeKey': x.gruppeKey,
                'satzTyp': x.satzTyp,
                'completedIso': x.completedAt?.toIso8601String(),
              },
            )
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

  final cardio = await (db.select(
    db.cardioActivities,
  )..where((t) => t.synced.equals(false))).get();
  if (cardio.isNotEmpty) {
    final daten = cardio
        .map(
          (a) => {
            'clientId': a.clientId,
            'typ': a.typ,
            'startIso': a.startedAt.toIso8601String(),
            'dauerS': a.dauerS,
            'distanzM': a.distanzM,
            'kcal': a.kcal,
            'hfAvg': a.hfAvg,
            'hfMax': a.hfMax,
            'routeClientId': a.routeClientId,
            'garminActivityId': a.garminActivityId,
            'notizen': a.notizen,
            'updatedIso': a.updatedAt?.toIso8601String(),
            'track': a.trackJson == null
                ? <List<double>>[]
                : (jsonDecode(a.trackJson!) as List)
                      .map(
                        (e) => (e as List)
                            .map((n) => (n as num).toDouble())
                            .toList(),
                      )
                      .toList(),
          },
        )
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

  final supplementListe = await (db.select(
    db.supplements,
  )..where((t) => t.synced.equals(false))).get();
  final supplementLogs = await (db.select(
    db.supplementLogs,
  )..where((t) => t.synced.equals(false))).get();
  if (supplementListe.isNotEmpty || supplementLogs.isNotEmpty) {
    final namen = {for (final x in supplementListe) x.id: x.clientId};
    try {
      await api.pushSupplements({
        'supplements': supplementListe
            .map(
              (x) => {
                'clientId': x.clientId,
                'name': x.name,
                'dosisMg': x.dosisMg,
                'aktiv': x.aktiv,
                'geloescht': x.deletedAt != null,
                'updatedIso': x.updatedAt.toIso8601String(),
              },
            )
            .toList(),
        'logs': supplementLogs
            .where((x) => namen.containsKey(x.supplementId))
            .map(
              (x) => {
                'supplementClientId': namen[x.supplementId],
                'tagYmd': x.tagYmd,
                'genommen': x.genommen,
                'updatedIso': x.updatedAt.toIso8601String(),
              },
            )
            .toList(),
      });
      for (final x in supplementListe) {
        await (db.update(db.supplements)..where((t) => t.id.equals(x.id)))
            .write(const SupplementsCompanion(synced: Value(true)));
      }
      for (final x in supplementLogs) {
        await (db.update(db.supplementLogs)..where(
              (t) =>
                  t.supplementId.equals(x.supplementId) &
                  t.tagYmd.equals(x.tagYmd),
            ))
            .write(const SupplementLogsCompanion(synced: Value(true)));
      }
    } on ApiException catch (e) {
      ref.read(syncStatusProvider.notifier).state = e.meldung;
      return;
    }
  }

  final umfaenge = await (db.select(
    db.koerperUmfange,
  )..where((t) => t.synced.equals(false))).get();
  if (umfaenge.isNotEmpty) {
    try {
      await api.pushUmfaenge(
        umfaenge
            .map(
              (u) => {
                'tagYmd': u.tagYmd,
                'bauchCm': u.bauchCm,
                'brustCm': u.brustCm,
                'bizepsCm': u.bizepsCm,
                'oberschenkelCm': u.oberschenkelCm,
                'wadeCm': u.wadeCm,
                'halsCm': u.halsCm,
                'kfaProzent': u.kfaProzent,
                'updatedIso': u.updatedAt.toIso8601String(),
              },
            )
            .toList(),
      );
      for (final u in umfaenge) {
        await (db.update(db.koerperUmfange)
              ..where((t) => t.tagYmd.equals(u.tagYmd)))
            .write(const KoerperUmfangeCompanion(synced: Value(true)));
      }
    } on ApiException catch (e) {
      ref.read(syncStatusProvider.notifier).state = e.meldung;
      return;
    }
  }

  final verletzungen = await (db.select(
    db.verletzungen,
  )..where((t) => t.synced.equals(false))).get();
  if (verletzungen.isNotEmpty) {
    try {
      await api.pushVerletzungen(
        verletzungen
            .map(
              (v) => {
                'clientId': v.clientId,
                'bereich': v.bereich,
                'vonYmd': v.vonYmd,
                'bisYmd': v.bisYmd,
                'notiz': v.notiz,
                'geloescht': v.deletedAt != null,
                'updatedIso': v.updatedAt.toIso8601String(),
              },
            )
            .toList(),
      );
      for (final v in verletzungen) {
        await (db.update(db.verletzungen)..where((t) => t.id.equals(v.id)))
            .write(const VerletzungenCompanion(synced: Value(true)));
      }
    } on ApiException catch (e) {
      ref.read(syncStatusProvider.notifier).state = e.meldung;
      return;
    }
  }

  final eintraege = await (db.select(
    db.diaryEntries,
  )..where((t) => t.synced.equals(false))).get();
  if (eintraege.isNotEmpty) {
    final daten = eintraege
        .map(
          (e) => {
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
            'rezeptClientId': e.rezeptClientId,
            'quelle': e.quelle,
            'kiKonfidenz': e.kiKonfidenz,
            'kiHinweis': e.kiHinweis,
            'updatedIso': e.updatedAt?.toIso8601String(),
          },
        )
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

Future<void> _pushSchema21Sync(WidgetRef ref) async {
  final db = ref.read(dbProvider);
  final api = ref.read(apiClientProvider);

  final plaene = await (db.select(
    db.cardioPlans,
  )..where((t) => t.synced.equals(false))).get();
  if (plaene.isNotEmpty) {
    try {
      await api.pushCardioPlaene(
        plaene
            .where((p) => p.deletedAt == null)
            .map(
              (p) => {
                'clientId': p.clientId,
                'name': p.name,
                'typ': p.typ,
                'tagYmd': p.tagYmd,
                'zieldistanzM': p.zieldistanzM,
                'zieldauerS': p.zieldauerS,
                'intensitaetJson': p.intensitaetJson,
                'status': p.status,
                'quelle': p.quelle,
                'readinessHinweis': p.readinessHinweis,
                'updatedIso': p.updatedAt.toIso8601String(),
              },
            )
            .toList(),
        plaene
            .where((p) => p.deletedAt != null)
            .map(
              (p) => {
                'clientId': p.clientId,
                'deletedIso': p.deletedAt!.toIso8601String(),
              },
            )
            .toList(),
      );
      for (final p in plaene) {
        await (db.update(db.cardioPlans)..where((t) => t.id.equals(p.id)))
            .write(const CardioPlansCompanion(synced: Value(true)));
      }
    } on ApiException catch (e) {
      ref.read(syncStatusProvider.notifier).state = e.meldung;
    }
  }

  final routen = await (db.select(
    db.cardioRoutes,
  )..where((t) => t.synced.equals(false))).get();
  if (routen.isNotEmpty) {
    try {
      await api.pushCardioRouten(
        routen
            .where((r) => r.deletedAt == null)
            .map(
              (r) => {
                'clientId': r.clientId,
                'name': r.name,
                'profil': r.profil,
                'startUndZielKoordinaten': r.startUndZielKoordinaten,
                'waypointsJson': r.waypointsJson,
                'zielDistanzM': r.zielDistanzM,
                'tatsaechlicheDistanzM': r.tatsaechlicheDistanzM,
                'dauerS': r.dauerS,
                'shape': r.shape,
                'manoeverJson': r.manoeverJson,
                'attribution': r.attribution,
                'updatedIso': r.updatedAt.toIso8601String(),
              },
            )
            .toList(),
        routen
            .where((r) => r.deletedAt != null)
            .map(
              (r) => {
                'clientId': r.clientId,
                'deletedIso': r.deletedAt!.toIso8601String(),
              },
            )
            .toList(),
      );
      for (final r in routen) {
        await (db.update(db.cardioRoutes)..where((t) => t.id.equals(r.id)))
            .write(const CardioRoutesCompanion(synced: Value(true)));
      }
    } on ApiException catch (e) {
      ref.read(syncStatusProvider.notifier).state = e.meldung;
    }
  }

  final checks = await (db.select(
    db.readinessChecks,
  )..where((t) => t.synced.equals(false))).get();
  if (checks.isNotEmpty) {
    try {
      await api.pushReadinessChecks(
        checks
            .where((c) => c.deletedAt == null)
            .map(
              (c) => {
                'clientId': c.clientId,
                'tagYmd': c.tagYmd,
                'schlafDauerS': c.schlafDauerS,
                'schlafQualitaet': c.schlafQualitaet,
                'symptomeJson': c.symptomeJson,
                'stress': c.stress,
                'muskelkater': c.muskelkater,
                'score': c.score,
                'empfehlung': c.empfehlung,
                'erklaerung': c.erklaerung,
                'nutzerEntscheidung': c.nutzerEntscheidung,
                'updatedIso': c.updatedAt.toIso8601String(),
              },
            )
            .toList(),
        checks
            .where((c) => c.deletedAt != null)
            .map(
              (c) => {
                'clientId': c.clientId,
                'deletedIso': c.deletedAt!.toIso8601String(),
              },
            )
            .toList(),
      );
      for (final c in checks) {
        await (db.update(db.readinessChecks)..where((t) => t.id.equals(c.id)))
            .write(const ReadinessChecksCompanion(synced: Value(true)));
      }
    } on ApiException catch (e) {
      ref.read(syncStatusProvider.notifier).state = e.meldung;
    }
  }
}

Future<void> pushUngesichert(WidgetRef ref) async {
  ref.read(syncStatusProvider.notifier).state = '';
  await _pushBestandSync(ref);
  final db = ref.read(dbProvider);
  final api = ref.read(apiClientProvider);
  if (!api.bereit) return;
  await _pushSchema21Sync(ref);

  final vorlagen = await (db.select(
    db.workoutTemplates,
  )..where((t) => t.synced.equals(false) & t.deletedAt.isNull())).get();
  if (vorlagen.isNotEmpty) {
    try {
      final daten = <Map<String, dynamic>>[];
      for (final v in vorlagen) {
        final uebungen =
            await (db.select(db.templateExercises)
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
              .map(
                (u) => {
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
                  'blockClientId': u.blockClientId,
                  'blockTyp': u.blockTyp,
                  'blockPosition': u.blockPosition,
                  'gruppeKey': u.gruppeKey,
                  'satzTyp': u.satzTyp,
                  'workSec': u.workSec,
                  'intervalSec': u.intervalSec,
                  'rounds': u.rounds,
                  'durationMin': u.durationMin,
                  'coachText': u.coachText,
                },
              )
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

  final mahlzeiten = await (db.select(
    db.mealTemplates,
  )..where((t) => t.synced.equals(false) & t.deletedAt.isNull())).get();
  if (mahlzeiten.isNotEmpty) {
    try {
      final daten = <Map<String, dynamic>>[];
      for (final v in mahlzeiten) {
        final items =
            await (db.select(db.mealTemplateItems)
                  ..where((t) => t.templateId.equals(v.id))
                  ..orderBy([(t) => OrderingTerm.asc(t.sortIndex)]))
                .get();
        daten.add({
          'clientId': v.clientId,
          'name': v.name,
          'mahlzeit': v.mahlzeit,
          'portionen': v.portionen,
          'anleitung': v.anleitung,
          'quelle': v.quelle,
          'kiKonfidenz': v.kiKonfidenz,
          'kiHinweis': v.kiHinweis,
          'updatedIso': v.updatedAt.toIso8601String(),
          'items': items
              .map(
                (i) => {
                  'foodId': i.foodId,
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
                  'quelle': i.quelle,
                  'kiKonfidenz': i.kiKonfidenz,
                  'kiHinweis': i.kiHinweis,
                  'sortIndex': i.sortIndex,
                },
              )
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

  final loeschungen =
      (await (db.select(
            db.syncTombstones,
          )..where((t) => t.synced.equals(false))).get())
          .where((t) => t.entityType != 'day_template')
          .toList();
  if (loeschungen.isNotEmpty) {
    try {
      await api.pushSyncLoeschungen(
        loeschungen
            .map(
              (t) => {
                'entityType': t.entityType,
                'entityId': t.entityId,
                'deletedIso': t.deletedAt.toIso8601String(),
              },
            )
            .toList(),
      );
      for (final t in loeschungen) {
        await (db.update(db.syncTombstones)..where(
              (x) =>
                  x.entityType.equals(t.entityType) &
                  x.entityId.equals(t.entityId),
            ))
            .write(const SyncTombstonesCompanion(synced: Value(true)));
      }
    } on ApiException catch (e) {
      ref.read(syncStatusProvider.notifier).state = e.meldung;
    }
  }
  final tagesvorlagen = await (db.select(
    db.dayTemplates,
  )..where((t) => t.synced.equals(false) & t.deletedAt.isNull())).get();
  final tagesvorlagenLoeschungen =
      await (db.select(db.syncTombstones)..where(
            (t) => t.synced.equals(false) & t.entityType.equals('day_template'),
          ))
          .get();
  if (tagesvorlagen.isNotEmpty || tagesvorlagenLoeschungen.isNotEmpty) {
    try {
      final daten = <Map<String, dynamic>>[];
      for (final v in tagesvorlagen) {
        final items =
            await (db.select(db.dayTemplateItems)
                  ..where((t) => t.templateId.equals(v.id))
                  ..orderBy([(t) => OrderingTerm.asc(t.sortIndex)]))
                .get();
        daten.add({
          'clientId': v.clientId,
          'name': v.name,
          'updatedIso': v.updatedAt.toIso8601String(),
          'items': items
              .map(
                (i) => {
                  'foodId': i.foodId,
                  'mahlzeit': i.mahlzeit,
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
                },
              )
              .toList(),
        });
      }
      await api.pushTagesVorlagen(
        daten,
        tagesvorlagenLoeschungen
            .map(
              (t) => {
                'clientId': t.entityId,
                'deletedIso': t.deletedAt.toIso8601String(),
              },
            )
            .toList(),
      );
      for (final v in tagesvorlagen) {
        await (db.update(db.dayTemplates)..where((t) => t.id.equals(v.id)))
            .write(const DayTemplatesCompanion(synced: Value(true)));
      }
      for (final t in tagesvorlagenLoeschungen) {
        await (db.update(db.syncTombstones)..where(
              (x) =>
                  x.entityType.equals(t.entityType) &
                  x.entityId.equals(t.entityId),
            ))
            .write(const SyncTombstonesCompanion(synced: Value(true)));
      }
    } on ApiException catch (e) {
      ref.read(syncStatusProvider.notifier).state = e.status == 404
          ? 'Tagesvorlagen bleiben lokal, weil das Backend sie noch nicht unterstützt.'
          : e.meldung;
    }
  }
  if (ref.read(syncStatusProvider).isEmpty) {
    ref.read(syncStatusProvider.notifier).state =
        'Lokale Daten sind synchronisiert.';
  }
}

/* --------------------------------------------------------- Ernährung */

final tagebuchProvider = StreamProvider.family<List<DiaryEntry>, String>((
  ref,
  tagYmd,
) {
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

/// Eigene Körpermessungen im einschließlich heutigen Zeitraum.
final koerperReiheProvider = StreamProvider.family<List<KoerperLog>, int>((
  ref,
  tage,
) {
  final db = ref.watch(dbProvider);
  final von = ymd(clock.now().subtract(Duration(days: tage - 1)));
  final query = db.select(db.koerperLogs)
    ..where((t) => t.tagYmd.isBiggerOrEqualValue(von))
    ..orderBy([(t) => OrderingTerm.asc(t.tagYmd)]);
  return query.watch();
});

/* -------------------------------------------------------- Supplements */

final supplementsProvider = StreamProvider<List<Supplement>>((ref) {
  final db = ref.watch(dbProvider);
  final query = db.select(db.supplements)
    ..where((t) => t.deletedAt.isNull())
    ..orderBy([(t) => OrderingTerm.asc(t.name)]);
  return query.watch();
});

final supplementLogsTagProvider =
    StreamProvider.family<List<SupplementLog>, String>((ref, tagYmd) {
      final db = ref.watch(dbProvider);
      final query = db.select(db.supplementLogs)
        ..where((t) => t.tagYmd.equals(tagYmd));
      return query.watch();
    });

String neueClientId(String praefix) => neueEindeutigeClientId(praefix);

Future<void> supplementAnlegen(
  WidgetRef ref, {
  required String name,
  double? dosisMg,
}) async {
  final db = ref.read(dbProvider);
  await db
      .into(db.supplements)
      .insert(
        SupplementsCompanion.insert(
          clientId: neueClientId('sup'),
          name: name,
          dosisMg: Value(dosisMg),
        ),
      );
}

Future<void> supplementLoeschen(WidgetRef ref, Supplement supplement) async {
  final db = ref.read(dbProvider);
  await (db.update(
    db.supplements,
  )..where((t) => t.id.equals(supplement.id))).write(
    SupplementsCompanion(
      deletedAt: Value(clock.now()),
      aktiv: const Value(false),
      synced: const Value(false),
      updatedAt: Value(clock.now()),
    ),
  );
  await db.tombstone('supplement', supplement.clientId);
}

/// Kehrt [supplementLoeschen] um (Undo, F15): Eintrag wird wieder aktiv,
/// der Tombstone entfällt und der Stand wird als unsynchronisiert markiert.
Future<void> supplementWiederherstellen(
  WidgetRef ref,
  Supplement supplement,
) async {
  final db = ref.read(dbProvider);
  await db.transaction(() async {
    await (db.update(
      db.supplements,
    )..where((t) => t.id.equals(supplement.id))).write(
      SupplementsCompanion(
        deletedAt: const Value(null),
        aktiv: const Value(true),
        synced: const Value(false),
        updatedAt: Value(clock.now()),
      ),
    );
    await db.tombstoneEntfernen('supplement', supplement.clientId);
  });
}

Future<void> supplementLogSetzen(
  WidgetRef ref, {
  required Supplement supplement,
  required String tagYmd,
  required bool genommen,
}) async {
  final db = ref.read(dbProvider);
  await db
      .into(db.supplementLogs)
      .insertOnConflictUpdate(
        SupplementLogsCompanion.insert(
          supplementId: supplement.id,
          tagYmd: tagYmd,
          genommen: Value(genommen),
          updatedAt: Value(clock.now()),
          synced: const Value(false),
        ),
      );
}

/* ----------------------------------------------------- Koerperumfange */

final umfangHeuteProvider = StreamProvider<KoerperUmfang?>((ref) {
  final db = ref.watch(dbProvider);
  final heute = ymd(clock.now());
  final query = db.select(db.koerperUmfange)
    ..where((t) => t.tagYmd.equals(heute));
  return query.watchSingleOrNull();
});

final umfangReiheProvider = StreamProvider<List<KoerperUmfang>>((ref) {
  final db = ref.watch(dbProvider);
  final von = ymd(clock.now().subtract(const Duration(days: 90)));
  final query = db.select(db.koerperUmfange)
    ..where((t) => t.tagYmd.isBiggerOrEqualValue(von))
    ..orderBy([(t) => OrderingTerm.asc(t.tagYmd)]);
  return query.watch();
});

Future<void> umfangSpeichern(
  WidgetRef ref, {
  required String tagYmd,
  double? bauchCm,
  double? brustCm,
  double? bizepsCm,
  double? oberschenkelCm,
  double? wadeCm,
  double? halsCm,
  double? kfaProzent,
}) async {
  final db = ref.read(dbProvider);
  await db
      .into(db.koerperUmfange)
      .insertOnConflictUpdate(
        KoerperUmfangeCompanion.insert(
          tagYmd: tagYmd,
          updatedAt: clock.now(),
          bauchCm: Value(bauchCm),
          brustCm: Value(brustCm),
          bizepsCm: Value(bizepsCm),
          oberschenkelCm: Value(oberschenkelCm),
          wadeCm: Value(wadeCm),
          halsCm: Value(halsCm),
          kfaProzent: Value(kfaProzent),
          synced: const Value(false),
        ),
      );
}

/* ------------------------------------------------------- Verletzungen */

final verletzungenProvider = StreamProvider<List<Verletzung>>((ref) {
  final db = ref.watch(dbProvider);
  final query = db.select(db.verletzungen)
    ..where((t) => t.deletedAt.isNull())
    ..orderBy([(t) => OrderingTerm.desc(t.vonYmd)]);
  return query.watch();
});

/// Wahr, wenn eine aktive Verletzung den Bereich abdeckt.
bool verletzt(List<Verletzung> liste, String bereich, String tagYmd) {
  for (final v in liste) {
    if (v.deletedAt != null) continue;
    final sollBereich = v.bereich.toLowerCase();
    if (sollBereich != bereich.toLowerCase() && sollBereich != 'alle') continue;
    if (tagYmd.compareTo(v.vonYmd) < 0) continue;
    if (v.bisYmd != null && tagYmd.compareTo(v.bisYmd!) > 0) continue;
    return true;
  }
  return false;
}

Future<void> verletzungSpeichern(
  WidgetRef ref, {
  Verletzung? bestehend,
  required String bereich,
  required String vonYmd,
  String? bisYmd,
  String? notiz,
}) async {
  final db = ref.read(dbProvider);
  final daten = VerletzungenCompanion.insert(
    clientId: bestehend?.clientId ?? neueClientId('ver'),
    bereich: bereich,
    vonYmd: vonYmd,
    bisYmd: Value(bisYmd),
    notiz: Value(notiz),
    updatedAt: Value(clock.now()),
    synced: const Value(false),
  );
  if (bestehend == null) {
    await db.into(db.verletzungen).insert(daten);
  } else {
    await (db.update(
      db.verletzungen,
    )..where((t) => t.id.equals(bestehend.id))).write(daten);
  }
}

Future<void> verletzungLoeschen(WidgetRef ref, Verletzung verletzung) async {
  final db = ref.read(dbProvider);
  await (db.update(
    db.verletzungen,
  )..where((t) => t.id.equals(verletzung.id))).write(
    VerletzungenCompanion(
      deletedAt: Value(clock.now()),
      synced: const Value(false),
      updatedAt: Value(clock.now()),
    ),
  );
  await db.tombstone('verletzung', verletzung.clientId);
}

/// Kehrt [verletzungLoeschen] um (Undo, F15): Eintrag wird wieder aktiv,
/// der Tombstone entfällt und der Stand wird als unsynchronisiert markiert.
Future<void> verletzungWiederherstellen(
  WidgetRef ref,
  Verletzung verletzung,
) async {
  final db = ref.read(dbProvider);
  await db.transaction(() async {
    await (db.update(
      db.verletzungen,
    )..where((t) => t.id.equals(verletzung.id))).write(
      VerletzungenCompanion(
        deletedAt: const Value(null),
        synced: const Value(false),
        updatedAt: Value(clock.now()),
      ),
    );
    await db.tombstoneEntfernen('verletzung', verletzung.clientId);
  });
}

/* -------------------------------------------------------- Muskelkarte */

final muskelkarteProvider = StreamProvider.family<Map<String, int>, int>((
  ref,
  tage,
) {
  final db = ref.watch(dbProvider);
  final sessions =
      ref.watch(sessionsVerlaufProvider).valueOrNull ??
      const <WorkoutSession>[];
  // Fenster wie bisher: nicht gelöschte Sessions mit Start ab
  // jetzt - (tage - 1) Tage, ohne Obergrenze. Drift speichert DateTime
  // sekundengenau; der auf die Sekunde abgerundete Fensterbeginn trifft
  // daher dieselben Sessions wie der bisherige SQL-Vergleich.
  final vonRoh = clock.now().subtract(Duration(days: tage - 1));
  final von = DateTime.fromMillisecondsSinceEpoch(
    (vonRoh.millisecondsSinceEpoch ~/ 1000) * 1000,
  );
  // Aufsteigende Session-ID wie bei der bisherigen ungeordneten
  // Sessions-Abfrage (Rowid-Reihenfolge), damit die Einfügereihenfolge
  // der Gruppen und damit die UI-Reihenfolge bei Gleichstand gleich
  // bleibt.
  final fensterSessions = [
    for (final session in sessions)
      if (!session.startedAt.isBefore(von)) session,
  ]..sort((a, b) => a.id.compareTo(b.id));
  final query = db.select(db.sessionSets);
  if (fensterSessions.isEmpty) {
    // Kein Treffer möglich; -1 ist keine vergebene Session-ID
    // (autoIncrement ab 1). isIn mit leerer Liste wird vermieden.
    query.where((t) => t.sessionId.equals(-1));
  } else {
    // F10: Alle erledigten Sätze des Fensters in EINER Abfrage statt
    // einer Abfrage je Session (vorher N+1).
    query.where(
      (t) =>
          t.sessionId.isIn(fensterSessions.map((s) => s.id)) &
          t.done.equals(true),
    );
  }
  return query.watch().asyncMap((saetze) async {
    final gruppen = <String, int>{};
    if (saetze.isEmpty) return gruppen;
    final uebungen = await db.select(db.exercises).get();
    final nameZuGruppe = {
      for (final u in uebungen) u.name.toLowerCase(): u.muscleGroup,
    };
    // Zählung in der bisherigen Reihenfolge: Sessions aufsteigend,
    // innerhalb der Session die Sätze in Abfrage Reihenfolge (der
    // gefilterte Gesamtzug behält je Session die bisherige Reihenfolge).
    final saetzeNachSession = <int, List<SessionSet>>{};
    for (final satz in saetze) {
      saetzeNachSession.putIfAbsent(satz.sessionId, () => []).add(satz);
    }
    for (final s in fensterSessions) {
      for (final satz in saetzeNachSession[s.id] ?? const <SessionSet>[]) {
        final gruppe = nameZuGruppe[satz.exercise.toLowerCase()] ?? 'Sonstiges';
        gruppen[gruppe] = (gruppen[gruppe] ?? 0) + 1;
      }
    }
    return gruppen;
  });
});

/* --------------------------------------------------- Momentum/Streak */

class MomentumDaten {
  final int trainingsTage7;
  final int ernaehrungsTage7;
  final int supplementTage7;
  final int streak;
  const MomentumDaten({
    required this.trainingsTage7,
    required this.ernaehrungsTage7,
    required this.supplementTage7,
    required this.streak,
  });
}

final momentumProvider = FutureProvider<MomentumDaten>((ref) async {
  final db = ref.watch(dbProvider);
  final heute = clock.now();
  final tage = [
    for (var i = 6; i >= 0; i--) ymd(heute.subtract(Duration(days: i))),
  ];
  var trainingsTage = 0;
  var ernaehrungsTage = 0;
  var supplementTage = 0;
  for (final tag in tage) {
    final session =
        await (db.select(db.workoutSessions)..where(
              (t) =>
                  t.deletedAt.isNull() &
                  t.startedAt.isBiggerOrEqualValue(DateTime.parse(tag)) &
                  t.startedAt.isSmallerOrEqualValue(
                    DateTime.parse(tag).add(const Duration(days: 1)),
                  ),
            ))
            .get();
    if (session.any((s) => s.endedAt != null)) trainingsTage += 1;
    final eintraege = await (db.select(
      db.diaryEntries,
    )..where((t) => t.tagYmd.equals(tag) & t.deletedAt.isNull())).get();
    if (eintraege.isNotEmpty) {
      ernaehrungsTage += 1;
      final logs = await (db.select(
        db.supplementLogs,
      )..where((t) => t.tagYmd.equals(tag) & t.genommen.equals(true))).get();
      if (logs.isNotEmpty) supplementTage += 1;
    }
  }
  var streak = 0;
  for (var i = 0; i < 90; i++) {
    final tag = ymd(heute.subtract(Duration(days: i)));
    final session =
        await (db.select(db.workoutSessions)..where(
              (t) =>
                  t.deletedAt.isNull() &
                  t.startedAt.isBiggerOrEqualValue(DateTime.parse(tag)) &
                  t.startedAt.isSmallerOrEqualValue(
                    DateTime.parse(tag).add(const Duration(days: 1)),
                  ),
            ))
            .get();
    final eintraege = await (db.select(
      db.diaryEntries,
    )..where((t) => t.tagYmd.equals(tag) & t.deletedAt.isNull())).get();
    final aktiv = session.any((s) => s.endedAt != null) || eintraege.isNotEmpty;
    if (aktiv) {
      streak += 1;
    } else if (i > 0) {
      break;
    }
  }
  return MomentumDaten(
    trainingsTage7: trainingsTage,
    ernaehrungsTage7: ernaehrungsTage,
    supplementTage7: supplementTage,
    streak: streak,
  );
});

/* ------------------------------------------------- Garmin Write-Back */

final writebackStatusProvider = FutureProvider<Map<String, dynamic>>((
  ref,
) async {
  final api = ref.watch(apiClientProvider);
  if (!api.bereit) return {};
  try {
    return await api.writebackStatus();
  } catch (_) {
    return {};
  }
});

/* ------------------------------------------------------------- Strava */

// Paket 2: Strava-Status für die Einstellungen-Karte und die
// Upload-Aktionen. Fehler und „nicht bereit" ergeben eine leere Map —
// die UI blendet die Strava-Elemente dann aus (dormant).
final stravaStatusProvider = FutureProvider<Map<String, dynamic>>((
  ref,
) async {
  final api = ref.watch(apiClientProvider);
  if (!api.bereit) return {};
  try {
    return await api.stravaStatus();
  } catch (_) {
    return {};
  }
});
