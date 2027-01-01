import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:clock/clock.dart';

import '../core/pr_verlauf.dart';
import '../core/trainingslast.dart';
import '../core/util.dart';
import '../data/db.dart';
import 'settings.dart';

export 'koerper_state.dart';
export 'push_sync.dart';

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
