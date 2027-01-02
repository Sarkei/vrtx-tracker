/// Koerper-nahe Pull-Gruppen: Koerper, Umfaenge, Verletzungen, Readiness, Garmin und die Tombstone-Anwendung.
///
/// Teil der Pull-Sync-Bibliothek (F9-Schnitt) - die privaten
/// Helfer und der Pull-Kontext stehen in `pull_sync.dart`.
part of 'pull_sync.dart';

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
    final bestand = await (db.select(
      db.verletzungen,
    )..where((t) => t.clientId.equals(clientId))).getSingleOrNull();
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
    final bestand = await (db.select(
      db.readinessChecks,
    )..where((t) => t.clientId.equals(clientId))).getSingleOrNull();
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
        quelle: quelleGarmin,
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
        await (db.select(db.syncTombstones)
              ..where((t) => t.entityType.equals(typ) & t.entityId.equals(id)))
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
            final r = await (db.select(
              db.workoutSessions,
            )..where((t) => t.clientId.equals(id))).getSingleOrNull();
            return r == null
                ? null
                : (updatedAt: r.updatedAt, deletedAt: r.deletedAt);
          },
          schreibe: (z) =>
              (db.update(
                db.workoutSessions,
              )..where((t) => t.clientId.equals(id))).write(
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
            final r = await (db.select(
              db.cardioActivities,
            )..where((t) => t.clientId.equals(id))).getSingleOrNull();
            return r == null
                ? null
                : (updatedAt: r.updatedAt, deletedAt: r.deletedAt);
          },
          schreibe: (z) =>
              (db.update(
                db.cardioActivities,
              )..where((t) => t.clientId.equals(id))).write(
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
            final r = await (db.select(
              db.diaryEntries,
            )..where((t) => t.clientId.equals(id))).getSingleOrNull();
            return r == null
                ? null
                : (updatedAt: r.updatedAt, deletedAt: r.deletedAt);
          },
          schreibe: (z) =>
              (db.update(
                db.diaryEntries,
              )..where((t) => t.clientId.equals(id))).write(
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
            final r = await (db.select(
              db.workoutTemplates,
            )..where((t) => t.clientId.equals(id))).getSingleOrNull();
            return r == null
                ? null
                : (updatedAt: r.updatedAt, deletedAt: r.deletedAt);
          },
          schreibe: (z) =>
              (db.update(
                db.workoutTemplates,
              )..where((t) => t.clientId.equals(id))).write(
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
            final r = await (db.select(
              db.mealTemplates,
            )..where((t) => t.clientId.equals(id))).getSingleOrNull();
            return r == null
                ? null
                : (updatedAt: r.updatedAt, deletedAt: r.deletedAt);
          },
          schreibe: (z) =>
              (db.update(
                db.mealTemplates,
              )..where((t) => t.clientId.equals(id))).write(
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
            final r = await (db.select(
              db.dayTemplates,
            )..where((t) => t.clientId.equals(id))).getSingleOrNull();
            return r == null
                ? null
                : (updatedAt: r.updatedAt, deletedAt: r.deletedAt);
          },
          schreibe: (z) =>
              (db.update(
                db.dayTemplates,
              )..where((t) => t.clientId.equals(id))).write(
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
            final r = await (db.select(
              db.cardioPlans,
            )..where((t) => t.clientId.equals(id))).getSingleOrNull();
            return r == null
                ? null
                : (updatedAt: r.updatedAt, deletedAt: r.deletedAt);
          },
          schreibe: (z) =>
              (db.update(
                db.cardioPlans,
              )..where((t) => t.clientId.equals(id))).write(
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
            final r = await (db.select(
              db.cardioRoutes,
            )..where((t) => t.clientId.equals(id))).getSingleOrNull();
            return r == null
                ? null
                : (updatedAt: r.updatedAt, deletedAt: r.deletedAt);
          },
          schreibe: (z) =>
              (db.update(
                db.cardioRoutes,
              )..where((t) => t.clientId.equals(id))).write(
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
            final r = await (db.select(
              db.readinessChecks,
            )..where((t) => t.clientId.equals(id))).getSingleOrNull();
            return r == null
                ? null
                : (updatedAt: r.updatedAt, deletedAt: r.deletedAt);
          },
          schreibe: (z) =>
              (db.update(
                db.readinessChecks,
              )..where((t) => t.clientId.equals(id))).write(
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
            final r = await (db.select(
              db.supplements,
            )..where((t) => t.clientId.equals(id))).getSingleOrNull();
            return r == null
                ? null
                : (updatedAt: r.updatedAt, deletedAt: r.deletedAt);
          },
          // Wie supplementLoeschen im Bestand: Löschung deaktiviert zusätzlich.
          schreibe: (z) =>
              (db.update(
                db.supplements,
              )..where((t) => t.clientId.equals(id))).write(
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
            final r = await (db.select(
              db.verletzungen,
            )..where((t) => t.clientId.equals(id))).getSingleOrNull();
            return r == null
                ? null
                : (updatedAt: r.updatedAt, deletedAt: r.deletedAt);
          },
          schreibe: (z) =>
              (db.update(
                db.verletzungen,
              )..where((t) => t.clientId.equals(id))).write(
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
