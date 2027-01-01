import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/api.dart';
import '../data/db.dart';
import 'app_state.dart';
import 'settings.dart';

/// Aus `app_state.dart` ausgelagert (Paket 2.5, C11): der komplette
/// Push-Sync (`pushUngesichert` mit Bestand- und Schema-2.1-Teil).
/// Öffentliche Namen bleiben unverändert; `app_state.dart`
/// re-exportiert diese Datei, damit keine Aufrufer brechen.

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

