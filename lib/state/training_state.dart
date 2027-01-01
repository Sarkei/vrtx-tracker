import 'package:clock/clock.dart';
import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/pr_verlauf.dart';
import '../core/trainingslast.dart';
import '../data/db.dart';
import 'app_state.dart';

/// Aus `app_state.dart` ausgelagert (Paket 2.5, C11): Trainingspläne,
/// Sessions-Verlauf, Trainingslast, PR-Historien, Übungsbibliothek und
/// alle Vorlagen-Provider (Training, Mahlzeiten, Tage). Öffentliche
/// Namen bleiben unverändert; `app_state.dart` re-exportiert diese
/// Datei, damit keine Aufrufer brechen.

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

/// Sessions der letzten 365 Tage (F10: Datumsfenster wie bei den übrigen
/// Verlaufs-Providern, z. B. gesundheitReiheProvider). Alle Konsumenten
/// kommen damit aus: Die Verlaufs-Listen zeigen nur die jüngsten 10–20
/// Einträge, Trainingslast und Muskelkarte werten höchstens 365 Tage aus.
/// Die PR-Historie braucht dagegen den Gesamtbestand und nutzt deshalb
/// den ungefensterten _sessionsAlleProvider.
final sessionsVerlaufProvider = StreamProvider<List<WorkoutSession>>((ref) {
  final db = ref.watch(dbProvider);
  final von = clock.now().subtract(const Duration(days: 365));
  final query = db.select(db.workoutSessions)
    ..where((t) => t.deletedAt.isNull() & t.startedAt.isBiggerOrEqualValue(von))
    ..orderBy([(t) => OrderingTerm.desc(t.startedAt)]);
  return query.watch();
});

/// Alle nicht gelöschten Sessions ohne Datumsfenster — nur für die
/// PR-Historie (Bestleistungen sind zeitlich unbegrenzt gültig).
final _sessionsAlleProvider = StreamProvider<List<WorkoutSession>>((ref) {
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
      ref.watch(_sessionsAlleProvider).valueOrNull ??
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

